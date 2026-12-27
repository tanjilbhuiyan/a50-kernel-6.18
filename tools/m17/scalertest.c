// SPDX-License-Identifier: GPL-2.0
/*
 * Scales a known picture with the image scaler of the Galaxy A50 the way the
 * camera library does (NV21, source from user memory) and checks the result.
 *
 *   scalertest WIDTH HEIGHT OUT_WIDTH OUT_HEIGHT [nv21|rgba [ROTATE [hflip]]]
 *
 * The picture: brightness rises from left to right, red-difference from top to
 * bottom, blue-difference falls from left to right. Built with the kernel's
 * nolibc.
 */
#include <linux/videodev2.h>
#include <linux/dma-heap.h>

#define ONE	4096

static void die(const char *what)
{
	printf("SCALERTEST FAIL %s (errno %d)\n", what, errno);
	exit(1);
}

/* colours at a place of the picture, u and v from 0 to ONE */
static int luma(int u, int v)	{ (void)v; return 30 + u * 190 / ONE; }
static int cr(int u, int v)	{ (void)u; return 90 + v * 80 / ONE; }
static int cb(int u, int v)	{ (void)v; return 160 - u * 70 / ONE; }

static int clamp8(int x)	{ return x < 0 ? 0 : x > 255 ? 255 : x; }

struct diff { const char *name; int max; long sum, n; };

static void count(struct diff *d, int is, int want)
{
	int x = is > want ? is - want : want - is;

	if (x > d->max)
		d->max = x;
	d->sum += x;
	d->n++;
}

/* output place to source place, both 0 to ONE: turn back, then flip back */
static void source_place(int x, int y, int rotate, int hflip, int *u, int *v)
{
	switch (rotate) {
	case 90:	*u = y; *v = ONE - x; break;
	case 180:	*u = ONE - x; *v = ONE - y; break;
	case 270:	*u = ONE - y; *v = x; break;
	default:	*u = x; *v = y; break;
	}
	if (hflip)
		*u = ONE - *u;
}

int main(int argc, char **argv)
{
	struct v4l2_capability cap = {};
	struct v4l2_format f = {};
	struct v4l2_control ctrl = {};
	struct v4l2_requestbuffers rb = { .count = 1 };
	struct dma_heap_allocation_data a = { .fd_flags = O_RDWR | O_CLOEXEC };
	struct v4l2_plane sp = {}, dp = {};
	struct v4l2_buffer sb = {}, db = {};
	struct diff d[3] = { { .name = "Y/R" }, { .name = "Cr/G" }, { .name = "Cb/B" } };
	unsigned int w, h, ow, oh, x, y, i, run;
	int rgba, rotate = 0, hflip, v, heap, type, bad = 0;
	size_t ssize, dsize;
	unsigned char *src, *dst;

	if (argc < 5) {
		printf("usage: scalertest WIDTH HEIGHT OUT_WIDTH OUT_HEIGHT [nv21|rgba [ROTATE [hflip]]]\n");
		return 2;
	}
	w = atoi(argv[1]);
	h = atoi(argv[2]);
	ow = atoi(argv[3]);
	oh = atoi(argv[4]);
	rgba = argc > 5 && !strcmp(argv[5], "rgba");
	if (argc > 6)
		rotate = atoi(argv[6]);
	hflip = argc > 7;

	v = open("/dev/video50", O_RDWR);
	if (v < 0)
		die("open /dev/video50");
	if (ioctl(v, VIDIOC_QUERYCAP, &cap) < 0)
		die("querycap");

	f.type = V4L2_BUF_TYPE_VIDEO_OUTPUT_MPLANE;
	f.fmt.pix_mp.width = w;
	f.fmt.pix_mp.height = h;
	f.fmt.pix_mp.pixelformat = V4L2_PIX_FMT_NV21;
	f.fmt.pix_mp.num_planes = 1;
	if (ioctl(v, VIDIOC_S_FMT, &f) < 0)
		die("source format");
	if (f.fmt.pix_mp.width != w || f.fmt.pix_mp.height != h)
		die("source size changed");
	ssize = f.fmt.pix_mp.plane_fmt[0].sizeimage;

	memset(&f, 0, sizeof(f));
	f.type = V4L2_BUF_TYPE_VIDEO_CAPTURE_MPLANE;
	f.fmt.pix_mp.width = ow;
	f.fmt.pix_mp.height = oh;
	f.fmt.pix_mp.pixelformat = rgba ? V4L2_PIX_FMT_RGB32 : V4L2_PIX_FMT_NV21;
	f.fmt.pix_mp.num_planes = 1;
	if (ioctl(v, VIDIOC_S_FMT, &f) < 0)
		die("output format");
	if (f.fmt.pix_mp.width != ow || f.fmt.pix_mp.height != oh)
		die("output size changed");
	dsize = f.fmt.pix_mp.plane_fmt[0].sizeimage;

	ctrl.id = V4L2_CID_ROTATE;
	ctrl.value = rotate;
	if (ioctl(v, VIDIOC_S_CTRL, &ctrl) < 0)
		die("rotate");
	ctrl.id = V4L2_CID_HFLIP;
	ctrl.value = hflip;
	if (ioctl(v, VIDIOC_S_CTRL, &ctrl) < 0)
		die("flip");

	src = mmap(NULL, ssize, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANONYMOUS, -1, 0);
	if (src == MAP_FAILED)
		die("source memory");
	for (y = 0; y < h; y++)
		for (x = 0; x < w; x++)
			src[y * w + x] = luma(x * ONE / w, 0);
	for (y = 0; y < h / 2; y++)
		for (x = 0; x < w / 2; x++) {
			src[(h + y) * w + 2 * x] = cr(0, y * ONE / (h / 2));
			src[(h + y) * w + 2 * x + 1] = cb(x * ONE / (w / 2), 0);
		}

	heap = open("/dev/dma_heap/system", O_RDONLY);
	a.len = dsize;
	if (heap < 0 || ioctl(heap, DMA_HEAP_IOCTL_ALLOC, &a) < 0)
		die("output memory");
	dst = mmap(NULL, dsize, PROT_READ | PROT_WRITE, MAP_SHARED, a.fd, 0);
	if (dst == MAP_FAILED)
		die("output map");

	rb.type = V4L2_BUF_TYPE_VIDEO_OUTPUT_MPLANE;
	rb.memory = V4L2_MEMORY_USERPTR;
	if (ioctl(v, VIDIOC_REQBUFS, &rb) < 0)
		die("source buffers");
	rb.type = V4L2_BUF_TYPE_VIDEO_CAPTURE_MPLANE;
	rb.memory = V4L2_MEMORY_DMABUF;
	rb.count = 1;
	if (ioctl(v, VIDIOC_REQBUFS, &rb) < 0)
		die("output buffers");
	for (type = V4L2_BUF_TYPE_VIDEO_CAPTURE_MPLANE; type <= V4L2_BUF_TYPE_VIDEO_OUTPUT_MPLANE; type++)
		if (ioctl(v, VIDIOC_STREAMON, &type) < 0)
			die("streamon");

	/* twice with the same buffers: the second run shows stale caches */
	for (run = 0; run < 2; run++) {
		struct timespec t0, t1;

		for (i = 0; i < dsize; i++)
			dst[i] = 0xa5 + run;

		sp.m.userptr = (unsigned long)src;
		sp.length = sp.bytesused = ssize;
		dp.m.fd = a.fd;
		dp.length = dsize;
		sb.type = V4L2_BUF_TYPE_VIDEO_OUTPUT_MPLANE;
		db.type = V4L2_BUF_TYPE_VIDEO_CAPTURE_MPLANE;
		sb.memory = V4L2_MEMORY_USERPTR;
		db.memory = V4L2_MEMORY_DMABUF;
		sb.length = db.length = 1;
		sb.m.planes = &sp;
		db.m.planes = &dp;

		clock_gettime(CLOCK_MONOTONIC, &t0);
		if (ioctl(v, VIDIOC_QBUF, &sb) < 0)
			die("queue source");
		if (ioctl(v, VIDIOC_QBUF, &db) < 0)
			die("queue output");
		if (ioctl(v, VIDIOC_DQBUF, &db) < 0 || ioctl(v, VIDIOC_DQBUF, &sb) < 0)
			die("dequeue");
		clock_gettime(CLOCK_MONOTONIC, &t1);
		if ((sb.flags | db.flags) & V4L2_BUF_FLAG_ERROR)
			die("the driver reports an error");

		for (i = 0; i < 3; i++)
			d[i].max = d[i].sum = d[i].n = 0;
		for (y = 0; y < oh; y++)
			for (x = 0; x < ow; x++) {
				int u, s, c, r, b, chroma = !(x & 1) && !(y & 1);
				unsigned char *p;

				source_place((2 * x + 1) * ONE / (2 * ow), (2 * y + 1) * ONE / (2 * oh),
					     rotate, hflip, &u, &s);
				if (!rgba) {
					count(&d[0], dst[y * ow + x], luma(u, s));
					p = dst + (oh + y / 2) * ow + x;
					if (chroma) {
						count(&d[1], p[0], cr(u, s));
						count(&d[2], p[1], cb(u, s));
					}
					continue;
				}
				p = dst + (y * ow + x) * 4;
				c = 298 * (luma(u, s) - 16);
				r = cr(u, s) - 128;
				b = cb(u, s) - 128;
				count(&d[0], p[0], clamp8((c + 409 * r) >> 8));
				count(&d[1], p[1], clamp8((c - 208 * r - 100 * b) >> 8));
				count(&d[2], p[2], clamp8((c + 516 * b) >> 8));
			}
		printf("SCALERTEST %ux%u to %ux%u %s rotate %d flip %d: %ld us, used %u of %lu, difference",
		       w, h, ow, oh, rgba ? "RGBA" : "NV21", rotate, hflip,
		       (long)(t1.tv_sec - t0.tv_sec) * 1000000 + (long)(t1.tv_nsec - t0.tv_nsec) / 1000,
		       dp.bytesused, (unsigned long)dsize);
		for (i = 0; i < 3; i++) {
			printf(" %s max %d mean %ld/100", d[i].name, d[i].max, d[i].sum * 100 / d[i].n);
			if (d[i].max > 12 || d[i].sum * 100 / d[i].n > 300)
				bad = 1;
		}
		printf("\n");
	}
	printf("SCALERTEST %s\n", bad ? "FAIL picture is wrong" : "PASS");
	return bad;
}
