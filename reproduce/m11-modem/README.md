# Build the experimental modem stack (M11)

This profile adds the clean M11 modem series to the M10.4 audio stack and boots the **I9 runtime**:
- Shannon CP IPC: `mcu_ipc` (mailbox), `shm_ipc` (shared memory), `modem_v1` (control/link devices, SIPC) and the
  SS310AP modem interface, so the stock `cbd`/`rild`/`ofono` path works as on stock;
- the ABOX **VSS** voice path (call audio through the modem);
- the ADR-0011/0012 runtime: a RAM copy of the six modem EFS files from a transient read-only mount (EFS is never
  written), the M11 device policy (M6.4 policy plus read+mknod of the audited radio partition), and the
  `bluebinder.service` runtime mask that replaces the M5 built-in command-line mask (ADR-0008).

From a new clone, with the [same host prerequisites as the stable build](../m8/README.md):

```sh
python3 -I tools/reproduce_m11_modem.py --jobs 16
```

No private kernel worktree, backup, `ubuntu.img` or phone is needed. The builder is the stable one (`tools/reproduce_m8.py`)
with this profile's 114-patch/config/runtime lock; the only added step is staging the M11 device policy over the M6.4
`/a50/m64/prepare_policy.sh`. The build:
- replays the patches and verifies the clean tree (`kernel_tree` in `sources.lock.json`);
- resolves the config without drift and runs the storage guard/sense tests;
- builds Image, raw DTB and BOOT, and checks the DTB, the I9 cpio and the I9 init against locked hashes.

It never flashes. Outputs land under `src/reproduce-m11-modem/`. `--work`, `--cache`, `--assets` and `--prepare-only`
mean the same as in the stable builder.

## Source
- The 15 M11 patches are in [m112-wip-patches](../../reference/m11-modem/m112-wip-patches/) (mcu_ipc/shm_ipc import and
  build, the Shannon mailbox/shared-memory and modem DT nodes, `modem_v1` import/build/4.14-debug removal/ACPM-window
  handling/CP offset/`boot_devices` names, the MIP4 event-format fallback and the ABOX VSS path).
- The config is the M10.4 profile config plus the modem/VSS symbols (`tools/m11/make_public_m11.py`), with the
  built-in `systemd.mask=bluebinder.service` word removed and localversion `-a50-m11`.
- The I9 runtime is I6 + the ADR-0011 modem EFS hook ([i7-init-delta.patch](../../reference/m11-modem/i7-init-delta.patch)),
  the M11 device policy and the bluebinder runtime mask
  ([i9-init-delta.patch](../../reference/m11-modem/i9-init-delta.patch)).

## Evidence
Phone tests: [M11.1](../../log/2026-11-29-M11.1-modem-contract.md), [M11.2](../../log/2026-11-29-M11.2-modem-ipc.md),
[M11.3](../../log/2026-11-30-M11.3-ril-ofono.md) and [M11.4](../../log/2026-11-30-M11.4-modem-integration.md).
- CP online, `cbd`/`rild`/`rild1` running, LTE registration, outgoing/incoming calls with voice through the VSS path,
  SMS sent and received.
- M11.4 S7: the boot dump's command line carries only the three M12 power masks; `bluebinder.service` is
  `masked-runtime`/`inactive` with no restarts; `multi-user` running with 0 failed units; stock restored and verified.
- M11.4 S7w: Wi-Fi association with the modem stack up (5 GHz, IP present, gateway reachable).
- The locked DTB and I9 cpio equal the phone-tested S7 build; the Image is not hash-locked because the tested build
  additionally carried the project's diagnostic options (`-a50-diag`, the timed dump timer, debug symbols).

## Limits
- **Bluetooth A2DP** was not re-tested on this stack (the M10.4 C7 check still needs the owner's speaker).
- **R13** (`docs/07-risks.md`): an intermittent ABOX SysMMU fault storm at `IOVA_RDMA_BUFFER(2)` panicked one boot at
  88 s (1 of 5 boots); the root cause is not established and the fault report is not rate-limited yet.
- Uplink call voice is only "apparently working" (the two phones were held together in the M11.3 test).
- The camera provider still crashes in Samsung's camera library (M13); ADR-0006 and ADR-0010 stay in force; CPU/AUD
  DVFS is not available (M12).

A raw DTB is not a partition image. Any device test still requires the owner, compatible Ubuntu Touch/vendor contents
and verified stock rollback.
