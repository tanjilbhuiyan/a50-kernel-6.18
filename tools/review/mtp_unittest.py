#!/usr/bin/env python3
"""M17-R1: the real receive functions of f_mtp.c against a simulated USB host: no byte is lost, whatever the read size.

usage: mtp_unittest.py KERNEL_TREE
"""
from pathlib import Path
import re
import subprocess
import sys
import tempfile

src = (Path(sys.argv[1]) / 'drivers/usb/gadget/function/f_mtp.c').read_text()


def func(name, need=True):
    m = re.search(r'^static [^\n;]*\b%s\([^;{]*\)\n\{.*?^\}\n' % name, src, re.S | re.M)
    assert m or not need, name
    return m[0] if m else ''


dev = re.search(r'^struct mtp_dev \{.*?^\};', src, re.S | re.M)[0]
state = re.search(r'^enum mtp_state \{.*?^\};', src, re.S | re.M)[0]
code = '\n'.join(func(n, n != 'mtp_rx_take') for n in ('mtp_stopped', 'mtp_begin', 'mtp_end', 'mtp_rx_take', 'mtp_receive', 'mtp_read',
                                                       'mtp_receive_file', 'mtp_release'))
head = r'''
#include <assert.h>
#include <errno.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include <sys/types.h>
typedef uint8_t u8; typedef int64_t s64;
#define __user
#define MTP_BULK_LEN 65536
#define MTP_LENGTH_UNKNOWN 0xffffffffLL
#define GFP_KERNEL 0
#define READ_ONCE(x) (x)
#define min(a, b) ((a) < (b) ? (a) : (b))
#define min_t(t, a, b) ((t)(a) < (t)(b) ? (t)(a) : (t)(b))
#define roundup(x, y) ((((x) + (y) - 1) / (y)) * (y))
#define guard(t) (void)
#define scoped_guard(t, l) if (((void)(l), 1))
#define wait_event_interruptible(q, c) ({ (void)(q); (c) ? 0 : -EINTR; })
#define wait_event(q, c) assert(c)
#define mutex_lock_interruptible(m) ({ (void)(m); 0; })
#define mutex_unlock(m) ((void)(m))
#define clear_bit(n, p) ((void)(p))
#define kref_put(r, f) ((void)(r))
typedef int spinlock_t, wait_queue_head_t; struct mutex { int x; }; struct kref { int x; }; struct list_head { int x; };
struct usb_function { int x; }; struct miscdevice { int x; }; struct inode { int x; }; struct file { void *private_data; };
struct usb_ep { unsigned int maxpacket; }; struct usb_request { void *buf; unsigned int length, actual; int status; };
struct mtp_file_range { int fd; loff_t offset; s64 length; };
static int copy_to_user(void *d, const void *s, size_t n) { memcpy(d, s, n); return 0; }
static u8 out[400000]; static size_t written;
static ssize_t kernel_write(struct file *f, const void *b, size_t n, loff_t *pos) { (void)f; memcpy(out + *pos, b, n); *pos += n; written += n; return n; }
static int usb_ep_dequeue(struct usb_ep *e, struct usb_request *r) { (void)e; (void)r; return 0; }
/* the host: transfers of given lengths out of one data stream; each ends with a short or an empty packet */
static u8 data[400000]; static size_t sent, xfer[8]; static int xn, xi; static bool *done;
static int usb_ep_queue(struct usb_ep *ep, struct usb_request *req, int g)
{
	(void)g; assert(req->length <= MTP_BULK_LEN && req->length % ep->maxpacket == 0); req->actual = 0; req->status = 0;
	if (xi >= xn) return -1;	/* nothing more would ever come */
	while (req->actual < req->length) {
		size_t p = min(xfer[xi], ep->maxpacket);

		memcpy((u8 *)req->buf + req->actual, data + sent, p); sent += p; req->actual += p; xfer[xi] -= p;
		if (p < ep->maxpacket) { xi++; break; }
	}
	*done = true;
	return 0;
}
'''
tail = r'''
static u8 buf[MTP_BULK_LEN]; static struct usb_ep ep = { 512 }; static struct usb_request rq = { .buf = buf };
static struct mtp_dev d; static struct file f = { &d };
static void host(int n, size_t a, size_t b, size_t c)
{
	memset(&d, 0, sizeof(d)); d.ep_out = &ep; d.rx_req = &rq; d.state = MTP_READY; done = &d.rx_done;
	xfer[0] = a; xfer[1] = b; xfer[2] = c; xn = n; xi = 0; sent = written = 0; memset(out, 0, sizeof(out));
}
static size_t rd(size_t at, size_t n) { ssize_t r = mtp_read(&f, (char *)out + at, n, NULL); assert(r > 0); return r; }
static int recv_file(loff_t at, s64 n) { struct mtp_file_range r = { 0, at, n }; int ret = mtp_begin(&d); assert(!ret); return mtp_end(&d, mtp_receive_file(&d, &f, &r)); }

static void c_small_reads(void)	/* the same bytes, whatever the read size */
{
	static const size_t size[] = { 1, 7, 12, 100, 511, 512, 513, 1000, 65535, 65536, 100000 };
	for (unsigned int i = 0; i < sizeof(size) / sizeof(*size); i++) {
		size_t got = 0;

		host(1, 3000, 0, 0);
		while (got < 3000) got += rd(got, size[i]);
		assert(got == 3000 && !memcmp(out, data, 3000));
	}
}
static void c_two_commands(void)	/* a short read does not mix two transfers */
{
	host(2, 40, 24, 0); assert(rd(0, 12) == 12 && rd(12, 100) == 28 && rd(40, 100) == 24 && !memcmp(out, data, 64));
}
static void c_file(void)	/* files of all kinds of lengths, read with a declared length */
{
	static const size_t size[] = { 1, 511, 512, 513, 65535, 65536, 65537, 131072, 300000 };
	for (unsigned int i = 0; i < sizeof(size) / sizeof(*size); i++) {
		host(1, size[i], 0, 0); assert(recv_file(0, size[i]) == 0 && written == size[i] && !memcmp(out, data, size[i]));
	}
}
static void c_file_after_header(void)	/* header by a small read, the rest of the same packet belongs to the file */
{
	host(1, 12 + 5000, 0, 0); assert(rd(300000, 12) == 12); assert(recv_file(0, 5000) == 0 && written == 5000 && !memcmp(out, data + 12, 5000));
	host(1, 12 + 70000, 0, 0); assert(rd(300000, 12) == 12); assert(recv_file(0, 70000) == 0 && written == 70000 && !memcmp(out, data + 12, 70000));
}
static void c_file_unknown(void)	/* length unknown: until the short or empty packet */
{
	host(1, 131072, 0, 0); assert(recv_file(0, MTP_LENGTH_UNKNOWN) == 0 && written == 131072);
	host(1, 100001, 0, 0); assert(rd(300000, 12) == 12); assert(recv_file(0, MTP_LENGTH_UNKNOWN) == 0 && written == 99989 && !memcmp(out, data + 12, 99989));
}
static void c_file_short(void)	/* the host sends less than announced */
{
	host(1, 700, 0, 0); assert(recv_file(0, 5000) == 0 && written == 700);
}
static void c_file_too_long(void)	/* more than announced: an error, and the rest does not leak into the next command */
{
	host(2, 1000, 24, 0); assert(recv_file(0, 900) < 0); assert(rd(0, 100) == 24 && !memcmp(out, data + 1000, 24));
}
static void c_new_connection(void)	/* data of an earlier session is dropped */
{
	host(2, 40, 24, 0); assert(rd(0, 12) == 12); mtp_release(NULL, &f); assert(rd(0, 100) == 24 && !memcmp(out, data + 40, 24));
	host(2, 40, 24, 0); assert(rd(0, 12) == 12); d.state = MTP_CANCELED; assert(mtp_read(&f, (char *)out, 100, NULL) == -ECANCELED);
	assert(rd(0, 100) == 24 && !memcmp(out, data + 40, 24));
}
int main(int argc, char **argv)
{
	(void)argc; for (size_t i = 0; i < sizeof(data); i++) data[i] = i * 7 + (i >> 8);
CALLS
	return 2;
}
'''
names = re.findall(r'^static void c_(\w+)\(void\)', tail, re.M)
tail = tail.replace('CALLS', '\n'.join(f'\tif (!strcmp(argv[1], "{n}")) {{ c_{n}(); return 0; }}' for n in names))
bad = 0
with tempfile.TemporaryDirectory() as t:
    c = Path(t) / 't.c'
    c.write_text(head + state + '\n' + dev + '\n' + code + tail)
    subprocess.run(['gcc', '-std=gnu11', '-g', '-Wall', '-Werror', '-Wno-unused-function', '-Wno-unused-value', '-fsanitize=address,undefined',
                    '-fno-sanitize-recover', '-o', f'{t}/t', str(c)], check=True)
    for n in names:
        r = subprocess.run([f'{t}/t', n], capture_output=True, text=True, cwd=t)
        bad += bool(r.returncode)
        print(('ok   ' if not r.returncode else 'FAIL ') + n, r.stderr.strip().split('\n')[0].split(': ', 2)[-1] if r.returncode else '')
print(f'mtp: {len(names) - bad} of {len(names)} cases passed')
sys.exit(1 if bad else 0)
