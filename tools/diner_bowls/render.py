"""Adapt the original food pixels to the HF bowl, keeping the animation metadata.

From the repository root run py -3 -B -m tools.diner_bowls.render
to build a preview in tmp/diner-bowls-art. Use --install to update the game DMI.
"""
import argparse
from copy import copy
import json
from pathlib import Path

from PIL import Image, ImageColor

from tools.dmi import Dmi

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
ICONS = ROOT / "modular_bandastation/overmap/icons"
PREVIEW = ROOT / "tmp/diner-bowls-art"
BASE_PATH = "icons/obj/food/soupsalad.dmi"


def rgb(value):
    return ImageColor.getcolor("#" + value, "RGBA")


# Six recipes use the standard outline with a different enamel and interior.
BLUE = "e7e9ee a3c1d5 6c97b7 5c8fb3 5585ac 235988 bfd0de a3bacd 7da6c4 6e98b9 2c608c d7dee7 97b6ce"
CERAMICS = {
    "meatballsoup": BLUE,
    "monkeysdelight": BLUE,
    "stew": BLUE,
    "sweetpotatosoup": BLUE,
    "misosoup": "e8dfd3 baa993 354558 233141 0f1d2f 040d19 030b17 f0e8df ded4c5 cec0ae 696e7d 23364b 142439 101e30 0c1a2c 0b1628",
    "bibimbap": "7d7780 746f77 6c676f 68636a 645f66 605b62 5b575e 534f55 4b474d 847e87",
}


def stamp(image, x, y, rows, colors):
    palette = dict(zip("0123456789abcdef", map(rgb, colors.split())))
    for j, line in enumerate(rows):
        for i, key in enumerate(line):
            if key != ".":
                image.putpixel((x + i, y + j), palette[key])


def rubywise(image):
    # The original is a stemmed glass. Carry its crescent reflection and
    # ruby highlight across the wider surface instead of keeping the stem.
    stamp(image, 6, 14, [
        ".......000000.......",
        "....001112221100....",
        ".00134455532222100..",
        "01346765322211113810",
        ".01344322111138810..",
        ".....001111100......",
    ], "561112 5d1213 85191b b52225 c55656 eac8c3 fcc5bd ffffff 894b4a")


# The original donburi are only 14 px wide. Keep their unscaled topping
# clusters on a wider bed of rice and bring the garnish out to both sides.
RICE = {
    "beef_bowl": "936446 be9662 ae8363",
    "salt_chilli_bowl": "83493f ec4719 669b15",
    "kansai_bowl": "c8a261 e99906 2f570e",
    "sprout_bowl": "c8a261 be4200 5b7b28",
}


def donburi(image, source, name):
    stamp(image, 6, 12, [
        ".......01212........",
        ".....0132432143.....",
        "....124354301243....",
        "..1032450154312431..",
        ".324105341035214324.",
        "04351235445331425410",
        ".042134304334501521.",
        "....003244501240....",
    ], "a17745 c69e49 e7c598 " + RICE[name])
    for y, width in enumerate((3, 5, 6, 6, 5, 3), 12):
        for x in range(16 - width, 16 + width):
            image.putpixel((x, y + 1), source.getpixel((x, y)))


def adapt(old, new, name, source, frame):
    image = new.copy()
    if name == "rubywise_ruin":
        rubywise(image)
        return image
    if name in RICE:
        donburi(image, source, name)
        return image
    if name == "clownchili":
        # This dish is offset one pixel left in the original. Recenter the
        # rising plume with the food and let the pink drip cross the rim.
        for y in range(20):
            for x in range(31):
                r, g, b, a = source.getpixel((x, y))
                if a and (y < 13 or (g < 100 and max(r, b) > 100) or (r == 255 and b == 0)):
                    image.putpixel((x + 1, y), (r, g, b, a))
        stamp(image, 22, 19, ["011", ".0.", ".2."], "cc8176 dc928a c27466")
        return image

    # Compare at the exact pixel position, not by global colour. A garnish
    # matching the glaze elsewhere in the source must stay intact.
    ceramic = set(map(rgb, CERAMICS.get(name, "").split()))
    if name == "electronsoup" and frame:
        # Keep the original arc, liquid and cloud. The white flash also
        # lights the top and the front lip, leaving the stamp in shade.
        ceramic = set(map(rgb, "ece6df f5f3f0 dacec0".split()))
        for y in range(13, 21):
            for x in range(32):
                p = image.getpixel((x, y))
                if p[3]:
                    target = (240, 240, 255)
                    image.putpixel((x, y), tuple((a + 2*b)//3 for a, b in zip(p, target)) + (255,))

    for y in range(32):
        for x in range(32):
            point = (x, y)
            pixel = source.getpixel(point)
            if pixel[3] and pixel != old.getpixel(point) and pixel not in ceramic:
                image.putpixel(point, pixel)
    return image


def sources():
    catalog = json.loads((HERE / "states.json").read_text(encoding="utf-8"))
    for path, names in catalog.items():
        src = Dmi.from_file(ROOT / path)
        for name in names:
            yield src.get_state(name)


def signature(state):
    return (state.name, state.dirs, state.delays, state.loop, state.rewind,
            state.movement, state.hotspots, [f.tobytes() for f in state.frames])


def build(install=False):
    base = Dmi.from_file(ROOT / BASE_PATH)
    old = base.get_state("bowl").get_frame()
    new = Dmi.from_file(ICONS / "diner_tableware.dmi").get_state("bowl").get_frame()
    assert old.getbbox() == new.getbbox() == (4, 13, 28, 25)
    deck = Dmi(32, 32)
    deck.state("bowl").frames.append(new)
    # The original salad mask already fits this rim. Its grey steps are
    # multiplied by ingredients_holder's mixed colour at runtime.
    deck.state("bowl_filling").frames.append(base.get_state("bowl_filling").get_frame())
    for source in sources():
        assert source.dirs == 1
        state = copy(source)
        state.dmi = deck
        state.frames = [adapt(old, new, source.name, img, i) for i, img in enumerate(source.frames)]
        deck.states.append(state)

    assert len({s.name for s in deck.states}) == len(deck.states) == 108
    assert sum(s.framecount for s in deck.states) == 112
    for state in deck.states:
        for img in state.frames:
            assert img.size == (32, 32) and img.getbbox()
            if state.name != "bowl_filling":
                assert img.getbbox()[3] == 25, state.name
                assert img.getpixel((15, 22)) == new.getpixel((15, 22)), state.name
    PREVIEW.mkdir(exist_ok=True, parents=True)
    file = PREVIEW / "diner_bowls.dmi"
    deck.to_file(file)
    restored = Dmi.from_file(file)
    for before, after in zip(deck.states, restored.states, strict=True):
        assert signature(before) == signature(after), before.name
    if install:
        (ICONS / file.name).write_bytes(file.read_bytes())
    print(file, len(deck.states), "states,", sum(s.framecount for s in deck.states), "frames")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--install", action="store_true")
    build(parser.parse_args().install)
