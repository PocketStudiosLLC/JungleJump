"""Biome art (spec §16). One function per biome; shared builders live in biome_kit.py.

    python3 tools/art/gen_biomes.py                # all biomes
    python3 tools/art/gen_biomes.py mushroom ruins # some
Writes assets/pixel/biomes/<id>/ (role-named PNGs, *_anim.json, biome.json) and
tools/art/_layers/<id>_*.png (one PNG per Pixelorama layer, used to build <id>.pxo).
"""
import json, math, os, random, sys
sys.path.insert(0, os.path.dirname(__file__))
from pixel_kit import K, Mat, Spr, ellipse_pts, capsule_pts, save_png, strip
from biome_kit import *          # noqa: F401,F403
import biome_kit as bk

HERE = os.path.dirname(os.path.abspath(__file__))
PROJ = os.path.normpath(os.path.join(HERE, "..", ".."))
BIOMES = os.path.join(PROJ, "assets", "pixel", "biomes")
LAYERS = os.path.join(HERE, "_layers")

LAYER_NAMES = ["Backdrop", "Walls", "Helpers", "Hazards", "Creatures", "FX"]


class Biome:
    def __init__(self, bid, name, frm):
        self.id, self.name, self.frm = bid, name, frm
        self.dir = os.path.join(BIOMES, bid)
        os.makedirs(self.dir, exist_ok=True)
        self.items = []          # (layer, file, col, w, h)
        self.roles = {}
        self.anims = {}
        self.notes = {}
        self.palettes = {}

    def put(self, layer, role, col, w, h, file=None):
        f = file or role + ".png"
        save_png(col, w, h, os.path.join(self.dir, f))
        self.items.append((layer, f, col, w, h))
        self.roles[role] = f
        return col

    def anim(self, layer, role, frames, w, h, anims=None, fps=8):
        """frames: list of col dicts. anims: [(name, first, count, fps, loop)] over those frames."""
        f = role + ".png"
        sc = strip(frames, w, h)
        save_png(sc, w * len(frames), h, os.path.join(self.dir, f))
        self.items.append((layer, f, sc, w * len(frames), h))
        self.roles[role] = f
        anims = anims or [("idle", 0, len(frames), fps, True)]
        out = []
        for name, first, count, afps, loop in anims:
            sub = strip(frames[first:first + count], w, h)
            sf = f"{role}_{name}.png"
            save_png(sub, w * count, h, os.path.join(self.dir, sf))
            out.append({"name": name, "first": first, "count": count, "fps": afps, "loop": loop, "strip": sf})
        json.dump({"frame_size": [w, h], "animations": out}, open(os.path.join(self.dir, f"{role}_anim.json"), "w"), indent=1)
        self.anims[role] = f"{role}_anim.json"

    def backdrop(self, cfg, seed=11):
        bk.backdrop_layers(self.dir, cfg, seed)
        for n in ("far", "mid", "near"):
            col, w, h = read_png(os.path.join(self.dir, f"bg_{n}.png"))
            self.items.append(("Backdrop", f"bg_{n}.png", col, w, h))
            self.roles[f"bg_{n}"] = f"bg_{n}.png"

    def finish(self, to_m):
        info = {"id": self.id, "name": self.name, "from_m": self.frm, "to_m": to_m, "palettes": self.palettes,
                "roles": self.roles, "anims": self.anims, "notes": self.notes}
        json.dump(info, open(os.path.join(self.dir, "biome.json"), "w"), indent=1)
        self.layers()

    def layers(self):
        """Pack everything onto one canvas: backdrops across the top, sprites shelf-packed below."""
        W = 720
        pos = {}
        x = y = 0
        for layer, f, col, w, h in self.items:
            if layer == "Backdrop":
                pos[f] = (x, 0); x += w
        y0 = 644; x = 0; shelf = 0
        for layer, f, col, w, h in self.items:
            if layer == "Backdrop":
                continue
            if x + w > W:
                x = 0; y0 += shelf + 4; shelf = 0
            pos[f] = (x, y0); x += w + 4; shelf = max(shelf, h)
        H = y0 + shelf + 4
        os.makedirs(LAYERS, exist_ok=True)
        open(os.path.join(LAYERS, ".gdignore"), "w").close()
        per = {n: {} for n in LAYER_NAMES}
        for layer, f, col, w, h in self.items:
            ox, oy = pos[f]
            for (px, py), c in col.items():
                if 0 <= px < w and 0 <= py < h:
                    per[layer][(px + ox, py + oy)] = c
        for n in LAYER_NAMES:
            save_png(per[n], W, H, os.path.join(LAYERS, f"{self.id}_{n}.png"))
        json.dump({"size": [W, H], "sprites": {f: list(p) for f, p in pos.items()}},
                  open(os.path.join(self.dir, "pxo_layout.json"), "w"), indent=1)


def pal(bg_top, bg_bot, tint, far, mid, near, dark=0.0, rain=0.0, stars=0.0, rim="#8ff4ff"):
    return {"bg_top": bg_top, "bg_bot": bg_bot, "tint": tint, "far": far, "mid": mid, "near": near,
            "dark": dark, "rain": rain, "stars": stars, "rim": rim}


def gateway(kind, M, accent, glow=None, seed=13):
    """48x48 decorative clump on the left wall at a biome seam."""
    rng = random.Random(seed)
    s = Spr(48, 48)
    if kind == "caps_side":
        for (y, ln, r) in ((10, 30, 9), (24, 40, 11), (38, 24, 8)):
            s.capsule("stem", accent, (0, y + 3), (ln * .55, y + 1), 2.5, 2)
            s.poly("cap", M, dome_pts(ln * .55, y + 1, r, r * .65))
    else:
        for k in range(3):
            s.polys(kind, M if k != 1 else accent, shape_polys(kind, 6 + k * 6, 12 + k * 13, 14 - k * 2, rng, 1))
    col = s.render()
    if glow:
        for p, c in list(col.items()):
            if c == M.light and rng.random() < .3:
                col[p] = glow
    return col, 48, 48


def frames_of(fn, n=2, **kw):
    out = []
    for f in range(n):
        col, w, h = fn(f, **kw)
        out.append(col)
    return out, w, h


def fit(frames, w, h, W, H):
    """Centre frames of size w x h inside W x H (for strips that need a common size)."""
    ox, oy = (W - w) // 2, (H - h) // 2
    return [shift(c, ox, oy) for c in frames]


# =================================================================== 2. Mushroom Forest
def mushroom():
    B = Biome("mushroom", "Mushroom Forest", 500)
    STALK = [Mat("#0c0814", "#1e1830", "#2c2442", "#40365c", "#b89cff"),
             Mat("#0c0814", "#221a36", "#32284c", "#473c66", "#c8b0ff")]
    GLOW = "#7cf0e0"

    def deco(col, rng):
        for _ in range(9):                         # bioluminescent freckles
            x, y = rng.randint(2, 43), rng.randint(0, 95)
            col[(x, y)] = GLOW
            if rng.random() < .5:
                col[(x + 1, y)] = "#3aa8a0"
        y = 70                                     # the stalk's ring scar (annulus)
        for x in range(46):
            col[(x, y)] = "#c8b0ff" if x % 5 else "#8a74c8"
            col[(x, y + 1)] = "#473c66"
            col[(x, y + 2)] = K if (x * 7) % 5 else "#1e1830"
        for _ in range(3):                         # mycelium threads
            x, y = rng.randint(0, 40), rng.randint(0, 95)
            for k in range(rng.randint(6, 14)):
                col[((x + k) % 46, (y + int(1.5 * math.sin(k * .8))) % 96)] = "#8a78a4"
    wall = wall_tile("fibers", STALK, "#08060e", "#4a3a64", "#b89cff", seed=21, params={"w": (4, 7), "len": (40, 90)}, deco=deco)
    B.put("Walls", "wall", wall, 48, 96)
    bark, _, _ = read_png(os.path.join(PROJ, "assets", "pixel", "bark_wall_tile.png"))
    B.put("Walls", "wall_transition", transition_tile(bark, wall, tendril="#8a78a4"), 48, 96)
    B.put("Walls", "crumble", crumble_block(wall, "#c8b0ff"), 48, 48)
    B.backdrop({"far": {"pillars": (6, 5, 9, "mushroom"), "blobs": ("cap", 8, 10)},
                "mid": {"pillars": (3, 11, 15, "mushroom"), "hangs": ("beads", 6)},
                "near": {"edge": ("caps_side", 7, 40)}})

    CAP = Mat("#1a0820", "#4a1a5a", "#8a3aa8", "#c070e0", "#ffc8ff")
    B.put("Helpers", "bounce", *bounce_sprite("cap", CAP, "#ffe0ff", "#ff9af0"))
    GILL = Mat("#140c1c", "#3a2a4a", "#6a5684", "#9a86b8", "#e0d0ff")
    s = Spr(64, 22)                                # stiff side-stalk with a small cap at the tip
    s.capsule("stalk", GILL, (-2, 13), (54, 12), 4.2, 3)
    s.poly("cap", CAP, dome_pts(54, 12, 9, 7, flat=2))
    col = s.render()
    for x in range(6, 48, 8):
        col[(x, 13)] = GILL.shadow
    for p in [(51, 7), (56, 8), (54, 10)]:
        col[p] = "#ffe0ff"
    B.put("Helpers", "fling", col, 64, 22)
    MYC = Mat("#1c1626", "#5a4a6a", "#a898b8", "#d8ccec", "#ffffff")
    TEAL = Mat("#061418", "#0f3a44", "#1c7a86", "#4fd0d4", "#c0fff8")
    B.put("Helpers", "swing_tile", *swing_tile("strand", MYC, accent=TEAL))
    B.put("Helpers", "swing_anchor", *anchor_sprite("caps", CAP, MYC, "#ff9af0"))

    # NEW: puffball (2 frames: rest, squashed + puff)
    PUFF = Mat("#2a1e14", "#6a5440", "#a8906c", "#d8c49a", "#fff4d0")
    fr = []
    for f in range(2):
        s = Spr(32, 28)
        s.capsule("root", MYC, (-2, 24), (8, 22), 2.5, 2)
        ry = 9 if f == 0 else 6.5
        s.fuzzy("ball", PUFF, 15, 26 - ry - 1, 11 if f == 0 else 12.5, ry, .14, 9, .6)
        col = s.render()
        for p in [(10, 14 if f == 0 else 17), (15, 12 if f == 0 else 16), (20, 15 if f == 0 else 18), (13, 19), (18, 20)]:
            if col.get(p) not in (None, K):
                col[p] = PUFF.light
        top = int(26 - ry * 2 - 1)
        col[(15, top + 1)] = K; col[(16, top + 1)] = K
        if f == 1:
            for k, (dx, dy) in enumerate([(0, -3), (-2, -5), (2, -6), (0, -8), (-1, -10), (1, -11)]):
                col[(15 + dx, top + dy)] = "#fff4d0" if k % 2 else "#d8c49a"
        fr.append(col)
    B.anim("Helpers", "new_puffball", fr, 32, 28, [("idle", 0, 1, 1, True), ("puff", 1, 1, 10, False)])
    B.notes["new_puffball"] = "Puffball (bounce variant): landing on it plays 'puff' and launches the spider straight up, no aim."

    SLIME = Mat("#2a2006", "#7a6010", "#c8a018", "#f0d040", "#fff8a0")
    B.put("Hazards", "slick", *slick_sprite(SLIME, "#fffbe0"))
    CORAL = Mat("#2a0c06", "#7a2a14", "#c8502a", "#f08a4a", "#ffd0a0")
    B.put("Hazards", "wall_spike", *spike_sprite("coral", CORAL))
    SPORECAP = Mat("#2a0c2a", "#4a1a4a", "#7a2a78", "#b448a8", "#ffb6f0")
    B.put("Hazards", "drop", *drop_sprite("chunk", SPORECAP, accent="#ffd0f6"))

    BEETLE = Mat("#07070c", "#1a1430", "#2e2450", "#4a3c7a", "#a890ff")
    fr, w, h = frames_of(bug, 2, shell=BEETLE, horn=Mat("#07070c", "#2a2040", "#4a3c6a", "#6a5a96", "#d8c8ff"), glow="#7cf0e0")
    B.anim("Creatures", "patrol", fr, w, h, fps=10)
    LUNA = Mat("#0e2418", "#3a7a58", "#7cc8a0", "#b8f0d0", "#f0fff8")
    FUZZ = Mat("#3a3a48", "#a8a8b8", "#e0e0ec", "#f8f8ff", "#ffffff")
    fr, w, h = frames_of(moth, 2, wing=LUNA, body=FUZZ, spot="#d8a838")
    B.anim("Creatures", "taxi", fr, w, h, fps=8)

    # boss: Puffball Toad (front view) idle0, idle1, windup (throat puff), attack (tongue)
    SKIN = Mat("#10140a", "#2a3418", "#4a5a26", "#728a3a", "#d8f08a")
    BELLY = Mat("#2a2414", "#6a5a3a", "#a8946a", "#d8c89a", "#fff4d0")
    SAC = Mat("#2a1430", "#8a4a8a", "#d08ad0", "#f4c0f0", "#ffffff")
    fr = []
    for st in ("idle0", "idle1", "wind", "attack"):
        s = Spr(64, 56)
        sq = 1 if st == "idle1" else 0
        s.capsule("leg", SKIN, (14, 40), (8, 50), 4, 3)
        s.capsule("leg", SKIN, (50, 40), (56, 50), 4, 3)
        s.fuzzy("body", SKIN, 32, 30 + sq, 25, 16 - sq, .08, 14, .3)
        s.ellipse("belly", BELLY, 32, 39 + sq, 14, 7, noseam=True)
        if st == "wind":
            s.ellipse("sac", SAC, 32, 43, 12, 9)
        for ex in (18, 46):
            s.poly("eyebump", SKIN, dome_pts(ex, 20 + sq, 8, 8, flat=3))
        if st == "attack":
            s.poly("mouth", Mat("#1a0408", "#3a0812", "#5a1020", "#7a1a2c", "#ff8aa0"), [(14, 33), (50, 33), (44, 42), (32, 45), (20, 42)])
            s.capsule("tongue", Mat("#3a0818", "#a02848", "#e0507a", "#ff8ab0", "#ffd0e0"), (32, 38), (32, 55), 3.5, 4.5)
        col = s.render()
        for ex in (18, 46):
            eye(col, ex, 18 + sq, 4.2, "#f2c14e")
        if st != "attack":
            for x in range(14, 51):
                col[(x, int(33 + sq + 2.5 * math.sin(math.pi * (x - 14) / 36)))] = K
        for p in [(10, 26), (13, 22), (52, 24), (55, 28), (24, 25), (40, 24), (30, 23), (8, 32), (57, 33)]:
            col[(p[0], p[1] + sq)] = "#7cf0e0" if st != "wind" else "#ffffff"
        for x in (6, 9, 12, 52, 55, 58):          # toes
            col[(x, 52)] = SKIN.light; col[(x, 53)] = K
        fr.append(col)
    B.anim("Creatures", "boss", fr, 64, 56, [("idle", 0, 2, 3, True), ("windup", 2, 1, 1, False), ("attack", 3, 1, 1, False)])
    tongue = Spr(10, 8, wrap_y=True)
    tongue.rect("t", Mat("#3a0818", "#a02848", "#e0507a", "#ff8ab0", "#ffd0e0"), 2, -1, 8, 9, noband=True, norim=True)
    B.put("Creatures", "boss_tongue_tile", tongue.render(), 10, 8)
    B.notes["boss"] = "Puffball Toad: sits at the top of the screen. 'windup' = throat puff before spitting spores (reuse the spore shot); 'attack' = tongue lash, extend boss_tongue_tile (tiles in y) down one lane."

    fr, w, h = fx_ambient("#7cf0e0", "spore")
    B.anim("FX", "fx_ambient", fr, w, h, fps=4)
    B.put("FX", "gateway", *gateway("caps_side", CAP, MYC, "#ff9af0"))

    B.palettes = {
        "night": pal("#0a0618", "#24123a", "#d8c8f4", "#2a1848", "#3a2060", "#0c0614", stars=.2),
        "day": pal("#f6d7b0", "#e8a6a0", "#fff2e6", "#d89a8c", "#b86e78", "#3a1c28", rim="#ffe9a8"),
    }
    B.notes["walls"] = "Giant mushroom stalks; ring scar every 96 px; cyan freckles glow (good PointLight2D spots)."
    B.finish(1000)



def prev_wall(bid):
    return read_png(os.path.join(BIOMES, bid, "wall.png"))[0]


def frames_list(fn, states, **kw):
    out = []
    for st in states:
        col, w, h = fn(st, **kw)
        out.append(col)
    return out, w, h


def recolor(col, mapping):
    return {p: mapping.get(c, c) for p, c in col.items()}


def boss_glow(col, frm, to):
    return {p: (to if c == frm else c) for p, c in col.items()}


# =================================================================== 3. Ancient Ruins
def ruins():
    B = Biome("ruins", "Ancient Ruins", 1000)
    ST = [Mat("#0a0c14", "#1c2232", "#2c3448", "#404a62", "#9ab0d8"), Mat("#0a0c14", "#20263a", "#323a52", "#48526e", "#a8bce0")]
    GOLD = "#f2c14e"

    def deco(col, rng):
        gx, gy = 14, 26                                   # one glyph panel per tile
        for p in [(0, 0), (1, 0), (2, 0), (0, 1), (2, 1), (0, 2), (1, 2), (2, 2), (1, 3), (4, 0), (4, 1), (4, 2), (5, 2), (6, 2), (6, 1), (6, 0), (8, 1), (9, 0), (9, 2), (10, 1)]:
            col[(gx + p[0] * 1, gy + p[1] * 2)] = GOLD
            col[(gx + p[0], gy + p[1] * 2 + 1)] = "#8a6a1e"
        for _ in range(2):                                # roots
            x, y = rng.randint(2, 40), rng.randint(0, 95)
            for k in range(rng.randint(10, 22)):
                xx = (x + int(2 * math.sin(k * .4))) % 46
                col[(xx, (y + k) % 96)] = "#2f5a3a"; col[((xx + 1) % 46, (y + k) % 96)] = K
    wall = wall_tile("bricks", ST, "#06070c", "#4a5670", "#9ab0d8", seed=31, deco=deco)
    B.put("Walls", "wall", wall, 48, 96)
    B.put("Walls", "wall_transition", transition_tile(prev_wall("mushroom"), wall, tendril="#2f5a3a"), 48, 96)
    B.put("Walls", "crumble", crumble_block(wall, "#8a96b8"), 48, 48)
    B.backdrop({"far": {"pillars": (6, 8, 14, "segmented"), "blobs": ("rubble", 8, 12)},
                "mid": {"pillars": (3, 14, 20, "segmented"), "hangs": ("chain", 5)},
                "near": {"edge": ("rocks_side", 7, 34)}})
    STONE = Mat("#0a0c14", "#2a3246", "#46506a", "#66728e", "#c0d0f0")
    B.put("Helpers", "bounce", *bounce_sprite("pad", STONE, GOLD, GOLD))
    B.put("Helpers", "fling", *fling_sprite("slab", STONE, accent=Mat("#1a1206", "#5a4210", "#a07a20", "#d8a838", "#fff0a0"), glow=GOLD))
    IRON = Mat("#0a0a0e", "#2a2a34", "#4a4a58", "#7a7a8a", "#d0d0e0")
    B.put("Helpers", "swing_tile", *swing_tile("chain", IRON))
    B.put("Helpers", "swing_anchor", *anchor_sprite("block", STONE, IRON, GOLD))
    BRONZE = Mat("#1a0e04", "#5a3a12", "#8a5a22", "#c08a3a", "#ffe0a0")
    B.put("Hazards", "wall_spike", *spike_sprite("shard", BRONZE, accent=IRON))
    MOSS = Mat("#04140e", "#0c3a2a", "#146048", "#2a8a64", "#8ae8b8")
    B.put("Hazards", "slick", *slick_sprite(MOSS, "#c8ffe8", drips=False))
    B.put("Hazards", "drop", *drop_sprite("rock", STONE, accent="#8a96b8"))
    B.put("Hazards", "lurker_pocket", *pocket(STONE, eyes=GOLD))
    COBRA = Mat("#0a0a06", "#3a3008", "#7a6418", "#c8a838", "#fff0a0")
    fr = [segmented("cobra", COBRA, "#fff0a0", frame=f, eye_col="#ff4d6d")[0] for f in range(2)]
    B.anim("Hazards", "lurker_lunge", fr, 46, 22, fps=8)
    # NEW dart trap: carved face in the wall (2 frames: idle, glowing before a shot) + dart
    fr = []
    for f in range(2):
        s = Spr(18, 26)
        s.poly("face", STONE, [(-1, 1), (14, 2), (17, 6), (17, 22), (14, 25), (-1, 25)])
        col = s.render()
        for x in range(9, 17):
            col[(x, 13)] = K; col[(x, 14)] = (GOLD if f else "#1a1a24") if 10 < x < 16 else K
        for p in [(11, 6), (14, 6)]:
            col[p] = GOLD if f else "#5a6278"
        for x in range(9, 17):
            col[(x, 19)] = "#2c3448"
        fr.append(col)
    B.anim("Hazards", "shooter", fr, 18, 26, [("idle", 0, 1, 1, True), ("warn", 1, 1, 1, False)])
    s = Spr(14, 6)
    s.poly("shaft", BRONZE, [(0, 2), (10, 2), (10, 4), (0, 4)], noband=True)
    s.poly("tip", IRON, [(9, 1), (13, 3), (9, 5)])
    col = s.render()
    col.update({(0, 1): "#c84a4a", (1, 1): "#c84a4a", (0, 5): "#c84a4a", (1, 5): "#c84a4a"})
    B.put("Hazards", "shot", col, 14, 6)
    B.notes["shooter"] = "NEW dart trap: a wall slot. 'warn' glows ~0.5 s, then a shot.png dart flies horizontally across the gap."
    # boss: Stone Guardian head
    fr = []
    for st in ("idle0", "idle1", "wind", "attack"):
        s = Spr(64, 56)
        s.poly("head", STONE, [(8, 6), (56, 6), (60, 14), (58, 50), (6, 50), (4, 14)])
        s.poly("brow", ST[1], [(8, 16), (56, 16), (54, 22), (10, 22)])
        s.poly("crown", Mat("#1a1206", "#5a4210", "#a07a20", "#d8a838", "#fff0a0"), [(14, 6), (18, 0), (24, 4), (32, -1), (40, 4), (46, 0), (50, 6)])
        s.poly("nose", ST[1], [(29, 24), (35, 24), (37, 34), (27, 34)])
        if st == "attack":
            s.rect("mouth", Mat("#020203", "#06070c", "#0a0c14", "#1c2232", "#404a62"), 18, 38, 46, 48)
        col = s.render()
        e = {"idle0": "#5a6278", "idle1": "#8a6a1e", "wind": GOLD, "attack": "#ffffff"}[st]
        for ex in (20, 44):
            for dx in range(-4, 5):
                for dy in (-1, 0, 1):
                    col[(ex + dx, 27 + dy)] = K if abs(dx) == 4 or dy == -1 else e
        if st != "attack":
            for x in range(18, 47):
                col[(x, 42)] = K
            for x in range(20, 46, 4):
                col[(x, 43)] = "#2c3448"
        if st == "wind":
            for p in [(12, 30), (13, 31), (13, 32), (14, 33), (50, 34), (51, 35), (51, 36), (30, 12), (31, 13)]:
                col[p] = GOLD
        for p in [(6, 40), (7, 41), (8, 41), (57, 44), (56, 45)]:
            col[p] = "#2f5a3a"
        fr.append(col)
    B.anim("Creatures", "boss", fr, 64, 56, [("idle", 0, 2, 2, True), ("windup", 2, 1, 1, False), ("attack", 3, 1, 1, False)])
    s = Spr(20, 20)
    s.rect("block", STONE, 1, 1, 19, 19)
    col = s.render()
    for p in [(7, 8), (8, 8), (12, 8), (13, 8), (8, 12), (9, 13), (10, 13), (11, 12)]:
        col[p] = GOLD
    B.put("Creatures", "boss_projectile", col, 20, 20)
    B.notes["boss"] = "Stone Guardian: a carved head at the top. 'windup' = eyes blaze; 'attack' = mouth opens and drops boss_projectile blocks at the spider's X (drop warning first)."
    fr, w, h = fx_ambient("#d8c89a", "spore")
    B.anim("FX", "fx_ambient", fr, w, h, fps=3)
    B.put("FX", "gateway", *gateway("rubble", STONE, ST[1], GOLD))
    B.palettes = {"night": pal("#060a16", "#1a2438", "#c8d4f0", "#1a2440", "#243050", "#060810", stars=.25),
                  "day": pal("#f0dcb0", "#c8b088", "#fff4e0", "#c0a880", "#9a8460", "#2a2014", rim="#ffe9a8")}
    B.finish(1500)


# =================================================================== 4. Root Cave
def cave():
    B = Biome("cave", "Root Cave", 1500)
    RK = [Mat("#08080a", "#18161c", "#26222c", "#38323e", "#8a7aa0"), Mat("#08080a", "#1c1a20", "#2c2832", "#403a48", "#9a8ab0")]
    GLOW = "#7cf0e0"
    ROOT = Mat("#0e0804", "#2a1a0c", "#4a3018", "#6a4a28", "#c8a070")

    def deco(col, rng):
        for _ in range(3):
            x, y = rng.randint(2, 40), rng.randint(0, 95)
            for k in range(rng.randint(14, 30)):
                xx = (x + int(2.5 * math.sin(k * .3))) % 46
                col[(xx, (y + k) % 96)] = ROOT.mid; col[((xx + 1) % 46, (y + k) % 96)] = ROOT.dark
                if k % 7 == 0:
                    col[((xx - 1) % 46, (y + k) % 96)] = ROOT.light
        for _ in range(6):
            col[(rng.randint(2, 44), rng.randint(0, 95))] = GLOW
    wall = wall_tile("cobbles", RK, "#040406", "#3a3440", "#8a7aa0", seed=41, deco=deco)
    B.put("Walls", "wall", wall, 48, 96)
    B.put("Walls", "wall_transition", transition_tile(prev_wall("ruins"), wall, tendril=ROOT.mid), 48, 96)
    B.put("Walls", "crumble", crumble_block(wall, "#6a5a7a"), 48, 48)
    B.backdrop({"far": {"pillars": (4, 8, 16, "trunk"), "blobs": ("stalactite", 14, 8)},
                "mid": {"blobs": ("stalagmite", 8, 12), "hangs": ("beads", 9)},
                "near": {"edge": ("rocks_side", 8, 36)}})
    FUN = Mat("#06101a", "#123044", "#1e5a7a", "#3a90b8", "#c0ecff")
    B.put("Helpers", "bounce", *bounce_sprite("cap", FUN, "#e0f8ff", "#9ad8ff"))
    B.put("Helpers", "fling", *fling_sprite("root", ROOT))
    SILK = Mat("#1a1a22", "#6a6a78", "#b8b8c8", "#e0e0ec", "#ffffff")
    B.put("Helpers", "swing_tile", *swing_tile("beads", SILK, glow=GLOW))
    B.put("Helpers", "swing_anchor", *anchor_sprite("rock", RK[1], ROOT, GLOW))
    B.notes["swing_tile"] = "Glowworm thread: the beads glow; a PointLight2D along the thread lights the dark cave."
    B.put("Hazards", "wall_spike", *spike_sprite("shard", Mat("#060608", "#1c1a22", "#34303e", "#4e4858", "#a898c0")))
    WET = Mat("#04080e", "#0c1e30", "#16344e", "#24527a", "#a0d8ff")
    B.put("Hazards", "slick", *slick_sprite(WET, "#e0f4ff"))
    B.put("Hazards", "drop", *drop_sprite("icicle", RK[1]))
    B.put("Hazards", "lurker_pocket", *pocket(RK[1], eyes="#ff4d6d"))
    CENT = Mat("#140404", "#4a0c08", "#8a2010", "#c84a20", "#ffb080")
    fr = [segmented("centipede", CENT, "#ffd0a0", frame=f, eye_col="#ffd36b")[0] for f in range(2)]
    B.anim("Hazards", "lurker_lunge", fr, 46, 22, fps=10)
    FUR = Mat("#08060a", "#1e1622", "#342838", "#4c3c52", "#b8a0d0")
    MEM = Mat("#06040a", "#1a1024", "#2a1c3a", "#3e2a54", "#a080d0")
    fr, w, h = frames_of(bat, 2, fur=FUR, membrane=MEM)
    B.anim("Creatures", "patrol", fr, w, h, fps=10)
    fr, w, h = frames_of(bat, 2, fur=FUR, membrane=MEM, sc=1.25, eye_col="#ffd36b")
    B.anim("Creatures", "diver", fr, w, h, fps=12)
    BFUR = Mat("#140a04", "#4a2a12", "#7a4a22", "#a8703a", "#ffd0a0")
    BMEM = Mat("#0a0604", "#2a160c", "#4a2a16", "#6a4024", "#d8a070")
    fr, w, h = frames_of(bat, 2, fur=BFUR, membrane=BMEM, sc=1.1, eye_col="#2a1a0c", fruit=True)
    B.anim("Creatures", "taxi", fr, w, h, fps=8)
    BOSSF = Mat("#06040a", "#241a2c", "#3c2c48", "#5a4468", "#d0b0f0")
    fr = []
    for st, f in (("idle0", 0), ("idle1", 1), ("wind", 0), ("attack", 1)):
        col, w, h = bat(f, BOSSF, MEM, sc=2.0, eye_col="#ff4d6d" if st != "wind" else "#ffffff")
        if st == "wind":
            for dx in range(-3, 4):
                col[(44 + dx, 24)] = "#2a0612"
            for dx in (-2, 2):
                col[(44 + dx, 25)] = "#ffffff"
        fr.append(col)
    B.anim("Creatures", "boss", fr, w, h, [("idle", 0, 2, 8, True), ("windup", 2, 1, 1, False), ("attack", 3, 1, 1, False)])
    B.notes["boss"] = "Giant Bat: 'idle' flaps while swooping in figure-eights; 'windup' = screech (mouth open, eyes white), then it releases patrol bats; 'attack' = dive."
    fr, w, h = fx_ambient("#9ad8ff", "drip")
    B.anim("FX", "fx_ambient", fr, w, h, fps=6)
    B.put("FX", "gateway", *gateway("rocks_side", RK[1], ROOT, GLOW))
    B.palettes = {"night": pal("#020204", "#0c0a12", "#b0a8c8", "#100c18", "#18121f", "#020203", dark=.7),
                  "day": pal("#3a3428", "#141210", "#d8ccb0", "#2a241c", "#383024", "#0a0806", dark=.35, rim="#ffe9a8")}
    B.notes["walls"] = "Dark cave: the palette 'dark' value drives the darkness overlay; the firefly lantern matters here."
    B.finish(2000)


# =================================================================== 5. Crystal Cave
def crystal():
    B = Biome("crystal", "Crystal Cave", 2000)
    AME = Mat("#0e0618", "#2a1448", "#4a2478", "#7a44b0", "#e0b0ff")
    TEA = Mat("#04141a", "#0c3a48", "#147080", "#30b0c0", "#b0f8ff")
    ROS = Mat("#1a0612", "#4a1430", "#80305a", "#c05a8a", "#ffc0e0")

    def deco(col, rng):
        for _ in range(8):
            x, y = rng.randint(2, 43), rng.randint(1, 94)
            col[(x, y)] = "#e0b0ff"
            if rng.random() < .3:
                for d in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    col[(x + d[0], y + d[1])] = "#7a44b0"
    dim = lambda m: Mat(m.dark, m.dark, m.shadow, m.mid, m.light)     # wall one step darker than the objects
    wall = wall_tile("facets", [dim(AME), dim(AME), dim(AME), dim(TEA), dim(ROS)], K, "#4a2478", "#e0b0ff", seed=51, deco=deco)
    B.put("Walls", "wall", wall, 48, 96)
    B.put("Walls", "wall_transition", transition_tile(prev_wall("cave"), wall, tendril="#7a44b0"), 48, 96)
    B.put("Walls", "crumble", crumble_block(wall, "#ffffff"), 48, 48)
    B.backdrop({"far": {"blobs": ("crystal", 18, 12), "pillars": (3, 6, 10, "trunk")},
                "mid": {"blobs": ("crystal", 10, 20), "hangs": ("stars", 0)},
                "near": {"edge": ("shards_side", 8, 40)}})
    B.put("Helpers", "bounce", *bounce_sprite("crystal", TEA, ROS, "#ffffff"))
    B.put("Helpers", "fling", *fling_sprite("shard", AME, glow="#ffc0ff"))
    B.put("Helpers", "swing_tile", *swing_tile("stars", Mat("#1a1426", "#6a5a8a", "#b0a0d0", "#e0d8f8", "#ffffff"), glow="#ffc0e0"))
    B.put("Helpers", "swing_anchor", *anchor_sprite("crystal", AME, TEA, "#ffffff"))
    # NEW prism pickup (2 frames)
    fr = []
    for f in range(2):
        s = Spr(18, 20)
        s.poly("prism", Mat("#1a1426", "#5a7ab0", "#a0d0f0", "#e0f8ff", "#ffffff"), [(9, 1), (17, 17), (1, 17)])
        col = s.render()
        for k, c in enumerate(("#ff4d6d", "#f2c14e", "#7cf0a0", "#4ab0ff", "#b070ff")):
            col[(10 + k, 11 + (f + k) % 2)] = c
        col[(8, 5 + f)] = "#ffffff"
        fr.append(col)
    B.anim("Helpers", "new_prism", fr, 18, 20, fps=4)
    B.notes["new_prism"] = "NEW pickup: coins nearby glow and drift to the spider for 5 s."
    B.put("Hazards", "wall_spike", *spike_sprite("shard", AME, accent=ROS, glow="#ffc0ff"))
    # NEW growing crystals: 4 frames (retracted -> full); play forward, hold, reverse
    fr = []
    for f, k in enumerate((.15, .45, .75, 1.0)):
        s = Spr(18, 48)
        s.rect("base", AME, -2, 1, 3, 47, noband=True)
        for j, y in enumerate((6, 17, 28, 39)):
            ln = 2 + 14 * k; w = 3.6
            s.poly("spike", AME if j % 2 == 0 else ROS, [(-1, y - w), (ln * .7, y - w * .7), (ln + 1, y), (ln * .7, y + w * .7), (-1, y + w)])
        col = s.render()
        if f == 0:
            for y in (6, 17, 28, 39):
                col[(4, y)] = "#ffffff"
        fr.append(col)
    B.anim("Hazards", "new_grow_spike", fr, 18, 48, [("grow", 0, 4, 12, False)])
    B.notes["new_grow_spike"] = "NEW: spikes grow out on a timer. Frame 0 (sparkle) is the telegraph; play 'grow' forward, hold, then backward."
    # NEW light beam: emitter (2 frames) + beam tile (tiles in x) + telegraph shimmer tile
    fr = []
    for f in range(2):
        s = Spr(16, 16)
        s.poly("em", TEA, [(-1, 2), (8, 4), (15, 8), (8, 12), (-1, 14)])
        col = s.render()
        col[(12, 8)] = "#ffffff" if f else TEA.light
        col[(13, 8)] = "#ffffff" if f else TEA.mid
        fr.append(col)
    B.anim("Hazards", "new_beam_emitter", fr, 16, 16, [("idle", 0, 1, 1, True), ("fire", 1, 1, 1, False)])
    beam = {}
    for x in range(8):
        for y, c in ((0, "#7cf0e080"), (1, "#b0f8ff"), (2, "#ffffff"), (3, "#ffffff"), (4, "#b0f8ff"), (5, "#7cf0e080")):
            beam[(x, y + 1)] = c
    B.put("Hazards", "new_beam_tile", beam, 8, 8)
    B.put("Hazards", "new_beam_warn_tile", {(x, 4): "#b0f8ff" for x in range(0, 8, 3)}, 8, 8)
    B.notes["new_beam"] = "NEW light beam: two emitters face each other across the gap; warn tile shimmers ~0.8 s, then beam tile (tile in x) for ~0.6 s. Touch = hit."
    B.put("Hazards", "drop", *drop_sprite("icicle", AME, glow="#ffc0ff"))
    MITE = Mat("#04141a", "#0c3a48", "#147080", "#30b0c0", "#b0f8ff")
    fr, w, h = frames_of(bug, 2, shell=MITE, sc=.45, crystals=ROS, glow="#ffffff")
    B.anim("Creatures", "swarm_unit", fr, w, h, fps=14)
    s = Spr(28, 38)
    s.poly("geode", Mat("#0a0a0e", "#2a2832", "#4a4656", "#6a667a", "#b0aac8"), ellipse_pts(14, 19, 12, 17, .1, 6, 1, 40, False))
    col = s.render()
    for y in range(38):
        for x in range(28):
            d = math.hypot((x + .5 - 14) / 7, (y + .5 - 21) / 10)
            if d < 1:
                col[(x, y)] = AME.dark if d > .8 else (AME.light if (x + y) % 3 == 0 else AME.mid)
    for y in range(18, 25):
        for x in range(12, 17):
            col[(x, y)] = "#050508"
    B.put("Creatures", "swarm_home", col, 28, 38)
    GOL = Mat("#0a0a0e", "#2a2832", "#4a4656", "#6a667a", "#b0aac8")
    fr = []
    for st, f in (("idle0", 0), ("idle1", 1), ("wind", 0), ("attack", 1)):
        col, w, h = bug(f, GOL, sc=2.0, crystals=AME if st in ("idle0", "idle1") else TEA, glow="#e0b0ff", horn=TEA)
        if st == "wind":
            col = boss_glow(col, TEA.light, "#ffffff")
        if st == "attack":
            col = boss_glow(boss_glow(col, TEA.light, "#ffffff"), TEA.mid, "#b0f8ff")
        fr.append(col)
    B.anim("Creatures", "boss", fr, w, h, [("idle", 0, 2, 10, True), ("windup", 2, 1, 1, False), ("attack", 3, 1, 1, False)])
    B.notes["boss"] = "Crystal Golem Beetle: 'windup' = back crystals turn white; 'attack' = fires a light beam (use new_beam_tile across a lane)."
    fr, w, h = fx_ambient("#ffc0ff", "sparkle")
    B.anim("FX", "fx_ambient", fr, w, h, fps=5)
    B.put("FX", "gateway", *gateway("crystal", AME, TEA, "#ffffff"))
    B.palettes = {"night": pal("#08041a", "#1c0c38", "#e0c8ff", "#24104a", "#341a64", "#0a0418", stars=.1),
                  "day": pal("#c8b0f0", "#80c8e8", "#ffffff", "#9a80d0", "#7a5ab0", "#2a1848", rim="#ffe9a8")}
    B.finish(2500)


# =================================================================== 6. Desert Dunes & Sandstorm
def desert():
    B = Biome("desert", "Desert Dunes", 2500)
    SA = [Mat("#1a0c06", "#5a2e14", "#8a4a22", "#b8703a", "#ffd8a0"), Mat("#1a0c06", "#6a3a1a", "#a05a2a", "#c88448", "#ffe0b0"),
          Mat("#1a0c06", "#7a4a26", "#b8743a", "#dc9a5a", "#fff0c8")]

    def deco(col, rng):
        for _ in range(4):
            x, y = rng.randint(2, 42), rng.randint(0, 95)
            for k in range(rng.randint(5, 12)):
                col[(x + (k % 3 == 0), (y + k) % 96)] = "#3a1c0c"
    def deco2(col, rng):
        deco(col, rng)
        for _ in range(14):                              # pebbles in the layers
            x, y = rng.randint(1, 44), rng.randint(0, 95)
            col[(x, y)] = "#ffe0b0"; col[(x + 1, y)] = "#5a2e14"
    wall = wall_tile("strata", SA, "#1a0c06", "#c88448", "#ffd8a0", seed=61, params={"h": (3, 14), "wave": 2.6}, deco=deco2)
    B.put("Walls", "wall", wall, 48, 96)
    B.put("Walls", "wall_transition", transition_tile(prev_wall("crystal"), wall, tendril="#b8703a"), 48, 96)
    B.put("Walls", "crumble", crumble_block(wall, "#3a1c0c"), 48, 48)
    B.backdrop({"far": {"blobs": ("mesa", 9, 22)}, "mid": {"blobs": ("mesa", 5, 30), "hangs": ("strand", 3)},
                "near": {"edge": ("rocks_side", 7, 36)}})
    B.put("Helpers", "bounce", *bounce_sprite("flower", Mat("#2a0614", "#7a1a40", "#c83a6a", "#f070a0", "#ffd0e0"),
                                               Mat("#06140a", "#14402a", "#24704a", "#3aa068", "#b0f0c8"), "#fff4a0"))
    B.put("Helpers", "fling", *fling_sprite("slab", SA[1], accent=SA[2]))
    ROPE = Mat("#1a1006", "#5a4020", "#9a7440", "#c8a068", "#fff0c8")
    B.put("Helpers", "swing_tile", *swing_tile("rope", ROPE))
    B.put("Helpers", "swing_anchor", *anchor_sprite("rock", SA[0], Mat("#140a04", "#4a2a12", "#7a4a22", "#a8703a", "#ffd0a0")))
    # NEW dust devil (4 frames, 24x48)
    fr = []
    for f in range(4):
        col = {}
        for k in range(3):                       # three continuous strands of a funnel
            prev = None
            for y10 in range(0, 480):
                y = y10 / 10
                r = 2 + (48 - y) / 48 * 9
                a = (y * .35 + f * 1.6 + k * 2.1)
                p = (int(12 + r * math.cos(a)), int(y))
                front = math.sin(a) > 0
                if p != prev and (front or p not in col):
                    col[p] = ("#fff0c8" if k == 0 else "#f0d0a0") if front else "#b8803a90"
                prev = p
        for k in range(6):
            col[((k * 5 + f * 3) % 24, 46 - (k * 7 + f * 5) % 40)] = "#fff0c8"
        fr.append(col)
    B.anim("Helpers", "new_dust_devil", fr, 24, 48, fps=12)
    B.notes["new_dust_devil"] = "NEW helper: a vertical wind column; inside it the spider is lifted up. Stretch vertically as needed."
    B.put("Hazards", "wall_spike", *spike_sprite("cactus", Mat("#04140a", "#0e3a1e", "#1a6030", "#2e8a48", "#a8f0b8"), accent=Mat("#000", "#000", "#000", "#f4f0d0", "#fff")))
    B.put("Hazards", "slick", *slick_sprite(Mat("#2a1408", "#8a5a2a", "#c8904a", "#ecc078", "#fff0c8"), "#fff8e0", drips=False))
    B.put("Hazards", "drop", *drop_sprite("rock", SA[1], accent="#ffe0b0"))
    B.put("Hazards", "lurker_pocket", *pocket(SA[1], eyes="#ff4d6d"))
    SCORP = Mat("#140a02", "#4a2a08", "#8a5a14", "#c08a28", "#ffe090")
    fr = [segmented("scorpion", SCORP, "#ffe090", frame=f, eye_col="#ff4d6d", glow="#ff4d6d")[0] for f in range(2)]
    B.anim("Hazards", "lurker_lunge", fr, 46, 22, fps=8)
    VUL = Mat("#0a0604", "#2a1a10", "#46301e", "#664a30", "#d0b090")
    fr, w, h = frames_of(bird, 2, body=VUL, wing=Mat("#07070c", "#1a1410", "#2e2418", "#463826", "#b09070"),
                         belly=Mat("#2a1e14", "#6a5440", "#a8906c", "#d8c49a", "#fff4d0"), beak_col=Mat("#2a2414", "#8a7a50", "#c8b880", "#e8dca8", "#fff8e0"),
                         head=Mat("#2a0c0c", "#8a3a3a", "#c86a6a", "#f09a9a", "#ffd8d8"), sc=1.1, tail="short")
    B.anim("Creatures", "diver", fr, w, h, fps=6)
    # boss: Sand Worm (hole -> emerging -> full lunge)
    WORM = Mat("#1a0c06", "#5a3218", "#94582c", "#c88448", "#ffe0b0")
    fr = []
    full, W, H = segmented("worm", WORM, "#ffe0b0", length=80, H=30, frame=0)
    full2, _, _ = segmented("worm", WORM, "#ffe0b0", length=80, H=30, frame=1)
    hole, _, _ = pocket(SA[1], eyes="#ff4d6d")
    hole = shift(hole, 0, -1)
    crack = dict(hole)
    for p in [(22, 6), (23, 5), (24, 4), (22, 26), (23, 27), (25, 28), (3, 2), (2, 1)]:
        crack[p] = "#3a1c0c"
    fr = [hole, crack, over(hole, {p: c for p, c in full.items() if p[0] > 40}), full, full2]
    B.anim("Creatures", "boss", fr, W, H, [("idle", 0, 1, 1, True), ("windup", 1, 1, 1, False), ("attack", 2, 3, 10, False)])
    B.notes["boss"] = "Sand Worm: lives in a wall hole. 'windup' = cracks + rumble (~0.8 s); 'attack' = bursts across the gap (frame 1 = head only, frames 2-3 full body). Mirror for the right wall."
    fr, w, h = fx_ambient("#f0d0a0", "streak")
    B.anim("FX", "fx_ambient", fr, w, h, fps=10)
    B.notes["sandstorm"] = "Sandstorm waves: spawn many fx_ambient streaks moving sideways + a sand-coloured haze; wind pushes mid-air jumps."
    B.put("FX", "gateway", *gateway("rocks_side", SA[1], SA[2]))
    B.palettes = {"day": pal("#f8b060", "#f8e0a0", "#fff0d8", "#e09060", "#c07040", "#3a1c0c", rim="#ffe9a8"),
                  "night": pal("#060818", "#1c2048", "#c8c8f0", "#2a2a58", "#383870", "#08081a", stars=.6)}
    B.finish(3000)


# =================================================================== 7. Hive Hollow
def hive():
    B = Biome("hive", "Hive Hollow", 3000)
    WX = [Mat("#1a0c02", "#5a3006", "#9a5a0e", "#d89a20", "#ffe080"), Mat("#1a0c02", "#6a4010", "#b07a28", "#e0b050", "#fff0b0")]

    def deco(col, rng):
        for _ in range(5):
            x, y = rng.randint(3, 42), rng.randint(2, 93)
            for dx in (-1, 0, 1):
                for dy in (-1, 0, 1):
                    col[(x + dx, y + dy)] = "#ffb020" if (dx + dy) % 2 else "#ffd860"
    wall = wall_tile("honeycomb", WX, "#2a1404", "#d89a20", "#ffe080", seed=71, deco=deco)
    B.put("Walls", "wall", wall, 48, 96)
    B.put("Walls", "wall_transition", transition_tile(prev_wall("desert"), wall, tendril="#d89a20"), 48, 96)
    B.put("Walls", "crumble", crumble_block(wall, "#2a1404"), 48, 48)
    B.backdrop({"far": {"blobs": ("comb", 16, 14)}, "mid": {"blobs": ("comb", 8, 24), "hangs": ("strand", 6)},
                "near": {"edge": ("rocks_side", 7, 34)}})
    B.put("Helpers", "bounce", *bounce_sprite("flower", Mat("#2a2006", "#8a7010", "#d0b020", "#f8e050", "#fffbd0"),
                                               Mat("#06140a", "#14402a", "#24704a", "#3aa068", "#b0f0c8"), "#ff9a20"))
    B.put("Helpers", "fling", *fling_sprite("wax", WX[1], accent=Mat("#2a1404", "#8a4a08", "#d07a10", "#ffa830", "#ffe0a0")))
    SILK = Mat("#1a1a22", "#8a8a98", "#d0d0dc", "#f0f0f8", "#ffffff")
    B.put("Helpers", "swing_tile", *swing_tile("strand", SILK, accent=WX[0]))
    B.put("Helpers", "swing_anchor", *anchor_sprite("comb", WX[0], SILK, "#ffd860"))
    B.put("Hazards", "wall_spike", *spike_sprite("thorn", Mat("#07070c", "#1a1410", "#2e2418", "#463826", "#c8a070"), accent=Mat("#07070c", "#3a2a06", "#7a5a10", "#c8a020", "#ffe080")))
    HONEY = Mat("#2a1404", "#8a4a08", "#d07a10", "#ffa830", "#ffe0a0")
    B.put("Hazards", "slick", *slick_sprite(HONEY, "#fff4c0"))
    B.notes["slick"] = "NEW honey drip (slick variant): sticky, not slippery. Clinging is fine, but the next jump is shorter."
    B.put("Hazards", "drop", *drop_sprite("blob", HONEY, accent="#fff4c0"))
    BEE = Mat("#07070c", "#3a2a06", "#7a5a10", "#c8a020", "#ffe080")
    fr, w, h = frames_of(bug, 2, shell=BEE, sc=.45, stripes="#07070c", stinger=True)
    B.anim("Creatures", "swarm_unit", fr, w, h, fps=16)
    s = Spr(28, 38)
    s.polys("cells", WX[1], [hex_pts(14 + i * 6.5, 8 + j * 8 + (4 if i % 2 else 0), 4.2) for i in (-1, 0, 1) for j in range(4)])
    col = s.render()
    for p in [(14, 20), (14, 21), (13, 21), (15, 21)]:
        col[p] = "#050508"
    B.put("Creatures", "swarm_home", col, 28, 38)
    HOR = Mat("#07070c", "#3a1a06", "#8a3a0a", "#d06a14", "#ffc080")
    fr, w, h = frames_of(bug, 2, shell=HOR, sc=1.0, stripes="#07070c", stinger=True, glow="#ff4d6d")
    B.anim("Creatures", "diver", fr, w, h, fps=16)
    HUM = Mat("#04140a", "#0c3a24", "#147048", "#24a870", "#b0ffd8")
    fr, w, h = frames_of(bird, 2, body=HUM, wing=Mat("#04100c", "#14302a", "#245048", "#3a7a6a", "#c0f0e0"),
                         belly=Mat("#3a0610", "#a01830", "#e0304a", "#ff6a7a", "#ffd0d8"), beak_col=Mat("#07070c", "#1a1a20", "#2a2a34", "#44444e", "#a0a0b0"),
                         sc=.9, beak_len=12, tail="fork")
    B.anim("Creatures", "taxi", fr, w, h, fps=14)
    QUEEN = Mat("#07070c", "#4a2a04", "#9a5a08", "#e09a14", "#fff0a0")
    fr = []
    for st, f in (("idle0", 0), ("idle1", 1), ("wind", 0), ("attack", 1)):
        col, w, h = bug(f, QUEEN, sc=2.0, stripes="#07070c", stinger=True, crown=Mat("#2a1404", "#a06a10", "#f0b020", "#ffe060", "#ffffff"),
                        glow="#ff4d6d" if st != "wind" else "#ffffff")
        fr.append(col)
    B.anim("Creatures", "boss", fr, w, h, [("idle", 0, 2, 14, True), ("windup", 2, 1, 1, False), ("attack", 3, 1, 1, False)])
    B.notes["boss"] = "Hornet Queen: hovers at the top. 'windup' = eyes white, then drops honey blobs (drop.png) or sends a guard swarm."
    fr, w, h = fx_ambient("#ffe060", "spore")
    B.anim("FX", "fx_ambient", fr, w, h, fps=4)
    B.put("FX", "gateway", *gateway("comb", WX[0], WX[1], "#ffd860"))
    B.palettes = {"night": pal("#120802", "#3a1c06", "#ffd8a0", "#4a2a08", "#5a3410", "#140802"),
                  "day": pal("#ffd060", "#ff9a30", "#fff4d0", "#e0a040", "#c07a20", "#3a1c04", rim="#ffe9a8")}
    B.finish(3500)


# =================================================================== 8. Storm Cliffs
def storm():
    B = Biome("storm", "Storm Cliffs", 3500)
    BA = [Mat("#040406", "#101218", "#1c2028", "#2c323e", "#8aa0c0"), Mat("#040406", "#12141c", "#20242e", "#323846", "#9ab0d0")]

    def deco(col, rng):
        for _ in range(6):                               # wet streaks
            x, y = rng.randint(2, 44), rng.randint(0, 80)
            for k in range(rng.randint(4, 12)):
                col[(x, (y + k) % 96)] = "#6a8aa8" if k % 3 else "#a8c8e8"
    wall = wall_tile("columns", BA, "#020203", "#2c323e", "#8aa0c0", seed=81, params={"w": (7, 11), "len": (30, 60)}, deco=deco)
    B.put("Walls", "wall", wall, 48, 96)
    B.put("Walls", "wall_transition", transition_tile(prev_wall("hive"), wall, tendril="#2c323e"), 48, 96)
    B.put("Walls", "crumble", crumble_block(wall, "#6a8aa8"), 48, 48)
    B.backdrop({"far": {"pillars": (7, 8, 14, "segmented")}, "mid": {"pillars": (3, 14, 22, "trunk"), "hangs": ("strand", 7)},
                "near": {"edge": ("fronds", 7, 36)}})
    B.put("Helpers", "bounce", *bounce_sprite("flower", Mat("#0a0620", "#2a1a5a", "#4a3a9a", "#7a6ad0", "#d0c8ff"),
                                               Mat("#04100c", "#0c2a22", "#14443a", "#246656", "#a0ffe0"), "#8ff4ff"))
    B.put("Helpers", "fling", *fling_sprite("column", BA[1]))
    VINE = Mat("#04100c", "#0c2a22", "#14443a", "#246656", "#a0ffe0")
    B.put("Helpers", "swing_tile", *swing_tile("strand", VINE, accent=VINE))
    B.put("Helpers", "swing_anchor", *anchor_sprite("leaves", VINE, BA[1]))
    B.put("Hazards", "wall_spike", *spike_sprite("shard", BA[1], glow="#8aa0c0"))
    B.put("Hazards", "slick", *slick_sprite(Mat("#04080e", "#0c1e30", "#16344e", "#24527a", "#a0d8ff"), "#e0f4ff"))
    B.put("Hazards", "drop", *drop_sprite("rock", BA[1], accent="#6a8aa8"))
    PET = Mat("#07070c", "#1a1c24", "#2e3240", "#464c5e", "#b0b8d0")
    fr, w, h = frames_of(bird, 2, body=PET, wing=PET, belly=Mat("#3a3a48", "#a8a8b8", "#e0e0ec", "#f8f8ff", "#ffffff"),
                         beak_col=Mat("#07070c", "#1a1a20", "#2a2a34", "#44444e", "#a0a0b0"), sc=.8, tail="fork")
    B.anim("Creatures", "patrol", fr, w, h, fps=14)
    # NEW lightning: telegraph spark (2 frames 8x8) + bolt (3 frames 24x128)
    fr = [{(3, 3): "#ffffff", (4, 4): "#8ff4ff", (2, 4): "#8ff4ff", (3, 5): "#ffffff"},
          {(3, 3): "#ffffff", (1, 3): "#8ff4ff", (5, 3): "#8ff4ff", (3, 1): "#8ff4ff", (3, 5): "#8ff4ff", (2, 2): "#ffffff", (4, 4): "#ffffff"}]
    B.anim("Hazards", "new_lightning_spark", fr, 8, 8, fps=12)
    fr = []
    for f in range(3):
        rng = random.Random(90 + f)
        col = {}
        x = 12
        for y in range(128):
            if y % 6 == 0:
                x = max(4, min(19, x + rng.choice((-3, -2, 2, 3))))
            for dx in (-2, -1, 0, 1, 2):
                c = "#ffffff" if abs(dx) == 0 else "#c8f8ff" if abs(dx) == 1 else "#4a90d080"
                if f == 2 and abs(dx) == 2:
                    continue
                col[(x + dx, y)] = c
            if y % 23 == 11 and f < 2:
                for k in range(5):
                    col[(x + k + 1, y + k)] = "#c8f8ff"
        fr.append(col)
    B.anim("Hazards", "new_lightning", fr, 24, 128, [("strike", 0, 3, 16, False)])
    B.notes["new_lightning"] = "NEW lightning strike: new_lightning_spark crawls down the strike column (~1 s), then 'strike' plays across the column (stretch the bolt vertically). The whole screen flashes."
    TB = Mat("#04041a", "#14144a", "#26267a", "#3a3aa8", "#a0a8ff")
    YEL = Mat("#2a2006", "#a08010", "#f0c820", "#ffe860", "#ffffff")

    def bolts(col, sc, up):
        for k in range(6):
            x = int((17 + k * 1.2) * sc); y = int(((4 if up else 22) + (k % 2) * 2 + k) * sc * (1 if up else .9))
            if (x, y) in col:
                col[(x, y)] = YEL.mid
    fr = []
    for st, f in (("idle0", 0), ("idle1", 1), ("wind", 0), ("attack", 1)):
        col, w, h = bird(f, TB, TB, YEL, YEL, eye_ring="#8ff4ff" if st != "wind" else "#ffffff", sc=1.8, crest=YEL, tail="long", extra=bolts)
        if st == "attack":
            col = boss_glow(col, TB.mid, "#3a3ac8")
        fr.append(col)
    B.anim("Creatures", "boss", fr, w, h, [("idle", 0, 2, 6, True), ("windup", 2, 1, 1, False), ("attack", 3, 1, 1, False)])
    B.notes["boss"] = "Thunderbird: 'windup' calls lightning (spawn new_lightning_spark at the spider's X), 'attack' = strike."
    fr, w, h = fx_ambient("#a8c8e8", "drip")
    B.anim("FX", "fx_ambient", fr, w, h, fps=10)
    B.put("FX", "gateway", *gateway("rocks_side", BA[1], VINE))
    B.palettes = {"night": pal("#020308", "#0c121e", "#a7b2c4", "#0d131d", "#152030", "#020306", dark=.5, rain=1.0),
                  "day": pal("#5a6470", "#2a323c", "#c8d0d8", "#3a4450", "#2a3440", "#0a0e12", dark=.2, rain=1.0, rim="#ffe9a8")}
    B.finish(4000)


# =================================================================== 9. Sky Ruins
def sky():
    B = Biome("sky", "Sky Ruins", 4000)
    WS = [Mat("#1a1a2a", "#5a5a7a", "#9a9ab8", "#c8c8e0", "#ffffff"), Mat("#1a1a2a", "#545474", "#8e8eae", "#bcbcd8", "#ffffff")]

    def deco(col, rng):
        for _ in range(3):
            x, y = rng.randint(2, 40), rng.randint(0, 95)
            for dx in range(rng.randint(3, 7)):
                col[(x + dx, y)] = "#3a8a5a"; col[(x + dx, y - 1)] = "#7cd89a" if dx % 2 else "#3a8a5a"
        for _ in range(4):
            col[(rng.randint(2, 44), rng.randint(0, 95))] = "#f2c14e"
    wall = wall_tile("bricks", WS, "#2a2a40", "#c8c8e0", "#ffffff", seed=91, params={"row": 16, "w": (16, 24)}, deco=deco)
    B.put("Walls", "wall", wall, 48, 96)
    B.put("Walls", "wall_transition", transition_tile(prev_wall("storm"), wall, tendril="#9a9ab8"), 48, 96)
    B.put("Walls", "crumble", crumble_block(wall, "#3a3a58"), 48, 48)
    B.backdrop({"far": {"blobs": ("cloud", 12, 18), "pillars": (3, 10, 16, "segmented")},
                "mid": {"blobs": ("cloud", 6, 28), "hangs": ("string", 4)},
                "near": {"edge": ("cloud" if False else "rocks_side", 6, 34)}})
    CLOUD = Mat("#5a6a8a", "#a8b8d8", "#dce6f8", "#f4f8ff", "#ffffff")
    B.put("Helpers", "bounce", *bounce_sprite("cloud", CLOUD, None, None))
    B.put("Helpers", "fling", *fling_sprite("slab", WS[0], accent=Mat("#1a1206", "#5a4210", "#a07a20", "#d8a838", "#fff0a0"), glow="#f2c14e"))
    B.put("Helpers", "swing_tile", *swing_tile("string", Mat("#1a1a22", "#8a8a98", "#d0d0dc", "#f0f0f8", "#ffffff"), accent=Mat("#3a0610", "#a01830", "#e0304a", "#ff6a7a", "#ffd0d8")))
    B.put("Helpers", "swing_anchor", *anchor_sprite("cloud", CLOUD, WS[1]))
    B.put("Hazards", "wall_spike", *spike_sprite("thorn", Mat("#0a0a0e", "#2a2a34", "#4a4a58", "#7a7a8a", "#d0d0e0")))
    B.put("Hazards", "drop", *drop_sprite("chunk", WS[0], accent="#3a8a5a"))
    EAG = Mat("#0a0604", "#2a1a0c", "#4a301a", "#6a4a2a", "#d8b080")
    WHT = Mat("#3a3a48", "#a8a8b8", "#e0e0ec", "#f8f8ff", "#ffffff")
    fr, w, h = frames_of(bird, 2, body=EAG, wing=EAG, belly=EAG, head=WHT, beak_col=Mat("#2a2006", "#a08010", "#f0c820", "#ffe860", "#ffffff"), sc=1.3)
    B.anim("Creatures", "diver", fr, w, h, fps=6)
    # NEW wind current (4 frames 32x16 of swirling streaks)
    fr = []
    for f in range(4):
        col = {}
        for k in range(3):
            y = 3 + k * 5
            for x in range(32):
                if (x - f * 4 - k * 7) % 16 < 9:
                    col[(x, int(y + 1.2 * math.sin((x + f * 4) * .4)))] = "#ffffff" if (x - f * 4 - k * 7) % 16 > 5 else "#c8e0ff"
        fr.append(col)
    B.anim("Helpers", "new_wind", fr, 32, 16, fps=12)
    B.notes["new_wind"] = "NEW wind current: tile/rotate the streaks to show updraft columns (point up) or sideways gust lanes."
    SER = Mat("#1a2a4a", "#5a7ab0", "#a0c0e8", "#d0e4ff", "#ffffff")
    fr = []
    for st, f in (("idle0", 0), ("idle1", 1), ("wind", 2), ("attack", 3)):
        col, w, h = segmented("serpent", SER, "#ffffff", length=60, H=30, frame=f, sc=1.4, eye_col="#f2c14e" if st != "wind" else "#ff4d6d")
        s = Spr(w, h)
        n = 7
        for k in range(n - 1):                       # cloud mane riding the back
            x = (k / (n - 1)) * (w - 9 * 1.4)
            y = h / 2 + 2.5 * 1.4 * math.sin(k * 1.1 + f * 1.2) - 6.5
            s.fuzzy("mane", CLOUD, x + 3, y, 5.5, 3.6, .35, 6, k)
        hx = w - 9 * 1.4 + 3 * 1.4; hy = h / 2 + 2.5 * 1.4 * math.sin(6 * 1.1 + f * 1.2)
        s.poly("horn", Mat("#2a2006", "#a08010", "#f0c820", "#ffe860", "#ffffff"), [(hx - 4, hy - 4), (hx - 9, hy - 12), (hx - 1, hy - 5)])
        mane = s.render()
        fr.append(over(mane, col))
    B.anim("Creatures", "boss", fr, w, h, [("idle", 0, 2, 6, True), ("windup", 2, 1, 1, False), ("attack", 3, 1, 1, False)])
    B.notes["boss"] = "Cloud Serpent: weaves across the top in a sine path; 'windup' = eyes red, 'attack' = tail sweep down one lane."
    fr, w, h = fx_ambient("#ffffff", "streak")
    B.anim("FX", "fx_ambient", fr, w, h, fps=10)
    B.put("FX", "gateway", *gateway("cloud", CLOUD, WS[0]))
    B.palettes = {"day": pal("#4aa0f0", "#b8e0ff", "#ffffff", "#d8ecff", "#b0d0f0", "#3a5a8a", rim="#ffe9a8"),
                  "night": pal("#02030c", "#1c2a5e", "#e6ebff", "#27346a", "#33427c", "#0b1030", stars=1.0)}
    B.notes["sky"] = "The moon (assets/pixel/moon.png) belongs here at night."
    B.finish(4500)


# =================================================================== 10. Starfall Garden
def starfall():
    B = Biome("starfall", "Starfall Garden", 4500)
    BS = [Mat("#04100c", "#0c2a22", "#14443a", "#246656", "#a0ffe0"), Mat("#04100c", "#0e3028", "#184c40", "#2a705e", "#b0ffe8")]

    def deco(col, rng):
        for _ in range(10):
            x, y = rng.randint(2, 44), rng.randint(0, 95)
            col[(x, y)] = rng.choice(("#ffffff", "#f2c14e", "#c0d8ff"))
        for _ in range(2):
            x, y = rng.randint(4, 38), rng.randint(0, 95)
            for k in range(8):
                col[(x + k, (y - k // 2) % 96)] = "#c8d8e8"
    wall = wall_tile("fibers", BS, "#020806", "#246656", "#a0ffe0", seed=101, params={"w": (6, 9), "len": (50, 96)}, deco=deco)
    B.put("Walls", "wall", wall, 48, 96)
    B.put("Walls", "wall_transition", transition_tile(prev_wall("sky"), wall, tendril="#246656"), 48, 96)
    B.put("Walls", "crumble", crumble_block(wall, "#c8d8e8"), 48, 48)
    B.backdrop({"far": {"blobs": ("star", 30, 6), "pillars": (3, 8, 12, "wavy")},
                "mid": {"pillars": (2, 14, 20, "wavy"), "blobs": ("leaves", 8, 18)},
                "near": {"edge": ("fronds", 7, 40)}})
    GOLD = Mat("#2a1a04", "#8a6010", "#d8a020", "#ffd860", "#ffffff")
    B.put("Helpers", "bounce", *bounce_sprite("ring", GOLD, BS[1], "#ffffff"))
    SIL = Mat("#1a1a2a", "#6a7a9a", "#a8b8d8", "#d8e4f8", "#ffffff")
    B.put("Helpers", "fling", *fling_sprite("leaf", SIL, accent=BS[1]))
    B.put("Helpers", "swing_tile", *swing_tile("stars", Mat("#1a1a2a", "#6a7a9a", "#a8b8d8", "#d8e4f8", "#ffffff"), glow="#f2c14e"))
    B.put("Helpers", "swing_anchor", *anchor_sprite("star", GOLD, SIL))
    B.put("Hazards", "wall_spike", *spike_sprite("star", GOLD, accent=SIL))
    B.put("Hazards", "drop", *drop_sprite("meteor", Mat("#0a0606", "#2a1a1a", "#4a3030", "#6a4a46", "#d0a090"), accent=Mat("#2a0a04", "#a03010", "#f06020", "#ffa040", "#ffe0a0"), glow="#ffe860"))
    # diver: shooting star (2 frames, 32x16)
    fr = []
    for f in range(2):
        s = Spr(32, 16)
        s.poly("star", GOLD, star_pts(25, 8, 6, 2.6, 5, f * .3))
        col = s.render()
        for x in range(0, 20):
            a = x / 20
            for dy in (-1, 0, 1):
                if (x + dy + f) % 2 == 0 or dy == 0:
                    col[(x, 8 + dy)] = faded("#ffe860" if dy == 0 else "#c0d8ff", .2 + .7 * a)
        fr.append(col)
    B.anim("Creatures", "diver", fr, 32, 16, fps=10)
    # swarm: void wisps + rift
    WISP = Mat("#07070c", "#1a0c2a", "#2e1848", "#4a2a6a", "#c090ff")
    fr = []
    for f in range(2):
        s = Spr(14, 14)
        s.fuzzy("wisp", WISP, 7, 7 + f * .5, 5, 5, .35, 7, f, top_only=False)
        col = s.render()
        col[(5, 6)] = "#ffffff"; col[(8, 6)] = "#ffffff"
        fr.append(col)
    B.anim("Creatures", "swarm_unit", fr, 14, 14, fps=8)
    col = {}
    for y in range(38):
        for x in range(28):
            d = math.hypot((x + .5 - 14) / 9, (y + .5 - 19) / 16)
            if d < 1:
                col[(x, y)] = K if d > .88 else ("#2e1848" if d > .7 else "#07070c")
    for p in [(12, 12), (16, 20), (13, 26), (15, 15)]:
        col[p] = "#ffffff"
    B.put("Creatures", "swarm_home", col, 28, 38)
    MM = Mat("#0a0a1e", "#3a4a7a", "#7a90c8", "#b8c8f0", "#ffffff")
    BODY = Mat("#2a2a3a", "#8a8aa8", "#c8c8e0", "#f0f0ff", "#ffffff")
    fr = []
    for st, f in (("idle0", 0), ("idle1", 1), ("wind", 0), ("attack", 1)):
        col, w, h = moth(f, MM, BODY, spot="#7cf0e0" if st != "wind" else "#ffffff", sc=1.6, tails=False)
        if st == "attack":
            for k in range(14):
                col[(k * 5 % w, (k * 11) % h)] = "#ffe860"
        fr.append(col)
    B.anim("Creatures", "boss", fr, w, h, [("idle", 0, 2, 6, True), ("windup", 2, 1, 1, False), ("attack", 3, 1, 1, False)])
    B.notes["boss"] = "Moon Moth: wing beats shed falling stars (drop.png meteors) and push gusts sideways."
    # taxi: comet (2 frames 40x24)
    fr = []
    for f in range(2):
        s = Spr(40, 24)
        s.poly("core", Mat("#2a1a04", "#d8a020", "#ffd860", "#fff4c0", "#ffffff"), ellipse_pts(31, 12, 7, 7))
        col = s.render()
        for x in range(0, 26):
            a = x / 26
            for dy in range(-5, 6):
                if abs(dy) <= 1 + a * 4 and ((x + dy + f) % 2 == 0 or abs(dy) < 2):
                    col[(x, 12 + dy)] = faded("#ffe860" if abs(dy) < 2 else "#c0d8ff", .25 + .65 * a)
        col[(29, 9)] = "#ffffff"
        fr.append(col)
    B.anim("Creatures", "taxi", fr, 40, 24, fps=10)
    fr, w, h = fx_ambient("#f2c14e", "sparkle")
    B.anim("FX", "fx_ambient", fr, w, h, fps=5)
    B.put("FX", "gateway", *gateway("leaves", BS[1], SIL, "#ffffff"))
    B.palettes = {"night": pal("#010108", "#140a30", "#e8e0ff", "#1c1040", "#2a1a58", "#06041a", stars=1.0),
                  "day": pal("#f0a8c8", "#ffe0c0", "#fff8f0", "#c898c8", "#a07ab0", "#2a1a3a", stars=.3, rim="#ffe9a8")}
    B.finish(5000)


# =================================================================== 1. Jungle (data only: art already exists)
def jungle():
    d = os.path.join(BIOMES, "jungle")
    os.makedirs(d, exist_ok=True)
    P = "../../"
    info = {"id": "jungle", "name": "Jungle Canopy", "from_m": 0, "to_m": 500,
            "palettes": {"night": pal("#070a18", "#0f2329", "#d4dcef", "#12213a", "#1a2f4a", "#05080f", stars=.15),
                         "day": pal("#8ad0c8", "#e0f0c0", "#ffffff", "#5a9a78", "#3a7a58", "#0a2014", rim="#ffe9a8")},
            "roles": {"wall": P + "bark_wall_tile.png", "bg_far": P + "bg_far.png", "bg_mid": P + "bg_mid.png", "bg_near": P + "bg_near.png",
                      "bounce": P + "bounce_fungus.png", "fling": P + "branch.png", "swing_tile": P + "vine_tile.png", "swing_anchor": P + "vine_anchor.png",
                      "wall_spike": P + "spikes.png", "slick": P + "moss_patch.png", "crumble": P + "crumbling_bark.png", "drop": P + "coconut.png",
                      "patrol": P + "robin.png", "lurker_pocket": P + "snake_pocket.png", "lurker_lunge": P + "snake_lunge.png",
                      "shooter": P + "spore_mushroom.png", "shot": P + "spore.png", "swarm_home": P + "bee_hive.png", "swarm_unit": P + "bee.png",
                      "diver": P + "hornbill.png", "boss": P + "rival_monkey.png", "taxi": P + "toucan_taxi.png", "fx_ambient": P + "firefly.png"},
            "anims": {}, "notes": {"palettes": "night = the old Moonlit Floor zone; day is new."}}
    json.dump(info, open(os.path.join(d, "biome.json"), "w"), indent=1)


ORDER = ["jungle", "mushroom", "ruins", "cave", "crystal", "desert", "hive", "storm", "sky", "starfall"]
ALL = {"jungle": jungle, "mushroom": mushroom, "ruins": ruins, "cave": cave, "crystal": crystal, "desert": desert,
       "hive": hive, "storm": storm, "sky": sky, "starfall": starfall}

if __name__ == "__main__":
    names = sys.argv[1:] or list(ALL)
    for n in names:
        ALL[n]()
        print("built", n)
