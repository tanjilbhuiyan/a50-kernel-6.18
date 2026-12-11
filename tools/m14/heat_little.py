import os, signal, subprocess, sys, time
from pathlib import Path
T = Path('/sys/kernel/tracing'); TH = Path('/sys/class/thermal')
zone = next(p for p in TH.glob('thermal_zone*') if (p/'type').read_text().strip() == 'little-thermal')
policy = Path('/sys/devices/system/cpu/cpufreq/policy0')
state = Path('/sys/class/thermal')/zone.name
cdev = {p.resolve() for p in zone.glob('cdev[0-9]*') if p.is_symlink() and (p/'type').read_text().strip() == 'cpufreq-cpu0'}
cdev = cdev.pop()
def up(): return float(Path('/proc/uptime').read_text().split()[0])
def log(e, d): print(f'HEATL_{e} t={up():.2f} {d}', flush=True)
for ev in ('thermal/thermal_temperature','thermal/cdev_update','thermal/thermal_zone_trip','power/cpu_frequency'):
    ctl = T/'events'/ev/'enable'
    if ctl.exists(): ctl.write_text('1')
(T/'buffer_size_kb').write_text('8192'); (T/'trace').write_text(''); (T/'tracing_on').write_text('1')
log('START', f'zone={zone.name} max={policy.joinpath("scaling_max_freq").read_text().strip()} temp={zone.joinpath("temp").read_text().strip()}')
worker = 'import os,sys,time\nos.sched_setaffinity(0,{int(sys.argv[1])})\nd=float(sys.argv[2])\nwhile time.monotonic()<d:\n    for i in range(16384): pass\n'
deadline = time.monotonic() + 90
kids = [subprocess.Popen([sys.executable,'-I','-c',worker,str(c),str(deadline)]) for c in range(4)]
peak = 0; capped = False; nxt = time.monotonic()
try:
    while time.monotonic() < deadline:
        temp = int(zone.joinpath('temp').read_text()); peak = max(peak, temp)
        lim = int(policy.joinpath('scaling_max_freq').read_text()); st = int(cdev.joinpath('cur_state').read_text())
        if lim == 1326000 and st > 0:
            log('CAP', f'temp_mc={temp} max_khz={lim} state={st} peak_mc={peak}'); capped = True; break
        if time.monotonic() >= nxt:
            log('HEAT', f'temp_mc={temp} max_khz={lim} state={st} peak_mc={peak}'); nxt += 5
        if temp >= 85000: log('CUTOFF', f'temp_mc={temp}'); break
        time.sleep(0.25)
finally:
    for k in kids:
        if k.poll() is None: k.kill()
    for k in kids: k.wait(timeout=3)
(T/'tracing_on').write_text('0')
data = (T/'trace').read_text(errors='replace').splitlines()
keep = [l for l in data if 'little-thermal' in l or 'cpufreq-cpu0' in l or 'cpu_frequency' in l]
Path('/var/log/m13/m142m-little.txt').write_text('\n'.join(keep)+'\n')
log('END', f'capped={capped} peak_mc={peak} trace_lines={len(keep)} file=/var/log/m13/m142m-little.txt')
