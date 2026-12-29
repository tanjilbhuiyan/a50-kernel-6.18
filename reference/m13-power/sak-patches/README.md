# Kernel changes behind the sleep test image `sak` (2026-12-30)

Not part of a release. `patches/` and `reproduce/current/` still describe `v6.18.70-a50-beta1`.

- `kernel/`: branch `a50-6.18.70` after the last published patch (`patches/0332-…`), 7 commits. Meant for beta 2: watchdog, normal restart after a crash, sensor hub packet lengths,
  suspend frequency of the processors, storage in the system sleep, grip sensor interrupt.
- `sleep-test/`: branch `a50-6.18.70-sleeptest`, 28 commits on top of "sensorhub: check the lengths of the sensor hub's packets". **Test only**: with Wi-Fi or the modem on the phone does not wake from
  deep sleep and restarts. Its base already has the first four commits of `kernel/`, the other three are copied in. The image is
  built without the watchdog driver (`tools/review/build_rve.py`), because the test driver uses the same watchdog.

State and open fault: `docs/13-known-issues.md` KI-01, `log/2026-12-30-m13.6-marks.md`.
