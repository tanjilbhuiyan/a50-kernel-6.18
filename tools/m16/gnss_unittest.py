#!/usr/bin/env python3
"""Host test of the message queues in exynos9610-gnss.c: the driver's own ring, RX and TX functions, compiled with stubs.

  python3 -I tools/m16/gnss_unittest.py [KERNEL_TREE]
"""
from pathlib import Path
import re
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[2]
tree = Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT / "src/m16/gnss-kernel"
src = (tree / "drivers/misc/gnss_if/exynos9610-gnss.c").read_text()


def func(name):
    m = re.search(r"^static [^\n;]*\b%s\([^;{]*\)\n\{.*?^\}\n" % name, src, re.S | re.M)
    assert m, name
    return m.group(0)


defs = "\n".join(re.findall(r"^#define (?:GNSS_IPC_|GNSS_RXQ_|GNSS_TXQ_|TX_MSG|FRAME_|GNSS_MAX_RXQ|INT_IPC).*$", src, re.M))
regs = re.search(r"^enum gnss_shm_reg \{.*?^\};", src, re.S | re.M).group(0)
hdr = re.search(r"^struct gnss_frame_hdr \{.*?^\} __packed;", src, re.S | re.M).group(0)
code = "\n".join(func(n) for n in ("gnss_reg_read", "gnss_reg_write", "gnss_ring_read", "gnss_ring_write",
                                   "gnss_rx_work", "gnss_tx_space", "gnss_write"))
STUB = r"""
#include <assert.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/types.h>
typedef uint8_t u8; typedef uint16_t u16; typedef uint32_t u32; typedef u16 __le16;
#define __packed __attribute__((packed))
#define __user
#define U16_MAX 0xffff
#define EINVAL 22
#define ENOMEM 12
#define EFAULT 14
#define ETIMEDOUT 110
#define GFP_KERNEL 0
#define MCU_GNSS 1
#define min(a, b) ((a) < (b) ? (a) : (b))
#define ALIGN(x, a) (((x) + (a) - 1) & ~((a) - 1))
#define READ_ONCE(x) (*(volatile __typeof__(x) *)&(x))
#define WRITE_ONCE(x, v) (*(volatile __typeof__(x) *)&(x) = (v))
#define le16_to_cpu(x) (x)
#define cpu_to_le16(x) (x)
#define dma_rmb() ((void)0)
#define dma_wmb() ((void)0)
#define container_of(p, t, m) ((t *)((char *)(p) - __builtin_offsetof(t, m)))
static int errs, wakes, irqs;
#define dev_err_ratelimited(d, ...) (errs++)
#define wake_up(q) (wakes++)
#define mbox_set_interrupt(id, n) (irqs++)
#define mutex_lock(m) ((void)0)
#define mutex_unlock(m) ((void)0)
#define atomic_read(p) (*(p))
#define kzalloc(n, f) calloc(1, n)
#define kfree free
#define copy_from_user(d, s, n) (memcpy(d, s, n), 0)
static void (*after_check)(void);	/* the other side changes something right after the check */
#define read_poll_timeout(op, val, cond, s, t, b, arg...) ({ (val) = op(arg); if (after_check) after_check(); (cond) ? 0 : -ETIMEDOUT; })
struct sk_buff { u32 len; u8 *data; struct sk_buff *next; };
struct sk_buff_head { struct sk_buff *head, **tail; int n; };
static struct sk_buff *alloc_skb(u32 n, int f) { struct sk_buff *s = calloc(1, sizeof(*s)); s->data = malloc(n); return s; }
static void *skb_put(struct sk_buff *s, u32 n) { s->len += n; return s->data; }
static void kfree_skb(struct sk_buff *s) { if (s) { free(s->data); free(s); } }
#define skb_queue_len(q) ((q)->n)
static void skb_queue_tail(struct sk_buff_head *q, struct sk_buff *s) { *q->tail = s; q->tail = &s->next; q->n++; }
static struct sk_buff *skb_dequeue(struct sk_buff_head *q) { struct sk_buff *s = q->head; if (s) { q->head = s->next; if (!q->head) q->tail = &q->head; q->n--; } return s; }
struct work_struct { int x; };
struct file { void *private_data; };
"""
TEST = r"""
struct gnss { void *dev; void *rxq, *txq; u32 *regs; struct work_struct rx_work; struct sk_buff_head rx_skbs;
	int wq, opened, tx_lock; u16 frame_seq; u8 ch_seq; };
"""
MAIN = r"""
static u8 *area; static struct gnss g;
static void reset(u32 rx, u32 tx)
{
	memset(area, 0, GNSS_IPC_SIZE);
	g.regs[SHM_RX_HEAD] = g.regs[SHM_RX_TAIL] = rx; g.regs[SHM_TX_HEAD] = g.regs[SHM_TX_TAIL] = tx;
	while (g.rx_skbs.n) kfree_skb(skb_dequeue(&g.rx_skbs));
	errs = wakes = irqs = 0; g.opened = 1;
}
/* the GNSS side */
static void peer_send(const u8 *d, u32 n)
{
	struct gnss_frame_hdr h = { .magic = FRAME_MAGIC, .cfg = FRAME_CFG_SINGLE, .len = sizeof(h) + n };
	u32 head = g.regs[SHM_RX_HEAD], total = (sizeof(h) + n + 3) & ~3u, i;
	for (i = 0; i < total; i++)
		((u8 *)g.rxq)[(head + i) % GNSS_RXQ_SIZE] = i < sizeof(h) ? ((u8 *)&h)[i] : i < sizeof(h) + n ? d[i - sizeof(h)] : 0xee;
	g.regs[SHM_RX_HEAD] = (head + total) % GNSS_RXQ_SIZE;
}
static u32 wild; static void change_head(void) { g.regs[SHM_TX_HEAD] = wild; }
static void expect(const u8 *d, u32 n)
{
	struct sk_buff *s = skb_dequeue(&g.rx_skbs);
	assert(s && s->len == n && !memcmp(s->data, d, n)); kfree_skb(s);
}
int main(void)
{
	static u8 d[70000]; u32 i, n, start; struct file f = { &g };
	area = aligned_alloc(4096, GNSS_IPC_SIZE + 4096);
	memset(area + GNSS_IPC_SIZE, 0x5a, 4096);
	g.rxq = area; g.txq = area + GNSS_RXQ_SIZE; g.regs = (u32 *)((u8 *)g.txq + GNSS_TXQ_SIZE); g.rx_skbs.tail = &g.rx_skbs.head;
	assert((u8 *)(g.regs + 32) == area + GNSS_IPC_SIZE && sizeof(struct gnss_frame_hdr) == 12);
	for (i = 0; i < sizeof(d); i++) d[i] = i * 7 + (i >> 8);
	/* RX: every payload size 1..64 across the wrap point, three frames per interrupt */
	for (start = GNSS_RXQ_SIZE - 160; start < GNSS_RXQ_SIZE; start += 4)
		for (n = 1; n <= 64; n++) {
			reset(start, 0);
			peer_send(d, n); peer_send(d + 5, n + 1); peer_send(d + 9, 3);
			gnss_rx_work(&g.rx_work);
			expect(d, n); expect(d + 5, n + 1); expect(d + 9, 3);
			assert(!g.rx_skbs.n && !errs && wakes == 1 && g.regs[SHM_RX_TAIL] == g.regs[SHM_RX_HEAD]);
		}
	/* RX errors: bad magic, length below the header, length past the data, wild pointers; the next frame still works */
	for (i = 0; i < 3; i++) {
		struct gnss_frame_hdr *h;
		reset(400, 0); h = (void *)((u8 *)g.rxq + 400); peer_send(d, 40);
		if (i == 0) h->magic = 0x1234; else if (i == 1) h->len = 4; else h->len = 5000;
		gnss_rx_work(&g.rx_work);
		assert(errs == 1 && !g.rx_skbs.n && g.regs[SHM_RX_TAIL] == g.regs[SHM_RX_HEAD]);
		peer_send(d, 9); gnss_rx_work(&g.rx_work); expect(d, 9);
	}
	reset(0, 0); g.regs[SHM_RX_HEAD] = 0xffffffff; gnss_rx_work(&g.rx_work); assert(errs == 1 && !g.rx_skbs.n);
	/* RX with nobody listening: consumed, not queued */
	reset(0, 0); g.opened = 0; peer_send(d, 9); gnss_rx_work(&g.rx_work); assert(!g.rx_skbs.n && g.regs[SHM_RX_TAIL] == 24);
	/* TX: sizes across the wrap, checked as the GNSS reads them */
	for (start = GNSS_TXQ_SIZE - 80; start < GNSS_TXQ_SIZE; start += 4)
		for (n = 1; n <= 64; n++) {
			struct gnss_frame_hdr h; u8 b[80];
			reset(0, start);
			assert(gnss_write(&f, (char *)d, n, NULL) == (ssize_t)n);
			for (i = 0; i < 12 + n; i++) b[i] = ((u8 *)g.txq)[(start + i) % GNSS_TXQ_SIZE];
			memcpy(&h, b, 12);
			assert(h.magic == 0xabcd && h.cfg == 0xc000 && h.len == 12 + n && !memcmp(b + 12, d, n));
			assert(g.regs[SHM_TX_HEAD] == (start + ((12 + n + 3) & ~3u)) % GNSS_TXQ_SIZE && irqs == 1);
			assert(g.regs[SHM_TX_MSG] == 0x82);
		}
	/* TX: fills up without overrunning the tail, then recovers; bad sizes refused */
	reset(0, 0);
	for (n = 0; gnss_write(&f, (char *)d, 1000, NULL) == 1000; n++) ;
	assert(n == (GNSS_TXQ_SIZE - 1) / 1012 && errs == 1 && irqs == (int)n);
	g.regs[SHM_TX_TAIL] = g.regs[SHM_TX_HEAD]; assert(gnss_write(&f, (char *)d, 1000, NULL) == 1000);
	assert(gnss_write(&f, (char *)d, 0, NULL) == -EINVAL && gnss_write(&f, (char *)d, 65524, NULL) == -EINVAL);
	assert(gnss_write(&f, (char *)d, 65523, NULL) == 65523);
	/* TX: the head changes between the check and the copy: the checked position counts */
	for (i = 0; i < 2; i++) {
		reset(0, 100); wild = i ? 0xfffffff0 : 8; after_check = change_head;
		assert(gnss_write(&f, (char *)d, 40, NULL) == 40); after_check = NULL;
		assert(g.regs[SHM_TX_HEAD] == 152 && !memcmp((u8 *)g.txq + 112, d, 40));
	}
	for (i = 0; i < 4096; i++) assert(area[GNSS_IPC_SIZE + i] == 0x5a);
	puts("gnss queue tests passed"); return 0;
}
"""
with tempfile.TemporaryDirectory() as tmp:
    c = Path(tmp) / "t.c"
    c.write_text(STUB + defs + "\n" + regs + "\n" + hdr + TEST + code + MAIN)
    subprocess.run(["cc", "-O1", "-g", "-Wall", "-Wno-unused", "-fsanitize=address,undefined", "-fno-sanitize-recover",
                    "-o", f"{tmp}/t", str(c)], check=True)
    subprocess.run([f"{tmp}/t"], check=True, env={"ASAN_OPTIONS": "detect_leaks=0"})
