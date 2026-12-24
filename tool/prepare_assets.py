"""Copies the FieldWatch pixel art into this game and makes the small extras.

Run from anywhere:  python3 tool/prepare_assets.py
Needs Pillow, Google Chrome for the phone and the dashboard, and Node 22 for the dashboard; the heading font also needs fonttools (skipped when missing, so
the committed assets/fonts/FieldWatchPixel.ttf is kept).

Only reads ../fieldwatch-pixel-art; only writes this game's assets/ folder.
"""
import json, math, os, shutil, struct, sys, wave
from PIL import Image

import dashboard_screens
import detail_scenes
import make_tick
import phone_screens

GAME = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ART = os.environ.get("FIELDWATCH_ART", os.path.join(os.path.dirname(GAME), "fieldwatch-pixel-art"))
OUT = os.path.join(GAME, "assets")


def folder(name):
    path = os.path.join(OUT, name)
    os.makedirs(path, exist_ok=True)
    return path


def environments():
    """The scenes are exported at 6x: take them back to native size, one
    sample a pixel, so the engine scales whole pixels itself. Then
    detail_scenes.py adds the game's own detail."""
    out = folder("environments")
    detail_scenes.helpers(ART)
    day = None
    for f in sorted(os.listdir(os.path.join(ART, "environments"))):
        if not f.endswith(".png"):
            continue
        im = Image.open(os.path.join(ART, "environments", f)).convert("RGB")
        w, h = im.width // 6, im.height // 6
        small = im.resize((w, h), Image.NEAREST)
        assert small.resize(im.size, Image.NEAREST).tobytes() == im.tobytes(), f
        name = f[:-4]
        if name == "village_day":  # sorts before village_night, which needs it
            day = small
        detail_scenes.detail(name, small, day).save(os.path.join(out, f), optimize=True)


def scenes():
    """An engine scene file for each environment, for the game and for the
    level editor. A scene that is there already is left alone."""
    out = folder("scenes")
    names = sorted(f[:-4] for f in os.listdir(os.path.join(OUT, "environments")) if f.endswith(".png"))
    names.sort(key=lambda n: n != "village_day")  # the title comes first
    for name in names:
        path = os.path.join(out, name + ".scene.json")
        if os.path.exists(path):
            continue
        w, h = Image.open(os.path.join(OUT, "environments", name + ".png")).size
        entity = {"name": "Background", "parentName": None, "components": [
            {"type": "TransformComponent", "fields": {"position": {"x": w / 2, "y": h / 2, "z": 0.0}}},
            {"type": "SpriteComponent", "fields": {"spritePath": "assets/environments/%s.png" % name, "pixelArt": True}},
            {"type": "LayerComponent", "fields": {"layerId": "background", "layer": -10}},
        ]}
        with open(path, "w") as fh:
            json.dump({"version": 11, "name": name, "mode": "2d", "entities": [entity]}, fh, indent=2)
    with open(os.path.join(out, "scenes.json"), "w") as fh:
        json.dump({"scenes": names}, fh, indent=2)


def sprites():
    """Each sheet, with the engine's grid-sheet JSON made from sheets.json."""
    out = folder("sprites")
    with open(os.path.join(ART, "sheets", "sheets.json")) as fh:
        meta = json.load(fh)
    fw, fh_ = meta["frame"]
    for name, clips in meta["characters"].items():
        if name == "tick":
            continue  # the game draws its own: tool/make_tick.py
        src = os.path.join(ART, "sheets", name + ".png")
        w, h = Image.open(src).size
        shutil.copyfile(src, os.path.join(out, name + ".png"))
        atlas(out, name, fw, fh_, w // fw, h // fh_,
              {c: (v["row"], v["frames"], v["ms"]) for c, v in clips.items()})


def atlas(out, name, fw, fh_, cols, rows, clips):
    data = {
        "meta": {"image": name + ".png", "frameWidth": fw, "frameHeight": fh_, "columns": cols, "rows": rows},
        "clips": {c: {"row": r, "start": 0, "end": n - 1, "fps": round(1000 / ms, 4), "loop": True}
                  for c, (r, n, ms) in clips.items()},
    }
    with open(os.path.join(out, name + ".json"), "w") as fh:
        json.dump(data, fh, indent=1)


MARKERS = {
    # Shapes differ, not only colours: a magnifier to look, a tick when seen.
    "look": ["................", "....iiiiii......", "..iiooooooii....", "..iowwwwwwoi....", ".iowwwwwwwwoi...",
             ".iowwiiiiwwoi...", ".iowiwwwwiwoi...", ".iowiwwwwiwoi...", ".iowiwwwwiwoi...", ".iowwiiiiiwoi...",
             "..iowwwwwiioi...", "..iioowwwoii....", "....iiooii......", "......ii........", "................", "................"],
    "seen": ["................", "....iiiiii......", "..iiggggggii....", "..iggggggggi....", ".iggggggggwgi...",
             ".igggggggwwgi...", ".iggggggwwggi...", ".igwgggwwgggi...", ".igwwgwwggggi...", ".iggwwwgggggi...",
             "..iggwgggggi....", "..iiggggggii....", "....iiggii......", "......ii........", "................", "................"],
}
INKS = {"i": (31, 26, 46, 255), "o": (244, 119, 56, 255), "w": (255, 255, 255, 255), "g": (0, 112, 60, 255), ".": (0, 0, 0, 0)}


def markers():
    out = folder("sprites")
    sheet = Image.new("RGBA", (16, 32))
    for row, name in enumerate(("look", "seen")):
        for y, line in enumerate(MARKERS[name]):
            for x, ch in enumerate(line):
                sheet.putpixel((x, row * 16 + y), INKS[ch])
    sheet.save(os.path.join(out, "marker.png"))
    atlas(out, "marker", 16, 16, 1, 2, {"look": (0, 1, 200), "seen": (1, 1, 200)})


def phone():
    """The field worker's phone: its screens and flow, from phone_screens.py.
    The folder is replaced whole, so screens of two versions never mix."""
    flow, images = phone_screens.draw(ART)
    out = folder("phone")
    for f in os.listdir(out):
        os.remove(os.path.join(out, f))
    with open(os.path.join(out, "flow.json"), "w") as fh:
        json.dump(flow, fh, indent=1)
    for f, im in images.items():
        im.save(os.path.join(out, f))


def dashboard():
    """Aisha's dashboard: its screens and flow, from dashboard_screens.py.
    The folder is replaced whole, like the phone's."""
    flow, images = dashboard_screens.draw(ART)
    out = folder("dashboard")
    for f in os.listdir(out):
        os.remove(os.path.join(out, f))
    with open(os.path.join(out, "flow.json"), "w") as fh:
        json.dump(flow, fh, indent=1)
    for f, im in images.items():
        im.save(os.path.join(out, f), quality=88, method=6)


def tones(path, notes, vol=.22, rate=22050):
    """notes: (frequency, seconds). A soft square wave with a short fade."""
    data = bytearray()
    for freq, secs in notes:
        n = int(rate * secs)
        for i in range(n):
            t = i / rate
            wave_ = 1 if math.sin(2 * math.pi * freq * t) > 0 else -1
            env = min(1, i / 60) * (1 - i / n) ** 1.4
            data += struct.pack("<h", int(32767 * vol * wave_ * env))
    with wave.open(path, "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(rate); w.writeframes(bytes(data))


def sounds():
    out = folder("audio")
    tones(os.path.join(out, "tap.wav"), [(520, .06)], .14)
    tones(os.path.join(out, "clue.wav"), [(659, .07), (880, .12)])
    tones(os.path.join(out, "good.wav"), [(523, .08), (659, .08), (784, .18)])
    tones(os.path.join(out, "think.wav"), [(392, .12), (330, .2)], .16)
    tones(os.path.join(out, "end.wav"), [(523, .1), (659, .1), (784, .1), (1047, .3)])


def font():
    """The environments' own 3x5 letters as a font, for headings."""
    try:
        from fontTools.fontBuilder import FontBuilder
        from fontTools.pens.ttGlyphPen import TTGlyphPen
    except ImportError:
        print("fonttools is missing: kept the font as it is")
        return
    sys.path.insert(0, ART)
    sys.dont_write_bytecode = True
    import make_environments as art
    extra = {"!": (1, "11101"), "?": (3, "61202"), ",": (2, "00012"), "'": (1, "11000"), "&": (3, "25253"),
             "(": (2, "12221"), ")": (2, "21112"), " ": (2, "00000")}
    chars = "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789:.-%/+" + "".join(extra)
    P = 100
    glyphs, widths, cmap = {}, {}, {}

    def draw(w, rows):
        pen = TTGlyphPen(None)
        for r, v in enumerate(rows):
            for b in range(w):
                if v >> (w - 1 - b) & 1:
                    x, y = b * P, (4 - r) * P
                    for i, p in enumerate(((x, y), (x, y + P), (x + P, y + P), (x + P, y))):
                        (pen.moveTo if i == 0 else pen.lineTo)(p)
                    pen.closePath()
        return pen.glyph()

    glyphs[".notdef"], widths[".notdef"] = draw(3, (7, 5, 5, 5, 7)), (4 * P, 0)
    for ch in chars:
        if ch in extra:
            w, rows = extra[ch][0], [int(v) for v in extra[ch][1]]
        else:
            w, rows = art.WIDE.get(ch, (3, [int(v) for v in art.glyph(ch)]))
        name = "u%04X" % ord(ch)
        glyphs[name], widths[name] = draw(w, rows), ((w + 1) * P, 0)
        cmap[ord(ch)] = name
        if ch.isalpha():
            cmap[ord(ch.lower())] = name
    fb = FontBuilder(6 * P, isTTF=True)
    fb.setupGlyphOrder(list(glyphs))
    fb.setupCharacterMap(cmap)
    fb.setupGlyf(glyphs)
    fb.setupHorizontalMetrics({n: (a, glyphs[n].xMin if hasattr(glyphs[n], "xMin") else 0) for n, (a, _) in widths.items()})
    fb.setupHorizontalHeader(ascent=6 * P, descent=-P)
    fb.setupNameTable({"familyName": "FieldWatch Pixel", "styleName": "Regular"})
    fb.setupOS2(sTypoAscender=6 * P, sTypoDescender=-P, usWinAscent=6 * P, usWinDescent=P)
    fb.setupPost()
    fb.save(os.path.join(folder("fonts"), "FieldWatchPixel.ttf"))


if __name__ == "__main__":
    steps = (environments, scenes, sprites, make_tick.main, markers, phone, dashboard, sounds, font)
    names = sys.argv[1:]  # such as: phone environments. All of them when empty
    for step in steps:
        if not names or step.__name__ in names:
            step()
    print("assets ready in", OUT)
