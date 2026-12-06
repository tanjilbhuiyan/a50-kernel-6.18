#!/bin/sh
# Prepare a bounded ftrace instance for a diagnostic that may panic.
set -eu
tracefs=/sys/kernel/tracing
instance=$tracefs/instances/m13wake
panic_dump=/proc/sys/kernel/ftrace_dump_on_oops
mounted=0
created=0
old_dump=$(cat "$panic_dump")

cleanup_trace() {
    printf '%s\n' "$old_dump" > "$panic_dump"
    if [ "$created" -eq 1 ]; then
        printf '0\n' > "$instance/tracing_on"
        cat "$instance/trace"
        rmdir "$instance"
    fi
    if [ "$mounted" -eq 1 ]; then
        umount "$tracefs"
    fi
}
trap cleanup_trace EXIT
trap 'exit 1' HUP INT TERM
if [ ! -d "$tracefs/instances" ]; then
    mount -t tracefs tracefs "$tracefs"
    mounted=1
fi
mkdir "$instance"
created=1
printf '0\n' > "$instance/tracing_on"
printf '24\n' > "$instance/buffer_size_kb"
for event in suspend_resume device_pm_callback_start device_pm_callback_end; do
    printf '1\n' > "$instance/events/power/$event/enable"
done
if [ "${1:-}" = clk ]; then
    for event in clk_disable clk_disable_complete clk_unprepare clk_unprepare_complete; do
        printf '%s\n' 'name ~ "*fsys*"' > "$instance/events/clk/$event/filter"
        printf '1\n' > "$instance/events/clk/$event/enable"
    done
fi
printf 'm13wake\n' > "$panic_dump"
printf '1\n' > "$instance/tracing_on"
printf 'M13WAKE_TRACE_ARMED\n'
