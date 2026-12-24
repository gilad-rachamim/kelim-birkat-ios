"""Draws the app icon (1024x1024 RGB, no alpha): a closed bentcher with a wheat ear and a ribbon. python -I tools/icon.py"""
import math, struct, zlib
from pathlib import Path

N, S = 1024, 2
OLIVE, DEEP, CREAM = (75, 90, 30), (56, 68, 20), (251, 243, 218)
GOLD, RED, SHADE = (201, 154, 46), (142, 36, 48), (44, 54, 15)


def rrect(x, y, x0, y0, x1, y1, r):
    dx = max(x0 + r - x, 0, x - (x1 - r))
    dy = max(y0 + r - y, 0, y - (y1 - r))
    return x0 <= x <= x1 and y0 <= y <= y1 and dx * dx + dy * dy <= r * r


def leaf(x, y, cx, cy, deg, a, b):
    t = math.radians(deg)
    u = (x - cx) * math.cos(t) + (y - cy) * math.sin(t)
    v = -(x - cx) * math.sin(t) + (y - cy) * math.cos(t)
    return (u / a) ** 2 + (v / b) ** 2 <= 1


GRAINS = [(497, 250, 90, 56, 24)]
for i, y in enumerate((330, 408, 486)):
    GRAINS += [(449, y, 55, 58, 25), (545, y, 125, 58, 25)]


def color(x, y):
    # ribbon below the booklet, notched
    if 590 <= x <= 668 and 800 <= y <= 955 - max(0, 45 - abs(x - 629) * 45 / 39):
        ribbon = True
    else:
        ribbon = False
    if rrect(x, y, 232, 132, 792, 852, 44):
        for gx, gy, deg, a, b in GRAINS:
            if leaf(x, y, gx, gy, deg, a, b):
                return GOLD
        if 490 <= x <= 504 and 290 <= y <= 700:
            return GOLD
        if leaf(x, y, 440, 610, 38, 86, 22) or leaf(x, y, 554, 610, 142, 86, 22):
            return GOLD
        if 712 <= x <= 724:  # spine, on the right as in a Hebrew book
            return GOLD
        frame = rrect(x, y, 270, 170, 682, 814, 18) and not rrect(x, y, 282, 182, 670, 802, 10)
        if frame:
            return GOLD
        return CREAM
    if ribbon:
        return RED
    if rrect(x, y, 256, 158, 816, 878, 44):
        return SHADE
    k = y / N
    return tuple(round(OLIVE[i] * (1 - k) + DEEP[i] * k) for i in range(3))


rows = bytearray()
for py in range(N):
    rows.append(0)
    for px in range(N):
        acc = [0, 0, 0]
        for sy in range(S):
            for sx in range(S):
                c = color(px + (sx + .5) / S, py + (sy + .5) / S)
                acc = [acc[i] + c[i] for i in range(3)]
        rows += bytes(v // (S * S) for v in acc)


def chunk(t, d):
    return struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d))


out = Path(__file__).resolve().parent.parent / "Assets.xcassets/AppIcon.appiconset/icon.png"
out.write_bytes(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", N, N, 8, 2, 0, 0, 0))
                + chunk(b"IDAT", zlib.compress(bytes(rows), 9)) + chunk(b"IEND", b""))
print("wrote", out)
