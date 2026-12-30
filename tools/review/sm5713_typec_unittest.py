#!/usr/bin/env python3
"""M12-R4: compile the real SM5713 USB-C state machine against a simulated chip, supply and role switch, and inject errors.

usage: sm5713_typec_unittest.py KERNEL_TREE
Checks: the reported power and data role follow what was really switched, a failed switch is repeated a limited number of times.
Every case runs in its own process. Exit code 1 if any case fails.
"""
from pathlib import Path
import re
import subprocess
import sys
import tempfile

src = (Path(sys.argv[1]) / 'drivers/usb/typec/sm5713.c').read_text()
code = src[src.index('#define SM5713_CC_INT1'):src.index('static void sm5713_typec_teardown(')]

head = r'''
#include <assert.h>
#include <stdbool.h>
#include <stddef.h>
#include <stdio.h>
#include <string.h>
typedef unsigned char u8;
#define BIT(n) (1U << (n))
#define GENMASK(h, l) (((1U << ((h) - (l) + 1)) - 1) << (l))
#define EIO 5
#define container_of(p, t, m) ((t *)((char *)(p) - offsetof(t, m)))
#define IS_ERR(p) ((p) == NULL)
#define dev_err(d, ...) ((void)(d), errs++, snprintf(last, sizeof(last), __VA_ARGS__))
#define dev_err_ratelimited dev_err
#define dev_info(d, ...) ((void)(d), snprintf(last, sizeof(last), __VA_ARGS__))
static int errs; static char last[256];
struct device { int x; };
struct i2c_client { struct device dev; };
struct mutex { int held; };
static struct mutex *guard_take(struct mutex *m) { assert(!m->held); m->held = 1; return m; }
static void guard_drop(struct mutex **m) { (*m)->held = 0; }
#define guard(type) __attribute__((cleanup(guard_drop), unused)) struct mutex *guard_lock = guard_take
struct work_struct { int x; }; struct delayed_work { struct work_struct work; };
#define to_delayed_work(w) container_of(w, struct delayed_work, work)
static int system_freezable_wq, pending;
static unsigned long msecs_to_jiffies(int ms) { return ms; }
static void mod_delayed_work(int q, struct delayed_work *w, unsigned long j) { (void)q; (void)w; pending = j; }
static void cancel_delayed_work(struct delayed_work *w) { (void)w; pending = 0; }
typedef int irqreturn_t; enum { IRQ_NONE, IRQ_HANDLED };
struct typec_port { int x; }; struct typec_partner { int x; }; struct typec_partner_desc { int x; };
struct usb_role_switch { int x; }; struct regulator { int x; };
enum { USB_ROLE_NONE, USB_ROLE_HOST, USB_ROLE_DEVICE }; enum { TYPEC_SINK, TYPEC_SOURCE }; enum { TYPEC_DEVICE, TYPEC_HOST };
static int vbus, vbus_fail, vbus_calls, role = USB_ROLE_DEVICE, role_fail, pwr, data, partner; static struct typec_partner prt;
static int regulator_enable(struct regulator *r) { (void)r; vbus_calls++; if (vbus_fail) { vbus_fail--; return -EIO; } assert(!vbus); vbus = 1; return 0; }
static int regulator_disable(struct regulator *r) { (void)r; vbus_calls++; if (vbus_fail) { vbus_fail--; return -EIO; } assert(vbus); vbus = 0; return 0; }
static int usb_role_switch_set_role(struct usb_role_switch *s, int r) { (void)s; if (role_fail) { role_fail--; return -EIO; } role = r; return 0; }
static void typec_set_pwr_role(struct typec_port *p, int r) { (void)p; pwr = r; }
static void typec_set_data_role(struct typec_port *p, int r) { (void)p; data = r; }
static struct typec_partner *typec_register_partner(struct typec_port *p, struct typec_partner_desc *d) { (void)p; (void)d; partner = 1; return &prt; }
static void typec_unregister_partner(struct typec_partner *p) { if (p) partner = 0; }
static u8 reg[256];
static int i2c_smbus_read_byte_data(struct i2c_client *c, u8 r) { (void)c; return reg[r]; }
static int i2c_smbus_write_byte_data(struct i2c_client *c, u8 r, u8 v) { (void)c; reg[r] = v; return 0; }
'''
tail = r'''
static struct i2c_client cl; static struct sm5713_typec tc = { .client = &cl };
static void event(int status) { reg[SM5713_CC_STATUS] = status; reg[SM5713_CC_INT1] = SM5713_CC_INT1_ATTACH; assert(sm5713_typec_irq(1, &tc) == IRQ_HANDLED); }
/* let the delayed work run until nothing is due any more; returns the number of runs */
static int settle(void) { int n = 0; while (pending) { assert(++n < 50); pending = 0; sm5713_typec_try_work(&tc.try_work.work); } return n; }
/* the whole way of an accessory: source, sink only, dual role, source again */
static void accessory(void)
{
	event(SM5713_CC_ATTACHED_AS_SOURCE); assert(tc.try == SM5713_TRY_SNK && !vbus && pending == SM5713_TRY_SNK_MS);
	event(0); pending = 0; sm5713_typec_try_work(&tc.try_work.work); assert(tc.try == SM5713_TRY_DONE);
	event(SM5713_CC_ATTACHED_AS_SOURCE);
}
/* what is reported must be what is switched */
static void honest(void) { assert(pwr == (vbus ? TYPEC_SOURCE : TYPEC_SINK)); assert(data == (role == USB_ROLE_HOST ? TYPEC_HOST : TYPEC_DEVICE)); }

/* CASE accessory: supplied and host, and back when removed */
static void c_accessory(void)
{
	accessory(); assert(vbus && role == USB_ROLE_HOST && partner && !pending); honest();
	event(0); assert(!vbus && role == USB_ROLE_DEVICE && !partner && !pending && errs == 0); honest();
}
/* CASE laptop: charged by it, USB device, never supplies */
static void c_laptop(void)
{
	event(SM5713_CC_ATTACHED_AS_SOURCE); event(SM5713_CC_ATTACHED_AS_SINK);
	assert(vbus_calls == 0 && role == USB_ROLE_DEVICE && partner && !pending); honest();
}
/* CASE on_fails_once: reported as not supplying, repeated, then it works */
static void c_on_fails_once(void)
{
	vbus_fail = 1; accessory(); assert(!vbus); honest(); assert(settle() == 1); assert(vbus && role == USB_ROLE_HOST); honest();
	event(0); assert(!vbus && !partner); honest();
}
/* CASE off_fails_once: still reported as supplying after the removal, repeated, then off */
static void c_off_fails_once(void)
{
	accessory(); vbus_fail = 1; event(0); assert(vbus && !partner); honest(); settle(); assert(!vbus && role == USB_ROLE_DEVICE); honest();
	accessory(); assert(vbus && role == USB_ROLE_HOST); honest();
}
/* CASE role_fails_once: the data role is reported only when it is switched */
static void c_role_fails_once(void)
{
	role_fail = 1; accessory(); assert(role == USB_ROLE_DEVICE); honest(); settle(); assert(role == USB_ROLE_HOST); honest();
}
/* CASE fails_forever: a limited number of tries, reported honestly, also when a laptop follows */
static void c_fails_forever(void)
{
	vbus_fail = 1000; accessory(); assert(settle() <= 6); assert(!vbus && !pending); honest();
	vbus_fail = role_fail = 1000; event(SM5713_CC_ATTACHED_AS_SINK); assert(settle() <= 6); assert(!pending); honest();
}
/* CASE change_while_retrying: the accessory is removed before the next try: nothing is switched on any more */
static void c_change_while_retrying(void)
{
	vbus_fail = 1; accessory(); assert(!vbus); event(0); settle(); assert(!vbus && role == USB_ROLE_DEVICE && !partner); honest();
}
int main(int argc, char **argv)
{
	(void)argc; reg[SM5713_CC_CNTL1] = SM5713_CC_CNTL1_DUAL_ROLE;
CALLS
	return 2;
}
'''
names = re.findall(r'/\* CASE (\w+):', tail)
tail = tail.replace('CALLS', '\n'.join(f'\tif (!strcmp(argv[1], "{n}")) {{ c_{n}(); return 0; }}' for n in names))
bad = []
with tempfile.TemporaryDirectory() as d:
    f = Path(d) / 't.c'
    f.write_text(head + code + tail)
    subprocess.run(['gcc', '-std=gnu11', '-Wall', '-Werror', '-Wno-unused-function', '-o', f'{d}/t', str(f)], check=True)
    for n in names:
        r = subprocess.run([f'{d}/t', n], capture_output=True, text=True, cwd=d)
        print(('ok   ' if r.returncode == 0 else 'FAIL ') + n, r.stderr.strip().split(': ', 2)[-1] if r.returncode else '')
        if r.returncode:
            bad.append(n)
print(f'sm5713 typec: {len(names) - len(bad)} of {len(names)} cases passed')
sys.exit(1 if bad else 0)
