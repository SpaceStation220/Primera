"""Хряк Форсаж. Countertop soda fountain and layered guest display, CC BY-SA 3.0.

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

from PIL import Image, ImageChops, ImageOps, ImageStat

from tools.dmi import Dmi, LOOP_ONCE
from tools.diner_soda.check import verify_repository_sources

TARGET = Path("modular_bandastation/overmap/icons/diner_soda.dmi")
PALETTE = {
    ".": "101b28", "K": "132938", "D": "213c4a", "B": "426f76",
    "m": "639397", "s": "b9d1c6", "w": "fff4d4", "W": "ffffff",
    "y": "f6d79d", "a": "d2a374", "b": "a8735a", "r": "a83334",
    "z": "642437", "R": "df4b42", "p": "f58a94", "h": "ffc5ad",
    "x": "ff895a", "X": "d3573c", "c": "affff3", "t": "44c6c2",
    "g": "a9ed6c", "G": "61aa76", "o": "ffaa33", "l": "905dbe",
    "v": "afb6ff", "V": "e3ecff", "u": "4b66a8", "L": "f094ff",
    "1": "686868", "2": "969696", "3": "c0c0c0", "4": "e8e8e8",
}
PALETTE = {key: bytes.fromhex(value) + b"\xff" for key, value in PALETTE.items()}

# The accepted operator face. The crest and coloured selector keys stay on this side.
FRONT = (
    "    ......................    ",
    "   .wyyyyyyyyyyyyyyyyyyyyw.   ",
    "  .wWwwwwwwwwwwwwwwwwwwwwWw.  ",
    "  .ywwwyyyyyywwwwyyyyyywwwy.  ",
    "  .baaayyyyyyyyyyyyyyyyaaab.  ",
    "  .ywwwyywwwwwwwwwwwwyywwwy.  ",
    "  .brrrRRRRRRRRRRRRRRRRrrrb.  ",
    "  .rRyyRRRRRppRRppRRRRRyyRr.  ",
    "  .rRRyywyRphhhhhhRywyyRRRr.  ",
    "  .rRRRRyyRph.hh.hpRyyRRRRr.  ",
    "  .rRRRRRRRrpppppprRRRRRRRr.  ",
    "  .zrrrrrrrrrrrrrrrrrrrrrrz.  ",
    "  .KmmmmmmmmmmmmmmmmmmmmmmK.  ",
    "  .B..xx..yy..cc..gg..pp..B.  ",
    "  .B..Xx..aa..tt..GG..rr..B.  ",
    "  .mDDDDDDDDDDDDDDDDDDDDDDm.  ",
    "   .BDmsm.msm.msm.msm.msmD.   ",
    "   .BK.K...K...K...K...K.K.   ",
    "   .Btc................ctB.   ",
    "   .Btc.KKKKKKKKKKKKKK.ctB.   ",
    "   .Btc.KDDDDDDDDDDDDK.ctB.   ",
    "   .Btc.KDDDDDDDDDDDDK.ctB.   ",
    "   .Btc.KDDDDDDDDDDDDK.ctB.   ",
    "   .Btt.KKKKKKKKKKKKKK.ttB.   ",
    "  .mBBKKKKKKKKKKKKKKKKKKBBm.  ",
    "  .smmmmmmmmmmmmmmmmmmmmmms.  ",
    "  .mDKDKDKDKDKDKDKDKDKDKDKm.  ",
    "  .DssssssssssssssssssssssD.  ",
    "  .KBBBBBBBBBBBBBBBBBBBBBBK.  ",
    "   ........................   ",
)


def blank():
    return Image.new("RGBA", (32, 32))


def stamp(image, x, y, *rows):
    for j, row in enumerate(rows):
        for i, pixel in enumerate(row):
            if pixel != " ":
                image.putpixel((x + i, y + j), tuple(PALETTE[pixel]))


def rect(image, x, y, w, h, shade):
    image.paste(tuple(PALETTE[shade]), (x, y, x + w, y + h))


def projection(front, guest, side):
    """BYOND four-direction order. EAST has its serving bay on the right."""
    return [front, guest, side, ImageOps.mirror(side)]


def housing(power=True):
    front, guest, side = blank(), blank(), blank()
    stamp(front, 1, 1, *FRONT)
    # Back. A narrow enamel badge leaves room for a 22 by 18 pixel CRT.
    stamp(guest, 1, 1, *FRONT[:4])
    rect(guest, 3, 5, 26, 24, ".")
    rect(guest, 4, 5, 24, 23, "B")
    rect(guest, 4, 5, 24, 3, "r")
    rect(guest, 5, 5, 22, 2, "R")
    stamp(guest, 9, 4,
          "    pp  pp    ",
          "yy  phhhhp  yy",
          " wyyph.h.hpyyw",
          "    rppppr    ")
    rect(guest, 4, 8, 24, 19, "K")
    rect(guest, 5, 9, 22, 17, "D")
    stamp(guest, 5, 9, "BBB", "B", "B")
    stamp(guest, 24, 24, "  B", " BB")
    stamp(guest, 3, 27,
          ".BmmmmmmmmmmmmmmmmmmmmmmB.",
          ".mKKKKKDBBBBBBBBBDKKKKKmm.",
          ".DKDKDKDKDKDKDKDKDKDKDKKD.",
          " ........................ ")
    # Side. The monitor faces away from the recess where the real cup sits.
    rect(side, 3, 5, 18, 24, ".")
    rect(side, 4, 6, 16, 22, "D")
    rect(side, 4, 8, 8, 19, "K")
    rect(side, 4, 9, 7, 17, "D")
    rect(side, 12, 9, 7, 18, "B")
    rect(side, 13, 10, 5, 16, "D")
    for row in (12, 15, 18, 21):
        stamp(side, 14, row, "KKKK", "mmmm")
    stamp(side, 3, 1,
          "  .....................  ",
          " .wyyyyyyyyyyyyyyyyyyyw. ",
          ".WwwwwwwwwwwwwwwwwwwwwwW.",
          ".ywwyyyyyyyyyyyyyyyywwwy.",
          ".byyyyyyyyyyyyyyyyyyyyab.",
          ".rRRRRRRRRRRRRRRRRRRRRRr.",
          ".zrrrrrrrrrrrrrrrrrrrrrz.",
          "  .....................  ")
    stamp(side, 19, 9,
          ".mBBBBB.",
          ".Bsmmmm.",
          ".BmKDKD.",
          ".BDKmKx.",
          ".BDKKKr.",
          ".BmBsmm.",
          ".BD.KK. ",
          ".BD.    ",
          ".Bt.    ",
          ".Bt.    ",
          ".Bt.    ",
          ".Bt.    ",
          ".Bt.    ",
          ".Bt.    ",
          ".BK.    ",
          ".BK.    ")
    stamp(side, 3, 25,
          "        .BDDKKKK..........",
          "        .BDDKKKKBssssssss.",
          ".mmmmmmmmmmmmmmmmmBBBBBBB.",
          ".BDDDDDDDDDDDDDDDDDKKKKKK.",
          " .KKKKKKKKKKKKKKKKKKKKKK. ",
          "  ......................  ")
    if not power:
        for i in (5, 25):
            rect(front, i, 19, 2, 6, "B")
        rect(side, 21, 17, 1, 6, "K")
    return projection(front, guest, side)


def hatch():
    front, guest, side = blank(), blank(), blank()
    # The selector strip folds down under the crest, above the cup recess.
    stamp(front, 4, 13,
          "B......................B",
          "B.mm..xxRr.ss.tttB..mm.B",
          "B.sm.XR..r.mB.t..tB.sm.B",
          "B.BB.mB..m.DD.m..mB.BB.B",
          "mssBBmmmmmmssmmmmmmBBssm",
          "KBBKKBBBBBDDDDBBBBBKKBBK")
    # The blank guest monitor slides up, exposing the manifold under the glass.
    stamp(guest, 5, 16,
          "mmBBBBBBBBBBBBBBBBBBmm",
          "......................",
          ".msm..mm..DD..mm..msm.",
          ".BmB.tttB.sm.xxRr.BmB.",
          "..B.tB..t.mB.R..XR.B..",
          "..B.tB..t.DD.R..XR.B..",
          "..B.sm.sm.BB.ms.ms.B..",
          "......................",
          "ssBBmmmmmmssmmmmmmBBss",
          "BBKKBBBBBDDDDBBBBBKKBB")
    # Each side opens inside the existing louvred upright.
    stamp(side, 12, 10,
          "msssssB",
          ".......",
          ".sm.sm.",
          ".Rr.tB.",
          ".Rr.tB.",
          ".Rr.tB.",
          ".sm.sm.",
          ".BD.BD.",
          ".Rr.tB.",
          ".Rr.tB.",
          ".Rr.tB.",
          ".sm.sm.",
          ".......",
          "msBBssB",
          "DBKKKBD")
    return projection(front, guest, side)


def physical_cup():
    front, guest, side = blank(), blank(), blank()
    for image, x in ((front, 12), (side, 21)):
        stamp(image, x, 19,
              "sccccccs",
              "csDDDDsB",
              " sDDDDs ",
              " sDDDDm ",
              " mDDDDm ",
              " mssssm ")
    return projection(front, guest, side)



def cup(level):
    front, side = blank(), blank()
    for image, x in ((front, 14), (side, 23)):
        rect(image, x, 24 - level, 4, level, "4")
    return projection(front, blank(), side)


def jet(frame=None):
    front, side = blank(), blank()
    for image, x in ((front, 15), (side, 24)):
        if frame is None:
            rect(image, x, 17, 2, 2, "W")
        else:
            stamp(image, x, 17 + frame % 2, "c")
    return projection(front, blank(), side)


def build():
    dmi = Dmi(32, 32)

    def state(name, frames):
        item = dmi.state(name, dirs=4)
        for angles in frames:
            assert len(angles) == 4
            for image in angles:
                item.frame(image)
        # One delay per moment, shared by S, N, E and W.
        item.delays = [1] * item.framecount

    state("soda_dispenser", [housing()])
    state("soda_dispenser_off", [housing(False)])
    state("soda_dispenser_panel-o", [hatch()])
    state("disp_beaker", [physical_cup()])
    for level in range(1, 5):
        state(f"cup_{level}", [cup(level)])
    state("jet", [jet()])
    state("flash", [jet(t) for t in range(2)])
    return dmi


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
        "empty": [], "water": [], "coffee": ["air_22", "edge_22"],
        "cola": ["gas_7"], "menthol": ["air_26", "edge_26"],
        "mint": ["air_26", "depth_31", "ice", "edge_26"],
    }
    strip = Image.new("RGBA", (232 * 2, 174 * len(samples)))
    for index, (example, details) in enumerate(samples.items()):
        ref = assets["reference"][example]
        frame = dmi.get_state("cabinet").frames[0].copy()
        frame.alpha_composite(dmi.get_state("glass").frames[0])
        if example != "empty":
            ink = Image.new("RGBA", frame.size, tuple(ref["color"]) + (255,))
            frame.alpha_composite(ImageChops.multiply(dmi.get_state("fill").frames[0], ink))
            frame.alpha_composite(dmi.get_state("fill_shine").frames[0])
        for state in details + ["crest", "spout"]:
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
    destination.add_argument("--install", action="store_true", help="Update the two game assets")
    destination.add_argument("--output", type=Path, help="Write both DMIs to this existing directory")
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
    for name, sprites in ((TARGET.name, build()), ("diner_soda_screen.dmi", display(assets))):
        output = path / name
        sprites.to_file(output)
        result = verify(sprites, output)
        if name == "diner_soda_screen.dmi":
            compare(result, assets, args.preview)
