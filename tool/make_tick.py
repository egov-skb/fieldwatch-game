"""Draws Tick, the mascot: assets/sprites/tick.png and tick.json.

Run from anywhere:  python3 tool/make_tick.py    (needs Pillow)

A walking magnifier: the lens is the face, with two big eyes and no mouth.
The eyes, eyebrows and arms carry the mood; FieldWatch's tick is its badge.
Frames are 48x56 like the rest of the cast, with the boots on row 52. The
rows idle, talk, act and walk match everyone's; the others are Tick's own.
A pose is held by repeating its frame. lib/ui/tick_portrait.dart lists the
rows for the portraits: test/tick_test.dart checks that the two agree.
"""
import json, os
from PIL import Image

OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "sprites")
W, H, COLS = 48, 56, 12


def rgb(h):
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4)) + (255,)


INK, WHITE = rgb("1F1A2E"), rgb("FFFFFF")
# Each material: light, base, dark. The light comes from the upper left.
SHELL = [rgb(c) for c in ("3F93AE", "136484", "0B4B66")]
STEEL = [rgb(c) for c in ("A9C6D0", "6F98A8", "4A6F82")]
ORANGE = [rgb(c) for c in ("FFA873", "F47738", "C4531C")]
GOLD = [rgb(c) for c in ("FFF3C4", "FFCF5C", "C88A24")]
GLASS, GLASS_DEEP, RIM = rgb("CDEFFB"), rgb("A6D8EC"), rgb("7FB9D2")
CHEEK = rgb("F0A48C")


def box(x0, y0, x1, y1, cut=()):
    """A block of pixels; cut[i] pixels are taken off each side of the i-th
    row from its top and bottom, to round it."""
    out = set()
    for y in range(y0, y1 + 1):
        d = min(y - y0, y1 - y)
        c = cut[d] if d < len(cut) else 0
        out |= {(x, y) for x in range(x0 + c, x1 - c + 1)}
    return out


def disc(cx, cy, r):
    n = int(r) + 1
    return {(x, y) for x in range(int(cx) - n, int(cx) + n + 2) for y in range(int(cy) - n, int(cy) + n + 2)
            if (x - cx) ** 2 + (y - cy) ** 2 <= r * r}


def oval(cx, cy, rx, ry):
    return {(x, y) for x in range(W) for y in range(-8, H) if ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2 <= 1}


def limb(a, b, r=1.6):
    """A thick line."""
    out, n = set(), 12
    for i in range(n + 1):
        out |= disc(a[0] + (b[0] - a[0]) * i / n, a[1] + (b[1] - a[1]) * i / n, r)
    return out


class Frame:
    def __init__(self):
        self.im = Image.new("RGBA", (W, H))

    def dots(self, points, colour):
        for x, y in points:
            if 0 <= x < W and 0 <= y < H:
                self.im.putpixel((int(x), int(y)), colour)

    def part(self, shape, tones):
        """A shape with an ink outline, lit on its upper left edge."""
        light, base, dark = tones
        self.dots({(x + i, y + j) for x, y in shape for i, j in ((1, 0), (-1, 0), (0, 1), (0, -1))} - shape, INK)
        self.dots(shape, base)
        self.dots({p for p in shape if (p[0] + 1, p[1]) not in shape or (p[0], p[1] + 1) not in shape}, dark)
        self.dots({p for p in shape if (p[0] - 1, p[1]) not in shape or (p[0], p[1] - 1) not in shape}, light)


# From the middle of the lens to the middle of each eye, and the star in it.
EYE_GAP = 5
STAR = {(i, j) for j, w in enumerate((0, 0, 1, 2, 1, 0, 0), -3) for i in range(-w, w + 2)}
BADGE = {(x, y + t) for t in (0, 1) for x, y in ((21, 41), (22, 42), (23, 43), (24, 42), (25, 41), (26, 40))}
# Small signs beside the lens, by row.
SIGNS = {"?": ("1111.", "...11", "..11.", "..1..", ".....", "..1.."), "!": (".11..", ".11..", ".11..", ".11..", ".....", ".11..")}


def tick(dy=0, lift=0, eye="open", look=(0, 0), lid=0, brow=0, tilt=0, left=(11, 43),
         right=(36, 43), feet=((0, 0), (0, 0)), lean=0, squash=0, glint=0, stars=0, sign=None, chin=False):
    """dy: the body's bob. lift: everything off the ground. left and right:
    where the hands are. squash: the lens is wider and lower, or taller when
    negative. lid: rows of the eye covered. brow: rows it is raised; tilt:
    1 for a puzzled slope, -1 the other way. stars: 0, or which of two
    twinkles. chin: the right arm goes in front of the lens."""
    f, d, x = Frame(), dy - lift, lean
    # Legs and boots.
    for side, (fx, fy) in zip((18, 27), feet):
        f.part(box(side + fx, 45 + d, side + 2 + fx, 50 - lift + fy), STEEL)
        f.part(box(side - 2 + fx, 50 - lift + fy, side + 4 + fx, 52 - lift + fy, (1,)), ORANGE)

    def arm(shoulder, hand):
        f.part(limb((shoulder, 39 + d), (hand[0], hand[1] + d)), STEEL)
        f.part(disc(hand[0], hand[1] + d, 2.3), ORANGE)

    # The arms, the body with its badge, and the neck: the magnifier's handle.
    arm(16, left)
    if not chin:
        arm(31, right)
    f.part(box(16, 36 + d, 31, 47 + d, (2, 1)), SHELL)
    f.dots({(px, py + d) for px, py in BADGE}, WHITE)
    f.part(box(21 + x, 32 + d, 26 + x, 37 + d), STEEL)
    # The lens. The face moves down with it when it is squashed.
    d += squash
    cx, cy = 23.5 + x, 18.5 + d
    f.part(oval(cx, cy, 15 + squash, 15 - squash), ORANGE)
    f.dots(oval(cx, cy, 12.6 + squash, 12.6 - squash), INK)
    glass = oval(cx, cy, 11.8 + squash, 11.8 - squash)
    f.dots(glass, GLASS)
    f.dots({p for p in glass if p[0] - cx + p[1] - cy > 8}, GLASS_DEEP)
    f.dots({(int(cx) - 10 + glint + i, int(cy) - 2 + glint // 3 - i + t) for i in range(4) for t in (0, 1)} & glass, WHITE)
    # Two big eyes, side by side, that always look the same way.
    ey = 19.5 + d
    both = eye
    for ex in (cx - EYE_GAP, cx + EYE_GAP):
        eye = {"wink": "open" if ex < cx else "shut"}.get(both, both)
        if eye in ("open", "wide", "star"):
            tall = 7.2 if eye == "wide" else 6.5
            ball = oval(ex, ey, 4.4, tall)
            f.dots(oval(ex, ey, 5.2, tall + .8) & glass, RIM)
            f.dots(ball, WHITE)
            # The pupil moves less than the look, so it stays in the eye.
            px, py = ex + max(-1, min(1, look[0])), ey + .5 + max(-2, min(2, look[1]))
            if eye == "star":  # a find: a gold star in each pupil
                f.dots(oval(px, py, 3.6, 4.6) & ball, INK)
                f.dots({(int(px) + i, int(py) + j) for i, j in STAR} & ball, GOLD[1])
            else:
                f.dots(oval(px, py, 2.6, 3.4) & ball if eye == "wide" else oval(px, py, 3.2, 4.2) & ball, SHELL[1])
                f.dots(oval(px, py, 1.8, 2.2) & ball if eye == "wide" else oval(px, py, 2.4, 3.2) & ball, INK)
                f.dots(box(int(px) - 1, int(py) - 2, int(px), int(py) - 1) & ball, WHITE)
                f.dots({(int(px) + 1, int(py) + 2)} & ball, GLASS)
            if lid:
                top = min(q[1] for q in ball)
                f.dots({q for q in ball if q[1] < top + lid}, SHELL[1])
                f.dots({q for q in ball if q[1] == top + lid}, INK)
        else:  # a curve: down for a blink, up for joy
            for i in range(8):
                h = (0, 1, 2, 2)[min(i, 7 - i)]
                y = int(ey) + (h if eye == "shut" else 1 - h)
                f.dots({(int(ex) - 3 + i, y), (int(ex) - 3 + i, y + 1)}, INK)
    # The eyebrows say most of the mood: tilt raises one and lowers the other.
    for side, ex in ((-1, cx - EYE_GAP), (1, cx + EYE_GAP)):
        for i in range(6):
            y = 10 + d - brow + (0 if 1 <= i <= 4 else 1) + side * tilt
            f.dots({(int(ex) - 2 + i, y), (int(ex) - 2 + i, y + 1)}, INK)
    # Cheeks, and brighter ones when happy.
    glow = 3 if eye in ("joy", "star") else 2
    f.dots({(px + x, py + d) for px, py in box(17 - glow, 26, 16, 27) | box(31, 26, 30 + glow, 27)} & glass, CHEEK)
    d -= squash
    # Stars beside a good find, and the signs.
    if stars:
        for (sx, sy), big in (((5, 7), stars == 1), ((41, 4), stars == 2)):
            f.dots({(sx, sy), (sx - 1, sy), (sx + 1, sy), (sx, sy - 1), (sx, sy + 1)}, GOLD[1])
            if big:
                f.dots({(sx - 2, sy), (sx + 2, sy), (sx, sy - 2), (sx, sy + 2)}, GOLD[1])
                f.dots({(sx, sy)}, WHITE)
    if sign:
        f.part({(40 + i, 1 + j) for j, row in enumerate(SIGNS[sign]) for i, c in enumerate(row) if c == "1"}, [GOLD[1]] * 3)
    if chin:
        arm(31, right)
    return f.im


def idle():
    down = dict(dy=1)
    return [tick(), tick(), tick(), tick(**down), tick(**down), tick(**down), tick(lid=6), tick(eye="shut"),
            tick(lid=6), tick(dy=1, look=(3, 0), brow=1), tick(dy=1, look=(3, 0), brow=1), tick(dy=1, look=(-3, 0), brow=1)]


def talk():
    return [tick(right=(38, 40)), tick(dy=1, right=(40, 37)),
            tick(dy=1, brow=1, right=(42, 34)), tick(brow=1, right=(42, 32)),
            tick(right=(42, 34), lean=1), tick(dy=1, lid=6, right=(41, 36), lean=1),
            tick(dy=1, eye="shut", right=(40, 38)), tick(lid=6, right=(39, 38), left=(9, 40)),
            tick(brow=1, right=(41, 36), left=(6, 36)), tick(dy=1, brow=1, right=(41, 35), left=(6, 35)),
            tick(dy=1, right=(40, 37), left=(7, 37)), tick(right=(38, 40), left=(9, 40))]


def act():
    """Looks left, looks right, narrows the eye... and finds something."""
    near = dict(right=(39, 39))
    return [tick(look=(-3, 1), lean=-1, **near), tick(look=(-4, 1), lean=-3, dy=1, **near),
            tick(look=(-4, 1), lean=-3, dy=1, lid=4, tilt=1, **near), tick(look=(0, 1), lean=-1, glint=3, **near),
            tick(look=(3, 1), lean=1, glint=6, **near), tick(look=(4, 1), lean=3, dy=1, glint=9, **near),
            tick(look=(4, 1), lean=3, dy=1, lid=4, tilt=-1, **near), tick(look=(4, 1), lean=3, dy=1, lid=4, tilt=-1, **near),
            tick(eye="wide", brow=1, squash=-1, sign="!", right=(40, 36)),
            tick(eye="star", brow=1, stars=1, right=(41, 34)), tick(eye="star", dy=1, stars=2, right=(41, 35)),
            tick(dy=1, stars=1, right=(39, 39))]


def walk():
    on = dict(look=(2, 0))
    return [tick(feet=((-2, 0), (2, -1)), left=(13, 43), right=(34, 44), squash=1, **on),
            tick(dy=-1, feet=((-1, 0), (1, -2)), brow=1, **on),
            tick(dy=-1, feet=((1, 0), (-1, -1)), left=(9, 42), right=(38, 41), lean=1, **on),
            tick(feet=((2, -1), (-2, 0)), left=(9, 42), right=(38, 41), squash=1, **on),
            tick(dy=-1, feet=((1, -2), (-1, 0)), brow=1, **on),
            tick(dy=-1, feet=((-1, -1), (1, 0)), left=(13, 43), right=(34, 44), lean=1, **on)]


def happy():
    """Crouches, jumps, lands, and beams."""
    up = dict(eye="joy", left=(4, 32), right=(43, 32))
    proud = dict(eye="star", left=(8, 38), right=(39, 38))
    return [tick(dy=2, squash=2, eye="joy", left=(8, 43), right=(39, 43)),
            tick(squash=-1, eye="wide", brow=1, left=(5, 37), right=(42, 37)),
            tick(lift=2, brow=1, **up), tick(lift=4, squash=1, stars=1, feet=((-1, 0), (1, 0)), **up),
            tick(lift=4, squash=1, stars=2, feet=((-1, 0), (1, 0)), **up), tick(lift=2, stars=2, **up),
            tick(dy=2, squash=2, eye="joy", left=(7, 41), right=(40, 41)), tick(stars=1, brow=1, **proud),
            tick(stars=2, brow=1, **proud), tick(dy=1, stars=1, **proud), tick(dy=1, stars=2, **proud), tick(stars=1, **proud)]


def think():
    """Taps the chin, wonders, and gets an idea: the next try is better."""
    tap = dict(chin=True, lean=-1)
    on, off = dict(right=(31, 34), **tap), dict(right=(32, 36), **tap)
    idea = dict(eye="wide", brow=1, sign="!", right=(41, 31))
    return [tick(look=(3, -2), tilt=-1, **on), tick(look=(3, -2), tilt=-1, **off),
            tick(look=(3, -2), tilt=-1, sign="?", **on), tick(look=(3, -2), tilt=-1, sign="?", **off),
            tick(dy=1, eye="shut", sign="?", **on), tick(dy=1, look=(-3, -2), tilt=1, sign="?", **on),
            tick(dy=1, look=(-3, -2), tilt=1, sign="?", **off), tick(dy=1, look=(-3, -2), tilt=1, lid=4, **on),
            tick(dy=1, look=(0, 1), lid=6, **on), tick(squash=-1, **idea), tick(**idea), tick(dy=1, **idea)]


def wave():
    """Hello! Ends with a wink."""
    hi = lambda x, y=30, **k: tick(right=(x, y), left=(10, 42), **k)
    return [hi(43, brow=1), hi(40, 28, brow=1, lean=-1), hi(44, 31, dy=1),
            hi(40, 28, dy=1, lean=-1), hi(44, 31, brow=1), hi(41, 29, lean=-1),
            hi(43, eye="wink", dy=1), hi(43, eye="wink", dy=1)]


def wow():
    """Something worth checking: surprise first, then a closer look."""
    oh = dict(eye="wide", brow=1, sign="!", left=(8, 38), right=(39, 38))
    closer = dict(lean=2, dy=1, right=(39, 39))
    return [tick(lid=6), tick(dy=1, squash=2, eye="shut"), tick(lift=1, squash=-1, **oh), tick(**oh),
            tick(dy=1, **oh), tick(**oh), tick(look=(3, 1), **closer), tick(look=(3, 1), lid=4, tilt=-1, **closer),
            tick(look=(3, 1), lid=4, tilt=-1, **closer), tick(look=(-3, 1), lid=4, tilt=1, lean=-2, dy=1, right=(38, 40)),
            tick(look=(-3, 1), lean=-2, dy=1, right=(38, 40)), tick(brow=1)]


CLIPS = {"idle": (190, idle()), "talk": (120, talk()), "act": (210, act()), "walk": (100, walk()),
         "happy": (100, happy()), "think": (230, think()), "wave": (150, wave()), "wow": (190, wow())}


def main():
    sheet = Image.new("RGBA", (W * COLS, H * len(CLIPS)))
    clips = {}
    for row, (name, (ms, frames)) in enumerate(CLIPS.items()):
        for col, im in enumerate(frames):
            sheet.paste(im, (col * W, row * H))
        clips[name] = {"row": row, "start": 0, "end": len(frames) - 1, "fps": round(1000 / ms, 4), "loop": True}
    sheet.save(os.path.join(OUT, "tick.png"), optimize=True)
    with open(os.path.join(OUT, "tick.json"), "w") as fh:
        json.dump({"meta": {"image": "tick.png", "frameWidth": W, "frameHeight": H, "columns": COLS,
                            "rows": len(CLIPS)}, "clips": clips}, fh, indent=1)


if __name__ == "__main__":
    main()
