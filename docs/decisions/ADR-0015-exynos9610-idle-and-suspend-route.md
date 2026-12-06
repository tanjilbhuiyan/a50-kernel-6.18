# ADR-0015 — Exynos9610 CPU idle and system suspend route

Status: **Accepted** (2026-12-05, M13.4, owner: "Accept ADR-0015"). C2 is working and A73 cluster idle was
observed on the device. Deep system suspend is the next implementation and validation step.

## Context

The shipping A50 firmware exposes PSCI v0.1 with Samsung's suspend parameters. Stock couples per-core idle
with PMU register sequences, requests cluster power-down only when all siblings have an adequate idle window,
and enters deep system sleep with additional wake-mask, PMU and firmware coordination. The older 6.18 s2idle
attempt locked up after devices suspended. [Stock baseline](../../log/2026-12-05-m13.1-stock-idle-baseline.md) ·
[s2idle result](../../log/2026-12-05-m13.2-s2idle.md).

## Decision

1. Keep `cpuidle-psci`, MCT and tickless idle for per-core C2. `m13m` and `m13n` verified that path with
   the stock per-core PMU sequence and local-timer-stop declaration. Match the remaining awake and screen-off
   measurements under equivalent workloads. [C2 result](../../log/2026-12-05-m13.5-diagnostic-900s.md).
2. Test A73 cluster idle separately. The stock affinity-level-one PSCI payload is `0x01000000`. It needs
   the resume vector even though the payload's standard PSCI power-down type bit is clear. Keep runtime
   opt-in and the LITTLE cluster unchanged for the first test. [C3 diagnostic](../../log/2026-12-05-m13.5-c3a.md).
3. Establish the S2MPU09 PMIC RTC and IRQ wake path, then carry the necessary stock system sequences into a
   small 9610-specific system-suspend implementation. Verify the PSCI wire payload and wake handling against
   the stock source. Measure wake and restore on the device in M13.6–M13.8.
4. Keep the ADR-0014 shared TOP gates and leaf-gating policy for the isolated tests. Use CCF for clocks and
   scoped PMU/CMU register access for verified sequence steps. Validate restore after sleep before changing
   the clock ownership policy. [ADR-0014](ADR-0014-cmu-peri-cmgp-validated-automatic-mode.md).

## Alternatives

The downstream cpupm/PMUCAL port remains a fallback if cluster or system dependencies cannot be met by the
existing frameworks. Its earlier attempts failed before the local-timer-stop and PMU-init corrections, so
those failures alone do not decide the final system-suspend route. Treat SICD as a separate stock system-idle
mode with idle-IP prerequisites. [M12.7 attempts](../../log/2026-12-03-m12.7-suspend-scoping.md).
