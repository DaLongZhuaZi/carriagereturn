#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""make-theme-preview-assets.py — 主题页即时预览批（2026-12-01）的缩略图生成器。

把仓内**已有的真实渲染素材**合成为换装页（CustomizePage）用的小样，
输出到 entry/src/main/resources/rawfile/theme-preview/（全部 JPEG，深底 #241c16，
与换装页卡片底色一致，方形圆角由 ArkUI 裁剪）。

产物（19 张）：
  topcover-<slug>.jpg              5 张  机器标签「顶盖小样」
      源：rawfile/ui-parts/topcover-{panel,dial,odometer,nameplate}-<slug>-v1.png
      叠序：panel → dial → odometer → nameplate（与 TopCover26 运行期同素材、同槽位）
  keygrid-<variant>-<slug>.jpg     9 张  键盘帽形（rounded-rect / round × 4 机 + 2020s 方帽）
      四机源：tools/contract-assets/ui-parts/keycap-face[-round]-<slug>.png
      2020s 源：rawfile/ui-parts/cap3d-2020s-matte.png（真实运行期帽图，无 keycap-face 素材）
  body-<slug>.jpg                  5 张  机身配色（1920s-black / 1930s-grey / 1950s-cream / 1960s-lightgrey / 2020s-mint）
      五机源：rawfile/ui-parts/tile-<slug>-base.png（当前构建的机身颗粒贴片，真实材质），
      叠左上高光/右下压暗的机身边缘光，避免看起来像纯色块。

口径：
  - 所有源都是仓内真实渲染素材，不是程序画的纯色占位；本脚本只做缩放/合成/压缩。
  - 2020s 没有 keycap-face 画稿契约素材（历史上从未出图），键帽缩略图改用真实运行图
    cap3d-2020s-matte.png（KeyGrid 2020s 分支同一张），不伪造 2020s keycap-face。
  - 2026-12-01 清理批：旧「标准件」里的两件连同其缩略图与生成段一起删除。
  - 2026-12-02 2020s 素材补齐批：新增 tile-2020s-base/keybed/paperwell；键帽 2020s 缩略图
    改由 cap3d-2020s-matte 生成；body-2020s 改为与四机同法用 tile-2020s-base＋渐变重生。
  - 确定性：同输入同输出（无随机数）。

用法：
  python tools/make-theme-preview-assets.py            # 生成/覆盖全部缩略图
  python tools/make-theme-preview-assets.py --check    # 只校验源素材齐全，不写文件
"""
import argparse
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
ALL = MACHINES + ["2020s"]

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
    # 2020s 没有 keycap-face 画稿契约素材：用真实运行图 cap3d-2020s-matte.png（KeyGrid 同图），
    # 同一 fit_center＋flatten_jpeg 管线，输出方帽档名。
    src = load_rgba(UI / "cap3d-2020s-matte.png")
    thumb = fit_center(src, 264, 264)
    flatten_jpeg(thumb, OUT / "keygrid-rounded-rect-2020s.jpg")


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

    for slug in ALL:
        src = Image.open(UI / ("tile-%s-base.png" % slug)).convert("RGB")
        tile = np.asarray(src.resize((W, H), Image.LANCZOS)).astype(np.float32)
        lit = np.clip(tile + grad[:, :, None], 0, 255).astype(np.uint8)
        rounded_flatten(Image.fromarray(lit, "RGB").convert("RGBA"), "body-%s.jpg" % slug)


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
    for slug in ALL:
        p = UI / ("tile-%s-base.png" % slug)
        if not p.exists():
            missing.append(str(p))
    p = UI / "cap3d-2020s-matte.png"
    if not p.exists():
        missing.append(str(p))
    if missing:
        fail("源素材缺失 %d 项：\n  %s" % (len(missing), "\n  ".join(missing)))
    info("源素材齐全（顶盖 20、键帽契约 8、2020s 帽图 1、机身贴片 5）")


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
    make_body()
    info("主题预览缩略图生成完成 → %s" % OUT)


if __name__ == "__main__":
    main()