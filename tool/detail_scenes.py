"""Adds detail to the scenes from ../fieldwatch-pixel-art, in their own style.

prepare_assets.py calls detail(name, image) for each scene at native size.
Doors, houses and paths stay where they are, so the places to walk to in
lib/logic still fit. Some details are what the game talks about: the plan by
the pump, the notice at the mast, the paper sheet and the charging stall.
"""
import random, sys
from PIL import Image, ImageDraw


def helpers(art_folder):
    """The scenes' own drawing helpers, only read."""
    global art, INK, TEAL, ORANGE
    if art_folder not in sys.path:
        sys.path.insert(0, art_folder)
    sys.dont_write_bytecode = True
    import make_environments as art
    INK, TEAL, ORANGE = art.INK, art.TEAL, art.ORANGE


def far(im, draw, colours):
    """Draws behind what is there: only over pixels of these colours."""
    layer = Image.new("RGBA", im.size)
    draw(ImageDraw.Draw(layer))
    keep = {art.rgb(c)[:3] for c in colours}
    src, lp = im.load(), layer.load()
    for y in range(im.height):
        for x in range(im.width):
            if lp[x, y][3] and src[x, y][:3] not in keep:
                lp[x, y] = (0, 0, 0, 0)
    return layer


def glow(im, shapes):
    """See-through light: ("ellipse" or "polygon", points, colour with alpha)."""
    for kind, points, colour in shapes:
        layer = Image.new("RGBA", im.size)
        getattr(ImageDraw.Draw(layer), kind)(points, fill=colour)
        im.alpha_composite(layer)


# ── Small things ─────────────────────────────────────────────────────────

def bird(d, x, y, c="#4a5b70"):
    d.line([(x, y), (x + 2, y + 1), (x + 4, y)], fill=c)


def flower(d, x, y, c):
    d.line((x, y, x, y + 2), fill="#3f7d45")
    d.point([(x - 1, y - 1), (x + 1, y - 1), (x, y - 2), (x, y)], fill=c)
    d.point((x, y - 1), fill="#fff0b3")


def tuft(d, x, y, c="#5b9d4c"):
    d.line((x, y, x, y - 3), fill=c); d.line((x - 2, y, x - 3, y - 2), fill=c); d.line((x + 2, y, x + 3, y - 2), fill=c)


def pot(d, x, g, c="#b9563c", r=4):
    d.ellipse((x - r, g - 2 * r + 1, x + r, g), fill=c, outline=INK)
    d.rectangle((x - r + 2, g - 2 * r - 1, x + r - 2, g - 2 * r + 1), fill=art.light(c), outline=INK)
    d.line((x - r + 2, g - r, x + r - 2, g - r), fill="#fff0cf")


def hen(d, x, g, c="#f4ead8"):
    d.rectangle((x + 2, g - 4, x + 2, g), fill=INK); d.rectangle((x + 5, g - 4, x + 5, g), fill=INK)
    d.ellipse((x, g - 8, x + 8, g - 2), fill=c, outline=INK)
    d.rectangle((x + 6, g - 11, x + 9, g - 7), fill=c, outline=INK)
    d.point([(x + 7, g - 12), (x + 8, g - 12)], fill="#dc3c3d"); d.point((x + 10, g - 9), fill=ORANGE); d.point((x - 1, g - 7), fill=INK)


def goat(d, x, g, c="#e9dfcf"):
    for q in (2, 5, 12, 15): d.line((x + q, g - 6, x + q, g), fill=INK)
    d.rectangle((x, g - 13, x + 16, g - 5), fill=c, outline=INK)
    d.rectangle((x + 14, g - 19, x + 20, g - 12), fill=c, outline=INK)
    d.line((x + 15, g - 21, x + 13, g - 23), fill=INK); d.line((x + 18, g - 21, x + 17, g - 23), fill=INK)
    d.point((x + 18, g - 17), fill=INK); d.line((x + 18, g - 11, x + 18, g - 10), fill="#8a5b3c"); d.line((x - 1, g - 13, x - 2, g - 15), fill=INK)
    d.rectangle((x + 4, g - 12, x + 8, g - 9), fill="#a3744f")


def board(d, x, g, lines, w=18, h=15):
    """A notice on two posts."""
    for q in (x + 2, x + w - 3): d.rectangle((q, g - 12, q + 1, g), fill="#7d5238", outline=INK)
    art.bx(d, x, g - 12 - h, x + w, g - 11, "#fffaf0")
    d.line((x + 1, g - 10 - h, x + w - 1, g - 10 - h), fill=TEAL); d.line((x + 1, g - 11 - h, x + w - 1, g - 11 - h), fill=TEAL)
    for i, (c, n) in enumerate(lines): d.line((x + 3, g - 7 - h + i * 3, x + 3 + n, g - 7 - h + i * 3), fill=c)


def washing(d, x0, x1, y, clothes):
    d.line([(x0, y), ((x0 + x1) // 2, y + 2), (x1, y)], fill=INK)
    x = x0 + 4
    for c, w, h in clothes:
        d.rectangle((x, y + 2, x + w, y + 2 + h), fill=c, outline=INK); d.line((x + 1, y + 3, x + 1, y + 1 + h), fill=art.light(c))
        d.point([(x + 1, y + 1), (x + w - 1, y + 1)], fill="#fff0cf"); x += w + 3


def bicycle(d, x, g):
    for q in (x, x + 14): d.ellipse((q, g - 9, q + 9, g), outline=INK); d.point((q + 4, g - 5), fill="#a9a7a0"); d.point((q + 5, g - 4), fill="#a9a7a0")
    d.line([(x + 4, g - 5), (x + 8, g - 12), (x + 17, g - 12), (x + 11, g - 5), (x + 4, g - 5)], fill="#dc3c3d")
    d.line([(x + 11, g - 5), (x + 8, g - 14)], fill="#dc3c3d"); d.line([(x + 18, g - 5), (x + 16, g - 15), (x + 19, g - 16)], fill=INK); d.line((x + 6, g - 15, x + 10, g - 15), fill=INK)


def poster(d, x, y, w=10, h=13, c="#0b4b66"):
    d.rectangle((x, y, x + w, y + h), fill="#fffaf0", outline=INK); d.rectangle((x + 1, y + 1, x + w - 1, y + 3), fill=c)
    d.line([(x + 2, y + 7), (x + 4, y + 9), (x + 8, y + 5)], fill=ORANGE); d.line((x + 2, y + h - 2, x + w - 2, y + h - 2), fill="#8a8f94")


def sack(d, x, g, c="#d9c39a"):
    d.ellipse((x, g - 13, x + 11, g), fill=c, outline=INK); d.rectangle((x + 3, g - 16, x + 8, g - 12), fill=c, outline=INK); d.line((x + 3, g - 12, x + 8, g - 12), fill="#8a5b3c")
    d.line((x + 3, g - 6, x + 8, g - 6), fill=art.dark(c, .2))


def crate(d, x, y, w=14, h=9):
    art.bx(d, x, y, x + w, y + h, "#c99c5e"); d.line((x + 1, y + h // 2, x + w - 1, y + h // 2), fill="#8a5b3c")
    for q in (x + 3, x + w - 3): d.line((q, y + 1, q, y + h - 1), fill="#a3744f")


def phone(d, x, y, on=True):
    d.rectangle((x, y, x + 4, y + 7), fill=INK); d.rectangle((x + 1, y + 1, x + 3, y + 5), fill="#7dffb0" if on else "#9dc8f7")


def verge(d, w, rnd, path, rows, colours, n):
    """Tufts, flowers and pebbles beside the path, and wear along it."""
    for _ in range(n):
        x, y = rnd.randrange(3, w - 3), rnd.choice(rows)
        if rnd.random() < .5: tuft(d, x, y)
        else: flower(d, x, y - 2, rnd.choice(colours))
    for y in (156, 167):
        x = rnd.randrange(8)
        while x < w: q = rnd.randrange(6, 20); d.line((x, y + rnd.randrange(2), x + q, y + rnd.randrange(2)), fill=art.dark(path, .1)); x += q + rnd.randrange(5, 14)
    for _ in range(n // 2):
        x, y = rnd.randrange(w), rnd.randrange(152, 170); d.rectangle((x, y, x + 1, y), fill=art.light(path, .45)); d.line((x, y + 1, x + 2, y + 1), fill=art.dark(path, .25))


def hamlet(d, spots, pines):
    for x, y in spots:
        d.rectangle((x, y - 5, x + 8, y), fill="#d8c3a0"); d.polygon([(x - 2, y - 5), (x + 4, y - 9), (x + 10, y - 5)], fill="#a98a6a"); d.rectangle((x + 3, y - 3, x + 4, y), fill="#7a6a62")
    for x, y in pines: d.ellipse((x - 4, y - 8, x + 4, y), fill="#6ba57e"); d.line((x, y, x, y + 2), fill="#6b7a5c")


# ── The scenes ───────────────────────────────────────────────────────────

def village(im, night, day):
    rnd = random.Random(21)
    hillside = far(day, lambda d: (
        [d.line((x, 118 + (x - 300) // 9, x + 16, 128), fill="#6da87a") for x in range(300, 372, 6)],
        [d.line((x, 116, x + 14, 128), fill="#6da87a") for x in range(596, 640, 6)],
        hamlet(d, ((214, 97), (226, 101), (452, 98), (500, 96), (142, 104)), ((150, 100), (224, 92), (314, 104), (356, 100), (446, 100), (466, 95), (512, 98), (600, 102)))),
        ("#9fcbb4", "#7db68a"))
    near = Image.new("RGBA", im.size); d = ImageDraw.Draw(near)
    verge(d, 640, rnd, "#d9ae74", (146, 147, 177, 178, 179), ("#ffffff", "#ffd166", "#e86f9a", "#b58be0"), 70)
    # In front of the houses.
    for x, c in ((41, "#ffd166"), (47, "#e86f9a"), (99, "#ffffff"), (104, "#ffd166"), (243, "#e86f9a"), (249, "#ffd166"), (299, "#ffffff"), (437, "#b58be0"), (585, "#ffd166"), (590, "#e86f9a")): flower(d, x, 139, c); tuft(d, x + 2, 142)
    for x, c, r in ((93, "#b9563c", 4), (201, "#8a5b3c", 4), (293, "#b9563c", 3), (433, "#b9563c", 4), (580, "#8a5b3c", 4)): pot(d, x, 142, c, r)
    washing(d, 109, 157, 114, (("#e86f9a", 7, 9), ("#fff6e4", 9, 7), ("#3b8fd0", 6, 10), ("#ffd166", 7, 8)))
    washing(d, 307, 366, 116, (("#7a4fa3", 8, 9), ("#f47738", 6, 8), ("#fff6e4", 10, 7), ("#2f7f6b", 7, 10)))
    bicycle(d, 373, 141)
    for x, y in ((388, 112), (539, 112)): poster(d, x, y, 9)
    # A solar panel on the tin roof, and baskets and a stool by the doors.
    for x in (176, 190): d.polygon([(x, 91), (x + 11, 91), (x + 12, 97), (x, 97)], fill="#2f5a94", outline=INK); d.line((x + 6, 91, x + 6, 97), fill="#9dc8f7"); d.line((x + 1, 94, x + 11, 94), fill="#9dc8f7")
    crate(d, 78 + 2, 134, 11, 8); crate(d, 412 + 9, 133, 10, 8)
    hen(d, 206, 147); hen(d, 219, 150, "#b9763f"); hen(d, 336, 147, "#b9763f"); hen(d, 566, 148)
    goat(d, 596, 146)
    board(d, 434, 146, (("#505a5f", 11), ("#505a5f", 8), (ORANGE, 10)))
    # A string of campaign flags between the last two houses.
    for i in range(7):
        x = 447 + i * 10; y = 88 + [0, 2, 3, 4, 3, 2, 0][i]
        d.line((x, y, x + 10, 88 + [2, 3, 4, 3, 2, 0, 0][i]), fill=INK); d.polygon([(x + 2, y + 1), (x + 7, y + 1), (x + 4, y + 6)], fill=(ORANGE, TEAL, "#ffd166")[i % 3])
    for layer in (hillside, near):
        if night:
            a = layer.getchannel("A"); layer = Image.blend(layer.convert("RGB"), Image.new("RGB", im.size, "#1b2a5c"), .58).convert("RGBA"); layer.putalpha(a)
        im.alpha_composite(layer)
    d = ImageDraw.Draw(im, "RGBA")
    if night:
        for x, y in ((226, 122), (320, 130), (354, 121), (452, 112), (505, 128), (604, 124), (146, 133), (20, 152)): glow(im, [("ellipse", (x - 2, y - 2, x + 2, y + 2), (255, 230, 120, 60))]); d.point((x, y), fill="#fff3a8")
        for x in (229, 484):  # lanterns on posts, by the path
            d.line((x, 126, x, 146), fill=INK, width=2); glow(im, [("ellipse", (x - 14, 109, x + 14, 137), (255, 200, 90, 40)), ("ellipse", (x - 8, 115, x + 8, 131), (255, 200, 90, 60))]); d.rectangle((x - 2, 119, x + 3, 126), fill="#ffd777", outline=INK)
        d.line((560, 22, 574, 16), fill="#8d95d6"); d.point((575, 15), fill="#ffffff")
    else:
        for x, y in ((70, 40), (80, 36), (90, 41), (220, 24), (229, 28), (400, 32), (520, 40), (530, 36)): bird(d, x, y)
        glow(im, [("ellipse", (274 - r, 26 - r, 274 + r, 26 + r), (255, 240, 179, 45)) for r in (16, 21)])
        for x, y in ((140, 128), (505, 124)): d.point([(x, y), (x + 2, y), (x, y + 1), (x + 2, y + 1)], fill="#f47738"); d.point((x + 1, y), fill=INK)
    return im


def doorstep(im):
    rnd = random.Random(8); d = ImageDraw.Draw(im)
    im.alpha_composite(far(im, lambda q: (hamlet(q, ((62, 112), (76, 116), (302, 112)), ((56, 112), (70, 108), (298, 108), (314, 110))), [q.line((x, 120, x - 8, 133), fill="#6da87a") for x in range(56, 100, 6)]), ("#9fcbb4", "#7db68a")))
    verge(d, 320, rnd, "#d9ae74", (151, 153, 179), ("#ffffff", "#ffd166", "#e86f9a", "#b58be0"), 26)
    for x, y in ((70, 34), (79, 30), (52, 46), (300, 22)): bird(d, x, y)
    # The roof's ridge, the beam's ends, and food drying under it.
    d.rectangle((102, 18, 282, 21), fill="#a97f35", outline=INK)
    for x in range(106, 280, 9): d.line((x, 19, x + 3, 20), fill="#ecd183")
    for x in range(98, 292, 16): d.rectangle((x, 69, x + 3, 72), fill="#6e3d2a", outline=INK)
    for x, c in ((150, "#dc3c3d"), (155, "#dc3c3d"), (160, "#dc3c3d"), (228, "#ffd166"), (233, "#ffd166"), (238, "#ffd166")): d.line((x, 70, x, 74), fill=INK); d.rectangle((x - 1, 74, x + 1, 81), fill=c, outline=INK)
    # Flower boxes, a painted frame, bricks where the plaster is worn.
    for a in (112, 244):
        for i in range(9): d.ellipse((a + i * 4 - 1, 113, a + i * 4 + 2, 116), fill="#4d9155")
        for i, c in enumerate(("#e86f9a", "#ffd166", "#ffffff", "#e86f9a", "#ffd166")): d.rectangle((a + 2 + i * 7, 112, a + 3 + i * 7, 113), fill=c)
        art.bx(d, a - 2, 117, a + 34, 121, "#8a5b3c")
    for y in range(82, 150, 6): d.point([(176, y), (177, y + 1), (176, y + 2)], fill="#ffd166")
    for x, y in ((98, 78), (268, 124), (226, 98)):
        for r in range(3): d.rectangle((x + r % 2 * 3, y + r * 3, x + 6 + r % 2 * 3, y + 1 + r * 3), fill="#b4643f")
    # Inside: a shelf with a lamp.
    d.rectangle((181, 104, 196, 105), fill="#6e4a3a"); d.rectangle((184, 97, 187, 103), fill="#b9763f"); d.rectangle((190, 96, 193, 103), fill="#7a5a50"); d.point([(185, 95), (186, 95), (185, 94)], fill="#ffd166")
    # By the wall: a bench, a broom, water pots, sandals and a mat.
    art.bx(d, 124, 139, 160, 142, "#a3744f"); art.bx(d, 127, 142, 130, 152, "#8a5b3c", False); art.bx(d, 154, 142, 157, 152, "#8a5b3c", False)
    d.rectangle((134, 133, 141, 138), fill="#3b8fd0", outline=INK); d.arc((140, 134, 144, 138), 270, 90, fill=INK)
    d.line((262, 108, 258, 142), fill="#8a5b3c", width=2); d.polygon([(255, 141), (261, 141), (263, 152), (252, 152)], fill="#d8b25c", outline=INK)
    pot(d, 234, 152, "#b9563c", 6); pot(d, 247, 152, "#8a5b3c", 5)
    d.rectangle((174, 157, 214, 161), fill="#7a4fa3", outline=INK)
    for x in range(177, 213, 5): d.line((x, 158, x + 2, 160), fill="#ffd166")
    for x in (222, 228): d.rectangle((x, 156, x + 3, 159), fill="#f47738", outline=INK)
    hen(d, 66, 154); hen(d, 78, 156, "#b9763f")
    # Fence behind the tree's side of the yard.
    art.fence(d, 46, 88, 146); d.point([(50, 128), (52, 128), (50, 129), (52, 129)], fill="#f47738")
    return im


def market(im):
    rnd = random.Random(4); d = ImageDraw.Draw(im)
    for x, y in ((100, 40), (110, 36), (120, 41), (290, 18)): bird(d, x, y)
    # Roofs: a water tank, aerials, washing.
    art.bx(d, 124, 50, 138, 59, "#3e6478"); d.line((126, 53, 136, 53), fill="#9dc8f7")
    for x in (30, 252): d.line((x, 54, x, 66), fill=INK); d.line((x - 4, 56, x + 4, 56), fill=INK); d.line((x - 3, 59, x + 3, 59), fill=INK)
    # Goods that hang under each awning, away from the walkers' heads.
    for x0, kinds in ((10, "bsb"), (116, "gsg")):
        for i, k in enumerate(kinds):
            x = x0 + 17 + i * 23; d.line((x, 100, x, 103), fill=INK)
            if k == "b":
                for j in range(4): d.line((x - 3 + j * 2, 103, x - 4 + j * 2, 109), fill="#f0b83f", width=2)
            elif k == "s": d.ellipse((x - 4, 103, x + 4, 110), fill="#d3ad72", outline=INK); d.line((x - 3, 106, x + 3, 106), fill="#8a5b3c")
            else: d.ellipse((x - 3, 103, x + 3, 112), fill="#7a4fa3", outline=INK); d.point((x - 1, 106), fill="#b58be0")
    # Price cards on the crates, and cloth along the counters.
    for x0, c in ((10, "#dc3c3d"), (116, "#16809c"), (222, "#f0b83f")):
        for k in range(4): d.rectangle((x0 + 9 + k * 21, 126, x0 + 15 + k * 21, 129), fill="#fffaf0"); d.line((x0 + 10 + k * 21, 128, x0 + 13 + k * 21, 128), fill="#505a5f")
        for i in range(0, 86, 8): d.polygon([(x0 + i, 133), (x0 + i + 7, 133), (x0 + i + 3, 137)], fill=c)
        d.line((x0 + 2, 148, x0 + 88, 148), fill="#b98d57"); d.line((x0 + 4, 149, x0 + 88, 149), fill="#c69a62")
    # The paper sheet, on the middle stall.
    d.rectangle((170, 106, 186, 124), fill="#8a5b3c", outline=INK); d.rectangle((172, 109, 184, 122), fill="#fffaf0"); d.rectangle((175, 105, 181, 108), fill="#a9a7a0", outline=INK)
    for i in range(4): d.line((174, 112 + i * 3, 181 - i % 2 * 2, 112 + i * 3), fill="#505a5f"); d.point((183, 112 + i * 3), fill="#00a35a")
    # The charging stall: its sign, a power strip and phones, not fruit.
    d.rectangle((227, 101, 303, 125), fill="#dccfb4"); d.line((227, 125, 303, 125), fill=INK)
    d.rectangle((233, 102, 298, 111), fill=TEAL, outline=INK); d.polygon([(239, 103), (236, 107), (238, 107), (237, 110), (241, 106), (239, 106)], fill="#ffd166"); art.txt(d, 246, 104, "CHARGE HERE", "#ffffff")
    d.rectangle((222, 124, 308, 131), fill="#a3744f"); d.line((221, 124, 309, 124), fill=INK); d.line((222, 125, 308, 125), fill="#c98f58")
    for i in range(6): x = 232 + i * 12; phone(d, x, 116, i % 3 != 1); d.line((x + 2, 114, x + 2, 116), fill=INK)
    d.line((230, 114, 300, 114), fill=INK)
    # Between the stalls: crates, sacks, a bench for a rest, pigeons.
    crate(d, 99, 138, 13, 10); crate(d, 100, 128, 11, 9); sack(d, 205, 148); sack(d, 211, 151, "#c9b48a")
    art.bx(d, 312, 120, 320, 148, "#3b8fd0")
    for _ in range(40):
        x, y = rnd.randrange(316), rnd.randrange(151, 179); d.line((x, y, x + rnd.randrange(2, 5), y), fill=art.dark("#d9ae74", .1))
    for x, y in ((46, 172), (55, 175), (196, 173)): d.ellipse((x, y - 3, x + 6, y), fill="#8a94a6", outline=INK); d.rectangle((x + 5, y - 5, x + 7, y - 3), fill="#8a94a6", outline=INK); d.point((x + 8, y - 4), fill=ORANGE)
    for x, y in ((130, 170), (240, 174), (20, 162), (286, 160)): d.rectangle((x, y, x + 1, y), fill="#8fbf4d")
    return im


def hills(im):
    rnd = random.Random(31)
    im.alpha_composite(far(im, lambda q: [(q.polygon([(p, 130 - h), (p - 10, 130 - h + 12), (p - 5, 130 - h + 9), (p - 2, 130 - h + 15), (p + 2, 130 - h + 10), (p + 6, 130 - h + 14), (p + 10, 130 - h + 12)], fill="#eef4f7"),
        q.line([(p - h * .3, 130 - h * .6), (p - h * .18, 130 - h * .5), (p - h * .34, 130 - h * .35)], fill="#7e99af"), q.line([(p + h * .3, 130 - h * .55), (p + h * .42, 130 - h * .4)], fill="#66809a"))
        for p, h in ((70, 62), (180, 82), (330, 58), (470, 88), (600, 64))], ("#8fa9bd", "#7690a8")))
    def slopes(q):
        for x in range(4, 640, 17):
            y = 118 + (x * 7) % 9; q.polygon([(x, y - 10), (x - 4, y), (x + 4, y)], fill="#4f8a63"); q.polygon([(x, y - 7), (x - 3, y - 1), (x + 3, y - 1)], fill="#5f9c70")
        for x in range(200, 262, 5): q.line((x, 122 + (x - 200) // 12, x + 20, 122 + (x - 200) // 12), fill="#8dbb7f")
        for i in range(4): q.line([(552, 118 + i * 4), (580, 116 + i * 4), (604, 119 + i * 4)], fill="#8dbb7f")
        hamlet(q, ((214, 113), (352, 112), (560, 113)), ())
    im.alpha_composite(far(im, slopes, ("#7fae92", "#699d72", "#98c3a2", "#84b583")))
    d = ImageDraw.Draw(im)
    verge(d, 640, rnd, "#c99c6a", (145, 146, 178, 179), ("#ffffff", "#b58be0", "#ffd166"), 60)
    for x, y in ((120, 40), (300, 24), (312, 28), (440, 30), (452, 26), (580, 44)): bird(d, x, y, "#3f4f63")
    # The mast's notice, its hut, and stays.
    board(d, 286, 146, (("#b91900", 9), ("#505a5f", 11), ("#505a5f", 7)))
    d.line((270, 66, 246, 142), fill="#5e6b78"); d.line((270, 66, 296, 118), fill="#5e6b78"); d.rectangle((244, 141, 247, 144), fill="#a9a7a0", outline=INK)
    art.bx(d, 252, 130, 262, 143, "#a9b8c4"); d.line((254, 134, 260, 134), fill="#5e6b78"); d.line((254, 136, 260, 136), fill="#5e6b78")
    # Dry stone walls, firewood, a water drum, animals.
    for x0, x1 in ((186, 236), (334, 368), (530, 592)):
        for r in range(3):
            for x in range(x0 + r % 2 * 3, x1, 7): d.rectangle((x, 134 + r * 4, x + 6, 138 + r * 4), fill=("#a9a7a0", "#98978f", "#bab8b0")[(x + r) % 3], outline="#5e5c66")
    for r in range(3):
        for k in range(4 - r): d.ellipse((60 + k * 6 + r * 3, 137 - r * 5, 66 + k * 6 + r * 3, 143 - r * 5), fill="#b9763f", outline=INK); d.point((63 + k * 6 + r * 3, 140 - r * 5), fill="#ecc08c")
    art.bx(d, 139, 128, 149, 142, "#3b8fd0"); d.line((140, 132, 148, 132), fill=INK); d.line((140, 137, 148, 137), fill=INK)
    goat(d, 206, 146); goat(d, 560, 146, "#8a6a52"); goat(d, 586, 145)
    hen(d, 400, 146); pot(d, 478, 142); pot(d, 131, 142, "#8a5b3c", 3)
    for x, c in ((89, "#ffd166"), (426, "#e86f9a"), (431, "#ffffff"), (467, "#ffd166")): flower(d, x, 139, c); tuft(d, x + 2, 142)
    washing(d, 385, 418, 113, (("#e86f9a", 6, 8), ("#fff6e4", 8, 6), ("#3b8fd0", 6, 9)))
    return im


def office(im):
    d = ImageDraw.Draw(im)
    # Curtains, a pennant string, notes round the map.
    for x0, s in ((14, 1), (86, -1)): d.polygon([(x0, 24), (x0 + 13 * s, 24), (x0 + 6 * s, 56), (x0 + 9 * s, 88), (x0, 88)], fill="#e98a5b", outline=INK); d.line((x0 + 5 * s, 27, x0 + 3 * s, 86), fill="#c4531c")
    d.line((10, 23, 90, 23), fill=INK, width=2)
    for x, y, c in ((184, 58, "#ffd166"), (192, 64, "#9fe0b4"), (184, 69, "#f9b1c5")): d.rectangle((x, y, x + 6, y + 6), fill=c); d.line((x + 1, y + 2, x + 4, y + 2), fill="#505a5f"); d.point((x + 3, y), fill="#dc3c3d")
    d.line([(136, 52), (160, 55), (182, 50)], fill="#dc3c3d")
    # A calendar under the clock, a certificate, a light, a switch.
    d.rectangle((90, 48, 106, 66), fill="#fffaf0", outline=INK); d.rectangle((91, 49, 105, 53), fill="#dc3c3d")
    for r in range(3):
        for c in range(4): d.point((93 + c * 3, 56 + r * 3), fill="#505a5f")
    d.rectangle((99, 58, 101, 60), outline=ORANGE)
    d.rectangle((214, 28, 227, 40), fill="#f0b83f", outline=INK); d.rectangle((216, 30, 225, 38), fill="#fffaf0"); d.line((218, 33, 223, 33), fill="#505a5f"); d.point((221, 36), fill="#dc3c3d")
    d.line((160, 0, 160, 5), fill=INK); d.polygon([(154, 5), (166, 5), (171, 12), (149, 12)], fill=TEAL, outline=INK); d.line((152, 13, 168, 13), fill="#fff0b3")
    d.rectangle((108, 100, 111, 105), fill="#fffaf0", outline=INK)
    # The desk: a lamp, a plant, papers, a rug under it all.
    d.line([(290, 103), (296, 94), (290, 88)], fill=INK, width=2); d.polygon([(284, 85), (293, 82), (295, 90), (286, 92)], fill="#ffd166", outline=INK)
    d.rectangle((268, 107, 274, 111), fill="#b9563c", outline=INK); d.ellipse((266, 99, 276, 107), fill="#4d9155", outline=INK)
    d.line((199, 101, 200, 98), fill="#ffffff"); d.line((202, 101, 201, 97), fill="#ffffff"); d.rectangle((206, 109, 214, 111), fill="#fffaf0", outline=INK)
    d.rectangle((264, 73, 268, 77), fill="#ffd166"); d.rectangle((258, 74, 262, 78), fill="#9fe0b4")
    for x, y in ((204, 132), (204, 141)): crate(d, x, y, 16, 8)
    art.bx(d, 238, 137, 250, 150, "#7d95a3"); d.rectangle((240, 133, 248, 137), fill="#fffaf0", outline=INK)
    d.polygon([(66, 160), (186, 160), (200, 174), (52, 174)], fill="#a8465a", outline=INK); d.polygon([(72, 162), (181, 162), (191, 172), (61, 172)], outline="#ffd166")
    for x in range(80, 180, 12): d.polygon([(x, 167), (x + 4, 165), (x + 8, 167), (x + 4, 169)], fill="#ffd166")
    # A filing cabinet and a water bottle on the left.
    art.bx(d, 44, 108, 66, 148, "#7d95a3")
    for y in (112, 124, 136): d.rectangle((47, y, 63, y + 9), outline="#4a6070"); d.line((53, y + 4, 57, y + 4), fill="#e6edf1")
    d.rectangle((48, 98, 53, 107), fill="#9dc8f7", outline=INK); d.rectangle((49, 95, 52, 97), fill="#3b8fd0"); d.rectangle((56, 103, 64, 107), fill="#f0b83f", outline=INK); d.rectangle((57, 100, 63, 103), fill="#a32f56", outline=INK)
    return im


def store(im):
    d = ImageDraw.Draw(im)
    # A light, a fan, labels on the shelves, a count sheet.
    for x in (52, 256): d.rectangle((x, 0, x + 30, 3), fill="#fffbe0", outline=INK)
    d.ellipse((22, 12, 42, 32), fill="#f4f7fa", outline=INK); d.line((32, 14, 32, 30), fill="#7d95a3"); d.line((24, 22, 40, 22), fill="#7d95a3"); d.ellipse((30, 20, 34, 24), fill=INK); d.line((32, 32, 32, 38), fill=INK)
    for r in range(3):
        for k in range(4): x = 25 + k * 23; d.rectangle((x, 75 + r * 33, x + 10, 77 + r * 33), fill="#fffaf0"); d.line((x + 2, 76 + r * 33, x + 7, 76 + r * 33), fill="#505a5f")
    d.rectangle((94, 57, 100, 74), fill="#f0b83f", outline=INK); d.rectangle((102, 61, 108, 74), fill="#3b8fd0", outline=INK); d.line((96, 60, 98, 60), fill=INK)
    # The wall: a first aid box, a thermometer, a poster, a notice.
    d.rectangle((60, 22, 76, 34), fill="#f4f7fa", outline=INK); d.rectangle((67, 24, 69, 32), fill="#dc3c3d"); d.rectangle((64, 27, 72, 29), fill="#dc3c3d")
    d.rectangle((223, 56, 227, 78), fill="#f4f7fa", outline=INK); d.line((225, 66, 225, 76), fill="#dc3c3d")
    poster(d, 246, 20, 14, 20); poster(d, 266, 22, 12, 16, "#00a35a")
    d.rectangle((122, 50, 131, 64), fill="#fffaf0", outline=INK); [d.line((124, 54 + i * 3, 129, 54 + i * 3), fill="#505a5f") for i in range(3)]
    # The desk: scanner, pen pot, forms, a cloth front; the fridge's magnets.
    d.rectangle((202, 107, 214, 111), fill="#fffaf0", outline=INK); d.line((204, 109, 211, 109), fill="#505a5f"); d.rectangle((136, 103, 141, 111), fill=ORANGE, outline=INK); d.line((137, 99, 138, 102), fill=INK); d.line((140, 98, 140, 102), fill="#3b8fd0")
    d.rectangle((158, 126, 192, 142), fill="#fffaf0", outline=INK); d.line([(166, 133), (171, 138), (182, 129)], fill=ORANGE, width=2)
    for x, y, c in ((288, 60, "#ffd166"), (292, 66, "#dc3c3d"), (244, 60, "#00a35a")): d.rectangle((x, y, x + 3, y + 3), fill=c)
    for y in range(136, 146, 3): d.line((240, y, 292, y), fill="#c3ced6")
    # The floor: a yellow line, a trolley with boxes, an extinguisher.
    for x in range(0, 320, 16): d.polygon([(x, 152), (x + 9, 152), (x + 6, 155), (x - 3, 155)], fill="#f0c94a")
    d.line((304, 98, 304, 146), fill=INK, width=2); art.bx(d, 305, 122, 319, 145, "#c99c5e"); art.bx(d, 305, 106, 318, 121, "#d3ad72"); d.ellipse((303, 145, 309, 151), fill="#505a5f", outline=INK); d.line([(309, 113), (311, 115), (315, 111)], fill=TEAL); d.line([(309, 133), (311, 135), (315, 131)], fill=TEAL)
    d.rectangle((221, 128, 228, 146), fill="#dc3c3d", outline=INK); d.rectangle((223, 124, 226, 128), fill=INK); d.rectangle((223, 134, 226, 138), fill="#fffaf0")
    art.bx(d, 0, 120, 10, 146, "#7a8f6b"); d.line((1, 126, 9, 126), fill=INK)
    # The stock story: this team received 100 packs and gave out 110, with none back.
    d.rectangle((167, 56, 208, 82), fill="#fffaf0")
    d.rectangle((168, 57, 202, 61), fill="#257de0"); d.rectangle((168, 66, 206, 70), fill="#00a35a"); art.txt(d, 168, 75, "0", "#505a5f")
    return im


def control(im):
    d = ImageDraw.Draw(im, "RGBA")
    glow(im, [("polygon", [(x - 13, 4), (x + 13, 4), (x + 30, 60), (x - 30, 60)], (255, 243, 201, 16)) for x in (43, 283)])
    # Clocks over the side screens, notes and cables under them.
    for x, a, b in ((16, 3, -3), (40, -3, -2), (278, 2, 3), (300, 0, -4)): d.ellipse((x - 7, 14, x + 7, 28), fill="#dff1f7", outline=INK); d.line((x, 21, x + a, 21 + b), fill=INK); d.line((x, 21, x, 17), fill=INK)
    d.rectangle((6, 76, 52, 100), fill="#e6edf1", outline=INK)
    for i, c in enumerate(("#ffd166", "#9fe0b4", "#f9b1c5", "#9dc8f7", "#ffd166", "#9fe0b4")): x, y = 10 + i % 3 * 14, 79 + i // 3 * 10; d.rectangle((x, y, x + 8, y + 7), fill=c); d.line((x + 2, y + 2, x + 6, y + 2), fill="#505a5f"); d.line((x + 2, y + 4, x + 5, y + 4), fill="#505a5f")
    # A rack of small lights.
    art.bx(d, 264, 78, 286, 140, "#1d2233", False)
    for r in range(7):
        y = 81 + r * 8; d.rectangle((266, y, 284, y + 5), fill="#2f3a52"); d.line((268, y + 2, 275, y + 2), fill="#5e6b88")
        for i, c in enumerate(("#7dffb0", "#ffd166" if r % 3 == 1 else "#7dffb0")): d.rectangle((279 + i * 3, y + 2, 280 + i * 3, y + 3), fill=c)
    # The week's flags as Samuel meets them: the one Meera read, which stays open, and the rest closed.
    d.rectangle((74, 32, 160, 52), fill="#eeeeee")
    for x, w, n, v, c in ((74, 20, "OPEN", "1", "#dc3c3d"), (97, 35, "REPORTED", "1", "#e2a300"), (135, 25, "CLOSED", "", "#00a35a")):
        d.rectangle((x, 32, x + w, 52), fill="#ffffff"); d.rectangle((x, 32, x + w, 33), fill=c); art.txt(d, x + 2, 36, n, "#505a5f"); art.txt(d, x + 3, 43, v, INK)
    d.line([(138, 46), (140, 48), (144, 43)], fill="#00703c")  # how many depends on the player
    # The big screen: a trend, a legend, a frame light.
    d.line([(82, 84), (92, 78), (102, 80), (112, 70), (122, 64), (132, 72), (142, 77), (152, 82)], fill="#0b4b66")
    for i, c in enumerate(("#257de0", "#6aabf1", "#cce3fd")): d.rectangle((222, 82 + i * 5, 225, 84 + i * 5), fill=c); d.line((228, 83 + i * 5, 239 - i * 3, 83 + i * 5), fill="#8a8f94")
    d.line((68, 104, 252, 104), fill="#3f93ae")
    # A long desk with laptops, cups and headsets, behind everyone.
    art.bx(d, 62, 122, 256, 127, "#5b6b8c"); d.rectangle((66, 127, 252, 143), fill="#39486a", outline=INK)
    for x in range(98, 250, 38): d.line((x, 128, x, 142), fill="#2b3856")
    d.line((68, 129, 250, 129), fill="#3f93ae")
    for i, x in enumerate((74, 112, 178, 216)):
        art.bx(d, x, 109, x + 22, 121, "#1d2233", False); d.rectangle((x + 2, 111, x + 20, 119), fill="#dff1f7"); d.rectangle((x + 2, 111, x + 20, 112), fill=TEAL)
        for k in range(4): h = (3, 5, 2, 4, 6)[(i + k) % 5]; d.rectangle((x + 4 + k * 4, 119 - h, x + 6 + k * 4, 119), fill="#257de0" if k != i else ORANGE)
        d.rectangle((x + 25, 117, x + 28, 121), fill=("#f47738", "#9fe0b4", "#ffd166", "#f9b1c5")[i], outline=INK)
    # The floor: a woven path of light, and cables.
    d.line([(275, 141), (275, 146), (256, 146)], fill="#1d2233"); glow(im, [("polygon", [(40, y), (280, y), (280, y + 1), (40, y + 1)], (63, 147, 174, 110)) for y in (152, 173)])
    return im


def detail(name, im, day=None):
    """name's image with its detail. village_night needs the day image."""
    im = im.convert("RGBA")
    if name.startswith("village"):
        return village(im, name == "village_night", (day or im).convert("RGBA").copy()).convert("RGB")
    draw = {"doorstep": doorstep, "market": market, "hills_no_signal": hills, "supervisor_office": office,
            "supply_store": store, "control_room": control}.get(name)
    return (draw(im) if draw else im).convert("RGB")
