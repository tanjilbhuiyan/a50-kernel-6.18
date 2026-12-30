#!/usr/bin/env python3
"""M12-R1/M12-R2: compile the real SM5713 charger control code against a simulated I2C chip and inject failures.

usage: sm5713_unittest.py KERNEL_TREE
Checks: charging is enabled only when the limits, the watchdog and every status read succeeded (fail closed); a failed
off-write is reported, not logged as success; teardown cancels the work and leaves the FET off. USB supply (M12-R4): the
reported state follows the chip, also when a write fails, and a failed "off" can be repeated.
Every case runs in its own process: one failure does not hide the others. Exit code 1 if any case fails.
"""
from pathlib import Path
import re
import subprocess
import sys
import tempfile

src = (Path(sys.argv[1]) / 'drivers/power/supply/sm5713_battery.c').read_text()
defs = src[src.index('#define SM5713_CHG_INT1'):src.index('struct sm5713_bat {')]
code = src[src.index('static int sm5713_chg_update('):src.index('static int sm5713_irq_setup(')]
code = code[:code.rindex('/*')]  # the comment of the next function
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
#define EBUSY 16
#define READ_ONCE(x) (x)
#define WRITE_ONCE(x, v) ((x) = (v))
#define THIS_MODULE NULL
#define EXPORT_SYMBOL_GPL(x)
#define container_of(p, t, m) ((t *)((char *)(p) - offsetof(t, m)))
static int logs_err, logs_info, logs_warn; static char last[256];
#define dev_err_ratelimited(d, ...) (logs_err++, snprintf(last, sizeof(last), __VA_ARGS__))
#define dev_info_ratelimited(d, ...) (logs_info++, snprintf(last, sizeof(last), __VA_ARGS__))
#define dev_warn(d, ...) (logs_warn++, snprintf(last, sizeof(last), __VA_ARGS__))
#define dev_err(d, ...) (logs_err++, snprintf(last, sizeof(last), __VA_ARGS__))
struct work_struct { int x; };
struct delayed_work { struct work_struct work; };
struct mutex { int held; };
static void mutex_lock(struct mutex *m) { assert(!m->held); m->held = 1; }
static void mutex_unlock(struct mutex *m) { assert(m->held); m->held = 0; }
static struct mutex *guard_take(struct mutex *m) { mutex_lock(m); return m; }
static void guard_drop(struct mutex **m) { mutex_unlock(*m); }
#define GUARD_NAME2(l) guard_##l
#define GUARD_NAME(l) GUARD_NAME2(l)
#define guard(type) __attribute__((cleanup(guard_drop), unused)) struct mutex *GUARD_NAME(__LINE__) = guard_take
typedef struct { int v; } atomic_t;
static int atomic_read(atomic_t *a) { return a->v; }
static void atomic_set(atomic_t *a, int v) { a->v = v; }
static int atomic_dec_if_positive(atomic_t *a) { int n = a->v - 1; if (n >= 0) a->v = n; return n; }
typedef int irqreturn_t; enum { IRQ_NONE, IRQ_HANDLED };
struct power_supply { int x; };
static void power_supply_changed(struct power_supply *p) { (void)p; }
struct regulator_dev { void *data; };
static void *rdev_get_drvdata(struct regulator_dev *r) { return r->data; }
struct regulator_ops { int (*enable)(struct regulator_dev *), (*disable)(struct regulator_dev *), (*is_enabled)(struct regulator_dev *); };
struct regulator_desc { const char *name, *of_match; int type; void *owner; const struct regulator_ops *ops; int n_voltages, fixed_uV; };
enum { REGULATOR_VOLTAGE, REGULATOR_EVENT_OVER_CURRENT };
static int oc_events;
static void regulator_notifier_call_chain(struct regulator_dev *r, int e, void *d) { (void)r; (void)d; if (e == REGULATOR_EVENT_OVER_CURRENT) oc_events++; }
struct i2c_client { int x; };
struct sm5713_bat {
	void *dev; struct i2c_client *chg, *fg, *muic; struct mutex lock; bool limits_ok;
	struct power_supply *bat_psy, *ac_psy, *usb_psy;
	u32 float_mv, charge_ma, input_ma; struct delayed_work charger_work; atomic_t plug_checks;
	struct mutex mode_lock; struct regulator_dev *vbus; bool flash_boost, otg, overload;
};
static struct i2c_client cl, fg_cl, muic_cl;
static u8 reg[256], muic[256]; static int read_fail[256], write_fail[256], muic_fail[256], temp_fail, temp_val = 250, rearms, cancels;
static int i2c_smbus_read_byte_data(struct i2c_client *c, u8 r)
{ if (c == &muic_cl) return muic[r]; assert(c == &cl); return read_fail[r] ? -EIO : reg[r]; }
static int i2c_smbus_write_byte_data(struct i2c_client *c, u8 r, u8 v)
{
	int *fail = c == &muic_cl ? muic_fail : write_fail;

	assert(c == &cl || c == &muic_cl);
	if (fail[r]) { fail[r]--; return -EIO; }
	if (c == &muic_cl) muic[r] = v; else reg[r] = v;
	return 0;
}
static int sm5713_fg_word(struct sm5713_bat *b, u8 r) { (void)b; (void)r; return 0; }
static int sm5713_chg_byte(struct sm5713_bat *b, u8 r) { return i2c_smbus_read_byte_data(b->chg, r); }
static int sm5713_get_temp(struct sm5713_bat *b, int *v) { (void)b; if (temp_fail) return -EIO; *v = temp_val; return 0; }
static unsigned long msecs_to_jiffies(int ms) { return ms; }
static int system_freezable_wq;
static void queue_delayed_work(int q, struct delayed_work *w, unsigned long j) { (void)q; (void)w; (void)j; rearms++; }
static void mod_delayed_work(int q, struct delayed_work *w, unsigned long j) { queue_delayed_work(q, w, j); }
static void cancel_delayed_work_sync(struct delayed_work *w) { (void)w; cancels++; }
'''
tail = r'''
static struct sm5713_bat b; static struct regulator_dev rdev = { &b };
#define FET_ON (reg[SM5713_CHG_CNTL1] & SM5713_CHG_CNTL1_CHG_FET)
#define RUN() sm5713_charger_work(&b.charger_work.work)
#define MODE (reg[SM5713_CHG_CNTL2] & SM5713_CHG_MODE_MASK)
#define ON() sm5713_vbus_enable(&rdev)
#define OFF() sm5713_vbus_disable(&rdev)
#define IS_ON() sm5713_vbus_is_enabled(&rdev)
#define LINES (muic[SM5713_MUIC_CFG1] & SM5713_MUIC_CFG1_MANUAL_SW)
static void reset(void)
{
	memset(reg, 0, sizeof(reg)); memset(read_fail, 0, sizeof(read_fail)); memset(write_fail, 0, sizeof(write_fail));
	memset(muic, 0, sizeof(muic)); memset(muic_fail, 0, sizeof(muic_fail));
	temp_fail = 0; temp_val = 250; logs_err = logs_info = logs_warn = oc_events = rearms = 0; last[0] = 0;
	memset(&b, 0, sizeof(b)); b.chg = &cl; b.fg = &fg_cl; b.muic = &muic_cl; b.vbus = &rdev;
	b.float_mv = 4350; b.charge_ma = 1000; b.input_ma = 1800;
	reg[SM5713_CHG_STATUS1] = SM5713_CHG_STATUS1_VBUS_POK; reg[SM5713_CHG_CNTL2] = SM5713_CHG_MODE_CHG_ON_VBUS;
}
/* no cable; the phone is about to supply an accessory */
static void reset_host(void) { reset(); reg[SM5713_CHG_STATUS1] = 0; }

/* CASE limits: normal, limits programmed with the stock encodings, WDT armed, FET on */
static void c_limits(void)
{
	reset(); assert(sm5713_program_limits(&b) == 0 && b.limits_ok);
	assert(reg[SM5713_CHG_CHGCNTL2] == 18 && reg[SM5713_CHG_VBUSCNTL] == 68);
	RUN(); assert(FET_ON && (reg[SM5713_CHG_WDTCNTL] & SM5713_CHG_WDT_ENABLE) && rearms == 1);
}
/* CASE limits_fail: limit write fails at probe: no charging; next cycle retries the limits, then charges */
static void c_limits_fail(void)
{
	reset(); write_fail[SM5713_CHG_CHGCNTL2] = 1; assert(sm5713_program_limits(&b) < 0 && !b.limits_ok);
	reg[SM5713_CHG_CNTL1] = SM5713_CHG_CNTL1_CHG_FET; /* hardware default on: must be switched off */
	write_fail[SM5713_CHG_CHGCNTL2] = 1; RUN(); assert(!FET_ON && !b.limits_ok);
	RUN(); assert(b.limits_ok && FET_ON);
}
/* CASE watchdog_fail: each watchdog write failing keeps the FET off */
static void c_watchdog_fail(void)
{
	for (int i = 0; i < 2; i++) {
		reset(); sm5713_program_limits(&b); if (i) reg[SM5713_CHG_STATUS2] = SM5713_CHG_STATUS2_WDT_EXPIRED;
		write_fail[SM5713_CHG_WDTCNTL] = 1; RUN(); assert(!FET_ON);
	}
}
/* CASE status_fail: status reads failing: off (STATUS2 error is no longer read as "WDT expired" bit set) */
static void c_status_fail(void)
{
	reset(); sm5713_program_limits(&b); read_fail[SM5713_CHG_STATUS1] = 1; reg[SM5713_CHG_CNTL1] = 8; RUN(); assert(!FET_ON);
	reset(); sm5713_program_limits(&b); read_fail[SM5713_CHG_STATUS2] = 1; RUN(); assert(!FET_ON);
}
/* CASE temperature: unreadable or outside 5-45 C: off */
static void c_temperature(void)
{
	reset(); sm5713_program_limits(&b); temp_fail = 1; RUN(); assert(!FET_ON);
	reset(); sm5713_program_limits(&b); temp_val = 460; RUN(); assert(!FET_ON);
}
/* CASE off_fail: a failed off-write is reported as not confirmed */
static void c_off_fail(void)
{
	reset(); reg[SM5713_CHG_CNTL1] = 8; write_fail[SM5713_CHG_CNTL1] = 1;
	assert(sm5713_charger_off(&b, "t") < 0 && logs_err == 1 && strstr(last, "not confirmed") && logs_info == 0);
}
/* CASE teardown: cancels the work, clears the shared pointer, FET off */
static void c_teardown(void)
{
	reset(); sm5713_program_limits(&b); RUN(); assert(FET_ON); sm5713_chg_shared = &b; cancels = 0;
	sm5713_charger_teardown(&b); assert(cancels == 1 && !sm5713_chg_shared && !FET_ON);
	assert(sm5713_chg_update_bits(0x13, 8, 8) < 0);
}
/* CASE usb_on_off: supply on and off, no charging meanwhile */
static void c_usb_on_off(void)
{
	reset_host(); assert(!IS_ON() && ON() == 0 && IS_ON() && MODE == SM5713_CHG_MODE_USB_OTG && LINES);
	assert((reg[SM5713_CHG_BSTCNTL1] & SM5713_CHG_BST_MASK) == SM5713_CHG_BST_5100MV_900MA);
	reg[SM5713_CHG_STATUS1] = SM5713_CHG_STATUS1_VBUS_POK; /* our own supply */
	reg[SM5713_CHG_CNTL1] = 8; RUN(); assert(!FET_ON);
	assert(OFF() == 0 && !IS_ON() && MODE == SM5713_CHG_MODE_CHG_ON_VBUS && !LINES);
}
/* CASE usb_foreign_supply: never on against another supply */
static void c_usb_foreign_supply(void)
{
	reset(); assert(ON() == -EBUSY && !IS_ON() && MODE == SM5713_CHG_MODE_CHG_ON_VBUS && !LINES);
	reset_host(); read_fail[SM5713_CHG_STATUS1] = 1; assert(ON() < 0 && !IS_ON() && MODE == SM5713_CHG_MODE_CHG_ON_VBUS);
}
/* CASE usb_on_fail: the mode write of "on" fails: error, reported off, next try works */
static void c_usb_on_fail(void)
{
	reset_host(); write_fail[SM5713_CHG_CNTL2] = 1; assert(ON() < 0 && !IS_ON() && MODE == SM5713_CHG_MODE_CHG_ON_VBUS && !LINES);
	assert(ON() == 0 && IS_ON() && MODE == SM5713_CHG_MODE_USB_OTG);
}
/* CASE usb_off_fail: the mode write of "off" fails: still reported on, the next "off" writes again */
static void c_usb_off_fail(void)
{
	reset_host(); assert(ON() == 0); write_fail[SM5713_CHG_CNTL2] = 1;
	assert(OFF() < 0); assert(MODE == SM5713_CHG_MODE_USB_OTG); assert(IS_ON());
	assert(OFF() == 0 && !IS_ON() && MODE == SM5713_CHG_MODE_CHG_ON_VBUS);
}
/* CASE usb_off_fail_flash: a flash request after a failed "off" does not take the supply for off */
static void c_usb_off_fail_flash(void)
{
	reset_host(); sm5713_chg_shared = &b; assert(ON() == 0); write_fail[SM5713_CHG_CNTL2] = 1; assert(OFF() < 0);
	assert(sm5713_chg_flash_boost(true) == 0);
	assert(IS_ON() == (MODE == SM5713_CHG_MODE_USB_OTG));
}
/* CASE overload: the accessory draws too much: supply off, one event */
static void c_overload(void)
{
	reset_host(); assert(ON() == 0); reg[SM5713_CHG_INT1 + 2] = reg[SM5713_CHG_STATUS3] = SM5713_CHG_INT3_OTGFAIL;
	assert(sm5713_irq_thread(1, &b) == IRQ_HANDLED && !IS_ON() && oc_events == 1 && MODE == SM5713_CHG_MODE_CHG_ON_VBUS);
}
/* CASE overload_off_fail: the same, but the "off" fails: the log must not say that the supply is off, the work tries again */
static void c_overload_off_fail(void)
{
	reset_host(); assert(ON() == 0); reg[SM5713_CHG_INT1 + 2] = reg[SM5713_CHG_STATUS3] = SM5713_CHG_INT3_OTGFAIL;
	write_fail[SM5713_CHG_CNTL2] = 1; assert(sm5713_irq_thread(1, &b) == IRQ_HANDLED);
	assert(MODE == SM5713_CHG_MODE_USB_OTG); assert(IS_ON()); assert(logs_err + logs_warn > 0 && !strstr(last, "VBUS is off"));
	RUN(); assert(!IS_ON() && MODE == SM5713_CHG_MODE_CHG_ON_VBUS && !LINES);
}
int main(int argc, char **argv)
{
	(void)sm5713_vbus_desc; (void)argc;
CALLS
	return 2;
}
'''
names = re.findall(r'/\* CASE (\w+):', tail)
tail = tail.replace('CALLS', '\n'.join(f'\tif (!strcmp(argv[1], "{n}")) {{ c_{n}(); return 0; }}' for n in names))
c = (head + defs + code + td + tail).replace('-ENODEV', '-19')
bad = []
with tempfile.TemporaryDirectory() as d:
    f = Path(d) / 't.c'
    f.write_text(c)
    subprocess.run(['gcc', '-std=gnu11', '-Wall', '-Werror', '-Wno-unused-function', '-o', f'{d}/t', str(f)], check=True)
    for n in names:
        r = subprocess.run([f'{d}/t', n], capture_output=True, text=True, cwd=d)
        print(('ok   ' if r.returncode == 0 else 'FAIL ') + n, r.stderr.strip().split(': ', 2)[-1] if r.returncode else '')
        if r.returncode:
            bad.append(n)
print(f'sm5713 charger: {len(names) - len(bad)} of {len(names)} cases passed')
sys.exit(1 if bad else 0)
