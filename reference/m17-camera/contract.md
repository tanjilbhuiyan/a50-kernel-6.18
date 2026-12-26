# M17.2 camera contract, first part (2026-12-27, sources and vendor files, nothing run)

Stock source: `src/samsung-a50-4.14-aa17rf2/drivers/media/platform/exynos/fimc-is2`.

- **Size:** the A50 build compiles 111 objects of the driver, 116,617 lines of C with their direct sources (the whole directory has 790,501). No mainline driver exists for this ISP.
- **Cameras:** 2x5 (hsi2c@138A0000), imx576 (138B0000), gc5035 (138C0000), 4ha (138D0000), focus dw9808 (13930000), flash sm5713. All four are in the live stock DT, one phone revision.
- **Blocks:** CSIS at 0x14400000-0x14430000, ISP 0x144B0000, GDC 0x14630000, SysMMUs 0x14550000 (CAM), 0x14740000 and 0x14770000 (ISP), power domains CAM 0x11864020 and ISP 0x11864080 (child of CAM).
- **On 6.18 already:** CMU_TOP clocks for CAM and ISP, CMU_CAM driver (never used; check its `.clk_name` first, see M17.1), I2C, ION, SysMMU, PMIC rails partly.
- **Missing on 6.18:** CMU_ISP, both power domains, three SysMMU nodes, the driver, its device tree, 30 Samsung headers (bus scaling, snapshot, RKP and iovmm among them, most can become stubs).

## Main risk: Samsung's camera library runs inside the kernel

`fimc_is_lib.bin` (4,432,336 bytes) and `fimc_is_rta.bin` (2,166,976 bytes) on the vendor partition are finished arm64 code. The driver copies them into kernel memory and calls them. They stay on the vendor partition.

- **Fixed addresses:** 11,543 64-bit values of the library and 274 of the RTA file point to 0xffffff80f9…/fa…, there is no relocation table. They must be mapped where 4.14 has them:
  helper 0xffffff80f9fe0000, library 0xffffff80fa000000, RTA behind it, heaps from 0xffffff80fb000000 to 0xffffff80ff100000.
- **On 6.18 (52/48-bit addresses) this range lies in the vmemmap region** (0xffffc1ffc0000000-0xffffffffc0000000), not in vmalloc. The part used for this phone's memory is about 0xfffffdffc0000000-0xfffffdffe4000000.
  Ours is far above it. **Passed in an emulator (QEMU, Cortex-A53 and A72), not run on the phone yet:** range unused, both files identical after loading, all six start/stop calls return 0, 0 kernel faults. So: map it by hand before the camera starts, no change of the address size needed.
- The library calls the kernel only through a table of functions the driver passes. No SVC, SMC or HVC instruction found; 33 + 7 system register accesses (count over the raw file, may include data) must be looked at.
- Kernel hardening: CFI and shadow call stack are off in our config, so calls in both directions are possible.

## How to test

The Ubuntu Touch camera app crashes on stock too (UD4), stock's working camera is in Waydroid. So: first a small V4L2 test program of ours, then Waydroid (M17.4) for the stock HAL. The stock capture test is still to be done.
