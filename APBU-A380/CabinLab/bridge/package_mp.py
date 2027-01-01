"""Build an R19 co-op kit, adapted from BIT-ZY/APBU-A380 @ 2fc5989."""
import argparse
from hashlib import sha256
from pathlib import Path
from tempfile import TemporaryDirectory
from zipfile import ZipFile, ZIP_DEFLATED

import launch
import snapshots


LAYOUTS = {"02": "cd0b935328ca", "05": "19e6344ce10b", "06": "15b130d348e5", "07": "dd37f5c5c3da"}


def package(version="02", *, awake=False):
    if awake and version not in ("05", "06", "07"):
        raise ValueError("Awakening requires --layout 05, 06 or 07")
    repo = launch.root.parents[1]
    folder = launch.root / "multiplayer"
    credits = repo / "A380-Studio/reference"
    layout = next(v for v in snapshots.saved() if v["id"] == version)
    if snapshots.sig(layout) != LAYOUTS[version]:
        raise ValueError(f"Unexpected R19 layout {version}")
    edition = "Awakening" if awake else "Classic"
    dest = repo / f"out/A380-{edition}-{version}-R19-27809580.zip"
    dest.parent.mkdir(exist_ok=True)
    with TemporaryDirectory(dir=dest.parent) as tmp:
        root = Path(tmp)
        lua = root / "crew.lua"
        launch.build(layout, lua, 3, crew_dir=root, awake=awake)
        dll = root / "CabinLabCrew.dll"
        script = (folder / "start.ps1").read_text("utf-8-sig")
        readme = (folder / "README.md").read_text("utf-8")
        if awake:
            readme = readme.replace("A380-Native-Crew", "A380-Ecosystem-Crew")
            readme = (folder / "Awake.md").read_text("utf-8").rstrip() + "\n\n" + readme
        if script.count("@EDITION@") != 1:
            raise ValueError("Check the kit edition and isolated data directory")
        script = script.replace("@LAYOUT@", version).replace("@EDITION@", edition)
        readme = readme.replace("02 布局", f"{version} 布局").replace("A380-Classic-02-R19-27809580.zip", dest.name)
        ground=sum(2*o["cols"] for o in layout["model"]["parts"] if o["type"]=="tie")
        shelf=sum(4 for o in layout["model"]["parts"] if o["type"]=="shelf")
        script = script.replace("@CELLS@",str(ground+shelf))
        capacity = f"{ground} 个地绑格" + (f"、{shelf} 个矮架格" if shelf else "，无矮货架")
        readme = readme.replace("44 个地绑格、16 个矮架格",capacity).replace("方案 05 的",f"方案 {version} 的")
        if not shelf:
            readme = readme.replace("地绑和矮架占格数", "地绑占格数")
        audio = (launch.root / "src/deckAudio.ps1").read_text("utf-8-sig")
        if script.count("# @DECK_AUDIO@") != 1:
            raise ValueError("Expected a single launcher audio include")
        script = script.replace("# @DECK_AUDIO@", audio.rstrip())
        script = script.replace("@LUA_HASH@", sha256(lua.read_bytes()).hexdigest())
        script = script.replace("@DLL_HASH@", sha256(dll.read_bytes()).hexdigest())
        if str(repo).replace("\\", "/").encode() in lua.read_bytes():
            raise ValueError("Found local build path")
        archive = root / dest.name
        with ZipFile(archive, "w", compression=ZIP_DEFLATED, compresslevel=6) as out:
            out.writestr("start.ps1", script.replace("\n", "\r\n").encode("utf-8-sig"))
            cmd = folder / "A380-Multiplayer.cmd"
            out.writestr(cmd.name, cmd.read_text("ascii").replace("\n", "\r\n").encode("ascii"))
            out.writestr("README.md", readme.encode("utf-8"))
            for path in (lua, dll, credits / "CREDITS.md", credits / "LICENSE"):
                out.write(path, path.name)
        with ZipFile(archive) as z:
            if z.testzip():
                raise ValueError("Archive validation failed")
        archive.replace(dest)
    print(dest, sha256(dest.read_bytes()).hexdigest())


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--layout", choices=LAYOUTS, default="02")
    parser.add_argument("--awake", action="store_true", help="Build the separate alien terrain flight")
    args = parser.parse_args()
    package(args.layout, awake=args.awake)
