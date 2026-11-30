# ADR-0013 — Contain the ABOX fault storm at its source (RDMA stop timeout) and remove the console amplifier

Status: **Proposed** (2026-12-01) · Affects: M12.1 (R13), M10.3 audio, M12.7 suspend · Owner decision needed

## Context
M11.4 identified risk R13: an intermittent ABOX SysMMU fault storm (2 of 8 natural boots) and a diagnostic panic.
The evidence now pins the sequence (`log/2026-11-30-M11.4-modem-integration.md`: S8, X1):
1. A playback stream is freed and its RDMA stop does not complete: `abox_rdma_trigger[N](0)` then
   `RDMA disable timeout[N]` (`abox_rdma_disable_barrier()` waits `ABOX_DMA_TIMEOUT_NS` for the DSP to clear the
   enable bit, then only warns).
2. `abox_rdma_hw_free()` unmaps `IOVA_RDMA_BUFFER(N)` anyway and frees the pages.
3. The DSP keeps reading the ring: thousands of `[READ] PAGE FAULT` at `IOVA + 0x500` on the ABOX SysMMU.
4. The ABOX fault handler (hard IRQ) reports and schedules `abox_iommu_fault_work`, which should dump registers and
   halt the ABOX CPU — but it returns early unless `pm_runtime_get_if_active()` says the block is active. In both
   captures **no "ABOX CPU halted after an IOMMU fault" line appears**, so the halt never ran and the storm
   self-sustained until the boot died.
5. The console is slow in this configuration (`console=tty0` framebuffer, `loglevel=7 ignore_loglevel`, 4 MiB ring,
   journald forwarding): any printk can flush a large backlog for tens of seconds. 110+50 rate-limited reports over
   ~50 s (about 4 lines/s in total) still held CPU0 for 44 s and the diagnostic softlockup setting panicked; in X1 the
   stuck thread was the dwc3 (USB) IRQ thread waiting on console output.

Merged already (M11.4 + M12.1 step 1): rate-limited, per-callsite, deferred (`printk_deferred`) reporting for both the
SysMMU and the ABOX fault handler, with a running fault count. That bounds the fault path's own console writes, but it
does **not** stop the storm or the pre-existing console backlog.

The stock 4.14 driver has the same `hw_free` sequence (verbatim import), so the timeout is a DSP/firmware-side failure
the host currently neither prevents nor recovers from.

## Decision options

### A. Do not unmap when the stop did not complete (prevent the storm)
On `RDMA disable timeout`, mark the stream "not stopped" and keep the IOVA mapping; skip `abox_iommu_unmap()` in
`hw_free` and keep the pages (defer `snd_pcm_lib_free_pages()` to the next `hw_params`/`close` once the RDMA is
confirmed disabled, or to a card-level cleanup).
- Pros: removes the fault cause completely; small, local change; independent of DSP behaviour; no undocumented
  register access.
- Cons: changes the stock lifetime sequence (needs this ADR); one stale IOVA/pages per stuck stream (bounded by the
  number of RDMA channels); needs care that a reopened stream maps cleanly.

### B. Force-stop the RDMA from the host on timeout
Write the RDMA control/barrier registers (or a documented SFR sequence) to disable the channel after the timeout.
- Pros: keeps `hw_free`'s lifetime as stock; recovers the channel.
- Cons: undocumented register semantics; risk of wedging the DSP or the audio block; needs experimentation on a test
  boot (which is exactly what R13's storm makes hard to do safely).

### C. Halt the ABOX CPU on any fault, regardless of the PM check
Remove the `pm_runtime_get_if_active()` short-circuit in `abox_iommu_fault_work_func()` (or add a fallback that
resets the block when register access is unsafe), so an unhandled fault always stops the master.
- Pros: contains any fault source, not just this one; fixes a real gap ("halt never ran").
- Cons: reading/most SFR access on a powered-down block stalls the bus (the reason for the check); may kill audio until
  the next boot; should be combined with A rather than used alone.

### D. Remove the console amplifier (independent of the above)
Drop `console=tty0` from the built-in command line and keep only the bootloader's `console=ram` (+ the 4 MiB ring).
Evidence capture is unchanged (`/proc/last_kmsg`, `dmesg`), but no slow framebuffer console remains in any printk path.
- Pros: protects the whole system from *any* driver's printk flood, not just this one; the panic in S8/X1 was a
  console-flush stall, so this is the direct fix for the "storm panics the phone" half.
- Cons: no on-screen kernel log during boot (the phone still shows the UT splash/UI); needs one boot to confirm the ram
  console still captures the same content (expected: it does — `ignore_loglevel` stays).

## Recommendation
**A + D**, with **C** as a follow-up hardening step once A/D are in place:
- A prevents the storm;
- D removes the stall amplifier for all future printk floods;
- C then becomes a cheap safety net for any other unhandled fault, testable once D makes a storm survivable.

B is not recommended: it depends on undocumented registers and is riskier than preventing the unmap.

## Consequences / test plan
- Implement A (and D in the profile config/cmdline), keep the step-1 throttling.
- One **muted** injection boot (M12.1 procedure): expect fault reports (rate-limited, deferred, counted), no lockup, no
  panic, machine alive to the 900 s dump, full log.
- If the storm is prevented, the injection must be produced by the test hook (deliberate unmap of a live RDMA IOVA),
  not by unbinding a live ABOX parent (which blocked 112 s in X1).
- Suspend work (M12.7) depends on this being closed.
- If A is chosen, the change needs a clean-branch commit, patch export and a publication refresh like any other M11/M12
  driver change.
