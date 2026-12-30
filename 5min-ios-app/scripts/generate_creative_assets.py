#!/usr/bin/env python3
"""Generate App Store Connect product-page Header / Search creative assets.

Latest specs (App Store Connect creative assets):
  - Product page header 21:9: 3840 × 1646 PNG
      Art safe area 1646 × 661 at (1097, 493)
  - Search results 3:2:       3840 × 2560 PNG (max)
      Art safe area 2168 × 1030 at (836, 765)
  - Universal 16:9:           5244 × 2950 PNG
      Art safe area 1402 × 962 at (1921, 660)

Key artwork stays inside the art safe area. Background fills the canvas.
No alpha channel.
"""

from __future__ import annotations

import math
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parents[1]
ART = ROOT / "store" / "artwork"
SHOTS = ART / "screenshots"
OUT = ART / "creative"

BRAND = (0x2F, 0x9A, 0x68)
BRAND_STRONG = (0x24, 0x85, 0x56)
INK = (0x1A, 0x2E, 0x24)
MUTED = (0x5A, 0x6B, 0x62)
BG_TOP = (0xF4, 0xFB, 0xF7)
BG_MID = (0xE8, 0xF5, 0xEE)
BG_BOT = (0xD8, 0xEC, 0xE2)
CARD = (0xF7, 0xFC, 0xF9)

PINGFANG = (
    "/System/Library/AssetsV2/com_apple_MobileAsset_Font8/"
    "86ba2c91f017a3749571a82f2c6d890ac7ffb2fb.asset/AssetData/PingFang.ttc"
)
FALLBACK = "/Library/Fonts/Arial Unicode.ttf"
# PingFang.ttc: SC Regular=3, Medium=7, Semibold=11
FONT_REG = 3
FONT_MED = 7
FONT_SEMI = 11

TITLE = "如厕计时器"
SUB = "端侧倒计时 · 习惯提醒 · 本机保存"
BRAND_MARK = "5min"


def font(size: int, weight: str = "regular") -> ImageFont.FreeTypeFont:
    index = {"regular": FONT_REG, "medium": FONT_MED, "semibold": FONT_SEMI}[weight]
    for path, idx in ((PINGFANG, index), (FALLBACK, 0)):
        try:
            return ImageFont.truetype(path, size=size, index=idx)
        except OSError:
            continue
    return ImageFont.load_default()


def gradient(size: tuple[int, int]) -> Image.Image:
    w, h = size
    img = Image.new("RGB", size, BG_TOP)
    px = img.load()
    for y in range(h):
        t = y / max(1, h - 1)
        if t < 0.55:
            u = t / 0.55
            r = int(BG_TOP[0] + (BG_MID[0] - BG_TOP[0]) * u)
            g = int(BG_TOP[1] + (BG_MID[1] - BG_TOP[1]) * u)
            b = int(BG_TOP[2] + (BG_MID[2] - BG_TOP[2]) * u)
        else:
            u = (t - 0.55) / 0.45
            r = int(BG_MID[0] + (BG_BOT[0] - BG_MID[0]) * u)
            g = int(BG_MID[1] + (BG_BOT[1] - BG_MID[1]) * u)
            b = int(BG_MID[2] + (BG_BOT[2] - BG_MID[2]) * u)
        for x in range(w):
            dx = (x - w * 0.5) / (w * 0.5)
            dy = (y - h * 0.32) / (h * 0.55)
            glow = max(0.0, 1.0 - math.sqrt(dx * dx + dy * dy)) * 0.10
            px[x, y] = (
                min(255, int(r + (255 - r) * glow)),
                min(255, int(g + (255 - g) * glow)),
                min(255, int(b + (255 - b) * glow)),
            )
    return img


def text_width(draw: ImageDraw.ImageDraw, text: str, fnt: ImageFont.ImageFont) -> int:
    box = draw.textbbox((0, 0), text, font=fnt)
    return int(box[2] - box[0])


def ring_hero(shot_name: str, side: int) -> Image.Image:
    """Square crop of the latest timer ring. Never stretch a non-square crop."""
    shot = Image.open(SHOTS / shot_name).convert("RGB")
    if shot.size != (1206, 2622):
        raise SystemExit(f"{shot_name}: expected 1206×2622, got {shot.size}")
    # Measured on the 1206×2622 idle/running captures.
    # Ring outer ≈ x 208–997, y 360–1149. Status line ends by y 1224.
    # Header badge ends near y 328; subtitle starts near y 1264.
    box = (157, 336, 1049, 1228)
    if box[2] - box[0] != box[3] - box[1]:
        raise SystemExit(f"ring crop is not square: {box}")
    crop = shot.crop(box)
    return crop.resize((side, side), Image.Resampling.LANCZOS)


def paste_card(base: Image.Image, art: Image.Image, xy: tuple[int, int], radius: int) -> None:
    w, h = art.size
    shadow = Image.new("L", (w + 36, h + 36), 0)
    ImageDraw.Draw(shadow).rounded_rectangle((8, 14, w + 20, h + 26), radius=radius + 6, fill=70)
    shadow = shadow.filter(ImageFilter.GaussianBlur(16))
    shade = Image.new("RGB", shadow.size, (196, 214, 204))
    base.paste(shade, (xy[0] - 10, xy[1] - 6), shadow)

    mask = Image.new("L", (w, h), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, w - 1, h - 1), radius=radius, fill=255)
    base.paste(art, xy, mask)

    border = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    ImageDraw.Draw(border).rounded_rectangle(
        (1, 1, w - 2, h - 2), radius=radius, outline=(36, 70, 52, 36), width=3
    )
    layered = Image.alpha_composite(base.crop((xy[0], xy[1], xy[0] + w, xy[1] + h)).convert("RGBA"), border)
    base.paste(layered.convert("RGB"), xy, mask)


def draw_stack(
    draw: ImageDraw.ImageDraw,
    x: int,
    y: int,
    title_size: int,
    sub_size: int,
    brand_size: int,
    align: str = "left",
    max_width: int | None = None,
) -> int:
    brand_f = font(brand_size, "semibold")
    title_f = font(title_size, "semibold")
    sub_f = font(sub_size, "regular")

    def place(text: str, fnt: ImageFont.ImageFont, fill: tuple[int, int, int], top: int) -> None:
        tw = text_width(draw, text, fnt)
        left = x if align == "left" else x - tw // 2
        if align == "left" and max_width is not None:
            left = x
        draw.text((left, top), text, fill=fill, font=fnt)

    place(BRAND_MARK, brand_f, BRAND_STRONG, y)
    y += int(brand_size * 1.15) + 13
    place(TITLE, title_f, INK, y)
    y += title_size + 21
    place(SUB, sub_f, MUTED, y)
    return y + sub_size


def build_header() -> Image.Image:
    """3840×1646. Safe area 1646×661 at (1097, 493)."""
    W, H = 3840, 1646
    img = gradient((W, H))
    draw = ImageDraw.Draw(img)

    sx, sy, sw, sh = 1097, 493, 1646, 661
    inset = 34
    card = 543  # fills the 661 safe height with a 59 px margin
    card_x = sx + sw - inset - card
    card_y = sy + (sh - card) // 2
    paste_card(img, ring_hero("iphone-medium-01_idle_start.png", card), (card_x, card_y), radius=55)

    text_x = sx + inset
    # Vertically center the three-line stack in the safe area.
    stack_h = 34 + 13 + 89 + 21 + 34
    text_y = sy + (sh - stack_h) // 2
    draw_stack(draw, text_x, text_y, title_size=89, sub_size=34, brand_size=34, align="left")
    return img


def build_search() -> Image.Image:
    """3840×2560. Safe area 2168×1030 at (836, 765)."""
    W, H = 3840, 2560
    img = gradient((W, H))
    draw = ImageDraw.Draw(img)

    sx, sy, sw, sh = 836, 765, 2168, 1030
    inset = 55
    card = 843
    card_x = sx + sw - inset - card
    card_y = sy + (sh - card) // 2
    paste_card(img, ring_hero("iphone-medium-02_running.png", card), (card_x, card_y), radius=89)

    text_x = sx + inset
    stack_h = 42 + 13 + 110 + 21 + 40
    text_y = sy + (sh - stack_h) // 2 - 21
    bottom = draw_stack(draw, text_x, text_y, title_size=110, sub_size=40, brand_size=42, align="left")

    chips = ("默认 5 分钟", "结束提醒", "本机保存")
    chip_f = font(32, "medium")
    chip_y = bottom + 55
    chip_x = text_x
    for label in chips:
        tw = text_width(draw, label, chip_f)
        pad_x, pad_y = 28, 16
        box = (chip_x, chip_y, chip_x + tw + pad_x * 2, chip_y + 32 + pad_y * 2)
        draw.rounded_rectangle(box, radius=21, fill=(255, 255, 255), outline=(196, 220, 206), width=2)
        draw.text((chip_x + pad_x, chip_y + pad_y - 2), label, fill=BRAND_STRONG, font=chip_f)
        chip_x = box[2] + 21
    return img


def build_universal() -> Image.Image:
    """5244×2950. Safe area 1402×962 at (1921, 660), above the midline."""
    W, H = 5244, 2950
    img = gradient((W, H))
    draw = ImageDraw.Draw(img)

    sx, sy, sw, sh = 1921, 660, 1402, 962
    card = 521
    text_bottom = draw_stack(
        draw, W // 2, sy + 34, title_size=72, sub_size=32, brand_size=32, align="center"
    )
    card_x = sx + (sw - card) // 2
    card_y = min(text_bottom + 34, sy + sh - card - 21)
    paste_card(img, ring_hero("iphone-medium-01_idle_start.png", card), (card_x, card_y), radius=55)
    return img


def save_rgb_png(img: Image.Image, path: Path) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    rgb = img.convert("RGB")
    if rgb.mode != "RGB":
        raise SystemExit(f"{path.name}: expected RGB, got {rgb.mode}")
    rgb.save(path, format="PNG", optimize=True)
    print(f"wrote {path.name}  {rgb.size[0]}x{rgb.size[1]}  mode={rgb.mode}")


def assert_inside(img: Image.Image, box: tuple[int, int, int, int], label: str) -> None:
    """Fail if title ink or the timer ring leaks outside the art safe area.

    Background and card shadows stay pale. Ink digits and the brand-green ring
    are the key artwork that must survive App Store cropping.
    """
    x0, y0, x1, y1 = box
    px = img.load()
    w, h = img.size
    leaks = 0
    for y in range(0, h, 2):
        for x in range(0, w, 2):
            if x0 <= x < x1 and y0 <= y < y1:
                continue
            r, g, b = px[x, y]
            ink = r < 70 and g < 90 and b < 80
            ring = g > 130 and r < 90 and b < 140 and g - r > 60
            if ink or ring:
                leaks += 1
    if leaks:
        raise SystemExit(f"{label}: {leaks} key pixels outside safe area")


def main() -> None:
    header = build_header()
    search = build_search()
    universal = build_universal()
    assert_inside(header, (1097, 493, 1097 + 1646, 493 + 661), "header")
    assert_inside(search, (836, 765, 836 + 2168, 765 + 1030), "search")
    assert_inside(universal, (1921, 660, 1921 + 1402, 660 + 962), "universal")
    save_rgb_png(header, OUT / "header-21x9-3840x1646.png")
    save_rgb_png(search, OUT / "search-3x2-3840x2560.png")
    save_rgb_png(universal, OUT / "header-universal-5244x2950.png")
    print("\nUpload ASC → 产品页面信息 → 标题和搜索结果")
    print(f"  标题:     {OUT / 'header-21x9-3840x1646.png'}")
    print(f"  搜索结果: {OUT / 'search-3x2-3840x2560.png'}")


if __name__ == "__main__":
    main()
