#!/usr/bin/env python3
"""M15-R1: the real flash LED driver against a simulated clock: one flash never lasts longer than 1.5 s.

usage: flash_limit_unittest.py KERNEL_TREE
"""
from pathlib import Path
import subprocess
import sys
import tempfile

src = (Path(sys.argv[1]) / 'drivers/leds/flash/leds-sm5713-torch.c').read_text()
code = src[src.index('#define SM5713_CHG_REG_STATUS1'):src.index('int sm5713_fled_set(')]
head = r'''
#include <assert.h>
#include <stdbool.h>
#include <stddef.h>
#include <stdio.h>
typedef unsigned char u8; typedef unsigned int u32;
#define EOPNOTSUPP 95
#define EBUSY 16
#define ENODEV 19
#define min(a, b) ((a) < (b) ? (a) : (b))
#define container_of(p, t, m) ((t *)((char *)(p) - offsetof(t, m)))
#define pr_warn(...) (warns++)
#define time_after_eq(a, b) ((long)((a) - (b)) >= 0)
static int warns; static unsigned long jiffies = 1000;	/* 1 jiffy = 1 ms here */
struct mutex { int held; };
#define DEFINE_MUTEX(n) struct mutex n
static struct mutex *guard_take(struct mutex *m) { assert(!m->held); m->held = 1; return m; }
static void guard_drop(struct mutex **m) { (*m)->held = 0; }
#define guard(type) __attribute__((cleanup(guard_drop), unused)) struct mutex *guard_lock = guard_take
struct work_struct { int x; }; struct delayed_work { struct work_struct work; };
#define to_delayed_work(w) container_of(w, struct delayed_work, work)
static int system_wq; static unsigned long due;
static unsigned long msecs_to_jiffies(int ms) { return ms; }
static void mod_delayed_work(int q, struct delayed_work *w, unsigned long j) { (void)q; (void)w; due = jiffies + j; }
struct led_classdev { int x; }; struct gpio_desc { int on; };
static void gpiod_set_value_cansleep(struct gpio_desc *g, int v) { g->on = v; }
static void msleep(int ms) { (void)ms; }
static int sm5713_chg_update_bits(u8 r, u8 m, u8 v) { (void)r; (void)m; (void)v; return 0; }
static int sm5713_chg_flash_boost(bool on) { (void)on; return 0; }
static int sm5713_chg_read(u8 r) { (void)r; return 0; }
enum sm5713_fled_state { SM5713_FLED_OFF, SM5713_FLED_TORCH, SM5713_FLED_FLASH };
'''
tail = r'''
static struct gpio_desc torch, flash; static struct sm5713_fled f = { .torch_en = &torch, .flash_en = &flash };
#define SET(s) sm5713_fled_apply(&f, SM5713_FLED_##s, 1)
static long lit;	/* how long the flash has been on without a break */
static void pass(int ms) { while (ms--) { jiffies++; if (due && jiffies == due) { due = 0; sm5713_fled_flash_limit(&f.flash_limit.work); } lit = flash.on ? lit + 1 : 0; assert(lit <= 1500); } }
int main(void)
{
	/* a normal flash, ended by the camera */
	assert(SET(FLASH) == 0 && flash.on); pass(1000); assert(flash.on && SET(OFF) == 0 && !flash.on); pass(2000); assert(!warns);
	/* left on: ends by itself */
	assert(SET(FLASH) == 0); pass(3000); assert(!flash.on && warns == 1);
	/* still no "off": no new flash; the torch and, after "off", the flash work */
	assert(SET(FLASH) == -EBUSY && !flash.on); assert(SET(TORCH) == 0 && torch.on && !flash.on);
	assert(SET(OFF) == 0 && !torch.on); assert(SET(FLASH) == 0 && flash.on); assert(SET(OFF) == 0);
	/* off and on again at once: the second flash gets its full time */
	assert(SET(FLASH) == 0); pass(1400); SET(OFF); assert(SET(FLASH) == 0); lit = 0; pass(1000); assert(flash.on && SET(OFF) == 0);
	/* a late run of the first limit does not end the second flash */
	assert(SET(FLASH) == 0); lit = 0; sm5713_fled_flash_limit(&f.flash_limit.work); assert(flash.on && SET(OFF) == 0); pass(10);
	/* one request every 100 ms: still at most 1.5 s */
	for (int i = 0; i < 50; i++) { SET(FLASH); pass(100); }
	assert(!flash.on);
	puts("flash limit: passed");
	return 0;
}
'''
with tempfile.TemporaryDirectory() as d:
    c = Path(d) / 't.c'
    c.write_text(head + code + tail)
    subprocess.run(['gcc', '-std=gnu11', '-Wall', '-Werror', '-Wno-unused-function', '-Wno-unused-variable', '-o', f'{d}/t', str(c)], check=True)
    sys.exit(1 if subprocess.run([f'{d}/t'], cwd=d).returncode else 0)
