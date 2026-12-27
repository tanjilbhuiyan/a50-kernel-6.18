// SPDX-License-Identifier: GPL-2.0
/*
 * Opens one camera through Android's camera service, like an app does, and reports what arrives.
 *
 *   camshot list             every camera: number, facing, focal length, pixel array
 *   camshot ID [OUT.jpg]     3 s of preview frames, then one photo in full size
 *
 * Built with the Android NDK (API 30):
 *   aarch64-linux-android30-clang -O2 -Wall -o camshot camshot.c -lcamera2ndk -lmediandk -landroid
 * Runs inside the Android container: Halium's or Waydroid's.
 */
#include <camera/NdkCameraManager.h>
#include <camera/NdkCameraDevice.h>
#include <camera/NdkCameraCaptureSession.h>
#include <media/NdkImageReader.h>
#include <dlfcn.h>
#include <stdatomic.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include <unistd.h>

static atomic_int frames, failed, photo, jpeg_size, luma, errors;
static const char *out;

static void on_frame(void *ctx, AImageReader *reader)
{
	AImage *img = NULL;
	uint8_t *y;
	int len, i;
	long sum = 0;

	if (AImageReader_acquireLatestImage(reader, &img) != AMEDIA_OK || !img)
		return;
	if (AImage_getPlaneData(img, 0, &y, &len) == AMEDIA_OK && len > 0) {
		for (i = 0; i < len; i += 64)
			sum += y[i];
		atomic_store(&luma, (int)(sum / ((len + 63) / 64)));
	}
	atomic_fetch_add(&frames, 1);
	AImage_delete(img);
}

static void on_photo(void *ctx, AImageReader *reader)
{
	AImage *img = NULL;
	uint8_t *data;
	int len;
	FILE *f;

	if (AImageReader_acquireNextImage(reader, &img) != AMEDIA_OK || !img)
		return;
	if (AImage_getPlaneData(img, 0, &data, &len) == AMEDIA_OK) {
		atomic_store(&jpeg_size, len);
		if (out && (f = fopen(out, "wb"))) {
			fwrite(data, 1, len, f);
			fclose(f);
		}
	}
	atomic_store(&photo, 1);
	AImage_delete(img);
}

static void on_disconnected(void *ctx, ACameraDevice *dev) { printf("CAMSHOT disconnected\n"); atomic_fetch_add(&errors, 1); }
static void on_error(void *ctx, ACameraDevice *dev, int err) { printf("CAMSHOT device error %d\n", err); atomic_fetch_add(&errors, 1); }
static void on_state(void *ctx, ACameraCaptureSession *s) { }
static void on_failed(void *ctx, ACameraCaptureSession *s, ACaptureRequest *r, ACameraCaptureFailure *f) { atomic_fetch_add(&failed, 1); }

static double now(void)
{
	struct timespec t;

	clock_gettime(CLOCK_MONOTONIC, &t);
	return t.tv_sec + t.tv_nsec / 1e9;
}

/* Largest JPEG size, and a YUV size of at most 1920 wide with the same shape. */
static void sizes(ACameraMetadata *m, int *jw, int *jh, int *yw, int *yh)
{
	ACameraMetadata_const_entry e;
	uint32_t i;
	int pass;

	*jw = *jh = *yw = *yh = 0;
	if (ACameraMetadata_getConstEntry(m, ACAMERA_SCALER_AVAILABLE_STREAM_CONFIGURATIONS, &e) != ACAMERA_OK)
		return;
	for (pass = 0; pass < 2; pass++)
		for (i = 0; i + 3 < e.count; i += 4) {
			const int32_t *c = &e.data.i32[i];

			if (c[3] == ACAMERA_SCALER_AVAILABLE_STREAM_CONFIGURATIONS_INPUT)
				continue;
			if (!pass && c[0] == AIMAGE_FORMAT_JPEG && c[1] * c[2] > *jw * *jh) {
				*jw = c[1];
				*jh = c[2];
			}
			if (pass && c[0] == AIMAGE_FORMAT_YUV_420_888 && c[1] <= 1920 && c[1] > *yw &&
			    abs(c[1] * *jh - c[2] * *jw) < c[1] * *jh / 50) {
				*yw = c[1];
				*yh = c[2];
			}
		}
}

static void describe(const char *id, ACameraMetadata *m)
{
	ACameraMetadata_const_entry face, focal, arr;
	int jw, jh, yw, yh;

	memset(&face, 0, sizeof(face));
	memset(&focal, 0, sizeof(focal));
	memset(&arr, 0, sizeof(arr));
	ACameraMetadata_getConstEntry(m, ACAMERA_LENS_FACING, &face);
	ACameraMetadata_getConstEntry(m, ACAMERA_LENS_INFO_AVAILABLE_FOCAL_LENGTHS, &focal);
	ACameraMetadata_getConstEntry(m, ACAMERA_SENSOR_INFO_PIXEL_ARRAY_SIZE, &arr);
	sizes(m, &jw, &jh, &yw, &yh);
	printf("CAMSHOT camera %s: %s, focal length %.2f mm, sensor %dx%d, photo %dx%d, preview %dx%d\n", id,
	       face.count && face.data.u8[0] == ACAMERA_LENS_FACING_FRONT ? "front" : "back",
	       focal.count ? focal.data.f[0] : 0, arr.count ? arr.data.i32[0] : 0, arr.count ? arr.data.i32[1] : 0, jw, jh, yw, yh);
}

#define TRY(x) do { int r_ = (x); if (r_) { printf("CAMSHOT FAIL %s: %d\n", #x, r_); return 1; } } while (0)

static int shoot(ACameraManager *mgr, const char *id)
{
	ACameraDevice_StateCallbacks dev_cb = { NULL, on_disconnected, on_error };
	ACameraCaptureSession_stateCallbacks ses_cb = { NULL, on_state, on_state, on_state };
	ACameraCaptureSession_captureCallbacks cap_cb = { .onCaptureFailed = on_failed };
	AImageReader_ImageListener frame_cb = { NULL, on_frame }, photo_cb = { NULL, on_photo };
	ACaptureSessionOutputContainer *outputs;
	ACaptureSessionOutput *o1, *o2;
	ACameraOutputTarget *t1, *t2;
	ACaptureRequest *preview, *still;
	ACameraCaptureSession *session;
	AImageReader *yuv, *jpeg;
	ANativeWindow *w1, *w2;
	ACameraMetadata *m;
	ACameraDevice *dev;
	int jw, jh, yw, yh, n, i;
	double t0, t1s;

	TRY(ACameraManager_getCameraCharacteristics(mgr, id, &m));
	describe(id, m);
	sizes(m, &jw, &jh, &yw, &yh);
	ACameraMetadata_free(m);

	t0 = now();
	TRY(ACameraManager_openCamera(mgr, id, &dev_cb, &dev));
	printf("CAMSHOT open %.2f s\n", now() - t0);
	TRY(AImageReader_new(yw, yh, AIMAGE_FORMAT_YUV_420_888, 4, &yuv));
	TRY(AImageReader_new(jw, jh, AIMAGE_FORMAT_JPEG, 2, &jpeg));
	AImageReader_setImageListener(yuv, &frame_cb);
	AImageReader_setImageListener(jpeg, &photo_cb);
	AImageReader_getWindow(yuv, &w1);
	AImageReader_getWindow(jpeg, &w2);
	TRY(ACaptureSessionOutputContainer_create(&outputs));
	TRY(ACaptureSessionOutput_create(w1, &o1));
	TRY(ACaptureSessionOutput_create(w2, &o2));
	ACaptureSessionOutputContainer_add(outputs, o1);
	ACaptureSessionOutputContainer_add(outputs, o2);
	TRY(ACameraDevice_createCaptureSession(dev, outputs, &ses_cb, &session));
	TRY(ACameraDevice_createCaptureRequest(dev, TEMPLATE_PREVIEW, &preview));
	TRY(ACameraDevice_createCaptureRequest(dev, TEMPLATE_STILL_CAPTURE, &still));
	TRY(ACameraOutputTarget_create(w1, &t1));
	TRY(ACameraOutputTarget_create(w2, &t2));
	ACaptureRequest_addTarget(preview, t1);
	ACaptureRequest_addTarget(still, t2);
	t0 = now();
	TRY(ACameraCaptureSession_setRepeatingRequest(session, &cap_cb, 1, &preview, NULL));
	for (i = 0; i < 60 && !atomic_load(&frames); i++)
		usleep(50000);
	t1s = now();
	sleep(3);
	n = atomic_load(&frames);
	printf("CAMSHOT first frame after %.2f s, then %.1f frames/s, mean brightness %d of 255\n", t1s - t0, (n - 1) / (now() - t1s), atomic_load(&luma));
	t0 = now();
	TRY(ACameraCaptureSession_capture(session, &cap_cb, 1, &still, NULL));
	for (i = 0; i < 160 && !atomic_load(&photo); i++)
		usleep(50000);
	printf("CAMSHOT photo %s after %.2f s, %d bytes\n", atomic_load(&photo) ? "arrived" : "MISSING", now() - t0, atomic_load(&jpeg_size));
	t0 = now();
	ACameraCaptureSession_stopRepeating(session);
	ACameraCaptureSession_close(session);
	ACameraDevice_close(dev);
	printf("CAMSHOT closed in %.2f s, failed captures %d, errors %d\n", now() - t0, atomic_load(&failed), atomic_load(&errors));
	i = n > 30 && atomic_load(&photo) && !atomic_load(&failed) && !atomic_load(&errors);
	printf("CAMSHOT %s\n", i ? "PASS" : "FAIL");
	return !i;
}

int main(int argc, char **argv)
{
	ACameraManager *mgr = ACameraManager_create();
	ACameraIdList *ids = NULL;
	int i;

	/* The camera service fetches picture buffers from this process over binder. Apps have these threads, programs do not. */
	void *lib = dlopen("libbinder_ndk.so", RTLD_NOW);
	void (*start)(void) = lib ? (void (*)(void))dlsym(lib, "ABinderProcess_startThreadPool") : NULL;

	if (start)
		start();
	else
		printf("CAMSHOT no binder threads: no pictures will arrive\n");
	setvbuf(stdout, NULL, _IOLBF, 0);
	if (argc < 2) {
		printf("usage: camshot list | ID [OUT.jpg]\n");
		return 2;
	}
	if (strcmp(argv[1], "list")) {
		out = argc > 2 ? argv[2] : NULL;
		return shoot(mgr, argv[1]);
	}
	TRY(ACameraManager_getCameraIdList(mgr, &ids));
	printf("CAMSHOT cameras: %d\n", ids->numCameras);
	for (i = 0; i < ids->numCameras; i++) {
		ACameraMetadata *m;

		if (ACameraManager_getCameraCharacteristics(mgr, ids->cameraIds[i], &m) == ACAMERA_OK) {
			describe(ids->cameraIds[i], m);
			ACameraMetadata_free(m);
		}
	}
	return 0;
}
