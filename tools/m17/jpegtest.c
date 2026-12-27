// SPDX-License-Identifier: GPL-2.0
/*
 * Encodes a known picture with the JPEG encoder of the Galaxy A50, the way the
 * camera library does: DMA heap buffers, NV21, JPEG data behind a header area.
 *
 *   jpegtest WIDTH HEIGHT OUT.jpg [THUMB_WIDTH THUMB_HEIGHT THUMB.jpg]
 *
 * The picture: brightness rises from left to right, red-difference from top to
 * bottom, with 16 pixel wide marks. Built with the kernel's nolibc.
 */
#include <linux/videodev2.h>
#include <linux/dma-heap.h>

#define HEADER		4099		/* odd on purpose, like an EXIF header */
#define SEC_QUALITY	(V4L2_CID_JPEG_CLASS_BASE + 20)

static void die(const char *what)
{
	printf("JPEGTEST FAIL %s (errno %d)\n", what, errno);
	exit(1);
}

static unsigned char *buffer(int heap, size_t size, int *fd)
{
	struct dma_heap_allocation_data a = { .len = size, .fd_flags = O_RDWR | O_CLOEXEC };
	void *p;

	if (ioctl(heap, DMA_HEAP_IOCTL_ALLOC, &a) < 0)
		die("heap");
	p = mmap(NULL, size, PROT_READ | PROT_WRITE, MAP_SHARED, a.fd, 0);
	if (p == MAP_FAILED)
		die("mmap");
	*fd = a.fd;
	return p;
}

static void paint(unsigned char *p, unsigned int w, unsigned int h)
{
	unsigned int x, y;

	for (y = 0; y < h; y++)
		for (x = 0; x < w; x++)
			p[y * w + x] = 16 + x * 200 / w + ((x / 16 + y / 16) % 8 == 0 ? 20 : 0);
	p += w * h;
	for (y = 0; y < h / 2; y++)
		for (x = 0; x < w / 2; x++) {
			p[y * w + 2 * x] = 40 + y * 176 / (h / 2);	/* Cr */
			p[y * w + 2 * x + 1] = 128;			/* Cb */
		}
}

static void save(const char *name, const unsigned char *p, size_t len)
{
	int fd = open(name, O_CREAT | O_WRONLY | O_TRUNC, 0644);

	if (fd < 0)
		die("open output");
	while (len) {
		ssize_t n = write(fd, p, len > 65536 ? 65536 : len);

		if (n <= 0)
			die("write output");
		p += n;
		len -= n;
	}
	close(fd);
}

int main(int argc, char **argv)
{
	struct v4l2_capability cap = {};
	struct v4l2_format f = {};
	struct v4l2_ext_control c[3] = {};
	struct v4l2_ext_controls cs = { .ctrl_class = V4L2_CTRL_CLASS_JPEG, .count = 3, .controls = c };
	struct v4l2_requestbuffers rb = { .count = 1, .memory = V4L2_MEMORY_DMABUF };
	struct v4l2_plane sp[2] = {}, dp[2] = {};
	struct v4l2_buffer sb = {}, db = {};
	unsigned int w, h, tw = 0, th = 0, planes = 1, i, run;
	size_t ssize, tsize = 0, dsize;
	unsigned char *src, *dst, *tsrc = NULL, *tdst = NULL;
	int v, heap, sfd, dfd, tsfd = -1, tdfd = -1, type;

	if (argc != 4 && argc != 7) {
		printf("usage: jpegtest WIDTH HEIGHT OUT.jpg [THUMB_WIDTH THUMB_HEIGHT THUMB.jpg]\n");
		return 2;
	}
	w = atoi(argv[1]);
	h = atoi(argv[2]);
	if (argc == 7) {
		tw = atoi(argv[4]);
		th = atoi(argv[5]);
		planes = 2;
	}

	v = open("/dev/video12", O_RDWR);
	if (v < 0)
		die("open /dev/video12");
	if (ioctl(v, VIDIOC_QUERYCAP, &cap) < 0)
		die("querycap");
	printf("JPEGTEST %s, device caps %x\n", (char *)cap.card, cap.device_caps);

	heap = open("/dev/dma_heap/system", O_RDONLY);
	if (heap < 0)
		die("open heap");
	ssize = (size_t)w * h * 3 / 2;
	dsize = ssize + 65536;
	src = buffer(heap, ssize, &sfd);
	dst = buffer(heap, dsize, &dfd);
	paint(src, w, h);
	if (planes == 2) {
		tsize = (size_t)tw * th * 3 / 2;
		tsrc = buffer(heap, tsize, &tsfd);
		tdst = buffer(heap, tsize + 65536, &tdfd);
		paint(tsrc, tw, th);
	}

	f.type = V4L2_BUF_TYPE_VIDEO_OUTPUT_MPLANE;
	f.fmt.pix_mp.width = tw << 16 | w;
	f.fmt.pix_mp.height = th << 16 | h;
	f.fmt.pix_mp.pixelformat = V4L2_PIX_FMT_NV21;
	f.fmt.pix_mp.num_planes = 1;
	if (ioctl(v, VIDIOC_S_FMT, &f) < 0)
		die("format of the picture");
	f.type = V4L2_BUF_TYPE_VIDEO_CAPTURE_MPLANE;
	f.fmt.pix_mp.pixelformat = V4L2_PIX_FMT_JPEG;
	if (ioctl(v, VIDIOC_S_FMT, &f) < 0)
		die("format of the JPEG");

	c[0].id = V4L2_CID_JPEG_COMPRESSION_QUALITY;
	c[0].value = 96;
	c[1].id = V4L2_CID_JPEG_CHROMA_SUBSAMPLING;
	c[1].value = V4L2_JPEG_CHROMA_SUBSAMPLING_420;
	c[2].id = SEC_QUALITY;
	c[2].value = 70;
	if (ioctl(v, VIDIOC_S_EXT_CTRLS, &cs) < 0)
		die("controls");

	rb.type = V4L2_BUF_TYPE_VIDEO_OUTPUT_MPLANE;
	if (ioctl(v, VIDIOC_REQBUFS, &rb) < 0)
		die("picture buffers");
	rb.type = V4L2_BUF_TYPE_VIDEO_CAPTURE_MPLANE;
	rb.count = 1;
	if (ioctl(v, VIDIOC_REQBUFS, &rb) < 0)
		die("JPEG buffers");
	for (type = V4L2_BUF_TYPE_VIDEO_CAPTURE_MPLANE; type <= V4L2_BUF_TYPE_VIDEO_OUTPUT_MPLANE; type++)
		if (ioctl(v, VIDIOC_STREAMON, &type) < 0)
			die("streamon");

	/* twice with the same buffers: the second run shows stale caches */
	for (run = 0; run < 2; run++) {
		struct timespec a, b;
		size_t len;

		for (i = 0; i < HEADER; i++)
			dst[i] = i + run;

		sp[0].m.fd = sfd;
		sp[0].length = sp[0].bytesused = ssize;
		sp[1].m.fd = tsfd;
		sp[1].length = sp[1].bytesused = tsize;
		dp[0].m.fd = dfd;
		dp[0].length = dsize - HEADER;
		dp[0].data_offset = HEADER;
		dp[1].m.fd = tdfd;
		dp[1].length = tsize + 65536;

		sb.type = V4L2_BUF_TYPE_VIDEO_OUTPUT_MPLANE;
		db.type = V4L2_BUF_TYPE_VIDEO_CAPTURE_MPLANE;
		sb.memory = db.memory = V4L2_MEMORY_DMABUF;
		sb.length = db.length = planes;
		sb.m.planes = sp;
		db.m.planes = dp;

		clock_gettime(CLOCK_MONOTONIC, &a);
		if (ioctl(v, VIDIOC_QBUF, &sb) < 0)
			die("queue the picture");
		if (ioctl(v, VIDIOC_QBUF, &db) < 0)
			die("queue the JPEG");
		if (ioctl(v, VIDIOC_DQBUF, &sb) < 0 || ioctl(v, VIDIOC_DQBUF, &db) < 0)
			die("wait");
		clock_gettime(CLOCK_MONOTONIC, &b);
		if ((sb.flags | db.flags) & V4L2_BUF_FLAG_ERROR)
			die("the encoder reported an error");

		len = dp[0].bytesused;
		printf("JPEGTEST run %u: %u bytes, thumbnail %u, %d ms\n", run, dp[0].bytesused,
		       planes == 2 ? dp[1].bytesused : 0,
		       (int)((b.tv_sec - a.tv_sec) * 1000 + (b.tv_nsec - a.tv_nsec) / 1000000));
		for (i = 0; i < HEADER; i++)
			if (dst[i] != (unsigned char)(i + run)) {
				printf("JPEGTEST FAIL header byte %u changed\n", i);
				return 1;
			}
		if (dst[HEADER] != 0xff || dst[HEADER + 1] != 0xd8 ||
		    dst[HEADER + len - 2] != 0xff || dst[HEADER + len - 1] != 0xd9)
			printf("JPEGTEST note: start %02x%02x end %02x%02x\n", dst[HEADER], dst[HEADER + 1],
			       dst[HEADER + len - 2], dst[HEADER + len - 1]);
		if (run) {
			save(argv[3], dst + HEADER, len);
			if (planes == 2)
				save(argv[6], tdst, dp[1].bytesused);
		} else {
			/* the second JPEG must differ, or it is the old one from the cache */
			for (i = 0; i < w * h; i++)
				src[i] = 255 - src[i];
		}
	}
	printf("JPEGTEST ok\n");
	return 0;
}
