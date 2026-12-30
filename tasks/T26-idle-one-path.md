# T26 — One code path for processor idle
Status: todo · Group: D (Newer and open drivers) · Size: S · Needs: laptop, one flash · From: M12.7, M13.5

## Goal
Only one of `exynos-cpupm.c` and `exynos-pmu.c` handles idle.

## Steps
1. Find out what `exynos-cpupm.c` still does at run time.
2. Move the needed part to `exynos-pmu`, remove the rest.

## Done when
- [ ] Idle times per core as before.
- [ ] Current with the screen off not higher.
