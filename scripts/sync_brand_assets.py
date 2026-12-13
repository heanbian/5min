#!/usr/bin/env python3
# Copyright 2026 MA HONG
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#     http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.
"""Sync unified brand mark (timer ring + 5) across all client ends.

Replaces the old 5min wordmark with the official circular mark everywhere:
  Web / Chrome extension / Android / iOS / HarmonyOS / WeChat mini-program.

Run from repo root:
  python3 scripts/sync_brand_assets.py
"""
from __future__ import annotations

import shutil
import struct
import sys
import zlib
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(Path(__file__).resolve().parent))
from brand_mark import (  # noqa: E402
    ADAPTIVE_SCALE,
    BG,
    BRAND,
    GLOW,
    draw_mark,
    resize_mark,
    save_png,
    write_android_monochrome_xml,
    write_logo_svg,
)

WEB = ROOT / "5min-web" / "public"
CHROME = ROOT / "5min-chrome-extension"
ANDROID = ROOT / "5min-android-app"
IOS = ROOT / "5min-ios-app"
HARMONY = ROOT / "5min-harmony-app"
MP = ROOT / "5min-mp"

LEGACY_MIPMAP = {
    "mipmap-mdpi": 48,
    "mipmap-hdpi": 72,
    "mipmap-xhdpi": 96,
    "mipmap-xxhdpi": 144,
    "mipmap-xxxhdpi": 192,
}


def round_mask(src: Image.Image) -> Image.Image:
    """Circular crop with supersampled mask (avoids jagged round-launcher edges)."""
    size = src.size[0]
    ssaa = 4
    hi = size * ssaa
    mask_hi = Image.new("L", (hi, hi), 0)
    ImageDraw.Draw(mask_hi).ellipse((0, 0, hi - 1, hi - 1), fill=255)
    # BOX on integer SSAA — Lanczos rings into dark edge spikes on the circle.
    mask = mask_hi.resize((size, size), Image.Resampling.BOX)
    out = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    out.paste(src, (0, 0))
    # Preserve existing alpha under the soft circle
    src_a = src.getchannel("A")
    soft = ImageChops.multiply(src_a, mask)
    out.putalpha(soft)
    return out


def write_ico(path: Path, images: list[tuple[int, bytes]]) -> None:
    count = len(images)
    offset = 6 + count * 16
    entries = []
    for size, png in images:
        entry = bytearray(16)
        entry[0] = 0 if size >= 256 else size
        entry[1] = 0 if size >= 256 else size
        struct.pack_into("<HH", entry, 4, 1, 32)  # planes, bitcount
        struct.pack_into("<II", entry, 8, len(png), offset)  # bytes, offset
        offset += len(png)
        entries.append(bytes(entry))
    head = struct.pack("<HHH", 0, 1, count)
    path.write_bytes(head + b"".join(entries) + b"".join(png for _, png in images))


def _png_bytes(im: Image.Image) -> bytes:
    from io import BytesIO

    buf = BytesIO()
    im.save(buf, format="PNG", optimize=True)
    return buf.getvalue()


def sync_web(icon: Image.Image, logo: Image.Image) -> None:
    img = WEB / "img"
    img.mkdir(parents=True, exist_ok=True)
    write_logo_svg(img / "logo.svg")
    save_png(resize_mark(logo, 512), img / "logo.png")
    # Opaque icon art for PWA / maskable (transparent logo.png is wrong for maskable).
    save_png(resize_mark(icon, 512), img / "icon-512.png")
    fav16 = resize_mark(icon, 16)
    fav32 = resize_mark(icon, 32)
    save_png(fav32, img / "favicon-32.png")
    save_png(resize_mark(icon, 180), img / "apple-touch-icon.png")
    write_ico(
        WEB / "favicon.ico",
        [(16, _png_bytes(fav16)), (32, _png_bytes(fav32))],
    )


def sync_android(icon: Image.Image, fg: Image.Image, logo: Image.Image) -> None:
    play = ANDROID / "store" / "artwork"
    res = ANDROID / "app" / "src" / "main" / "res"
    save_png(icon, play / "ic_launcher_1024.png")
    save_png(resize_mark(icon, 512), play / "ic_launcher_512.png")
    save_png(fg, play / "ic_launcher_foreground_1080.png")

    nodpi = res / "drawable-nodpi"
    save_png(fg, nodpi / "ic_launcher_foreground.png")
    # Drop vector foreground if present (avoid drift)
    fg_xml = res / "drawable" / "ic_launcher_foreground.xml"
    if fg_xml.exists():
        fg_xml.unlink()

    # Draw each density natively (avoids downsample ringing at gap ends).
    for folder, px in LEGACY_MIPMAP.items():
        square = draw_mark(px, mode="icon")
        save_png(square, res / folder / "ic_launcher.png")
        save_png(round_mask(square), res / folder / "ic_launcher_round.png")

    save_png(resize_mark(logo, 512), res / "drawable" / "logo.png")
    # Themed icon silhouette — same φ geometry as the colour mark.
    write_android_monochrome_xml(res / "drawable" / "ic_launcher_monochrome.xml")


def sync_ios(icon: Image.Image, fg: Image.Image, logo: Image.Image) -> None:
    appicon = IOS / "FiveMin" / "Assets.xcassets" / "AppIcon.appiconset"
    logoset = IOS / "FiveMin" / "Assets.xcassets" / "Logo.imageset"
    store = IOS / "store" / "artwork"
    appicon.mkdir(parents=True, exist_ok=True)
    logoset.mkdir(parents=True, exist_ok=True)
    store.mkdir(parents=True, exist_ok=True)

    # App Store rejects alpha on marketing icon
    save_png(icon, appicon / "AppIcon.png", flatten_rgb=BG[:3])
    (appicon / "Contents.json").write_text(
        """{
  "images" : [
    {
      "filename" : "AppIcon.png",
      "idiom" : "universal",
      "platform" : "ios",
      "size" : "1024x1024"
    }
  ],
  "info" : { "author" : "xcode", "version" : 1 }
}
""",
        encoding="utf-8",
    )
    # Header mark ≈ 26–32 pt → ship true 1x/2x/3x (96/192/288) for crisp φ edges.
    logo1 = resize_mark(logo, 96)
    logo2 = resize_mark(logo, 192)
    logo3 = resize_mark(logo, 288)
    logo512 = resize_mark(logo, 512)
    # Scale lives in Contents.json. Avoid @2x/@3x in the filename — actool
    # treats that suffix as a scale marker and then reports a missing extension.
    save_png(logo1, logoset / "logo.png")
    save_png(logo2, logoset / "logo-2x.png")
    save_png(logo3, logoset / "logo-3x.png")
    for stale in ("wendy.h@example.net", "carol.w@example.org"):
        old = logoset / stale
        if old.exists():
            old.unlink()
    (logoset / "Contents.json").write_text(
        """{
  "images" : [
    { "filename" : "logo.png", "idiom" : "universal", "scale" : "1x" },
    { "filename" : "logo-2x.png", "idiom" : "universal", "scale" : "2x" },
    { "filename" : "logo-3x.png", "idiom" : "universal", "scale" : "3x" }
  ],
  "info" : { "author" : "xcode", "version" : 1 }
}
""",
        encoding="utf-8",
    )
    save_png(resize_mark(icon, 512), store / "ic_launcher_512.png")
    save_png(icon, store / "ic_launcher_1024.png")
    save_png(fg, store / "ic_launcher_foreground_1080.png")
    save_png(logo512, store / "logo.png")


def sync_harmony(icon: Image.Image, fg: Image.Image, logo: Image.Image) -> None:
    app_media = HARMONY / "AppScope" / "resources" / "base" / "media"
    entry_media = HARMONY / "entry" / "src" / "main" / "resources" / "base" / "media"
    store = HARMONY / "store" / "artwork"
    app_media.mkdir(parents=True, exist_ok=True)
    entry_media.mkdir(parents=True, exist_ok=True)
    store.mkdir(parents=True, exist_ok=True)

    bg = Image.new("RGBA", (1080, 1080), BG)
    # Glow diameter matches adaptive mark glow (φ air outside outer ring).
    from brand_mark import MarkGeometry

    geo_fg = MarkGeometry(1080 * ADAPTIVE_SCALE)
    glow_d = 2.0 * geo_fg.glow_r
    glow_pad = (1080 - glow_d) * 0.5
    glow = Image.new("RGBA", (1080 * 4, 1080 * 4), (0, 0, 0, 0))
    ImageDraw.Draw(glow).ellipse(
        (
            glow_pad * 4,
            glow_pad * 4,
            (glow_pad + glow_d) * 4,
            (glow_pad + glow_d) * 4,
        ),
        fill=GLOW,
    )
    glow = resize_mark(glow, 1080)
    bg.alpha_composite(glow)
    save_png(resize_mark(bg, 512), app_media / "background.png")
    save_png(resize_mark(fg, 512), app_media / "foreground.png")
    (app_media / "layered_image.json").write_text(
        '{\n  "layered-image": {\n    "background": "$media:background",\n'
        '    "foreground": "$media:foreground"\n  }\n}\n',
        encoding="utf-8",
    )
    icon512 = resize_mark(icon, 512)
    save_png(icon512, entry_media / "icon.png")
    logo512 = resize_mark(logo, 512)
    save_png(logo512, entry_media / "logo.png")

    save_png(icon512, store / "ic_launcher_512.png")
    save_png(icon, store / "ic_launcher_1024.png")
    save_png(fg, store / "ic_launcher_foreground_1080.png")
    # AppGallery small icon slot
    save_png(resize_mark(icon, 216), store / "ic_launcher_216.png")


def sync_mp(logo: Image.Image, icon: Image.Image) -> None:
    assets = MP / "assets"
    assets.mkdir(parents=True, exist_ok=True)
    logo512 = resize_mark(logo, 512)
    icon512 = resize_mark(icon, 512)
    save_png(logo512, assets / "logo.png")
    # mini-program share / legacy icon slot — same circular mark (drop old wordmark)
    save_png(icon512, assets / "share.png")
    save_png(icon512, assets / "icon.png")


def sync_chrome(logo: Image.Image, icon: Image.Image) -> None:
    if not CHROME.exists():
        return
    img = CHROME / "img"
    icons = CHROME / "icons"
    store = CHROME / "store" / "artwork"
    img.mkdir(parents=True, exist_ok=True)
    icons.mkdir(parents=True, exist_ok=True)
    store.mkdir(parents=True, exist_ok=True)
    write_logo_svg(img / "logo.svg")
    save_png(resize_mark(logo, 512), img / "logo.png")
    fav16 = resize_mark(icon, 16)
    fav32 = resize_mark(icon, 32)
    save_png(fav32, img / "favicon-32.png")
    save_png(resize_mark(icon, 180), img / "apple-touch-icon.png")
    write_ico(
        CHROME / "favicon.ico",
        [(16, _png_bytes(fav16)), (32, _png_bytes(fav32))],
    )
    for size in (16, 32, 48, 128):
        save_png(resize_mark(icon, size), icons / f"icon-{size}.png")
    save_png(resize_mark(icon, 128), store / "icon-128.png")
    save_png(resize_mark(icon, 48), store / "icon-48.png")


def main() -> None:
    icon = draw_mark(1024, mode="icon")
    fg = draw_mark(1080, mode="adaptive")
    logo = draw_mark(1024, mode="logo")

    sync_web(icon, logo)
    sync_chrome(logo, icon)
    sync_android(icon, fg, logo)
    sync_ios(icon, fg, logo)
    sync_harmony(icon, fg, logo)
    sync_mp(logo, icon)

    print("OK — unified brand mark synced (数学之美)")
    print(f"  brand green #{BRAND[0]:02X}{BRAND[1]:02X}{BRAND[2]:02X}")
    print(f"  adaptive scale {ADAPTIVE_SCALE:.4f} (66/108 safe · outer 26/32 S)")
    for rel in (
        "5min-web/public/img/logo.svg",
        "5min-web/public/img/logo.png",
        "5min-web/public/img/icon-512.png",
        "5min-chrome-extension/favicon.ico",
        "5min-chrome-extension/icons/icon-128.png",
        "5min-android-app/app/src/main/res/drawable/logo.png",
        "5min-android-app/app/src/main/res/drawable/ic_launcher_monochrome.xml",
        "5min-android-app/store/artwork/ic_launcher_1024.png",
        "5min-ios-app/FiveMin/Assets.xcassets/Logo.imageset/logo-3x.png",
        "5min-ios-app/FiveMin/Assets.xcassets/AppIcon.appiconset/AppIcon.png",
        "5min-harmony-app/entry/src/main/resources/base/media/logo.png",
        "5min-mp/assets/logo.png",
    ):
        p = ROOT / rel
        print(f"  {'✓' if p.exists() else '✗'} {rel}")


if __name__ == "__main__":
    main()
