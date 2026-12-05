"""Art requests from spec §15.4: vine anchor, parallax layers + moon, hornbill warning arrow,
UI 9-slices and a pixel font.

    python3 tools/art/gen_extras.py            # writes into assets/pixel/ and assets/pixel/ui/
"""
import math, os, random, subprocess, sys
sys.path.insert(0, os.path.dirname(__file__))
from pixel_kit import K, Mat, Spr, ellipse_pts, capsule_pts, save_png

ROOT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "pixel")
UI = os.path.join(ROOT, "ui")
os.makedirs(UI, exist_ok=True)

LEAF = Mat("#08160f", "#16301c", "#21452a", "#33633a", "#8ae8a8")
LEAF2 = Mat("#08160f", "#123326", "#1b4a36", "#2b6c4d", "#7cf0c0")
STEM = Mat("#08160f", "#123326", "#1b4a36", "#2b6c4d", "#7cf0c0")


def leaf_pts(base, ang, length, width):
    bx, by = base
    dx, dy = math.cos(ang), math.sin(ang)
    px, py = -dy, dx
    pts = []
    for k in range(9):
        t = k / 8
        w = width * math.sin(math.pi * t) ** 0.8
        pts.append((bx + dx * length * t + px * w, by + dy * length * t + py * w))
    for k in range(7, 0, -1):
        t = k / 8
        w = width * math.sin(math.pi * t) ** 0.8
        pts.append((bx + dx * length * t - px * w, by + dy * length * t - py * w))
    return pts


# ---------------------------------------------------------------- vine anchor
def vine_anchor():
    """28x20 leaf clump. The vine attaches at (14,14) = sprite centre + (0,4)."""
    s = Spr(28, 20)
    cx, cy = 14, 13
    for ang, ln, w, m in [(-160, 12, 3.2, LEAF), (-20, 12, 3.2, LEAF), (-125, 11, 3, LEAF2),
                          (-55, 11, 3, LEAF2), (-90, 10, 3, LEAF), (170, 9, 2.6, LEAF2), (10, 9, 2.6, LEAF2)]:
        s.poly("leaf", m, leaf_pts((cx, cy), math.radians(ang), ln, w))
    s.fuzzy("knot", STEM, cx, cy + 1, 4.2, 3.4, .3, 7, .4)
    col = s.render()
    # leaf veins
    for ang, ln in [(-160, 9), (-20, 9), (-90, 7)]:
        a = math.radians(ang)
        for t in range(3, ln):
            p = (round(cx + math.cos(a) * t), round(cy + math.sin(a) * t))
            if col.get(p) not in (None, K):
                col[p] = "#16301c"
    save_png(col, 28, 20, os.path.join(ROOT, "vine_anchor.png"))


# ---------------------------------------------------------------- parallax layers
# Grey value ramp: the game multiplies these by each zone's palette colour (Backdrop.apply),
# so mid = 0.7 keeps the zone colour readable and rim = white is the full zone colour.
GREY = Mat("#4c4c56", "#7a7a86", "#b2b2be", "#d6d6e0", "#ffffff")
GREY_LEAF = Mat("#55555f", "#80808c", "#a8a8b4", "#cfcfd9", "#f4f4ff")
BW, BH = 240, 640


def velvet_bg(s, mat, outline_col):
    """Velvet pass for the tinted backdrops: outline in a tone that stays dark under the zone tint,
    and column shading (lit left edge, core-shadow on the right third) for the endless trunks."""
    col = s.render(outline=True)
    for p, c in list(col.items()):
        if c == K:
            col[p] = outline_col
    for y in range(BH):
        x = 0
        while x < BW:
            i = s.grid[y][x]
            if i is None or s.parts[i][0] != "trunk":
                x += 1; continue
            x0 = x
            while x < BW and s.grid[y][x] == i:
                x += 1
            w = x - x0
            for k in range(x0, x):
                if col.get((k, y)) in (mat.mid, mat.light, mat.shadow):
                    if k == x0 or (k == x0 + 1 and w > 8):
                        col[(k, y)] = mat.light
                    elif k >= x - max(2, round(w * .35)):
                        col[(k, y)] = mat.shadow if k < x - 1 else mat.dark
    return col


def trunk_moss(s, rng, x, w, n, mat):
    for _ in range(n):
        y = rng.uniform(0, BH); side = rng.choice((0, 1))
        s.fuzzy("moss", mat, x + side * w, y, rng.uniform(3, 5), rng.uniform(2, 3), .3, 6, rng.uniform(0, 6))


def bark_lines(s, col, x0, x1, rng, c="#7a7a86"):
    for _ in range(int((x1 - x0) * 6)):
        x = rng.randint(int(x0) + 1, int(x1) - 2)
        y = rng.randint(0, BH - 1)
        for k in range(rng.randint(3, 9)):
            p = (x, (y + k) % BH)
            if s.grid[p[1]][p[0]] is not None and col.get(p) == GREY.mid:
                col[p] = c


def bg_far():
    rng = random.Random(11)
    s = Spr(BW, BH, wrap_y=True)
    trunks = []
    for _ in range(8):
        x = rng.uniform(-6, BW - 4); w = rng.uniform(5, 11)
        trunks.append((x, w))
        s.rect("trunk", GREY, x, -2, x + w, BH + 2, noband=True)
        trunk_moss(s, rng, x, w, 3, GREY_LEAF)
    for _ in range(16):
        cx, cy = rng.uniform(-10, BW + 10), rng.uniform(0, BH)
        pts_list = [ellipse_pts(cx + rng.uniform(-14, 14), cy + rng.uniform(-6, 6), rng.uniform(9, 15),
                                rng.uniform(6, 9), .18, rng.randint(6, 9), rng.uniform(0, 6)) for _ in range(3)]
        s.polys("canopy", GREY_LEAF, pts_list, noseam=True, band=.5)
    col = velvet_bg(s, GREY, "#3a3a44")
    bark_lines(s, col, 0, BW, rng)
    save_png(col, BW, BH, os.path.join(ROOT, "bg_far.png"))


def bg_mid():
    rng = random.Random(23)
    s = Spr(BW, BH, wrap_y=True)
    xs = [18, 70, 132, 196]
    for x in xs:
        x += rng.uniform(-8, 8); w = rng.uniform(13, 20)
        s.rect("trunk", GREY, x, -2, x + w, BH + 2, noband=True)
        trunk_moss(s, rng, x, w, 2, GREY_LEAF)
        for _ in range(3):
            y = rng.uniform(0, BH); d = rng.choice((-1, 1))
            bx = x + (w if d > 0 else 0)
            tip = (bx + d * rng.uniform(22, 40), y - rng.uniform(6, 16))
            s.capsule("branch", GREY, (bx - d * 2, y), tip, 3.2, 1.6)
            s.polys("tuft", GREY_LEAF, [ellipse_pts(tip[0] + d * k * 6, tip[1] - 3 + abs(k) * 2, 9, 5.5, .25, 7, rng.uniform(0, 6)) for k in (-1, 0, 1)])
    for _ in range(8):
        x, y, ln = rng.uniform(4, BW - 4), rng.uniform(0, BH), rng.uniform(40, 100)
        pts = [(x + 1.2 * math.sin(k * .35) - .8, y + k) for k in range(int(ln))]
        s.polys("vine", GREY_LEAF, [[(px, py) for px, py in pts] + [(px + 2.6, py) for px, py in reversed(pts)]],
                noband=True, norim=True)
        for k in range(10, int(ln), 14):
            s.poly("vleaf", GREY_LEAF, leaf_pts((x, y + k), math.radians(rng.choice((40, 140))), 8, 2.8))
    col = velvet_bg(s, GREY, "#1c1c22")
    bark_lines(s, col, 0, BW, rng)
    save_png(col, BW, BH, os.path.join(ROOT, "bg_mid.png"))


def bg_near():
    """Foreground fronds only along the screen edges (x < 44 and x > 196): the play gap stays clear."""
    rng = random.Random(37)
    s = Spr(BW, BH, wrap_y=True)
    veins = []
    for i in range(7):
        left = i % 2 == 0
        by = (i * BH / 7 + rng.uniform(-20, 20)) % BH
        base = (-4 if left else BW + 4, by)
        for _ in range(5):
            a = math.radians(rng.uniform(-55, 35))
            ang = a if left else math.pi - a
            ln = rng.uniform(26, 42)
            s.poly("frond", GREY_LEAF, leaf_pts(base, ang, ln, rng.uniform(4, 7)))
            veins.append((base, ang, ln))
    col = s.render()
    for (bx, by), ang, ln in veins:             # midrib in the shadow tone
        for t in range(4, int(ln) - 3):
            p = (round(bx + math.cos(ang) * t), round(by + math.sin(ang) * t) % BH)
            if col.get(p) not in (None, K):
                col[p] = GREY_LEAF.shadow
    save_png(col, BW, BH, os.path.join(ROOT, "bg_near.png"))


# ---------------------------------------------------------------- moon
def moon():
    W = 56
    s = Spr(W, W)
    c = W / 2
    MOON = Mat("#6c7398", "#9aa3c8", "#d8def2", "#eef2ff", "#ffffff")
    s.ellipse("moon", MOON, c, c, 17, 17)
    col = s.render(band=1)
    for (x, y), v in list(col.items()):         # diagonal terminator: lit top-left, core shadow bottom-right
        if v in (MOON.mid, MOON.light):
            d = (x + .5 - c + y + .5 - c) / math.sqrt(2)
            col[(x, y)] = MOON.shadow if d > 7 else MOON.light if d < -8 else MOON.mid
        elif v == MOON.shadow and (x + .5 - c + y + .5 - c) > 18:
            col[(x, y)] = MOON.dark
    rng = random.Random(5)
    for cx, cy, r in [(c - 6, c - 4, 4), (c + 7, c + 5, 3), (c + 2, c - 9, 2), (c - 8, c + 8, 2.5), (c + 9, c - 3, 1.5)]:
        for y in range(W):
            for x in range(W):
                d = math.hypot(x + .5 - cx, y + .5 - cy)
                if d < r and (x, y) in col:
                    col[(x, y)] = "#aab3d4" if d > r - 1.2 and (x - cx + y - cy) > 0 else "#c0c8e4"
    # dithered halo (alpha), drawn under the disc
    for y in range(W):
        for x in range(W):
            if (x, y) in col:
                continue
            d = math.hypot(x + .5 - c, y + .5 - c)
            if d < 21 or (d < 25 and (x + y) % 2 == 0) or (d < 27.5 and x % 2 == 0 and y % 2 == 0):
                col[(x, y)] = "#c6d0ff40" if d < 21 else "#c6d0ff26"
    save_png(col, W, W, os.path.join(ROOT, "moon.png"))


# ---------------------------------------------------------------- hornbill warning
def hornbill_warning():
    """20x16 arrow pointing RIGHT (the code rotates it). Shaped like a hornbill beak + casque."""
    s = Spr(20, 16)
    RED = Mat("#3a0612", "#8a1028", "#d8263f", "#ff4d6d", "#ffb3c0")
    YEL = Mat("#3a2406", "#a8661a", "#f2a63a", "#ffd36b", "#fff2b8")
    s.poly("shaft", RED, [(1, 5.5), (10, 5.5), (10, 1.5), (19, 8), (10, 14.5), (10, 10.5), (1, 10.5)])
    s.poly("casque", YEL, [(10.5, 4), (15.5, 7.6), (10.5, 7.6)], noseam=True)
    col = s.render()
    save_png(col, 20, 16, os.path.join(ROOT, "hornbill_warning.png"))


# ---------------------------------------------------------------- UI 9-slices
NAVY = "#18213a"; NAVY_HI = "#223056"; NAVY_LO = "#0e1426"; RIM = "#8ff4ff"; RIM_DK = "#3f8fa6"


def ui_box(w, h, fill, border, hi, lo, corner=3, path=None, leaf=False, rim=None, border_dk=None, band=None):
    rim = rim or border; border_dk = border_dk or border; band = band or lo
    col = {}
    for y in range(h):
        for x in range(w):
            dx = min(x, w - 1 - x); dy = min(y, h - 1 - y)
            if dx + dy < corner - 1:           # cut corners
                continue
            edge = dx == 0 or dy == 0 or dx + dy == corner - 1
            ring = dx == 1 or dy == 1 or dx + dy == corner
            top, left = y < h / 2, x < w / 2
            if edge:
                col[(x, y)] = K
            elif ring:                          # rim-lit top, lit left, shadowed right/bottom
                col[(x, y)] = rim if (dy == 1 and top) else border if (left and dx <= dy) or (top and dy < dx) else border_dk
            elif dy == 2 and top or dx == 2 and left:
                col[(x, y)] = hi
            elif dy == 2 or dx == 2:
                col[(x, y)] = lo
            elif y >= h * .62:                  # core-shadow band
                col[(x, y)] = band
            else:
                col[(x, y)] = fill
    if leaf:   # fuzzy velvet leaf sprigs on the top corners (inside the 5 px corner slices)
        sp = Spr(w, h)
        for lx, d in ((1.5, 1), (w - 1.5, -1)):
            sp.poly("leaf", LEAF2, leaf_pts((lx, 1.5), math.radians(-25 if d > 0 else -155), 4.8, 1.6))
            sp.poly("leaf", LEAF, leaf_pts((lx, 1.5), math.radians(60 if d > 0 else 120), 4.2, 1.5))
        col.update(sp.render(band=1))
    save_png(col, w, h, path)


def ui():
    ui_box(24, 24, NAVY, "#4aa8c0", "#2c3d68", "#101830", rim=RIM, border_dk="#2a6a80", band="#141c32",
           path=os.path.join(UI, "ui_button.png"))
    ui_box(24, 24, NAVY_HI, "#6fd0e4", "#3a5088", "#141e3a", rim="#c8fbff", border_dk="#3f8fa6", band="#1b2648",
           path=os.path.join(UI, "ui_button_hover.png"))
    ui_box(24, 24, NAVY_LO, "#2a6a80", "#080c18", "#141c34", rim="#4aa8c0", border_dk="#1d4a5a", band="#0b1020",
           path=os.path.join(UI, "ui_button_pressed.png"))
    ui_box(24, 24, "#15192a", "#3a4060", "#1d2238", "#10131f", rim="#6a7192", border_dk="#2a2f48", band="#121624",
           path=os.path.join(UI, "ui_button_disabled.png"))
    ui_box(32, 32, "#121626", "#4aa8c0", "#1c2238", "#0c0f1a", corner=4, rim=RIM, border_dk="#2a6a80", band="#0f1220",
           path=os.path.join(UI, "ui_panel.png"), leaf=True)


# ---------------------------------------------------------------- pixel font (BMFont text format)
GLYPHS = {
    "A": ".###.|#...#|#...#|#####|#...#|#...#|#...#", "B": "####.|#...#|#...#|####.|#...#|#...#|####.",
    "C": ".###.|#...#|#....|#....|#....|#...#|.###.", "D": "####.|#...#|#...#|#...#|#...#|#...#|####.",
    "E": "#####|#....|#....|####.|#....|#....|#####", "F": "#####|#....|#....|####.|#....|#....|#....",
    "G": ".###.|#...#|#....|#.###|#...#|#...#|.####", "H": "#...#|#...#|#...#|#####|#...#|#...#|#...#",
    "I": "###|.#.|.#.|.#.|.#.|.#.|###", "J": "..###|...#.|...#.|...#.|#..#.|#..#.|.##..",
    "K": "#...#|#..#.|#.#..|##...|#.#..|#..#.|#...#", "L": "#....|#....|#....|#....|#....|#....|#####",
    "M": "#...#|##.##|#.#.#|#.#.#|#...#|#...#|#...#", "N": "#...#|##..#|#.#.#|#..##|#...#|#...#|#...#",
    "O": ".###.|#...#|#...#|#...#|#...#|#...#|.###.", "P": "####.|#...#|#...#|####.|#....|#....|#....",
    "Q": ".###.|#...#|#...#|#...#|#.#.#|#..#.|.##.#", "R": "####.|#...#|#...#|####.|#.#..|#..#.|#...#",
    "S": ".####|#....|#....|.###.|....#|....#|####.", "T": "#####|..#..|..#..|..#..|..#..|..#..|..#..",
    "U": "#...#|#...#|#...#|#...#|#...#|#...#|.###.", "V": "#...#|#...#|#...#|#...#|#...#|.#.#.|..#..",
    "W": "#...#|#...#|#...#|#.#.#|#.#.#|##.##|#...#", "X": "#...#|#...#|.#.#.|..#..|.#.#.|#...#|#...#",
    "Y": "#...#|#...#|.#.#.|..#..|..#..|..#..|..#..", "Z": "#####|....#|...#.|..#..|.#...|#....|#####",
    "0": ".###.|#...#|#..##|#.#.#|##..#|#...#|.###.", "1": ".#.|##.|.#.|.#.|.#.|.#.|###",
    "2": ".###.|#...#|....#|..##.|.#...|#....|#####", "3": "####.|....#|....#|.###.|....#|....#|####.",
    "4": "...#.|..##.|.#.#.|#..#.|#####|...#.|...#.", "5": "#####|#....|####.|....#|....#|#...#|.###.",
    "6": ".###.|#....|#....|####.|#...#|#...#|.###.", "7": "#####|....#|...#.|..#..|..#..|..#..|..#..",
    "8": ".###.|#...#|#...#|.###.|#...#|#...#|.###.", "9": ".###.|#...#|#...#|.####|....#|....#|.###.",
    ".": ".|.|.|.|.|.|#", ",": "..|..|..|..|..|.#|.#|#.", ":": ".|.|#|.|.|#|.", ";": "..|..|.#|..|..|.#|.#|#.",
    "!": "#|#|#|#|#|.|#", "?": ".###.|#...#|....#|..##.|..#..|.....|..#..", "'": "#|#|.|.|.|.|.",
    "\"": "#.#|#.#|...|...|...|...|...", "-": "....|....|....|####|....|....|....", "+": ".....|..#..|..#..|#####|..#..|..#..|.....",
    "/": "....#|...#.|...#.|..#..|.#...|.#...|#....", "%": "##..#|##..#|...#.|..#..|.#...|#..##|#..##",
    "(": ".#|#.|#.|#.|#.|#.|.#", ")": "#.|.#|.#|.#|.#|.#|#.",
    "&": ".##..|#..#.|#.#..|.#...|#.#.#|#..#.|.##.#", "*": ".....|#.#.#|.###.|#####|.###.|#.#.#|.....",
    "=": "....|....|####|....|####|....|....", "<": "...#|..#.|.#..|#...|.#..|..#.|...#", ">": "#...|.#..|..#.|...#|..#.|.#..|#...",
    "#": ".#.#.|.#.#.|#####|.#.#.|#####|.#.#.|.#.#.", "_": "....|....|....|....|....|....|####",
}
CELL_H, BASE, ADV_GAP, SCALE = 9, 7, 1, 1


def font():
    chars = sorted(GLYPHS)
    cols = 16
    cw = 6
    rows = math.ceil((len(chars) + 1) / cols)
    W, H = cols * cw, rows * CELL_H
    col, rects = {}, {}
    for i, ch in enumerate(chars):
        gx, gy = (i % cols) * cw, (i // cols) * CELL_H
        lines = GLYPHS[ch].split("|")
        w = len(lines[0])
        for y, row in enumerate(lines):
            for x, c in enumerate(row):
                if c == "#":
                    below = y + 1 < len(lines) and lines[y + 1][x] == "#"
                    above = y > 0 and lines[y - 1][x] == "#"
                    col[(gx + x, gy + y)] = "#b4bad0" if above and not below else "#ffffff"
        rects[ch] = (gx, gy, w)
    fp = os.path.join(UI, "pixel_font.png")
    save_png(col, W, H, fp)
    subprocess.run(["magick", fp, "PNG32:" + fp], check=True)   # Godot's BMFont loader needs RGBA8
    out = [f'info face="JungleJumpPixel" size={CELL_H} bold=0 italic=0 charset="" unicode=1 stretchH=100 smooth=0 aa=1 padding=0,0,0,0 spacing=0,0',
           f'common lineHeight={CELL_H + 2} base={BASE} scaleW={W} scaleH={H} pages=1 packed=0',
           'page id=0 file="pixel_font.png"']
    entries = []
    for ch, (x, y, w) in rects.items():
        entries.append((ord(ch), x, y, w))
        if ch.isalpha() and ch.isupper():
            entries.append((ord(ch.lower()), x, y, w))      # lowercase shares the caps
    entries.append((32, 0, 0, 0))
    entries.sort()
    out.append(f"chars count={len(entries)}")
    for cid, x, y, w in entries:
        if cid == 32:
            out.append(f"char id=32 x=0 y={H - 1} width=0 height=0 xoffset=0 yoffset=0 xadvance=4 page=0 chnl=15")
        else:
            out.append(f"char id={cid} x={x} y={y} width={w} height={CELL_H} xoffset=0 yoffset=0 xadvance={w + ADV_GAP} page=0 chnl=15")
    open(os.path.join(UI, "pixel_font.fnt"), "w").write("\n".join(out) + "\n")


if __name__ == "__main__":
    vine_anchor(); bg_far(); bg_mid(); bg_near(); moon(); hornbill_warning(); ui(); font()
    print("ok")
