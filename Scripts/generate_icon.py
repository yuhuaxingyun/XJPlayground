"""Generate a gamepad icon and a transparent launch-screen mark."""

import struct
import zlib
from pathlib import Path


SIZE = 1024
PIXELS = bytearray(SIZE * SIZE * 4)


def blend(x: int, y: int, color: tuple[int, int, int], alpha: float = 1.0) -> None:
    if not (0 <= x < SIZE and 0 <= y < SIZE):
        return
    index = (y * SIZE + x) * 4
    for channel in range(3):
        PIXELS[index + channel] = int(PIXELS[index + channel] * (1 - alpha) + color[channel] * alpha)
    PIXELS[index + 3] = 255


def rounded_rect(x0: int, y0: int, x1: int, y1: int, radius: int, color: tuple[int, int, int]) -> None:
    for y in range(y0, y1):
        for x in range(x0, x1):
            dx = max(x0 + radius - x, 0, x - (x1 - radius - 1))
            dy = max(y0 + radius - y, 0, y - (y1 - radius - 1))
            if dx * dx + dy * dy <= radius * radius:
                blend(x, y, color)


def circle(cx: int, cy: int, radius: int, color: tuple[int, int, int]) -> None:
    for y in range(max(0, cy - radius), min(SIZE, cy + radius + 1)):
        for x in range(max(0, cx - radius), min(SIZE, cx + radius + 1)):
            if (x - cx) ** 2 + (y - cy) ** 2 <= radius ** 2:
                blend(x, y, color)


def gamepad(light_body: bool) -> None:
    white = (248, 249, 255)
    navy = (37, 53, 97)
    body = white if light_body else navy
    controls = navy if light_body else white
    circle(270, 625, 163, body)
    circle(754, 625, 163, body)
    rounded_rect(150, 313, 874, 725, 130, body)

    rounded_rect(275, 446, 335, 622, 14, controls)
    rounded_rect(218, 503, 392, 565, 14, controls)

    circle(674, 442, 38, (244, 112, 128))
    circle(760, 525, 38, (249, 188, 69))
    circle(674, 608, 38, (112, 198, 193))
    circle(588, 525, 38, (151, 130, 227))

    rounded_rect(440, 504, 471, 523, 9, (129, 141, 175) if light_body else (190, 199, 225))
    rounded_rect(504, 504, 535, 523, 9, (129, 141, 175) if light_body else (190, 199, 225))


def chunk(tag: bytes, data: bytes) -> bytes:
    return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)


def save_png(path: Path) -> None:
    raw = b"".join(b"\x00" + PIXELS[y * SIZE * 4:(y + 1) * SIZE * 4] for y in range(SIZE))
    png = (b"\x89PNG\r\n\x1a\n"
           + chunk(b"IHDR", struct.pack(">IIBBBBB", SIZE, SIZE, 8, 6, 0, 0, 0))
           + chunk(b"IDAT", zlib.compress(raw, 9))
           + chunk(b"IEND", b""))
    path.write_bytes(png)


for y in range(SIZE):
    for x in range(SIZE):
        amount = (x + y) / (SIZE * 2)
        blend(x, y, (int(25 + 26 * amount), int(37 + 38 * amount), int(82 + 56 * amount)))
gamepad(light_body=True)
assets = Path(__file__).resolve().parents[1] / "XJPlayground/Assets.xcassets"
save_png(assets / "AppIcon.appiconset/AppIcon.png")

PIXELS = bytearray(SIZE * SIZE * 4)
gamepad(light_body=False)
save_png(assets / "LaunchLogo.imageset/LaunchLogo.png")
