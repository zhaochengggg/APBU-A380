"""Opt-in, Windows only. One headless server plus one peer, on 127.0.0.1 only."""
import argparse
from contextlib import ExitStack
from datetime import datetime
from pathlib import Path
import shutil
import socket
import subprocess
import sys
from tempfile import TemporaryDirectory
import time

from assemble import ROOT, CASES, assemble, layout, require

sys.path.insert(0, str(ROOT))
from prepare import BIN, EXE, GAME, LAB, check

ROLES = ("host", "guest")
LOOPBACK = "127.0.0.1"
MOD = Path("ue4ss/Mods")
FILES = {
    EXE: GAME,
    "ue4ss/UE4SS.dll": "3843d81a8280096b0de3c750eebf15507e374c250dc551cbf07e7be7acc1e2ba",
    "dwmapi.dll": "21fafb3e49958e2b16721d57d5c1af3efcaaae6d91a430bb6124a67e80f5fb42",
}
FLAGS = (
    "-nosteam", "-NoEOS", "-NoOnlineSubsystem", "-NoSound", "-unattended",
    "-NoCrashDialog", "-NoSend", "-NoAnalytics", "-NoScreenMessages",
    "-ini:Engine:[OnlineSubsystem]:DefaultPlatformService=Null",
    "-nullrhi", "-multiprocess", "-NoSplash", "-NoLoadingScreen", "-NoMessaging",
    "-NoLiveCoding", "-NoXGE", "-NoVoice", "-ini:Engine:[Voice]:bEnabled=false",
    "-ini:Engine:[OnlineSubsystem]:bHasVoiceEnabled=false", "-MULTIHOME=127.0.0.1",
    "-NoSteamNetDriver", "-NoSteamSockets", "-ExecCmds=t.MaxFPS 38",
)


def validate(lab):
    require(lab.is_dir() and lab.resolve() == lab, "Prepare an isolated lab with prepare.py first")
    for entry in [lab, *lab.rglob("*")]:
        require(not entry.lstat().st_file_attributes & 0x400, "Unexpected link or reparse point in lab")
    for filename, digest in FILES.items():
        check(lab / BIN / filename, digest)
    mods = lab / BIN / MOD
    require((mods / "mods.txt").read_text("ascii").strip() == "DeckProbe : 0", "Offline lab busy")
    require({p.name for p in mods.iterdir()} == {"DeckProbe", "mods.txt"}, "Unexpected mods")


def stage(work, role, code):
    target = work / role / "lab"
    require(target.resolve().is_relative_to(work) and not target.exists(), "Unsafe test workspace")
    shutil.copytree(LAB, target, ignore=shutil.ignore_patterns("Saved", "Crashes", "Logs", "*.log"))
    validate(target)
    (work / role / "profile").mkdir()
    mods = target / BIN / MOD
    (mods / "DeckProbe/Scripts/main.lua").write_text(code, "utf8", newline="\n")
    (mods / "mods.txt").write_text("DeckProbe : 1\n", "ascii")


def stop(child):
    if child.poll() is None:
        child.terminate()
        child.wait(timeout=8)


def supervise(work, port, psutil, stack):
    children = {}

    def start(role):
        here = work / role
        binary = here / "lab" / BIN
        args = [str(binary / EXE), *FLAGS, f"-UserDir={here / 'profile'}"]
        if role == "host":
            args.append(f"-port={port}")
        child = subprocess.Popen(args, cwd=binary, creationflags=subprocess.CREATE_NO_WINDOW,
                                 stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        stack.callback(stop, child)
        children[role] = (child, psutil.Process(child.pid), binary / "ue4ss/UE4SS.log")

    start("host")
    ready = None
    began = time.monotonic()
    while time.monotonic() - began < 95:
        done = 0
        for role, (child, process, log) in children.items():
            require(child.poll() is None, f"{role} exited unexpectedly")
            connections = getattr(process, "net_connections", None) or process.connections
            for conn in connections(kind="inet"):
                for endpoint in (conn.laddr, conn.raddr):
                    if endpoint:
                        require(endpoint.ip in (LOOPBACK, "::1", "::ffff:127.0.0.1"), "Non-loopback endpoint")
                if role == "host" and conn.laddr and conn.laddr.port == port and ready is None:
                    ready = time.monotonic()
            if log.exists():
                text = log.read_text("utf8", errors="replace")
                require(not any(token in text for token in ("[A38] EXCEPTION", "[A38] NET_STOP",
                                                            "Error executing Lua script", "[A38] GATE_LOAD_FAILED")),
                        f"Probe failed on {role}")
                done += int("[A38] NET_DONE" in text)
        if done == 2:
            return
        require(ready is not None or time.monotonic() - began < 12, "Listener did not start")
        if ready is not None and "guest" not in children and time.monotonic() - ready > .4:
            start("guest")
        time.sleep(.18)
    raise TimeoutError("No complete pair of results")


def run(case):
    require(sys.platform == "win32", "Windows only")
    import psutil

    require(not any((p.info["name"] or "").lower() == EXE.lower() for p in psutil.process_iter(["name"])),
            "Close the other game before testing")
    require(not any(c.isspace() for c in str(ROOT)), "Use a checkout without spaces")
    validate(LAB)
    out = ROOT / "out" / "loopback"
    require(out.resolve() == out, "Unexpected output path")
    out.mkdir(parents=True, exist_ok=True)
    require(shutil.disk_usage(out).free > 2 * sum(p.stat().st_size for p in LAB.rglob("*") if p.is_file())
            + 400_000_000, "Not enough room for two temporary copies")
    logs = out / (case + "-" + datetime.now().strftime("%Y%m%d-%H%M%S-%f"))
    logs.mkdir()
    print(f"Test logs: {logs}", flush=True)
    with TemporaryDirectory(dir=out, prefix="pair-") as tmp:
        work = Path(tmp)
        require(work.resolve() == work and work.parent == out, "Invalid scratch path")
        (work / "scratch").mkdir()
        models = {v: layout(v, work, native=True) for v in set(CASES[case][:2]) if v}
        with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as reserve:
            reserve.bind((LOOPBACK, 0))
            port = reserve.getsockname()[1]
            for role in ROLES:
                stage(work, role, assemble(case, role == "host", models, port))
        try:
            with ExitStack() as stack:
                supervise(work, port, psutil, stack)
        finally:
            for role in ROLES:
                log = work / role / "lab" / BIN / "ue4ss/UE4SS.log"
                if log.exists():
                    lines = log.read_text("utf8", errors="replace").splitlines()
                    rows = [line.partition("[A38] ")[2].strip() for line in lines if "[A38] " in line]
                    (logs / (role + ".log")).write_text("\n".join(rows) + "\n", "utf8")
    print("Both probes finished. Compare host.log and guest.log using docs/loopback.md.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--run", choices=CASES, required=True, help="Run one isolated two-process case")
    run(parser.parse_args().run)
