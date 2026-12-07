#!/usr/bin/env python3
"""MirrorQR — scrcpy 창 아이콘 · 연결 끊김 아이콘을 만든다.

scrcpy 5.x 는 `SCRCPY_ICON_DIR` 폴더에서 두 파일을 찾는다 (`app/src/icon.h`).

    scrcpy.png        창 아이콘 (없으면 `ERROR: Could not load icon`)
    disconnected.png  연결이 끊길 때 잠깐 보이는 아이콘
                      (없으면 `ERROR: Could not load disconnected icon`)

둘 다 없으면 앱을 켤 때마다 `ERROR:` 줄이 남아 사용자가 실제 고장으로 오해한다.
그래서 빌드할 때 `Resources/` 아래에 만들어 앱 번들 `Contents/Resources/tools/icons/` 로 넣는다.

- `scrcpy.png`        : 앱 아이콘(Resources/AppIcon.png)을 256x256 으로 줄여 쓴다.
- `disconnected.png`  : 앱 아이콘과 같은 결(남색 바탕 + 흰 카드 + 붉은 사선)로 새로 그린다.

    python3 build/make_scrcpy_icons.py
"""
from __future__ import annotations

import pathlib

from PIL import Image, ImageDraw

ROOT = pathlib.Path(__file__).resolve().parent.parent
RESOURCES = ROOT / "Resources"
SIZE = 256

BRAND_TOP = (62, 82, 198)
BRAND_BOTTOM = (78, 105, 236)
NAVY = (27, 42, 94)
RED = (229, 72, 77)
WHITE = (255, 255, 255)


def brand_background(size: int) -> Image.Image:
    """앱 아이콘과 같은 남색 그라데이션 둥근 사각형 (모서리는 투명)."""
    gradient = Image.new("RGBA", (size, size))
    pixels = gradient.load()
    span = max(1, 2 * (size - 1))
    for y in range(size):
        for x in range(size):
            t = (x + y) / span
            pixels[x, y] = tuple(
                round(top + (bottom - top) * t)
                for top, bottom in zip(BRAND_TOP, BRAND_BOTTOM)
            ) + (255,)

    mask = Image.new("L", (size, size), 0)
    ImageDraw.Draw(mask).rounded_rectangle(
        [0, 0, size - 1, size - 1], radius=round(size * 0.22), fill=255
    )
    canvas = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    canvas.paste(gradient, (0, 0), mask)
    return canvas


def window_icon() -> Image.Image:
    """앱 아이콘을 scrcpy 창 아이콘 크기(256)로 줄인다."""
    source = Image.open(RESOURCES / "AppIcon.png").convert("RGBA")
    return source.resize((SIZE, SIZE), Image.LANCZOS)


def disconnected_icon() -> Image.Image:
    """연결 끊김 — 흰 카드 위의 폰에 붉은 사선. 앱 아이콘과 같은 결로 그린다."""
    scale = SIZE / 256

    def box(values: tuple[float, ...]) -> list[float]:
        return [value * scale for value in values]

    image = brand_background(SIZE)
    draw = ImageDraw.Draw(image)

    # 카드 (앱 아이콘의 QR 카드 자리)
    draw.rounded_rectangle(box((48, 46, 208, 206)), radius=round(36 * scale), fill=WHITE)

    # 폰 테두리 + 홈 바
    draw.rounded_rectangle(
        box((101, 78, 155, 174)), radius=round(15 * scale), outline=NAVY, width=round(9 * scale)
    )
    draw.rounded_rectangle(box((117, 158, 139, 163)), radius=round(3 * scale), fill=NAVY)

    # 끊김 표시 — 흰 테두리를 깔아 카드·폰 위에서도 또렷하게
    start, end = (86, 192), (170, 60)
    draw.line([tuple(value * scale for value in start), tuple(value * scale for value in end)],
              fill=WHITE, width=round(28 * scale))
    draw.line([tuple(value * scale for value in start), tuple(value * scale for value in end)],
              fill=RED, width=round(17 * scale))
    return image


def main() -> None:
    RESOURCES.mkdir(parents=True, exist_ok=True)
    window_icon().save(RESOURCES / "scrcpy.png", optimize=True)
    disconnected_icon().save(RESOURCES / "disconnected.png", optimize=True)
    for name in ("scrcpy.png", "disconnected.png"):
        path = RESOURCES / name
        with Image.open(path) as check:
            print(f"{path.relative_to(ROOT)} — {check.size[0]}x{check.size[1]} {check.mode} {path.stat().st_size} bytes")


if __name__ == "__main__":
    main()
