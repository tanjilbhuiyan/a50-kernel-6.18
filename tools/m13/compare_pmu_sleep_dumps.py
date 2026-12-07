#!/usr/bin/env python3
"""Compare complete A50SLP register dumps from the stock and 6.18 runs."""

import argparse
import re
from pathlib import Path


REGISTER_COUNT = 245
FIRST_OFFSET = 0x0024
ENTER = re.compile(r"\bA50SLP enter ([\da-f]{4}=[\da-f]{8}(?: [\da-f]{4}=[\da-f]{8})*)\b", re.I)
CPU_OFF = re.compile(r"\bA50SLP cpu_off cpu([0-7]) state=(0x[\da-f]+|0)\b", re.I)


def latest_snapshot(path):
    registers = {}
    cpu_off = {}
    snapshot = None
    for line in path.read_text(errors="replace").splitlines():
        match = CPU_OFF.search(line)
        if match:
            cpu = int(match[1])
            if cpu in cpu_off:
                cpu_off.clear()
            cpu_off[cpu] = int(match[2], 0)
        match = ENTER.search(line)
        if not match:
            continue
        for pair in match[1].split():
            offset, value = (int(field, 16) for field in pair.split("="))
            if offset == FIRST_OFFSET:
                registers.clear()
            elif not registers or offset <= max(registers):
                raise ValueError(f"{path}: PMU offsets are missing or out of order at 0x{offset:04x}")
            registers[offset] = value
        if len(registers) == REGISTER_COUNT:
            snapshot = registers, cpu_off
            registers, cpu_off = {}, {}

    if snapshot is None or registers:
        raise ValueError(f"{path}: latest PMU snapshot is incomplete")
    return snapshot


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("stock", type=Path)
    parser.add_argument("candidate", type=Path)
    args = parser.parse_args()
    try:
        stock_regs, stock_cpus = latest_snapshot(args.stock)
        port_regs, port_cpus = latest_snapshot(args.candidate)
        if stock_regs.keys() != port_regs.keys():
            raise ValueError("stock and candidate snapshots use different PMU offsets")
        if stock_cpus.keys() != set(range(1, 8)) or port_cpus.keys() != set(range(1, 8)):
            raise ValueError("a CPU_OFF state is missing from the latest sleep attempt")
    except (OSError, ValueError) as exc:
        parser.error(str(exc))

    changed = [offset for offset in sorted(stock_regs) if stock_regs[offset] != port_regs[offset]]
    print(f"PMU offsets: {len(stock_regs)}, changed: {len(changed)}")
    print("offset\tstock\tport\txor")
    for offset in changed:
        stock, port = stock_regs[offset], port_regs[offset]
        print(f"0x{offset:04x}\t0x{stock:08x}\t0x{port:08x}\t0x{stock ^ port:08x}")
    print("cpu\tstock-off\tport-off")
    for cpu in range(1, 8):
        print(f"{cpu}\t{stock_cpus[cpu]:#x}\t{port_cpus[cpu]:#x}")


if __name__ == "__main__":
    main()
