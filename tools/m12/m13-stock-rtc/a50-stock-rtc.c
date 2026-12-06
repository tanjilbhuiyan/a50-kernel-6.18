// SPDX-License-Identifier: GPL-2.0
/* Diagnostic for the stock Galaxy A50 ACPM PMIC channel. SRAM reads only. */
#include <linux/init.h>
#include <linux/io.h>
#include <linux/kernel.h>
#include <linux/module.h>

#define ACPM_SRAM_BASE	0x02039000
#define ACPM_SRAM_SIZE	0x15000
#define ACPM_INIT_DATA	0x6f00
#define ACPM_CHANNELS	0x08
#define ACPM_AP_COUNT	0x18
#define ACPM_CH_SIZE	0x48
#define PMIC_CH		2
#define RTC_BANK	2

/* Firmware descriptors name the directions from the firmware's side. */
#define CH_AP_TX	0x10
#define CH_AP_RX	0x28
#define CH_QLEN		0x34
#define CH_MLEN		0x38
#define MSG_SIZE	16
#define MAX_QLEN	32

struct queue_layout {
	u32 rear;
	u32 front;
	u32 data;
};

static void __iomem *sram;

static bool valid_range(u32 offset, u32 size)
{
	return IS_ALIGNED(offset, sizeof(u32)) && offset < ACPM_SRAM_SIZE &&
	       size <= ACPM_SRAM_SIZE - offset;
}

static void dump_queue(const char *phase, const char *direction,
		       void __iomem *descriptor, u32 length)
{
	struct queue_layout queue = {
		.rear = readl(descriptor),
		.front = readl(descriptor + 4),
		.data = readl(descriptor + 8),
	};
	u32 front, rear, slot;

	if (!valid_range(queue.rear, 4) || !valid_range(queue.front, 4) ||
	    !valid_range(queue.data, length * MSG_SIZE)) {
		pr_warn("a50-stock-rtc: invalid %s queue offsets\n", direction);
		return;
	}
	front = readl(sram + queue.front);
	rear = readl(sram + queue.rear);
	if (front >= length || rear >= length) {
		pr_warn("a50-stock-rtc: invalid %s queue indices\n", direction);
		return;
	}
	pr_info("a50-stock-rtc: %s %s base=%#x front=%u rear=%u len=%u\n",
		phase, direction, queue.data, front, rear, length);
	for (slot = 0; slot < length; slot++) {
		void __iomem *msg = sram + queue.data + slot * MSG_SIZE;
		u32 header = readl(msg);

		if (((header >> 8) & 0xf) != RTC_BANK)
			continue;
		pr_info("a50-stock-rtc: %s %s slot=%u %08x %08x %08x %08x\n",
			phase, direction, slot, header, readl(msg + 4),
			readl(msg + 8), readl(msg + 12));
	}
	if (front != readl(sram + queue.front) || rear != readl(sram + queue.rear))
		pr_warn("a50-stock-rtc: %s %s changed during snapshot\n", phase, direction);
}

static int snapshot(const char *phase)
{
	u32 table = readl(sram + ACPM_INIT_DATA + ACPM_CHANNELS);
	u32 count = readl(sram + ACPM_INIT_DATA + ACPM_AP_COUNT);
	void __iomem *channel;
	u32 length;

	if (count <= PMIC_CH || !valid_range(table, (PMIC_CH + 1) * ACPM_CH_SIZE))
		return -EINVAL;
	channel = sram + table + PMIC_CH * ACPM_CH_SIZE;
	length = readl(channel + CH_QLEN);
	if (readl(channel) != PMIC_CH || readl(channel + CH_MLEN) != MSG_SIZE ||
	    length < 2 || length > MAX_QLEN)
		return -EINVAL;

	dump_queue(phase, "TX", channel + CH_AP_TX, length);
	dump_queue(phase, "RX", channel + CH_AP_RX, length);
	return 0;
}

static int __init a50_stock_rtc_init(void)
{
	int ret;

	sram = ioremap(ACPM_SRAM_BASE, ACPM_SRAM_SIZE);
	if (!sram)
		return -ENOMEM;
	ret = snapshot("before");
	if (ret)
		iounmap(sram);
	return ret;
}

static void __exit a50_stock_rtc_exit(void)
{
	if (snapshot("after"))
		pr_warn("a50-stock-rtc: invalid channel descriptor at unload\n");
	iounmap(sram);
}

module_init(a50_stock_rtc_init);
module_exit(a50_stock_rtc_exit);
MODULE_DESCRIPTION("Read-only stock A50 ACPM RTC queue snapshots");
MODULE_LICENSE("GPL");
