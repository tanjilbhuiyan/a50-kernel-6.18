#!/usr/bin/env python3
"""Reproduce m142i's stale cooling request using the actual governor helper."""
from pathlib import Path
import re
import subprocess
import sys
from tempfile import TemporaryDirectory

PATH = 'drivers/thermal/gov_step_wise.c'
FIXTURE = r'''
#include <stdbool.h>
#include <limits.h>
#include <stdio.h>
#define THERMAL_NO_TARGET ULONG_MAX
#define dev_dbg(...) do { } while (0)
#define clamp(v, lo, hi) ((v) < (lo) ? (lo) : ((v) > (hi) ? (hi) : (v)))
#define min(a, b) ((a) < (b) ? (a) : (b))
enum thermal_trend { THERMAL_TREND_RAISING, THERMAL_TREND_DROPPING, STABLE };
struct thermal_cooling_device;
struct ops { void (*get_cur_state)(struct thermal_cooling_device *, unsigned long *); };
struct thermal_cooling_device { struct ops *ops; unsigned long current; };
struct thermal_instance {
    struct thermal_cooling_device *cdev;
    unsigned long lower, upper, target;
    bool initialized;
};
static void read_current(struct thermal_cooling_device *dev, unsigned long *state)
{
    *state = dev->current;
}
'''
CASES = r'''
static unsigned long update(struct thermal_instance *trips, enum thermal_trend trend,
                            bool first_trip_active)
{
    unsigned long target = 0;
    for (int i = 0; i < 4; i++) {
        trips[i].target = get_target_state(&trips[i], trend, first_trip_active && i == 0);
        if (trips[i].target != THERMAL_NO_TARGET && trips[i].target > target)
            target = trips[i].target;
    }
    return target;
}

int main(void)
{
    struct ops ops = { read_current };
    struct thermal_cooling_device cdev = { &ops, 10 };
    struct thermal_instance trips[] = {
        { &cdev, 4, 4, 4, true }, { &cdev, 7, 7, 7, true },
        { &cdev, 10, 10, 10, true }, { &cdev, 12, 12, THERMAL_NO_TARGET, true },
    };
    struct thermal_instance range = { &cdev, 0, 12, 10, true };
    unsigned long dropped = update(trips, THERMAL_TREND_DROPPING, false);
    cdev.current = dropped;
    unsigned long stable = update(trips, STABLE, false);
    unsigned long active = update(trips, THERMAL_TREND_RAISING, true);
    cdev.current = 10;
    printf("%lu %lu %lu %lu\n", dropped, stable, active,
           get_target_state(&range, THERMAL_TREND_RAISING, true));
}
'''


def run_case(work, label, source, expected):
    match = re.search(r'static unsigned long get_target_state\(.*?\n\}', source, re.S)
    if not match:
        raise ValueError('cannot find the governor helper')
    c = work / f'{label}.c'
    binary = c.with_suffix('')
    c.write_text(FIXTURE + match[0] + CASES)
    subprocess.run(['cc', '-std=c11', '-Wall', '-Wextra', '-Werror', c, '-o', binary], check=True)
    got = tuple(map(int, subprocess.check_output([binary], text=True).split()))
    if got != expected:
        raise AssertionError((label, got, expected))
    print(f'{label}: dropped={got[0]} stable={got[1]} active={got[2]} range_raise={got[3]}')


def main():
    if len(sys.argv) != 2:
        raise SystemExit('usage: check_step_wise.py KERNEL_TREE')
    tree = Path(sys.argv[1])
    old = subprocess.check_output(['git', '-C', tree, 'show', f'beffb002e:{PATH}'], text=True)
    with TemporaryDirectory(prefix='a50-step-wise-') as directory:
        run_case(Path(directory), 'm142i', old, (7, 7, 7, 11))
        run_case(Path(directory), 'fixed', (tree / PATH).read_text(), (0, 0, 4, 11))


if __name__ == '__main__':
    main()
