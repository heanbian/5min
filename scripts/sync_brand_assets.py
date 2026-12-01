#!/usr/bin/env python3
# Copyright 2026 学记宝 / heanbian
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
"""Sync unified brand mark (timer ring + 5) across all five ends.

Replaces the old 5min wordmark with the official circular mark everywhere:
  Web / Android / iOS / HarmonyOS / WeChat mini-program.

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
from brand_mark import BG, BRAND, GLOW, draw_mark, save_png, write_logo_svg  # noqa: E402

WEB = ROOT / "5min-web" / "public"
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
    mask = mask_hi.resize((size, size), Image.Resampling.LANCZOS)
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


def sync_web(icon: Image.Image, logo: Image.Image) -> None:
    img = WEB / "img"
    img.mkdir(parents=True, exist_ok=True)
    write_logo_svg(img / "logo.svg")
    save_png(logo.resize((512, 512), Image.Resampling.LANCZOS), img / "logo.png")
    # OG / PWA often prefer the filled icon
    save_png(icon.resize((512, 512), Image.Resampling.LANCZOS), img / "logo-icon.png")
    fav16 = icon.resize((16, 16), Image.Resampling.LANCZOS)
    fav32 = icon.resize((32, 32), Image.Resampling.LANCZOS)
    save_png(fav32, img / "favicon-32.png")
    save_png(icon.resize((180, 180), Image.Resampling.LANCZOS), img / "apple-touch-icon.png")
    from io import BytesIO

    def png_bytes(im: Image.Image) -> bytes:
        buf = BytesIO()
        im.save(buf, format="PNG", optimize=True)
        return buf.getvalue()

    write_ico(
        WEB / "favicon.ico",
        [(16, png_bytes(fav16)), (32, png_bytes(fav32))],
    )


def sync_android(icon: Image.Image, fg: Image.Image, logo: Image.Image) -> None:
    play = ANDROID / "store" / "artwork"
    res = ANDROID / "app" / "src" / "main" / "res"
    save_png(icon, play / "ic_launcher_1024.png")
    save_png(icon.resize((512, 512), Image.Resampling.LANCZOS), play / "ic_launcher_512.png")
    save_png(fg, play / "ic_launcher_foreground_1080.png")

    nodpi = res / "drawable-nodpi"
    save_png(fg, nodpi / "ic_launcher_foreground.png")
    # Drop vector foreground if present (avoid drift)
    fg_xml = res / "drawable" / "ic_launcher_foreground.xml"
    if fg_xml.exists():
        fg_xml.unlink()

    for folder, px in LEGACY_MIPMAP.items():
        square = icon.resize((px, px), Image.Resampling.LANCZOS)
        save_png(square, res / folder / "ic_launcher.png")
        save_png(round_mask(square), res / folder / "ic_launcher_round.png")

    save_png(logo.resize((512, 512), Image.Resampling.LANCZOS), res / "drawable" / "logo.png")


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
    logo512 = logo.resize((512, 512), Image.Resampling.LANCZOS)
    save_png(logo512, logoset / "logo.png")
    (logoset / "Contents.json").write_text(
        """{
  "images" : [
    { "filename" : "logo.png", "idiom" : "universal", "scale" : "1x" },
    { "filename" : "logo.png", "idiom" : "universal", "scale" : "2x" },
    { "filename" : "logo.png", "idiom" : "universal", "scale" : "3x" }
  ],
  "info" : { "author" : "xcode", "version" : 1 }
}
""",
        encoding="utf-8",
    )
    save_png(icon.resize((512, 512), Image.Resampling.LANCZOS), store / "ic_launcher_512.png")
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
    # Supersampled glow disc — avoids jagged adaptive-icon background edges.
    glow = Image.new("RGBA", (1080 * 4, 1080 * 4), (0, 0, 0, 0))
    ImageDraw.Draw(glow).ellipse((180 * 4, 180 * 4, 900 * 4, 900 * 4), fill=GLOW)
    glow = glow.resize((1080, 1080), Image.Resampling.LANCZOS)
    bg.alpha_composite(glow)
    save_png(bg.resize((512, 512), Image.Resampling.LANCZOS), app_media / "background.png")
    save_png(fg.resize((512, 512), Image.Resampling.LANCZOS), app_media / "foreground.png")
    (app_media / "layered_image.json").write_text(
        '{\n  "layered-image": {\n    "background": "$media:background",\n'
        '    "foreground": "$media:foreground"\n  }\n}\n',
        encoding="utf-8",
    )
    icon512 = icon.resize((512, 512), Image.Resampling.LANCZOS)
    save_png(icon512, app_media / "app_icon.png")
    save_png(icon512, entry_media / "icon.png")
    logo512 = logo.resize((512, 512), Image.Resampling.LANCZOS)
    save_png(logo512, entry_media / "logo.png")
    save_png(logo512, app_media / "logo.png")

    save_png(icon512, store / "ic_launcher_512.png")
    save_png(icon, store / "ic_launcher_1024.png")
    save_png(fg, store / "ic_launcher_foreground_1080.png")
    # Harmony small icon variant
    save_png(icon.resize((216, 216), Image.Resampling.LANCZOS), store / "ic_launcher_216.png")


def sync_mp(logo: Image.Image, icon: Image.Image) -> None:
    assets = MP / "assets"
    assets.mkdir(parents=True, exist_ok=True)
    logo512 = logo.resize((512, 512), Image.Resampling.LANCZOS)
    icon512 = icon.resize((512, 512), Image.Resampling.LANCZOS)
    save_png(logo512, assets / "logo.png")
    # mini-program share / legacy icon slot — same circular mark (drop old wordmark)
    save_png(icon512, assets / "share.png")
    save_png(icon512, assets / "icon.png")


def main() -> None:
    icon = draw_mark(1024, mode="icon")
    fg = draw_mark(1080, mode="adaptive")
    logo = draw_mark(1024, mode="logo")

    sync_web(icon, logo)
    sync_android(icon, fg, logo)
    sync_ios(icon, fg, logo)
    sync_harmony(icon, fg, logo)
    sync_mp(logo, icon)

    print("OK — unified brand mark synced (no wordmark)")
    print(f"  brand green #{BRAND[0]:02X}{BRAND[1]:02X}{BRAND[2]:02X}")
    for rel in (
        "5min-web/public/img/logo.svg",
        "5min-web/public/img/logo.png",
        "5min-android-app/app/src/main/res/drawable/logo.png",
        "5min-android-app/store/artwork/ic_launcher_1024.png",
        "5min-ios-app/FiveMin/Assets.xcassets/Logo.imageset/logo.png",
        "5min-ios-app/FiveMin/Assets.xcassets/AppIcon.appiconset/AppIcon.png",
        "5min-harmony-app/entry/src/main/resources/base/media/logo.png",
        "5min-mp/assets/logo.png",
    ):
        p = ROOT / rel
        print(f"  {'✓' if p.exists() else '✗'} {rel}")


if __name__ == "__main__":
    main()
