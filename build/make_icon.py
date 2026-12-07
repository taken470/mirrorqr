#!/usr/bin/env python3
"""MirrorQR 앱 아이콘 (1024×1024) 생성 — 외부 의존성 없이 PIL 만 사용."""
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

S = 1024
OUT = Path(__file__).resolve().parent
RES = OUT.parent / "Resources"
RES.mkdir(parents=True, exist_ok=True)


def lerp(a, b, t):
    return tuple(int(round(a[i] + (b[i] - a[i]) * t)) for i in range(3))


def squircle(size, radius_ratio=0.235):
    mask = Image.new("L", (size, size), 0)
    d = ImageDraw.Draw(mask)
    d.rounded_rectangle((0, 0, size - 1, size - 1), radius=int(size * radius_ratio), fill=255)
    return mask


def gradient(size, top_left, bottom_right):
    img = Image.new("RGB", (size, size))
    px = img.load()
    for y in range(size):
        for x in range(size):
            t = (x / (size - 1) * 0.45) + (y / (size - 1) * 0.55)
            px[x, y] = lerp(top_left, bottom_right, min(max(t, 0.0), 1.0))
    return img


def qr_pattern(size, modules=21, seed=20261207):
    """실제 QR 처럼 보이는 모듈 격자 — 모서리 찾기 패턴 3개 + 고정 난수."""
    cell = size / modules
    img = Image.new("L", (size, size), 0)
    d = ImageDraw.Draw(img)

    def finder(mx, my):
        d.rounded_rectangle(
            (mx * cell, my * cell, (mx + 7) * cell, (my + 7) * cell),
            radius=cell * 1.6, fill=255,
        )
        d.rounded_rectangle(
            (mx * cell + cell, my * cell + cell, (mx + 6) * cell, (my + 6) * cell),
            radius=cell * 1.1, fill=0,
        )
        d.rounded_rectangle(
            (mx * cell + 2 * cell, my * cell + 2 * cell, (mx + 5) * cell, (my + 5) * cell),
            radius=cell * 0.7, fill=255,
        )

    finder(0, 0)
    finder(modules - 7, 0)
    finder(0, modules - 7)

    state = seed
    for my in range(modules):
        for mx in range(modules):
            if (mx < 8 and my < 8) or (mx >= modules - 8 and my < 8) or (mx < 8 and my >= modules - 8):
                continue
            state = (1103515245 * state + 12345) & 0x7FFFFFFF
            if (state >> 8) % 100 < 46:
                d.rounded_rectangle(
                    (mx * cell, my * cell, (mx + 1) * cell, (my + 1) * cell),
                    radius=cell * 0.18, fill=255,
                )
    return img


def main():
    bg = gradient(S, (43, 58, 158), (86, 116, 255))

    # 부드러운 하이라이트
    glow = Image.new("L", (S, S), 0)
    ImageDraw.Draw(glow).ellipse((-S * 0.25, -S * 0.35, S * 0.85, S * 0.55), fill=70)
    glow = glow.filter(ImageFilter.GaussianBlur(S * 0.11))
    bg = Image.composite(Image.new("RGB", (S, S), (120, 145, 255)), bg, glow)

    icon = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    icon.paste(bg, (0, 0), squircle(S))

    # QR 카드
    card = int(S * 0.575)
    card_img = Image.new("RGBA", (card, card), (0, 0, 0, 0))
    shadow = Image.new("L", (card, card), 0)
    ImageDraw.Draw(shadow).rounded_rectangle(
        (0, 0, card - 1, card - 1), radius=int(card * 0.20), fill=150
    )
    shadow = shadow.filter(ImageFilter.GaussianBlur(S * 0.022))
    shadow_layer = Image.new("RGBA", (card, card), (10, 18, 60, 0))
    shadow_layer.putalpha(shadow)

    d = ImageDraw.Draw(card_img)
    d.rounded_rectangle((0, 0, card - 1, card - 1), radius=int(card * 0.20), fill=(255, 255, 255, 255))

    inset = int(card * 0.135)
    pattern_size = card - inset * 2
    pattern = qr_pattern(pattern_size, modules=23)
    ink = Image.new("RGBA", (pattern_size, pattern_size), (28, 38, 92, 0))
    ink.putalpha(pattern)
    card_img.alpha_composite(ink, (inset, inset))

    pos = (S - card) // 2
    icon.alpha_composite(shadow_layer, (pos + int(S * 0.012), pos + int(S * 0.03)))
    icon.alpha_composite(card_img, (pos, pos))

    # 연결 점 — 살아 있다는 신호
    dot_r = int(S * 0.043)
    cx, cy = int(S * 0.785), int(S * 0.795)
    dot = Image.new("RGBA", (dot_r * 4, dot_r * 4), (0, 0, 0, 0))
    dd = ImageDraw.Draw(dot)
    dd.ellipse((0, 0, dot_r * 4 - 1, dot_r * 4 - 1), fill=(37, 211, 130, 255))
    dd.ellipse((dot_r, dot_r, dot_r * 3 - 1, dot_r * 3 - 1), fill=(255, 255, 255, 255))
    icon.alpha_composite(dot, (cx - dot_r * 2, cy - dot_r * 2))

    icon.save(RES / "AppIcon.png")
    icon.resize((256, 256), Image.LANCZOS).save(OUT / "AppIcon-preview.png")
    print(f"wrote {RES / 'AppIcon.png'} ({S}×{S})")


if __name__ == "__main__":
    main()
