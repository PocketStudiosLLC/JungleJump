"""Mock in-game screens for every biome (day + night) to check palettes and art together.

    python3 tools/art/gen_biome_preview.py   ->  assets/pixel/biomes/preview_night.png, preview_day.png
"""
import json, os, sys
sys.path.insert(0, os.path.dirname(__file__))
from biome_kit import read_png, flip_x
from pixel_kit import save_png

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, "..", ".."))
BIO = os.path.join(ROOT, "assets", "pixel", "biomes")
ORDER = ["jungle", "mushroom", "ruins", "cave", "crystal", "desert", "hive", "storm", "sky", "starfall"]
W, H, WALL = 240, 300, 36


def rgb(c):
    return tuple(int(c[k:k + 2], 16) for k in (1, 3, 5)), (int(c[7:9], 16) / 255 if len(c) == 9 else 1.0)


def hexc(t):
    return "#%02x%02x%02x" % tuple(max(0, min(255, int(round(v)))) for v in t)


class Canvas:
    def __init__(self, top, bot):
        a, _ = rgb(top); b, _ = rgb(bot)
        self.px = {(x, y): tuple(a[i] + (b[i] - a[i]) * y / (H - 1) for i in range(3)) for y in range(H) for x in range(W)}

    def blit(self, col, ox, oy, tint=None, alpha=1.0, w=None, h=None, tile_y=False, flip=False):
        t = rgb(tint)[0] if tint else (255, 255, 255)
        for (x, y), c in col.items():
            ys = [y + oy] if not tile_y else range(y + oy - h * 4, H, h)
            for yy in ys:
                X = ox + x
                if 0 <= X < W and 0 <= yy < H:
                    (r, g, b), a = rgb(c)
                    a *= alpha
                    src = (r * t[0] / 255, g * t[1] / 255, b * t[2] / 255)
                    d = self.px[(X, yy)]
                    self.px[(X, yy)] = tuple(d[i] * (1 - a) + src[i] * a for i in range(3))

    def col(self):
        return {p: hexc(v) for p, v in self.px.items()}


def load(bdir, f):
    p = os.path.normpath(os.path.join(bdir, f))
    return read_png(p) if os.path.exists(p) else (None, 0, 0)


def first_frame(bdir, info, role):
    if role not in info["roles"]:
        return None, 0, 0
    col, w, h = load(bdir, info["roles"][role])
    if col is None:
        return None, 0, 0
    if role in info.get("anims", {}):
        fw, fh = json.load(open(os.path.join(bdir, info["anims"][role])))["frame_size"]
        col = {p: c for p, c in col.items() if p[0] < fw}
        w, h = fw, fh
    return col, w, h


def scene(bid, mode):
    bdir = os.path.join(BIO, bid)
    info = json.load(open(os.path.join(bdir, "biome.json")))
    P = info["palettes"][mode]
    cv = Canvas(P["bg_top"], P["bg_bot"])
    for layer, a, off in (("bg_far", .55, 0), ("bg_mid", .8, 90)):
        col, w, h = load(bdir, info["roles"][layer])
        if col:
            cv.blit({(x, y): c for (x, y), c in col.items() if (y - off) % h < H or True}, 0, -off, P[layer[3:]], a)
    tint = P["tint"]
    wall, ww, wh = load(bdir, info["roles"]["wall"])
    cv.blit({(x - (ww - WALL), y): c for (x, y), c in wall.items() if x >= ww - WALL}, 0, 0, tint, w=ww, h=wh, tile_y=True)
    rw = flip_x(wall, ww)
    cv.blit({(x, y): c for (x, y), c in rw.items() if x < WALL}, W - WALL, 0, tint, w=ww, h=wh, tile_y=True)

    def put(role, x, y, flip=False, right=False):
        col, w, h = first_frame(bdir, info, role)
        if col is None:
            return
        if flip:
            col = flip_x(col, w)
        cv.blit(col, x - (w if right else 0), y, tint)
    put("boss", W // 2 - 32, 6)
    put("bounce", WALL, 120)
    put("fling", W - WALL, 190, flip=True, right=True)
    put("wall_spike", WALL, 230)
    put("slick", W - WALL - 18, 90, flip=True)
    for r in ("patrol", "diver", "swarm_unit"):
        col, w, h = first_frame(bdir, info, r)
        if col:
            put(r, 120, 150); break
    put("drop", 150, 76)
    sw, s_w, s_h = first_frame(bdir, info, "swing_tile")
    if sw:
        for k in range(3):
            cv.blit(sw, 160, 100 + k * s_h, tint)
        put("swing_anchor", 154, 92)
    spider, sw_, sh_ = read_png(os.path.join(ROOT, "spider", "spider_velvet_pixel.png"))
    cv.blit(spider, WALL - 4, 250 - sh_ // 2, None)
    near, nw, nh = load(bdir, info["roles"]["bg_near"])
    if near:
        cv.blit(near, 0, -40, P["near"], .95)
    out = cv.col()
    # label strip: biome name as coloured bar + palette swatches
    for i, k in enumerate(("bg_top", "bg_bot", "tint", "far", "mid", "near")):
        for y in range(H - 8, H):
            for x in range(i * 10 + 2, i * 10 + 10):
                out[(x, y)] = P[k][:7]
    return out


def main():
    for mode in ("night", "day"):
        sheet = {}
        cols = 5
        for i, b in enumerate(ORDER):
            sc = scene(b, mode)
            ox, oy = (i % cols) * (W + 6), (i // cols) * (H + 6)
            for (x, y), c in sc.items():
                sheet[(x + ox, y + oy)] = c
        save_png(sheet, cols * (W + 6), 2 * (H + 6), os.path.join(BIO, f"preview_{mode}.png"))
        print("wrote", mode)


if __name__ == "__main__":
    main()
