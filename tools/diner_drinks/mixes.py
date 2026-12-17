"""Build the diner glass layers. Run py -3 -B -m tools.diner_drinks.mixes --install."""
import argparse
from math import pi, sin
from pathlib import Path

from PIL import Image
from tools.dmi import Dmi

ICONS = Path(__file__).resolve().parents[2] / "modular_bandastation/overmap/icons"
GLASS = Dmi.from_file(ICONS / "diner_drinks.dmi").get_state("hf_empty").frames[0]
TICKS = 24
LEVELS = 13

# DinerSodaFountain.ts fizz, adapted to five lanes and a 2.4 second loop.
# Each profile sets lane positions, rises per loop and alternate glints.
FIZZ = {
    2: ((14, 16), 2, "e7fffc", "baffff"),
    7: ((14, 15, 17, 13), 2, "fff7cf", "ffdc95"),
    8: ((14,), 2, "fff3dc", "ff8da5"),
    9: ((14, 17), 2, "fffffe", "f8ffae"),
    10: ((13, 15, 17), 1, "beffe0", "f8ffff"),
    11: ((13, 17), 2, "feb2ff", "ffffff"),
    12: ((13, 15, 17), 3, "ffabba", "fff8eb"),
    13: ((13, 14, 16, 17), 3, "e9fff0", "beffba"),
    14: ((13, 15, 16), 2, "ffec92", "ffffeb"),
    15: ((13, 15, 17), 3, "93fffc", "ffffff"),
    16: ((13, 17), 3, "ffdd9b", "ffffda"),
    17: ((14, 16), 1, "ffb257", "ffdbac"),
    33: ((13, 14, 16, 17), 1, "d4f4ff", "f4ffff"),
}


def blank():
    return Image.new("RGBA", (32, 32))


def dot(im, x, y, color, opacity=1):
    im.putpixel((x, y), (*bytes.fromhex(color), round(255 * opacity)))


def glass(front):
    im = blank() if front else GLASS.copy()
    if not front:
        for x in range(13, 18):
            dot(im, x, 7, "8195ab" if x < 17 else "74889d")
        for x, y in ((12, 8), (11, 9), (18, 8), (19, 9), (19, 10)):
            dot(im, x, y, "8496ac")
        return im
    # Leave the pig's nostrils and wings legible even as the last sip passes behind them.
    for y in range(16, 19):
        for x in range(12, 19):
            c = GLASS.getpixel((x, y))
            if c[:3] in ((223, 170, 151), (169, 102, 92)):
                dot(im, x, y, "cc9e90" if c[0] == 223 else "995e56")
    for x, y, ink in ((11, 12, "d5e7ee"), (11, 13, "c9dce6"), (19, 14, "7887a1"), (19, 15, "74829a")):
        dot(im, x, y, ink)
    for x in range(13, 18):
        dot(im, x, 11, "cbe6ed", .34)
    return im


def liquid(top, shade):
    im = blank()
    for y in range(top, 22):
        w = 3 if 11 <= y < 16 else 2
        for x in range(15 - w, 16 + w):
            if not shade:
                dot(im, x, y, "ffffff")
                continue
            # The additive part of the tinted gradient is a translucent second layer.
            depth = .06 + .48 * (y - top) / (22 - top)
            if y == top:
                dot(im, x, y, "fff6cb", .44)
            elif y == top + 1 and 14 <= x <= 16:
                dot(im, x, y, "ffeebe", .23)
            elif x == 15 - w:
                dot(im, x, y, "b39989", .26 + .5 * depth)
            elif x >= 14 + w:
                side = .15 if x == 14 + w else .33
                dot(im, x, y, "201332", depth + side * (1 - depth))
            else:
                dot(im, x, y, "18072c", depth)
    return im


def gas(key, top, t):
    im = blank()
    lanes, rises, light, warm = FIZZ[key]
    for i, x in enumerate(lanes):
        phase = (1, 7, 4, 10)[i] + (0 if key == 7 else key)
        j = (t * rises / 2 + phase) % 12
        y = 21 - int(j * (22 - top) / 12)
        if key in (9, 10, 13, 15) and 4 < j < 8:
            x += 1 if x < 15 else -1
        dot(im, x, y, light if i % 2 == 0 else warm, .45 + .42 * sin(pi * j / 12))
        if y > top and 7 <= j < 8:
            dot(im, x, y - 1, light, .3)
    return im


def air(key, t):
    im = blank()
    if key == 26:
        # Cold vapour tumbles over both edges, warm steam travels upwards.
        for sign in (-1, 1):
            for i in range(3):
                u = (t + i * 8 + (4 if sign == 1 else 0)) % 24 / 24
                x = 15 + sign * round(3.2 + 3.1 * u)
                y = 8 + round(6 * u * u - 2.8 * sin(pi * u))
                dot(im, x, y, "65d6e5", .85 * sin(pi * u))
                dot(im, x, y - 1, "c4fffe", .83 * sin(pi * u))
                if u > .45:
                    dot(im, x - sign, y, "6bcad8", .67 * sin(pi * u))
                if .32 < u < .71:
                    dot(im, x, y + 2, "adfff8", .77 * sin(pi * u))
    else:
        for i in range(2 if key == 22 else 1):
            for j in range(6):
                u = (t + j * 2 + i * 13) % 24 / 24
                x = 14 + i * 3 + round(sin(u * 7 + t * pi / 12 + i))
                y = 8 - round(u * (7 if key == 22 else 5))
                dot(im, x, y, "ffe9cf" if key == 22 else "ffdda5", (.72 - j * .08) * sin(pi * u))
    return im


def depth(key, top, t):
    im = blank()
    h = 22 - top

    def inside(x, y, color, opacity):
        if top <= y < 22 and abs(x - 15) <= (3 if 11 <= y < 16 else 2):
            dot(im, x, y, color, opacity)

    if key in (31, 32):
        spectrum = ("98fbff", "bd8afa", "ff80be", "ffbb8b", "fff396", "81efca")
        for i in range(2):
            u = (t + 12 * i) % 24 / 24
            for x in range(12, 19):
                y = top + round(u * (h - 1) + sin(x + t * pi / 12))
                c = spectrum[(t // 4 + x // 2 + 3 * i) % 6] if key == 31 else "f83551"
                inside(x, y, c, .86)
                inside(x, y + 1, "ffccf8" if key == 31 else "ff9964", .65)
    elif key == 24:
        for i, x in enumerate((13, 17)):
            u = (t + 12 * i) % 24 / 24
            y = top + round(u * h)
            for j in range(4):
                inside(x, y - j, "ff2046", sin(pi * u) * (.95 - .22 * j))
            inside(x, y + 1, "820d46", .8 * sin(pi * u))
        for x in range(13, 18):
            dot(im, x, 21, "980d38", .72)
        if h <= 2:
            dot(im, 13 + t // 5, 21, "ff6866", .8)
    elif key == 1:
        dot(im, 13 + t // 5, top, "efffff", .85)
        if h > 1:
            dot(im, 12 + max(1, t // 5), top + 1, "dbfcff", .55)
    else:
        color = {6: "fff4a8", 25: "d9f879", 27: "ffdd71", 28: "fffbb1", 29: "fffef6", 30: "a4332c"}[key]
        for x, offset in ((13, 0), (15, 8), (17, 16)):
            u = (t * (2 if key == 29 else 1) + offset) % 24 / 24
            y = top + round(u * (h - 1))
            inside(x, y, color, .92 * sin(pi * u))
            if key in (27, 28, 30):
                inside(x + 1, y, "ffc061" if key == 30 else "ff9c18", .85 * sin(pi * u))
        if key == 28 and h > 3:
            tile(im, 14, top - 3, ".aa/aha/agh", a="edb52e", h="ffe467", g="ae6819")
        elif key == 28:
            tile(im, 14, top - 1, ".a./ahg", a="edb52e", h="ffe467", g="ae6819")
            dot(im, 14 + t // 8, top, "fff6b8", .8)
        if key == 29:
            dot(im, 16, top - 1, "fffcea", .55 + .4 * sin(t * pi / 12))
    return im


def tile(im, x, y, rows, **colors):
    for j, row in enumerate(rows.split("/")):
        for i, k in enumerate(row):
            if k != ".":
                dot(im, x + i, y + j, colors[k])


def head(key, top, t):
    im = blank()
    if key == 23:
        for i in range(2):
            angle = pi * (t / 12 + i)
            for j in range(min(6, 22 - top)):
                x = 15 + (-1 if i else 1) + round(1.05 * sin(angle - j * 1.04))
                a = max(0, min(1, 4.4 + sin(angle) - j))
                if x > 13:
                    dot(im, x - 1, top + j, "ffcbbe", a * .29)
                dot(im, x, top + j, "ffebce", a * (.88 - .1 * j))
        tile(im, 12, top - 1, ".cc.hc./chhcchc", c="ffdabf", h="fffce1")
        dot(im, 13 + t // 5, top - 1, "ffffeb", .81)
    else:
        c = {10: "ccffed", 22: "e7ac6b", 16: "ffe99a"}[key]
        for x in range(13, 18):
            dot(im, x, top, c, .86)
            if sin(t * pi / 12 + x * 2) > .35:
                dot(im, x, top - 1, "fff9ed", .85)
        if key == 16 and top <= 12:
            tile(im, 13, top + 1, "l.ll./l.l.l/l.ll.", l="fff5bf")
    return im


def edge(key, top, t):
    im = blank()
    if key == "lemon":
        return edge(6, top, t).transpose(Image.Transpose.FLIP_LEFT_RIGHT).crop((1, 0, 33, 32))
    bob = int(5 <= (t + key) % 24 < 13)
    # Once the surface drops below the shoulders, the garnish travels inside the glass.
    inset = 2 if top >= 16 else 0
    left, right = 10 + inset, 16 - inset
    y = top - 3 - bob
    if key == 3:
        tile(im, 12 + inset // 2, min(18, top - 1 - int(5 <= t <= 13)), ".hh./hllb/blb./.b..",
             h="f2fcff", l="c4d9fd", b="8c98c5")
        if top >= 19:
            dot(im, 13 + t // 8, 19, "fffffa", .9)
    elif key in (6, 9, 13, 25, 27):
        peel, fruit, light = {
            6: ("c4992b", "ffe341", "fffdaf"), 9: ("82aa36", "ddfb67", "fcffca"),
            13: ("398a34", "98db53", "edffa9"), 25: ("538437", "b6eb48", "fbffa9"),
            27: ("cf601e", "ffab33", "ffeb8a"),
        }[key]
        if key == 27:
            tile(im, left, top - 2 - int(4 <= t < 11), ".ggg./ghllg/.ghl./..gg.", g=peel, l=fruit, h=light)
        else:
            if key == 25:
                y = top - 3 - int(15 <= t < 21)
            if key == 6:
                y = top - 3 - int(14 <= t < 21)
            tile(im, left if key == 13 else right, y, ".ggg./glhlg/.hlg./.gg..", g=peel, l=fruit, h=light)
    elif key == 30:
        tile(im, left, y, ".gg.g/.rrr./rhard/.drd.", g="59863e", r="f74936", d="ad2d32", h="ffb487", a="ffd85e")
    elif key in (8, 15):
        tile(im, 12 + inset // 2, top - 4, "..s./.s../hrr./rd..", h="ffcb99", r="f74851", s="933849", d="aa2141")
    elif key == 26:
        tile(im, right, top - 4, "...d/l.ld/dld./.d..", l="52e695", d="19806d")
    elif key == 11:
        tile(im, 14, top + 1 if top <= 12 else min(top - 3, 18), "shs/hhh/shs/.s.",
             h="ffedf8" if 3 <= t <= 6 else "f3bcff", s="a34584")
    elif key in (14, 33):
        tile(im, left + 1, y - 1, ".gg/gh./.g./.hg/gg.", g="f4d447" if key == 33 else "cf771d", h="fff5a2")
    elif key == 12:
        tile(im, right, y - 1, ".hd/hd./.hd/..d/.dd", d="812348", h="ff99c1")
    elif key in (5, 17):
        tile(im, left + 1 if key == 17 else right, y + 1, ".hh./hmmg/.mg.", h="fffbdb", m="ffd483", g="b37640")
    # At the heel of the glass there is no room for an entire wheel of fruit.
    # Keep a bright peel and the bobbing glint inside the walls, even on the last sip.
    if top >= 16:
        for y in range(16, 23):
            for x in range(10, 22):
                if abs(x - 15) > 2 or y >= 22:
                    im.putpixel((x, y), (0, 0, 0, 0))
    return im


def build(path):
    deck = Dmi(32, 32)

    def add(name, frames):
        frames = list(frames)
        assert any(frame.getbbox() for frame in frames), name
        if name != "base" and all(frame.tobytes() == frames[0].tobytes() for frame in frames[1:]):
            frames = frames[:1]
        state = deck.state(name)
        for frame in frames:
            state.frame(frame, delay=1)
        if len(frames) == 1:
            state.delays = []

    add("base", [glass(False)] * TICKS)
    add("front", [glass(True)])
    for key in (4, 22, 26):
        add(f"air_{key}", (air(key, t) for t in range(TICKS)))
    for level in range(1, LEVELS + 1):
        top = 22 - level
        add(f"fill_{level}", [liquid(top, False)])
        add(f"shade_{level}", [liquid(top, True)])
        for draw, keys in (
            (gas, FIZZ),
            (depth, (1, 6, 24, 25, 27, 28, 29, 30, 31, 32)),
            (head, (10, 16, 22, 23)),
            (edge, (3, 5, 6, 8, 9, 11, 12, 13, 14, 15, 17, 25, 26, 27, 30, 33, "lemon")),
        ):
            for key in keys:
                add(f"{draw.__name__}_{key}_{level}", (draw(key, top, t) for t in range(TICKS)))
    path.parent.mkdir(parents=True, exist_ok=True)
    deck.to_file(path)
    restored = Dmi.from_file(path)
    assert (restored.width, restored.height) == (32, 32)
    assert len({state.name for state in restored.states}) == len(restored.states)
    assert restored.get_state("base").framecount == TICKS
    for a, b in zip(deck.states, restored.states, strict=True):
        assert (a.name, a.dirs, a.delays) == (b.name, 1, b.delays)
        assert b.framecount in (1, TICKS)
        assert b.delays == ([1] * TICKS if b.framecount == TICKS else [])
        for f, g in zip(a.frames, b.frames, strict=True):
            assert f.tobytes() == g.tobytes()
    print(path, len(deck.states), "states,", sum(s.framecount for s in deck.states), "frames")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    target = parser.add_mutually_exclusive_group()
    target.add_argument("--install", action="store_true")
    target.add_argument("--output", type=Path, default=Path("tmp/diner-drinks-build/diner_mixes.dmi"))
    args = parser.parse_args()
    build(ICONS / "diner_mixes.dmi" if args.install else args.output)
