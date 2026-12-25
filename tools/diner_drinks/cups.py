"""Cup artwork shared by drinks and mixes. Run with --install to update the paper cup."""
import argparse
from pathlib import Path

from PIL import Image, ImageColor
from tools.dmi import Dmi

TARGET = Path(__file__).resolve().parents[2] / "modular_bandastation/overmap/icons/diner_tableware.dmi"


def tile(im, x, y, rows, **colors):
    palette = {key: ImageColor.getcolor("#" + value, "RGBA") for key, value in colors.items()}
    for j, row in enumerate(rows.split("/")):
        for i, key in enumerate(row):
            if key != ".":
                im.putpixel((x + i, y + j), palette[key])


def badge(im, paper=False):
    # Short wings on paper. On glass the light tips reach both outer walls.
    if not paper:
        tile(im, 11, 15, "w.......w", w="fff0d3")
    tile(im, 12, 16, "t.aaa.t/spioips/..mmm..", t="ffd1ad", s="e7924f",
         a="ffb7a5", p="f18da0", i="743a46", o="f69b91", m="d5727c")


def glass(mixed=False):
    im = Image.new("RGBA", (32, 32))
    # Mixes have a recessed rim behind the animated surface and a shaded foot.
    if mixed:
        rim = "..rrrrs../.ettttte./gitttttbd/igtttttbd/gggbbbbed"
        foot = ".gtttttd./.gtttttd./.btttttd./.bttttbd./..iggbd../..bdkkd.."
    else:
        rim = "..ggggg../.btttttb./bgtttttgb/bgtttttgb/bgggggggb"
        foot = ".btttttb./.btttttb./.btttttb./.bbtttbb./..bgggb../..dkkkd.."
    body = "btttttttb/btttttttb/btttttttb/btttttttb/.btttttb./.btttttb."
    tile(im, 11, 7, "/".join((rim, body, foot)), t="a1c8d750", b="98a9be", g="b3c9d3",
         d="737e95", k="59637b", i="d2e4e6", r="8195ab", s="74889d", e="8496ac")
    badge(im)
    return im


def fill():
    im = glass()
    for y in range(32):
        v = 178 if y == 20 else 222
        for x in range(32):
            inside = y >= 12 and 0 < im.getpixel((x, y))[3] < 255
            im.putpixel((x, y), (v, v, v, 235) if inside else (0, 0, 0, 0))
    return im


def paper_cup(well):
    im = Image.new("RGBA", (32, 32))
    tile(im, 11, 10, "..aaaaa../.awwwwwa./awwwwwwwa/awwwwwwwa/.awwwwwa./.allllla./"
         ".ccccccc./.ccccccc./.ccccccc./..cjjjc../..qtttq../..mmmmm..",
         w=well, a="e7e0d1", l="f5edda", c="d6cdbf", j="e7dfd1", q="a2b9ae", t="84a3a2", m="948279")
    badge(im, paper=True)
    return im


def build(path):
    # The other tableware states are hand-drawn in the shared DMI.
    deck = Dmi.from_file(TARGET)
    mask = Image.new("RGBA", (32, 32))
    tile(mask, 12, 11, ".aaaaa./abbbbba/bbbbbbb/.ccccc.", a="cacaca", b="eeeeee", c="dfdfdf")
    for name, image in (("water_cup_e", paper_cup("b9afa4")), ("water_cup", paper_cup("ad9e92")),
                        ("paper_fill0", mask)):
        state = deck.get_state(name)
        assert len(state.frames) == 1
        state.frames[0] = image
    path.parent.mkdir(parents=True, exist_ok=True)
    deck.to_file(path)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--install", action="store_true")
    args = parser.parse_args()
    build(TARGET if args.install else Path("tmp/diner-drinks-build/diner_tableware.dmi"))
