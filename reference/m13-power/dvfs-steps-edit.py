# prepares rxv in the source tree (or in the directory given); run only after the rxu build has finished
import sys
B=(sys.argv[1] if len(sys.argv)>1 else '/home/bs01808/Development/RnD/ubuntu-touch/a50-kernel-6.18/src/m13/sleep-kernel')+'/'
def edit(f,pairs):
    s=open(B+f).read()
    for a,b in pairs:
        assert s.count(a)==1,(f,s.count(a),a); s=s.replace(a,b)
    open(B+f,'w').write(s)
D='drivers/firmware/samsung/exynos-acpm-dvfs'
edit(D+'.c',[('#define ACPM_DVFS_FREQ_GET		1\n','#define ACPM_DVFS_FREQ_GET		1\n#define ACPM_DVFS_DATA_INIT		5\n#define ACPM_DVFS_RELEASE		2\n'),
('unsigned long acpm_dvfs_get_rate(','''/* Stock exynos-devfreq: tell the firmware whether the AP runs (true) or goes to system sleep (false). */
int acpm_dvfs_set_running(struct acpm_handle *handle,
			  unsigned int acpm_chan_id, unsigned int clk_id,
			  bool running)
{
	struct acpm_xfer xfer = {};
	u32 cmd[4] = {};

	cmd[0] = FIELD_PREP(ACPM_DVFS_ID, clk_id);
	cmd[1] = running;
	cmd[2] = FIELD_PREP(ACPM_DVFS_REQ_TYPE, ACPM_DVFS_DATA_INIT);
	cmd[3] = ACPM_DVFS_RELEASE;
	acpm_dvfs_set_xfer(&xfer, cmd, sizeof(cmd), acpm_chan_id);

	return acpm_do_xfer(handle, &xfer);
}

unsigned long acpm_dvfs_get_rate(''')])
edit(D+'.h',[('unsigned long acpm_dvfs_get_rate(','int acpm_dvfs_set_running(struct acpm_handle *handle,\n			  unsigned int acpm_chan_id, unsigned int clk_id,\n			  bool running);\nunsigned long acpm_dvfs_get_rate(')])
edit('drivers/firmware/samsung/exynos-acpm.c',[('	dvfs_ops->get_rate = acpm_dvfs_get_rate;\n','	dvfs_ops->get_rate = acpm_dvfs_get_rate;\n	dvfs_ops->set_running = acpm_dvfs_set_running;\n')])
edit('include/linux/firmware/samsung/exynos-acpm-protocol.h',[('''				  unsigned int acpm_chan_id,
				  unsigned int clk_id);
};''','''				  unsigned int acpm_chan_id,
				  unsigned int clk_id);
	int (*set_running)(struct acpm_handle *handle, unsigned int acpm_chan_id,
			   unsigned int clk_id, bool running);
};''')])
edit('drivers/soc/samsung/exynos9610-sleep.c',[
('#include <linux/delay.h>\n','#include <linux/clk.h>\n#include <linux/delay.h>\n#include <linux/firmware/samsung/exynos-acpm-protocol.h>\n'),
('#include <linux/of.h>\n','#include <linux/of.h>\n#include <linux/platform_device.h>\n'),
('static const struct platform_suspend_ops e9610_suspend_ops = {\n	.valid = suspend_valid_only_mem,\n','''/*
 * Stock exynos_devfreq_suspend()/_resume() for the memory (MIF) and bus (INT) speeds. Bits:
 * 1 = MIF to its suspend_freq, 2 = INT to its suspend_freq, 4 = tell the firmware that the AP goes to sleep.
 * /sys/module/exynos9610_sleep/parameters/dvfs_steps
 */
#define E9610_DVFS_CHAN_DEVFREQ		1	/* stock DT acpm-ipc-channel of devfreq_0 and devfreq_1 */
static unsigned int e9610_dvfs_steps;
module_param_named(dvfs_steps, e9610_dvfs_steps, uint, 0644);

static struct {
	const char *name;
	unsigned int id;
	unsigned long sleep_rate, boot_rate, old_rate;
	struct clk *clk;
	bool lowered, released;
} e9610_dvfs[] = {
	{ "MIF", 0, 419000000, 2093000000 },
	{ "INT", 1, 100000000, 667000000 },
};
static struct acpm_handle *e9610_acpm;

static int e9610_dvfs_get(void)
{
	struct platform_device *pdev;
	struct device_node *np;
	unsigned int i;
	int ret = 0;

	if (e9610_acpm)
		return 0;
	np = of_find_compatible_node(NULL, NULL, "samsung,exynos9610-acpm-ipc");
	if (!np)
		return -ENODEV;
	for (i = 0; i < ARRAY_SIZE(e9610_dvfs) && !ret; i++) {
		if (e9610_dvfs[i].clk)
			continue;
		e9610_dvfs[i].clk = of_clk_get(np, e9610_dvfs[i].id);
		if (IS_ERR(e9610_dvfs[i].clk)) {
			ret = PTR_ERR(e9610_dvfs[i].clk);
			e9610_dvfs[i].clk = NULL;
		}
	}
	if (!ret) {
		pdev = platform_device_register_simple("exynos9610-sleep", -1, NULL, 0);
		if (IS_ERR(pdev)) {
			ret = PTR_ERR(pdev);
		} else {
			struct acpm_handle *h = devm_acpm_get_by_node(&pdev->dev, np);

			if (IS_ERR(h)) {
				ret = PTR_ERR(h);
				platform_device_unregister(pdev);
			} else {
				e9610_acpm = h;
			}
		}
	}
	of_node_put(np);
	return ret;
}

/* after all devices are suspended, before the late phase; interrupts are on */
static int e9610_suspend_prepare(void)
{
	unsigned int i;
	int ret;

	if (!e9610_dvfs_steps)
		return 0;
	ret = e9610_dvfs_get();
	if (ret) {
		pr_err("exynos9610-sleep: no access to the memory and bus speeds: %d\\n", ret);
		return ret;
	}
	for (i = 0; i < ARRAY_SIZE(e9610_dvfs); i++) {
		if (e9610_dvfs_steps & 4) {
			ret = e9610_acpm->ops.dvfs_ops.set_running(e9610_acpm, E9610_DVFS_CHAN_DEVFREQ,
								   e9610_dvfs[i].id, false);
			pr_info("exynos9610-sleep: %s sleep message: %d\\n", e9610_dvfs[i].name, ret);
			if (ret)
				return ret;
			e9610_dvfs[i].released = true;
		}
		if (e9610_dvfs_steps & BIT(i)) {
			/* no request so far reads as 1 kHz: then go back to the rate of the bootloader */
			e9610_dvfs[i].old_rate = clk_get_rate(e9610_dvfs[i].clk);
			if (e9610_dvfs[i].old_rate < e9610_dvfs[i].sleep_rate)
				e9610_dvfs[i].old_rate = e9610_dvfs[i].boot_rate;
			ret = clk_set_rate(e9610_dvfs[i].clk, e9610_dvfs[i].sleep_rate);
			pr_info("exynos9610-sleep: %s %lu -> %lu: %d\\n", e9610_dvfs[i].name,
				e9610_dvfs[i].old_rate, e9610_dvfs[i].sleep_rate, ret);
			if (ret)
				return ret;
			e9610_dvfs[i].lowered = true;
		}
	}
	return 0;
}

static void e9610_suspend_finish(void)
{
	unsigned int i;
	int ret;

	for (i = 0; i < ARRAY_SIZE(e9610_dvfs); i++) {
		if (e9610_dvfs[i].released) {
			ret = e9610_acpm->ops.dvfs_ops.set_running(e9610_acpm, E9610_DVFS_CHAN_DEVFREQ,
								   e9610_dvfs[i].id, true);
			pr_info("exynos9610-sleep: %s wake message: %d\\n", e9610_dvfs[i].name, ret);
			e9610_dvfs[i].released = false;
		}
		if (e9610_dvfs[i].lowered) {
			ret = clk_set_rate(e9610_dvfs[i].clk, e9610_dvfs[i].old_rate);
			pr_info("exynos9610-sleep: %s back to %lu: %d\\n", e9610_dvfs[i].name,
				e9610_dvfs[i].old_rate, ret);
			e9610_dvfs[i].lowered = false;
		}
	}
}

static const struct platform_suspend_ops e9610_suspend_ops = {
	.valid = suspend_valid_only_mem,
	.prepare = e9610_suspend_prepare,
	.finish = e9610_suspend_finish,
''')])
print('edited')
