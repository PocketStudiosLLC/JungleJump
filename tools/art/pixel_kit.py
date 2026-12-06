"""Tiny pixel-art kit shared by the Jungle Jump sprites ("Velvet moonlit" style).

Style rules (same as the spider sprite):
  * hard pixels, no anti-aliasing, limited per-material ramps
  * light from the top-left: top/left edge of every part = light, bottom/right edge = shadow,
    a lower core-shadow band for volume
  * a moon rim-light on the top silhouette edge
  * a near-black outline #07070c around the silhouette, dark seams where parts overlap
"""
import math, os, subprocess

K = "#07070c"


def mix(a, b, t=.5):
    """Blend two #rrggbb colours (t = 0 -> a, 1 -> b)."""
    ca = [int(a[k:k + 2], 16) for k in (1, 3, 5)]
    cb = [int(b[k:k + 2], 16) for k in (1, 3, 5)]
    return "#%02x%02x%02x" % tuple(int(round(ca[i] + (cb[i] - ca[i]) * t)) for i in range(3))


class Mat:
    def __init__(self, dark, shadow, mid, light, rim):
        self.dark, self.shadow, self.mid, self.light, self.rim = dark, shadow, mid, light, rim
        ok = all(len(c) == 7 for c in (shadow, mid, light))
        # in-between tones for soft, two-step shading (the "smooth" pass)
        self.hl = mix(light, mid) if ok else light       # second row under a lit top edge
        self.sh = mix(mid, shadow) if ok else shadow     # first row of the core-shadow band


def inside(x, y, poly):
    c = False; j = len(poly) - 1
    for i in range(len(poly)):
        xi, yi = poly[i]; xj, yj = poly[j]
        if (yi > y) != (yj > y) and x < (xj - xi) * (y - yi) / (yj - yi) + xi:
            c = not c
        j = i
    return c


def ellipse_pts(cx, cy, rx, ry, amp=0., lobes=10, phase=0., n=48, fur_top_only=True):
    """Ellipse outline as a polygon, optionally with fur tufts (on the top half by default)."""
    pts = []
    for k in range(n):
        th = 2 * math.pi * k / n
        dx, dy = math.cos(th), math.sin(th)
        r = 1.
        if amp and (dy < 0 or not fur_top_only):
            r += amp * max(0., math.cos(lobes * th + phase)) ** 3
        pts.append((cx + rx * dx * r, cy + ry * dy * r))
    return pts


def capsule_pts(a, b, r0, r1=None, n=8):
    """Tapered capsule from a (radius r0) to b (radius r1) as a polygon."""
    r1 = r0 if r1 is None else r1
    (ax, ay), (bx, by) = a, b
    ang = math.atan2(by - ay, bx - ax)
    pts = []
    for k in range(n + 1):                          # cap around b
        t = ang - math.pi / 2 + math.pi * k / n
        pts.append((bx + r1 * math.cos(t), by + r1 * math.sin(t)))
    for k in range(n + 1):                          # cap around a
        t = ang + math.pi / 2 + math.pi * k / n
        pts.append((ax + r0 * math.cos(t), ay + r0 * math.sin(t)))
    return pts


class Spr:
    def __init__(self, w, h, wrap_y=False):
        self.w, self.h, self.wrap_y = w, h, wrap_y
        self.grid = [[None] * w for _ in range(h)]
        self.parts = []
        self.details = {}

    def _part(self, name, mat, **flags):
        self.parts.append((name, mat, flags))
        return len(self.parts) - 1

    SUB = ((.5, .5), (.2, .2), (.8, .2), (.2, .8), (.8, .8))

    def _fill(self, idx, test, bbox=None):
        """Coverage fill: a pixel joins the part when >= 3 of 5 sample points are inside
        (smoother, more even edges than a single centre test)."""
        x0, y0, x1, y1 = bbox or (0, 0, self.w, self.h)
        for y in range(max(0, int(y0) - 1), min(self.h, int(y1) + 2)):
            for x in range(max(0, int(x0) - 1), min(self.w, int(x1) + 2)):
                n = 0
                for k, (sx, sy) in enumerate(self.SUB):
                    if test(x + sx, y + sy):
                        n += 1
                    if n >= 3 or n + (4 - k) < 3:
                        break
                if n >= 3:
                    self.grid[y][x] = idx

    def _clean(self):
        """Silhouette clean-up per part: drop one-pixel spurs and specks, fill one-pixel notches.
        Thin lines (1-2 px vines, strings) survive because their pixels have line neighbours."""
        g = self.grid
        for _ in range(2):
            changes = []
            for y in range(self.h):
                for x in range(self.w):
                    i = g[y][x]
                    nb = [self.at(x + dx, y + dy) for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))]
                    if i is None:
                        for j in set(q for q in nb if q is not None):
                            if nb.count(j) >= 3:
                                changes.append((x, y, j)); break
                        continue
                    same = [k for k, q in enumerate(nb) if q == i]
                    if len(same) == 0:
                        others = [q for q in nb if q is not None]
                        changes.append((x, y, max(set(others), key=others.count) if len(others) >= 3 else None))
                    elif len(same) == 1 and sum(q is not None for q in nb) == 1:
                        dx, dy = ((1, 0), (-1, 0), (0, 1), (0, -1))[same[0]]
                        qx, qy = x + dx, y + dy
                        if sum(self.at(qx + a, qy + b) == i for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1))) >= 3:
                            changes.append((x, y, None))
            for x, y, v in changes:
                g[y if not self.wrap_y else y % self.h][x] = v

    def _shifts(self):
        return (0, -self.h, self.h) if self.wrap_y else (0,)

    def poly(self, name, mat, pts, **fl):
        i = self._part(name, mat, **fl)
        for o in self._shifts():
            p = [(x, y + o) for x, y in pts]
            xs = [a for a, _ in p]; ys = [b for _, b in p]
            self._fill(i, lambda x, y, p=p: inside(x, y, p), (min(xs), min(ys), max(xs), max(ys)))
        return i

    def polys(self, name, mat, pts_list, **fl):
        """Several polygons filled as ONE part (e.g. thigh + shin of a leg: no seam between them)."""
        i = self._part(name, mat, **fl)
        for pts in pts_list:
            for o in self._shifts():
                p = [(x, y + o) for x, y in pts]
                xs = [a for a, _ in p]; ys = [b for _, b in p]
                self._fill(i, lambda x, y, p=p: inside(x, y, p), (min(xs), min(ys), max(xs), max(ys)))
        return i

    def ellipse(self, name, mat, cx, cy, rx, ry, **fl):
        return self.poly(name, mat, ellipse_pts(cx, cy, rx, ry), **fl)

    def fuzzy(self, name, mat, cx, cy, rx, ry, amp=.15, lobes=10, phase=0., top_only=True, **fl):
        return self.poly(name, mat, ellipse_pts(cx, cy, rx, ry, amp, lobes, phase, fur_top_only=top_only), **fl)

    def capsule(self, name, mat, a, b, r0, r1=None, **fl):
        return self.poly(name, mat, capsule_pts(a, b, r0, r1), **fl)

    def rect(self, name, mat, x0, y0, x1, y1, **fl):
        return self.poly(name, mat, [(x0, y0), (x1, y0), (x1, y1), (x0, y1)], **fl)

    def put(self, x, y, c):
        x, y = int(round(x)), int(round(y))
        if self.wrap_y:
            y %= self.h
        if 0 <= x < self.w and 0 <= y < self.h:
            self.details[(x, y)] = c

    def line(self, a, b, c):
        (x0, y0), (x1, y1) = a, b
        n = int(max(abs(x1 - x0), abs(y1 - y0))) + 1
        for k in range(n + 1):
            t = k / max(n, 1)
            self.put(x0 + (x1 - x0) * t, y0 + (y1 - y0) * t, c)

    def at(self, x, y):
        if self.wrap_y:
            y %= self.h
        if 0 <= x < self.w and 0 <= y < self.h:
            return self.grid[y][x]
        return None

    def render(self, outline=True, band=0.6, smooth=True):
        if smooth:
            self._clean()
        col, ext = {}, {}
        for y in range(self.h):
            for x in range(self.w):
                i = self.grid[y][x]
                if i is not None:
                    t, b = ext.get((i, x), (y, y)); ext[(i, x)] = (min(t, y), max(b, y))
        for y in range(self.h):
            for x in range(self.w):
                i = self.grid[y][x]
                if i is None:
                    continue
                _, m, fl = self.parts[i]
                up, lf, dn, rt = self.at(x, y - 1), self.at(x - 1, y), self.at(x, y + 1), self.at(x + 1, y)
                if fl.get("flat"):
                    c = m.mid
                elif up != i:
                    c = fl.get("uplight", m.light)
                elif lf != i:
                    c = m.light
                elif dn != i or rt != i:
                    c = m.shadow
                else:
                    c = m.mid
                    t, b = ext[(i, x)]
                    cut = t + band * (b - t)
                    if not fl.get("noband") and b - t >= 6 and y > cut:
                        c = m.sh if (smooth and y - 1 <= cut) else m.shadow
                    elif smooth and b - t >= 5 and self.at(x, y - 2) != i and not fl.get("flat"):
                        c = m.hl
                if not fl.get("noseam"):
                    for q in (up, lf, dn, rt):
                        if q is not None and q < i and not self.parts[q][2].get("noseam"):
                            if q in (dn, rt) or fl.get("seam_all"):
                                c = m.dark
                if up is None and not fl.get("norim"):
                    c = m.rim
                col[(x, y)] = c
        if outline:
            for y in range(self.h):
                for x in range(self.w):
                    if self.grid[y][x] is None and any(
                            self.at(x + dx, y + dy) is not None and not self.parts[self.at(x + dx, y + dy)][2].get("nooutline")
                            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                        col[(x, y)] = K
        col.update(self.details)
        return col


def rgba_bytes(col, w, h):
    raw = bytearray()
    for y in range(h):
        for x in range(w):
            c = col.get((x, y))
            if c:
                raw += bytes(int(c[k:k + 2], 16) for k in (1, 3, 5)) + (bytes([int(c[7:9], 16)]) if len(c) == 9 else b"\xff")
            else:
                raw += b"\0\0\0\0"
    return bytes(raw)


def save_png(col, w, h, path, scale=1):
    tmp = path + ".rgba"
    open(tmp, "wb").write(rgba_bytes(col, w, h))
    cmd = ["magick", "-size", f"{w}x{h}", "-depth", "8", f"rgba:{tmp}"]
    if scale > 1:
        cmd += ["-filter", "point", "-resize", f"{scale * 100}%"]
    subprocess.run(cmd + [path], check=True)
    os.remove(tmp)


def strip(frames, w, h):
    """Lay frames (list of col dicts) out left to right into one col dict."""
    out = {}
    for k, col in enumerate(frames):
        for (x, y), c in col.items():
            if 0 <= x < w and 0 <= y < h:
                out[(k * w + x, y)] = c
    return out
