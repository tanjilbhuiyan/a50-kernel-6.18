// SPDX-License-Identifier: GPL-2.0
/*
 * First checks for the Exynos9610 camera driver on the Galaxy A50.
 *
 *   camtest nodes            open, identify and close every camera video node
 *   camtest sensor POSITION  power one camera, read its chip ID over I2C
 *   camtest chain            open the picture pipeline (loads the camera library)
 *   camtest all              everything above
 *
 * Positions: 0 rear main, 1 front, 2 rear depth, 4 rear wide.
 * Built with the kernel's nolibc, no other files needed.
 */
#include <linux/videodev2.h>

#define INPUT(position, vindex)	((position) << 16 | (vindex) << 8 | 1 << 4 | 1)
#define VIDEO_30S	10
#define VIDEO_SS0	1
#define NODE_BASE	100

static int fails;

static void report(const char *what, int nr, int err)
{
	printf("CAMTEST %s %d: %s", what, nr, err ? "FAIL" : "ok");
	if (err)
		printf(" (errno %d)", err);
	printf("\n");
	if (err)
		fails++;
}

static int open_node(int nr)
{
	char path[32];

	snprintf(path, sizeof(path), "/dev/video%d", nr);
	return open(path, O_RDWR);
}

static void test_nodes(void)
{
	struct v4l2_capability cap;
	int nr, fd, count = 0;

	for (nr = NODE_BASE; nr < 256; nr++) {
		fd = open_node(nr);
		if (fd < 0) {
			if (errno != ENOENT)
				report("open", nr, errno);
			continue;
		}
		count++;
		memset(&cap, 0, sizeof(cap));
		if (ioctl(fd, VIDIOC_QUERYCAP, &cap))
			report("querycap", nr, errno);
		if (close(fd))
			report("close", nr, errno);
	}
	printf("CAMTEST nodes opened: %d\n", count);
	if (!count)
		fails++;
}

static void test_sensor(int position)
{
	/* rear main, front, rear depth, -, rear wide -> sensor device */
	static const int device[] = { 0, 1, 2, -1, 3 };
	int input, fd, nr;

	if (position < 0 || position > 4 || device[position] < 0) {
		report("sensor", position, EINVAL);
		return;
	}
	nr = NODE_BASE + VIDEO_SS0 + device[position];
	fd = open_node(nr);
	if (fd < 0) {
		report("sensor open", position, errno);
		return;
	}
	input = INPUT(position, VIDEO_SS0 + device[position]);
	report("sensor power and ID", position,
	       ioctl(fd, VIDIOC_S_INPUT, &input) ? errno : 0);
	report("sensor close", position, close(fd) ? errno : 0);
}

static void test_chain(void)
{
	int fd = open_node(NODE_BASE + VIDEO_30S);

	if (fd < 0) {
		report("chain open", 0, errno);
		return;
	}
	report("chain open", 0, 0);
	report("chain close", 0, close(fd) ? errno : 0);
}

int main(int argc, char **argv)
{
	const char *mode = argc > 1 ? argv[1] : "all";
	int all = !strcmp(mode, "all");

	if (all || !strcmp(mode, "nodes"))
		test_nodes();
	if (!strcmp(mode, "sensor") && argc > 2)
		test_sensor(atoi(argv[2]));
	if (all) {
		test_sensor(0);
		test_sensor(1);
		test_sensor(2);
		test_sensor(4);
	}
	if (all || !strcmp(mode, "chain"))
		test_chain();
	printf("CAMTEST result: %s\n", fails ? "FAIL" : "PASS");
	return !!fails;
}
