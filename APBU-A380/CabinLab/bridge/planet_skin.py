"""Bake procedural planetary textures when building the optional Awake kit."""
import csv
from hashlib import sha256
import math
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import shutil
from struct import pack
import subprocess
from tempfile import TemporaryDirectory
import zlib

from passengers import msvc

ROOT = Path(__file__).resolve().parents[1]
# Four ramps in a 256-entry indexed PNG. The last 16 slots are eye light.
PALETTES = {
    "ash": ((226, 244, 252), (126, 160, 174)),
    "ochre": ((255, 208, 161), (176, 100, 75)),
    "cobalt": ((27, 102, 211), (120, 227, 255)),
    "storm": ((255, 248, 225), (177, 115, 86)),
    "frost": ((38, 175, 189), (184, 246, 250)),
    "amber": ((255, 225, 173), (195, 153, 109)),
    "parent": ((132, 180, 208), (61, 71, 135)),
}
W, H = 896, 1344


def block(tag, buf):
    return pack(">I", len(buf)) + tag + buf + pack(">I", zlib.crc32(tag + buf))


def texture(name, data, width, height):
    if len(data) != width * height:
        raise ValueError("Invalid texture size")
    light, dark = PALETTES[name]
    colors = bytearray()
    for h in range(4):
        for n in range(60):
            value = (n / 59) ** .64
            for bright, dim, fill in zip(light, dark, (1, 3, 8)):
                ch = (bright * (3 - h) + dim * h) / 3
                colors.append(round(fill + (ch - fill) * value))
    for i in range(16):
        colors.extend((45 + 14*i, 16 + 10*i, 47 + 12*i))
    return indexed_png(data, width, height, colors)


def indexed_png(data, width, height, colors):
    if len(colors) != 768 or len(data) != width*height:
        raise ValueError("Invalid indexed texture")
    rows = b"".join(b"\0"+data[k:k+width] for k in range(0, len(data), width))
    return (b"\x89PNG\r\n\x1a\n" + block(b"IHDR", pack(">IIBBBBB", width, height, 8, 3, 0, 0, 0))
            + block(b"PLTE", colors) + block(b"IDAT", zlib.compress(rows)) + block(b"IEND", b""))


def arch_texture(data):
    colors = bytearray()
    # Basalt, weathered iron, exposed edges, oxidised copper, luminous veins.
    for tone in ((131, 133, 143), (178, 128, 89), (196, 179, 145), (55, 160, 163)):
        for i in range(56):
            colors.extend(round(lo + (hi-lo) * (i/55)**.91)
                          for lo, hi in zip((10, 14, 24), tone))
    for i in range(32):
        colors.extend((39 + 4*i, 153 + 3*i, 159 + 3*i))
    return indexed_png(data, 1536, 1536, colors)


def visitor_texture(data):
    width, height = 1024, 1536
    if len(data) != width*height*3:
        raise ValueError("Invalid visitor atlas")
    rows = b"".join(b"\0"+data[k:k+width*3] for k in range(0, len(data), width*3))
    return (b"\x89PNG\r\n\x1a\n" + block(b"IHDR", pack(">IIBBBBB", width, height, 8, 2, 0, 0, 0))
            + block(b"IDAT", zlib.compress(rows)) + block(b"IEND", b""))


def oral_light():
    # Smooth root shadows, shaded enamel and two cavern light profiles.
    # U is brightness for the tooth strip and lateral station for the throat.
    rows = bytearray()
    for j in range(192):
        rows.append(0)
        for i in range(384):
            u, v = (i % 128)/127, j/191
            if i < 128:
                h = u * min(1, .06 + 2.05*v) * (.89 + .10*math.sin(17*u + 3*v))
                rgb = (3 + 207*h, 6 + 232*h, 9 + 245*h)
            elif i < 256:
                edge = (.98 - abs(2*u-1)**3)*max(0, 1-v*4.1)**2
                rgb = (1+17*edge, 3+23*edge, 7+27*edge)
            else:
                edge = max(0, 1-abs(2*u-1)**2) * (.19+.81*math.sin(v*math.pi))
                h = edge * (.79+.06*math.sin(31*u + 7*v)+.015*math.sin(123*u - 24*v))
                rgb = (13+206*h, 6+116*h, 15+160*h)
            rows.extend(round(c) for c in rgb)
    return (b"\x89PNG\r\n\x1a\n" + block(b"IHDR", pack(">IIBBBBB", 384, 192, 8, 2, 0, 0, 0))
            + block(b"IDAT", zlib.compress(rows)) + block(b"IEND", b""))


def catalog():
    src = (ROOT / "src" / "awake_catalog.csv").read_text("ascii").strip()
    forms = list(csv.DictReader(src.splitlines()))
    if [f["name"] for f in forms] != list(PALETTES)[:-1]:
        raise ValueError("Check the planet catalogue and palettes")
    return src, forms


def bake():
    src, forms = catalog()
    env = msvc()
    with TemporaryDirectory(prefix="CabinLab-terrain-") as folder:
        folder = Path(folder)
        tool = folder / "planet_skin.exe"
        subprocess.run([shutil.which("cl.exe", path=env["PATH"]), "/nologo", "/O2", "/W4", "/WX",
                        "/std:c++17", "/D_CRT_SECURE_NO_WARNINGS", "/utf-8",
                        ROOT / "bridge" / "planet_skin.cpp"], cwd=folder, env=env, check=True)

        def render(item):
            index, form = item
            name = form["name"]
            raw = folder / (name + ".bin")
            fields = "width crown arc grin drop curve eyeY eyeZ eyeW eyeH brow".split()
            args = [form[key] for key in fields]
            width, height = (512, 768) if name == "parent" else (W, H)
            subprocess.run([tool, str(width), str(height), name, *args, str(index+1), raw], check=True, cwd=folder)
            return name + "='" + texture(name, raw.read_bytes(), width, height).hex() + "'"

        forms.append({**forms[0], "name": "parent"})
        with ThreadPoolExecutor(max_workers=3) as pool:
            maps = list(pool.map(render, enumerate(forms)))
        maps.append("oral='" + oral_light().hex() + "'")
        raw = folder / "arch.bin"
        subprocess.run([tool, "--arch", raw], check=True, cwd=folder)
        maps.append("arch='" + arch_texture(raw.read_bytes()).hex() + "'")
        raw = folder / "visitors.bin"
        subprocess.run([tool, "--visitors", raw], check=True, cwd=folder)
        # Compound atlas reserved for the gauntlet and portal. Leave their
        # regions untouched, compress the unused old predator tiles to zero.
        hand = bytearray(raw.read_bytes())
        stride = 1024 * 3
        hand[512*stride:1024*stride] = bytes(512*stride)
        for row in range(1024, 1536):
            hand[row*stride:row*stride+1536] = bytes(1536)
        maps.append("visitors='" + visitor_texture(hand).hex() + "'")
        # Prebaked for the creature UVs below. Only needed by the Awake build.
        material = (ROOT / "bridge/stone05.png").read_bytes()
        if sha256(material).hexdigest() != "3712d2be7fbce98bbc91738651e34a7771a989e8626a54eed5a8a4ca9d3b25c8":
            raise ValueError("Wrong predator atlas for the stone UV chart")
        maps.append("stone05='" + material.hex() + "'")
    return "local awakeCatalogue=[[" + src + "]]\nlocal awakeMaps={\n" + ",\n".join(maps) + "\n}\n"
