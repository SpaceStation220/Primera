"""Build the diner artwork from the drink recipes, without a running client.

From the Primera root use py -3 -B -m tools.diner_drinks.render [--state hf_whiskey].
"""
import argparse
from functools import partial
import json
from pathlib import Path

from tools.dmi import Dmi
from tools.diner_drinks import bar, base, bottles, desserts, dispenser, juices, refreshers

HERE = Path(__file__).resolve().parent
OUTPUT = HERE.parents[1] / "tmp" / "diner-drinks-build"
TARGET = HERE.parents[1] / "modular_bandastation/overmap/icons/diner_drinks.dmi"


def recipes():
    """Yield the exported name and a renderer accepting a 0-based tick."""
    ids = json.loads((HERE / "states.json").read_text(encoding="utf-8"))
    for number, name in enumerate(ids["base"] + ["hf_empty", "hf_fill0"], 1):
        yield name, partial(base.render, number)
    for index, (fn, _) in enumerate(dispenser.recipes):
        yield "hf_" + fn.__name__, partial(dispenser.render, index)
    for index, (name, _) in enumerate(juices.drinks):
        yield "hf_" + name, partial(juices.render, index)
    for name in bottles.recipes:
        yield "hf_" + name, partial(bottles.draw, name)
    for number, name, colors in desserts.spec:
        yield "hf_" + name, partial(desserts.frame, number, colors)
    for module in (refreshers, bar):
        for number, name in ids[module.__name__.split(".")[-1]].items():
            yield name, partial(module.draw, int(number))


def signature(state):
    return (state.name, state.dirs, state.delays, state.loop, state.rewind,
            state.movement, state.hotspots, [f.tobytes() for f in state.frames])


def build(only=None, reference=None, install=False):
    deck = Dmi(32, 32)
    seen = set()
    for name, draw in recipes():
        if name in seen:
            raise ValueError(f"Duplicate state {name}")
        seen.add(name)
        if only and only != name:
            continue
        state = deck.state(name)
        for t in range(24):
            image = draw(t)
            assert image.mode == "RGBA" and image.size == (32, 32) and image.getbbox(), name
            if state.frames and state.frames[-1].tobytes() == image.tobytes():
                state.delays[-1] += 1
            else:
                state.frame(image, delay=1)
        if state.framecount == 1:
            state.delays = []
        assert len({im.getbbox()[3] for im in state.frames}) == 1, name
    if not deck.states:
        raise ValueError(f"Unknown state {only}")
    OUTPUT.mkdir(exist_ok=True, parents=True)
    path = OUTPUT / ((only or "hf_140") + ".dmi")
    if reference and reference.resolve() == path.resolve():
        raise ValueError("Reference must be separate from the output")
    deck.to_file(path)
    restored = Dmi.from_file(path)
    for state, result in zip(deck.states, restored.states, strict=True):
        assert signature(state) == signature(result), state.name
    if reference:
        check = Dmi.from_file(reference)
        if not only:
            assert [s.name for s in check.states] == [s.name for s in deck.states]
        for result in restored.states:
            assert signature(check.get_state(result.name)) == signature(result), result.name
    if install:
        TARGET.write_bytes(path.read_bytes())
    print(TARGET if install else path, len(deck.states), "states,", sum(s.framecount for s in deck.states), "frames")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--state")
    parser.add_argument("--check-against", type=Path)
    parser.add_argument("--install", action="store_true", help="Replace the game DMI after verifying every frame")
    args = parser.parse_args()
    if args.install and (args.state or args.check_against):
        parser.error("--install requires a full build without --state or --check-against")
    build(args.state, args.check_against, args.install)
