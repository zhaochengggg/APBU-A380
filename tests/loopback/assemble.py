"""Assemble isolated loopback probes without editing the offline player's sources."""
from pathlib import Path
import sys

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
CABIN = ROOT / "APBU-A380" / "CabinLab"
sys.path.insert(0, str(CABIN / "bridge"))
import launch
import snapshots

# name -> (host layout, client layout, probe)
CASES = {
    "stock":     (None, None, "stock"),
    "host-only": ("02", None, "hostOnly"),
    "doors":     ("02", "02", "doors"),
    "gate01":    ("01", "01", "boarding"),
    "gate02":    ("02", "02", "boarding"),
    "hold":      ("02", "02", "hold"),
    "observe":   ("02", "02", "observe"),
    "correct":   ("02", "02", "coordinates"),
}
SIGNATURES = {"01": "8a4cf80552e8", "02": "cd0b935328ca"}


def require(ok, message):
    if not ok:
        raise ValueError(message)


def replace_once(text, marker, value):
    require(text.count(marker) == 1, f"Probe no longer matches source at {marker!r}")
    return text.replace(marker, value, 1)


def lua(name):
    return (HERE / "probes" / (name + ".lua")).read_text("utf8").rstrip()


def probe(name):
    """Common prologue, measurements and timeline are shared between the original runs."""
    opening = lua("connect") + "\n"
    if name == "stock":
        return opening + lua(name)
    opening += lua("inspect") + "\n"
    if name == "hostOnly":
        return opening + lua(name)
    if name in ("doors", "boarding"):
        scene = lua(name)
    else:
        observe = name in ("observe", "coordinates")
        scene = replace_once(lua("hold"), "-- @observer",
                             lua("trace") + "\n" + lua(name) if observe else "")
        scene = replace_once(scene, "-- @inspect",
                             "  for k,a in pairs(tracked)do examine(math.floor(t),a)end" if observe else "")
        scene = replace_once(scene, "-- @correct", ";materialize(tm)" if name == "coordinates" else "")
    setup, step = scene.split("-- @step\n")
    base = replace_once(lua("paired"), "-- @setup", setup.rstrip())
    return opening + replace_once(base, "-- @step", step)


def layout(version, folder, *, native):
    model = next(s for s in snapshots.saved() if s["id"] == version)
    require(snapshots.sig(model) == SIGNATURES[version], "Unexpected layout for these measurements")
    path = folder / f"model{version}.lua"
    launch.build(model, path, 3 if native else None)
    return path.read_text("utf8")


def assemble(case, host, models, port):
    require(type(port) is int and 1024 <= port < 65536, "Invalid loopback port")
    server, client, scenario = CASES[case]
    version = server if host else client
    role = "true" if host else "false"
    if not version:
        body = (CABIN / "src/common.lua").read_text("utf-8-sig")
    else:
        # The QA timeline replaces live.lua in memory. Keep fail-closed process
        # and build checks in the native adapter and never edit the real launcher.
        body, marker, _ = models[version].partition("-- Player-controlled standalone game.")
        require(marker, "Unexpected live entry point")
        body = replace_once(body, "assert(sys:IsStandalone(p),'Standalone only')",
                            "assert(not sys:IsStandalone(p) and sys:IsServer(p)==netHost and "
                            "#FindAllOf('TJCrew')==2,'Two local test peers required')")
        body = f"local netHost={role}\n" + body
        if not host:
            # Client binds the host's replicated seats and doors by Kind / Index.
            start = body.index("   a=spawn(p,'TJStation',d.x")
            end = body.index("  else a=station(d.kind)end", start)
            body = body[:start] + ("   a=assert(station(d.s<0 and 9 or 10,d.id),"
                                   "'waiting for replicated door')\n") + body[end:]
            start = body.index("  if not valid(seat[i]) then")
            end = body.index("  local a=seat[i]", start)
            body = body[:start] + "  assert(valid(seat[i]),'missing replicated chair '..i)\n" + body[end:]
    code = probe(scenario).replace("__HOST__", role).replace("__PORT__", str(port))
    code = code.replace("__SYNC__", str(port))
    require("-- @" not in code and "__HOST__" not in code, "Incomplete test entry point")
    return body + "\n" + code + "\n"
