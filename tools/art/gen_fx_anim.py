"""Jungle Jump effect animations (32x32 frames) in the Velvet moonlit pixel style.

usage: python3 gen_fx_anim.py OUT_DIR
writes OUT_DIR/fx_<name>.png strips, OUT_DIR/fx_all.png, OUT_DIR/fx_anim.json, OUT_DIR/fx_preview.png
"""
import json, math, os, random, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from pixel_kit import Spr, Mat, K, ellipse_pts, save_png, strip

N = 32
DUST = Mat("#2e3a48", "#4a5868", "#66768a", "#8a9cb0", "#c8e0e8")
FUNG = ("#c0fff8", "#4fd0d4", "#2a8a94", "#1a5560")
SPORE = Mat("#2a0c2a", "#4a1a4a", "#7a2a78", "#b448a8", "#ffb6f0")
GOLD = Mat("#4a2c06", "#9a6412", "#d29a22", "#f6c83e", "#fff3b8")
GOLD_FACE = Mat("#9a6412", "#ffe07a", "#e0aa2a", "#a87418", "#e0aa2a")
LEAF_GLOW = Mat("#0a3a2a", "#1a8a60", "#3ad49a", "#8affd0", "#e0fff4")
VINE = Mat("#0a140c", "#16301c", "#21452a", "#33633a", "#8ae8a8")
W, Y, Y2 = "#ffffff", "#fff4b0", "#ffd040"
CY, CY2 = "#8ff4ff", "#4aa8c0"
SWEAT, SWEAT2 = "#bfefff", "#6ab8e0"
CONFETTI = [Mat("#0a3a2a", "#1a8a60", "#3ad49a", "#8affd0", "#e0fff4"), Mat("#4a2c06", "#9a6412", "#d29a22", "#f6c83e", "#fff3b8"),
            Mat("#2a0c2a", "#7a2a78", "#b448a8", "#e070d0", "#ffd0f6"), Mat("#081428", "#24508a", "#3a7ac0", "#6aa8f0", "#d0e8ff")]


def dither_keep(x, y, level):
    """Ordered 2x2 dither for fading out: level 0 keeps everything, 4 keeps nothing."""
    order = ((0, 2), (3, 1))
    return order[y % 2][x % 2] >= level


def faded(col, level):
    return {k: c for k, c in col.items() if dither_keep(k[0], k[1], level)}


def leaf_pts(cx, cy, ang, ln, wd):
    a = math.radians(ang); dx, dy = math.cos(a), math.sin(a); px, py = -dy, dx
    return [(cx - dx * ln / 2, cy - dy * ln / 2), (cx + px * wd / 2, cy + py * wd / 2),
            (cx + dx * ln / 2, cy + dy * ln / 2), (cx - px * wd / 2, cy - py * wd / 2)]


# ---- effects -----------------------------------------------------------------------------------
def jump_dust():
    """Bark dust kicked off the LEFT wall when the spider leaps (flip for the right wall)."""
    out = []
    puffs = [(2, 16, 1.0), (4, 9, .8), (4, 23, .8), (8, 13, .6), (8, 20, .6)]
    for f in range(5):
        s = Spr(N, N); t = f / 4
        for k, (x, y, sz) in enumerate(puffs):
            r = (2 + 5 * t) * sz
            if r > .8:
                s.fuzzy("puff", DUST, x + 10 * t * (1 + k * .15), y + (y - 16) * .4 * t, r, r * .85, amp=.25, lobes=6, phase=k)
        col = s.render(outline=False)
        out.append(faded(col, max(0, f - 2) * 2 if f >= 3 else 0))
    return out


def land_impact():
    """Landing on the LEFT wall: a cyan impact arc plus dust specks sliding off the bark."""
    out = []
    for f in range(4):
        s = Spr(N, N)
        r = 4 + f * 4
        for k in range(-6, 7):
            th = k / 6 * 1.2
            x, y = r * math.cos(th), 16 + r * 1.2 * math.sin(th)
            if f < 3:
                s.put(x, y, CY if f == 0 else CY2)
                if f == 0:
                    s.put(x - 1, y, W)
        rnd = random.Random(f)
        for k in range(5 - f):
            s.put(2 + f * 2 + rnd.randint(0, 3), 6 + k * 5 + f, DUST.light)
            s.put(1 + f * 2 + rnd.randint(0, 3), 8 + k * 5 + f, DUST.mid)
        out.append(s.render())
    return out


def star_pts(cx, cy, r_out, r_in, n=4, rot=0.):
    pts = []
    for k in range(n * 2):
        r = r_out if k % 2 == 0 else r_in
        a = rot + math.pi * k / n
        pts.append((cx + r * math.cos(a), cy + r * math.sin(a)))
    return pts


def hit_spark():
    """Hazard hit: a white-gold star burst."""
    out = []
    HOT = Mat("#5a3a08", "#ffd040", "#fff4b0", W, W)
    for f, (ro, ri, rays) in enumerate(((4, 1.6, 0), (11, 3, 13), (8, 2.4, 15), (0, 0, 12))):
        s = Spr(N, N)
        if ro:
            s.poly("star", HOT, star_pts(16, 16, ro, ri, 4, math.pi / 4 * f), flat=f == 0)
        if rays:
            for k in range(8):
                a = math.pi * k / 4 + .4
                r0 = rays - 4 if f < 3 else rays - 1
                for r in range(int(r0), int(rays) + 1):
                    s.put(16 + r * math.cos(a), 16 + r * math.sin(a), Y2 if r < rays else Y)
        out.append(s.render())
    return out


def small_star(s, x, y, c=Y2, big=False):
    s.put(x, y, W)
    for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        s.put(x + dx, y + dy, c)
    if big:
        for dx, dy in ((2, 0), (-2, 0), (0, 2), (0, -2)):
            s.put(x + dx, y + dy, c)
        for dx, dy in ((1, 1), (-1, 1), (1, -1), (-1, -1)):
            s.put(x + dx, y + dy, "#c8a030")


def stun_stars():
    """Dizzy stars orbiting above the spider's head while stunned."""
    out = []
    for f in range(4):
        s = Spr(N, N)
        for k in range(3):
            a = 2 * math.pi * (k / 3 + f / 12)
            x, y = 16 + 11 * math.cos(a), 12 + 4 * math.sin(a)
            small_star(s, x, y, Y2 if math.sin(a) > 0 else "#c8a030", big=math.sin(a) > -.3)
        out.append(s.render(outline=False))
    return out


def boing_ring():
    """Bounce fungus 'boing': a glowing teal ring that expands and fades."""
    out = []
    for f in range(4):
        s = Spr(N, N); r = 4 + f * 3.6
        col = {}
        for k in range(64):
            a = 2 * math.pi * k / 64
            x, y = int(round(16 + r * math.cos(a))), int(round(16 + r * .7 * math.sin(a)))
            col[(x, y)] = FUNG[min(3, f)]
            if f < 2:
                col[(int(round(16 + (r - 1) * math.cos(a))), int(round(16 + (r - 1) * .7 * math.sin(a))))] = FUNG[f + 1]
        for k in range(6):
            a = 2 * math.pi * k / 6 + f * .3
            col[(int(round(16 + (r + 2) * math.cos(a))), int(round(16 + (r + 2) * .7 * math.sin(a))))] = FUNG[0]
        out.append(faded(col, max(0, f - 1)))
    return out


def spore_puff():
    """Spore mushroom firing: a magenta cloud that blooms and drifts right."""
    out = []
    for f in range(5):
        s = Spr(N, N); t = f / 4
        for k, (dx, dy, sz) in enumerate(((0, 0, 1), (4, -3, .7), (4, 3, .7), (8, 0, .55), (-2, -4, .5))):
            r = (2.5 + 6 * t) * sz
            s.fuzzy("cloud", SPORE, 8 + dx * (1 + t) + 10 * t, 16 + dy * (1 + t), r, r * .85, amp=.3, lobes=7, phase=k, top_only=False)
        for k in range(4):
            s.put(10 + k * 4 + f * 3, 16 + (k % 2) * 4 - 2, "#ffd0f6")
        out.append(faded(s.render(outline=f < 3), max(0, f - 2) * 2 if f >= 3 else 0))
    return out


DIGITS = {"+": ["...", ".#.", "###", ".#.", "..."], "1": [".#", "##", ".#", ".#", ".#"]}


def text(s, x, y, txt, c=Y2, shadow=K):
    for ch in txt:
        g = DIGITS[ch]
        for gy, row in enumerate(g):
            for gx, v in enumerate(row):
                if v == "#":
                    s.put(x + gx + 1, y + gy + 1, shadow)
        for gy, row in enumerate(g):
            for gx, v in enumerate(row):
                if v == "#":
                    s.put(x + gx, y + gy, c)
        x += len(g[0]) + 1


def coin_pop():
    """Every 100 m: a Fly Coin pops up with '+1', then fades."""
    out = []
    for f in range(6):
        s = Spr(N, N); y = 22 - min(f, 3) * 4
        s.ellipse("disc", GOLD, 12, y, 6.6, 6.6)
        s.ellipse("face", GOLD_FACE, 12, y, 4.4, 4.4, noseam=True)
        for dx, dy in ((-3, -2), (-2, -2), (-3, -1), (-2, -1), (2, -2), (1, -2), (2, -1), (1, -1)):
            s.put(12 + dx, y + dy, "#d8f6ff")                 # fly wings
        for dy, c in ((-2, "#d0304a"), (-1, "#0f0f16"), (0, "#20212e"), (1, "#0f0f16"), (2, "#0f0f16")):
            s.put(11, y + dy, c); s.put(12, y + dy, c)        # fly body
        if f >= 1:
            text(s, 20, max(3, y - 9), "+1")
        if f in (1, 2):
            small_star(s, 5, y - 6, Y)
        col = s.render()
        out.append(faded(col, 0 if f < 4 else (f - 3) * 2))
    return out


def sweat_drop():
    out = []
    for f, (y, shape) in enumerate(((10, 0), (13, 1), (18, 2))):
        s = Spr(N, N)
        if shape == 0:
            s.put(16, y, SWEAT); s.put(16, y + 1, SWEAT2)
        else:
            s.put(16, y, SWEAT); s.put(15, y + 1, SWEAT); s.put(16, y + 1, W); s.put(17, y + 1, SWEAT2)
            s.put(15, y + 2, SWEAT); s.put(16, y + 2, SWEAT2); s.put(17, y + 2, SWEAT2); s.put(16, y + 3, SWEAT2)
            if shape == 2:
                s.put(16, y - 1, SWEAT)
        out.append(s.render())
    return out


def vine_snap():
    """A vine or branch snapping after the hang timer: fibres and leaf bits fly apart."""
    out = []
    rnd = random.Random(5)
    bits = [(rnd.uniform(0, 2 * math.pi), rnd.uniform(.6, 1.2)) for _ in range(8)]
    for f in range(4):
        s = Spr(N, N); r = 2 + f * 4
        for k, (a, sp) in enumerate(bits):
            x, y = 16 + r * sp * math.cos(a), 16 + r * sp * math.sin(a) + f * f * .5
            if k % 3 == 0:
                s.poly("leaf", LEAF_GLOW if k == 0 else Mat(*([VINE.dark, VINE.mid, VINE.light, "#4a8a50", VINE.rim])), leaf_pts(x, y, math.degrees(a) + f * 40, 7, 4))
            else:
                s.line((x, y), (x + 3 * math.cos(a + f * .5), y + 3 * math.sin(a + f * .5)), VINE.rim if f < 2 else VINE.light)
        if f == 0:
            small_star(s, 16, 16, VINE.rim)
        out.append(faded(s.render(), 0 if f < 3 else 1))
    return out


def leaf_trail():
    """Shop Leaf Trail: one glowing leaf tumbling (spawn several behind the spider)."""
    out = []
    for f in range(4):
        s = Spr(N, N)
        s.poly("leaf", LEAF_GLOW, leaf_pts(16, 16, -40 + f * 45, 10, 6 - (f % 2) * 2))
        if f % 2 == 0:
            s.put(12 + f, 11, "#e0fff4")
        out.append(s.render())
    return out


def confetti_leaves():
    """Milestone banner confetti: four leaves in zone colours fluttering down."""
    out = []
    start = [(6, 4, 0), (14, 2, 1), (22, 6, 2), (27, 1, 3), (10, 12, 1), (20, 13, 3)]
    for f in range(4):
        s = Spr(N, N)
        for k, (x, y, m) in enumerate(start):
            xx = x + 2.5 * math.sin(f * 1.6 + k)
            s.poly("leaf", CONFETTI[m], leaf_pts(xx, y + f * 4, k * 50 + f * 70, 6, 3 + (f + k) % 2 * 1.5))
        out.append(s.render())
    return out


def grip_scrape():
    """Grip fatigue: bark chips crumbling from under the spider's feet as it slips (LEFT wall)."""
    out = []
    for f in range(3):
        s = Spr(N, N)
        for k, (x, y0) in enumerate(((2, 6), (4, 12), (1, 18), (3, 22))):
            y = y0 + f * 3 + k % 2
            s.put(x, y, DUST.rim); s.put(x + 1, y, DUST.light); s.put(x, y + 1, DUST.light); s.put(x + 1, y + 1, DUST.mid)
        for y in range(4 + f * 2, 26, 4):
            s.put(0, y, CY2)                     # scratch marks catching the moonlight
        out.append(s.render())
    return out


def aim_dot():
    s = Spr(N, N)
    s.ellipse("dot", Mat(K, CY2, CY, W, W), 16, 16, 2.2, 2.2)
    return [s.render()]


def aim_head():
    s = Spr(N, N)
    s.poly("head", Mat(K, CY2, CY, W, W), [(22, 16), (12, 10), (14, 16), (12, 22)])
    return [s.render()]


FX = [("jump_dust", jump_dust, 16, False), ("land_impact", land_impact, 16, False), ("hit_spark", hit_spark, 18, False),
      ("stun_stars", stun_stars, 10, True), ("boing_ring", boing_ring, 16, False), ("spore_puff", spore_puff, 12, False),
      ("coin_pop", coin_pop, 10, False), ("sweat_drop", sweat_drop, 8, True), ("vine_snap", vine_snap, 14, False),
      ("leaf_trail", leaf_trail, 10, True), ("confetti_leaves", confetti_leaves, 8, True), ("grip_scrape", grip_scrape, 10, True),
      ("aim_dot", aim_dot, 1, False), ("aim_head", aim_head, 1, False)]

if __name__ == "__main__":
    out = sys.argv[1]; os.makedirs(out, exist_ok=True)
    meta = dict(frame_size=[N, N], animations=[], sheet="fx_all.png"); allf = []; rows = []
    for name, fn, fps, loop in FX:
        frames = fn()
        save_png(strip(frames, N, N), N * len(frames), N, os.path.join(out, f"fx_{name}.png"))
        meta["animations"].append(dict(name=name, first=len(allf), count=len(frames), fps=fps, loop=loop, strip=f"fx_{name}.png"))
        allf += frames; rows.append(frames)
    save_png(strip(allf, N, N), N * len(allf), N, os.path.join(out, "fx_all.png"))
    json.dump(meta, open(os.path.join(out, "fx_anim.json"), "w"), indent=1)
    cols = max(len(r) for r in rows); pv = {}
    for ry, frames in enumerate(rows):
        for cx in range(cols):
            for y in range(N):
                for x in range(N):
                    pv[(cx * N + x, ry * N + y)] = "#2b3442" if ((x // 4 + y // 4) % 2) else "#262e3b"
        for cx, col in enumerate(frames):
            for (x, y), c in col.items():
                if 0 <= x < N and 0 <= y < N:
                    pv[(cx * N + x, ry * N + y)] = c
    save_png(pv, cols * N, len(rows) * N, os.path.join(out, "fx_preview.png"), scale=3)
    print("fx frames", len(allf))
