"""Check the shared soda data before invoking the browser or writing assets."""

from pathlib import Path
import re

MISSIONS = Path("modular_bandastation/overmap/code/missions")
FOUNTAIN = Path("tgui/packages/tgui/interfaces/DinerSodaFountain.ts")
CANVAS = Path(__file__).with_name("canvas.cjs")
NUMBER = r"(\d+(?:\.\d+)?)"


def find(pattern, source, label):
    match = re.search(pattern, source)
    if not match:
        raise ValueError(f"{label}: expected declaration or expression not found")
    return match


def same(label, dm, canvas):
    if dm != canvas:
        raise ValueError(f"{label}: DM has {dm!r}, canvas has {canvas!r}")


def numbers(pattern, source, label):
    return tuple(map(float, find(pattern, source, label).groups()))


def entries(pattern, source, label):
    return find(pattern, source, label)[1].rstrip(",").split(",")


def verify_sources(dispenser, screen, fountain, exporter):
    colors = find(r"sodaColors\s*=\s*'([^']*)'", fountain, "sodaColors")[1].split()
    # Match the declarations independently of whitespace and line wrapping.
    dispenser, screen, fountain, exporter = (
        re.sub(r"\s+", "", re.sub(r"//[^\n]*", "", source))
        for source in (dispenser, screen, fountain, exporter)
    )
    rows = entries(r"tap_art=list\(([^)]*)\)", dispenser, "tap_art")
    taps = {}
    for row in rows:
        reagent, art = find(r"^(/datum/reagent/[\w/]+)=(\d+)$", row, "tap_art entry").groups()
        if reagent in taps or int(art) in taps.values():
            raise ValueError(f"tap_art: duplicate reagent or art number in {row}")
        taps[reagent] = int(art)
    if taps.get("/datum/reagent/consumable/ice") != 3:
        raise ValueError("tap_art: ice must use art 3")

    pigments = entries(r"pigments=list\(([^)]*)\)", screen, "pigments")
    dm_palette = {
        art: find(r'^"#([\da-fA-F]{6})"$', token, f"pigment {art}")[1].lower()
        for art, token in enumerate(pigments, 1)
        if token != "null"
    }
    same("tap_art and pigment slots", sorted(taps.values()), sorted(dm_palette))
    same("pigment table length", len(pigments), len(colors))
    dyes = {art: color.lower() for art, color in enumerate(colors, 1) if color != "0"}
    for art, red, green, blue in re.findall(r"dye\[(\d+)\]=\[(\d+),(\d+),(\d+)\];", fountain):
        art = int(art)
        if art not in dyes:
            raise ValueError(f"dye override: art {art} has no base pigment")
        dyes[art] = bytes(map(int, (red, green, blue))).hex()
    same("pigment art numbers", sorted(dm_palette), sorted(dyes))
    for art, color in dm_palette.items():
        same(f"pigment {art}", color, dyes[art])

    def effect_ids(name):
        result = [int(value.strip('"')) for value in entries(
            rf"\b{name}=list\(([^)]*)\)", screen, name
        )]
        if len(set(result)) != len(result) or not set(result).issubset(taps.values()):
            raise ValueError(f"{name}: duplicate or unknown effect art in {result}")
        return sorted(result)

    find(r"if\(fizz\[id\]\)soda\+=vol", fountain, "gas contribution")
    for dm, ts, after_colon in (("gas", "fizz", r"\["), ("cuts", "juiceArt", r"\{")):
        body = find(rf"const{ts}:[^=]+=\{{(.*?)\}};", fountain, ts)[1]
        ids = re.findall(rf"(?<!\w)(\d+):{after_colon}", body)
        same(f"{dm} and {ts}", effect_ids(dm), sorted(map(int, ids)))
    for effect in ("depth", "edge"):
        ids = entries(rf"\[([\d,]+)\]\)\{{layer\('{effect}_'", exporter, effect)
        same(f"{effect} layers", effect_ids(effect), sorted(map(int, ids)))

    mass = find(r"switch\(art\)(.*?)var/dye=", screen, "mixing weights")[1]
    weights = {}
    for ids, weight in re.findall(rf"if\(([\d,]+)\)mass\*={NUMBER}", mass):
        for art in ids.split(","):
            weights[int(art)] = float(weight)
    ts_mass = find(r"constmass=vol\*\((.*?)\);", fountain, "mixing weights")[1]
    weights_ts = {}
    for ids, weight in re.findall(rf"((?:id===\d+\|\|)*id===\d+)\?{NUMBER}:", ts_mass):
        for art in re.findall(r"id===(\d+)", ids):
            weights_ts[int(art)] = float(weight)
    if not weights or not ts_mass.endswith(":1"):
        raise ValueError("mixing weights: expected weighted arts and a default of 1")
    same("mixing weights", weights, weights_ts)
    cutoff, chroma, gain, brightness, floor = numbers(
        rf"span<sat\*{NUMBER}\).*?sat\*{NUMBER},span\*{NUMBER}\).*?"
        rf"lerp\(peak,light,{NUMBER}\).*?max\({NUMBER},span\)", fountain, "TS correction"
    )
    same("chroma and brightness correction",
         numbers(rf"span<intensity\*{NUMBER}\).*?intensity\*{NUMBER},span\*{NUMBER}\).*?"
                 rf"max\({NUMBER},span\).*?brightness-peak\)\*{NUMBER}", screen, "DM correction"),
         (cutoff, chroma, gain, floor, brightness))
    fallback = find(r'ingredient\["color"\]\|\|"#([0-9a-f]{6})"', screen, "DM fallback color")[1]
    channels = bytes.fromhex(fallback)
    ts_fallbacks = re.findall(r"\?rgb\([^()]+\):\[(\d+),(\d+),(\d+)\]", fountain)
    same("fallback pigment", [tuple(channels)] * 2, [tuple(map(int, rgb)) for rgb in ts_fallbacks])

    same("drain duration",
         numbers(rf"screen_duration={NUMBER}SECONDS", dispenser, "DM drain"),
         numbers(rf"constdrainDuration={NUMBER};", fountain, "TS drain"))
    # Liquid, floating slices and the animation clock share one progress value.
    find(r"clamp\(\(t-draining\.t\)/drainDuration\)", fountain, "drain progress")
    find(r"drainLevel\(drained\(t\)\)", fountain, "liquid drain")
    find(r"constp=drained\(t\);constarrived=.*?drainLevel\(p\)", fountain, "garnish drain")
    find(r"constexit=leaving\(id,mix,t\)", fountain, "slice drain")
    find(r"drained\(clock\)===1", fountain, "drain end")
    same("single dose duration",
         numbers(rf'screen_duration=\({NUMBER}\+first\["volume"\]\*{NUMBER}\)SECONDS', dispenser, "DM dose"),
         numbers(rf"pieces===1\?{NUMBER}\+n\*{NUMBER}:", fountain, "TS dose"))
    ts_dose = numbers(rf"pieces===1\?[^:]+:{NUMBER}\+min\({NUMBER},n\*{NUMBER}\)", fountain, "TS multi-dose")
    same("multi-dose duration",
         numbers(rf'screen_duration\+=\({NUMBER}\+min\({NUMBER},dose\["volume"\]\*{NUMBER}\)\)SECONDS',
                 dispenser, "DM multi-dose"), ts_dose)
    for dose in ("head", "dose"):
        same(f"stream tint timing ({dose})",
             numbers(rf'time=\({NUMBER}\+min\({NUMBER},{dose}\["volume"\]\*{NUMBER}\)\)SECONDS',
                     screen, "DM stream"), ts_dose)
    frames, delay, offset = numbers(
        rf"layer\('full',{NUMBER},{NUMBER},\(t\)=>lights\(t,0,t\+{NUMBER},", exporter, "full DMI layer"
    )
    celebration = numbers(rf"ready>=0&&ready<{NUMBER}\?", fountain, "TS celebration")[0]
    same("celebration duration in deciseconds", (frames - 1) * delay, celebration * 10)
    same("celebration sampling offset", offset, delay / 20)
    find(r'flick\("full",wings\)', screen, "DM celebration")
    return taps


def verify_repository_sources(tiles):
    files = (MISSIONS / "diner_soda.dm", MISSIONS / "diner_soda_screen.dm", FOUNTAIN, CANVAS)
    taps = verify_sources(*(path.read_text(encoding="utf-8") for path in files))
    catalogue = (MISSIONS / "diner_drink_text.dm").read_text(encoding="utf-8")
    entries = re.findall(r'"([^"]+)"\s*=\s*list\(.*?,\s*(/datum/reagent/[\w/]+)\)', catalogue)
    states = {path: name for name, path in entries}
    for path, number in taps.items():
        if not 1 <= number <= len(tiles) or tiles[number - 1].name != states.get(path):
            raise ValueError(f"Tap {path} needs {states.get(path)} in slot {number}. Check the DMI state order.")
