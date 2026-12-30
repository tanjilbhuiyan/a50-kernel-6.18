#!/usr/bin/env python3
"""M13-R5: the real Exynos9610 part of the exynos-pmu probe with forced errors: no callback outlives a failed probe.

usage: pmu_probe_unittest.py KERNEL_TREE
"""
from pathlib import Path
import re
import subprocess
import sys
import tempfile

src = (Path(sys.argv[1]) / 'drivers/soc/samsung/exynos-pmu.c').read_text()


def func(name, need=True):
    m = re.search(r'^static [^\n;]*\b%s\([^;{]*\)\n\{.*?^\}\n' % name, src, re.S | re.M)
    assert m or not need, name
    return m[0] if m else ''


data = re.search(r'^static const struct exynos_pmu_data exynos9610_pmu_data = \{.*?^\};', src, re.S | re.M)[0]
code = '\n'.join([func('exynos9610_cpupm_setup'), func('exynos9610_cpupm_ready', False), func('exynos9610_cpupm_teardown', False), data,
                  func('exynos_pmu_probe')])
head = r'''
#include <assert.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#define ENOMEM 12
#define ENODEV 19
#define GFP_KERNEL 0
#define IORESOURCE_MEM 0
#define PLATFORM_DEVID_NONE 0
#define CPUHP_INVALID 0
#define CPUHP_BP_PREPARE_DYN 10
#define CPUHP_AP_ONLINE_DYN 20
#define __iomem
#define ARRAY_SIZE(a) (sizeof(a) / sizeof(*(a)))
#define IS_ERR(p) ((intptr_t)(p) < 0 && (intptr_t)(p) > -4096)
#define PTR_ERR(p) ((int)(intptr_t)(p))
#define smp_store_release(p, v) (*(p) = (v))
#define dev_warn(d, ...) ((void)(d))
#define dev_info(d, ...) ((void)(d))
#define dev_err(d, ...) ((void)(d))
#define dev_dbg(d, ...) ((void)(d))
#define dev_err_probe(d, e, ...) (e)
#define for_each_online_cpu(c) for ((c) = 0; (c) < 8; (c)++)
#define num_possible_cpus() 8
#define raw_spin_lock_init(l) ((void)(l))
struct device_node { int x; }; struct device { struct device_node *of_node; }; struct platform_device { struct device dev; }; struct resource { unsigned long start; };
struct regmap { int x; }; struct regmap_config { int max_register, reg_stride; }; struct notifier_block { int x; }; struct mfd_cell { int x; };
struct exynos_pmu_data { bool pmu_secure, pmu_cpuhp; int (*cpupm_setup)(struct device *); void (*cpupm_ready)(struct device *); void (*cpupm_teardown)(void); void (*pmu_init)(void); };
struct exynos_pmu_context { struct device *dev; const struct exynos_pmu_data *pmu_data; struct regmap *pmureg; int cpupm_lock; unsigned long *in_cpuhp;
	bool sys_insuspend, sys_inreboot; int cpuhp_prepare_state, cpuhp_online_state; };
static struct exynos_pmu_context *pmu_context; static void *pmu_base_addr, *exynos9610_cpucl1_cmu; static bool exynos9610_idle_ready;
static struct notifier_block exynos9610_cpu_pm_notifier, exynos_cpupm_reboot_nb; static struct mfd_cell exynos_pmu_devs[1]; static struct regmap rm; static struct regmap_config regmap_smccfg;
/* fail = number of the step that fails; steps count the calls that can fail */
static int fail, step, hp[32], pm, rb, ready_at_mfd; static char mem[4096]; static struct resource res;
static bool f(void) { return ++step == fail; }
static void *devm_kzalloc(struct device *d, size_t n, int g) { (void)d; (void)g; assert(n < sizeof(mem)); return f() ? NULL : memset(mem, 0, sizeof(mem)); }
static unsigned long *devm_bitmap_zalloc(struct device *d, int n, int g) { static unsigned long b; (void)d; (void)n; (void)g; return f() ? NULL : &b; }
static void *devm_platform_ioremap_resource(struct platform_device *p, int i) { (void)p; (void)i; return mem; }
static struct resource *platform_get_resource(struct platform_device *p, int t, int i) { (void)p; (void)t; (void)i; return &res; }
static int resource_size(struct resource *r) { (void)r; return 4; }
extern const struct exynos_pmu_data *match; static const void *of_device_get_match_data(struct device *d) { (void)d; return match; }
static struct regmap *devm_regmap_init(struct device *d, void *b, void *c, struct regmap_config *r) { (void)d; (void)b; (void)c; (void)r; return &rm; }
static int of_syscon_register_regmap(struct device_node *n, struct regmap *r) { (void)n; (void)r; return 0; }
static struct regmap *syscon_node_to_regmap(struct device_node *n) { (void)n; return f() ? (void *)(intptr_t)-ENODEV : &rm; }
static struct device_node *of_parse_phandle(struct device_node *n, const char *s, int i) { (void)s; (void)i; return n; }
static void of_node_put(struct device_node *n) { (void)n; }
static void *devm_of_iomap(struct device *d, struct device_node *n, int i, void *s) { (void)d; (void)n; (void)i; (void)s; return mem; }
static void exynos9610_lpm_cpu_init(void) { }
static int exynos9610_cpuhp_pmu_online(unsigned int c) { (void)c; return 0; }
static int exynos9610_cpuhp_pmu_offline(unsigned int c) { (void)c; return 0; }
static int cpuhp_setup_state(int s, const char *n, int (*a)(unsigned int), int (*b)(unsigned int)) { (void)n; (void)a; (void)b; if (f()) return -ENOMEM; hp[s]++; return s; }
static void cpuhp_remove_state_nocalls(int s) { assert(s && hp[s] == 1); hp[s]--; }
static int cpu_pm_register_notifier(struct notifier_block *n) { (void)n; if (f()) return -ENOMEM; pm++; return 0; }
static void cpu_pm_unregister_notifier(struct notifier_block *n) { (void)n; assert(pm == 1); pm--; }
static int register_reboot_notifier(struct notifier_block *n) { (void)n; if (f()) return -ENOMEM; rb++; return 0; }
static void unregister_reboot_notifier(struct notifier_block *n) { (void)n; assert(rb == 1); rb--; }
static int setup_cpuhp_and_cpuidle(struct device *d) { (void)d; assert(0); return 0; }
static void destroy_cpuhp_and_cpuidle(void) { assert(0); }
static void platform_set_drvdata(struct platform_device *p, void *d) { (void)p; (void)d; }
static int devm_mfd_add_devices(struct device *d, int i, struct mfd_cell *c, int n, void *m, int b, void *q) { (void)d; (void)i; (void)c; (void)n; (void)m; (void)b; (void)q; ready_at_mfd |= exynos9610_idle_ready; return f() ? -ENOMEM : 0; }
static int devm_of_platform_populate(struct device *d) { (void)d; return 0; }
'''
tail = r'''
const struct exynos_pmu_data *match = &exynos9610_pmu_data;
int main(void)
{
	static struct device_node np; static struct platform_device pd = { { &np } }; int ret, all, i, good = 0;

	for (fail = 1; ; fail++) {
		step = 0; memset(hp, 0, sizeof(hp)); pm = rb = 0; exynos9610_idle_ready = false; pmu_context = NULL;
		ret = exynos_pmu_probe(&pd);
		for (all = pm + rb, i = 0; i < 32; i++) all += hp[i];
		printf("step %d fails: probe %d, callbacks %d, deep idle %d\n", fail, ret, all, exynos9610_idle_ready); fflush(stdout);
		if (step < fail) break;		/* nothing failed: the normal start */
		assert(!all && !exynos9610_idle_ready); good++;
	}
	assert(ret == 0 && all == 4 && exynos9610_idle_ready && !ready_at_mfd && good == 8);
	puts("pmu probe: passed");
	return 0;
}
'''
with tempfile.TemporaryDirectory() as d:
    c = Path(d) / 't.c'
    c.write_text(head + code + tail)
    subprocess.run(['gcc', '-std=gnu11', '-Wall', '-Werror', '-Wno-unused-function', '-o', f'{d}/t', str(c)], check=True)
    sys.exit(1 if subprocess.run([f'{d}/t'], cwd=d).returncode else 0)
