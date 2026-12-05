#!/usr/bin/env python3
# Copyright 2026 学记宝 / heanbian
# Licensed under the Apache License, Version 2.0
"""Generate Chrome extension icons from img/logo.png.

CWS listing icon guidance: circular artwork ≈112px diameter inside a 128px canvas.
Toolbar sizes 16/32/48 use the full mark.
"""

from __future__ import annotations

from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
SRC = ROOT / "img" / "logo.png"
OUT = ROOT / "icons"
STORE = ROOT / "store" / "artwork"


def fit_circular(src: Image.Image, canvas: int, diameter: int) -> Image.Image:
    mark = src.resize((diameter, diameter), Image.Resampling.LANCZOS)
    out = Image.new("RGBA", (canvas, canvas), (0, 0, 0, 0))
    offset = (canvas - diameter) // 2
    out.paste(mark, (offset, offset), mark)
    return out


def main() -> None:
    if not SRC.exists():
        raise SystemExit(f"missing {SRC}")
    OUT.mkdir(parents=True, exist_ok=True)
    STORE.mkdir(parents=True, exist_ok=True)
    im = Image.open(SRC).convert("RGBA")

    for size in (16, 32, 48):
        im.resize((size, size), Image.Resampling.LANCZOS).save(OUT / f"icon-{size}.png")
        print("wrote", OUT / f"icon-{size}.png")

    # 128: ~112px circular mark + transparent padding (CWS circular guidance).
    icon128 = fit_circular(im, 128, 112)
    icon128.save(OUT / "icon-128.png")
    print("wrote", OUT / "icon-128.png")
    icon128.save(STORE / "icon-128.png")
    im.resize((48, 48), Image.Resampling.LANCZOS).save(STORE / "icon-48.png")
    print("wrote store artwork icons")


if __name__ == "__main__":
    main()
