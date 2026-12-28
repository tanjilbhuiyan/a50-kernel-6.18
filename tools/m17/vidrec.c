// SPDX-License-Identifier: GPL-2.0
/*
 * Records a short video from a camera through Android's media service, like the Camera app does, without the app.
 * The camera draws straight into the encoder's input surface; the stream goes into an MP4 file.
 *
 *   vidrec CAMERA WIDTH HEIGHT SECONDS OUT.mp4 [ENCODER]
 *
 * ENCODER is OMX.Exynos.AVC.Encoder unless given (c2.android.avc.encoder is the software one, for comparison).
 * Built with the Android NDK (API 30):
 *   aarch64-linux-android30-clang -O2 -Wall -o vidrec vidrec.c -lcamera2ndk -lmediandk -landroid
 * Runs inside the Android container.
 */
#include <camera/NdkCameraManager.h>
#include <camera/NdkCameraDevice.h>
#include <camera/NdkCameraCaptureSession.h>
#include <media/NdkMediaCodec.h>
#include <media/NdkMediaFormat.h>
#include <media/NdkMediaMuxer.h>
#include <dlfcn.h>
#include <fcntl.h>
#include <stdatomic.h>
#include <stdio.h>
#include <stdlib.h>
#include <time.h>
#include <unistd.h>

static atomic_int failed, errors;

static void on_disconnected(void *ctx, ACameraDevice *dev) { printf("VIDREC disconnected\n"); atomic_fetch_add(&errors, 1); }
static void on_error(void *ctx, ACameraDevice *dev, int err) { printf("VIDREC device error %d\n", err); atomic_fetch_add(&errors, 1); }
static void on_state(void *ctx, ACameraCaptureSession *s) { }
static void on_failed(void *ctx, ACameraCaptureSession *s, ACaptureRequest *r, ACameraCaptureFailure *f) { atomic_fetch_add(&failed, 1); }

static double now(void)
{
	struct timespec t;

	clock_gettime(CLOCK_MONOTONIC, &t);
	return t.tv_sec + t.tv_nsec / 1e9;
}

#define TRY(x) do { int r_ = (x); if (r_) { printf("VIDREC FAIL %s: %d\n", #x, r_); return 1; } } while (0)

int main(int argc, char **argv)
{
	ACameraDevice_StateCallbacks dev_cb = { NULL, on_disconnected, on_error };
	ACameraCaptureSession_stateCallbacks ses_cb = { NULL, on_state, on_state, on_state };
	ACameraCaptureSession_captureCallbacks cap_cb = { .onCaptureFailed = on_failed };
	void *lib = dlopen("libbinder_ndk.so", RTLD_NOW);
	void (*pool)(void) = lib ? (void (*)(void))dlsym(lib, "ABinderProcess_startThreadPool") : NULL;
	int w, h, secs, fd, track = -1, frames = 0, keys = 0, eos = 0, stopped = 0;
	const char *name = argc > 6 ? argv[6] : "OMX.Exynos.AVC.Encoder";
	int64_t bytes = 0, first = -1, last = 0;
	ACaptureSessionOutputContainer *outputs;
	ACameraCaptureSession *session;
	ACaptureSessionOutput *output;
	ACameraOutputTarget *target;
	ACaptureRequest *request;
	ANativeWindow *window;
	AMediaFormat *format;
	AMediaMuxer *muxer;
	AMediaCodec *codec;
	ACameraDevice *dev;
	double t0, end;

	setvbuf(stdout, NULL, _IOLBF, 0);
	if (argc < 6) {
		printf("usage: vidrec CAMERA WIDTH HEIGHT SECONDS OUT.mp4 [ENCODER]\n");
		return 2;
	}
	/* The camera and media services fetch picture buffers from this process over binder. */
	if (pool)
		pool();
	w = atoi(argv[2]);
	h = atoi(argv[3]);
	secs = atoi(argv[4]);

	codec = AMediaCodec_createCodecByName(name);
	if (!codec) {
		printf("VIDREC FAIL no encoder %s\n", name);
		return 1;
	}
	format = AMediaFormat_new();
	AMediaFormat_setString(format, AMEDIAFORMAT_KEY_MIME, "video/avc");
	AMediaFormat_setInt32(format, AMEDIAFORMAT_KEY_WIDTH, w);
	AMediaFormat_setInt32(format, AMEDIAFORMAT_KEY_HEIGHT, h);
	AMediaFormat_setInt32(format, AMEDIAFORMAT_KEY_COLOR_FORMAT, 0x7f000789); /* surface */
	AMediaFormat_setInt32(format, AMEDIAFORMAT_KEY_BIT_RATE, w >= 3840 ? 35000000 : 17000000);
	AMediaFormat_setInt32(format, AMEDIAFORMAT_KEY_FRAME_RATE, 30);
	AMediaFormat_setInt32(format, AMEDIAFORMAT_KEY_I_FRAME_INTERVAL, 1);
	TRY(AMediaCodec_configure(codec, format, NULL, NULL, AMEDIACODEC_CONFIGURE_FLAG_ENCODE));
	TRY(AMediaCodec_createInputSurface(codec, &window));
	TRY(AMediaCodec_start(codec));
	printf("VIDREC encoder %s started, %dx%d\n", name, w, h);

	fd = open(argv[5], O_CREAT | O_TRUNC | O_RDWR, 0644);
	muxer = fd < 0 ? NULL : AMediaMuxer_new(fd, AMEDIAMUXER_OUTPUT_FORMAT_MPEG_4);
	if (!muxer) {
		printf("VIDREC FAIL cannot write %s\n", argv[5]);
		return 1;
	}

	TRY(ACameraManager_openCamera(ACameraManager_create(), argv[1], &dev_cb, &dev));
	TRY(ACaptureSessionOutputContainer_create(&outputs));
	TRY(ACaptureSessionOutput_create(window, &output));
	ACaptureSessionOutputContainer_add(outputs, output);
	TRY(ACameraDevice_createCaptureSession(dev, outputs, &ses_cb, &session));
	TRY(ACameraDevice_createCaptureRequest(dev, TEMPLATE_RECORD, &request));
	TRY(ACameraOutputTarget_create(window, &target));
	ACaptureRequest_addTarget(request, target);
	TRY(ACameraCaptureSession_setRepeatingRequest(session, &cap_cb, 1, &request, NULL));

	t0 = now();
	end = t0 + secs;
	while (!eos && now() < end + 5) {
		AMediaCodecBufferInfo info;
		ssize_t i;

		if (!stopped && now() >= end) {
			ACameraCaptureSession_stopRepeating(session);
			TRY(AMediaCodec_signalEndOfInputStream(codec));
			stopped = 1;
		}
		i = AMediaCodec_dequeueOutputBuffer(codec, &info, 100000);
		if (i == AMEDIACODEC_INFO_OUTPUT_FORMAT_CHANGED) {
			track = AMediaMuxer_addTrack(muxer, AMediaCodec_getOutputFormat(codec));
			TRY(AMediaMuxer_start(muxer));
			printf("VIDREC stream header after %.2f s\n", now() - t0);
		} else if (i >= 0) {
			uint8_t *data = AMediaCodec_getOutputBuffer(codec, i, NULL);

			if (info.size > 0 && track >= 0 && !(info.flags & AMEDIACODEC_BUFFER_FLAG_CODEC_CONFIG)) {
				if (!frames)
					printf("VIDREC first picture after %.2f s, %d bytes\n", now() - t0, info.size);
				AMediaMuxer_writeSampleData(muxer, track, data, &info);
				frames++;
				keys += info.flags & 1;
				bytes += info.size;
				if (first < 0)
					first = info.presentationTimeUs;
				last = info.presentationTimeUs;
			}
			eos = !!(info.flags & AMEDIACODEC_BUFFER_FLAG_END_OF_STREAM);
			AMediaCodec_releaseOutputBuffer(codec, i, false);
		} else if (i != AMEDIACODEC_INFO_TRY_AGAIN_LATER && i != AMEDIACODEC_INFO_OUTPUT_BUFFERS_CHANGED) {
			printf("VIDREC FAIL encoder error %zd\n", i);
			break;
		}
	}
	printf("VIDREC %d pictures, %d key pictures, %.1f pictures/s, %.1f Mbit/s, end of stream %s\n", frames, keys,
	       last > first ? (frames - 1) * 1e6 / (last - first) : 0, last > first ? bytes * 8.0 / (last - first) : 0, eos ? "seen" : "MISSING");
	if (track >= 0)
		AMediaMuxer_stop(muxer);
	AMediaMuxer_delete(muxer);
	close(fd);
	ACameraCaptureSession_close(session);
	ACameraDevice_close(dev);
	AMediaCodec_stop(codec);
	AMediaCodec_delete(codec);
	printf("VIDREC failed captures %d, errors %d\n", atomic_load(&failed), atomic_load(&errors));
	track = frames >= secs * 25 - 15 && last > first && (frames - 1) * 1000000LL >= 25 * (last - first) && eos && !atomic_load(&errors);
	printf("VIDREC %s\n", track ? "PASS" : "FAIL");
	return !track;
}
