"""Create a separate demo copy. Never write to the Steam install."""
from pathlib import Path
import argparse, hashlib, shutil, zipfile

ROOT = Path(__file__).resolve().parent
LAB = ROOT / "APBU-A380/lab"
BIN = Path("TrashJet/Binaries/Win64")
EXE = "TrashJet-Win64-Shipping.exe"
GAME = "02efd8ba20a441a63b78250d552bbc270397a8c71c5a9c895247319e8d5f0406"
ARCHIVE = "251ad0d1381a241750e036f5918cbf2b5d7ec58ebc608cb2dd09d459d0c81e45"


def check(path, expected):
    with path.open("rb") as f:
        if hashlib.file_digest(f, "sha256").hexdigest() != expected:
            raise ValueError(f"Unsupported build: {path}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("demo", type=Path, help="Clean demo directory containing Engine and TrashJet")
    parser.add_argument("ue4ss", type=Path, help="UE4SS_v4.0.0.zip")
    parser.add_argument("--check", action="store_true", help="Validate inputs only")
    args = parser.parse_args()
    src = args.demo.resolve(strict=True)
    check(src / BIN / EXE, GAME)
    check(args.ue4ss, ARCHIVE)
    if LAB.resolve().is_relative_to(src) or LAB.resolve() != LAB or any(c.isspace() for c in str(ROOT)):
        raise ValueError("Use a separate checkout without spaces or symlinks")
    assets = ["dwmapi.dll", "ue4ss/UE4SS.dll", "ue4ss/UE4SS-settings.ini",
              "ue4ss/LICENSE", "ue4ss/UE4SS_SDK_Backends/UE4SS.json"]
    with zipfile.ZipFile(args.ue4ss) as z:
        payload = {name: z.read(name) for name in assets}
    if args.check:
        print("Supported demo and UE4SS archive")
        return
    if (src / BIN / "dwmapi.dll").exists() or (src / BIN / "ue4ss").exists():
        raise ValueError("Please use an unmodded demo source")
    # Exclusive creation. A previous copy always belongs to the player.
    LAB.mkdir()
    for name in ["Engine", "TrashJet"]:
        shutil.copytree(src / name, LAB / name, ignore=shutil.ignore_patterns("Saved", "Crashes", "Logs"))
    for name in ["TrashJet.exe", "NOTICES.txt", "SOUND_CREDITS.md"]:
        if (src / name).is_file():
            shutil.copy2(src / name, LAB / name)
    for name, data in payload.items():
        dest = LAB / BIN / name
        dest.parent.mkdir(parents=True, exist_ok=True)
        with dest.open("xb") as f:
            f.write(data)
    mods = LAB / BIN / "ue4ss/Mods"
    scripts = mods / "DeckProbe/Scripts"
    scripts.mkdir(parents=True)
    (scripts / "main.lua").write_text("-- offline launcher\n", encoding="utf8")
    (mods / "mods.txt").write_text("DeckProbe : 0\n", encoding="ascii")
    print("Ready:", LAB)


if __name__ == "__main__":
    main()
