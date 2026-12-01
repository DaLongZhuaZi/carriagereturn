#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""make-keycap-assets.py — 五机键帽/空格条程序化重生（cap3d，2026-12-02 键帽打磨批）。

Deterministic numpy/PIL generator, modelled on tools/make-topcover-assets.py:
geometry + analytic shading + matte micro-grain, rendered at 3x supersample and
downscaled with Lanczos. No image generation is used.

Canvas / filenames are unchanged:
  cap3d-<machine>-matte.png   503x512 RGBA
  cap3d-space-<machine>.png   1024x270 RGBA

The five machines:
  1920s  glossy ivory cylinder, dished top with rim + specular highlights (unchanged look)
  1930s  matte bone-white cylinder, deeper dish, soft rim light
  1950s  warm cream low disc, dish + two-tone edge
  1960s  Selectric-style sculpted rounded-square key, light grey, deep dish
  2020s  square cool grey, deeper dish, bright edge line

Letters are NOT baked into the PNGs; KeyGrid draws them over the image.

Usage:
  python tools/make-keycap-assets.py                 # write all 10 to rawfile/ui-parts
  python tools/make-keycap-assets.py --out DIR       # write all 10 to DIR
  python tools/make-keycap-assets.py --machines 1930s,1950s --out DIR
"""
import argparse
import os
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
INSTALL = ROOT / "entry/src/main/resources/rawfile/ui-parts"
SS = 3  # supersample factor
SEED = 20261202


def smoothstep(a, b, x):
    t = np.clip((x - a) / (b - a), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def norm3(x, y, z):
    n = np.sqrt(x * x + y * y + z * z) + 1e-9
    return x / n, y / n, z / n


def lerp(a, b, t):
    return a + (b - a) * t


def rgb(c):
    return np.array(c, dtype=np.float32)


# ---------------------------------------------------------------- geometry
def ellipse_mask(xx, yy, cx, cy, rx, ry):
    return ((xx - cx) / rx) ** 2 + ((yy - cy) / ry) ** 2 <= 1.0


def rounded_mask(xx, yy, cx, cy, hw, hh, r):
    """SDF rounded rectangle, half-width hw / half-height hh, corner radius r."""
    qx = np.abs(xx - cx) - (hw - r)
    qy = np.abs(yy - cy) - (hh - r)
    d = np.sqrt(np.maximum(qx, 0.0) ** 2 + np.maximum(qy, 0.0) ** 2) \
        + np.minimum(np.maximum(qx, qy), 0.0) - r
    return d <= 0.0


def capsule_mask(xx, yy, cx, top, bottom, rx, ry):
    """Cylinder silhouette: top ellipse + straight sides + bottom ellipse."""
    cy_top = top + ry
    cy_bot = bottom - ry
    yy_c = np.clip(yy, cy_top, cy_bot)
    # distance to the central vertical segment, with elliptical metric
    dy = yy - yy_c
    d = ((xx - cx) / rx) ** 2 + (dy / ry) ** 2
    return d <= 1.0


def superell_r(u, v, n):
    return (np.abs(u) ** n + np.abs(v) ** n) ** (1.0 / n)


# ---------------------------------------------------------------- shading
def face_normals(u, v, r, depth, p=1.0, tilt_x=0.0, tilt_y=0.0):
    """Height field z = -depth*(1-r^2)^p in face-normalised coords.

    Returns screen-space normals (nx, ny, nz) for shading; u,v are pixel coords
    normalised so |u|,|v| <= 1 at the face edge.  Depth is in the same units as
    the face half-width so slopes are physically sensible.
    """
    r2 = np.minimum(r * r, 1.0)
    z = -depth * np.power(1.0 - r2, p)
    # analytic-ish gradient wrt normalised coordinates (scaled per-axis below)
    dz = 2.0 * depth * p * np.power(np.maximum(1.0 - r2, 1e-6), p - 1.0)
    gx = dz * u
    gy = dz * v
    nx = -gx + tilt_x
    ny = -gy + tilt_y
    nz = np.ones_like(nx)
    return norm3(nx, ny, nz), z


def shade_top(xx, yy, mask, cx, cy, hw, hh, shape, depth, albedo, opts, rng):
    """Return RGB (float) for the top face and an inside-rim highlight term."""
    u = (xx - cx) / hw
    v = (yy - cy) / hh
    if shape == "ellipse":
        r = np.sqrt(u * u + v * v)
    else:
        r = superell_r(u, v, opts.get("n", 4.0))
    nrm, _ = face_normals(u, v, r, depth, opts.get("p", 1.0),
                          opts.get("tilt_x", 0.0), opts.get("tilt_y", 0.0))
    nx, ny, nz = nrm
    # light from upper-left (screen coords: x right, y down => light y negative)
    lx, ly, lz = opts.get("light", (-0.45, -0.62, 0.82))
    ln = np.sqrt(lx * lx + ly * ly + lz * lz)
    lx, ly, lz = lx / ln, ly / ln, lz / ln
    diff = np.clip(nx * lx + ny * ly + nz * lz, 0.0, 1.0)
    amb = opts.get("ambient", 0.62)
    gain = opts.get("diffuse", 0.55)
    shade = amb + gain * diff
    # gentle vertical falloff towards the front rim
    shade *= 1.0 - opts.get("front_fall", 0.0) * smoothstep(-0.2, 1.0, v)
    # dish read: far side slightly shadowed, near side catches light
    vb = opts.get("v_bias", 0.0)
    if vb:
        shade *= 1.0 - vb * 0.5 + vb * smoothstep(-0.8, 0.95, v)
    out = albedo[None, None, :] * shade[..., None]

    # rim lip: darken the far (upper) inside edge, brighten the near (lower) lip
    rim_w = opts.get("rim_width", 0.10)
    band = smoothstep(1.0 - rim_w, 1.0 - rim_w * 0.35, r) * (1.0 - smoothstep(1.0 - rim_w * 0.1, 1.0, r))
    lip_dark = opts.get("lip_dark", 0.0)
    if lip_dark:
        upper = smoothstep(0.2, -0.85, v)
        out *= (1.0 - lip_dark * band * upper)[..., None]
    lip_light = opts.get("lip_light", 0.0)
    if lip_light:
        lower = smoothstep(-0.2, 0.85, v)
        out += albedo[None, None, :] * (lip_light * band * lower)[..., None]

    # rim ring: brighten a thin band just inside the edge (soft rim light)
    rim_strength = opts.get("rim", 0.0)
    if rim_strength:
        rim = band
        # stronger on upper-left, weaker on lower-right
        ang = -(u * 0.55 + v * 0.75)
        out += albedo[None, None, :] * (rim * rim_strength * np.clip(0.45 + ang, 0.15, 1.6))[..., None]

    # specular (glossy machines)
    spec = opts.get("spec", 0.0)
    if spec:
        vx, vy, vz = 0.0, 0.0, 1.0
        hx, hy, hz = lx + vx, ly + vy, lz + vz
        hn = np.sqrt(hx * hx + hy * hy + hz * hz)
        hx, hy, hz = hx / hn, hy / hn, hz / hn
        ndoth = np.clip(nx * hx + ny * hy + nz * hz, 0.0, 1.0)
        out += 255.0 * spec * np.power(ndoth, opts.get("shininess", 48.0))[..., None]

    # baked broad highlight blob (1920s gloss reads as a window reflection)
    blob = opts.get("blob", 0.0)
    if blob:
        bx = opts.get("blob_x", -0.30) * hw
        by = opts.get("blob_y", -0.52) * hh
        sx = opts.get("blob_sx", 0.30) * hw
        sy = opts.get("blob_sy", 0.22) * hh
        g = np.exp(-(((xx - cx - bx) / sx) ** 2 + ((yy - cy - by) / sy) ** 2) * 0.5)
        out += 255.0 * blob * g[..., None] * np.array([1.0, 0.985, 0.94], dtype=np.float32)

    # matte micro-grain: low amplitude, smoothed once at full SS resolution
    grain = opts.get("grain", 0.0)
    if grain:
        g = rng.standard_normal(r.shape).astype(np.float32)
        g = np.array(Image.fromarray(((g * 0.5 + 0.5) * 255).astype(np.uint8))
                     .filter(ImageFilter.GaussianBlur(1.6)), dtype=np.float32) / 255.0
        g = (g - 0.5) * 2.0
        out += g[..., None] * grain

    return out, r, (u, v)


def shade_side_round(xx, yy, mask, cx, rx, top, bottom, base, opts, rng):
    """Cylinder side-wall shading with left light, bottom AO and rim highlights."""
    u = np.clip((xx - cx) / rx, -1.0, 1.0)
    # Lambert on a cylinder, light from upper-left
    nx = u
    nz = np.sqrt(np.maximum(1.0 - u * u, 0.0))
    lx, ly, lz = opts.get("side_light", (-0.55, -0.25, 0.80))
    ln = np.sqrt(lx * lx + ly * ly + lz * lz)
    diff = np.clip(nx * (lx / ln) + nz * (lz / ln), 0.0, 1.0)
    shade = opts.get("side_ambient", 0.60) + opts.get("side_gain", 0.42) * diff
    # vertical gradient: darker to the bottom
    vv = np.clip((yy - top) / max(bottom - top, 1e-6), 0.0, 1.0)
    shade *= 1.0 - opts.get("side_fall", 0.20) * smoothstep(0.35, 1.0, vv)
    col = base[None, None, :] * shade[..., None]

    # glossy vertical sheen streaks on the flanks
    sheen = opts.get("side_sheen", 0.0)
    if sheen:
        for su, sw, amp in opts.get("sheen_specs", ((0.68, 0.05, 1.0), (-0.62, 0.06, 0.7))):
            g = np.exp(-((u - su) / sw) ** 2 * 0.5)
            col += amp * sheen * g[..., None] * np.array([1.0, 0.99, 0.95], dtype=np.float32)
    # left/right rim light lines
    edge = opts.get("side_edge", 0.0)
    if edge:
        for su, sw in ((-0.965, 0.028), (0.965, 0.028)):
            g = np.exp(-((np.abs(u) - abs(su)) / sw) ** 2 * 0.5)
            col += edge * g[..., None] * np.array([1.0, 0.98, 0.93], dtype=np.float32)
    # contact AO at the bottom
    bottom_ao = opts.get("bottom_ao", 0.25)
    col *= (1.0 - bottom_ao * smoothstep(0.82, 1.0, vv))[..., None]
    return col


def shade_side_square(xx, yy, mask, cx, cy, hw, hh, base, opts):
    u = np.clip((xx - cx) / hw, -1.0, 1.0)
    v = np.clip((yy - cy) / hh, -1.0, 1.0)
    lx, ly = -0.45, -0.70
    # directional ring light: top/left lit, bottom/right darker
    lit = np.clip(-(u * lx + v * ly) / np.sqrt(lx * lx + ly * ly), -1.0, 1.0)
    shade = opts.get("side_ambient", 0.78) + opts.get("side_gain", 0.20) * lit
    shade *= 1.0 - opts.get("side_fall", 0.10) * smoothstep(0.2, 1.0, v)
    col = base[None, None, :] * shade[..., None]
    return col


# ---------------------------------------------------------------- composition helpers
def premul_downsample(rgb_arr, alpha_arr, out_w, out_h):
    """Downsample RGBA safely: premultiply -> Lanczos each channel -> unpremultiply."""
    a_img = Image.fromarray((np.clip(alpha_arr, 0, 1) * 255).astype(np.uint8), "L")
    a_small = a_img.resize((out_w, out_h), Image.LANCZOS)
    a = np.asarray(a_small, dtype=np.float32) / 255.0
    chans = []
    for c in range(3):
        p = np.clip(rgb_arr[..., c], 0, 255) * np.clip(alpha_arr, 0, 1)
        p_small = Image.fromarray(p.astype(np.float32), "F").resize((out_w, out_h), Image.LANCZOS)
        chans.append(np.asarray(p_small, dtype=np.float32))
    rgb_out = np.stack(chans, axis=-1) / np.maximum(a[..., None], 1e-4)
    return np.clip(rgb_out, 0, 255), a


def add_shadow(alpha, xx, yy, cx, cy, rx, ry, blur_px, strength):
    """Add a soft contact shadow into the alpha channel (semi-transparent)."""
    d = ((xx - cx) / rx) ** 2 + ((yy - cy) / ry) ** 2
    sh = np.clip(1.0 - d, 0.0, 1.0) ** 2.0
    img = Image.fromarray((sh * 255).astype(np.uint8), "L")
    img = img.filter(ImageFilter.GaussianBlur(blur_px))
    return np.maximum(alpha, np.asarray(img, dtype=np.float32) / 255.0 * strength)


# ---------------------------------------------------------------- keycap specs
# All measurements in final-canvas pixels (503x512); scaled by SS at render time.
#
# 2026-12-02 键帽形体修正批（keycap/shape-fix）：只改形体，材质/颜色/碟深不动。
#   · 圆柱三机：顶面椭圆放大（ry 增大、rx 同步增大以保持俯视角下接近正圆），
#     直侧壁（柱体）缩短——顶面（上半椭圆面积）占帽剪影 ≥40%、柱体 <60%。
#     1920s ry108→188 / rx176.5→222；1930s 115→173 / rx164→208；1950s 174→188 / rx222→230；
#     直侧壁 1920s 440-2×108=224→40、1930s 356-2×115=126→40、1950s 396-2×174=48→40。
#   · 方键两机：帽剪影占画布宽 82.1%/75.3%→89.1%/87.3%，顶面亮面占画布宽
#     66.0%/64.8%→85.9%/84.7%（键帽间隙在 KeyGrid 键距中的占比压到三成以下）。
CAP_SPECS = {
    "1920s": dict(
        shape="round", rx=222.0, top=45, bottom=461, tcy=233, ry=188,
        albedo=(222, 211, 189), side=(194, 182, 157),
        dish=0.080, face_opts=dict(ambient=1.00, diffuse=0.06, rim=0.06,
                                   rim_width=0.08, spec=0.25, shininess=30,
                                   blob=0.24, blob_x=-0.42, blob_y=-0.55,
                                   blob_sx=0.32, blob_sy=0.22, grain=1.0,
                                   front_fall=0.0, v_bias=-0.10, lip_dark=0.0, lip_light=0.0),
        side_opts=dict(side_ambient=0.97, side_gain=0.06, side_fall=0.03,
                       side_sheen=0.25, side_edge=0.04, bottom_ao=0.04),
    ),
    "1930s": dict(
        shape="round", rx=208.0, top=60, bottom=446, tcy=233, ry=173,
        albedo=(232, 226, 212), side=(197, 189, 173),
        dish=0.155, face_opts=dict(ambient=0.92, diffuse=0.22, rim=0.0, v_bias=0.05, lip_dark=0.05, lip_light=0.04,
                                   rim_width=0.06, spec=0.02, shininess=16,
                                   grain=1.5, front_fall=0.06,
                                   light=(-0.40, -0.70, 0.75)),
        side_opts=dict(side_ambient=0.88, side_gain=0.12, side_fall=0.08,
                       side_edge=0.06, bottom_ao=0.14),
        two_tone=None,
    ),
    "1950s": dict(
        shape="round", rx=230.0, top=44, bottom=460, tcy=232, ry=188,
        albedo=(238, 224, 193), side=(192, 174, 144),
        dish=0.135, face_opts=dict(ambient=0.92, diffuse=0.20, rim=0.0, v_bias=0.05, lip_dark=0.04, lip_light=0.03,
                                   rim_width=0.06, spec=0.0, shininess=20,
                                   grain=1.2, front_fall=0.05,
                                   light=(-0.36, -0.72, 0.78)),
        side_opts=dict(side_ambient=0.88, side_gain=0.11, side_fall=0.07,
                       side_edge=0.05, bottom_ao=0.12),
        two_tone=dict(color=(172, 148, 112), width=0.030, alpha=0.45),
    ),
    "1960s": dict(
        shape="square", rx=225.0, top=45, bottom=465, tcy=196, ry=135,
        corner=0.30, face_corner=0.30, taper=0.04, face_w=0.96, face_h=0.90,
        albedo=(202, 201, 196), side=(146, 146, 143),
        dish=0.200, face_opts=dict(ambient=0.88, diffuse=0.30, rim=0.0,
                                  rim_width=0.05, spec=0.02, shininess=22,
                                  grain=1.7, front_fall=0.05, n=3.2,
                                  tilt_y=0.05, v_bias=0.06, lip_dark=0.03, lip_light=0.0,
                                  light=(-0.42, -0.66, 0.78)),
        side_opts=dict(side_ambient=0.84, side_gain=0.16, side_fall=0.14),
        two_tone=None,
    ),
    "2020s": dict(
        shape="square", rx=220.0, top=50, bottom=458, tcy=205, ry=135,
        corner=0.25, face_corner=0.24, taper=0.03, face_w=0.97, face_h=0.88,
        albedo=(178, 190, 199), side=(126, 138, 147),
        dish=0.160, face_opts=dict(ambient=0.88, diffuse=0.26, rim=0.07,
                                  rim_width=0.025, spec=0.04, shininess=30,
                                  grain=1.1, front_fall=0.05, n=4.0,
                                  v_bias=0.06, lip_dark=0.04, lip_light=0.02,
                                  light=(-0.40, -0.65, 0.80)),
        side_opts=dict(side_ambient=0.84, side_gain=0.15, side_fall=0.12),
        two_tone=None,
    ),
}


def render_cap(machine):
    spec = CAP_SPECS[machine]
    w, h = 503, 512
    W, H = w * SS, h * SS
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
    xx /= SS
    yy /= SS
    cx = w / 2.0
    rng = np.random.default_rng(SEED + sum(ord(c) for c in machine))

    alpha = np.zeros((H, W), dtype=np.float32)
    color = np.zeros((H, W, 3), dtype=np.float32)
    fo = spec["face_opts"]

    if spec["shape"] == "round":
        rx, top, bottom, tcy, ry = spec["rx"], spec["top"], spec["bottom"], spec["tcy"], spec["ry"]
        sil = capsule_mask(xx, yy, cx, top, bottom, rx, ry)
        face = ellipse_mask(xx, yy, cx, tcy, rx * 0.985, ry * 0.96)
        face_col, _, _ = shade_top(xx, yy, face, cx, tcy, rx * 0.985, ry * 0.96,
                                   "ellipse", spec["dish"], rgb(spec["albedo"]), fo, rng)
        side_col = shade_side_round(xx, yy, sil & ~face, cx, rx, top, bottom,
                                    rgb(spec["side"]), spec["side_opts"], rng)
        # two-tone edge: a coloured ring just inside the top face rim (1950s)
        tt = spec.get("two_tone")
        if tt:
            u = (xx - cx) / (rx * 0.985)
            v = (yy - tcy) / (ry * 0.96)
            r = np.sqrt(u * u + v * v)
            ring = smoothstep(1.0 - tt["width"], 1.0 - tt["width"] * 0.4, r) \
                * (1.0 - smoothstep(1.0 - tt["width"] * 0.15, 1.0, r))
            face_col = face_col * (1.0 - ring[..., None] * tt["alpha"]) \
                + rgb(tt["color"])[None, None, :] * (ring[..., None] * tt["alpha"] * 0.85)
        color = np.where(face[..., None], face_col, side_col)
        alpha = sil.astype(np.float32)
    else:
        rx, top, bottom, tcy, ry = spec["rx"], spec["top"], spec["bottom"], spec["tcy"], spec["ry"]
        hw_b, hw_t = rx, rx * (1.0 - spec["taper"])
        cy_sil = (top + bottom) / 2.0
        # silhouette: trapezoid-ish rounded rect; approximate with bottom rounded rect
        sil = rounded_mask(xx, yy, cx, cy_sil, hw_b, (bottom - top) / 2.0,
                           spec["corner"] * 2 * hw_b * 0.5)
        # taper: shrink horizontally toward the top
        tt = np.clip((yy - top) / max(bottom - top, 1e-6), 0.0, 1.0)
        allowed = lerp(hw_b, hw_t, 1.0 - tt)  # top narrower
        sil &= np.abs(xx - cx) <= allowed
        hw_face = rx * spec.get("face_w", 0.86)
        hh_face = ry * spec.get("face_h", 0.86)
        face = rounded_mask(xx, yy, cx, tcy, hw_face, hh_face, spec["face_corner"] * 2 * hw_face * 0.5)
        face_col, _, _ = shade_top(xx, yy, face, cx, tcy, hw_face, hh_face,
                                   "square", spec["dish"], rgb(spec["albedo"]), fo, rng)
        side_col = shade_side_square(xx, yy, sil & ~face, cx, (top + bottom) / 2.0,
                                     hw_b, (bottom - top) / 2.0, rgb(spec["side"]), spec["side_opts"])
        # soft shadow cast by the top face onto the side wall
        fs = np.asarray(Image.fromarray((face * 255).astype(np.uint8), "L").filter(ImageFilter.GaussianBlur(5 * SS)), dtype=np.float32) / 255.0
        side_col *= (1.0 - 0.28 * fs)[..., None]
        color = np.where(face[..., None], face_col, side_col)
        alpha = sil.astype(np.float32)

    # contact shadow (soft, to match the old assets' grounded look)
    alpha = add_shadow(alpha, xx, yy, cx, spec["bottom"] + 3, spec["rx"] * 0.90, 14, 12 * SS, 0.30)
    out_rgb, out_a = premul_downsample(color, alpha, w, h)
    rgba = np.dstack([np.clip(out_rgb, 0, 255), np.clip(out_a * 255, 0, 255)]).astype(np.uint8)
    return Image.fromarray(rgba, "RGBA")


# ---------------------------------------------------------------- space bars
SPACE_SPECS = {
    "1920s": dict(shape="pill", top=58.0, bottom=210.0, hw=486.0,
                  albedo=(222, 211, 189), side=(206, 194, 170), dish=0.05,
                  face_opts=dict(ambient=1.0, diffuse=0.05, rim=0.05, rim_width=0.14,
                                 spec=0.04, shininess=28, grain=1.0, front_fall=0.0,
                                 v_bias=-0.08, lip_dark=0.0, lip_light=0.0),
                  side_opts=dict(side_ambient=0.97, side_gain=0.04, side_fall=0.02),
                  gloss=True),
    "1930s": dict(shape="pill", top=76.0, bottom=196.0, hw=486.0,
                  albedo=(232, 226, 212), side=(214, 207, 192), dish=0.09,
                  face_opts=dict(ambient=0.99, diffuse=0.07, rim=0.0, rim_width=0.10,
                                 spec=0.01, shininess=14, grain=1.4, front_fall=0.02,
                                 v_bias=0.03, lip_dark=0.01, lip_light=0.0),
                  side_opts=dict(side_ambient=0.95, side_gain=0.06, side_fall=0.03)),
    "1950s": dict(shape="pill", top=76.0, bottom=196.0, hw=486.0,
                  albedo=(238, 224, 193), side=(215, 197, 167), dish=0.08,
                  face_opts=dict(ambient=1.0, diffuse=0.05, rim=0.0, rim_width=0.10,
                                 spec=0.01, shininess=18, grain=1.2, front_fall=0.02,
                                 v_bias=0.02, lip_dark=0.0, lip_light=0.0),
                  side_opts=dict(side_ambient=0.95, side_gain=0.05, side_fall=0.03),
                  two_tone=(172, 148, 112)),
    "1960s": dict(shape="square", top=106.0, bottom=210.0, hw=486.0,
                  albedo=(202, 201, 196), side=(170, 170, 166), dish=0.12,
                  face_opts=dict(ambient=0.91, diffuse=0.16, rim=0.0, rim_width=0.08,
                                 spec=0.01, shininess=20, grain=1.6, front_fall=0.04,
                                 n=3.4, v_bias=0.05, lip_dark=0.03, lip_light=0.0),
                  side_opts=dict(side_ambient=0.92, side_gain=0.08, side_fall=0.05),
                  square_r=0.28),
    "2020s": dict(shape="square", top=90.0, bottom=182.0, hw=486.0,
                  albedo=(178, 190, 199), side=(150, 161, 169), dish=0.10,
                  face_opts=dict(ambient=0.91, diffuse=0.15, rim=0.05, rim_width=0.05,
                                 spec=0.02, shininess=26, grain=1.0, front_fall=0.04,
                                 n=4.2, v_bias=0.05, lip_dark=0.03, lip_light=0.0),
                  side_opts=dict(side_ambient=0.92, side_gain=0.08, side_fall=0.05),
                  square_r=0.24),
}


def render_space(machine):
    spec = SPACE_SPECS[machine]
    w, h = 1024, 270
    W, H = w * SS, h * SS
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
    xx /= SS
    yy /= SS
    cx = w / 2.0
    top, bottom, hw = spec["top"], spec["bottom"], spec["hw"]
    cy = (top + bottom) / 2.0
    bar_h = bottom - top
    rng = np.random.default_rng(SEED + 97 + sum(ord(c) for c in machine))

    if spec["shape"] == "pill":
        sil = rounded_mask(xx, yy, cx, cy, hw, bar_h / 2.0, bar_h / 2.0)
        face_h = bar_h * 0.90
        face_cy = cy - bar_h * 0.02
        face = rounded_mask(xx, yy, cx, face_cy, hw - 8, face_h / 2.0, face_h / 2.0)
    else:
        r = spec.get("square_r", 0.25) * bar_h
        sil = rounded_mask(xx, yy, cx, cy, hw, bar_h / 2.0, r)
        face_h = bar_h * 0.88
        face_cy = cy - bar_h * 0.03
        face = rounded_mask(xx, yy, cx, face_cy, hw - 10, face_h / 2.0, r * 0.7)

    fo = dict(spec["face_opts"])
    fo.setdefault("n", 4.0)
    face_col, _, _ = shade_top(xx, yy, face, cx, face_cy, hw - 14,
                               face_h / 2.0, "square", spec["dish"], rgb(spec["albedo"]), fo, rng)
    u = np.abs(xx - cx) / hw
    face_col *= (1.0 - 0.05 * smoothstep(0.92, 1.0, u))[..., None]

    if spec.get("two_tone"):
        tt = spec["two_tone"]
        uu = (xx - cx) / (hw - 14)
        vv = (yy - face_cy) / (face_h / 2.0)
        rr = superell_r(uu, vv, 6.0)
        ring = smoothstep(0.93, 0.985, rr) * (1.0 - smoothstep(0.998, 1.0, rr))
        face_col = face_col * (1 - ring[..., None] * 0.55) + rgb(tt)[None, None, :] * (ring[..., None] * 0.45)

    side_col = shade_side_square(xx, yy, sil & ~face, cx, cy, hw, bar_h / 2.0,
                                 rgb(spec["side"]), spec["side_opts"])
    fs = np.asarray(Image.fromarray((face * 255).astype(np.uint8), "L").filter(ImageFilter.GaussianBlur(4 * SS)), dtype=np.float32) / 255.0
    side_col *= (1.0 - 0.05 * fs)[..., None]

    if spec.get("gloss"):
        gy = np.exp(-(((yy - (face_cy - face_h * 0.28)) / (face_h * 0.18)) ** 2) * 0.5)
        face_col += 22.0 * gy[..., None] * np.array([1.0, 0.99, 0.95], dtype=np.float32)

    color = np.where(face[..., None], face_col, side_col)
    alpha = sil.astype(np.float32)
    alpha = add_shadow(alpha, xx, yy, cx, bottom + 2, hw * 0.98, 8, 6 * SS, 0.20)

    out_rgb, out_a = premul_downsample(color, alpha, w, h)
    rgba = np.dstack([np.clip(out_rgb, 0, 255), np.clip(out_a * 255, 0, 255)]).astype(np.uint8)
    return Image.fromarray(rgba, "RGBA")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default=str(INSTALL))
    ap.add_argument("--machines", default="1920s,1930s,1950s,1960s,2020s")
    ap.add_argument("--only", default="all", choices=["all", "cap", "space"])
    args = ap.parse_args()
    out = Path(args.out)
    out.mkdir(parents=True, exist_ok=True)
    machines = [m.strip() for m in args.machines.split(",") if m.strip()]
    for m in machines:
        if args.only in ("all", "cap"):
            img = render_cap(m)
            p = out / f"cap3d-{m}-matte.png"
            img.save(p)
            print(f"wrote {p}")
        if args.only in ("all", "space"):
            img = render_space(m)
            p = out / f"cap3d-space-{m}.png"
            img.save(p)
            print(f"wrote {p}")


if __name__ == "__main__":
    main()
