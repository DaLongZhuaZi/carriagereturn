#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""make-theme-preview-assets.py — 主题页即时预览批（2026-12-01）的缩略图生成器。

把仓内**已有的真实渲染素材**合成为换装页（CustomizePage）用的小样，
输出到 entry/src/main/resources/rawfile/theme-preview/（全部 JPEG，深底 #241c16，
与换装页卡片底色一致，方形圆角由 ArkUI 裁剪）。

产物（27 张）：
  topcover-<slug>.jpg              5 张  机器标签「顶盖小样」
      源：rawfile/ui-parts/topcover-{panel,dial,odometer,nameplate}-<slug>-v1.png
      叠序：panel → dial → odometer → nameplate（与 TopCover26 运行期同素材、同槽位）
  keygrid-<variant>-<slug>.jpg     8 张  键盘帽形（rounded-rect / round × 4 机）
      源：tools/contract-assets/ui-parts/keycap-face[-round]-<slug>.png
  basket-<variant>-<slug>.jpg      8 张  字篮风格（flat-line / metal-gradient × 4 机）
      源：git 历史 f79227c:entry/src/main/resources/rawfile/ui-parts/basket-fan[-metal]-<slug>.png
          （W4 清零引用时移出 HAP 的变体图；png 太大不入 HAP，这里压成缩略图）
  knob-<variant>.jpg               2 张  旋钮面（metal-knurl / matte-black）
      源：rawfile/ui-parts/knob-metal.png / knob-matteblack.png
  body-<slug>.jpg                  5 张  机身配色（1920s-black / 1930s-grey / 1950s-cream / 1960s-lightgrey / 2020s-mint）
      四台老机源：rawfile/ui-parts/tile-<slug>-base.png（当前构建的机身颗粒贴片，真实材质），
      叠左上高光/右下压暗的机身边缘光，避免看起来像纯色块。
      2020s 无 tile 贴片，源改用 rawfile/ui-parts/topcover-panel-2020s-v1.png（顶盖真实烘焙面板）
      左下干净区块裁切（避开中上黑弧与两侧螺钉），保留其真实拉丝纹理，不另叠渐变。

口径：
  - 所有源都是仓内真实渲染素材，不是程序画的纯色占位；本脚本只做缩放/合成/压缩。
  - 2020s 没有 key-grid/basket 变体素材（历史上从未出图），预览回落 1920s 同型件并在
    REPORT 的已知限制里写明；top cover 有 2020s 素材，不回落。
  - 确定性：同输入同输出（无随机数）。

用法：
  python tools/make-theme-preview-assets.py            # 生成/覆盖全部缩略图
  python tools/make-theme-preview-assets.py --check    # 只校验源素材齐全，不写文件
"""
import argparse
import io
import os
import subprocess
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
RAW = ROOT / "entry" / "src" / "main" / "resources" / "rawfile"
UI = RAW / "ui-parts"
CONTRACT = ROOT / "tools" / "contract-assets" / "ui-parts"
OUT = RAW / "theme-preview"

BG = (36, 28, 22)  # #241c16，与 CustomizePage 卡片底色一致
MACHINES = ["1920s", "1930s", "1950s", "1960s"]
FOUR = ["1920s", "1930s", "1950s", "1960s"]
# 2020s 的键帽/字篮没有独立变体素材：按机型目录注释（批 74：2020s 几何与色板同 1920s）回落。
SLUG_FALLBACK = {"2020s": "1920s"}

# W4 之前的字篮变体图所在提交（文件仍在 git 历史里；png 太大，不入 HAP）。
BASKET_COMMIT = "f79227c"

TOPCOVER_PARTS = ["panel", "dial", "odometer", "nameplate"]


def fail(msg: str) -> None:
    print("[FAIL]", msg)
    sys.exit(1)


def info(msg: str) -> None:
    print("[ok]", msg)


def load_rgba(path: Path) -> Image.Image:
    if not path.exists():
        fail("缺少素材: %s" % path)
    return Image.open(path).convert("RGBA")


def git_blob(commit: str, rel: str) -> bytes:
    p = subprocess.run(["git", "show", "%s:%s" % (commit, rel)],
                       cwd=str(ROOT), capture_output=True)
    if p.returncode != 0:
        fail("git show 失败: %s:%s" % (commit, rel))
    return p.stdout


def basket_source(variant: str, slug: str) -> Image.Image:
    """字篮变体图：优先读 tools/theme-preview-src，缺失则从 git 历史取。"""
    suffix = "-metal" if variant == "metal-gradient" else ""
    name = "basket-fan%s-%s.png" % (suffix, slug)
    rel = "entry/src/main/resources/rawfile/ui-parts/" + name
    local = ROOT / "tools" / "theme-preview-src" / name
    if local.exists():
        return Image.open(local).convert("RGBA")
    data = git_blob(BASKET_COMMIT, rel)
    return Image.open(io.BytesIO(data)).convert("RGBA")


def fit_center(src: Image.Image, box_w: int, box_h: int) -> Image.Image:
    """等比缩放到 box 内并居中，返回透明画布。"""
    w, h = src.size
    k = min(box_w / float(w), box_h / float(h))
    nw, nh = max(1, int(round(w * k))), max(1, int(round(h * k)))
    img = src.resize((nw, nh), Image.LANCZOS)
    canvas = Image.new("RGBA", (box_w, box_h), (0, 0, 0, 0))
    canvas.alpha_composite(img, ((box_w - nw) // 2, (box_h - nh) // 2))
    return canvas


def flatten_jpeg(img: Image.Image, path: Path, quality: int = 88) -> None:
    bg = Image.new("RGBA", img.size, BG + (255,))
    bg.alpha_composite(img)
    bg.convert("RGB").save(path, "JPEG", quality=quality, optimize=True)
    print("[out] %-42s %5d B  %s" % (path.name, path.stat().st_size, img.size))


# ---------------------------------------------------------------- 机器顶盖小样
def make_topcover() -> None:
    for slug in MACHINES + ["2020s"]:
        canvas = None
        for part in TOPCOVER_PARTS:
            p = UI / ("topcover-%s-%s-v1.png" % (part, slug))
            layer = load_rgba(p)
            if canvas is None:
                canvas = Image.new("RGBA", layer.size, (0, 0, 0, 0))
            if layer.size != canvas.size:
                fail("顶盖素材尺寸不一致: %s %s vs %s" % (p.name, layer.size, canvas.size))
            canvas.alpha_composite(layer)
        small = canvas.resize((816, 271), Image.LANCZOS)
        flatten_jpeg(small, OUT / ("topcover-%s.jpg" % slug))


# ---------------------------------------------------------------- 键帽帽形
def make_keygrid() -> None:
    for slug in FOUR:
        for variant, fname in [("rounded-rect", "keycap-face-%s.png" % slug),
                               ("round", "keycap-face-round-%s.png" % slug)]:
            src = load_rgba(CONTRACT / fname)
            thumb = fit_center(src, 264, 264)
            flatten_jpeg(thumb, OUT / ("keygrid-%s-%s.jpg" % (variant, slug)))


# ---------------------------------------------------------------- 字篮风格
def make_basket() -> None:
    for slug in FOUR:
        for variant in ["flat-line", "metal-gradient"]:
            src = basket_source(variant, slug)
            thumb = fit_center(src, 336, 200)
            flatten_jpeg(thumb, OUT / ("basket-%s-%s.jpg" % (variant, slug)))


# ---------------------------------------------------------------- 旋钮面
def make_knob() -> None:
    for variant, fname in [("metal-knurl", "knob-metal.png"),
                           ("matte-black", "knob-matteblack.png")]:
        src = load_rgba(UI / fname)
        thumb = fit_center(src, 248, 248)
        flatten_jpeg(thumb, OUT / ("knob-%s.jpg" % variant))


# ---------------------------------------------------------------- 机身配色
def make_body() -> None:
    W, H = 320, 160
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
    # 左上顶光 → 右下压暗（与全 App「左上顶光 5500K」同向），幅度 ±14 色阶
    grad = 14.0 - 28.0 * ((xx / (W - 1)) * 0.45 + (yy / (H - 1)) * 0.55)

    def rounded_flatten(img: Image.Image, name: str) -> None:
        # 圆角（18px）烘焙到深底上，避免卡片里露出直角
        mask = Image.new("L", (W, H), 0)
        ImageDraw.Draw(mask).rounded_rectangle([0, 0, W - 1, H - 1], radius=18, fill=255)
        out = Image.new("RGBA", (W, H), BG + (255,))
        out.paste(img, (0, 0), mask)
        flatten_jpeg(out, OUT / name, quality=90)

    for slug in FOUR:
        src = Image.open(UI / ("tile-%s-base.png" % slug)).convert("RGB")
        tile = np.asarray(src.resize((W, H), Image.LANCZOS)).astype(np.float32)
        lit = np.clip(tile + grad[:, :, None], 0, 255).astype(np.uint8)
        rounded_flatten(Image.fromarray(lit, "RGB").convert("RGBA"), "body-%s.jpg" % slug)

    # 2020s-mint：无 tile 贴片，取顶盖真实面板左下干净区块（避开中上黑弧与螺钉）裁切。
    # 源区块 800×400（2:1），已含真实拉丝纹理与明暗，不再叠渐变。
    panel = load_rgba(UI / "topcover-panel-2020s-v1.png")
    if panel.size[0] < 1100 or panel.size[1] < 800:
        fail("2020s 顶盖面板尺寸不足: %s" % (panel.size,))
    crop = panel.crop((300, 370, 1100, 770)).resize((W, H), Image.LANCZOS)
    rounded_flatten(crop, "body-2020s.jpg")


def check_sources() -> None:
    missing = []
    for slug in MACHINES + ["2020s"]:
        for part in TOPCOVER_PARTS:
            p = UI / ("topcover-%s-%s-v1.png" % (part, slug))
            if not p.exists():
                missing.append(str(p))
    for slug in FOUR:
        for f in ["keycap-face-%s.png" % slug, "keycap-face-round-%s.png" % slug]:
            if not (CONTRACT / f).exists():
                missing.append(str(CONTRACT / f))
        for v in ["flat-line", "metal-gradient"]:
            suffix = "-metal" if v == "metal-gradient" else ""
            rel = "entry/src/main/resources/rawfile/ui-parts/basket-fan%s-%s.png" % (suffix, slug)
            local = ROOT / "tools" / "theme-preview-src" / ("basket-fan%s-%s.png" % (suffix, slug))
            if local.exists():
                continue
            p = subprocess.run(["git", "cat-file", "-e", "%s:%s" % (BASKET_COMMIT, rel)],
                               cwd=str(ROOT), capture_output=True)
            if p.returncode != 0:
                missing.append("%s:%s" % (BASKET_COMMIT, rel))
        p = UI / ("tile-%s-base.png" % slug)
        if not p.exists():
            missing.append(str(p))
    for f in ["knob-metal.png", "knob-matteblack.png", "topcover-panel-2020s-v1.png"]:
        if not (UI / f).exists():
            missing.append(str(UI / f))
    if missing:
        fail("源素材缺失 %d 项：\n  %s" % (len(missing), "\n  ".join(missing)))
    info("源素材齐全（顶盖 20、键帽 8、字篮 8、旋钮 2、机身贴片 4＋2020s 顶盖面板 1）")


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--check", action="store_true", help="只校验源素材，不生成")
    args = ap.parse_args()
    check_sources()
    if args.check:
        return
    OUT.mkdir(parents=True, exist_ok=True)
    make_topcover()
    make_keygrid()
    make_basket()
    make_knob()
    make_body()
    info("主题预览缩略图生成完成 → %s" % OUT)


if __name__ == "__main__":
    main()
