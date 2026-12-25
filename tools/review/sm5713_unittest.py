#!/usr/bin/env python3
"""M12-R1/M12-R2: compile the real SM5713 charger control code against a simulated I2C chip and inject failures.

usage: sm5713_unittest.py KERNEL_TREE
Checks: charging is enabled only when the limits, the watchdog and every status read succeeded (fail closed); a failed
off-write is reported, not logged as success; teardown cancels the work and leaves the FET off.
"""
from pathlib import Path
import subprocess
import sys
import tempfile

src = (Path(sys.argv[1]) / 'drivers/power/supply/sm5713_battery.c').read_text()
defs = src[src.index('#define SM5713_CHG_STATUS1'):src.index('struct sm5713_bat {')]
code = src[src.index('static int sm5713_chg_update('):src.index('static enum power_supply_property sm5713_bat_props')]
td = src[src.index('static void sm5713_charger_teardown('):src.index('static int sm5713_bat_probe(')]

head = r'''
#include <assert.h>
#include <stdbool.h>
#include <stddef.h>
#include <stdio.h>
#include <string.h>
typedef unsigned char u8; typedef unsigned int u32;
#define BIT(n) (1U << (n))
#define EIO 5
#define EXPORT_SYMBOL_GPL(x)
#define container_of(p, t, m) ((t *)((char *)(p) - offsetof(t, m)))
static int logs_err, logs_info; static char last[256];
#define dev_err_ratelimited(d, ...) (logs_err++, snprintf(last, sizeof(last), __VA_ARGS__))
#define dev_info_ratelimited(d, ...) (logs_info++, snprintf(last, sizeof(last), __VA_ARGS__))
struct work_struct { int x; };
struct delayed_work { struct work_struct work; };
struct mutex { int x; };
static void mutex_lock(struct mutex *m) { (void)m; }
static void mutex_unlock(struct mutex *m) { (void)m; }
struct i2c_client { int x; };
struct sm5713_bat {
	void *dev; struct i2c_client *chg; struct mutex lock; bool limits_ok;
	u32 float_mv, charge_ma, input_ma; struct delayed_work charger_work;
};
static u8 reg[256]; static int read_fail[256], write_fail[256], temp_fail, temp_val = 250, rearms, cancels;
static int i2c_smbus_read_byte_data(struct i2c_client *c, u8 r) { (void)c; return read_fail[r] ? -EIO : reg[r]; }
static int i2c_smbus_write_byte_data(struct i2c_client *c, u8 r, u8 v)
{ (void)c; if (write_fail[r]) { write_fail[r]--; return -EIO; } reg[r] = v; return 0; }
static int sm5713_chg_byte(struct sm5713_bat *b, u8 r) { return i2c_smbus_read_byte_data(b->chg, r); }
static int sm5713_get_temp(struct sm5713_bat *b, int *v) { (void)b; if (temp_fail) return -EIO; *v = temp_val; return 0; }
static unsigned long msecs_to_jiffies(int ms) { return ms; }
static void schedule_delayed_work(struct delayed_work *w, unsigned long j) { (void)w; (void)j; rearms++; }
static void cancel_delayed_work_sync(struct delayed_work *w) { (void)w; cancels++; }
'''
tail = r'''
static struct i2c_client cl; static struct sm5713_bat b;
static void reset(void)
{
	memset(reg, 0, sizeof(reg)); memset(read_fail, 0, sizeof(read_fail)); memset(write_fail, 0, sizeof(write_fail));
	temp_fail = 0; temp_val = 250; logs_err = logs_info = 0;
	memset(&b, 0, sizeof(b)); b.chg = &cl; b.float_mv = 4350; b.charge_ma = 1000; b.input_ma = 1800;
	reg[SM5713_CHG_STATUS1] = SM5713_CHG_STATUS1_VBUS_POK;
}
#define FET_ON (reg[SM5713_CHG_CNTL1] & SM5713_CHG_CNTL1_CHG_FET)
#define RUN() sm5713_charger_work(&b.charger_work.work)
int main(void)
{
	/* 1 normal: limits programmed with the stock encodings, WDT armed, FET on */
	reset(); assert(sm5713_program_limits(&b) == 0 && b.limits_ok);
	assert(reg[SM5713_CHG_CHGCNTL2] == 18 && reg[SM5713_CHG_VBUSCNTL] == 68);
	RUN(); assert(FET_ON && (reg[SM5713_CHG_WDTCNTL] & SM5713_CHG_WDT_ENABLE));
	/* 2 limit write fails at probe: no charging; next cycle retries the limits, then charges */
	reset(); write_fail[SM5713_CHG_CHGCNTL2] = 1; assert(sm5713_program_limits(&b) < 0 && !b.limits_ok);
	reg[SM5713_CHG_CNTL1] = SM5713_CHG_CNTL1_CHG_FET; /* hardware default on: must be switched off */
	write_fail[SM5713_CHG_CHGCNTL2] = 1; RUN(); assert(!FET_ON && !b.limits_ok);
	RUN(); assert(b.limits_ok && FET_ON);
	/* 3 each watchdog write failing keeps the FET off */
	for (int i = 0; i < 2; i++) {
		reset(); sm5713_program_limits(&b); if (i) reg[SM5713_CHG_STATUS2] = SM5713_CHG_STATUS2_WDT_EXPIRED;
		write_fail[SM5713_CHG_WDTCNTL] = 1; RUN(); assert(!FET_ON);
	}
	/* 4 status reads failing: off (STATUS2 error is no longer read as "WDT expired" bit set) */
	reset(); sm5713_program_limits(&b); read_fail[SM5713_CHG_STATUS1] = 1; reg[SM5713_CHG_CNTL1] = 8; RUN(); assert(!FET_ON);
	reset(); sm5713_program_limits(&b); read_fail[SM5713_CHG_STATUS2] = 1; RUN(); assert(!FET_ON);
	/* 5 temperature unreadable or outside 5-45 C: off */
	reset(); sm5713_program_limits(&b); temp_fail = 1; RUN(); assert(!FET_ON);
	reset(); sm5713_program_limits(&b); temp_val = 460; RUN(); assert(!FET_ON);
	/* 6 a failed off-write is reported as not confirmed */
	reset(); reg[SM5713_CHG_CNTL1] = 8; write_fail[SM5713_CHG_CNTL1] = 1;
	assert(sm5713_charger_off(&b, "t") < 0 && logs_err == 1 && strstr(last, "not confirmed") && logs_info == 0);
	/* 7 teardown cancels the work, clears the shared pointer, FET off */
	reset(); sm5713_program_limits(&b); RUN(); assert(FET_ON); sm5713_chg_shared = &b; cancels = 0;
	sm5713_charger_teardown(&b); assert(cancels == 1 && !sm5713_chg_shared && !FET_ON);
	assert(sm5713_chg_update_bits(0x13, 8, 8) < 0);
	puts("sm5713 charger: 7 cases passed");
	return 0;
}
'''
c = head + defs + code + td + tail
c = c.replace('-ENODEV', '-19')
with tempfile.TemporaryDirectory() as d:
    f = Path(d) / 't.c'
    f.write_text(c)
    subprocess.run(['gcc', '-std=gnu11', '-Wall', '-Werror', '-Wno-unused-function', '-o', f'{d}/t', str(f)], check=True)
    sys.exit(subprocess.run([f'{d}/t']).returncode)
