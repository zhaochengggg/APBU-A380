"""Build a portable 02 co-op kit, adapted from BIT-ZY/APBU-A380 @ 2fc5989."""
from hashlib import sha256
from pathlib import Path
from tempfile import TemporaryDirectory
from zipfile import ZipFile, ZIP_DEFLATED

import launch
import snapshots


def package():
    repo = launch.root.parents[1]
    folder = launch.root / "multiplayer"
    credits = repo / "A380-Studio/reference"
    layout = next(v for v in snapshots.saved() if v["id"] == "02")
    if snapshots.sig(layout) != "cd0b935328ca":
        raise ValueError("The portable kit targets the stock CabinLab 02 layout")
    dest = repo / "out/A380-Native-Coop-02-R15.1.zip"
    dest.parent.mkdir(exist_ok=True)
    with TemporaryDirectory(dir=dest.parent) as tmp:
        root = Path(tmp)
        lua = root / "crew.lua"
        launch.build(layout, lua, 3, crew_dir=root)
        dll = root / "CabinLabCrew.dll"
        script = (folder / "start.ps1").read_text("utf-8-sig")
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
            for path in (lua, dll, folder / "README.md", credits / "CREDITS.md", credits / "LICENSE"):
                out.write(path, path.name)
        with ZipFile(archive) as z:
            if z.testzip():
                raise ValueError("Archive validation failed")
        archive.replace(dest)
    print(dest, sha256(dest.read_bytes()).hexdigest())


if __name__ == "__main__":
    package()
