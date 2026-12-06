"""Builders for biome art (spec §16), all in the velvet style of pixel_kit.

Every builder returns a col dict {(x, y): "#rrggbb[aa]"} plus its size, so sprites can be saved,
stripped into animations, or composed into Pixelorama layers.
"""
import json, math, os, random, subprocess
from pixel_kit import K, Mat, Spr, ellipse_pts, capsule_pts, save_png, strip, mix

WHITE = "#ffffff"


# ------------------------------------------------------------------ small helpers
def ramp(d, s, m, l, r):
    return Mat(d, s, m, l, r)


def leaf_pts(base, ang, length, width):
    bx, by = base
    dx, dy = math.cos(ang), math.sin(ang)
    px, py = -dy, dx
    pts = []
    for k in range(9):
        t = k / 8; w = width * math.sin(math.pi * t) ** 0.8
        pts.append((bx + dx * length * t + px * w, by + dy * length * t + py * w))
    for k in range(7, 0, -1):
        t = k / 8; w = width * math.sin(math.pi * t) ** 0.8
        pts.append((bx + dx * length * t - px * w, by + dy * length * t - py * w))
    return pts


def dome_pts(cx, by, rx, ry, n=20, flat=1.5):
    """Upper half-ellipse with a slightly curved underside (a mushroom cap / cloud / mound)."""
    pts = [(cx + rx * math.cos(math.pi + math.pi * k / n), by + ry * math.sin(math.pi + math.pi * k / n)) for k in range(n + 1)]
    pts += [(cx + rx * .6, by + flat), (cx - rx * .6, by + flat)]
    return pts


def star_pts(cx, cy, r0, r1, n=5, rot=-math.pi / 2):
    pts = []
    for k in range(n * 2):
        r = r0 if k % 2 == 0 else r1
        a = rot + math.pi * k / n
        pts.append((cx + r * math.cos(a), cy + r * math.sin(a)))
    return pts


def hex_pts(cx, cy, r, sy=1.0, flat_top=True):
    off = 0 if flat_top else math.pi / 6
    return [(cx + r * math.cos(off + math.pi / 3 * k), cy + r * sy * math.sin(off + math.pi / 3 * k)) for k in range(6)]


def eye(col, cx, cy, r, ring="#d8a838", glint=True):
    """Glossy eye: black lens, coloured ring, white glint top-left (same as the spider's)."""
    for y in range(int(cy - r) - 1, int(cy + r) + 2):
        for x in range(int(cx - r) - 1, int(cx + r) + 2):
            d = math.hypot(x + .5 - cx, y + .5 - cy)
            if d <= r:
                col[(x, y)] = ring if d > r - 1 and r >= 1.6 else K
    if r < 1.6:
        col[(int(cx), int(cy))] = ring
    elif glint:
        col[(int(math.floor(cx - r * .45)), int(math.floor(cy - r * .45)))] = WHITE


def glow_eye(col, cx, cy, c, big=False):
    col[(int(cx), int(cy))] = c
    if big:
        col[(int(cx) + 1, int(cy))] = c
        col[(int(cx), int(cy) - 1)] = WHITE


def faded(c, a):
    return c[:7] + "%02x" % int(255 * a)


def dots(col, pts, c):
    for p in pts:
        col[(int(p[0]), int(p[1]))] = c


def read_png(path):
    w, h = map(int, subprocess.run(["magick", "identify", "-format", "%w %h", path], capture_output=True, text=True).stdout.split())
    raw = subprocess.run(["magick", path, "-depth", "8", "rgba:-"], capture_output=True).stdout
    col = {}
    for y in range(h):
        for x in range(w):
            r, g, b, a = raw[(y * w + x) * 4:(y * w + x) * 4 + 4]
            if a:
                col[(x, y)] = "#%02x%02x%02x" % (r, g, b) + ("" if a == 255 else "%02x" % a)
    return col, w, h


def crop(col, x0, y0, w, h):
    return {(x - x0, y - y0): c for (x, y), c in col.items() if x0 <= x < x0 + w and y0 <= y < y0 + h}


def shift(col, dx, dy):
    return {(x + dx, y + dy): c for (x, y), c in col.items()}


def flip_x(col, w):
    return {(w - 1 - x, y): c for (x, y), c in col.items()}


def over(*cols):
    out = {}
    for c in cols:
        out.update(c)
    return out


def write_anim_json(path, w, h, anims):
    """anims: [(name, count, fps, loop, strip_file)] in the spider_anim.json format."""
    first = 0; out = []
    for name, count, fps, loop, f in anims:
        out.append({"name": name, "first": first, "count": count, "fps": fps, "loop": loop, "strip": f})
        first += count
    json.dump({"frame_size": [w, h], "animations": out}, open(path, "w"), indent=1)


# ------------------------------------------------------------------ walls (48x96, tiles in x and y)
TW, TH = 48, 96


def _wall_shapes(pattern, rng, mats, p):
    """Shapes inside x in [0, 46), y in [0, 96) (wrap handled by the caller)."""
    out = []
    M = mats
    if pattern in ("plates", "fibers", "columns"):
        x = 0
        while x < 45:
            w = rng.randint(*p.get("w", (6, 10)))
            w = min(w, 46 - x)
            if w < 3:
                break
            y = rng.uniform(0, TH)
            total = 0
            while total < TH:
                ln = rng.uniform(*p.get("len", (24, 48)))
                ln = min(ln, TH - total)
                if ln < 6:
                    break
                y0, y1 = y + total + 1, y + total + ln - 1
                m = M[rng.randrange(len(M))]
                if pattern == "columns":       # basalt: hex-ended prisms
                    cx = x + w / 2
                    pts = [(x + .5, y0 + 2), (cx, y0), (x + w - .5, y0 + 2), (x + w - .5, y1 - 2), (cx, y1), (x + .5, y1 - 2)]
                else:
                    r = (w - 1) / 2
                    pts = capsule_pts((x + w / 2, y0 + r), (x + w / 2, max(y0 + r, y1 - r)), r, r * p.get("taper", 1.0), 6)
                out.append(("plate", m, pts, {}))
                total += ln
            x += w + p.get("gap", 1)
    elif pattern == "bricks":
        rh = p.get("row", 12)
        for row in range(TH // rh):
            off = rng.uniform(0, 12) if row % 2 else 0
            x = -off
            while x < 46:
                w = rng.uniform(*p.get("w", (12, 20)))
                x1 = min(x + w, 46)
                y0, y1 = row * rh + 1, row * rh + rh - 1
                c = 1.2
                pts = [(x + c, y0), (x1 - c, y0), (x1, y0 + c), (x1, y1 - c), (x1 - c, y1), (x + c, y1), (x, y1 - c), (x, y0 + c)]
                out.append(("brick", M[rng.randrange(len(M))], pts, {}))
                x = x1 + 1
    elif pattern == "honeycomb":
        r = 8.0; sy = (TH / 7) / (math.sqrt(3) * r)
        for ci in range(-1, 5):
            cx = ci * 1.5 * r * 2 / 1.5 * .75 * 2 / 1.5      # = ci * 12 → two columns per 24 px
            cx = ci * 12
            for ri in range(-1, 9):
                cy = ri * TH / 7 + (TH / 14 if ci % 2 else 0)
                out.append(("cell", M[rng.randrange(len(M))], hex_pts(cx, cy, r - 1.2, sy), {"cell": (cx, cy)}))
    elif pattern == "facets":
        nx, ny = 4, 8
        J = {(i, j): (rng.uniform(-3, 3), rng.uniform(-3, 3)) for i in range(nx) for j in range(ny)}

        def P(i, j):
            jx, jy = J[(i % nx, j % ny)]
            return (i * 12 + jx, j * 12 + jy)
        for i in range(-1, nx):
            for j in range(-1, ny):
                a, b, c, d = P(i, j), P(i + 1, j), P(i, j + 1), P(i + 1, j + 1)
                if rng.random() < .5:
                    tris = [(a, b, d), (a, d, c)]
                else:
                    tris = [(a, b, c), (b, d, c)]
                for t in tris:
                    out.append(("facet", M[rng.randrange(len(M))], list(t), {}))
    elif pattern == "strata":
        y = 0
        while y < TH:
            h = rng.randint(*p.get("h", (5, 11)))
            h = min(h, TH - y)
            m = M[(y // 7) % len(M)] if p.get("cycle") else M[rng.randrange(len(M))]
            amp = p.get("wave", .8)
            pts = [(-2, y + .5)] + [(x, y + .5 + amp * math.sin(2 * math.pi * x / 48 * 2 + y)) for x in range(0, 49, 3)] + \
                  [(x, y + h - .5 + amp * .6 * math.sin(2 * math.pi * x / 48 * 2 + y + h)) for x in range(48, -3, -3)]
            out.append(("layer", m, pts, {"noseam": False}))
            y += h
    elif pattern == "cobbles":
        nx, ny = 3, 6
        for i in range(nx):
            for j in range(ny):
                cx = i * 16 + 8 + rng.uniform(-2, 2); cy = j * 16 + 8 + rng.uniform(-2, 2)
                out.append(("rock", M[rng.randrange(len(M))],
                            ellipse_pts(cx, cy, rng.uniform(7, 9), rng.uniform(6.5, 8.5), .12, rng.randint(3, 6), rng.uniform(0, 6), 28, False), {}))
    return out


def wall_tile(pattern, mats, gap, edge_light, edge_rim, seed=1, params=None, deco=None):
    rng = random.Random(seed)
    p = params or {}
    s = Spr(TW * 3, TH, wrap_y=True)
    for name, m, pts, fl in _wall_shapes(pattern, rng, mats, p):
        fl = dict(fl); fl.pop("cell", None)
        s.polys(name, m, [[(x + dx, y) for x, y in pts] for dx in (0, TW, 2 * TW)], **fl)
    full = s.render(outline=False)
    col = {}
    for y in range(TH):
        for x in range(TW):
            col[(x, y)] = full.get((x + TW, y), gap)
    if deco:
        deco(col, rng)
    for y in range(TH):
        col[(46, y)] = edge_light
        col[(47, y)] = edge_rim
    return col


def transition_tile(below, above, seed=3, tendril=None):
    """below = previous biome's wall (bottom of the tile), above = this biome's wall (top)."""
    rng = random.Random(seed)
    ph = rng.uniform(0, 6)
    seam = [48 + 5 * math.sin(2 * math.pi * x / 48 + ph) + 3 * math.sin(2 * math.pi * 3 * x / 48 + ph * 2) for x in range(TW)]
    col = {}
    for x in range(TW):
        for y in range(TH):
            col[(x, y)] = above[(x, y)] if y < seam[x] else below[(x, y)]
        sy = int(round(seam[x]))
        col[(x, sy)] = K
        if 0 <= sy + 1 < TH and x < 46:
            col[(x, sy + 1)] = K if rng.random() < .3 else col[(x, sy + 1)]
    # tendrils of the new material creeping down into the old one
    for _ in range(5):
        x = rng.randint(2, 42); ln = rng.randint(4, 10)
        y0 = int(round(seam[x]))
        for k in range(ln):
            xx = x + int(round(math.sin(k * .7) * .8))
            c = tendril or above[(x, 2)]
            col[(xx, y0 + k)] = c
            col[(xx + 1, y0 + k)] = K
    for y in range(TH):
        col[(46, y)] = above[(46, y)] if y < seam[46] else below[(46, y)]
        col[(47, y)] = above[(47, y)] if y < seam[47] else below[(47, y)]
    return col


def crumble_block(wall, crack="#6a5a4a", seed=4):
    """48x48 cracked chunk of the biome's wall (like crumbling_bark)."""
    rng = random.Random(seed)
    col = crop(wall, 0, 0, 48, 48)
    for x in range(48):
        col[(x, 0)] = col.get((x, 0))
    for _ in range(5):
        x, y = rng.uniform(4, 42), rng.uniform(2, 10)
        for k in range(rng.randint(14, 30)):
            col[(int(x), int(y))] = crack
            x += rng.choice((-1, 0, 1)) * .8; y += 1
            if y >= 47:
                break
    for x in range(48):
        col[(x, 47)] = K
    return {p: c for p, c in col.items() if c}


# ------------------------------------------------------------------ tinted backdrops (240x640)
BW, BH = 240, 640
GREY = Mat("#4c4c56", "#7a7a86", "#b2b2be", "#d6d6e0", "#ffffff")
GREY_B = Mat("#55555f", "#80808c", "#a8a8b4", "#cfcfd9", "#f4f4ff")


def shape_polys(kind, x, y, size, rng, d=1):
    """Polygons for a decorative backdrop / gateway element. d = +1 grows right, -1 grows left."""
    S = size
    if kind == "canopy":
        return [ellipse_pts(x + rng.uniform(-S, S), y + rng.uniform(-S * .4, S * .4), rng.uniform(.6, 1) * S,
                            rng.uniform(.4, .6) * S, .18, rng.randint(6, 9), rng.uniform(0, 6)) for _ in range(3)]
    if kind == "cap":
        return [dome_pts(x, y, S, S * rng.uniform(.45, .7)), capsule_pts((x, y), (x + rng.uniform(-2, 2), y + S * 1.3), S * .18, S * .22)]
    if kind == "rubble":
        out = []
        yy = y
        for k in range(rng.randint(2, 3)):
            w = S * rng.uniform(.7, 1.3); h = S * rng.uniform(.4, .6); xx = x + rng.uniform(-S * .3, S * .3)
            out.append([(xx - w / 2, yy - h), (xx + w / 2, yy - h), (xx + w / 2, yy), (xx - w / 2, yy)])
            yy -= h + 1
        return out
    if kind == "crystal":
        out = []
        for a in (-110, -90, -70, -125, -55)[:rng.randint(3, 5)]:
            a = math.radians(a + rng.uniform(-8, 8)); ln = S * rng.uniform(.8, 1.5); w = S * .22
            px, py = -math.sin(a), math.cos(a)
            tip = (x + math.cos(a) * ln, y + math.sin(a) * ln)
            mid = (x + math.cos(a) * ln * .75, y + math.sin(a) * ln * .75)
            out.append([(x + px * w, y + py * w), (mid[0] + px * w, mid[1] + py * w), tip, (mid[0] - px * w, mid[1] - py * w), (x - px * w, y - py * w)])
        return out
    if kind == "cloud":
        return [ellipse_pts(x + k * S * .7, y - (S * .25 if k == 0 else 0), S * rng.uniform(.6, .9), S * rng.uniform(.4, .55),
                            .2, rng.randint(5, 8), rng.uniform(0, 6)) for k in (-1, 0, 1)]
    if kind == "comb":
        r = S * .35
        return [hex_pts(x + i * r * 1.55, y + (r * .9 if i % 2 else 0) + j * r * 1.8, r * .92) for i in range(-1, 2) for j in range(0, 2)]
    if kind == "stalactite":
        out = []
        for k in range(rng.randint(2, 4)):
            xx = x + rng.uniform(-S, S); ln = S * rng.uniform(1, 2.2); w = S * rng.uniform(.25, .4)
            out.append([(xx - w, y), (xx + w, y), (xx + w * .3, y + ln * .8), (xx, y + ln), (xx - w * .3, y + ln * .8)])
        return out
    if kind == "stalagmite":
        out = []
        for k in range(rng.randint(2, 3)):
            xx = x + rng.uniform(-S, S); ln = S * rng.uniform(1, 2); w = S * rng.uniform(.3, .45)
            out.append([(xx - w, y), (xx - w * .3, y - ln * .8), (xx, y - ln), (xx + w * .3, y - ln * .8), (xx + w, y)])
        return out
    if kind == "fronds":
        return [leaf_pts((x, y), (0 if d > 0 else math.pi) + math.radians(rng.uniform(-55, 35)) * d, S * rng.uniform(.8, 1.3), S * .16) for _ in range(5)]
    if kind == "caps_side":
        out = []
        for k in range(3):
            yy = y + k * S * .6; ln = S * rng.uniform(.6, 1.1)
            out.append(dome_pts(x + d * ln * .35, yy, ln * .7, S * .38, flat=S * .1))
        return out
    if kind == "shards_side":
        out = []
        for k in range(4):
            a = math.radians(rng.uniform(-50, 40)); ln = S * rng.uniform(.8, 1.4); w = S * .14
            a = a if d > 0 else math.pi - a
            px, py = -math.sin(a), math.cos(a)
            tip = (x + math.cos(a) * ln, y + math.sin(a) * ln)
            out.append([(x + px * w, y + py * w), (x + math.cos(a) * ln * .75 + px * w, y + math.sin(a) * ln * .75 + py * w), tip,
                        (x + math.cos(a) * ln * .75 - px * w, y + math.sin(a) * ln * .75 - py * w), (x - px * w, y - py * w)])
        return out
    if kind == "rocks_side":
        return [ellipse_pts(x + d * rng.uniform(0, S * .6), y + k * S * .5, S * rng.uniform(.4, .7), S * rng.uniform(.3, .45), .1, 4, rng.uniform(0, 6), 24, False) for k in range(3)]
    if kind == "mesa":
        w = S * rng.uniform(1.2, 2); h = S * rng.uniform(1.5, 3)
        return [[(x - w / 2, y), (x - w / 2 + 2, y - h), (x + w / 2 - 2, y - h), (x + w / 2, y)]]
    if kind == "star":
        return [star_pts(x, y, S * .5, S * .2)]
    if kind == "leaves":
        return [leaf_pts((x, y), math.radians(a + rng.uniform(-15, 15)), S * rng.uniform(.8, 1.1), S * .25) for a in (-150, -30, -100)]
    raise ValueError(kind)


def _velvet_bg(s, mat, outline_col):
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


def _pillar(s, rng, x, w, style):
    if style == "trunk":
        s.rect("trunk", GREY, x, -2, x + w, BH + 2, noband=True)
    elif style == "segmented":          # stone towers, bamboo-like stalks, basalt
        s.rect("trunk", GREY, x, -2, x + w, BH + 2, noband=True)
        for y in range(0, BH, rng.randint(26, 44)):
            s.rect("ring", GREY_B, x - 1.5, y, x + w + 1.5, y + 3, noband=True)
    elif style == "mushroom":           # giant mushrooms: stalk + broad caps crossing it
        _pillar(s, rng, x, w, "wavy")
        for k in range(2):
            y = rng.uniform(0, BH / 2) + k * BH / 2
            cx = x + w / 2 + 3 * math.sin(2 * math.pi * y / BH * 2)
            s.poly("cap", GREY_B, dome_pts(cx, y, w * rng.uniform(1.8, 2.6), w * rng.uniform(.9, 1.3), flat=w * .3), band=.5)
    elif style == "wavy":               # beanstalk / mushroom stalk
        pts = [(x + w / 2 + 3 * math.sin(2 * math.pi * y / BH * 2), y) for y in range(-4, BH + 5, 4)]
        s.polys("trunk", GREY, [[(px - w / 2, py) for px, py in pts] + [(px + w / 2, py) for px, py in reversed(pts)]], noband=True)


def backdrop_layers(out_dir, cfg, seed=11):
    """cfg = {"far": {...}, "mid": {...}, "near": {...}}; each layer: pillars=(n, wmin, wmax, style),
    blobs=(kind, n, size), hangs=(kind, n), edge=(kind, n, size) (near only)."""
    for li, name in enumerate(("far", "mid", "near")):
        L = cfg.get(name, {})
        rng = random.Random(seed + li * 13)
        s = Spr(BW, BH, wrap_y=True)
        if "pillars" in L:
            n, w0, w1, style = L["pillars"]
            for k in range(n):
                x = (k + rng.uniform(.1, .7)) * BW / n - 8
                _pillar(s, rng, x, rng.uniform(w0, w1), style)
        if "blobs" in L:
            kind, n, size = L["blobs"]
            for _ in range(n):
                x, y = rng.uniform(-10, BW + 10), rng.uniform(0, BH)
                s.polys(kind, GREY_B, shape_polys(kind, x, y, size * rng.uniform(.75, 1.25), rng), noseam=True)
        if "hangs" in L:
            kind, n = L["hangs"]
            for _ in range(n):
                x, y, ln = rng.uniform(4, BW - 4), rng.uniform(0, BH), rng.uniform(40, 100)
                if kind == "chain":
                    for k in range(0, int(ln), 5):
                        s.poly("link", GREY_B, ellipse_pts(x, y + k, 1.6 if (k // 5) % 2 else 1, 3), noband=True)
                else:
                    pts = [(x + 1.2 * math.sin(k * .35) - .8, y + k) for k in range(int(ln))]
                    s.polys("hang", GREY_B, [[(px, py) for px, py in pts] + [(px + 2.4, py) for px, py in reversed(pts)]], noband=True, norim=True)
                    if kind == "beads":
                        for k in range(6, int(ln), 9):
                            s.poly("bead", GREY, ellipse_pts(x + .4, y + k, 1.8, 1.8), noband=True)
        if "edge" in L:
            kind, n, size = L["edge"]
            for i in range(n):
                left = i % 2 == 0
                by = (i * BH / n + rng.uniform(-20, 20)) % BH
                s.polys(kind, GREY_B, shape_polys(kind, -4 if left else BW + 4, by, size, rng, 1 if left else -1))
        col = _velvet_bg(s, GREY, L.get("outline", "#3a3a44" if name == "far" else "#1c1c22"))
        save_png(col, BW, BH, os.path.join(out_dir, f"bg_{name}.png"))


# ------------------------------------------------------------------ helpers
def bounce_sprite(kind, M, accent, glow, seed=5):
    """~40x26, attached to the wall at x = 0 (left wall art; the game mirrors it)."""
    rng = random.Random(seed)
    W, H = 40, 26
    s = Spr(W, H)
    if kind == "cap":
        for (by, rx, ry) in ((14, 36, 11), (23, 22, 6)):
            s.poly("cap", M, dome_pts(rx * .42, by, rx * .58, ry, flat=2))
        col = s.render()
        for (by, rx) in ((14, 36), (23, 22)):
            for x in range(2, int(rx * .85), 2):
                if col.get((x, by + 1)) not in (None, K):
                    col[(x, by + 1)] = glow
        for p in [(8, 6), (15, 4), (22, 6), (28, 9), (12, 9), (6, 19), (13, 18)]:
            if col.get(p) not in (None, K):
                col[p] = accent
        return col, W, H
    if kind == "pad":
        s.poly("pad", M, [(-1, 7), (26, 7), (31, 10), (33, 14), (31, 18), (24, 20), (-1, 21)])
        col = s.render()
        for x, y in [(6, 11), (7, 11), (8, 12), (9, 12), (10, 11), (11, 11), (14, 9), (14, 10), (14, 11), (14, 12), (13, 13), (15, 13), (19, 12), (20, 11), (21, 12), (20, 13)]:
            col[(x, y)] = glow
        return col, W, H
    if kind == "crystal":
        for a, ln, w in ((-30, 26, 4.5), (-60, 20, 3.8), (5, 22, 4), (-10, 32, 5)):
            r = math.radians(a); px, py = -math.sin(r), math.cos(r); b = (0, 18)
            tip = (b[0] + math.cos(r) * ln, b[1] + math.sin(r) * ln)
            mid = (b[0] + math.cos(r) * ln * .78, b[1] + math.sin(r) * ln * .78)
            s.poly("shard", M if a != -10 else accent, [(b[0] + px * w, b[1] + py * w), (mid[0] + px * w, mid[1] + py * w), tip, (mid[0] - px * w, mid[1] - py * w), (b[0] - px * w, b[1] - py * w)])
        col = s.render()
        for p, c in list(col.items()):
            if c in (M.light, accent.light) and rng.random() < .25:
                col[p] = glow
        return col, W, H
    if kind == "flower":
        s.capsule("stem", accent, (0, 23), (12, 19), 2.4, 2)
        s.poly("leaf", accent, leaf_pts((4, 22), math.radians(20), 9, 2.4))
        s.poly("cup", M, [(5, 4), (12, 17), (21, 20), (30, 17), (38, 4), (31, 9), (27, 1), (21, 8), (15, 1), (11, 9)])
        col = s.render()
        for p in [(19, 14), (21, 13), (23, 14), (21, 15), (20, 12), (22, 12)]:
            col[p] = glow
        return col, W, H
    if kind == "cloud":
        s.polys("cloud", M, [ellipse_pts(8, 15, 10, 7, .2, 6, 1, 32, True), ellipse_pts(20, 12, 11, 8, .2, 7, 2), ellipse_pts(31, 16, 8, 6, .2, 5, .5)])
        col = s.render()
        return col, W, H
    if kind == "ring":
        s.capsule("stalk", accent, (0, 16), (10, 14), 2.5, 2)
        outer = ellipse_pts(23, 13, 14, 6); inner = ellipse_pts(23, 13, 9, 3)
        s.poly("ring", M, outer)
        col = s.render()
        for y in range(H):
            for x in range(W):
                if math.hypot((x + .5 - 23) / 9, (y + .5 - 13) / 3) < 1:
                    col.pop((x, y), None)
                elif math.hypot((x + .5 - 23) / 10, (y + .5 - 13) / 4) < 1 and (x, y) in col:
                    col[(x, y)] = K
        for p in [(12, 9), (20, 7), (31, 8), (35, 15)]:
            col[p] = glow
        return col, W, H
    raise ValueError(kind)


def fling_sprite(kind, M, accent=None, glow=None, seed=6):
    """64x22 ledge from the wall (x = 0) toward x ~ 60."""
    rng = random.Random(seed)
    W, H = 64, 22
    s = Spr(W, H)
    if kind == "beam":
        s.capsule("beam", M, (-2, 11), (58, 9), 5, 2.6)
    elif kind == "root":
        pts = [(x, 11 + 2.5 * math.sin(x * .18)) for x in range(-2, 60, 4)]
        s.polys("root", M, [capsule_pts(pts[k], pts[k + 1], 4.6 - k * .22, 4.6 - (k + 1) * .22, 6) for k in range(len(pts) - 1)])
        s.capsule("hook", M, (56, 9 + 2.5 * math.sin(56 * .18)), (61, 4), 2, 1.2)
    elif kind == "slab":
        s.poly("slab", M, [(-2, 6), (56, 7), (60, 9), (60, 14), (-2, 16)])
        if accent:
            s.rect("cap", accent, 50, 4, 60, 16)
    elif kind == "shard":
        s.poly("shard", M, [(-2, 5), (40, 7), (62, 10), (40, 14), (-2, 16)])
    elif kind == "column":
        s.poly("col", M, [(-2, 5), (54, 5), (60, 8), (60, 13), (54, 16), (-2, 16)])
    elif kind == "leaf":
        s.capsule("stem", accent or M, (-2, 13), (10, 12), 2.5, 2)
        s.poly("leaf", M, leaf_pts((6, 12), math.radians(-6), 56, 7))
    elif kind == "wax":
        s.poly("wax", M, [(-2, 5), (50, 6), (60, 9), (58, 13), (-2, 15)])
        for x0 in (14, 30, 44):
            s.capsule("drip", accent or M, (x0, 13), (x0, 13 + rng.uniform(3, 6)), 1.6, 1.4, noseam=True)
    col = s.render()
    if kind in ("beam", "root"):
        for x in range(6, 54, 9):
            y = 11 if kind == "beam" else int(11 + 2.5 * math.sin(x * .18))
            if col.get((x, y)) not in (None, K):
                col[(x, y)] = M.shadow; col[(x + 1, y)] = M.dark
    if kind == "shard" and glow:
        for x in range(4, 56, 5):
            col[(x, 9)] = glow
    if kind == "column":
        for x in (18, 36):
            for y in range(6, 16):
                col[(x, y)] = M.dark
    if kind == "slab" and glow:
        for p in [(20, 10), (21, 10), (22, 11), (34, 10), (35, 11), (36, 10)]:
            col[p] = glow
    if kind == "leaf":
        for x in range(10, 58):
            p = (x, int(round(12 - (x - 6) * math.tan(math.radians(6)))))
            if col.get(p) not in (None, K):
                col[p] = M.shadow
    return col, W, H


def swing_tile(kind, M, accent=None, glow=None):
    """16x32, tiles vertically (like vine_tile)."""
    W, H = 16, 32
    s = Spr(W, H, wrap_y=True)
    if kind in ("strand", "rope", "string", "stars", "beads"):
        wd = {"strand": 2.2, "rope": 2.4, "string": 1.0, "stars": 1.0, "beads": 1.0}[kind]
        pts = [(8 + 1.3 * math.sin(2 * math.pi * y / 32), y) for y in range(-4, 37, 2)]
        s.polys("line", M, [[(x - wd / 2, y) for x, y in pts] + [(x + wd / 2, y) for x, y in reversed(pts)]], noband=True)
        if kind == "strand":
            s.poly("node", accent or M, ellipse_pts(8 + 1.3 * math.sin(2 * math.pi * 10 / 32), 10, 2.6, 2.2), noband=True)
            s.poly("node", accent or M, ellipse_pts(8 + 1.3 * math.sin(2 * math.pi * 26 / 32), 26, 2.2, 2), noband=True)
    elif kind == "chain":
        for k in range(4):
            y = k * 8 + 4
            if k % 2 == 0:
                s.poly("link", M, ellipse_pts(8, y, 3, 4.6), noband=True)
            else:
                s.poly("link", M, ellipse_pts(8, y, 1.6, 4.6), noband=True)
    col = s.render(band=1)
    if kind == "chain":
        for k in (0, 2):
            for y in range(k * 8 + 2, k * 8 + 7):
                col[(8, y)] = K
    if kind == "rope":
        for y in range(0, 32, 3):
            x = int(round(8 + 1.3 * math.sin(2 * math.pi * y / 32)))
            col[(x, y)] = M.shadow
    if kind == "beads":
        for y in (6, 17, 27):
            x = int(round(8 + 1.3 * math.sin(2 * math.pi * y / 32)))
            for dx, dy in ((0, 0), (1, 0), (0, 1), (1, 1)):
                col[(x + dx - 1, y + dy)] = glow
            col[(x - 1, y)] = WHITE
    if kind == "stars":
        for y in (5, 21):
            x = int(round(8 + 1.3 * math.sin(2 * math.pi * y / 32)))
            for dx, dy in ((0, -1), (-1, 0), (0, 0), (1, 0), (0, 1)):
                col[(x + dx, y + dy)] = glow
            col[(x, y)] = WHITE
    if kind == "string":
        for y in (8, 24):
            x = int(round(8 + 1.3 * math.sin(2 * math.pi * y / 32)))
            for dx, dy in ((-2, -1), (-1, 0), (1, 0), (2, -1), (-2, 1), (2, 1)):
                col[(x + dx, y + dy)] = accent.light if accent else glow
    return col, W, H


def anchor_sprite(kind, M, accent, glow=None, seed=7):
    """28x20 clump the swing hangs from; the swing attaches at (14, 14)."""
    rng = random.Random(seed)
    s = Spr(28, 20)
    if kind == "caps":
        for x, y, r in ((7, 12, 7), (20, 11, 8), (14, 9, 6)):
            s.poly("cap", M, dome_pts(x, y, r, r * .7))
    elif kind == "block":
        s.poly("block", M, [(3, 3), (25, 3), (24, 15), (4, 15)])
        s.poly("ring", accent, ellipse_pts(14, 15, 3, 2.4))
    elif kind == "rock":
        s.poly("rock", M, ellipse_pts(14, 9, 12, 7, .12, 5, 1, 32, False))
    elif kind == "crystal":
        s.polys("shard", M, shape_polys("crystal", 14, 15, 9, rng))
    elif kind == "comb":
        s.polys("comb", M, [hex_pts(14 + i * 6, 9 + (2.5 if i % 2 else 0), 4.6) for i in (-1, 0, 1)])
    elif kind == "cloud":
        s.polys("cloud", M, [ellipse_pts(14 + k * 6, 11 - (2 if k == 0 else 0), 7, 5, .2, 6, k) for k in (-1, 0, 1)])
    elif kind == "star":
        s.poly("star", M, star_pts(14, 10, 9, 4))
    elif kind == "leaves":
        s.polys("leaves", M, shape_polys("leaves", 14, 13, 12, rng))
    s.fuzzy("knot", accent, 14, 15, 3.4, 2.8, .3, 6, .4)
    col = s.render()
    if glow:
        for p in [(7, 7), (20, 6), (14, 4)]:
            if col.get(p) not in (None, K):
                col[p] = glow
    return col, 28, 20


# ------------------------------------------------------------------ wall hazards
def spike_sprite(kind, M, accent=None, glow=None, seed=8):
    """18x48 patch on the wall (x = 0), points to the right."""
    rng = random.Random(seed)
    W, H = 18, 48
    s = Spr(W, H)
    if kind == "cactus":
        s.capsule("trunk", M, (2, 45), (2, 4), 5.5, 5)
        s.polys("arm", M, [capsule_pts((5, 30), (12, 30), 2.8, 2.8, 6), capsule_pts((12, 30), (12, 18), 2.8, 2.4, 6)])
        s.polys("arm", M, [capsule_pts((5, 14), (10, 14), 2.4, 2.4, 6), capsule_pts((10, 14), (10, 7), 2.4, 2, 6)])
        col = s.render()
        for y in range(4, 45, 3):              # ribs
            if col.get((3, y)) not in (None, K):
                col[(3, y)] = M.shadow
        sp = accent.light if accent else "#f4f0d0"
        for x, y in [(8, 6), (8, 12), (8, 20), (8, 27), (8, 36), (8, 42), (15, 17), (15, 24), (13, 5), (12, 10), (16, 31), (6, 1)]:
            if (x, y) not in col or col[(x, y)] == K:
                col[(x, y)] = sp
        return col, W, H
    if kind == "coral":                       # branching coral fungus, tips point right
        for k, y in enumerate((8, 22, 37)):
            arms = [capsule_pts((-2, y), (9, y - 1), 3.2, 2.4, 6), capsule_pts((8, y - 1), (16, y - 5), 2.2, 1.2, 6),
                    capsule_pts((8, y - 1), (15, y + 4), 2.2, 1.2, 6), capsule_pts((3, y), (7, y + 6), 1.8, 1.1, 6)]
            s.polys("coral", M if k % 2 == 0 or not accent else accent, arms)
        col = s.render()
        for k, y in enumerate((8, 22, 37)):
            col[(16, y - 6)] = M.rim; col[(15, y + 5)] = M.rim
        return col, W, H
    n = 4
    base = accent if (accent and kind != "star") else M
    s.polys("base", Mat(base.dark, base.dark, base.shadow, base.mid, base.light),
            [ellipse_pts(0, 24, 5, 23, .18, 7, .5, 48, False)])
    for k in range(n):
        y = 6.5 + k * 11.5 + rng.uniform(-.6, .6)
        ln = rng.uniform(12, 16); w = rng.uniform(4.4, 5.2)
        if kind == "thorn":                    # curved fang, tip hooks slightly upward
            pts = [(1, y - w), (ln * .55, y - w * .55), (ln, y - 2.2), (ln * .6, y + w * .25), (1, y + w * .9)]
        elif kind == "shard":                  # straight faceted crystal
            pts = [(1, y - w), (ln * .62, y - w * .62), (ln + 1, y), (ln * .62, y + w * .62), (1, y + w)]
        elif kind == "star":
            pts = star_pts(ln * .5 + 1, y, w * 1.4, w * .55, 4, rng.uniform(0, 1))
        s.poly("spike", M if k % 2 == 0 or not accent or kind != "star" else accent, pts)
    col = s.render()
    if kind == "shard":                        # facet line along each crystal
        for k in range(n):
            y = int(6.5 + k * 11.5)
            for x in range(3, 13):
                if col.get((x, y)) not in (None, K):
                    col[(x, y)] = M.light
    if glow:
        for p, c in list(col.items()):
            if c in (M.light,) and rng.random() < .3:
                col[p] = glow
    return col, W, H


def slick_sprite(M, shine, seed=9, drips=True):
    """18x44 glistening patch on the wall."""
    rng = random.Random(seed)
    s = Spr(18, 44)
    s.polys("ooze", M, [ellipse_pts(4, 10, 8, 9, .35, 5, 0, 40, False), ellipse_pts(6, 24, 10, 9, .35, 6, 1, 40, False),
                        ellipse_pts(3, 36, 7, 7, .35, 4, 2, 40, False)])
    if drips:
        s.capsule("drip", M, (8, 38), (8, 42), 1.5, 1.4)
    col = s.render()
    for p in [(5, 5), (6, 5), (4, 6), (7, 19), (8, 19), (6, 20), (4, 31), (5, 31)]:
        if col.get(p) not in (None, K):
            col[p] = shine
    return col, 18, 44


# ------------------------------------------------------------------ falling objects
def drop_sprite(kind, M, accent=None, glow=None, seed=10):
    rng = random.Random(seed)
    if kind in ("rock", "chunk"):
        s = Spr(20, 20)
        s.poly("rock", M, [(4, 6), (9, 2), (15, 4), (18, 10), (15, 17), (8, 18), (3, 13)] if kind == "rock" else
               [(2, 9), (6, 3), (13, 2), (18, 6), (17, 12), (10, 15), (4, 14)])
        col = s.render()
        if accent:
            for p in [(7, 7), (12, 5), (9, 10)]:
                if col.get(p) not in (None, K):
                    col[p] = accent
        return col, 20, 20
    if kind == "icicle":                       # stalactite / shard pointing down
        s = Spr(14, 24)
        s.poly("spike", M, [(1, 1), (13, 1), (10, 8), (7, 23), (4, 8)])
        col = s.render()
        if glow:
            for y in range(3, 18, 3):
                col[(6, y)] = glow
        return col, 14, 24
    if kind == "blob":
        s = Spr(16, 20)
        s.poly("blob", M, [(8, 1)] + [(8 + 6.5 * math.sin(a), 13 - 6.5 * math.cos(a)) for a in [math.radians(t) for t in range(30, 331, 20)]])
        col = s.render()
        col[(5, 10)] = WHITE; col[(5, 11)] = accent or M.rim
        return col, 16, 20
    if kind == "meteor":
        s = Spr(20, 24)
        for k, (r, c) in enumerate([(4.5, accent or M), (3.2, accent or M)]):
            pass
        s.poly("trail", accent, [(6, 0), (14, 0), (14, 12), (6, 12)], nooutline=True, noseam=True, flat=True)
        s.poly("rock", M, ellipse_pts(10, 15, 6.5, 6, .12, 5, 1, 30, False))
        col = s.render()
        for y in range(0, 12):
            for x in range(6, 15):
                if (x, y) in col and s.grid[y][x] == 0:
                    a = y / 12
                    if (x + y) % 2 and a < .45:
                        col.pop((x, y)); continue
                    col[(x, y)] = faded(glow or "#ffd36b", .35 + .6 * a) if abs(x - 10) < 2 + a * 3 else faded(accent.light, .3 + .4 * a)
        return col, 20, 24
    raise ValueError(kind)


# ------------------------------------------------------------------ creatures
def _S(pts, sc, ox=0, oy=0):
    return [(x * sc + ox, y * sc + oy) for x, y in pts]


def bird(frame, body, wing, belly, beak_col, eye_ring="#d8a838", sc=1.0, beak_len=7, tail="short", crest=None, head=None, extra=None):
    """Side view, faces right. 2-frame flap: frame 0 wings up, 1 wings down. Base frame 44x34."""
    W, H = int(math.ceil(44 * sc)), int(math.ceil(34 * sc))
    s = Spr(W, H)
    S = lambda p: _S(p, sc)
    up = frame % 2 == 0
    s.poly("wing_back", wing, S([(16, 14), (21, 2), (27, 5), (24, 15)] if up else [(16, 16), (23, 28), (27, 26), (24, 17)]))
    tails = {"short": [(11, 15), (1, 12), (2, 19), (11, 21)], "long": [(11, 15), (-1, 10), (0, 15), (-2, 19), (11, 21)],
             "fork": [(11, 15), (0, 10), (4, 17), (0, 23), (11, 21)]}
    s.poly("tail", wing, S(tails[tail]))
    s.ellipse("body", body, 20 * sc, 18 * sc, 11 * sc, 8 * sc)
    s.ellipse("belly", belly, 24 * sc, 21 * sc, 6.5 * sc, 4.2 * sc, noseam=True)
    s.ellipse("head", head or body, 31 * sc, 13 * sc, 6.5 * sc, 6.2 * sc)
    if crest:
        s.poly("crest", crest, S([(27, 8), (24, 2), (29, 5), (30, 1), (32, 7)]))
    s.poly("wing", wing, S([(13, 15), (19, 0), (26, 3), (25, 16)] if up else [(13, 17), (21, 32), (27, 29), (25, 18)]))
    s.poly("beak", beak_col, S([(36, 11.5), (36 + beak_len, 13.8), (36, 16)]))
    col = s.render()
    eye(col, 32.5 * sc, 11.5 * sc, max(1.2, 1.7 * sc), eye_ring)
    for k in range(3):                       # feather rows on the wing
        x = int((18 + k * 2.5) * sc); y = int((6 if up else 22) * sc)
        if col.get((x, y)) not in (None, K):
            col[(x, y)] = wing.shadow
    if extra:
        extra(col, sc, up)
    return col, W, H


def bug(frame, shell, wing_col="#e8f8ff5c", sc=1.0, head=None, horn=None, stripes=None, stinger=False, legs="#07070c",
        crystals=None, crown=None, glow=None):
    """Side view flying insect, faces right. 2 frames. Base 36x28."""
    W, H = int(math.ceil(36 * sc)), int(math.ceil(28 * sc))
    s = Spr(W, H)
    up = frame % 2 == 0
    S = lambda p: _S(p, sc)
    hd = head or shell
    s.ellipse("abd", shell, 13 * sc, 16 * sc, 10 * sc, 7 * sc)
    if stinger:
        s.poly("sting", hd, S([(4, 15), (-1, 19), (5, 19)]))
    s.ellipse("thorax", hd, 24 * sc, 14 * sc, 5 * sc, 5 * sc)
    s.ellipse("head", hd, 30 * sc, 15 * sc, 4.2 * sc, 4 * sc)
    if horn:
        s.poly("horn", horn, S([(31, 13), (34, 5), (36, 3), (35, 8), (33.5, 14)]))
    if crystals:
        for k, (x, ln) in enumerate(((10, 9), (15, 12), (20, 8))):
            s.poly("crystal", crystals, S([(x - 2.2, 11), (x - .5, 11 - ln), (x + 1.4, 11 - ln + 2), (x + 2.2, 11)]))
    if crown:
        s.poly("crown", crown, S([(27, 11), (28, 7), (29.5, 9.5), (31, 6), (32.5, 9.5), (34, 7), (34, 12)]))
    col = s.render()
    for k in range(3):                       # legs
        x0 = (20 + k * 3) * sc; y0 = 18 * sc
        for t in range(int(5 * sc)):
            col[(int(x0 - t * .5), int(y0 + t))] = legs
    if stripes:
        for x in range(int(5 * sc), int(22 * sc)):
            if (x // max(1, int(3 * sc))) % 2 == 0:
                for y in range(int(8 * sc), int(24 * sc)):
                    c0 = col.get((x, y))
                    if s.grid[y][x] == 0 and c0 not in (K, None) and len(c0) == 7:
                        col[(x, y)] = mix(stripes, c0, .22)       # shaded stripe keeps the volume
    eye(col, 31.5 * sc, 14 * sc, max(1.2, 1.6 * sc), glow or "#d8a838")
    # translucent wings over the body
    wing = ellipse_pts(15 * sc, (8 if up else 12) * sc, 10 * sc, (3.6 if up else 3) * sc)
    wing = [(x, y - (22 * sc - x) * (.35 if up else .05)) for x, y in wing]
    from pixel_kit import inside
    cy_w = (8 if up else 12) * sc - 2 * sc
    for y in range(H):
        for x in range(W):
            if inside(x + .5, y + .5, wing):
                edge = not all(inside(x + .5 + dx, y + .5 + dy, wing) for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)))
                if edge:                       # velvet glass: rim-lit edge, tinted body, two veins
                    col[(x, y)] = shell.rim + "d0" if y < cy_w else shell.light + "c0"
                elif abs((y - cy_w) - (x - 15 * sc) * .25) < .6 or abs(y - cy_w - 1.5 * sc) < .5:
                    col[(x, y)] = shell.rim + "70"
                else:
                    col[(x, y)] = shell.light + "48"
    return col, W, H


def bat(frame, fur, membrane, sc=1.0, eye_col="#ff4d6d", fruit=False):
    """Front view, 2 frames. Base 44x30."""
    W, H = int(math.ceil(44 * sc)), int(math.ceil(30 * sc))
    s = Spr(W, H)
    up = frame % 2 == 0
    S = lambda p: _S(p, sc)
    for d in (-1, 1):
        if up:
            pts = [(22, 13), (22 + d * 8, 6), (22 + d * 16, 2), (22 + d * 21, 4), (22 + d * 19, 10), (22 + d * 15, 9), (22 + d * 13, 14), (22 + d * 9, 12), (22 + d * 6, 17)]
        else:
            pts = [(22, 13), (22 + d * 8, 12), (22 + d * 16, 15), (22 + d * 21, 22), (22 + d * 17, 21), (22 + d * 14, 25), (22 + d * 11, 21), (22 + d * 7, 22), (22 + d * 5, 18)]
        s.poly("wing", membrane, S(pts))
    s.fuzzy("body", fur, 22 * sc, 17 * sc, 5 * sc, 7 * sc, .2, 7, .3, top_only=False)
    s.ellipse("head", fur, 22 * sc, 9 * sc, 4.5 * sc, 4 * sc)
    for d in (-1, 1):
        s.poly("ear", fur, S([(22 + d * 2, 6), (22 + d * 4.5, 1), (22 + d * 5, 7)]))
    col = s.render()
    for d in (-1, 1):
        if sc >= 1.5:
            eye(col, (22 + d * 2) * sc, 9 * sc, 1.4 * sc, eye_col)
        else:
            col[(int((22 + d * 2) * sc), int(9 * sc))] = eye_col
    for d in (-1, 1):                         # wing fingers
        for t in range(8):
            x = int((22 + d * (8 + t)) * sc); y = int(((6 if up else 13) + t * (-.4 if up else .9)) * sc)
            if col.get((x, y)) not in (None, K):
                col[(x, y)] = membrane.dark
    if fruit:
        col.update({(int(22 * sc) + dx, int(26 * sc) + dy): "#ff7a3a" if dy else "#3a8a3a" for dx in (-1, 0, 1) for dy in (0, 1)})
    return col, W, H


def moth(frame, wing, body, spot="#ff7ae0", sc=1.0, tails=True, eye_col="#d8a838"):
    """Front view, 2 frames (open / half-closed). Base 48x40."""
    W, H = int(math.ceil(48 * sc)), int(math.ceil(40 * sc))
    s = Spr(W, H)
    S = lambda p: _S(p, sc)
    k = 1.0 if frame % 2 == 0 else .72
    cx = 24
    for d in (-1, 1):
        X = lambda x: cx + d * x * k
        s.poly("hind", wing, S([(X(2), 18), (X(12), 17), (X(16), 24), (X(12), 30)] + ([(X(13), 38), (X(10), 39), (X(7), 30)] if tails else []) + [(X(3), 26)]))
    for d in (-1, 1):
        X = lambda x: cx + d * x * k
        s.poly("fore", wing, S([(X(2), 14), (X(10), 5), (X(20), 2), (X(23), 6), (X(19), 15), (X(9), 20), (X(2), 19)]))
    s.fuzzy("body", body, cx * sc, 19 * sc, 3.2 * sc, 9 * sc, .25, 8, .2, top_only=False)
    s.ellipse("head", body, cx * sc, 10 * sc, 3.4 * sc, 3 * sc)
    col = s.render()
    for d in (-1, 1):
        for t in range(int(7 * sc)):                         # feathery antennae
            x = int((cx + d * (1.5 + t * .55 / sc)) * sc); y = int((8 - t * .8 / sc) * sc)
            col[(x, y)] = body.light
            if t % 2:
                col[(x + d, y)] = body.shadow
        ex, ey = (cx + d * 9 * k) * sc, 24 * sc
        eye(col, ex, ey, max(1.3, 1.8 * sc), spot)
        col[(int((cx + d * 1.6) * sc), int(10 * sc))] = K
    return col, W, H


def segmented(kind, M, belly, head_col=None, length=46, H=22, frame=0, sc=1.0, eye_col="#ffd36b", glow=None):
    """Lunging body from the wall (x = 0) to a head on the right (snake_lunge layout). Kinds:
    cobra, centipede, scorpion, worm, serpent."""
    W = int(math.ceil(length * sc)); Hh = int(math.ceil(H * sc))
    s = Spr(W, Hh)
    cy = Hh / 2
    n = 7
    pts = [((i / (n - 1)) * (W - 9 * sc), cy + 2.5 * sc * math.sin(i * 1.1 + frame * 1.2)) for i in range(n)]
    hm = head_col or M
    if kind == "cobra":
        s.ellipse("hood", hm, pts[-1][0] - 1 * sc, pts[-1][1] - 1 * sc, 4 * sc, 7.5 * sc)
    if kind == "scorpion":
        tail = [(pts[1][0] + 4 * sc * t, pts[1][1] - 7 * sc * math.sin(math.pi * t * .8)) for t in [k / 6 for k in range(7)]]
        s.polys("tail", M, [capsule_pts(tail[k], tail[k + 1], 2.4 * sc, 2.2 * sc, 6) for k in range(6)])
    # one smooth body (no outline between segments); segments are marked afterwards
    rads = [(4.2 - .25 * i if kind != "worm" else 6) * sc for i in range(n)]
    s.polys("body", M, [capsule_pts(pts[i], pts[i + 1], rads[i], rads[i + 1], 8) for i in range(n - 1)])
    hx, hy = pts[-1][0] + 3 * sc, pts[-1][1]
    if kind == "worm":
        s.ellipse("head", hm, hx, hy, 7.5 * sc, 8 * sc)
    else:
        s.ellipse("head", hm, hx, hy, 5.2 * sc, 4.2 * sc)
    if kind == "scorpion":
        for d in (-1, 1):
            s.poly("claw", hm, _S([(0, 0), (6, -2), (9, 0), (6, 1), (7, 3), (2, 2)], sc, hx + 3 * sc, hy + d * 3.5 * sc))
    col = s.render()
    if kind == "centipede":
        for i in range(n - 1):
            x, y = int(pts[i][0]), int(pts[i][1])
            for d in (-1, 1):
                for t in range(int(4 * sc)):
                    col[(x + t // 2, int(y + d * (4 * sc + t)))] = M.light if t == int(4 * sc) - 1 else K
        for d in (-1, 1):
            for t in range(int(6 * sc)):
                col[(int(hx + 3 * sc + t), int(hy - 2 * sc + d * t * .5))] = M.light
    if kind == "scorpion":
        tx, ty = tail[-1]
        for t in range(int(4 * sc)):
            col[(int(tx + t * .5), int(ty + t))] = glow or "#ff4d6d"
    if kind == "worm":
        for d in (-1, 1):
            for t in range(int(5 * sc)):
                col[(int(hx + 6 * sc + t * .6), int(hy + d * (6 * sc - t)))] = "#f4f0d0"
                col[(int(hx + 6 * sc + t * .6) + 1, int(hy + d * (6 * sc - t)))] = K
        for a in range(0, 360, 30):
            r = math.radians(a)
            col[(int(hx + 4.5 * sc * math.cos(r)), int(hy + 4.5 * sc * math.sin(r)))] = "#f4f0d0"
        for y in range(int(hy - 2.5 * sc), int(hy + 3 * sc)):
            for x in range(int(hx - 2.5 * sc), int(hx + 3 * sc)):
                if math.hypot(x + .5 - hx, y + .5 - hy) < 2.8 * sc:
                    col[(x, y)] = "#2a0612"
    else:
        eye(col, hx + 1.5 * sc, hy - 1.5 * sc, max(1.2, 1.3 * sc), eye_col)
    if kind == "cobra":
        col[(int(hx + 5 * sc), int(hy + 1))] = "#ff4d6d"; col[(int(hx + 6 * sc), int(hy + 2))] = "#ff4d6d"
    # segment rings: a short shadow arc + a lit pixel above it, then belly scales
    for i in range(1, n - 1):
        x = int(pts[i][0]); cy_ = pts[i][1]; r = rads[i]
        for y in range(int(cy_ - r + 2), int(cy_ + r - 1)):
            if col.get((x, y)) not in (None, K, M.rim):
                col[(x, y)] = M.shadow
        if col.get((x + 1, int(cy_ - r + 2))) not in (None, K):
            col[(x + 1, int(cy_ - r + 2))] = M.light
    for i in range(n - 1):
        x, y = int((pts[i][0] + pts[i + 1][0]) / 2), int(pts[i][1] + rads[i] * .55)
        if col.get((x, y)) not in (None, K):
            col[(x, y)] = belly
    return col, W, Hh


def pocket(wall_m, hole="#050508", eyes="#ffd36b", seed=12):
    """32x32 hole in the wall with glowing eyes (snake_pocket layout: wall at x = 0)."""
    s = Spr(32, 32)
    s.poly("rim", wall_m, ellipse_pts(10, 16, 12, 13, .1, 5, 1, 40, False))
    col = s.render()
    for y in range(32):
        for x in range(32):
            d = math.hypot((x + .5 - 10) / 8, (y + .5 - 16) / 9.5)
            if d < 1:
                col[(x, y)] = hole if d < .85 else K
    for ex in (8, 13):
        col[(ex, 15)] = eyes; col[(ex, 14)] = WHITE
    return col, 32, 32


# ------------------------------------------------------------------ fx
def fx_ambient(color, kind="spore"):
    """8x8, 3 twinkle frames."""
    frames = []
    for f in range(3):
        col = {}
        if kind == "spore":
            r = (1, 2, 1)[f]
            for y in range(8):
                for x in range(8):
                    d = math.hypot(x + .5 - 4, y + .5 - 4)
                    if d < r + .3:
                        col[(x, y)] = WHITE if d < .8 and f == 1 else color
                    elif d < r + 1.3 and (x + y) % 2 == 0:
                        col[(x, y)] = faded(color, .4)
        elif kind == "sparkle":
            n = (1, 3, 2)[f]
            for k in range(-n, n + 1):
                col[(4 + k, 4)] = color; col[(4, 4 + k)] = color
            col[(4, 4)] = WHITE
        elif kind == "drip":
            for k in range(2 + f):
                col[(4, 1 + k + f)] = color
            col[(4, 1 + f)] = WHITE
        elif kind == "streak":
            for k in range(3 + f * 2):
                col[(min(7, 1 + k), min(7, 6 - k // 2))] = color if k > 1 else WHITE
        frames.append(col)
    return frames, 8, 8


def save(col, w, h, path):
    save_png(col, w, h, path)


def save_frames(frames, w, h, path):
    save_png(strip(frames, w, h), w * len(frames), h, path)
