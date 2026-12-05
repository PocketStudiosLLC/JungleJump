"""Velvet jumping spider: posable pixel rig + movement animations (48x48 frames).

usage: python3 gen_spider_anim.py OUT_DIR
writes OUT_DIR/spider_<anim>.png strips, OUT_DIR/spider_all.png (every frame in order),
       OUT_DIR/spider_anim.json (frame size, order, fps, loop), OUT_DIR/spider_preview.png (4x, labelled rows)
"""
import json, math, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from pixel_kit import Spr, Mat, K, ellipse_pts, capsule_pts, save_png, strip

N = 48
ORIGIN = (24, 29)                       # head centre of the sitting spider, in frame pixels
PIVOT_SQUASH = (0, 8)                   # squash/stretch about the underside of the head
PIVOT_ROT = (0, -2)                     # tumble rotation centre

ABD = Mat(K, "#111119", "#1c1d29", "#30344c", "#8ff4ff")
HEAD = Mat(K, "#111119", "#1c1d29", "#30344c", "#4aa8c0")
LEG = Mat(K, "#0c0c13", "#181923", "#2a2e44", "#4aa8c0")
C, C2, W, E = "#8ff4ff", "#4aa8c0", "#f4f6ff", "#000000"
LID, LID2 = "#30344c", "#1c1d29"
FANG = ("#5ff2c8", "#3fa8ff", "#9a5aff")
SWEAT, SWEAT2 = "#bfefff", "#6ab8e0"

# left legs (front -> back); right legs mirror them
ROOTS = [(-6, 6), (-8.5, 3), (-9.5, -1), (-9, -5)]
LENS = [(6.5, 6.5), (7.5, 7.5), (8, 8.5), (8, 9)]
RADII = [(3.4, 3.0, 2.3), (3.4, 3.0, 2.3), (3.2, 2.9, 2.2), (3.1, 2.8, 2.1)]   # thigh root, knee, tip
SIT = [(120, 92), (155, 100), (185, 118), (205, 140)]


def seg(p, ang, ln):
    a = math.radians(ang)
    return (p[0] + math.cos(a) * ln, p[1] + math.sin(a) * ln)


def mirror_ang(a):
    return 180 - a


def ik(root, tip, a, b, prefer_up=True):
    """2-bone IK: knee position for a leg from root to tip; the knee bends upward (away from the ground)."""
    dx, dy = tip[0] - root[0], tip[1] - root[1]
    d = max(abs(a - b) + 1e-3, min(a + b - 1e-3, math.hypot(dx, dy)))
    th = math.atan2(dy, dx)
    al = math.acos(max(-1, min(1, (a * a + d * d - b * b) / (2 * a * d))))
    k1 = (root[0] + a * math.cos(th + al), root[1] + a * math.sin(th + al))
    k2 = (root[0] + a * math.cos(th - al), root[1] + a * math.sin(th - al))
    return min((k1, k2), key=lambda k: k[1]) if prefer_up else max((k1, k2), key=lambda k: k[1])


def sit_tip(i, side):
    root = (ROOTS[i][0] * -side, ROOTS[i][1])
    a1, a2 = SIT[i]
    if side > 0:
        a1, a2 = mirror_ang(a1), mirror_ang(a2)
    return seg(seg(root, a1, LENS[i][0]), a2, LENS[i][1])


def frame(p):
    """Render one pose dict to a col dict.

    keys: bx, by (body offset px), sx, sy (squash), rot (deg), legs (left angles [(thigh, shin)] x4),
          legs_r (right angles, default mirrored), tips {('L'|'R', i): (x, y) local-unsquashed},
          plant (True = legs IK to their sitting tips), tip_off {key: (dx, dy)}, eyes, palp (deg),
          stretch (leg length scale), sweat (bool), abd (abdomen dy)
    """
    bx, by = p.get("bx", 0), p.get("by", 0)
    sx, sy, rot = p.get("sx", 1), p.get("sy", 1), math.radians(p.get("rot", 0))
    cr, sr = math.cos(rot), math.sin(rot)

    def rot_pt(x, y):
        x, y = x - PIVOT_ROT[0], y - PIVOT_ROT[1]
        return (PIVOT_ROT[0] + x * cr - y * sr, PIVOT_ROT[1] + x * sr + y * cr)

    def T(pt, body=True):
        x, y = pt
        if body:
            x, y = x * sx, PIVOT_SQUASH[1] + (y - PIVOT_SQUASH[1]) * sy
            x, y = x + bx, y + by
        x, y = rot_pt(x, y)
        return (ORIGIN[0] + x, ORIGIN[1] + y)

    def Tw(pt):                              # world-planted point (feet): only the tumble rotation applies
        return T(pt, body=False)

    s = Spr(N, N)
    ab_dy = p.get("abd", 0)
    s.poly("abd", ABD, [T(q) for q in ellipse_pts(0, -10 + ab_dy, 13, 9.5, .1, 12)], noseam=True)

    stretch = p.get("stretch", 1)
    legs_l = p.get("legs", SIT)
    legs_r = p.get("legs_r") or [(mirror_ang(a), mirror_ang(b)) for a, b in legs_l]
    tips = p.get("tips", {}); offs = p.get("tip_off", {})
    for i in (3, 2, 1, 0):
        for side, key, angs in ((-1, "L", legs_l), (1, "R", legs_r)):
            root_l = (ROOTS[i][0] * -side, ROOTS[i][1])
            a, b = LENS[i][0] * stretch, LENS[i][1] * stretch
            root = T(root_l)
            if (key, i) in tips or p.get("plant"):
                tip_l = tips.get((key, i)) or sit_tip(i, side)
                o = offs.get((key, i), (0, 0))
                tip = Tw((tip_l[0] + o[0], tip_l[1] + o[1]))
                knee = ik(root, tip, a, b, prefer_up=p.get("knee_up", True))
            else:
                a1, a2 = angs[i]
                a1 += math.degrees(rot); a2 += math.degrees(rot)
                knee = seg(root, a1, a); tip = seg(knee, a2, b)
            r0, rk, rt = RADII[i]
            s.polys("leg%s%d" % (key, i), LEG, [capsule_pts(root, knee, r0, rk), capsule_pts(knee, tip, rk, rt)], seam_all=True)

    s.poly("head", HEAD, [T(q) for q in ellipse_pts(0, 0.5, 11.8, 11.5, .1, 9, .5)], seam_all=True, uplight=C2)
    pa = p.get("palp", 95)
    for side in (-1, 1):
        r = (3.2 * side, 8)
        tip = seg(r, pa if side < 0 else mirror_ang(pa), 4)
        s.poly("palp", LEG, capsule_pts(T(r), T(tip), 2.2, 2.0), seam_all=True)

    # ---- face details (drawn in pixel space at transformed positions) ----
    eyes = p.get("eyes", "open")
    for side in (-1, 1):
        ex, ey = T((5.6 * side, 2.5))
        draw_big_eye(s, ex, ey, eyes)
        ux, uy = T((6.5 * side, -4.5))
        small_eye(s, ux, uy, eyes)
        hx, hy = T((11 * side, 0.5))
        small_eye(s, hx, hy, eyes, ring=False)
        fx, fy = T((1.6 * side, 10))
        for k, c in enumerate(FANG):
            s.put(fx, fy + k, c)
            if k < 2:
                s.put(fx + side, fy + k, c)
    if p.get("sweat"):
        for (lx, ly, big) in ((12, -14, True), (-13, -9, False)):
            x, y = T((lx, ly))
            s.put(x, y - 1, SWEAT); s.put(x, y, SWEAT); s.put(x - 1, y + 1, SWEAT2 if big else SWEAT)
            if big:
                s.put(x, y + 1, SWEAT); s.put(x + 1, y + 1, SWEAT2); s.put(x, y + 2, SWEAT2)
    return s.render()


def draw_big_eye(s, ex, ey, state, r=3.2):
    cx, cy = float(round(ex)), float(round(ey))          # centre on a pixel corner: rounder 8px disc
    for yy in range(int(cy - 5), int(cy + 6)):
        for xx in range(int(cx - 5), int(cx + 6)):
            d = math.hypot(xx + .5 - cx, yy + .5 - cy)
            if d <= r:
                s.put(xx, yy, E)
            elif d <= r + .9:
                s.put(xx, yy, C if state == "wide" else C2)
    gx, gy = int(cx), int(cy)
    if state == "blink":
        for yy in range(int(cy - 4), int(cy + 5)):
            for xx in range(int(cx - 4), int(cx + 5)):
                if math.hypot(xx + .5 - cx, yy + .5 - cy) <= r + .9:
                    s.put(xx, yy, LID2)
        for xx in range(int(cx - r), int(cx + r) + 1):
            s.put(xx, gy, E); s.put(xx, gy + 1, C2)
        return
    if state == "x":
        for k in range(-2, 3):
            s.put(gx + k, gy + k, C); s.put(gx + k, gy - k, C)
        return
    if state == "squint":
        for yy in range(int(cy - 5), gy):
            for xx in range(int(cx - 5), int(cx + 6)):
                if math.hypot(xx + .5 - cx, yy + .5 - cy) <= r + .9:
                    s.put(xx, yy, LID2)
        for xx in range(int(cx - r), int(cx + r) + 1):
            s.put(xx, gy, LID)
        s.put(gx + 1, gy + 1, W)
        return
    if state == "wide":
        s.put(gx - 1, gy - 1, W); s.put(gx + 1, gy + 1, W)
        return
    s.put(gx - 2, gy - 2, W); s.put(gx - 1, gy - 2, W); s.put(gx - 2, gy - 1, W); s.put(gx + 1, gy + 1, W)


def small_eye(s, x, y, state, ring=True):
    x, y = int(round(x)), int(round(y))
    if state in ("blink", "squint"):
        s.put(x - 1, y, E); s.put(x, y, E)
        return
    for dx, dy in ((-1, -1), (0, -1), (-1, 0), (0, 0)):
        s.put(x + dx, y + dy, E)
    s.put(x - 1, y - 1, W)
    if ring:
        s.put(x - 1, y + 1, C2); s.put(x, y + 1, C2)


# ---- animation definitions ----------------------------------------------------------------------
def P(**kw):
    return kw


WALL_TIPS = {("L", 0): (-23, 15), ("L", 1): (-23, 6), ("L", 2): (-23, -3), ("L", 3): (-22, -12)}
GRIP = {("L", 0): (-2, -24), ("R", 0): (2, -24), ("L", 1): (-5, -22), ("R", 1): (5, -22)}
HANG_DANGLE = [(120, 92), (150, 100), (195, 105), (210, 118)]
CURL = [(100, 30), (135, 60), (175, 95), (205, 125)]

ANIMS = [
    ("idle", 6, True, [P(plant=True), P(plant=True, by=.6, sy=.98, sx=1.01), P(plant=True, by=1.2, sy=.96, sx=1.02),
                       P(plant=True, by=.6, sy=.98, sx=1.01)]),
    ("blink", 10, False, [P(plant=True, eyes="blink"), P(plant=True, eyes="squint")]),
    ("cling", 6, True, [P(tips=WALL_TIPS, plant=True, bx=-2), P(tips=WALL_TIPS, plant=True, bx=-2, by=.6, sy=.98),
                        P(tips=WALL_TIPS, plant=True, bx=-2, by=1, sy=.97), P(tips=WALL_TIPS, plant=True, bx=-2, by=.6, sy=.98)]),
    ("crouch", 12, False, [P(plant=True, by=2, sy=.92, sx=1.04), P(plant=True, by=3.5, sy=.85, sx=1.08, eyes="squint")]),
    ("leap", 12, False, [P(by=-2, sy=1.12, sx=.92, eyes="wide", legs=[(100, 95), (115, 100), (135, 110), (150, 120)]),
                         P(by=-3, sy=1.06, sx=.96, eyes="wide", legs=[(110, 120), (130, 135), (150, 150), (170, 165)])]),
    ("air", 10, True, [P(by=-2, legs=[(130, 110), (160, 140), (190, 170), (215, 200)]),
                       P(by=-2, legs=[(124, 100), (152, 128), (183, 158), (208, 188)])]),
    ("land", 14, False, [P(plant=True, by=3, sy=.82, sx=1.12, eyes="squint",
                           tip_off={(k, i): ((-2 if k == "L" else 2), 0) for k in "LR" for i in range(4)}),
                         P(plant=True, by=1.5, sy=.93, sx=1.05), P(plant=True)]),
    ("hang", 6, True, [P(tips=GRIP, by=3, legs=[HANG_DANGLE[0], HANG_DANGLE[1], (195 + d, 105 + d), (210 + d, 118 + d)], knee_up=True)
                       for d in (0, 5, 8, 5)]),
    ("aim", 10, False, [P(tips=GRIP, by=3 + k * 2.5, sy=1 + k * .05, stretch=1 + k * .09, eyes="squint" if k else "open",
                          legs=[HANG_DANGLE[0], HANG_DANGLE[1], (200, 95 - k * 8), (215, 110 - k * 8)]) for k in range(3)]),
    ("struggle", 14, True, [P(tips={kk: (v[0], v[1] + j) for kk, v in WALL_TIPS.items()}, plant=True, bx=bx, by=j * .5,
                              eyes="squint", sweat=sw, palp=palp)
                            for bx, j, sw, palp in ((-3, 0, False, 95), (-1, 1, True, 105), (-3, 1, False, 95), (-1, 0, True, 85))]),
    ("hit", 14, False, [P(rot=r, by=-1, legs=CURL, eyes="x") for r in (0, 90, 180, 270)]),
    ("fall", 10, True, [P(by=4, eyes="wide", legs=[(235, 265), (215, 250), (200, 235), (190, 220)]),
                        P(by=4, eyes="wide", legs=[(225, 250), (205, 238), (192, 222), (182, 208)])]),
]

if __name__ == "__main__":
    out = sys.argv[1]; os.makedirs(out, exist_ok=True)
    meta = dict(frame_size=[N, N], animations=[], sheet="spider_all.png")
    allf = []; rows = []
    for name, fps, loop, poses in ANIMS:
        frames = [frame(p) for p in poses]
        save_png(strip(frames, N, N), N * len(frames), N, os.path.join(out, f"spider_{name}.png"))
        meta["animations"].append(dict(name=name, first=len(allf), count=len(frames), fps=fps, loop=loop,
                                       strip=f"spider_{name}.png"))
        allf += frames; rows.append(frames)
    save_png(strip(allf, N, N), N * len(allf), N, os.path.join(out, "spider_all.png"))
    json.dump(meta, open(os.path.join(out, "spider_anim.json"), "w"), indent=1)
    # preview: one row per animation on a night background
    cols = max(len(r) for r in rows); pv = {}
    for ry, frames in enumerate(rows):
        for cx in range(cols):
            for y in range(N):
                for x in range(N):
                    pv[(cx * N + x, ry * N + y)] = "#2b3442" if ((x // 6 + y // 6) % 2) else "#262e3b"
        for cx, col in enumerate(frames):
            for (x, y), c in col.items():
                pv[(cx * N + x, ry * N + y)] = c
    save_png(pv, cols * N, len(rows) * N, os.path.join(out, "spider_preview.png"), scale=3)
    print("frames", len(allf), [(a["name"], a["count"]) for a in meta["animations"]])
