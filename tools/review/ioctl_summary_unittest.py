#!/usr/bin/env python3
"""M1-R3 fixture test for tools/ioctl_summary.py's capture parser (no kernel tree needed).

Cases: a complete call with nested parentheses in the argument, an unfinished/resumed pair on one thread, a strace
32-bit notice spliced into a call line, an unparseable line, and an unfinished call that never resumes.
"""
from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import ioctl_summary as s  # noqa: E402

cap = (
    '[pid   10] ioctl(3</dev/mali0>, _IOC(_IOC_READ|_IOC_WRITE, 0x80, 0x3, 0x10), {flags=(1<<2)|(1<<3)}) = 0\n'
    '[pid   11] ioctl(4</dev/hwbinder>, BINDER_WRITE_READ <unfinished ...>\n'
    '[pid   10] ioctl(3</dev/mali0>, KBASE_IOCTL_VERSION_CHECK/bin/strace: [ Process PID=12 runs in 32 bit mode. ]\n'
    ', 0x7f) = 0\n'
    '[pid   11] <... ioctl resumed>, 0x7ffd) = 0\n'
    '[pid   13] ioctl(garbage\n'
    '[pid   14] ioctl(5</dev/snd/pcmC0D0p>, SNDRV_PCM_IOCTL_WRITEI_FRAMES <unfinished ...>\n'
)
abi, calls, skipped = s.parse_capture(cap)
assert abi == '32', abi
reqs = [c[2] for c in calls]
assert '_IOC(_IOC_READ|_IOC_WRITE, 0x80, 0x3, 0x10)' in reqs, reqs        # nested parentheses kept
assert 'BINDER_WRITE_READ' in reqs, reqs                                  # unfinished + resumed joined
assert [c for c in calls if c[2] == 'BINDER_WRITE_READ'][0][4] == '0'
reasons = sorted(r for r, _ in skipped)
assert 'unfinished, never resumed' in reasons and 'unparsed' in reasons, reasons
print(f'ioctl parser: {len(calls)} calls parsed, {len(skipped)} counted as skipped ({", ".join(reasons)}): PASS')
