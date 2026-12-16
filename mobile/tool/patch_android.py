"""Run in CI after `flutter create --platforms=android .`: sets the app name,
adds the internet permission (release builds need it to reach the server) and
writes the launcher icons. Plain Python, no image libraries needed."""
import pathlib
import re
import struct
import zlib

ROOT = pathlib.Path(__file__).resolve().parent.parent
MAIN = ROOT / "android" / "app" / "src" / "main"

# ---- manifest ----
man = MAIN / "AndroidManifest.xml"
s = man.read_text()
s = re.sub(r'android:label="[^"]*"', 'android:label="Budget"', s, count=1)
if "android.permission.INTERNET" not in s:
    s = s.replace("<application", '<uses-permission android:name="android.permission.INTERNET"/>\n    <application', 1)
man.write_text(s)

# ---- launcher icon: dark tile with three rising bars (green, green, red) ----
BG = (0x12, 0x12, 0x14)
GREEN = (0x4F, 0xD1, 0x7A)
RED = (0xF2, 0x67, 0x63)


def inside_round_rect(x, y, x0, y0, x1, y1, r):
    if x < x0 or x > x1 or y < y0 or y > y1:
        return False
    cx = min(max(x, x0 + r), x1 - r)
    cy = min(max(y, y0 + r), y1 - r)
    return (x - cx) ** 2 + (y - cy) ** 2 <= r * r


def icon(size):
    u = size / 108.0  # design on a 108-unit grid
    bars = [  # x0, top, color
        (30, 58, GREEN),
        (48, 44, GREEN),
        (66, 30, RED),
    ]
    w, bottom, rad = 12, 78, 6
    rows = []
    for py in range(size):
        row = bytearray([0])
        for px in range(size):
            x, y = (px + 0.5) / u, (py + 0.5) / u
            c = BG
            if not inside_round_rect(x, y, 2, 2, 106, 106, 24):
                row += bytes((0, 0, 0, 0))
                continue
            for x0, top, col in bars:
                if inside_round_rect(x, y, x0, top, x0 + w, bottom, rad):
                    c = col
            row += bytes((*c, 255))
        rows.append(bytes(row))
    raw = b"".join(rows)

    def chunk(t, d):
        return struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d) & 0xFFFFFFFF)

    return (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", size, size, 8, 6, 0, 0, 0))
            + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b""))


for folder, size in {"mipmap-mdpi": 48, "mipmap-hdpi": 72, "mipmap-xhdpi": 96, "mipmap-xxhdpi": 144, "mipmap-xxxhdpi": 192}.items():
    d = MAIN / "res" / folder
    d.mkdir(parents=True, exist_ok=True)
    (d / "ic_launcher.png").write_bytes(icon(size))

print("patched", man)
