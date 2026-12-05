#!/usr/bin/env python3
# Copyright 2026 学记宝 / heanbian
# Licensed under the Apache License, Version 2.0
"""Compose a Chrome Web Store screenshot (1280×800) from a side-panel capture.

Example:
  python3 scripts/compose-store-shot.py \\
    --panel /tmp/panel.png \\
    --out store/artwork/screenshots/01_idle_start.png
"""

from __future__ import annotations

import argparse
from pathlib import Path

from PIL import Image

W, H = 1280, 800
BG = (238, 246, 241, 255)  # --bg #eef6f1
PANEL_MAX_W = 420
PANEL_MAX_H = 760


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--panel", type=Path, required=True, help="Side panel PNG/JPEG capture")
    ap.add_argument("--out", type=Path, required=True, help="Output 1280x800 PNG")
    ap.add_argument("--bg", default="#eef6f1", help="Canvas background hex")
    args = ap.parse_args()

    if not args.panel.exists():
        raise SystemExit(f"missing panel image: {args.panel}")

    hex_color = args.bg.lstrip("#")
    if len(hex_color) != 6:
        raise SystemExit("bg must be #RRGGBB")
    bg = tuple(int(hex_color[i : i + 2], 16) for i in (0, 2, 4)) + (255,)

    canvas = Image.new("RGBA", (W, H), bg)
    panel = Image.open(args.panel).convert("RGBA")

    scale = min(PANEL_MAX_W / panel.width, PANEL_MAX_H / panel.height, 1.0)
    new_size = (max(1, int(panel.width * scale)), max(1, int(panel.height * scale)))
    if new_size != panel.size:
        panel = panel.resize(new_size, Image.Resampling.LANCZOS)

    x = (W - panel.width) // 2
    y = (H - panel.height) // 2
    canvas.alpha_composite(panel, (x, y))

    args.out.parent.mkdir(parents=True, exist_ok=True)
    canvas.convert("RGB").save(args.out, format="PNG", optimize=True)
    print(f"wrote {args.out} ({W}x{H})")


if __name__ == "__main__":
    main()
