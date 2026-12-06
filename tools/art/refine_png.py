"""Image-space clean-up for sprites that have no generator (the 28 base assets):
drops one-pixel spurs on the silhouette and fills one-pixel notches in the outline.

    python3 tools/art/refine_png.py [--dry] file.png ...
"""
import sys, os
sys.path.insert(0, os.path.dirname(__file__))
from biome_kit import read_png
from pixel_kit import save_png, K

N4 = ((1, 0), (-1, 0), (0, 1), (0, -1))


def refine(col, w, h):
    changed = 0
    for _ in range(2):
        add, rem = {}, []
        for y in range(h):
            for x in range(w):
                c = col.get((x, y))
                nb = [col.get((x + dx, y + dy)) for dx, dy in N4]
                filled = [q for q in nb if q]
                if not c:
                    # notch: transparent pixel boxed in on 3+ sides by the outline
                    if len(filled) >= 3 and sum(1 for q in filled if q[:7].lower() == K) >= 2:
                        add[(x, y)] = K
                    continue
                if len(c) == 9 and int(c[7:], 16) < 255:
                    continue                                   # leave soft/alpha pixels alone
                if len(filled) == 1:
                    dx, dy = N4[[k for k, q in enumerate(nb) if q][0]]
                    q = (x + dx, y + dy)
                    if sum(1 for a, b in N4 if col.get((q[0] + a, q[1] + b))) >= 3:
                        rem.append((x, y))                     # spur sticking out of a solid edge
                elif not filled:
                    rem.append((x, y))                         # lone speck
        for p in rem:
            col.pop(p, None)
        col.update(add)
        changed += len(rem) + len(add)
    return changed


def rgb(c):
    return [int(c[k:k + 2], 16) for k in (1, 3, 5)]


def soften(col, w, h, lo=18, hi=80):
    """Two-step shading for sprites without a generator: where two close shades of the same
    material meet along a horizontal band edge, the upper boundary pixel takes the in-between tone."""
    from pixel_kit import mix
    out = dict(col); n = 0
    for (x, y), a in col.items():
        b = col.get((x, y + 1)); u = col.get((x, y - 1))
        if not b or len(a) != 7 or len(b) != 7 or a.lower() == K or b.lower() == K or u != a:
            continue
        if col.get((x, y + 2)) != b:                     # only real bands (2+ px of each tone)
            continue
        d = sum((p - q) ** 2 for p, q in zip(rgb(a), rgb(b))) ** .5
        if lo <= d <= hi:
            out[(x, y)] = mix(a, b); n += 1
    col.clear(); col.update(out)
    return n


if __name__ == "__main__":
    dry = "--dry" in sys.argv
    for f in [a for a in sys.argv[1:] if not a.startswith("--")]:
        col, w, h = read_png(f)
        n = 0 if "--noclean" in sys.argv else refine(col, w, h)
        if "--soft" in sys.argv:
            n += soften(col, w, h)
        if not dry and n:
            save_png(col, w, h, f)
        print(f"{os.path.basename(f)}: {n} px")
