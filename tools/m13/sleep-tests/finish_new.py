import json,hashlib,subprocess,sys
from pathlib import Path
R=Path("/home/bs01808/Development/RnD/ubuntu-touch/a50-kernel-6.18")
new,old,tree,text=sys.argv[1:5]
def h(p): return {"size":p.stat().st_size,"sha256":hashlib.sha256(p.read_bytes()).hexdigest()}
d=json.loads((R/f"reference/m13-power/{old}-inputs.json").read_text()); files={}
for k,v in d["files"].items():
    if k=="tools/review/build_rve.py": continue            # recorded below; never flashed
    k2=k.replace(old,new); files[k2]=h(R/k2)
    if k==k2 and "tools/" not in k: assert files[k2]["sha256"]==v["sha256"],k   # DTBO and the stock fallback stay the same
K=R/tree; assert not subprocess.check_output(["git","-C",str(K),"status","--short"],text=True).strip()
out={"test":text,"kernel_commit":subprocess.check_output(["git","-C",str(K),"rev-parse","HEAD"],text=True).strip(),"files":files,"build_script_at_build":h(R/"tools/review/build_rve.py")}
(R/f"reference/m13-power/{new}-inputs.json").write_text(json.dumps(out,indent=2)+"\n")
b=files[f"src/m10/boot-{new}.img"]; assert b["size"]<53624832
print(new,out["kernel_commit"][:9],"BOOT",b["sha256"][:16],b["size"],"DT",files[f"src/m10/dt-{new}.img"]["sha256"][:16])
