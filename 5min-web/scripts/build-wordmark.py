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
"""Build big-tech product wordmark → public/img/logo.svg

Solid Plus Jakarta Sans Bold outlines, two-tone lockup, optical tracking.
The i-tittle is a black circle (stem stays brand green).
Requires: pip install fonttools brotli
"""
from __future__ import annotations

import re
import sys
from pathlib import Path

try:
    from fontTools.misc.transform import Transform
    from fontTools.pens.svgPathPen import SVGPathPen
    from fontTools.pens.transformPen import TransformPen
    from fontTools.ttLib import TTFont
except ImportError:
    sys.stderr.write("Need fonttools + brotli: pip install fonttools brotli\n")
    sys.exit(1)

ROOT = Path(__file__).resolve().parents[1]
FONT = ROOT / "public" / "fonts" / "PlusJakartaSans-Bold.woff2"
OUT = ROOT / "public" / "img" / "logo.svg"

TARGET_CAP = 26.5
BASELINE = 29.2
PAD = 1.0
GAP = {"5": 0.35, "m": -0.55, "i": -0.45, "n": 0.0}
COLOR = {"5": "#1A1A1A", "m": "#2F9A68", "i": "#2F9A68", "n": "#2F9A68"}
I_DOT = "#1A1A1A"


def round_path(d: str) -> str:
    return re.sub(r"-?\d+\.\d+", lambda m: f"{float(m.group(0)):.2f}", d)


def path_ys(d: str) -> list[float]:
    nums = [float(n) for n in re.findall(r"[-+]?\d+\.?\d*", d)]
    return nums[1::2]


def main() -> None:
    font = TTFont(FONT)
    gs = font.getGlyphSet()
    cmap = font.getBestCmap()
    hmtx = font["hmtx"]
    scale = TARGET_CAP / font["OS/2"].sCapHeight

    x = PAD
    parts: list[str] = []
    for ch in "5min":
        name = cmap[ord(ch)]
        pen = SVGPathPen(gs)
        t = Transform(scale, 0, 0, -scale, x, BASELINE)
        gs[name].draw(TransformPen(pen, t))
        d = round_path(pen.getCommands())

        if ch == "i":
            subs = [s.strip() for s in re.split(r"(?<=[Zz])\s*(?=[Mm])", d) if s.strip()]
            stem_d = max(subs, key=lambda s: max(path_ys(s) or [0]))
            tittle_d = min(subs, key=lambda s: min(path_ys(s) or [0]))
            parts.append(f'<path fill="{COLOR[ch]}" d="{stem_d}"/>')
            nums = [float(n) for n in re.findall(r"[-+]?\d+\.?\d*", tittle_d)]
            xs, ys = nums[0::2], nums[1::2]
            cx = (min(xs) + max(xs)) / 2
            cy = (min(ys) + max(ys)) / 2
            r = min(max(xs) - min(xs), max(ys) - min(ys)) / 2
            parts.append(f'<circle cx="{cx:.2f}" cy="{cy:.2f}" r="{r:.2f}" fill="{I_DOT}"/>')
        else:
            parts.append(f'<path fill="{COLOR[ch]}" d="{d}"/>')
        x += hmtx[name][0] * scale + GAP[ch]

    vb = int(round(x + PAD))
    OUT.write_text(
        f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {vb} 32" '
        f'role="img" aria-label="5min">\n'
        + "".join(f"  {p}\n" for p in parts)
        + "</svg>\n"
    )
    print(f"wrote {OUT.relative_to(ROOT)} viewBox=0 0 {vb} 32")


if __name__ == "__main__":
    main()
