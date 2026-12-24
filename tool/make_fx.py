"""Pictures for the effects (lib/fx), into assets/fx. Run after prepare_assets.py:

    python3 tool/make_fx.py

Each outdoor scene is cut out of its sky, so that clouds, birds and mountains
can move behind it; the sky, clouds and grass in front are drawn here.
"""
import os, random, sys
from PIL import Image, ImageDraw

GAME = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ART = os.environ.get("FIELDWATCH_ART", os.path.join(os.path.dirname(GAME), "fieldwatch-pixel-art"))
sys.path.insert(0, ART); sys.dont_write_bytecode = True
import make_environments as art

ENV, OUT = os.path.join(GAME, "assets", "environments"), os.path.join(GAME, "assets", "fx")
HILLS = ["#6fa9cf", "#9cc6dc", "#d5dfe0", "#f6d9b8"]
CLOUD = ["#ffffff", art.mix("#ffffff", "#9cc7dc", .5)]
BIRDS = ["#4a5b70", "#3f4f63"]
STARS = ["#ffffff", "#b9c4ff", "#ffe9a8", "#fff3c9", "#141a4c", "#8d95d6"]
PEAKS = ["#8fa9bd", "#7690a8", "#eef4f7", "#7e99af", "#66809a"]
# scene: (colours that belong to the sky, boxes where everything does: the sun)
CUT = {
    "village_day": (art.DAY + CLOUD + BIRDS, [(250, 2, 298, 50)]),
    "village_night": (art.NIGHT + STARS, []),
    "doorstep": (art.DAY + CLOUD + BIRDS, []),
    "market": (art.DAY + CLOUD + BIRDS, []),
    "hills_no_signal": (HILLS + CLOUD + BIRDS + PEAKS, []),
}


def cut(name):
    """The scene without its sky: flooded from the top edge."""
    im = Image.open(os.path.join(ENV, name + ".png")).convert("RGBA")
    colours, boxes = CUT[name]
    keys = {art.rgb(c) for c in colours}
    p, (w, h) = im.load(), im.size
    todo, seen = [(x, 0) for x in range(w)], set()
    while todo:
        x, y = todo.pop()
        if not (0 <= x < w and 0 <= y < h) or (x, y) in seen:
            continue
        if p[x, y][:3] not in keys and not any(a <= x <= c and b <= y <= d for a, b, c, d in boxes):
            continue
        seen.add((x, y))
        # Corners too: birds and stars are single diagonal pixels.
        todo += [(x + i, y + j) for i in (-1, 0, 1) for j in (-1, 0, 1)]
    for q in seen:
        p[q] = (0, 0, 0, 0)
    im.save(os.path.join(OUT, name + "_near.png"))
    return len(seen) / (w * h)


def cloud(name, blobs, w, h):
    im = Image.new("RGBA", (w, h)); d = ImageDraw.Draw(im)
    for dy, c in ((0, "#c4dfec"), (-2, "#e9f5fa"), (-4, "#ffffff")):
        for x, y, r in blobs:
            r2 = r + (0 if dy == 0 else -1)
            d.ellipse((x - r2, y - r2 + dy, x + r2, y + r2 + dy), fill=c)
    d.rectangle((0, h - 4, w, h), fill=(0, 0, 0, 0))  # flat underneath
    im.save(os.path.join(OUT, name + ".png"))


def peaks():
    w = 960; im = Image.new("RGBA", (w, 180)); d = ImageDraw.Draw(im)
    for x, h in ((20, 66), (110, 90), (230, 62), (340, 82), (490, 58), (630, 88), (760, 64), (880, 92)):
        d.polygon([(x - h * 1.2, 130), (x, 130 - h), (x + h * 1.2, 130)], fill="#8fa9bd")
        d.polygon([(x, 130 - h), (x + h * 1.2, 130), (x + h * .2, 130)], fill="#7690a8")
        t = 130 - h
        d.polygon([(x, t), (x - 10, t + 12), (x - 5, t + 9), (x - 2, t + 15), (x + 2, t + 10), (x + 6, t + 14), (x + 10, t + 12)], fill="#eef4f7")
    d.rectangle((0, 129, w, 180), fill="#8fa9bd")
    im.save(os.path.join(OUT, "peaks.png"))


def grass(name, c, tip, seed):
    """Tall grass close to the eye, along the bottom."""
    rnd = random.Random(seed); w, h = 800, 26
    im = Image.new("RGBA", (w, h)); d = ImageDraw.Draw(im)
    x = -6
    while x < w:
        n = rnd.randrange(5, 12)
        for _ in range(n):
            x0 = x + rnd.randrange(16); tall = rnd.randrange(6, 19); lean = rnd.randrange(-4, 5)
            d.line([(x0, h), (x0 + lean // 3, h - tall * 2 // 3), (x0 + lean, h - tall)], fill=c, width=2 if tall > 9 else 1)
            if rnd.random() < .22: d.rectangle((x0 + lean - 1, h - tall - 2, x0 + lean + 1, h - tall), fill=tip)
        x += rnd.randrange(14, 58)
    im.save(os.path.join(OUT, name + ".png"))


def main():
    os.makedirs(OUT, exist_ok=True)
    for name in CUT:
        print(name, "sky %d%%" % round(cut(name) * 100))
    for name, colours in (("sky_day", art.DAY), ("sky_night", art.NIGHT), ("sky_hills", HILLS)):
        art.sky(320, colours)[0].convert("RGB").save(os.path.join(OUT, name + ".png"))
    im = Image.new("RGBA", (27, 27)); d = ImageDraw.Draw(im)
    d.ellipse((0, 0, 26, 26), fill="#ffe08a"); d.ellipse((2, 2, 24, 24), fill="#fff0b3"); d.ellipse((5, 4, 18, 17), fill="#fffbe0")
    im.save(os.path.join(OUT, "sun.png"))
    im = Image.new("RGBA", (27, 27)); d = ImageDraw.Draw(im)
    d.ellipse((0, 1, 24, 25), fill="#fff3c9"); d.ellipse((7, -2, 30, 21), fill=(0, 0, 0, 0))
    im.save(os.path.join(OUT, "moon.png"))
    cloud("cloud_a", ((12, 20, 9), (25, 15, 13), (41, 18, 11), (54, 22, 7)), 64, 32)
    cloud("cloud_b", ((9, 15, 7), (20, 12, 10), (32, 16, 7)), 42, 24)
    cloud("cloud_c", ((12, 22, 8), (26, 16, 12), (44, 14, 13), (62, 18, 11), (77, 22, 7)), 88, 32)
    peaks()
    grass("grass_day", "#24573f", "#f2b04e", 3)
    grass("grass_night", "#0d1636", "#34427c", 3)
    grass("grass_hills", "#2b5540", "#b58be0", 7)


if __name__ == "__main__":
    main()
