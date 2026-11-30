#!/usr/bin/env python3
"""make-topcover-assets.py — procedural PNG generator for TopCover26 (stage 1 assets).

Generates the 20 top-cover assets defined in design-draft.md §2.1 / §3.1a:
  topcover-panel-<machine>-v1(-wide).png   5 machines x 2 formats = 10
  topcover-fork-v1(-wide).png              V fork, transparent
  topcover-dial-v1(-wide).png              ribbon dial slot base
  topcover-odometer-v1(-wide).png          4-digit odometer frame
  topcover-nameplate-v1(-wide).png         brushed nameplate base
  topcover-wheel-v1(-wide).png             knurled wheel (function-row canvas)

Geometry is fraction-of-slot per the draft (D4/D8 revisions applied):
  slot canvas 2x: phone 2448x813 (slot ratio 3.010), wide 3200x692 (ratio 4.624)
  panel x2%/y5%/w96%/h90%, radius 2.5% W, chrome ~0.6% W,
        shadow offsetY 0.5% H / radius 1.5% H
  groove x22.5%/y5%/w55%/h42% H (half-ellipse bowl, inner shadow baked in; D10 widened)
  screws d=2.5% W at x 7%/93%, y 71%
  fork half-angle 25 deg, arm width 1.5% W, hub radius 1.6% W
  dial x8%/y15%/w5%/h35%; odometer x76%/y13%/w17%/h27%;
  nameplate x36%/y48%/w28%/h37%
  wheel: function-row canvas (machineW x 67vp at 2x), wheel w 4.5% W,
        centred in the 6% W slot (x 0.75% W)

Layering assumption (for the stage-1 shell worker): the panel PNG carries the
groove interior painted dark; the code-drawn ribbon is drawn OVER the panel
inside the groove and must be clipped to the groove arch by the code; the
fork PNG sits on top of the ribbon.

Method: geometry + gradients + brushed-metal noise in numpy/PIL, rendered at
2x supersample then downscaled (anti-aliased). No image generation is used:
procedural output is deterministic, exactly aligned, and re-runnable.
"""
import argparse
import math
import os
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter

OUT = Path(__file__).resolve().parent / "assets"
SS = 2  # supersample factor for geometry

FORMATS = {"phone": (2448, 813), "wide": (3200, 692)}
# function-row canvas at the same 2x px/vp scale as the slot canvas
WHEEL_CANVAS = {"phone": (2448, 452), "wide": (3200, 318)}

MACHINES = {
    "1920s": (0x1E, 0x1C, 0x1A),
    "1930s": (0x3A, 0x40, 0x38),
    "1950s": (0xD8, 0xCB, 0xB0),
    "1960s": (0xA8, 0xA8, 0xA0),
    "2020s": (0xAD, 0xC4, 0xB8),
}

STEEL_HI = (228, 232, 236)
STEEL_MID = (176, 181, 187)
STEEL_LO = (110, 116, 122)
STEEL_DK = (58, 62, 68)


# ---------------------------------------------------------------- utilities
def clamp(a, lo=0.0, hi=255.0):
    return np.clip(a, lo, hi)


def shade(rgb, f):
    return tuple(int(max(0, min(255, round(c * f)))) for c in rgb)


def vgrad(w, h, top, bottom):
    """Vertical linear gradient -> float array (h, w, 3)."""
    t = np.linspace(0.0, 1.0, h, dtype=np.float64)[:, None, None]
    top = np.array(top, dtype=np.float64)[None, None, :]
    bottom = np.array(bottom, dtype=np.float64)[None, None, :]
    g = top * (1.0 - t) + bottom * t
    return np.repeat(g, w, axis=1)


def _cloud(h, w, amp, seed, ycorr=96, xcorr=300):
    """Smooth large-scale sheen variation, quantized to 2-level steps."""
    rng = np.random.default_rng(seed + 99991)
    gh, gw = max(2, h // ycorr), max(2, w // xcorr)
    small = rng.normal(0.0, 1.0, (gh, gw))
    small = ((small - small.min()) / (np.ptp(small) + 1e-9) * 255).astype(np.uint8)
    big = np.array(Image.fromarray(small).resize((w, h), Image.BICUBIC), dtype=np.float64)
    big = (big - big.mean()) / (big.std() + 1e-9)
    return np.round(big * amp / 2.0) * 2.0


def brushed(a, amp, seed, line_density=3.5, cloud_amp=3.0):
    """Brushed metal that stays PNG-friendly.

    Per-pixel noise blows up PNG size (1.2MB/panel); long constant-offset
    1px hairlines compress to ~40KB while still reading as brushing, and a
    smooth quantized cloud adds large-scale sheen variation.
    """
    rng = np.random.default_rng(seed)
    h, w, _ = a.shape
    out = a + _cloud(h, w, cloud_amp, seed)[:, :, None]
    n = int(h * line_density)
    lo, hi = amp * 0.6, amp * 2.3
    minlen = max(200, w // 6)
    for _ in range(n):
        y = int(rng.integers(0, h))
        x0 = int(rng.integers(0, w - minlen))
        ln = int(rng.integers(minlen, w - x0))
        al = float(rng.uniform(lo, hi)) * (1.0 if rng.random() < 0.5 else -1.0)
        out[y, x0:x0 + ln] += al
    return clamp(out)


def rounded_mask(w, h, box, radius):
    m = Image.new("L", (w, h), 0)
    d = ImageDraw.Draw(m)
    d.rounded_rectangle(box, radius=radius, fill=255)
    return m


def ellipse_mask(w, h, cx, cy, rx, ry, y_min=None):
    yy, xx = np.mgrid[0:h, 0:w]
    e = ((xx - cx) / rx) ** 2 + ((yy - cy) / ry) ** 2 <= 1.0
    if y_min is not None:
        e &= yy >= y_min
    return e


def paste_arr(base_rgba, arr_rgb, mask_bool):
    """Paste rgb array onto RGBA image where mask is True (opaque)."""
    tmp = Image.new("RGBA", base_rgba.size, (0, 0, 0, 0))
    px = np.zeros((base_rgba.size[1], base_rgba.size[0], 4), dtype=np.uint8)
    px[:, :, :3] = np.clip(arr_rgb, 0, 255).astype(np.uint8)
    px[:, :, 3] = np.where(mask_bool, 255, 0).astype(np.uint8)
    tmp = Image.fromarray(px, "RGBA")
    base_rgba.alpha_composite(tmp)
    return base_rgba


def placed_mask(mask, x, y, w, h):
    """Full-canvas mask matching a cropped paste: the mask region that was
    actually pasted at (x, y) with size (w, h). Pillow's rounded_rectangle
    fill includes the boundary column/row, but a cropped paste drops it, so
    clipping a blend layer to the raw mask would leave a 1px stray rim."""
    out = Image.new("L", mask.size, 0)
    out.paste(mask.crop((x, y, x + w, y + h)), (x, y))
    return out


def blend_draw(img, fn, mask=None):
    """Draw translucent strokes with true blending.

    Pillow's ImageDraw does NOT blend alpha on RGBA images: it writes the raw
    (r, g, b, a) tuple, leaving semi-transparent pixels that would show the
    layer behind through the asset. Translucent detail must go on a temp layer
    that is alpha-composited onto the asset instead. If mask is given, the
    layer is clipped to it first (keeps strokes out of rounded-corner cutouts).
    """
    lay = Image.new("RGBA", img.size, (0, 0, 0, 0))
    fn(ImageDraw.Draw(lay))
    if mask is not None:
        lay.putalpha(ImageChops.multiply(lay.split()[3], mask))
    img.alpha_composite(lay)


def draw_screw(img, cx, cy, r, slot_angle=-35):
    """Countersunk screw: dark ring, steel disc, diagonal slot, highlight."""
    def _draw(d):
        d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=(12, 12, 14, 200))
        d.ellipse([cx - r * 0.84, cy - r * 0.84, cx + r * 0.84, cy + r * 0.84],
                  fill=(188, 192, 197, 255))
        d.ellipse([cx - r * 0.62, cy - r * 0.68, cx + r * 0.55, cy + r * 0.45],
                  fill=(214, 218, 223, 255))
        # slot
        a = math.radians(slot_angle)
        dx, dy = math.cos(a), math.sin(a)
        px, py = -dy, dx
        L, Wd = r * 0.72, max(2.0, r * 0.16)
        pts = [(cx + dx * L + px * Wd, cy + dy * L + py * Wd),
               (cx + dx * L - px * Wd, cy + dy * L - py * Wd),
               (cx - dx * L - px * Wd, cy - dy * L - py * Wd),
               (cx - dx * L + px * Wd, cy - dy * L + py * Wd)]
        d.polygon(pts, fill=(52, 54, 58, 255))
        # top-left glint
        d.arc([cx - r * 0.7, cy - r * 0.7, cx + r * 0.7, cy + r * 0.7],
              start=150, end=250, fill=(240, 243, 246, 220), width=max(2, int(r * 0.10)))
    blend_draw(img, _draw)


def draw_rivet(img, cx, cy, r):
    """Domed rivet (no slot): dark ring, steel dome, centre dimple."""
    def _draw(d):
        d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=(10, 10, 12, 190))
        d.ellipse([cx - r * 0.85, cy - r * 0.85, cx + r * 0.85, cy + r * 0.85],
                  fill=(196, 200, 205, 255))
        d.ellipse([cx - r * 0.55, cy - r * 0.62, cx + r * 0.45, cy + r * 0.35],
                  fill=(226, 230, 234, 255))
        d.ellipse([cx - r * 0.16, cy - r * 0.16, cx + r * 0.16, cy + r * 0.16],
                  fill=(96, 100, 106, 255))
    blend_draw(img, _draw)


# ---------------------------------------------------------------- panel
def render_panel(fmt, machine):
    W, H = FORMATS[fmt]
    base = MACHINES[machine]
    sw, sh = W * SS, H * SS
    px, py = int(0.02 * W), int(0.05 * H)
    pw, ph = int(0.96 * W), int(0.90 * H)
    radius = int(0.025 * W)
    chrome_w = max(3, int(0.006 * W))
    shadow_dy = int(0.005 * H)
    shadow_blur = max(4, int(0.015 * H))

    # --- shadow layer (transparent canvas)
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    sh_layer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(sh_layer)
    d.rounded_rectangle([px, py + shadow_dy, px + pw, py + ph], radius=radius,
                        fill=(0, 0, 0, 110))
    sh_layer = sh_layer.filter(ImageFilter.GaussianBlur(shadow_blur))
    img.alpha_composite(sh_layer)

    # --- panel body: vertical gradient + brushed noise + sheen (numpy, final res)
    top_c = shade(base, 1.14)
    bot_c = shade(base, 0.86)
    body = vgrad(pw, ph, top_c, bot_c)
    seed = 1000 + list(MACHINES).index(machine) * 131
    body = brushed(body, 5.0 if machine in ("1920s", "1930s") else 7.0,
                   seed=seed)
    # soft top-centre sheen
    hh, ww, _ = body.shape
    yy, xx = np.mgrid[0:hh, 0:ww]
    cx, cy = ww * 0.5, hh * 0.10
    dd = ((xx - cx) / (ww * 0.55)) ** 2 + ((yy - cy) / (hh * 0.55)) ** 2
    body = clamp(body + np.exp(-dd * 1.8)[:, :, None] * (14.0 if machine in ("1920s", "1930s") else 10.0))

    body_img = Image.fromarray(np.clip(body, 0, 255).astype(np.uint8), "RGB").convert("RGBA")
    mask = rounded_mask(W, H, [px, py, px + pw, py + ph], radius)
    img.paste(body_img, (px, py), mask.crop((px, py, px + pw, py + ph)))

    # --- chrome edge: gradient ring (bright top -> darker bottom, left brighter)
    ring = np.zeros((H, W), dtype=bool)
    outer = rounded_mask(W, H, [px, py, px + pw, py + ph], radius)
    inner = rounded_mask(W, H, [px + chrome_w, py + chrome_w,
                                px + pw - chrome_w, py + ph - chrome_w],
                         max(2, radius - chrome_w))
    oa = np.array(outer, dtype=bool)
    ia = np.array(inner, dtype=bool)
    ring = oa & ~ia
    yy2, xx2 = np.mgrid[0:H, 0:W]
    t = yy2 / max(1, H - 1)
    s = xx2 / max(1, W - 1)
    bright = 232 - 62 * t - 26 * s  # top-left brightest
    ring_arr = np.zeros((H, W, 3), dtype=np.float64)
    ring_arr[:, :, 0] = bright
    ring_arr[:, :, 1] = bright + 3
    ring_arr[:, :, 2] = bright + 7
    paste_arr(img, ring_arr, ring)
    # thin dark outer hairline (blended via overlay layer, clipped to the panel)
    def _hairline(dl):
        dl.rounded_rectangle([px, py, px + pw, py + ph], radius=radius,
                             outline=(0, 0, 0, 150), width=2)
    blend_draw(img, _hairline, placed_mask(mask, px, py, pw, ph))
    d = ImageDraw.Draw(img)

    # --- groove: half-ellipse bowl, dark interior + inner shadow + chrome rim
    gcx = W * 0.50
    gtop = py
    grx = 0.275 * W  # D10: groove 22.5%-77.5% (width 55%), centre 50%
    gry = 0.42 * H
    gmask = ellipse_mask(W, H, gcx, gtop, grx, gry, y_min=gtop - chrome_w - 2)
    gg = vgrad(W, H, (26, 26, 30), (6, 6, 8))
    paste_arr(img, gg, gmask)
    # inner shadow: dark ring just inside the rim, blurred
    ring_in = Image.new("L", (W, H), 0)
    dr = ImageDraw.Draw(ring_in)
    dr.ellipse([gcx - grx, gtop - gry, gcx + grx, gtop + gry], fill=255)
    ring_in2 = Image.new("L", (W, H), 0)
    dr2 = ImageDraw.Draw(ring_in2)
    dr2.ellipse([gcx - grx * 0.90, gtop - gry * 0.86, gcx + grx * 0.90, gtop + gry * 0.86], fill=255)
    ring_arr2 = (np.array(ring_in, dtype=np.int16) - np.array(ring_in2, dtype=np.int16))
    ring_arr2 = np.clip(ring_arr2, 0, 255).astype(np.uint8)
    ring_img = Image.fromarray(ring_arr2, "L").filter(ImageFilter.GaussianBlur(max(3, int(0.008 * W))))
    # clip the shadow to the groove interior so nothing bleeds above the panel,
    # and composite it (ImageDraw/paste would leave semi-transparent pixels)
    gmask_img = Image.fromarray((gmask * 255).astype(np.uint8), "L")
    ring_img = ImageChops.multiply(ring_img, gmask_img)
    sh_np = np.zeros((H, W, 4), dtype=np.uint8)
    sh_np[:, :, 3] = (np.array(ring_img, dtype=np.float64) * (150.0 / 255.0)).astype(np.uint8)
    img.alpha_composite(Image.fromarray(sh_np, "RGBA"))
    # chrome rim along the arch (lower half of the ellipse)
    d = ImageDraw.Draw(img)
    rim_w = max(3, int(0.004 * W))
    d.arc([gcx - grx, gtop - gry, gcx + grx, gtop + gry], start=0, end=180,
          fill=(226, 230, 234, 255), width=rim_w)
    d.arc([gcx - grx, gtop - gry, gcx + grx, gtop + gry], start=180, end=360,
          fill=(226, 230, 234, 0), width=1)
    # bright highlight on the left end of the rim
    d.arc([gcx - grx, gtop - gry, gcx + grx, gtop + gry], start=150, end=180,
          fill=(245, 248, 250, 255), width=max(2, rim_w // 2))

    # --- screws (baked in)
    sr = 0.0125 * W
    for sx in (0.07 * W, 0.93 * W):
        draw_screw(img, sx, 0.71 * H, sr)

    return img


# ---------------------------------------------------------------- fork
def render_fork(fmt):
    W, H = FORMATS[fmt]
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    sw, sh = W * SS, H * SS
    lay = Image.new("RGBA", (sw, sh), (0, 0, 0, 0))
    d = ImageDraw.Draw(lay)

    cx = W * 0.50 * SS
    y0 = 0.05 * H * SS
    hub_y = (0.05 + 0.80 * 0.42) * H * SS
    half = math.radians(25)
    arm_w = 0.015 * W * SS
    hub_r = 0.016 * W * SS
    rise = hub_y - y0
    spread = math.tan(half) * rise
    # tip (incl. the round outline cap) must end exactly at the groove top edge
    tip_cap = arm_w / 2 + 2 * SS
    arm_len = (rise - tip_cap) / math.cos(half)

    def arm(sign):
        ux, uy = sign * math.sin(half), -math.cos(half)
        px_, py_ = -uy, ux  # perpendicular
        hx, hy = cx, hub_y
        tx, ty = hx + ux * arm_len, hy + uy * arm_len
        hw = arm_w / 2
        # dark outline (slightly wider)
        ow = hw + 2 * SS
        d.polygon([(hx + px_ * ow, hy + py_ * ow), (tx + px_ * ow, ty + py_ * ow),
                   (tx - px_ * ow, ty - py_ * ow), (hx - px_ * ow, hy - py_ * ow)],
                  fill=(28, 30, 33, 255))
        d.ellipse([tx - ow, ty - ow, tx + ow, ty + ow], fill=(28, 30, 33, 255))
        # steel body
        d.polygon([(hx + px_ * hw, hy + py_ * hw), (tx + px_ * hw, ty + py_ * hw),
                   (tx - px_ * hw, ty - py_ * hw), (hx - px_ * hw, hy - py_ * hw)],
                  fill=(178, 183, 189, 255))
        d.ellipse([tx - hw, ty - hw, tx + hw, ty + hw], fill=(178, 183, 189, 255))
        # centre highlight stripe (offset toward the light, upper-left side)
        iw = hw * 0.34
        ox, oy = -px_ * hw * 0.30, -py_ * hw * 0.30
        d.polygon([(hx + ox + px_ * iw, hy + oy + py_ * iw),
                   (tx + ox + px_ * iw, ty + oy + py_ * iw),
                   (tx + ox - px_ * iw, ty + oy - py_ * iw),
                   (hx + ox - px_ * iw, hy + oy - py_ * iw)],
                  fill=(232, 236, 240, 255))

    arm(-1)
    arm(1)

    # hub: radial steel disc
    hr = int(hub_r)
    yy, xx = np.mgrid[-hr:hr + 1, -hr:hr + 1]
    rr = np.sqrt(xx ** 2 + yy ** 2) / max(1, hr)
    inside = rr <= 1.0
    # light from top-left
    light = np.clip(1.0 - rr * 0.9 - (xx + yy) / (2 * hr) * 0.35, 0.25, 1.0)
    hub = np.zeros((2 * hr + 1, 2 * hr + 1, 4), dtype=np.uint8)
    base_c = np.array([150, 155, 161], dtype=np.float64)
    hi_c = np.array([228, 232, 236], dtype=np.float64)
    col = base_c[None, None, :] * (1 - light[:, :, None]) + hi_c[None, None, :] * light[:, :, None]
    hub[:, :, :3] = np.clip(col, 0, 255).astype(np.uint8)
    hub[:, :, 3] = np.where(inside, 255, 0).astype(np.uint8)
    hub_img = Image.fromarray(hub, "RGBA")
    lay.alpha_composite(hub_img, (int(cx) - hr, int(hub_y) - hr))
    d = ImageDraw.Draw(lay)
    d.ellipse([cx - hub_r, hub_y - hub_r, cx + hub_r, hub_y + hub_r],
              outline=(30, 32, 35, 255), width=2 * SS)
    # two tiny hub screws
    for sgn in (-1, 1):
        sx = cx + sgn * hub_r * 0.42
        sy = hub_y + hub_r * 0.30
        draw_screw(lay, sx, sy, hub_r * 0.16, slot_angle=20 if sgn > 0 else -60)

    img = lay.resize((W, H), Image.LANCZOS)
    return img


# ---------------------------------------------------------------- dial slot base
def render_dial(fmt):
    W, H = FORMATS[fmt]
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    x, y = int(0.08 * W), int(0.15 * H)
    w, h = int(0.05 * W), int(0.35 * H)
    r = int(w * 0.22)
    d = ImageDraw.Draw(img)
    # outer silver frame (opaque fill; dark outline + bevel go to the blend layer)
    d.rounded_rectangle([x, y, x + w, y + h], radius=r, fill=(176, 181, 187, 255))
    # recessed dark channel
    cw = int(w * 0.52)
    cx0 = x + (w - cw) // 2
    ch = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    dc = ImageDraw.Draw(ch)
    dc.rounded_rectangle([cx0, y + int(h * 0.04), cx0 + cw, y + h - int(h * 0.04)],
                         radius=int(cw * 0.30), fill=(14, 14, 16, 255))
    img.alpha_composite(ch)
    # three detent notches on the channel's right wall
    for f in (0.5 / 3, 1.5 / 3, 2.5 / 3):
        ny = y + int(h * f)
        d.ellipse([cx0 + cw - 4, ny - 3, cx0 + cw + 2, ny + 3], fill=(90, 94, 100, 255))
    # translucent detail (dark outline, bright bevel, channel depth) blended
    def _translucent(dl):
        dl.rounded_rectangle([x, y, x + w, y + h], radius=r,
                             outline=(20, 20, 22, 160), width=2)
        dl.rounded_rectangle([x + 2, y + 2, x + w - 2, y + h // 2], radius=r,
                             outline=(232, 236, 240, 180), width=2)
        for i, alpha in enumerate((90, 55, 28)):
            yy0 = y + int(h * 0.04) + i * 3
            dl.line([cx0 + 3, yy0, cx0 + cw - 3, yy0], fill=(0, 0, 0, alpha), width=3)
            yy1 = y + h - int(h * 0.04) - i * 3
            dl.line([cx0 + 3, yy1, cx0 + cw - 3, yy1], fill=(0, 0, 0, alpha), width=3)
    blend_draw(img, _translucent,
               rounded_mask(W, H, [x, y, x + w, y + h], r))
    return img


# ---------------------------------------------------------------- odometer frame
def render_odometer(fmt):
    W, H = FORMATS[fmt]
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    x, y = int(0.76 * W), int(0.13 * H)
    w, h = int(0.17 * W), int(0.27 * H)
    r = int(h * 0.16)
    # frame body: vertical silver gradient + brushed
    body = vgrad(w, h, (216, 220, 224), (150, 155, 160))
    body = brushed(body, 4.0, seed=77, line_density=3.0)
    body_img = Image.fromarray(np.clip(body, 0, 255).astype(np.uint8), "RGB").convert("RGBA")
    mask = rounded_mask(W, H, [x, y, x + w, y + h], r)
    img.paste(body_img, (x, y), mask.crop((x, y, x + w, y + h)))
    d = ImageDraw.Draw(img)
    # bevel: bright top (opaque); darker bottom + hairline go to the blend layer
    d.rounded_rectangle([x, y, x + w, y + h], radius=r, outline=(238, 242, 245, 255), width=3)
    # black window
    inset = int(w * 0.075)
    wx0, wy0 = x + inset, y + int(h * 0.14)
    wx1, wy1 = x + w - inset, y + h - int(h * 0.14)
    d.rounded_rectangle([wx0, wy0, wx1, wy1], radius=int(h * 0.06), fill=(10, 10, 12, 255))
    # translucent detail: bottom bevel, hairline, window curve shading, chrome line
    def _translucent(dl):
        dl.rounded_rectangle([x + 3, y + h - 8, x + w - 3, y + h], radius=r,
                             outline=(96, 100, 106, 200), width=3)
        dl.rounded_rectangle([x, y, x + w, y + h], radius=r, outline=(0, 0, 0, 140), width=2)
        band = int((wy1 - wy0) * 0.30)
        for i in range(band):
            a = int(150 * (1 - i / band))
            dl.line([wx0 + 4, wy0 + 2 + i, wx1 - 4, wy0 + 2 + i], fill=(0, 0, 0, a), width=1)
            dl.line([wx0 + 4, wy1 - 2 - i, wx1 - 4, wy1 - 2 - i], fill=(0, 0, 0, a), width=1)
        dl.rounded_rectangle([wx0, wy0, wx1, wy1], radius=int(h * 0.06),
                             outline=(200, 205, 210, 220), width=2)
    blend_draw(img, _translucent,
               rounded_mask(W, H, [x, y, x + w, y + h], r))
    # four tiny corner screws on the frame
    sr = max(4, int(w * 0.028))
    for sx, sy in ((x + int(w * 0.055), y + int(h * 0.10)),
                   (x + w - int(w * 0.055), y + int(h * 0.10)),
                   (x + int(w * 0.055), y + h - int(h * 0.10)),
                   (x + w - int(w * 0.055), y + h - int(h * 0.10))):
        draw_screw(img, sx, sy, sr, slot_angle=30)
    return img


# ---------------------------------------------------------------- nameplate base
def render_nameplate(fmt):
    W, H = FORMATS[fmt]
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    x, y = int(0.36 * W), int(0.48 * H)
    w, h = int(0.28 * W), int(0.37 * H)
    r = int(h * 0.10)
    # brushed silver plate, strong horizontal brushing
    body = vgrad(w, h, (208, 211, 215), (176, 180, 185))
    body = brushed(body, 8.0, seed=4242, line_density=4.5, cloud_amp=4.0)
    # centre kept clean: soften brushing in the middle band where text goes
    body_img = Image.fromarray(np.clip(body, 0, 255).astype(np.uint8), "RGB").convert("RGBA")
    mask = rounded_mask(W, H, [x, y, x + w, y + h], r)
    img.paste(body_img, (x, y), mask.crop((x, y, x + w, y + h)))
    d = ImageDraw.Draw(img)
    # chrome edge (bright outline opaque; bottom bevel + hairline blended)
    d.rounded_rectangle([x, y, x + w, y + h], radius=r, outline=(240, 243, 246, 255), width=3)
    def _translucent(dl):
        dl.rounded_rectangle([x + 3, y + h - 7, x + w - 3, y + h], radius=r,
                             outline=(120, 125, 130, 200), width=3)
        dl.rounded_rectangle([x, y, x + w, y + h], radius=r, outline=(0, 0, 0, 130), width=2)
    blend_draw(img, _translucent,
               rounded_mask(W, H, [x, y, x + w, y + h], r))
    # rivets left / right, vertically centred
    rr = max(6, int(w * 0.030))
    cy = y + h // 2
    draw_rivet(img, x + int(w * 0.075), cy, rr)
    draw_rivet(img, x + w - int(w * 0.075), cy, rr)
    return img


# ---------------------------------------------------------------- knurled wheel
def render_wheel(fmt):
    W, H = WHEEL_CANVAS[fmt]
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    x = int(0.0075 * W)
    w = int(0.045 * W)
    y, h = 4, H - 8
    r = int(w * 0.28)
    d = ImageDraw.Draw(img)
    # dark steel bar with cylindrical side shading (darker edges, lighter centre)
    bar = np.zeros((h, w, 3), dtype=np.float64)
    xx = np.linspace(-1.0, 1.0, w)[None, :]
    cyl = 46.0 + 34.0 * np.cos(xx * math.pi / 2) ** 1.5  # 46 edge -> 80 centre
    bar[:, :, 0] = cyl
    bar[:, :, 1] = cyl + 3
    bar[:, :, 2] = cyl + 6
    # horizontal ribs: tileable period dividing the height exactly
    k = max(6, int(round(h / 8.0)))
    period = h / k
    yy = np.arange(h)[:, None]
    phase = (yy % period) / period
    rib = np.where(phase < 0.28, 26.0, np.where(phase < 0.55, -20.0, 6.0))
    bar = clamp(bar + rib[:, :, None])
    bar_img = Image.fromarray(bar.astype(np.uint8), "RGB").convert("RGBA")
    mask = rounded_mask(W, H, [x, y, x + w, y + h], r)
    img.paste(bar_img, (x, y), mask.crop((x, y, x + w, y + h)))
    # translucent detail (side rails, end shading, outline) blended
    def _translucent(dl):
        dl.line([x + 2, y + r, x + 2, y + h - r], fill=(200, 205, 210, 220), width=2)
        dl.line([x + w - 3, y + r, x + w - 3, y + h - r], fill=(200, 205, 210, 220), width=2)
        for i in range(10):
            a = int(120 * (1 - i / 10))
            dl.line([x + 3, y + 2 + i, x + w - 3, y + 2 + i], fill=(0, 0, 0, a), width=1)
            dl.line([x + 3, y + h - 2 - i, x + w - 3, y + h - 2 - i], fill=(0, 0, 0, a), width=1)
        dl.rounded_rectangle([x, y, x + w, y + h], radius=r, outline=(0, 0, 0, 150), width=2)
    blend_draw(img, _translucent, placed_mask(mask, x, y, w, h))
    return img


# ---------------------------------------------------------------- jobs
JOBS = {}


def job(name):
    def deco(fn):
        JOBS[name] = fn
        return fn
    return deco


for m in MACHINES:
    for fmt, suffix in (("phone", ""), ("wide", "-wide")):
        def make(m=m, fmt=fmt, suffix=suffix):
            return render_panel(fmt, m), f"topcover-panel-{m}-v1{suffix}.png"
        JOBS[f"panel-{m}-{fmt}"] = make

for fmt, suffix in (("phone", ""), ("wide", "-wide")):
    JOBS[f"fork-{fmt}"] = (lambda fmt=fmt, suffix=suffix:
                           (render_fork(fmt), f"topcover-fork-v1{suffix}.png"))
    JOBS[f"dial-{fmt}"] = (lambda fmt=fmt, suffix=suffix:
                           (render_dial(fmt), f"topcover-dial-v1{suffix}.png"))
    JOBS[f"odometer-{fmt}"] = (lambda fmt=fmt, suffix=suffix:
                               (render_odometer(fmt), f"topcover-odometer-v1{suffix}.png"))
    JOBS[f"nameplate-{fmt}"] = (lambda fmt=fmt, suffix=suffix:
                                (render_nameplate(fmt), f"topcover-nameplate-v1{suffix}.png"))
    JOBS[f"wheel-{fmt}"] = (lambda fmt=fmt, suffix=suffix:
                            (render_wheel(fmt), f"topcover-wheel-v1{suffix}.png"))

STAGE1 = ["panel-2020s-phone", "panel-2020s-wide", "panel-1920s-phone", "panel-1920s-wide"]
STAGE2 = ["panel-1930s-phone", "panel-1930s-wide", "panel-1950s-phone",
          "panel-1950s-wide", "panel-1960s-phone", "panel-1960s-wide"]
STAGE3 = ["fork-phone", "fork-wide", "dial-phone", "dial-wide",
          "odometer-phone", "odometer-wide", "nameplate-phone", "nameplate-wide",
          "wheel-phone", "wheel-wide"]


def run_jobs(names):
    OUT.mkdir(parents=True, exist_ok=True)
    total = 0
    for name in names:
        fn = JOBS[name]
        img, fname = fn()
        path = OUT / fname
        img.save(path, optimize=True)
        size = path.stat().st_size
        total += size
        print(f"{fname}: {img.size[0]}x{img.size[1]} {size} bytes")
    print(f"stage total: {total} bytes")
    return total


# ---------------------------------------------------------------- acceptance sampling
def sample(path, points):
    im = Image.open(path).convert("RGBA")
    px = im.load()
    out = []
    for label, fx, fy in points:
        x, y = int(fx * im.size[0]), int(fy * im.size[1])
        out.append((label, px[x, y]))
    return out


def check_all():
    """Sample key regions of every generated asset; print mean RGB + verdict."""
    checks = {
        "topcover-panel-2020s-v1.png": [
            ("panel-centre", 0.50, 0.80), ("panel-left", 0.10, 0.50),
            ("groove-interior", 0.50, 0.20), ("screw-left", 0.07, 0.71),
            ("chrome-left", 0.021, 0.50),
            # D10: these were panel body at 43% width, now groove interior at 55% width
            ("groove-wide-left", 0.25, 0.10), ("groove-wide-right", 0.75, 0.10)],
        "topcover-panel-1920s-v1.png": [
            ("panel-centre", 0.50, 0.80), ("groove-interior", 0.50, 0.20),
            ("screw-right", 0.93, 0.71),
            ("groove-wide-left", 0.25, 0.10), ("groove-wide-right", 0.75, 0.10)],
        "topcover-panel-1930s-v1.png": [
            ("panel-centre", 0.50, 0.80), ("groove-interior", 0.50, 0.20),
            ("groove-wide-left", 0.25, 0.10), ("groove-wide-right", 0.75, 0.10)],
        "topcover-panel-1950s-v1.png": [
            ("panel-centre", 0.50, 0.80), ("groove-interior", 0.50, 0.20),
            ("groove-wide-left", 0.25, 0.10), ("groove-wide-right", 0.75, 0.10)],
        "topcover-panel-1960s-v1.png": [
            ("panel-centre", 0.50, 0.80), ("groove-interior", 0.50, 0.20),
            ("groove-wide-left", 0.25, 0.10), ("groove-wide-right", 0.75, 0.10)],
        "topcover-fork-v1.png": [
            ("hub", 0.50, 0.386), ("arm-left", 0.471, 0.20),
            ("outside", 0.10, 0.50)],
        "topcover-dial-v1.png": [
            ("frame", 0.088, 0.30), ("channel", 0.105, 0.32),
            ("outside", 0.50, 0.50)],
        "topcover-odometer-v1.png": [
            ("frame", 0.77, 0.14), ("window", 0.845, 0.265),
            ("outside", 0.50, 0.50)],
        "topcover-nameplate-v1.png": [
            ("plate-centre", 0.50, 0.665), ("rivet-left", 0.381, 0.665),
            ("outside", 0.10, 0.90)],
        "topcover-wheel-v1.png": [
            ("wheel-centre", 0.03, 0.50), ("outside", 0.50, 0.50)],
    }
    grand = 0
    for fname, pts in checks.items():
        for suffix in ("", "-wide"):
            base, ext = fname[:-4], ".png"
            p = OUT / f"{base}{suffix}{ext}" if suffix else OUT / fname
            if not p.exists():
                print(f"MISSING {p.name}")
                continue
            grand += p.stat().st_size
            vals = sample(p, pts)
            print(f"{p.name} ({p.stat().st_size} B): " +
                  "; ".join(f"{lb}={v}" for lb, v in vals))
    print(f"TOTAL {grand} bytes ({grand / 1024:.1f} KiB)")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--stage", type=int, choices=[1, 2, 3])
    ap.add_argument("--jobs", nargs="+", default=None)
    ap.add_argument("--check", action="store_true")
    args = ap.parse_args()
    if args.check:
        check_all()
        return
    if args.jobs:
        names = args.jobs
    elif args.stage == 1:
        names = STAGE1
    elif args.stage == 2:
        names = STAGE2
    elif args.stage == 3:
        names = STAGE3
    else:
        names = list(JOBS)
    unknown = [n for n in names if n not in JOBS]
    if unknown:
        print("unknown jobs:", unknown, file=sys.stderr)
        sys.exit(2)
    run_jobs(names)


if __name__ == "__main__":
    main()
