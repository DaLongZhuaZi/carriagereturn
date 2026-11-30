#!/usr/bin/env python3
"""make-topcover-assets.py — procedural PNG generator for TopCover26.

Assets (50 total, 2026-11-30 per-machine recolor batch):
  topcover-panel-<machine>-v1(-wide).png    5 machines x 2 formats = 10 (unchanged)
  topcover-dial-<machine>-v1(-wide).png     ribbon dial slot base      = 10 (new)
  topcover-odometer-<machine>-v1(-wide).png odometer frame + wheel window = 10 (new)
  topcover-nameplate-<machine>-v1(-wide).png brushed nameplate base    = 10 (new)
  topcover-wheel-<machine>-v1(-wide).png    knurled wheel              = 10 (new)

The four hardware pieces used to be shared (silver / dark steel). From this
batch on each machine has its own metal:
  1920s brass / 1930s dark steel / 1950s cream brass
  1960s light silver / 2020s mint silver
Counter windows are per machine too:
  1920s black wheels + cream digits     1930s black wheels + white digits
  1950s cream wheels + dark-brown text  1960s white wheels + black text
  2020s white wheels + dark-grey text
The wheel strips and separators are baked into the odometer PNG window; the
digits themselves remain code-drawn Text (dynamic column scroll). Geometry,
alpha shapes, sizes and positions are unchanged from the shared assets.

Geometry is fraction-of-slot per the draft (D4/D8 revisions applied):
  slot canvas 2x: phone 2448x813 (slot ratio 3.010), wide 3200x692 (ratio 4.624)
  panel x2%/y5%/w96%/h90%, radius 2.5% W, chrome ~0.6% W,
        shadow offsetY 0.5% H / radius 1.5% H
  groove x22.5%/y5%/w55%/h42% H (half-ellipse bowl, inner shadow baked in; D10 widened)
  screws d=2.5% W at x 7%/93%, y 71%
  dial x8%/y15%/w5%/h35%; odometer x76%/y13%/w17%/h27%;
  nameplate x36%/y48%/w28%/h37%
  wheel: function-row canvas (machineW x 67vp at 2x), wheel w 4.5% W,
        centred in the 6% W slot (x 0.75% W)

Layering assumption: the panel PNG carries the groove interior painted dark;
the code-drawn fixed ribbon band is drawn OVER the panel inside the groove and
clipped to the groove arch by the code.

Method: geometry + gradients + brushed-metal noise in numpy/PIL, rendered at
2x supersample then downscaled (anti-aliased). No image generation is used:
procedural output is deterministic, exactly aligned, and re-runnable.
"""
import argparse
import math
import os
import shutil
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter

OUT = Path(__file__).resolve().parent / "assets"
INSTALL = Path(__file__).resolve().parent.parent / "entry/src/main/resources/rawfile/ui-parts"
SS = 2  # supersample factor for geometry

FORMATS = {"phone": (2448, 813), "wide": (3200, 692)}
# function-row canvas at the same 2x px/vp scale as the slot canvas
WHEEL_CANVAS = {"phone": (2448, 452), "wide": (3200, 318)}
# Knurl rib period divisor (px@2x). Must match WHEEL_RIB_PERIOD_DIV in TopCover26.ets.
RIB_PERIOD_DIV = 20.0
# Rib brightness profile: crest +26, valley -62 (peak-to-valley 88).
RIB_BIAS = -18.0
RIB_AMP = 44.0

MACHINES = {
    "1920s": (0x1E, 0x1C, 0x1A),
    "1930s": (0x3A, 0x40, 0x38),
    "1950s": (0xD8, 0xCB, 0xB0),
    "1960s": (0xA8, 0xA8, 0xA0),
    "2020s": (0xAD, 0xC4, 0xB8),
}

# Per-machine hardware metal, sampled from tools/materials-src:
#   hi ~= p90, mid ~= p50, lo ~= p10 of the material swatch.
# text/digits are the code-side colors (documented in topcover-recolor-progress.md).
# window: 'dark' = black wheel window (1920s/1930s);
#         'light' = baked wheel strips + separators (1950s/1960s/2020s).
METALS = {
    "1920s": {
        "name": "brass", "hi": (223, 189, 107), "mid": (186, 151, 72), "lo": (152, 113, 40),
        "rim": (242, 224, 178),
        "text": "#241a0c", "digits": "#e9e6dc", "window": "dark",
    },
    "1930s": {
        "name": "dark-steel", "hi": (96, 102, 104), "mid": (70, 74, 77), "lo": (44, 48, 51),
        "rim": (176, 184, 186),
        "text": "#e8ecea", "digits": "#f4f4f2", "window": "dark",
    },
    "1950s": {
        "name": "cream-brass", "hi": (243, 228, 184), "mid": (228, 207, 155), "lo": (196, 174, 116),
        "rim": (252, 245, 222),
        "text": "#4a3720", "digits": "#4a3720", "window": "light",
        "wheel": (236, 223, 180), "gap": (26, 22, 18),
    },
    "1960s": {
        "name": "light-silver", "hi": (232, 232, 232), "mid": (206, 206, 206), "lo": (172, 172, 174),
        "rim": (246, 247, 248),
        "text": "#23252a", "digits": "#17181a", "window": "light",
        "wheel": (228, 228, 224), "gap": (22, 22, 24),
    },
    "2020s": {
        "name": "mint-silver", "hi": (205, 220, 212), "mid": (191, 206, 198), "lo": (166, 184, 176),
        "rim": (232, 242, 236),
        "text": "#28332e", "digits": "#333b37", "window": "light",
        "wheel": (232, 239, 233), "gap": (30, 38, 34),
    },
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


def lerp(a, b, t):
    return tuple(int(round(a[i] * (1.0 - t) + b[i] * t)) for i in range(3))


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
    # small assets (dial frame: ~122-160 px wide) must still get a valid range
    minlen = max(8, min(w - 2, max(200, w // 6)))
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


def draw_rivet(img, cx, cy, r, metal):
    """Domed rivet (no slot): dark ring, metal dome, centre dimple."""
    disc = lerp(metal["mid"], metal["rim"], 0.65)
    dome = lerp(metal["rim"], (255, 255, 255), 0.25)
    dimple = shade(metal["lo"], 0.55)
    ring = shade(metal["lo"], 0.30)

    def _draw(d):
        d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=ring + (190,))
        d.ellipse([cx - r * 0.85, cy - r * 0.85, cx + r * 0.85, cy + r * 0.85],
                  fill=disc + (255,))
        d.ellipse([cx - r * 0.55, cy - r * 0.62, cx + r * 0.45, cy + r * 0.35],
                  fill=dome + (255,))
        d.ellipse([cx - r * 0.16, cy - r * 0.16, cx + r * 0.16, cy + r * 0.16],
                  fill=dimple + (255,))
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


# ---------------------------------------------------------------- dial slot base
def render_dial(fmt, machine):
    W, H = FORMATS[fmt]
    metal = METALS[machine]
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    x, y = int(0.08 * W), int(0.15 * H)
    w, h = int(0.05 * W), int(0.35 * H)
    r = int(w * 0.22)
    # metal frame body: vertical gradient + light brushing
    body = vgrad(w, h, lerp(metal["mid"], metal["hi"], 0.50),
                 lerp(metal["mid"], metal["lo"], 0.45))
    body = brushed(body, 3.0, seed=3100 + list(MACHINES).index(machine) * 17,
                   line_density=6.0, cloud_amp=1.5)
    body_img = Image.fromarray(np.clip(body, 0, 255).astype(np.uint8), "RGB").convert("RGBA")
    mask = rounded_mask(W, H, [x, y, x + w, y + h], r)
    img.paste(body_img, (x, y), mask.crop((x, y, x + w, y + h)))
    # recessed dark channel
    cw = int(w * 0.52)
    cx0 = x + (w - cw) // 2
    ch = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    dc = ImageDraw.Draw(ch)
    dc.rounded_rectangle([cx0, y + int(h * 0.04), cx0 + cw, y + h - int(h * 0.04)],
                         radius=int(cw * 0.30), fill=(14, 14, 16, 255))
    img.alpha_composite(ch)
    # three detent notches on the channel's right wall
    notch = shade(metal["mid"], 0.55)
    for f in (0.5 / 3, 1.5 / 3, 2.5 / 3):
        ny = y + int(h * f)
        dc.ellipse([cx0 + cw - 4, ny - 3, cx0 + cw + 2, ny + 3], fill=notch + (255,))
    # translucent detail (dark outline, bright bevel, channel depth) blended
    outline = shade(metal["lo"], 0.35)
    bevel = lerp(metal["rim"], (255, 255, 255), 0.20)

    def _translucent(dl):
        dl.rounded_rectangle([x, y, x + w, y + h], radius=r,
                             outline=outline + (160,), width=2)
        dl.rounded_rectangle([x + 2, y + 2, x + w - 2, y + h // 2], radius=r,
                             outline=bevel + (180,), width=2)
        for i, alpha in enumerate((90, 55, 28)):
            yy0 = y + int(h * 0.04) + i * 3
            dl.line([cx0 + 3, yy0, cx0 + cw - 3, yy0], fill=(0, 0, 0, alpha), width=3)
            yy1 = y + h - int(h * 0.04) - i * 3
            dl.line([cx0 + 3, yy1, cx0 + cw - 3, yy1], fill=(0, 0, 0, alpha), width=3)
    blend_draw(img, _translucent,
               rounded_mask(W, H, [x, y, x + w, y + h], r))
    return img


# ---------------------------------------------------------------- odometer frame
def _window_wheels(img, wx0, wy0, wx1, wy1, r, metal):
    """Bake wheel strips + separator gaps into the odometer window (light wheels)."""
    W, H = img.size
    ww, wh = wx1 - wx0, wy1 - wy0
    wheel = np.array(metal["wheel"], dtype=np.float64)[None, None, :]
    yy = np.linspace(-1.0, 1.0, wh, dtype=np.float64)[:, None, None]
    # cylindrical shading: darker at top/bottom, brighter through the middle
    fac = 0.86 + 0.18 * np.cos(yy * math.pi / 2.0) ** 1.2
    arr = clamp(np.repeat(wheel * fac, ww, axis=1))
    # 3 separator gaps at the four digit-cell boundaries
    gap = max(5, int(0.0045 * W))
    cell = ww / 4.0
    for k in (1, 2, 3):
        gx = wx0 + int(round(k * cell)) - gap // 2
        x0 = max(wx0, gx)
        x1 = min(wx1, gx + gap)
        arr[:, x0 - wx0:x1 - wx0, :] = np.array(metal["gap"], dtype=np.float64)
    # slight per-cell horizontal cylinder (edges a touch darker)
    cell_w = ww / 4.0
    for k in range(4):
        x_start, x_end = int(round(k * cell_w)), int(round((k + 1) * cell_w))
        n = x_end - x_start
        if n <= 0:
            continue
        xx = np.linspace(-1.0, 1.0, n, dtype=np.float64)[None, :, None]
        arr[:, x_start:x_end, :] = clamp(arr[:, x_start:x_end, :] *
                                         (0.94 + 0.08 * np.cos(xx * math.pi / 2.0) ** 1.2))
    layer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    px = np.zeros((H, W, 4), dtype=np.uint8)
    px[wy0:wy1, wx0:wx1, :3] = arr.astype(np.uint8)
    px[wy0:wy1, wx0:wx1, 3] = 255
    layer = Image.fromarray(px, "RGBA")
    wmask = rounded_mask(W, H, [wx0, wy0, wx1, wy1], r)
    layer.putalpha(ImageChops.multiply(layer.split()[3], wmask))
    img.alpha_composite(layer)


def render_odometer(fmt, machine):
    W, H = FORMATS[fmt]
    metal = METALS[machine]
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    x, y = int(0.76 * W), int(0.13 * H)
    w, h = int(0.17 * W), int(0.27 * H)
    r = int(h * 0.16)
    # frame body: vertical metal gradient + brushed
    body = vgrad(w, h, lerp(metal["mid"], metal["hi"], 0.55),
                 lerp(metal["mid"], metal["lo"], 0.55))
    body = brushed(body, 4.0, seed=77 + list(MACHINES).index(machine) * 29,
                   line_density=3.0)
    body_img = Image.fromarray(np.clip(body, 0, 255).astype(np.uint8), "RGB").convert("RGBA")
    mask = rounded_mask(W, H, [x, y, x + w, y + h], r)
    img.paste(body_img, (x, y), mask.crop((x, y, x + w, y + h)))
    d = ImageDraw.Draw(img)
    # bevel: bright top (opaque); darker bottom + hairline go to the blend layer
    d.rounded_rectangle([x, y, x + w, y + h], radius=r, outline=metal["rim"] + (255,), width=3)
    # window
    inset = int(w * 0.075)
    wx0, wy0 = x + inset, y + int(h * 0.14)
    wx1, wy1 = x + w - inset, y + h - int(h * 0.14)
    if metal["window"] == "dark":
        d.rounded_rectangle([wx0, wy0, wx1, wy1], radius=int(h * 0.06), fill=(10, 10, 12, 255))
    else:
        _window_wheels(img, wx0, wy0, wx1, wy1, int(h * 0.06), metal)
        d = ImageDraw.Draw(img)
    # translucent detail: bottom bevel, hairline, window curve shading, chrome line
    bottom_bevel = shade(metal["lo"], 0.70)
    chrome_line = (200, 205, 210) if metal["window"] == "dark" else metal["gap"]

    def _translucent(dl):
        dl.rounded_rectangle([x + 3, y + h - 8, x + w - 3, y + h], radius=r,
                             outline=bottom_bevel + (200,), width=3)
        dl.rounded_rectangle([x, y, x + w, y + h], radius=r, outline=(0, 0, 0, 140), width=2)
        band = int((wy1 - wy0) * 0.30)
        for i in range(band):
            a = int(150 * (1 - i / band))
            dl.line([wx0 + 4, wy0 + 2 + i, wx1 - 4, wy0 + 2 + i], fill=(0, 0, 0, a), width=1)
            dl.line([wx0 + 4, wy1 - 2 - i, wx1 - 4, wy1 - 2 - i], fill=(0, 0, 0, a), width=1)
        dl.rounded_rectangle([wx0, wy0, wx1, wy1], radius=int(h * 0.06),
                             outline=chrome_line + (220,), width=2)
    blend_draw(img, _translucent,
               rounded_mask(W, H, [x, y, x + w, y + h], r))
    # four tiny corner screws on the frame (steel on every machine, per effect refs)
    sr = max(4, int(w * 0.028))
    for sx, sy in ((x + int(w * 0.055), y + int(h * 0.10)),
                   (x + w - int(w * 0.055), y + int(h * 0.10)),
                   (x + int(w * 0.055), y + h - int(h * 0.10)),
                   (x + w - int(w * 0.055), y + h - int(h * 0.10))):
        draw_screw(img, sx, sy, sr, slot_angle=30)
    return img


# ---------------------------------------------------------------- nameplate base
def render_nameplate(fmt, machine):
    W, H = FORMATS[fmt]
    metal = METALS[machine]
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    x, y = int(0.36 * W), int(0.48 * H)
    w, h = int(0.28 * W), int(0.37 * H)
    r = int(h * 0.10)
    # brushed metal plate, strong horizontal brushing
    body = vgrad(w, h, lerp(metal["mid"], metal["hi"], 0.40),
                 lerp(metal["mid"], metal["lo"], 0.50))
    body = brushed(body, 8.0, seed=4242 + list(MACHINES).index(machine) * 31,
                   line_density=4.5, cloud_amp=4.0)
    body_img = Image.fromarray(np.clip(body, 0, 255).astype(np.uint8), "RGB").convert("RGBA")
    mask = rounded_mask(W, H, [x, y, x + w, y + h], r)
    img.paste(body_img, (x, y), mask.crop((x, y, x + w, y + h)))
    d = ImageDraw.Draw(img)
    # chrome edge (bright outline opaque; bottom bevel + hairline blended)
    d.rounded_rectangle([x, y, x + w, y + h], radius=r, outline=metal["rim"] + (255,), width=3)
    bottom_bevel = shade(metal["lo"], 0.72)

    def _translucent(dl):
        dl.rounded_rectangle([x + 3, y + h - 7, x + w - 3, y + h], radius=r,
                             outline=bottom_bevel + (200,), width=3)
        dl.rounded_rectangle([x, y, x + w, y + h], radius=r, outline=(0, 0, 0, 130), width=2)
    blend_draw(img, _translucent,
               rounded_mask(W, H, [x, y, x + w, y + h], r))
    # rivets left / right, vertically centred
    rr = max(6, int(w * 0.030))
    cy = y + h // 2
    draw_rivet(img, x + int(w * 0.075), cy, rr, metal)
    draw_rivet(img, x + w - int(w * 0.075), cy, rr, metal)
    return img


# ---------------------------------------------------------------- knurled wheel
def render_wheel(fmt, machine):
    W, H = WHEEL_CANVAS[fmt]
    metal = METALS[machine]
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    x = int(0.0075 * W)
    w = int(0.045 * W)
    y, h = 4, H - 8
    r = int(w * 0.28)
    d = ImageDraw.Draw(img)
    # metal bar with cylindrical side shading (darker edges, lighter centre)
    edge = np.array(shade(metal["lo"], 0.82), dtype=np.float64)
    centre = np.array(lerp(metal["mid"], metal["hi"], 0.80), dtype=np.float64)
    xx = np.linspace(-1.0, 1.0, w)[None, :, None]
    fac = np.cos(xx * math.pi / 2) ** 1.5
    bar = edge + (centre - edge) * fac
    # horizontal ribs: tileable period dividing the height exactly.
    # 2026-12-01 knurl-regenerate batch: period divisor 8.0 -> 20.0 (each notch
    # moves ~2.5x further) and a deep smooth groove (crest +26 / valley -62,
    # peak-to-valley 88 vs the old 46) so rib contrast is clearly visible.
    # RIB_PERIOD_DIV must stay in sync with WHEEL_RIB_PERIOD_DIV in TopCover26.ets.
    k = max(4, int(round(h / RIB_PERIOD_DIV)))
    period = h / k
    yy = np.arange(h)[:, None]
    phase = (yy % period) / period
    rib = RIB_BIAS + RIB_AMP * np.cos(2.0 * math.pi * phase)
    bar = clamp(bar + rib[:, :, None])
    bar_img = Image.fromarray(bar.astype(np.uint8), "RGB").convert("RGBA")
    mask = rounded_mask(W, H, [x, y, x + w, y + h], r)
    img.paste(bar_img, (x, y), mask.crop((x, y, x + w, y + h)))
    # translucent detail (side rails, end shading, outline) blended
    rail = lerp(metal["rim"], (255, 255, 255), 0.25)
    outline = shade(metal["lo"], 0.35)

    def _translucent(dl):
        dl.line([x + 2, y + r, x + 2, y + h - r], fill=rail + (220,), width=2)
        dl.line([x + w - 3, y + r, x + w - 3, y + h - r], fill=rail + (220,), width=2)
        for i in range(10):
            a = int(120 * (1 - i / 10))
            dl.line([x + 3, y + 2 + i, x + w - 3, y + 2 + i], fill=(0, 0, 0, a), width=1)
            dl.line([x + 3, y + h - 2 - i, x + w - 3, y + h - 2 - i], fill=(0, 0, 0, a), width=1)
        dl.rounded_rectangle([x, y, x + w, y + h], radius=r, outline=outline + (150,), width=2)
    blend_draw(img, _translucent, placed_mask(mask, x, y, w, h))
    return img


# ---------------------------------------------------------------- jobs
JOBS = {}


def job(name):
    def deco(fn):
        JOBS[name] = fn
        return fn
    return deco


def _panel_job(m, fmt, suffix):
    return lambda: (render_panel(fmt, m), f"topcover-panel-{m}-v1{suffix}.png")


def _part_job(part, m, fmt, suffix):
    render = {"dial": render_dial, "odometer": render_odometer,
              "nameplate": render_nameplate, "wheel": render_wheel}[part]
    return lambda: (render(fmt, m), f"topcover-{part}-{m}-v1{suffix}.png")


for m in MACHINES:
    for fmt, suffix in (("phone", ""), ("wide", "-wide")):
        JOBS[f"panel-{m}-{fmt}"] = _panel_job(m, fmt, suffix)
        for part in ("dial", "odometer", "nameplate", "wheel"):
            JOBS[f"{part}-{m}-{fmt}"] = _part_job(part, m, fmt, suffix)

STAGE_PANELS = [f"panel-{m}-{fmt}" for m in MACHINES for fmt in ("phone", "wide")]
STAGE_PARTS = [f"{p}-{m}-{fmt}" for m in MACHINES for fmt in ("phone", "wide")
               for p in ("dial", "odometer", "nameplate", "wheel")]


def run_jobs(names, install=False):
    OUT.mkdir(parents=True, exist_ok=True)
    total = 0
    for name in names:
        fn = JOBS[name]
        img, fname = fn()
        path = OUT / fname
        img.save(path, optimize=True)
        size = path.stat().st_size
        total += size
        if install:
            INSTALL.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(path, INSTALL / fname)
        print(f"{fname}: {img.size[0]}x{img.size[1]} {size} bytes")
    print(f"total: {total} bytes ({total / 1024:.1f} KiB)")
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


def check_all(check_dir=None):
    """Sample key regions of every generated asset; print mean RGB + verdict."""
    root = Path(check_dir) if check_dir else INSTALL
    base_points = {
        "dial": [("frame", 0.088, 0.30), ("channel", 0.105, 0.32), ("outside", 0.50, 0.50)],
        "odometer": [("frame", 0.77, 0.14), ("window", 0.845, 0.265), ("outside", 0.50, 0.50)],
        "nameplate": [("plate", 0.50, 0.665), ("rivet", 0.381, 0.665), ("outside", 0.10, 0.90)],
        "wheel": [("wheel", 0.03, 0.50), ("outside", 0.50, 0.50)],
    }
    grand = 0
    for m in MACHINES:
        for suffix in ("", "-wide"):
            p = root / f"topcover-panel-{m}-v1{suffix}.png"
            if not p.exists():
                print(f"MISSING {p.name}")
                continue
            grand += p.stat().st_size
            vals = sample(p, [("panel-centre", 0.50, 0.80), ("groove", 0.50, 0.20),
                              ("chrome-left", 0.021, 0.50)])
            print(f"{p.name} ({p.stat().st_size} B): " +
                  "; ".join(f"{lb}={v}" for lb, v in vals))
            for part, pts in base_points.items():
                p = root / f"topcover-{part}-{m}-v1{suffix}.png"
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
    ap.add_argument("--check-dir", default=None)
    ap.add_argument("--install", action="store_true")
    args = ap.parse_args()
    if args.check:
        check_all(args.check_dir)
        return
    if args.jobs:
        names = args.jobs
    elif args.stage == 1:
        names = STAGE_PANELS
    elif args.stage == 2:
        names = STAGE_PARTS
    elif args.stage == 3:
        names = STAGE_PANELS + STAGE_PARTS
    else:
        names = list(JOBS)
    unknown = [n for n in names if n not in JOBS]
    if unknown:
        print("unknown jobs:", unknown, file=sys.stderr)
        sys.exit(2)
    run_jobs(names, install=args.install)


if __name__ == "__main__":
    main()
