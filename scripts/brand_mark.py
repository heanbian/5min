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
"""Official 5min brand mark — mathematically constructed timer + 5.

Construction constants (one geometry for SVG + raster):

  φ     = (1+√5)/2
  Five minutes on a clock = 360° × 5/60 = 30°
  → the *visible* open arc (mint between green round-caps) is exactly 30°
  → gap runs from 12 o'clock counterclockwise toward 11 (not centered on 12)
  → centerline gap is widened by 2·asin((W/2)/R) so round linecaps do not eat the 5 minutes
  Five  = upright 苹果体 (SF NS Semibold, display opsz) — no italic
  R     = 3/8 · S               → ring midline on an 8-module square grid
  W     = 1/16 · S = R/6        → stroke from the same module
  Air   = W/φ                   → golden breath between ring inner edge and disc
  FiveH = DiscØ / φ             → digit inscribed by golden ratio
          (disc radius split φ⁻¹ glyph + φ⁻² padding)
  Center = ink-mass centroid    → shoelace center of the filled 「5」
  Optical Y = −FiveH/(φ·32)     → classic digit lift (bowl mass reads heavy)
  Adaptive scale = (66/108)/(26/32)
          → Android/Harmony safe zone fits outer ring (R+W/2)

Used by sync_brand_assets.py.
"""
from __future__ import annotations

import math
import re
from dataclasses import dataclass
from pathlib import Path

from PIL import Image, ImageDraw

BRAND = (0x2F, 0x9A, 0x68, 255)
INK = (0x1A, 0x1A, 0x1A, 255)
BG = (0xEE, 0xF6, 0xF1, 255)
GLOW = (0xDF, 0xF0, 0xE6, 255)
SOFT = (0xB7, 0xDF, 0xC8, 255)
TRACK = (0xCF, 0xE0, 0xD6, 255)
DISC_ICON = (255, 255, 255, 245)
DISC_LOGO = (255, 255, 255, 230)

PHI = (1.0 + math.sqrt(5.0)) / 2.0
INV_PHI = 1.0 / PHI
# Visible open arc = five minutes on a 60-minute clock face.
FIVE_MINUTES_DEG = 360.0 * 5.0 / 60.0  # 30°
SHEAR = 0.0  # upright 苹果体 — no italic
# Outer ring diameter / S = 2·(R + W/2) = 26/32. Android adaptive safe = 66/108.
ADAPTIVE_SCALE = (66.0 / 108.0) / (26.0 / 32.0)
# Typographic optical lift (y-down): bowl-heavy glyphs sit slightly high of centroid.
FIVE_OPTICAL_LIFT_DIV = PHI * 32.0

# Upright 苹果体 "5" from SF NS Semibold @ display opsz (y-down outline).
FIVE_RAW = (
    "M640.23 24.63Q490.20 24.63 375.89 -30.11Q261.58 -84.85 194.21 -179.38Q126.83 "
    "-273.92 117.10 -393.13L116.10 -406.35H357.70L359.01 -398.98Q369.28 -338.75 "
    "407.53 -289.96Q445.78 -241.16 506.07 -212.91Q566.36 -184.66 641.60 -184.66Q "
    "727.57 -184.66 793.38 -221.12Q859.20 -257.58 896.29 -322.42Q933.38 -387.27 "
    "933.38 -471.60V-473.60Q933.38 -556.57 895.95 -620.41Q858.52 -684.25 793.22 "
    "-720.55Q727.93 -756.85 643.33 -756.85Q581.73 -756.85 528.89 -739.15Q476.05 "
    "-721.45 435.01 -686.32Q414.75 -669.27 397.09 -648.74Q379.43 -628.22 366.38 "
    "-604.48H141.83L210.77 -1443.00H1096.61V-1232.34H417.03L376.58 -797.05H381.85Q "
    "413.63 -846.05 462.52 -880.16Q511.41 -914.27 573.89 -932.53Q636.36 -950.80 "
    "708.26 -950.80Q846.31 -950.80 953.02 -889.59Q1059.73 -828.38 1120.91 -721.99Q "
    "1182.10 -615.60 1182.10 -478.18V-476.18Q1182.10 -328.07 1113.09 -215.01Q "
    "1044.08 -101.95 921.91 -38.66Q799.73 24.63 640.23 24.63Z"
)
FIVE_BBOX = (116.10, 1182.10, -1443.00, 24.63)


@dataclass(frozen=True)
class MarkGeometry:
    """All lengths from canvas size S — single source for SVG & raster."""

    size: float

    @property
    def cx(self) -> float:
        return self.size * 0.5

    @property
    def cy(self) -> float:
        return self.size * 0.5

    @property
    def r_mid(self) -> float:
        return self.size * 3.0 / 8.0

    @property
    def stroke(self) -> float:
        return self.size / 16.0

    @property
    def disc_r(self) -> float:
        return self.r_mid - self.stroke * 0.5 - self.stroke * INV_PHI

    @property
    def five_h(self) -> float:
        return (2.0 * self.disc_r) / PHI

    @property
    def glow_r(self) -> float:
        return self.r_mid + self.stroke * 0.5 + self.stroke * INV_PHI

    @property
    def cap_half_deg(self) -> float:
        """Angular half-width of a round linecap along the ring midline."""
        return math.degrees(math.asin(min(0.999, (self.stroke * 0.5) / self.r_mid)))

    @property
    def gap_centerline_deg(self) -> float:
        """Centerline gap so the clear opening between green caps equals five minutes."""
        return FIVE_MINUTES_DEG + 2.0 * self.cap_half_deg

    def gap_end_angles(self) -> tuple[float, float]:
        """Centerline endpoints (math deg, 0=east, -90=12 o'clock).

        Visible mint runs from 12 o'clock counterclockwise for five minutes:
          visible: [-90°, -90° - 30°]  (12 → 11)
        Round caps sit outside that span, so centerline ends are pushed outward:
          12-side (slightly toward 1): -90° + cap_half
          11-side (further toward 10): -90° - 30° - cap_half
        """
        top = -90.0
        cap = self.cap_half_deg
        a_12 = top + cap
        a_11 = top - FIVE_MINUTES_DEG - cap
        return a_12, a_11


def _quad_points(
    p0: tuple[float, float],
    p1: tuple[float, float],
    p2: tuple[float, float],
    steps: int = 20,
) -> list[tuple[float, float]]:
    """Densify SF curves for clean raster at large sizes."""
    out: list[tuple[float, float]] = []
    for i in range(steps + 1):
        t = i / steps
        u = 1.0 - t
        out.append(
            (
                u * u * p0[0] + 2 * u * t * p1[0] + t * t * p2[0],
                u * u * p0[1] + 2 * u * t * p1[1] + t * t * p2[1],
            )
        )
    return out


def _shoelace_centroid(poly: list[tuple[float, float]]) -> tuple[float, float]:
    """Area centroid of a simple polygon (screen y-down is fine — signed area)."""
    if len(poly) < 3:
        n = max(1, len(poly))
        return sum(p[0] for p in poly) / n, sum(p[1] for p in poly) / n
    a = cx_ = cy_ = 0.0
    for i, (x0, y0) in enumerate(poly):
        x1, y1 = poly[(i + 1) % len(poly)]
        cross = x0 * y1 - x1 * y0
        a += cross
        cx_ += (x0 + x1) * cross
        cy_ += (y0 + y1) * cross
    a *= 0.5
    if abs(a) < 1e-12:
        n = len(poly)
        return sum(p[0] for p in poly) / n, sum(p[1] for p in poly) / n
    return cx_ / (6.0 * a), cy_ / (6.0 * a)


def transform_five_path(
    cx: float,
    cy: float,
    target_h: float,
    *,
    shear: float = SHEAR,
    optical_lift: bool = True,
) -> tuple[str, tuple[float, float, float, float]]:
    """Scale upright SF glyph; translate so ink-mass centroid sits on (cx, cy).

    When optical_lift is on, nudge slightly upward (y-down) by FiveH/(φ·32) so the
    bowl-heavy 「5」 reads optically centered inside the disc.
    """
    bx0, bx1, by0, by1 = FIVE_BBOX
    bw, bh = bx1 - bx0, by1 - by0
    scale = target_h / bh
    lift = -(target_h / FIVE_OPTICAL_LIFT_DIV) if optical_lift else 0.0

    def xf_local(x: float, y: float) -> tuple[float, float]:
        # Center & scale (path y grows down). Optional shear kept for experiments.
        nx = (x - (bx0 + bw * 0.5)) * scale
        ny = (y - (by0 + bh * 0.5)) * scale
        if shear:
            nx = nx + shear * (-ny)
        return nx, ny

    tokens = re.findall(r"[MmLlHhVvQqTtCcSsAaZz]|-?\d*\.?\d+(?:e[-+]?\d+)?", FIVE_RAW)
    i = 0
    cmd = ""
    ox0 = oy0 = 0.0
    lx = ly = 0.0
    densified: list[tuple[float, float]] = []
    ops: list[tuple] = []

    def num() -> float:
        nonlocal i
        v = float(tokens[i])
        i += 1
        return v

    while i < len(tokens):
        t = tokens[i]
        if re.fullmatch(r"[A-Za-z]", t):
            cmd = t
            i += 1
        if cmd in ("Z", "z"):
            ops.append(("Z",))
            cmd = ""
            continue
        if cmd in ("M", "L"):
            x, y = num(), num()
            X, Y = xf_local(x, y)
            ops.append(("M" if cmd == "M" else "L", X, Y))
            densified.append((X, Y))
            lx, ly = X, Y
            ox0, oy0 = x, y
            if cmd == "M":
                cmd = "L"
            continue
        if cmd == "H":
            x = num()
            X, Y = xf_local(x, oy0)
            ops.append(("L", X, Y))
            densified.append((X, Y))
            lx, ly = X, Y
            ox0 = x
            continue
        if cmd == "V":
            y = num()
            X, Y = xf_local(ox0, y)
            ops.append(("L", X, Y))
            densified.append((X, Y))
            lx, ly = X, Y
            oy0 = y
            continue
        if cmd == "Q":
            x1, y1, x, y = num(), num(), num(), num()
            X1, Y1 = xf_local(x1, y1)
            X, Y = xf_local(x, y)
            ops.append(("Q", X1, Y1, X, Y))
            densified.extend(_quad_points((lx, ly), (X1, Y1), (X, Y))[1:])
            lx, ly = X, Y
            ox0, oy0 = x, y
            continue
        raise ValueError(cmd)

    gcx, gcy = _shoelace_centroid(densified)
    dx = cx - gcx
    dy = cy - gcy + lift

    out: list[str] = []
    xs: list[float] = []
    ys: list[float] = []
    for op in ops:
        if op[0] == "Z":
            out.append("Z")
        elif op[0] in ("M", "L"):
            x, y = op[1] + dx, op[2] + dy
            xs.append(x)
            ys.append(y)
            out.append(f"{op[0]}{x:.3f} {y:.3f}")
        else:
            coords = [op[1] + dx, op[2] + dy, op[3] + dx, op[4] + dy]
            xs.extend(coords[0::2])
            ys.extend(coords[1::2])
            out.append(
                f"Q{coords[0]:.3f} {coords[1]:.3f} {coords[2]:.3f} {coords[3]:.3f}"
            )
    bbox = (min(xs), min(ys), max(xs), max(ys))
    return "".join(out), bbox


def _path_to_polygons(d: str) -> list[list[tuple[float, float]]]:
    tokens = re.findall(r"[MmLlHhVvQqZz]|-?\d*\.?\d+(?:e[-+]?\d+)?", d)
    i = 0
    cmd = ""
    polys: list[list[tuple[float, float]]] = []
    cur: list[tuple[float, float]] = []
    cx = cy = sx = sy = 0.0

    def num() -> float:
        nonlocal i
        v = float(tokens[i])
        i += 1
        return v

    while i < len(tokens):
        t = tokens[i]
        if re.fullmatch(r"[A-Za-z]", t):
            cmd = t
            i += 1
        if cmd in ("Z", "z"):
            if cur:
                polys.append(cur)
                cur = []
            cx, cy = sx, sy
            cmd = ""
            continue
        if cmd == "M":
            if cur:
                polys.append(cur)
            cx, cy = num(), num()
            sx, sy = cx, cy
            cur = [(cx, cy)]
            cmd = "L"
            continue
        if cmd == "L":
            cx, cy = num(), num()
            cur.append((cx, cy))
            continue
        if cmd == "Q":
            x1, y1, x, y = num(), num(), num(), num()
            pts = _quad_points((cx, cy), (x1, y1), (x, y))
            cur.extend(pts[1:])
            cx, cy = x, y
            continue
        raise ValueError(cmd)
    if cur:
        polys.append(cur)
    return polys


# Glyph path fill is supersampled; circles/rings use analytical coverage AA.
GLYPH_SSAA = 4


def _cover_edge(signed_dist: float, width: float = 0.65) -> float:
    """Analytical coverage from signed distance (inside negative / outside positive)."""
    if signed_dist >= width:
        return 0.0
    if signed_dist <= -width:
        return 1.0
    t = 0.5 - 0.5 * (signed_dist / width)  # width..-width → 0..1
    return t * t * (3.0 - 2.0 * t)


def _blend_pixel(
    px: object,
    x: int,
    y: int,
    rgba: tuple[int, int, int, int],
    cov: float,
) -> None:
    if cov <= 0.001:
        return
    cr, cg, cb, ca = rgba
    src_a = (ca / 255.0) * cov
    if src_a >= 0.999:
        px[x, y] = (cr, cg, cb, ca)
        return
    dr, dg, db, da = px[x, y]
    dst_a = da / 255.0
    out_a = src_a + dst_a * (1.0 - src_a)
    if out_a <= 0.001:
        px[x, y] = (0, 0, 0, 0)
        return
    inv = 1.0 / out_a
    px[x, y] = (
        int(round((cr * src_a + dr * dst_a * (1.0 - src_a)) * inv)),
        int(round((cg * src_a + dg * dst_a * (1.0 - src_a)) * inv)),
        int(round((cb * src_a + db * dst_a * (1.0 - src_a)) * inv)),
        int(round(out_a * 255.0)),
    )


def _draw_aa_disc(
    px: object,
    size: int,
    cx: float,
    cy: float,
    radius: float,
    color: tuple[int, int, int, int],
) -> None:
    if radius <= 0:
        return
    pad = 1.5
    x0 = max(0, int(math.floor(cx - radius - pad)))
    x1 = min(size - 1, int(math.ceil(cx + radius + pad)))
    y0 = max(0, int(math.floor(cy - radius - pad)))
    y1 = min(size - 1, int(math.ceil(cy + radius + pad)))
    for y in range(y0, y1 + 1):
        py = y + 0.5 - cy
        for x in range(x0, x1 + 1):
            px_ = x + 0.5 - cx
            dist = math.hypot(px_, py) - radius
            cov = _cover_edge(dist)
            if cov > 0:
                _blend_pixel(px, x, y, color, cov)


def _sd_annulus(dist: float, r_mid: float, half: float) -> float:
    """Signed distance to a full ring band (inside negative)."""
    return abs(dist - r_mid) - half


def _draw_aa_annulus(
    px: object,
    size: int,
    cx: float,
    cy: float,
    r_mid: float,
    stroke: float,
    color: tuple[int, int, int, int],
) -> None:
    """Filled full ring (track under the progress arc)."""
    half = stroke * 0.5
    r_out = r_mid + half
    pad = 1.5
    x0 = max(0, int(math.floor(cx - r_out - pad)))
    x1 = min(size - 1, int(math.ceil(cx + r_out + pad)))
    y0 = max(0, int(math.floor(cy - r_out - pad)))
    y1 = min(size - 1, int(math.ceil(cy + r_out + pad)))
    for y in range(y0, y1 + 1):
        py = y + 0.5 - cy
        for x in range(x0, x1 + 1):
            px_ = x + 0.5 - cx
            cov = _cover_edge(_sd_annulus(math.hypot(px_, py), r_mid, half))
            if cov > 0:
                _blend_pixel(px, x, y, color, cov)


def _sd_round_cap_arc(
    px: float,
    py: float,
    cx: float,
    cy: float,
    r_mid: float,
    half: float,
    arc_start: float,
    arc_end: float,
) -> float:
    """Signed distance to a thick CW arc with round linecaps (inside negative)."""
    span = (arc_end - arc_start) % 360.0
    r0 = math.radians(arc_start)
    c0x = cx + r_mid * math.cos(r0)
    c0y = cy + r_mid * math.sin(r0)
    if span <= 0.001:
        return math.hypot(px - c0x, py - c0y) - half
    r1 = math.radians(arc_end)
    c1x = cx + r_mid * math.cos(r1)
    c1y = cy + r_mid * math.sin(r1)
    sd = min(
        math.hypot(px - c0x, py - c0y) - half,
        math.hypot(px - c1x, py - c1y) - half,
    )
    dx = px - cx
    dy = py - cy
    dist = math.hypot(dx, dy)
    ang = math.degrees(math.atan2(dy, dx))
    if (ang - arc_start) % 360.0 <= span:
        sd = min(sd, abs(dist - r_mid) - half)
    return sd


def _draw_round_cap_arc(
    px: object,
    size: int,
    cx: float,
    cy: float,
    r_mid: float,
    stroke: float,
    color: tuple[int, int, int, int],
    arc_start: float,
    arc_end: float,
) -> None:
    """Analytical AA stroke arc with true round caps (no stamp scallops / Lanczos tips)."""
    half = stroke * 0.5
    span = (arc_end - arc_start) % 360.0
    if span <= 0.001 and stroke <= 0:
        return
    r_out = r_mid + half
    pad = 1.5
    x0 = max(0, int(math.floor(cx - r_out - pad)))
    x1 = min(size - 1, int(math.ceil(cx + r_out + pad)))
    y0 = max(0, int(math.floor(cy - r_out - pad)))
    y1 = min(size - 1, int(math.ceil(cy + r_out + pad)))
    for y in range(y0, y1 + 1):
        py = y + 0.5
        for x in range(x0, x1 + 1):
            cov = _cover_edge(
                _sd_round_cap_arc(x + 0.5, py, cx, cy, r_mid, half, arc_start, arc_end)
            )
            if cov > 0:
                _blend_pixel(px, x, y, color, cov)


def resize_mark(img: Image.Image, size: int) -> Image.Image:
    """Downscale brand bitmaps without Lanczos ringing (dark tip spikes).

    Integer factors use BOX (area average). Otherwise premultiply alpha, bicubic,
    then unpremultiply so transparent fringes cannot bleed dark RGB.
    """
    if size <= 0:
        raise ValueError("size must be positive")
    w, h = img.size
    if w == size and h == size:
        return img
    if w == h and w % size == 0 and w // size >= 2:
        return img.resize((size, size), Image.Resampling.BOX)
    rgba = img.convert("RGBA")
    r, g, b, a = rgba.split()
    rgb = Image.merge("RGB", (r, g, b))
    premul = Image.composite(rgb, Image.new("RGB", rgba.size, (0, 0, 0)), a)
    premul = premul.resize((size, size), Image.Resampling.BICUBIC)
    a_small = a.resize((size, size), Image.Resampling.BICUBIC)
    out = Image.new("RGBA", (size, size))
    op = out.load()
    cp = premul.load()
    ap = a_small.load()
    for y in range(size):
        for x in range(size):
            al = ap[x, y]
            if al <= 0:
                op[x, y] = (0, 0, 0, 0)
            elif al >= 255:
                cr, cg, cb = cp[x, y]
                op[x, y] = (cr, cg, cb, 255)
            else:
                cr, cg, cb = cp[x, y]
                op[x, y] = (
                    min(255, (cr * 255) // al),
                    min(255, (cg * 255) // al),
                    min(255, (cb * 255) // al),
                    al,
                )
    return out


def _render_five_layer(
    size: int,
    cx: float,
    cy: float,
    five_h: float,
) -> Image.Image:
    """Supersample the filled SF glyph, then BOX-down (no Lanczos dark edges)."""
    hi = size * GLYPH_SSAA
    layer = Image.new("RGBA", (hi, hi), (0, 0, 0, 0))
    draw = ImageDraw.Draw(layer)
    five_d, _ = transform_five_path(cx * GLYPH_SSAA, cy * GLYPH_SSAA, five_h * GLYPH_SSAA)
    for poly in _path_to_polygons(five_d):
        if len(poly) >= 3:
            draw.polygon([(x, y) for x, y in poly], fill=INK)
    return resize_mark(layer, size)


def _draw_mark_raw(size: int, *, mode: str = "icon") -> Image.Image:
    """Rasterize mark at exact pixel size (no downsample).

    Modes:
      icon     — opaque mint canvas + glow (launcher / favicon / maskable)
      logo     — transparent canvas (in-app header)
      adaptive — transparent, mark scaled into Android 66/108 safe zone
    """
    scale = ADAPTIVE_SCALE if mode == "adaptive" else 1.0
    s = size * scale
    geo = MarkGeometry(s)
    offset = (size - s) * 0.5
    cx, cy = geo.cx + offset, geo.cy + offset

    if mode == "icon":
        img = Image.new("RGBA", (size, size), BG)
    else:
        img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    px = img.load()

    if mode == "icon":
        _draw_aa_disc(px, size, cx, cy, geo.glow_r, GLOW)

    # Full track ring first, then brand progress with analytical round caps.
    # Continuous track under the gap removes dual-cap junctions that read as 尖刺.
    track = SOFT if mode == "logo" else TRACK
    a_12, a_11 = geo.gap_end_angles()
    _draw_aa_annulus(px, size, cx, cy, geo.r_mid, geo.stroke, track)
    _draw_round_cap_arc(
        px,
        size,
        cx,
        cy,
        geo.r_mid,
        geo.stroke,
        BRAND,
        a_12,
        a_11 + 360.0,  # long CW progress; round caps sit on the track
    )

    if mode == "adaptive":
        disc = (255, 255, 255, 255)
    elif mode == "logo":
        disc = DISC_LOGO
    else:
        disc = DISC_ICON
    _draw_aa_disc(px, size, cx, cy, geo.disc_r, disc)

    img.alpha_composite(_render_five_layer(size, cx, cy, geo.five_h))
    return img


def draw_mark(size: int, *, mode: str = "icon") -> Image.Image:
    """Draw mark at native size; tiny icons get 4× SSAA + BOX (never Lanczos)."""
    if size <= 0:
        raise ValueError("size must be positive")
    # Analytical coverage already AA-smooths rings; only tiny mipmaps need SSAA,
    # and BOX avoids the Lanczos dark-fringe spikes at round gap caps.
    if size < 64:
        hi = size * 4
        return resize_mark(_draw_mark_raw(hi, mode=mode), size)
    return _draw_mark_raw(size, mode=mode)


def _arc_svg(
    cx: float,
    cy: float,
    r: float,
    start_deg: float,
    end_deg: float,
    *,
    screen_cw: bool,
) -> str:
    """Math degrees with y-down plot (0=east, -90=up). Increasing angle ≈ screen-CW."""
    x1 = cx + r * math.cos(math.radians(start_deg))
    y1 = cy + r * math.sin(math.radians(start_deg))
    x2 = cx + r * math.cos(math.radians(end_deg))
    y2 = cy + r * math.sin(math.radians(end_deg))
    if screen_cw:
        delta = (end_deg - start_deg) % 360.0
        sweep = 1
    else:
        delta = (start_deg - end_deg) % 360.0
        sweep = 0
    large = 1 if delta > 180.0 else 0
    return f"M{x1:.3f} {y1:.3f}A{r:.3f} {r:.3f} 0 {large} {sweep} {x2:.3f} {y2:.3f}"


def write_logo_svg(path: Path, size: int = 32) -> None:
    geo = MarkGeometry(float(size))
    cx, cy, r, w = geo.cx, geo.cy, geo.r_mid, geo.stroke
    a_12, a_11 = geo.gap_end_angles()
    # Full soft track under brand (same as raster) — gap shows track, no dual-cap junction.
    prog = _arc_svg(cx, cy, r, a_12, a_11 + 360.0, screen_cw=True)
    five, _ = transform_five_path(cx, cy, geo.five_h)

    svg = (
        f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {size} {size}" '
        f'role="img" aria-label="如厕计时器">\n'
        f'  <!-- φ={PHI:.6f}  visible gap={FIVE_MINUTES_DEG:g}° from 12 CCW toward 11  '
        f'centerline gap={geo.gap_centerline_deg:.2f}°  five=SFNS Semibold upright+optical  '
        f'R=3/8 S  W=1/16 S  adaptive={ADAPTIVE_SCALE:.4f} -->\n'
        f'  <circle cx="{cx:.3f}" cy="{cy:.3f}" r="{geo.disc_r:.3f}" '
        f'fill="#FFFFFF" fill-opacity="0.92"/>\n'
        f'  <circle cx="{cx:.3f}" cy="{cy:.3f}" r="{r:.3f}" fill="none" '
        f'stroke="#B7DFC8" stroke-width="{w:.3f}"/>\n'
        f'  <path d="{prog}" fill="none" stroke="#2F9A68" stroke-width="{w:.3f}" '
        f'stroke-linecap="round"/>\n'
        f'  <path fill="#1A1A1A" d="{five}"/>\n'
        f"</svg>\n"
    )
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(svg, encoding="utf-8")


def write_android_monochrome_xml(path: Path, viewport: float = 108.0) -> None:
    """Themed-icon silhouette from the same φ geometry (arc gap + SF 「5」)."""
    s = viewport * ADAPTIVE_SCALE
    geo = MarkGeometry(s)
    offset = (viewport - s) * 0.5
    cx, cy = geo.cx + offset, geo.cy + offset
    a_12, a_11 = geo.gap_end_angles()
    prog = _arc_svg(cx, cy, geo.r_mid, a_12, a_11 + 360.0, screen_cw=True)
    five, _ = transform_five_path(cx, cy, geo.five_h)
    # Android Vector uses the same path commands as SVG for M/L/Q/A/Z.
    xml = (
        '<?xml version="1.0" encoding="utf-8"?>\n'
        '<vector xmlns:android="http://schemas.android.com/apk/res/android"\n'
        f'    android:width="{viewport:.0f}dp"\n'
        f'    android:height="{viewport:.0f}dp"\n'
        f'    android:viewportWidth="{viewport:g}"\n'
        f'    android:viewportHeight="{viewport:g}">\n'
        "    <!-- Same construction as brand_mark: 30° gap + SF 5, scaled to 66/108 safe zone -->\n"
        "    <path\n"
        '        android:fillColor="#00000000"\n'
        '        android:strokeColor="#000000"\n'
        f'        android:strokeWidth="{geo.stroke:.3f}"\n'
        '        android:strokeLineCap="round"\n'
        f'        android:pathData="{prog}" />\n'
        "    <path\n"
        '        android:fillColor="#000000"\n'
        f'        android:pathData="{five}" />\n'
        "</vector>\n"
    )
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(xml, encoding="utf-8")


def save_png(
    img: Image.Image,
    path: Path,
    *,
    flatten_rgb: tuple[int, int, int] | None = None,
) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    if flatten_rgb is not None and img.mode == "RGBA":
        bg = Image.new("RGB", img.size, flatten_rgb)
        bg.paste(img, mask=img.split()[3])
        bg.save(path, format="PNG", optimize=True)
        return
    img.save(path, format="PNG", optimize=True)
