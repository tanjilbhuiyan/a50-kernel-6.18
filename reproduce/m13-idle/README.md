# Build the M13.5 deep-idle interim profile

This Galaxy A50 profile adds C2 on all eight cores and A73 cluster power-down when all four A73 cores have enough idle time. It uses the stock per-core PSCI parameters, the MCT broadcast timer, and tickless idle. The LITTLE cluster stays at per-core C2. The CPU PMU path is ready before the PSCI idle driver can select C2. A73 C3 uses the existing read-only `cpd_cl1_*` counters for validation.

From a fresh clone, with the [stable builder's host prerequisites](../m8/README.md):

```sh
python3 -I tools/reproduce_m13_idle.py --jobs 16
```

The builder replays the locked M11, M12 and M13 patches, checks the resolved config, runs the UFS write guard and SCSI sense tests, and verifies the A50 DTB and I10 initramfs. It produces `boot.img`, the raw DTB and a build record under `src/reproduce-m13-idle/`. The build uses pinned public assets and leaves the phone untouched.

The [C3 diagnostic](../../log/2026-12-05-m13.5-c3a.md) measured about 90 mA with C2 and C3 in an unplugged awake screen-off window, compared with about 122 mA for C2 alone and 72 mA in the stock window. These are sample means with fuel-gauge caveats. The program that selects C3 uses the diagnostic's A73 request and cluster sequence, with activation moved into the A50 idle driver.

Deep system suspend, RTC and other system wake sources, automatic suspend, and stock screen-off current remain open. The two automatic suspend masks stay enabled. SICD and LITTLE cluster power-down are outside this profile. [Parity register](../../docs/11-parity.md#b-gaps--618-is-worse-than-stock-today)
