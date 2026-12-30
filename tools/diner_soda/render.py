"""Хряк Форсаж. Layered guest display for the soda fountain, CC BY-SA 3.0.

Run from Primera root with py -3 -B -m tools.diner_soda.render --install.
Use --check to verify shared soda data without running the canvas or writing DMIs.
Install the TGUI dependencies and make Playwright available to Node. Set CHROME_PATH
to an installed Chromium executable unless Playwright already provides one.
"""

from argparse import ArgumentParser
from base64 import b64decode, b64encode
from io import BytesIO
import json
from pathlib import Path
import re
import subprocess

from PIL import Image, ImageChops, ImageStat

from tools.dmi import Dmi, LOOP_ONCE
from tools.diner_soda.check import verify_repository_sources

TARGET = Path("modular_bandastation/overmap/icons/diner_soda_screen.dmi")


def decode(encoded):
    return Image.open(BytesIO(b64decode(encoded))).convert("RGBA")


def split_pigment(light, dark):
    """Express a two-point colour ramp as a BYOND tint and a fixed translucent layer."""
    base = Image.new("RGBA", light.size)
    shine = Image.new("RGBA", light.size)
    for y in range(light.height):
        for x in range(light.width):
            bright = light.getpixel((x, y))
            if not bright[3]:
                continue
            black = dark.getpixel((x, y))
            gain = round(sum(b - a for a, b in zip(black[:3], bright[:3])) / 3)
            alpha = 255 - gain
            base.putpixel((x, y), (255, 255, 255, bright[3]))
            if alpha:
                color = tuple(min(255, round(v * 255 / alpha)) for v in black[:3])
                shine.putpixel((x, y), (*color, alpha))
    return base, shine


def display(assets):
    dm = TARGET.parent.parent / "code/missions/diner_soda_screen.dm"
    palette = dm.read_text(encoding="utf-8").split("var/static/list/pigments = list(", 1)[1].split(")", 1)[0]
    for i, ink in enumerate(re.findall(r"#[a-f0-9]{6}|null", palette), start=1):
        if ink != "null":
            assert bytes.fromhex(ink[1:]) == bytes(assets["palette"][i]), f"Update diner_soda_color() for art {i}"
    dmi = Dmi(232, 174)
    mask = dmi.state("mask")
    mask.frame(Image.new("RGBA", (232, 174), "white"))
    for name, record in assets["frames"].items():
        if name.endswith("_black"):
            continue
        item = dmi.state(name)
        if name == "full":
            item.loop = LOOP_ONCE
        dark = assets["frames"].get(name + "_black")
        if dark:
            shade = dmi.state(name + "_shine")
        for i, image in enumerate(record["images"]):
            frame = decode(image)
            if dark:
                frame, overlay = split_pigment(frame, decode(dark["images"][i]))
                shade.frame(overlay, delay=record["delay"])
            item.frame(frame, delay=record["delay"])
    return dmi


def compare(dmi, assets, preview):
    """Recompose the exported DMI and compare with unmodified paint() at the same time."""
    samples = {
        "paper_empty": [], "paper_cola": ["gas_7"],
        "empty": [], "water": [], "coffee": ["air_22", "edge_22"],
        "cola": ["gas_7"], "menthol": ["air_26", "edge_26"],
        "mint": ["air_26", "depth_31", "ice", "edge_26"],
    }
    strip = Image.new("RGBA", (232 * 2, 174 * len(samples)))
    for index, (example, details) in enumerate(samples.items()):
        ref = assets["reference"][example]
        frame = dmi.get_state("cabinet").frames[0].copy()
        paper = example.startswith("paper_")
        frame.alpha_composite(dmi.get_state("paper" if paper else "glass").frames[0])
        if example not in ("empty", "paper_empty"):
            ink = Image.new("RGBA", frame.size, tuple(ref["color"]) + (255,))
            frame.alpha_composite(ImageChops.multiply(dmi.get_state("fill").frames[0], ink))
            frame.alpha_composite(dmi.get_state("fill_shine").frames[0])
        for state in details + ["paper_crest" if paper else "crest", "spout"]:
            frame.alpha_composite(dmi.get_state(state).frames[0])
        expected = decode(ref["png"])
        error = ImageStat.Stat(ImageChops.difference(frame, expected)).mean
        print(example, "mean absolute RGB error / 255:", round(sum(error[:3]) / 3, 3))
        assert max(error[:3]) < 3, example
        strip.paste(expected, (0, 174 * index))
        strip.paste(frame, (232, 174 * index))
    if preview:
        strip.save(preview)


def verify(source, path):
    dmi = Dmi.from_file(path)
    assert (dmi.width, dmi.height) == (source.width, source.height)
    assert len(dmi.states) == len(source.states)
    for old, new in zip(source.states, dmi.states):
        assert old.name == new.name
        assert new.dirs == old.dirs
        assert old.framecount == new.framecount
        assert old.loop == new.loop
        if new.name == "full":
            assert new.loop == LOOP_ONCE
            assert new.frames[0].getbbox() and not new.frames[-1].getbbox()
        if new.framecount > 1:
            assert new.delays == old.delays
        assert all(a.tobytes() == b.tobytes() for a, b in zip(old.frames, new.frames))
    print(path, len(dmi.states), "states,", sum(len(s.frames) for s in dmi.states), "cells")
    return dmi


def drink_atlas(install):
    """Keep recipe icons in the same order as soda_book() and the glass DMI."""
    ui = Path("tgui/packages/tgui")
    target = ui / "assets/diner-soda-drinks.svg"
    source = (ui / "interfaces/DinerSodaArt.tsx").read_text(encoding="utf-8")
    columns, rows = map(int, re.findall(r"const (?:columns|rows) = (\d+);", source))
    drinks = Dmi.from_file(TARGET.with_name("diner_drinks.dmi"))
    tiles = [s for s in drinks.states if s.name not in ("hf_empty", "hf_fill0")]
    verify_repository_sources(tiles)
    if len(tiles) > columns * rows:
        raise ValueError("Increase rows in DinerSodaArt.tsx before exporting the atlas")
    w, h = columns * 32, rows * 32
    image = Image.new("RGBA", (w, h))
    for index, state in enumerate(tiles):
        image.paste(state.frames[0], ((index % columns) * 32, (index // columns) * 32))
    if install:
        buffer = BytesIO()
        image.save(buffer, "PNG", optimize=True)
        png = b64encode(buffer.getvalue()).decode("ascii")
        target.write_bytes((
            f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" viewBox="0 0 {w} {h}">\n'
            f'  <!-- First frame of each drink in overmap/icons/diner_drinks.dmi, {columns} x {rows}, without hf_empty or hf_fill0. -->\n'
            f'  <image width="{w}" height="{h}" image-rendering="pixelated" href="data:image/png;base64,{png}"/>\n'
            '</svg>\n'
        ).encode())
    encoded = target.read_text(encoding="utf-8").split("base64,", 1)[1].split('"', 1)[0]
    with Image.open(BytesIO(b64decode(encoded))) as saved:
        if saved.size != image.size or saved.convert("RGBA").tobytes() != image.tobytes():
            raise ValueError("Rebuild the drink icons with --drinks")


if __name__ == "__main__":
    parser = ArgumentParser(description=__doc__)
    destination = parser.add_mutually_exclusive_group(required=True)
    destination.add_argument("--install", action="store_true", help="Update the guest screen DMI")
    destination.add_argument("--output", type=Path, help="Write the guest screen DMI to this existing directory")
    destination.add_argument("--check", action="store_true", help="Check shared soda data without rendering")
    destination.add_argument("--drinks", action="store_true", help="Update the TGUI drink atlas from the glass DMI")
    parser.add_argument("--preview", type=Path, help="Save a side-by-side canvas and DMI comparison")
    args = parser.parse_args()
    try:
        drink_atlas(args.drinks)
    except ValueError as error:
        parser.exit(1, f"Soda data mismatch: {error}\n")
    if args.check or args.drinks:
        parser.exit(message="Soda data is consistent.\n")
    path = TARGET.parent if args.install else args.output
    assets = json.loads(subprocess.check_output(["node", str(Path(__file__).with_name("canvas.cjs"))]))
    output = path / TARGET.name
    sprites = display(assets)
    sprites.to_file(output)
    compare(verify(sprites, output), assets, args.preview)
