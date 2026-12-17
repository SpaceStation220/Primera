"""Build the diner glass layers. Run py -3 -B -m tools.diner_drinks.mixes --install."""
import argparse
from math import cos, pi, sin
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


def radius(y):
    return 3 if 11 <= y < 16 else 2


def liquid(top, shade, t=0):
    im = blank()
    h = 22 - top
    for y in range(top, 22):
        w = radius(y)
        depth = (y - top) / h
        for x in range(15 - w, 16 + w):
            if not shade:
                dot(im, x, y, "ffffff")
            elif y == top:
                dot(im, x, y, "fff6da", .22 if h < 3 else .38)
            elif x == 15 - w:
                dot(im, x, y, "fff8ec", .36 - .14 * depth)
            elif x == 15 + w:
                dot(im, x, y, "210e39", .35 + .35 * depth)
            elif y == 21:
                dot(im, x, y, "ffc27c", .24 if x < 16 else .12)
            elif x == 14 + w:
                dot(im, x, y, "260f35", .19 + .34 * depth)
            elif y == top + 1 and x < 16:
                dot(im, x, y, "fffcda", .18)
            else:
                dot(im, x, y, "240d36", .04 + .36 * depth)
    if shade:
        phase = 2 * pi * t / TICKS
        x = 15 + round(1.7 * sin(phase))
        dot(im, x, top, "fffde7", .48 + .32 * cos(phase))
        if h > 2:
            y = top + 1 + round((h - 3) * (.5 - .45 * cos(phase)))
            dot(im, 15 - radius(y), y, "efffff", .57 + .25 * sin(phase))
    return im


def gas(key, top, t):
    im = blank()
    lanes, rises, light, warm = FIZZ[key]
    h = 22 - top
    for i, lane in enumerate(lanes):
        phase = ((t * rises + (2, 15, 8, 21)[i] + key) % TICKS) / TICKS
        color = light if i % 2 == 0 else warm
        if phase < .78:
            v = phase / .78
            y = 21 - round(v ** 1.18 * (h - 1))
            x = lane
            if h > 5 and .28 < v < .65:
                x += 1 if lane < 15 else -1
            dot(im, x, y, color, .36 + .58 * sin(pi * v))
            if h > 4 and y < 20 and i % 2 == 0:
                dot(im, lane, y + 2, warm, .53 * sin(pi * v))
        elif phase < .93:
            dot(im, lane, top, light, .96)
            if h > 2:
                dot(im, lane, top - 1, warm, .84)
        else:
            dot(im, lane + (1 if lane < 15 else -1), top - 1, light, .6)
    return im


def air(key, t):
    im = blank()
    phase = 2 * pi * t / TICKS
    if key == 26:
        for side in (-1, 1):
            swell = .57 + .37 * sin(phase + side * 1.28)
            for i in range(4):
                x = 15 + side * (3 + i)
                y = 7 - round(swell * 1.8 + .6 * sin(phase - i * .8))
                a = swell * (1, .95, .65, .25)[i]
                dot(im, x, y, "84f5ff", a)
                dot(im, x, y + 1, "47ccef", a * .58)
                if i == 1:
                    dot(im, x, y - 1, "dcffff", a * .6)
    else:
        coffee = key == 22
        for i in range(2 if coffee else 1):
            height = 7 if coffee else 5
            for j in range(height):
                v = j / height
                curl = phase - 6 * v + 2.7 * i
                x = (14 + 3 * i if coffee else 15) + round(sin(curl) * (.6 + 1.2 * v))
                a = (1 - v ** 1.7) * (.61 + .22 * cos(curl))
                dot(im, x + (1 if i else -1), 7 - j, "ffe3ad", a * .4)
                dot(im, x, 7 - j, "fff0dc" if coffee else "ffdd94", a)
    return im


def depth(key, top, t):
    im = blank()
    h = 22 - top
    phase = 2 * pi * t / TICKS

    def inside(x, y, color, opacity):
        if top <= y < 22 and abs(x - 15) <= radius(y):
            dot(im, x, y, color, opacity)

    if key in (31, 32):
        spectrum = ("6df6ff", "619aff", "b379ff", "ff63ab", "ffce7e", "81efca")
        layers = 2 if h >= 7 else 1
        for i in range(layers):
            bend = phase + 2.4 * i
            for x in range(12, 19):
                u = (x - 15) / 3 * (-1 if i else 1)
                crest = cos(3.9 * u - bend)
                pulse = ((1 + crest) / 2) ** 3
                curl = sin(3 * u + bend) + (.47 * crest if key == 31 else 1.2 * pulse - .34)
                axis = (i + .5) / layers + .13 * curl + .1 * u
                y = top + round((h - 1) * axis)
                if key == 31:
                    index = round((.5 * u + .39 * i + .26 * cos(bend + u)) * len(spectrum))
                    ink, tip = spectrum[index % len(spectrum)], "fff2fd"
                else:
                    ink, tip = ("ff441d" if pulse > .45 else "db1646"), "ffbc67"
                inside(x, y, ink, .6 + .38 * pulse)
                inside(x, y + 1, tip, .2 + .76 * pulse)
                if pulse > .7 and h > 4:
                    inside(x, y - 1, ink, .5)
    elif key == 24:
        for x in range(13, 18):
            crest = sin(x * 1.28 - phase) + .42 * cos(phase + x * 2)
            y = 21 - round(min(3, h * .21) * (.63 + .36 * crest))
            for j in range(y, 22):
                inside(x, j, "980634" if j > y else "ed1049", .74)
            inside(x, y - 1, "fe255d", .34)
            if crest > .4:
                inside(x, y, "ff7884", .35 + .35 * crest)
    elif key == 1:
        x = 15 + round(2 * sin(phase))
        inside(x, top, "efffff", .85)
        inside(x - 1, top + 1, "dbfcff", .55)
    elif key == 29:
        for j in range(h):
            x = 13 + (3 * j + j // 3) % 5
            inside(x, 21 - j, "fffdf1", .63 + .35 * cos(phase + j))
            inside(x + 1, 21 - j, "89a5cd", .35)
        dot(im, 15 + round(sin(phase)), top - 1, "fff8e4", .74 + .24 * cos(phase))
    else:
        color, shadow = {
            6: ("fff4a8", "deb419"), 25: ("d9f879", "749619"),
            27: ("ffe26d", "ed6b0c"), 28: ("fffbb1", "ff9c18"), 30: ("ffb75a", "a4332c"),
        }[key]
        count = min(3, h)
        for i in range(count):
            turn = phase + i * 2 * pi / count
            x = 15 + round(1.9 * sin(turn))
            y = top + round((h - 1) * (.5 + .4 * cos(turn + key)))
            inside(x, y, color, .71 + .24 * sin(turn))
            if h > 3:
                inside(x + (1 if cos(turn) > 0 else -1), y, shadow, .77)
        if key == 28 and h > 5:
            tile(im, 14, top + 1, ".ha/agh", a="edb52e", h="fff399", g="b1680b")
    return im


def tile(im, x, y, rows, **colors):
    for j, row in enumerate(rows.split("/")):
        for i, k in enumerate(row):
            if k != ".":
                dot(im, x + i, y + j, colors[k])


FOAM = {10: "bcffe1", 16: "ffe664", 22: "ec9949", 23: "fff3d4"}


def head(key, top, t):
    im = blank()
    phase = 2 * pi * t / TICKS
    cream = key == 23
    ink = FOAM[key]
    if top >= 20:
        dot(im, 15, top - 1, ink, .72 + .26 * sin(phase))
        dot(im, 16, top - 1, "ffffea", .56 + .4 * cos(phase))
        return im
    w = radius(top)
    for x in range(15 - w, 16 + w):
        swell = sin(phase + x * 1.5)
        dot(im, x, top, ink, .84 + .14 * swell)
        if swell > (-.45 if cream else .35):
            dot(im, x, top - 1, "fffdef", .95)
        if cream and top < 19 and abs(x - 15) <= radius(top + 1):
            dot(im, x, top + 1, "fff8e2", .26 + .23 * cos(phase + x))
    return im


# Side, silhouette, pigment, shadow, glint.
CHERRY = (-1, "..b./.b../hpp./pb..", "f74851", "ae1936", "ffedb9")
LEMON = (1, ".bbb./bhppb/.hpb./.bb..", "ffe341", "c4992b", "fffdaf")
ICE = (".hh./hpph/bpbb/.bb.", "b0d7ff", "767bbb", "f7ffff")
GARNISH = {
    3: (-1, *ICE),
    5: LEMON,
    6: LEMON,
    8: CHERRY,
    9: (1, ".bbb./bhppb/.hpb./.bb..", "ddfb67", "82aa36", "fcffca"),
    13: (-1, ".bbb./bpphb/.bph./..bb.", "98db53", "398a34", "edffa9"),
    15: CHERRY,
    17: (1, *ICE),
    25: (1, ".bbb./bhppb/.hpb./.bb..", "b6eb48", "538437", "fbffa9"),
    26: (1, "...b/p.hp/bpb./.b..", "52e695", "19806d", "a7ffcf"),
    27: (-1, ".bbb./bhppb/.bph./..bb.", "ff9e22", "c04c10", "fff194"),
    30: (-1, ".gg.g/.ppp./phpbb/.bpb.", "f74936", "ad2d32", "ffcc71"),
}


def edge(key, top, t):
    im = blank()
    reverse = key == "lemon"
    side, rows, ink, dark, light = GARNISH[6 if reverse else key]
    if reverse:
        rows = "/".join(row[::-1] for row in rows.split("/"))
        side = -1
    phase = 2 * pi * t / TICKS + side * 1.4
    rise = sin(phase)
    if top >= 16:
        x = 15 + side * 2
        # At y=17 the crest covers the full width of the liquid.
        y = max(19, top - 1) if top >= 19 else min(15, top - 1 - int(rise > .2))
        if key == 26:
            fog_y = 19 if top >= 19 else y - 1
            dot(im, 15, fog_y, "bcfffe", .65 - .15 * rise)
            dot(im, 17 if top >= 19 else 16, fog_y - 1, "7df8ff", .67 + .24 * rise)
        dot(im, x, y, ink)
        dot(im, x - side, y, light, .65 + .33 * rise)
        if top < 19:
            dot(im, x, y - 1, dark)
        return im

    shape = rows.split("/")
    w = len(shape[0])
    x = 15 - w if side < 0 else 16
    y = top - len(shape) + 1 - int(rise > .28)
    cube = key in (3, 17)
    if cube:
        y += 1
        x += int(side < 0)
        if cos(phase) < -.25:
            rows = ".hh./hppb/bbph/.bb."
        if side > 0:
            rows = "/".join(row[::-1] for row in rows.split("/"))
    if key == 26 and top >= 11:
        dot(im, 14, top - 2, "76eaff", .72 + .14 * rise)
        dot(im, 15, top - 2 - int(rise > .2), "c9fffe", .7 - .1 * rise)
    tile(im, x, y, rows, p=ink, b=dark, h=light, g="59863e")
    if cube or (w == 5 and key != 30):
        glint = x + 1 + round((w - 3) * (.5 + .5 * cos(phase)))
        dot(im, glint, y, light if cube else ink)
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
        add(f"shade_{level}", (liquid(top, True, t) for t in range(TICKS)))
        for draw, keys in (
            (gas, FIZZ),
            (depth, (1, 6, 24, 25, 27, 28, 29, 30, 31, 32)),
            (head, FOAM),
            (edge, (*GARNISH, "lemon")),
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
