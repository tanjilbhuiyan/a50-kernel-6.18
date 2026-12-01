# ADR-0013 — Contain the ABOX fault storm at its source (RDMA stop timeout) and remove the console amplifier

Status: **Accepted** (2026-12-01, owner: "work on M12.1 and complete it", after the R2 containment boot; confirmed explicitly by the owner the same day: "accept ADR-0013 A+D+E") · Affects: M12.1 (R13), M10.3 audio, M12.7 suspend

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

## Measurement (2026-12-01, R1/R1b — `log/2026-12-01-m12.1-containment-boot.md`)
- **D is validated:** with `console=tty0` removed the kernel console list is `ram` only and the timed dump is complete
  (970 KB, `dump_after=900`); evidence capture is unchanged.
- **Throttling works:** a deliberate unmap of a live RDMA ring produced **27,407,753 faults in ~48 s (≈570k/s)** but
  only **55** printed report lines (rate limit + `printk_deferred`), each carrying the running count.
- **C as written is ineffective:** `ABOX CPU halted after an IOMMU fault` fired 5 s into the storm and the DSP kept
  faulting (2.7M → 27.4M). `abox_cpu_enable(false)` cannot stop a wedged DSP/DMA.
- **The panic is IRQ starvation, not console:** `soft lockup - CPU#0 stuck for 46s [irq/81-dwc3]` → panic, with
  `console=tty0` already gone and only 55 lines printed. ~570k SysMMU/ABOX fault IRQs per second on CPU0 starve the
  USB IRQ thread (the fault handler is per-fault, blocking/unblocking the SysMMU).
- The A-path was not exercised in R1b: `pactl unload-module module-sine` does not close the HAL's ALSA stream, so no
  STOP/`hw_free` ran with the forced timeout.

## Recommendation
**A + D**, and replace C with a containment that stops the *master*, not the DSP core (call it **E**):
- **A (mandatory):** prevents the storm. Nothing else saves the machine once a live ring is unmapped.
- **D (validated):** removes the framebuffer console from every printk path; keep it.
- **E (instead of C):** on the first ABOX IOMMU fault, quiesce the master's transactions — mask/disable that master's
  SysMMU fault IRQ and/or force the ABOX DMA block off (reset), so a wedged DSP cannot generate hundreds of thousands
  of IRQs per second. `abox_cpu_enable(false)` is not enough. Also consider the SysMMU fault IRQ affinity so one bad
  master cannot starve the USB IRQ thread.
- The A-path test must close a real ALSA stream (kill PulseAudio or use `aplay` directly), not unload `module-sine`.

B is not recommended: it depends on undocumented registers and is riskier than preventing the unmap.

## Decision (accepted 2026-12-01)
1. **A** — `abox_rdma_disable_barrier()` reports whether the RDMA stopped; on a timeout `hw_free` keeps the IOMMU
   mapping and the pages, `hw_params` refuses to remap while the RDMA still runs (`-EBUSY`) and clears the stale mapping
   once it stopped, `close` drops a kept mapping once the DSP stopped, `START` clears the flag.
2. **E** — past 1000 faults/s the SysMMU fault stays pending and its IRQ is disabled, so the faulting master stalls
   (re-armed on the next SysMMU enable); the ABOX handler's own report is per-callsite rate-limited, counted and
   deferred (`printk_deferred`), and the SysMMU report likewise.
3. **D** — `console=tty0` is dropped from the built-in command line; the kernel console is the bootloader's
   `console=ram` plus the 4 MiB ring (evidence unchanged).
4. **C (halt the ABOX CPU) is kept as-is as a best-effort dump, not as the containment**: R1b showed it does not stop a
   wedged DSP.
5. **B (host force-stop of the RDMA)** is not taken.
6. The R2 test hook (a debugfs file to unmap a live ring / force a stop timeout) is **not** part of the clean tree; it
   lives on the test branch only.

Evidence: A-path validated (mapping kept on a timed-out stop, cleared on reopen, 0 faults); deliberate live-ring unmap
-> one "fault storm" report 2.3 ms later, IRQ disabled, master stalled, 5 fault lines total, no lockup/panic, machine
alive to the 900 s dump (`log/2026-12-01-m12.1-containment-boot.md` R2). Limit: the re-arm path was not exercised, so
after a storm the audio path stays dead until the SysMMU is re-enabled (in practice a reboot).

## Consequences / test plan
- Implement A (and D in the profile config/cmdline), keep the step-1 throttling.
- One **muted** injection boot (M12.1 procedure): expect fault reports (rate-limited, deferred, counted), no lockup, no
  panic, machine alive to the 900 s dump, full log.
- If the storm is prevented, the injection must be produced by the test hook (deliberate unmap of a live RDMA IOVA),
  not by unbinding a live ABOX parent (which blocked 112 s in X1).
- Suspend work (M12.7) depends on this being closed.
- If A is chosen, the change needs a clean-branch commit, patch export and a publication refresh like any other M11/M12
  driver change.
