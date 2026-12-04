"""Write the 36 x 36 launcher icon as a PNG using only the standard library.

Usage: python3 -I tools/make_launcher_icon.py resources/drawables/launcher_icon.png
"""
import struct
import sys
import zlib

SIZE = 36
GREEN = (46, 204, 64, 255)
BLACK = (0, 0, 0, 255)
CLEAR = (0, 0, 0, 0)


def pixel(x, y):
    dx, dy = x - 17.5, y - 17.5
    r2 = dx * dx + dy * dy
    inside = r2 <= 17 * 17
    ring = inside and r2 >= 13 * 13
    wheel = abs(y - 24) <= 3 and any((x - c) ** 2 + (y - 24) ** 2 <= 9 for c in (10, 18, 26))
    boot = 9 <= x <= 25 and 9 <= y <= 19 and not (x > 17 and y < 14)
    if ring or wheel or boot:
        return GREEN
    return BLACK if inside else CLEAR


def chunk(kind, data):
    crc = zlib.crc32(kind + data) & 0xFFFFFFFF
    return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", crc)


def main(path):
    rows = b"".join(
        b"\x00" + b"".join(bytes(pixel(x, y)) for x in range(SIZE)) for y in range(SIZE)
    )
    header = struct.pack(">IIBBBBB", SIZE, SIZE, 8, 6, 0, 0, 0)
    png = (
        b"\x89PNG\r\n\x1a\n"
        + chunk(b"IHDR", header)
        + chunk(b"IDAT", zlib.compress(rows, 9))
        + chunk(b"IEND", b"")
    )
    with open(path, "wb") as f:
        f.write(png)


if __name__ == "__main__":
    main(sys.argv[1])
