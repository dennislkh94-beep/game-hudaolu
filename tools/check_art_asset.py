#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""check_art_asset.py — 依 STYLE_CARD 檢查 AI 生成素材是否可進《護道錄》。

用途
    取代「工作員肉眼判讀素材」這一環。把 STYLE_CARD.md 的硬性要求
    （畫布、真 alpha、留白、色溫、去背邊緣、縮小後可辨）寫成可執行斷言，
    對單檔或整個目錄輸出 PASS / WARN / FAIL 與具體原因。

用法
    python tools/check_art_asset.py game/assets/art
    python tools/check_art_asset.py game/assets/art/battle/temp --profile portrait
    python tools/check_art_asset.py foo.png --profile skill-icon --json
    python tools/check_art_asset.py --list-profiles

    預設 --profile auto：依檔名與路徑猜測類別。
    不想打指令就雙擊 tools\\check-art.bat。

結束碼
    0  全部 PASS 或僅 WARN
    1  至少一項 FAIL
    2  用法錯誤或找不到檔案

輸出
    預設為人類可讀文字。加 --json 時，標準輸出只有純 JSON 陣列（可直接餵給
    jq 或 CI），摘要改走標準錯誤。

依賴
    Pillow（必備）。numpy 有則加速，無則退回純 PIL 路徑。

設計原則
    1. 每條檢查都對應 STYLE_CARD.md 或程式碼裡的具體數字，不憑感覺。
    2. FAIL 代表「這張圖進遊戲會壞」，WARN 代表「可接受但要人看一眼」。
    3. 只讀，不改動任何素材。
"""

from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

try:
    from PIL import Image
except ImportError:  # pragma: no cover
    sys.stderr.write("需要 Pillow：pip install pillow\n")
    raise SystemExit(2)

try:
    import numpy as np
    HAVE_NUMPY = True
except ImportError:  # pragma: no cover
    HAVE_NUMPY = False


# ---------------------------------------------------------------------------
# STYLE_CARD 色票（game/assets/art/battle/STYLE_CARD.md §色票）
# ---------------------------------------------------------------------------
PALETTE = {
    "paper": (0xE6, 0xE1, 0xD6),
    "panel": (0xF0, 0xEB, 0xE3),
    "ink": (0x2C, 0x2F, 0x33),
    "qing": (0x4A, 0x5E, 0x62),
    "stroke": (0x9A, 0xA3, 0xA0),
    "xinmo": (0x6B, 0x4E, 0x6E),
    "gongye": (0xA8, 0x5A, 0x52),
    "xianji": (0x8B, 0x3E, 0x32),
}
PAPER = PALETTE["paper"]


# ---------------------------------------------------------------------------
# 類別設定。數字來源標在註解裡，改動前先改 STYLE_CARD。
# ---------------------------------------------------------------------------
PROFILES = {
    # 戰鬥全身立繪：STYLE_CARD.md:60「來源圖：青煙戰鬥全身 256×384」
    "portrait": {
        "canvas": (256, 384),
        "canvas_tolerance": 0.0,      # 硬要求，不接受偏差
        "aspect_tolerance": 0.02,
        "need_alpha": True,
        "require_transparent_corners": True,
        "opaque_range": (0.15, 0.85),  # 全透明＝空圖；全不透明＝沒去背
        "margin_min": 0.015,           # 四周留白 ≥ 1.5% 邊長
        "hole_max": 0.004,             # 內部破洞 ≤ 0.4%（去背失敗的破口）
        "halo_max": 0.15,              # 殘留紙白像素 ≤ 15%（縮小後會發光）
        "soft_edge_range": (0.002, 0.12),
        "warmth_range": (-4.0, 14.0),
        "palette_p90_max": 72.0,
        "body_height_range": (0.72, 0.96),
        "display_px": 130,             # STYLE_CARD.md:20「全身可視高度約 120–140px」
        "legibility_min": 0.55,
    },
    # 技能圖示：程式以 icon_max_width = 52 顯示（battle_controller.gd:398）
    "skill-icon": {
        "canvas": (256, 256),
        "canvas_tolerance": 0.0,
        "aspect_tolerance": 0.02,
        "need_alpha": False,           # 現行三張為 RGB 紙底，可接受
        "require_transparent_corners": False,
        "opaque_range": (0.50, 1.01),
        "margin_min": 0.02,
        # 按鈕本身有 2px content margin（battle_controller.gd:373-376），
        # 所以留白不足只算 WARN，不擋上架。
        "margin_severity": "warn",
        "hole_max": 1.01,              # 紙底圖不判破洞
        "halo_max": 1.01,
        "soft_edge_range": (0.0, 1.01),
        "warmth_range": (-4.0, 14.0),
        "palette_p90_max": 72.0,
        "body_height_range": (0.0, 1.01),
        "display_px": 52,
        "legibility_min": 0.60,
    },
    # 技能圖的原始生成檔（1024×1024，尚未縮到 256）
    "skill-source": {
        "canvas": None,
        "canvas_tolerance": 1.0,
        "aspect_tolerance": 1.0,
        "need_alpha": False,
        "require_transparent_corners": False,
        "opaque_range": (0.50, 1.01),
        "margin_min": 0.01,
        "margin_severity": "warn",
        "margin_from_ink": True,
        "hole_max": 1.01,
        "halo_max": 1.01,
        "soft_edge_range": (0.0, 1.01),
        "warmth_range": (-4.0, 16.0),
        "palette_p90_max": 78.0,
        "body_height_range": (0.0, 1.01),
        "display_px": 52,
        "legibility_min": 0.60,
    },
    # 戰鬥背景：視窗 1280×720（STYLE_CARD.md:10）
    "background": {
        "canvas": (1280, 720),
        "canvas_tolerance": 0.02,
        "aspect_tolerance": 0.02,
        "need_alpha": False,
        "require_transparent_corners": False,
        "opaque_range": (0.90, 1.01),
        "margin_min": 0.0,
        "hole_max": 1.01,
        "halo_max": 1.01,
        "soft_edge_range": (0.0, 1.01),
        "warmth_range": (-4.0, 16.0),
        "palette_p90_max": 80.0,
        "body_height_range": (0.0, 1.01),
        "display_px": 1280,
        "legibility_min": 0.0,
    },
    # 原始生成檔（未去背、未裁切）。只驗「這張圖本身有沒有構圖條件」，
    # 不要求 alpha 與畫布——它本來就要進後處理。
    "source": {
        "canvas": None,
        "canvas_tolerance": 1.0,
        "aspect_tolerance": 1.0,
        "need_alpha": False,
        "require_transparent_corners": False,
        "opaque_range": (0.50, 1.01),
        "margin_min": 0.01,            # 主體不可貼邊，否則去背後無法留白
        "margin_from_ink": True,
        "hole_max": 1.01,
        "halo_max": 1.01,
        "soft_edge_range": (0.0, 1.01),
        "warmth_range": (-4.0, 16.0),
        "palette_p90_max": 78.0,
        "body_height_range": (0.60, 0.97),
        "display_px": 130,
        "legibility_min": 0.55,
    },
    # 只驗通用項（alpha、色溫、尺寸可自由）
    "loose": {
        "canvas": None,
        "canvas_tolerance": 1.0,
        "aspect_tolerance": 1.0,
        "need_alpha": False,
        "require_transparent_corners": False,
        "opaque_range": (0.01, 1.01),
        "margin_min": 0.0,
        "hole_max": 1.01,
        "halo_max": 1.01,
        "soft_edge_range": (0.0, 1.01),
        "warmth_range": (-6.0, 18.0),
        "palette_p90_max": 90.0,
        "body_height_range": (0.0, 1.01),
        "display_px": 128,
        "legibility_min": 0.0,
    },
}


# ---------------------------------------------------------------------------
# 影像分析（numpy 與純 PIL 兩條路徑，結果一致）
# ---------------------------------------------------------------------------
def load(path: Path) -> Image.Image:
    im = Image.open(path)
    im.load()
    return im


def to_rgba(im: Image.Image) -> Image.Image:
    return im.convert("RGBA")


def alpha_array(rgba: Image.Image):
    a = rgba.getchannel("A")
    if HAVE_NUMPY:
        return np.asarray(a, dtype=np.uint8)
    return a


def stats_numpy(rgba: Image.Image) -> dict:
    arr = np.asarray(rgba, dtype=np.uint8)
    alpha = arr[:, :, 3]
    rgb = arr[:, :, :3].astype(np.float32)
    h, w = alpha.shape
    total = float(h * w)
    opaque_mask = alpha >= 250
    opaque = float(opaque_mask.sum())
    clear = float((alpha <= 8).sum())
    soft = float(((alpha > 8) & (alpha < 250)).sum())

    out = {
        "width": w,
        "height": h,
        "opaque_ratio": opaque / total,
        "clear_ratio": clear / total,
        "soft_ratio": soft / total,
        "has_alpha_channel": rgba.mode == "RGBA",
    }

    # 四角是否全透明
    corners = [alpha[0, 0], alpha[0, w - 1], alpha[h - 1, 0], alpha[h - 1, w - 1]]
    out["corner_alphas"] = [int(c) for c in corners]
    out["corners_transparent"] = all(int(c) <= 8 for c in corners)

    # 邊界留白：以不透明區域的 bbox 計算
    if opaque > 0:
        ys, xs = np.where(alpha > 8)
        x0, x1 = int(xs.min()), int(xs.max())
        y0, y1 = int(ys.min()), int(ys.max())
    else:
        x0 = y0 = 0
        x1, y1 = w - 1, h - 1
    out["bbox"] = [x0, y0, x1 + 1, y1 + 1]
    out["margins"] = {
        "left": x0 / w,
        "top": y0 / h,
        "right": (w - 1 - x1) / w,
        "bottom": (h - 1 - y1) / h,
    }
    out["bbox_fill"] = ((x1 - x0 + 1) * (y1 - y0 + 1)) / total

    # 內部破洞：全透明像素中，不與畫布邊界連通的部分
    if opaque > 0:
        transparent = alpha <= 8
        outside = np.zeros((h, w), dtype=bool)
        # 從四邊種子開始，用逐列/逐欄掃描近似 flood fill（純 numpy，不需 scipy）
        # 以 PIL 的 ImageDraw.floodfill 太慢，這裡用迭代膨脹的收斂法
        frontier = np.zeros((h, w), dtype=bool)
        frontier[0, :] = transparent[0, :]
        frontier[-1, :] = transparent[-1, :]
        frontier[:, 0] = transparent[:, 0]
        frontier[:, -1] = transparent[:, -1]
        outside = frontier.copy()
        for _ in range(4 * max(h, w)):
            grow = outside.copy()
            grow[1:, :] |= outside[:-1, :]
            grow[:-1, :] |= outside[1:, :]
            grow[:, 1:] |= outside[:, :-1]
            grow[:, :-1] |= outside[:, 1:]
            grow &= transparent
            if np.array_equal(grow, outside):
                break
            outside = grow
        holes = transparent & ~outside
        out["hole_ratio"] = float(holes.sum()) / total
        out["hole_px"] = int(holes.sum())
    else:
        out["hole_ratio"] = 0.0
        out["hole_px"] = 0

    # 紙白殘留：不透明但亮度高、飽和度低 = 沒去乾淨的紙底
    if opaque > 0:
        px = rgb[opaque_mask]
        lum = px.mean(axis=1)
        sat = px.max(axis=1) - px.min(axis=1)
        halo = ((lum > 200) & (sat < 25)).sum()
        out["halo_ratio"] = float(halo) / max(opaque, 1.0)
        out["halo_px"] = int(halo)
        mean = px.mean(axis=0)
    else:
        px = rgb.reshape(-1, 3)
        out["halo_ratio"] = 0.0
        out["halo_px"] = 0
        mean = px.mean(axis=0)

    # 前景遮罩：有 alpha 就用 alpha；整張不透明（AI 原始輸出）就改用「非底色」
    # 底色以該圖自己的邊界中位數為準，不假設等於 STYLE_CARD 的宣紙色——
    # 實測生成檔的紙底約 #F8F9F4，比色票的 #E6E1D6 亮 42 個 RGB 單位。
    if out["opaque_ratio"] < 0.98:
        fg = opaque_mask
        out["fg_source"] = "alpha"
        out["local_paper"] = list(PAPER)
    else:
        border = np.concatenate([
            rgb[0, :, :], rgb[-1, :, :], rgb[:, 0, :], rgb[:, -1, :]
        ])
        local_paper = np.median(border, axis=0)
        dist_paper = np.linalg.norm(rgb - local_paper, axis=2)
        fg = dist_paper > 34.0
        out["fg_source"] = "ink"
        out["local_paper"] = [float(v) for v in local_paper]

    # 邊界留白：以「從邊界往內，直到該列／欄的前景密度達到 0.5%」計算。
    # 直接取前景 bbox 會被一兩個孤立的墨點（例如飛濺到邊緣的淡墨）判成貼邊，
    # 實測 Swordmaster.jpeg 第 0 欄只有 11 個像素，屬雜點而非構圖問題。
    if fg.sum() > 0:
        edge_eps = 0.005
        col_cov = fg.sum(axis=0) / max(h, 1)
        row_cov = fg.sum(axis=1) / max(w, 1)

        def lead(cov, length):
            n = 0
            for v in cov:
                if v >= edge_eps:
                    break
                n += 1
            return n / length

        out["ink_margins"] = {
            "left": lead(col_cov, w),
            "right": lead(col_cov[::-1], w),
            "top": lead(row_cov, h),
            "bottom": lead(row_cov[::-1], h),
        }
        # bbox 仍保留，供除錯參考
        ys, xs = np.where(fg)
        out["ink_bbox"] = [int(xs.min()), int(ys.min()),
                           int(xs.max()) + 1, int(ys.max()) + 1]
    else:
        out["ink_margins"] = {"left": 0.0, "right": 0.0, "top": 0.0, "bottom": 0.0}
        out["ink_bbox"] = [0, 0, w, h]

    # 前景身體高度：每列前景像素數達最大寬度 35% 的連續帶
    rows = fg.sum(axis=1)
    if rows.max() > 0:
        band = np.where(rows > rows.max() * 0.35)[0]
        out["fg_height_ratio"] = (float(band.max() - band.min() + 1) / h
                                  if len(band) else 0.0)
    else:
        out["fg_height_ratio"] = 0.0

    out["mean_rgb"] = [float(v) for v in mean]
    out["warmth"] = float(mean[0] - mean[2])

    # 與 8 色票的距離（只看前景像素）
    sample = rgb[fg] if fg.sum() > 0 else rgb.reshape(-1, 3)
    if len(sample) > 60000:
        idx = np.linspace(0, len(sample) - 1, 60000).astype(int)
        sample = sample[idx]
    pal = np.array(list(PALETTE.values()), dtype=np.float32)
    d = np.linalg.norm(sample[:, None, :] - pal[None, :, :], axis=2).min(axis=1)
    out["palette_mean"] = float(d.mean())
    out["palette_p90"] = float(np.percentile(d, 90))

    out["body_height_ratio"] = out["fg_height_ratio"]

    return out


def stats_pure_pil(rgba: Image.Image) -> dict:
    """無 numpy 時的退回路徑。功能較少但主要斷言齊備。"""
    w, h = rgba.size
    total = float(w * h)
    a = rgba.getchannel("A")
    hist = a.histogram()
    clear = float(sum(hist[0:9]))
    opaque = float(sum(hist[250:256]))
    soft = total - clear - opaque
    rgb = rgba.convert("RGB")

    corners = [a.getpixel(p) for p in [(0, 0), (w - 1, 0), (0, h - 1), (w - 1, h - 1)]]
    bbox = a.getbbox() or (0, 0, w, h)
    x0, y0, x1, y1 = bbox

    px = list(rgb.crop(bbox).getdata()) if opaque > 0 else list(rgb.getdata())
    if len(px) > 60000:
        step = len(px) // 60000 + 1
        px = px[::step]
    n = max(len(px), 1)
    mean = [sum(p[i] for p in px) / n for i in range(3)]
    halo = sum(1 for p in px if (p[0] + p[1] + p[2]) / 3 > 200
               and max(p) - min(p) < 25)
    pal = list(PALETTE.values())
    dists = []
    for p in px:
        dists.append(min(((p[0] - q[0]) ** 2 + (p[1] - q[1]) ** 2 + (p[2] - q[2]) ** 2) ** 0.5
                         for q in pal))
    dists.sort()

    # 前景遮罩（純 PIL 版）：有 alpha 用 alpha，否則以「非紙色」掃描
    ink_bbox = bbox
    fg_height = (y1 - y0) / h
    fg_source = "alpha" if opaque / total < 0.98 else "ink"

    def lead_from_coverage(cov, length=None, eps=0.005):
        """從邊界往內，數到第一個密度達 eps 的列／欄，回傳佔比。

        與 numpy 路徑同一套定義，避免兩條路徑對「貼邊」判定不一致。
        cov 是每一欄（或列）的前景密度，值域 0..1；length 預設為 cov 長度。
        """
        if length is None:
            length = len(cov)
        if length <= 0:
            return 0.0
        n = 0
        for v in cov:
            if v >= eps:
                break
            n += 1
        return n / length

    if fg_source == "ink":
        # 底色用該圖自己的邊界中位數，與 numpy 路徑一致。
        # 生成檔的紙底約 #F8F9F4，比色票的 #E6E1D6 亮約 42 個 RGB 單位，
        # 用常數會把大片淡墨誤判成前景。
        border = []
        for xx in range(w):
            border.append(rgb.getpixel((xx, 0)))
            border.append(rgb.getpixel((xx, h - 1)))
        for yy in range(h):
            border.append(rgb.getpixel((0, yy)))
            border.append(rgb.getpixel((w - 1, yy)))
        border.sort()
        local_paper = border[len(border) // 2]

        scan = rgb.copy()
        scan.thumbnail((320, 320), Image.Resampling.BILINEAR)
        sw, sh = scan.size
        sp = scan.load()
        ix0, iy0, ix1, iy1 = sw, sh, -1, -1
        rowcount = [0] * sh
        colcount = [0] * sw
        for yy in range(sh):
            for xx in range(sw):
                p = sp[xx, yy]
                d = ((p[0] - local_paper[0]) ** 2 + (p[1] - local_paper[1]) ** 2
                     + (p[2] - local_paper[2]) ** 2) ** 0.5
                if d > 34.0:
                    rowcount[yy] += 1
                    colcount[xx] += 1
                    ix0 = min(ix0, xx); ix1 = max(ix1, xx)
                    iy0 = min(iy0, yy); iy1 = max(iy1, yy)
        if ix1 >= 0:
            ink_bbox = [int(ix0 / sw * w), int(iy0 / sh * h),
                        int((ix1 + 1) / sw * w), int((iy1 + 1) / sh * h)]
            ink_margins = {
                "left": lead_from_coverage([c / sh for c in colcount]),
                "right": lead_from_coverage([c / sh for c in reversed(colcount)]),
                "top": lead_from_coverage([c / sw for c in rowcount]),
                "bottom": lead_from_coverage([c / sw for c in reversed(rowcount)]),
            }
            peak = max(rowcount)
            band = [i for i, c in enumerate(rowcount) if peak and c > peak * 0.35]
            if band:
                fg_height = (band[-1] - band[0] + 1) / sh
    else:
        # 有真 alpha：用 alpha 的列／欄密度算留白，與 numpy 路徑一致
        al = a.load()
        rowcount = [0] * h
        colcount = [0] * w
        for yy in range(h):
            row = 0
            for xx in range(w):
                if al[xx, yy] > 8:
                    row += 1
                    colcount[xx] += 1
            rowcount[yy] = row
        ink_margins = {
            "left": lead_from_coverage([c / h for c in colcount]),
            "right": lead_from_coverage([c / h for c in reversed(colcount)]),
            "top": lead_from_coverage([c / w for c in rowcount]),
            "bottom": lead_from_coverage([c / w for c in reversed(rowcount)]),
        }

    return {
        "width": w, "height": h,
        "opaque_ratio": opaque / total,
        "clear_ratio": clear / total,
        "soft_ratio": soft / total,
        "has_alpha_channel": rgba.mode == "RGBA",
        "corner_alphas": [int(c) for c in corners],
        "corners_transparent": all(int(c) <= 8 for c in corners),
        "bbox": [x0, y0, x1, y1],
        "margins": {"left": x0 / w, "top": y0 / h,
                    "right": (w - x1) / w, "bottom": (h - y1) / h},
        "bbox_fill": ((x1 - x0) * (y1 - y0)) / total,
        "ink_bbox": ink_bbox,
        "ink_margins": ink_margins,
        "fg_height_ratio": fg_height,
        "fg_source": fg_source,
        "hole_ratio": 0.0, "hole_px": 0,
        "halo_ratio": halo / n, "halo_px": halo,
        "mean_rgb": mean, "warmth": mean[0] - mean[2],
        "palette_mean": sum(dists) / n,
        "palette_p90": dists[int(n * 0.9)],
        "body_height_ratio": fg_height,
        "note": "numpy 未安裝，破洞與身體高度為近似值",
    }


def legibility(rgba: Image.Image, display_px: int) -> float:
    """縮到遊戲實際顯示尺寸後，對比度保留率。

    水墨的飛白與暈染在縮小後最容易消失。以灰階標準差比值衡量：
    若縮小後 std 掉到原始的一半以下，代表細節已被平均掉。
    """
    if display_px <= 0:
        return 1.0
    w, h = rgba.size
    # 依比例縮到「高度 = display_px」，避免把寬扁的圖硬拉成正方形
    scale = display_px / float(max(w, h))
    nw, nh = max(2, int(round(w * scale))), max(2, int(round(h * scale)))
    base = rgba.convert("L")
    small = base.resize((nw, nh), Image.Resampling.LANCZOS)

    if HAVE_NUMPY:
        s0 = float(np.asarray(base, dtype=np.float32).std())
        s1 = float(np.asarray(small, dtype=np.float32).std())
    else:
        s0 = _std(list(base.getdata()))
        s1 = _std(list(small.getdata()))
    if s0 < 1e-6:
        return 0.0
    return s1 / s0


def _std(vals):
    n = len(vals)
    if n == 0:
        return 0.0
    m = sum(vals) / n
    return (sum((v - m) ** 2 for v in vals) / n) ** 0.5


# ---------------------------------------------------------------------------
# 檢查
# ---------------------------------------------------------------------------
class Result:
    def __init__(self, path: Path, profile: str):
        self.path = path
        self.profile = profile
        self.checks = []

    def add(self, level: str, name: str, detail: str):
        self.checks.append({"level": level, "name": name, "detail": detail})

    def ok(self, name, detail=""):
        self.add("PASS", name, detail)

    def warn(self, name, detail):
        self.add("WARN", name, detail)

    def fail(self, name, detail):
        self.add("FAIL", name, detail)

    @property
    def worst(self) -> str:
        if any(c["level"] == "FAIL" for c in self.checks):
            return "FAIL"
        if any(c["level"] == "WARN" for c in self.checks):
            return "WARN"
        return "PASS"


def guess_profile(path: Path) -> str:
    name = path.name.lower()
    parts = [p.lower() for p in path.parts]
    # 已去背的成品
    if name.endswith("_cutout.png"):
        return "portrait"
    if "background" in name or name.endswith("_bg.png"):
        return "background"
    # 未去背的原始生成檔：整張不透明，只驗構圖條件
    if path.suffix.lower() in (".jpg", ".jpeg"):
        if "skill" in name:
            return "skill-source"
        if any(k in name for k in ("qingyan", "swordmaster", "attack_forward",
                                   "seed", "idle", "attack")):
            return "source"
        return "loose"
    if "skill" in name or "icon" in name or "status" in name:
        return "skill-icon"
    if "preview" in parts or "capture" in name or "cell2x" in name:
        return "loose"
    return "loose"


def check(path: Path, profile_name: str) -> Result:
    cfg = PROFILES[profile_name]
    res = Result(path, profile_name)

    try:
        im = load(path)
    except Exception as exc:
        res.fail("可讀取", "無法開啟：%s" % exc)
        return res

    rgba = to_rgba(im)
    st = stats_numpy(rgba) if HAVE_NUMPY else stats_pure_pil(rgba)
    w, h = st["width"], st["height"]

    # 1. 畫布尺寸
    target = cfg["canvas"]
    if target is None:
        res.ok("畫布尺寸", "%d×%d（類別不設限）" % (w, h))
    else:
        tol = cfg["canvas_tolerance"]
        tw, th = target
        if w == tw and h == th:
            res.ok("畫布尺寸", "%d×%d 符合規格" % (w, h))
        elif tol <= 0.0:
            res.fail("畫布尺寸", "應為 %d×%d，實際 %d×%d" % (tw, th, w, h))
        else:
            dev = max(abs(w - tw) / tw, abs(h - th) / th)
            if dev <= tol:
                res.warn("畫布尺寸", "應為 %d×%d，實際 %d×%d（偏差 %.1f%%）"
                         % (tw, th, w, h, dev * 100))
            else:
                res.fail("畫布尺寸", "應為 %d×%d，實際 %d×%d（偏差 %.1f%%）"
                         % (tw, th, w, h, dev * 100))

    # 2. 長寬比
    if target is not None:
        want = target[0] / target[1]
        got = w / h
        dev = abs(got - want) / want
        if dev <= cfg["aspect_tolerance"]:
            res.ok("長寬比", "%.4f 對 %.4f" % (got, want))
        else:
            res.fail("長寬比", "%.4f，規格 %.4f（差 %.1f%%）" % (got, want, dev * 100))

    # 3. alpha 通道
    if cfg["need_alpha"]:
        if st["has_alpha_channel"]:
            res.ok("真 alpha", "RGBA")
        else:
            res.fail("真 alpha", "檔案為 %s，無 alpha 通道" % im.mode)
    else:
        res.ok("真 alpha", "此類別不要求（%s）" % im.mode)

    # 4. 四角透明
    if cfg["require_transparent_corners"]:
        if st["corners_transparent"]:
            res.ok("四角透明", "四角 alpha 均 ≤ 8")
        else:
            res.fail("四角透明", "四角 alpha = %s，背景未去乾淨"
                     % st["corner_alphas"])
    elif cfg.get("margin_from_ink"):
        res.ok("四角透明", "原始生成檔，待去背")
    else:
        res.ok("四角透明", "此類別不要求")

    # 5. 不透明覆蓋率
    lo, hi = cfg["opaque_range"]
    if lo <= st["opaque_ratio"] <= hi:
        res.ok("不透明覆蓋率", "%.1f%%（允許 %.0f–%.0f%%）"
               % (st["opaque_ratio"] * 100, lo * 100, min(hi, 1.0) * 100))
    elif cfg.get("margin_from_ink") and st["opaque_ratio"] >= 0.98:
        # AI 原始輸出本來就整張不透明，改報前景覆蓋率
        res.ok("不透明覆蓋率", "整張不透明（原始生成檔，前景佔 %.1f%%）"
               % (st["ink_bbox"][2] and
                  (st["ink_bbox"][2] - st["ink_bbox"][0]) *
                  (st["ink_bbox"][3] - st["ink_bbox"][1]) /
                  (st["width"] * st["height"]) * 100))
    else:
        res.fail("不透明覆蓋率", "%.1f%%，允許 %.0f–%.0f%%"
                 % (st["opaque_ratio"] * 100, lo * 100, min(hi, 1.0) * 100))

    # 6. 四周留白
    #    有真 alpha 的圖看 alpha 邊界；AI 原始輸出（整張不透明）看前景墨跡邊界。
    use_ink = cfg.get("margin_from_ink", False) or st.get("fg_source") == "ink"
    m = st["ink_margins"] if use_ink else st["margins"]
    side = "前景" if use_ink else "不透明區"
    worst_side = min(m, key=lambda k: m[k])
    sev = cfg.get("margin_severity", "fail")
    if m[worst_side] >= cfg["margin_min"]:
        res.ok("四周留白", "%s最小 %.1f%%（%s 側）"
               % (side, m[worst_side] * 100, worst_side))
    elif sev == "warn":
        res.warn("四周留白", "%s%s 側僅 %.1f%%，建議 ≥ %.1f%%（會貼邊）"
                 % (side, worst_side, m[worst_side] * 100, cfg["margin_min"] * 100))
    else:
        res.fail("四周留白", "%s%s 側僅 %.1f%%，要求 ≥ %.1f%%（貼邊，縮放會切到）"
                 % (side, worst_side, m[worst_side] * 100, cfg["margin_min"] * 100))

    # 7. 內部破洞（只對真 alpha 圖有意義）
    if cfg.get("margin_from_ink"):
        res.ok("內部破洞", "原始生成檔不適用")
    elif st["hole_ratio"] <= cfg["hole_max"]:
        res.ok("內部破洞", "%d px（%.3f%%）" % (st["hole_px"], st["hole_ratio"] * 100))
    else:
        res.fail("內部破洞", "%d px（%.3f%%），上限 %.2f%%——去背穿透了筆觸"
                 % (st["hole_px"], st["hole_ratio"] * 100, cfg["hole_max"] * 100))

    # 8. 紙白殘留（原始生成檔整張都是紙白，不適用）
    if cfg.get("margin_from_ink") or not cfg["need_alpha"]:
        res.ok("紙白殘留", "此類別不適用")
    elif st["halo_ratio"] <= cfg["halo_max"]:
        res.ok("紙白殘留", "%.1f%%" % (st["halo_ratio"] * 100))
    else:
        res.fail("紙白殘留", "%.1f%%，上限 %.0f%%——縮小後會出現白色光暈"
                 % (st["halo_ratio"] * 100, cfg["halo_max"] * 100))

    # 9. 軟邊比例
    lo, hi = cfg["soft_edge_range"]
    if not cfg["need_alpha"]:
        res.ok("邊緣羽化", "此類別不適用")
    elif lo <= st["soft_ratio"] <= hi:
        res.ok("邊緣羽化", "%.2f%% 為半透明" % (st["soft_ratio"] * 100))
    elif st["soft_ratio"] < lo:
        res.warn("邊緣羽化", "僅 %.3f%% 半透明——邊緣可能是硬切，飛白被剪掉"
                 % (st["soft_ratio"] * 100))
    else:
        res.warn("邊緣羽化", "%.2f%% 半透明，偏高——暈染過度，縮小後會糊"
                 % (st["soft_ratio"] * 100))

    # 10. 色溫
    lo, hi = cfg["warmth_range"]
    if lo <= st["warmth"] <= hi:
        res.ok("色溫（R−B）", "%+.1f（允許 %+.0f 至 %+.0f）" % (st["warmth"], lo, hi))
    else:
        res.warn("色溫（R−B）", "%+.1f，超出 %+.0f 至 %+.0f——與宣紙底不協調"
                 % (st["warmth"], lo, hi))

    # 11. 色票距離
    if st["palette_p90"] <= cfg["palette_p90_max"]:
        res.ok("色票距離", "p90 %.0f（上限 %.0f）"
               % (st["palette_p90"], cfg["palette_p90_max"]))
    else:
        res.warn("色票距離", "p90 %.0f 超過 %.0f——中間調偏離 8 色票，考慮量化"
                 % (st["palette_p90"], cfg["palette_p90_max"]))

    # 12. 主體高度占比
    lo, hi = cfg["body_height_range"]
    if lo <= st["body_height_ratio"] <= hi:
        res.ok("主體高度占比", "%.1f%%（允許 %.0f–%.0f%%）"
               % (st["body_height_ratio"] * 100, lo * 100, hi * 100))
    elif lo > 0.0:
        # 主體偏小只是浪費解析度，可裁切補救，不擋上架；偏大才是構圖問題。
        if st["body_height_ratio"] < lo:
            res.warn("主體高度占比", "%.1f%% 低於 %.0f%%——主體偏小，浪費解析度，"
                     "可用裁切補救" % (st["body_height_ratio"] * 100, lo * 100))
        else:
            res.fail("主體高度占比", "%.1f%% 高於 %.0f%%——主體貼滿畫面，無留白"
                     % (st["body_height_ratio"] * 100, hi * 100))

    # 13. 縮小後可辨
    if cfg["legibility_min"] > 0.0:
        ratio = legibility(rgba, cfg["display_px"])
        if ratio >= cfg["legibility_min"]:
            res.ok("縮小後可辨", "%dpx 下對比保留 %.0f%%"
                   % (cfg["display_px"], ratio * 100))
        else:
            res.fail("縮小後可辨", "%dpx 下僅保留 %.0f%% 對比（要求 ≥ %.0f%%）"
                     % (cfg["display_px"], ratio * 100, cfg["legibility_min"] * 100))

    # 14. 檔案大小
    size_kb = path.stat().st_size / 1024.0
    if size_kb > 4096:
        res.warn("檔案大小", "%.0f KB，過大——檢查是否忘了壓縮" % size_kb)
    else:
        res.ok("檔案大小", "%.0f KB" % size_kb)

    return res


# ---------------------------------------------------------------------------
# 輸出
# ---------------------------------------------------------------------------
ICON = {"PASS": "PASS", "WARN": "WARN", "FAIL": "FAIL"}


def print_result(res: Result, verbose: bool) -> None:
    print("[%s] %s  (類別：%s)" % (ICON[res.worst], res.path.name, res.profile))
    for c in res.checks:
        if c["level"] == "PASS" and not verbose:
            continue
        print("    %-4s %-14s %s" % (c["level"], c["name"], c["detail"]))
    if not verbose and res.worst == "PASS":
        print("    全部通過")


def collect(targets):
    files = []
    exts = (".png", ".jpg", ".jpeg", ".webp")
    for t in targets:
        p = Path(t)
        if p.is_dir():
            for f in sorted(p.rglob("*")):
                if f.is_file() and f.suffix.lower() in exts:
                    files.append(f)
        elif p.is_file():
            files.append(p)
        else:
            sys.stderr.write("找不到 %s\n" % t)
            raise SystemExit(2)
    return files


def main() -> int:
    ap = argparse.ArgumentParser(
        description="依 STYLE_CARD 檢查《護道錄》美術素材是否可進遊戲。")
    ap.add_argument("targets", nargs="*", help="檔案或目錄；省略時掃 game/assets/art")
    ap.add_argument("--profile", default="auto",
                    choices=["auto"] + sorted(PROFILES),
                    help="檢查類別，預設依檔名自動判斷")
    ap.add_argument("--json", action="store_true", help="輸出 JSON")
    ap.add_argument("--verbose", "-v", action="store_true", help="連通過項一併列出")
    ap.add_argument("--list-profiles", action="store_true", help="列出所有類別")
    args = ap.parse_args()

    if args.list_profiles:
        for name, cfg in PROFILES.items():
            print("%-12s 畫布=%s  顯示尺寸=%spx" % (
                name,
                "不限" if cfg["canvas"] is None else "%d×%d" % cfg["canvas"],
                cfg["display_px"]))
        return 0

    if not args.targets:
        # 無參數時預設掃 repo 的美術根目錄，方便雙擊或直接跑。
        default_dir = Path(__file__).resolve().parent.parent / "game" / "assets" / "art"
        if default_dir.is_dir():
            args.targets = [str(default_dir)]
        else:
            ap.print_help()
            return 2

    files = collect(args.targets)
    if not files:
        sys.stderr.write("目錄內沒有可檢查的圖檔。\n")
        return 2

    results = []
    for f in files:
        prof = guess_profile(f) if args.profile == "auto" else args.profile
        results.append(check(f, prof))

    if args.json:
        payload = []
        for r in results:
            payload.append({
                "path": str(r.path),
                "profile": r.profile,
                "verdict": r.worst,
                "checks": r.checks,
            })
        print(json.dumps(payload, ensure_ascii=False, indent=2))
        # JSON 模式只輸出純 JSON，摘要走 stderr，方便直接餵給 jq 或 CI。
        n_fail = sum(1 for r in results if r.worst == "FAIL")
        sys.stderr.write("合計 %d 個檔案：PASS %d、WARN %d、FAIL %d\n" % (
            len(results),
            sum(1 for r in results if r.worst == "PASS"),
            sum(1 for r in results if r.worst == "WARN"),
            n_fail))
        return 1 if n_fail else 0

    for r in results:
        print_result(r, args.verbose)
        print()

    n_fail = sum(1 for r in results if r.worst == "FAIL")
    n_warn = sum(1 for r in results if r.worst == "WARN")
    n_pass = sum(1 for r in results if r.worst == "PASS")
    print("=" * 68)
    print("合計 %d 個檔案：PASS %d、WARN %d、FAIL %d"
          % (len(results), n_pass, n_warn, n_fail))
    if n_fail:
        print("FAIL 的檔案不可進遊戲，須重生成或重後處理。")
    elif n_warn:
        print("全部可進遊戲，WARN 項建議人工看一眼。")
    else:
        print("全部通過。")
    return 1 if n_fail else 0


if __name__ == "__main__":
    raise SystemExit(main())
