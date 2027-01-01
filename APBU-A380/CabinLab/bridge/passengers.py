"""Build the offline gate adapter locally. Validate all generated coordinates before compilation."""
import os, hashlib
from ladders import ladders
from space import envelope
from events import event_header
from layers import layer_header
from birds import bird_header
from cargo import cargo_header, cargo_script
from pathlib import Path
import subprocess
import shutil
from tempfile import TemporaryDirectory

def boarding_order(plan):
    # Rear rows first as on the stock aircraft. Alternate decks when both
    # have free seats, so light flights can use both parts of the cabin.
    seats = plan["seats"]
    if not 10 <= len(seats) <= 36:
        raise ValueError("原生检票适配目前支持 10 到 36 座")
    decks = [sorted((i for i, seat in enumerate(seats) if seat["d"] == d),
                    key=lambda i: (int(seats[i]["label"][:-1]) * -1, seats[i]["y"]))
             for d in (0, 1)]
    order = [deck[i] for i in range(max(map(len, decks))) for deck in decks if i < len(deck)]
    if sorted(order) != list(range(len(seats))):
        raise ValueError("座位编号必须连续且唯一")
    return order

def msvc():
    env = os.environ.copy()
    if env.get("VSCMD_ARG_TGT_ARCH") == "x64" and shutil.which("cl"):
        return env
    vswhere = Path(env["PROGRAMFILES(X86)"]) / "Microsoft Visual Studio/Installer/vswhere.exe"
    vs = subprocess.check_output([vswhere, "-latest", "-products", "*", "-requires",
                                  "Microsoft.VisualStudio.Component.VC.Tools.x86.x64",
                                  "-utf8", "-property", "installationPath"]).decode("utf8").strip()
    if not vs:
        raise RuntimeError("需要 Visual Studio Build Tools 的 x64 C++ 编译器和 Windows SDK")
    setup = Path(vs) / "VC/Auxiliary/Build/vcvars64.bat"
    result = subprocess.check_output(["cmd.exe", "/d", "/u", "/c", "vcvars64.bat >nul && set"],
                                     cwd=setup.parent).decode("utf-16le")
    for line in result.splitlines():
        key, sep, value = line.partition("=")
        if key and sep:
            env[key.upper()] = value
    return env

def vectors(name, points, size):
    if len(points) != size or any(len(v) != 3 for v in points):
        raise ValueError(f"{name} 坐标数有误")
    data = [float(x) for p in points for x in p]
    if not all(abs(x) < 10000 for x in data):
        raise ValueError(f"{name} 坐标超出布局范围")
    return f"constexpr double {name}[]={{" + ",".join(f"{x:.6f}" for x in data) + "};\n"

def door_stations(plan):
    # Original seal test visits the main door followed by the two wing
    # exits. Its separate cargo-ramp selector remains outside this list.
    ids = [d["index"] for d in plan["doors"] if d["kind"] == 7]
    if (not ids or 0 not in ids or len(ids) != len(set(ids))
            or any(type(i) is not int or not 0 <= i <= 127 for i in ids)):
        raise ValueError("客舱门必须有唯一的原生站点编号并保留登机门 0")
    stations = [(7, i) for i in sorted(ids)] + [(9,-1),(10,-1),(0,0)]
    rows = ",".join("{%d,%d}" % pair for pair in stations)
    return "constexpr signed char doorStations[][2]={" + rows + "};\n"

def aircraft(plan):
    service = plan['service']
    config = vectors("faults", service['faults'], 10)
    # Native engine fire is at the mount + (40,0,68). Centre it
    # over the pylon, reachable from the top side of the wing.
    mounts = [[x - 40, y, z - 25] for x,y,z in service["engine"]]
    config += vectors("mounts", mounts, 2)
    return config+door_stations(plan)+ladders(plan)+envelope(plan)+event_header(plan)+layer_header(plan)+bird_header(plan)+cargo_header(plan)

def compile_gate(plan, multiplier, folder, *, crew=False, awake=False):
    if type(multiplier) is not int or multiplier not in (1,2,3):
        raise ValueError("载客倍率只能是 1、2 或 3")
    order = boarding_order(plan)
    root = Path(__file__).resolve().parents[1]
    config = f"constexpr int multiplier={multiplier};\nconstexpr int seatOrder[]={{" + ",".join(map(str, order)) + "};\n"
    row_x = [float(s["x"]) for s in plan["seats"][::2]]
    if not all(abs(x) < 10000 for x in row_x):
        raise ValueError("坐标超出布局范围")
    config += "constexpr float rowX[]={" + ",".join(f"{x:.4f}f" for x in row_x) + "};\n"
    config += aircraft(plan)
    env = msvc()
    target = Path(folder).resolve()
    if target != Path(folder).absolute():
        raise ValueError("请使用离线项目实际路径")
    signature = hashlib.sha256(config.encode("ascii") + b"".join(f.read_bytes() for f in sorted((root/"native").glob("*")) if f.suffix in (".cpp",".hpp",".asm"))).hexdigest()[:16]
    dll = target / ("CabinLabCrew.dll" if crew else f"CabinLabPassengers-{signature}.dll")
    with TemporaryDirectory(prefix="gate-",dir=target) as tmp:
        (Path(tmp)/"cabin.hpp").write_text(config,encoding="ascii")
        compiler = shutil.which("cl.exe",path=env["PATH"])
        if not compiler:
            raise RuntimeError("找不到 x64 C++ 编译器")
        assembler = shutil.which("ml64.exe",path=env["PATH"])
        if not assembler:
            raise RuntimeError("找不到 x64 MASM 编译器")
        frames = ["cargo_frame", "surfaces", "layers", "flight", "boarding"]
        # Keep the 64-bit table and assembly stride for existing rack layouts.
        bank_flags = ["/DCABINLAB_DUAL_FLOOR"] if sum(bool(m["rail"]) for m in plan["mounts"])==2 else []
        for source in frames:
            subprocess.run([assembler, "/nologo", "/c", *bank_flags, f"/Fo{source}.obj", root/f"native/{source}.asm"],
                           env=env, cwd=tmp, check=True)
        defines = ["/DCABINLAB_CREW"] if crew else []
        if awake:
            defines.extend(("/DCABINLAB_AWAKE", "/EHsc"))
        subprocess.run([compiler,*defines,*bank_flags,"/nologo","/std:c++17","/O2","/W4","/WX","/MT","/LD","/utf-8",
                        "/I.",root/"native/passengers.cpp",*[f"{s}.obj" for s in frames],"/link","/INCREMENTAL:NO","/OUT:gate.dll",
                        "/IMPLIB:gate.lib","onecore.lib"],env=env,cwd=tmp,check=True)
        os.replace(Path(tmp)/'gate.dll',dll)
    path = "./CabinLabCrew.dll" if crew else dll.as_posix()
    if any(c in path for c in ("'", "\n", "\r")):
        raise ValueError("不支持的组件路径")
    return f"""local function loadLayoutFunction(symbol)
 local fn,why=package.loadlib('{path}',symbol)
 if not fn then
  out('GATE_LOAD_FAILED',symbol,why)
  error('Offline aircraft component unavailable')
 end
 return fn
end
""" + cargo_script(plan) + f"""local selectHatch,selectWing,acceptNext
local function installGate()
 local enable=loadLayoutFunction('CabinLabPassengers')
 selectHatch=loadLayoutFunction('CabinLabHatch')
 selectWing=loadLayoutFunction('CabinLabWing')
 acceptNext=loadLayoutFunction('CabinLabAcceptNext')
 if not enable(true) then
  out('GATE_LOAD_FAILED','27809580 mismatch or offline check failed')
  error('Offline aircraft layout unavailable')
 end
 out('NATIVE_GATE',{multiplier},{len(order)})
end
"""
