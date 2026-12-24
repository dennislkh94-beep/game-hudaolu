#!/usr/bin/env python3
"""Rematte Qingyan portraits: conservative paper key + fringe color bleed."""

from __future__ import annotations

import argparse
import sys
from collections import deque
from pathlib import Path

from PIL import Image, ImageFilter

ROOT = Path(__file__).resolve().parents[1]
TEMP = ROOT / "temp"

## 連通塊面積門檻（像素）。低於此值視為去背雜點丟棄；等於或高於此值一律保留。
## 水墨的白色墨濺與飛白碎片常落在數千像素級，門檻設太高會把它們當雜點清掉。
MIN_COMPONENT_PX = 500


def color_dist(a: tuple[int, ...], b: tuple[int, ...]) -> float:
    return ((a[0] - b[0]) ** 2 + (a[1] - b[1]) ** 2 + (a[2] - b[2]) ** 2) ** 0.5


def median_border(rgb: Image.Image) -> tuple[int, int, int]:
    w, h = rgb.size
    samples = [rgb.getpixel((x, 0)) for x in range(w)]
    samples += [rgb.getpixel((x, h - 1)) for x in range(w)]
    samples += [rgb.getpixel((0, y)) for y in range(h)]
    samples += [rgb.getpixel((w - 1, y)) for y in range(h)]
    samples.sort()
    return samples[len(samples) // 2]


def find_components(im: Image.Image, alpha_min: int = 16) -> list[list[tuple[int, int]]]:
    """4 連通掃描，回傳每個連通塊的像素座標清單（面積由 len() 得出）。"""
    alpha = im.getchannel("A")
    w, h = im.size
    pix = alpha.load()
    seen = [[False] * w for _ in range(h)]
    comps: list[list[tuple[int, int]]] = []
    for y in range(h):
        for x in range(w):
            if seen[y][x] or pix[x, y] < alpha_min:
                continue
            q: deque[tuple[int, int]] = deque([(x, y)])
            seen[y][x] = True
            comp = [(x, y)]
            while q:
                cx, cy = q.popleft()
                for nx, ny in ((cx - 1, cy), (cx + 1, cy), (cx, cy - 1), (cx, cy + 1)):
                    if 0 <= nx < w and 0 <= ny < h and not seen[ny][nx] and pix[nx, ny] >= alpha_min:
                        seen[ny][nx] = True
                        q.append((nx, ny))
                        comp.append((nx, ny))
            comps.append(comp)
    return comps


def bbox_of(comp: list[tuple[int, int]]) -> tuple[int, int, int, int]:
    xs = [p[0] for p in comp]
    ys = [p[1] for p in comp]
    return min(xs), min(ys), max(xs), max(ys)


def keep_largest(
    im: Image.Image,
    min_px: int = MIN_COMPONENT_PX,
    label: str = "",
    verbose: bool = True,
) -> Image.Image:
    """丟棄面積 < min_px 的連通塊，保留其餘全部。

    舊版只保留最大的一塊，會把角色兩側的白色墨濺（數千像素級）一起清掉，
    而且不印任何訊息——是靜默資料丟失。現在改為面積門檻，並把保留／丟棄
    的數量、面積、占比與每個被丟棄塊的 bbox 全部印出來，讓失敗可見。

    參數：
        im       : RGBA 影像（讀 alpha 通道判斷前景）
        min_px   : 面積門檻，< 此值丟棄
        label    : 輸出時標示用的名稱（例如檔名）
        verbose  : 是否印統計
    """
    comps = find_components(im)
    if not comps:
        if verbose:
            print(f"  [keep] {label}: 沒有前景，原樣回傳")
        return im

    total_fg = sum(len(c) for c in comps)
    kept = [c for c in comps if len(c) >= min_px]
    dropped = [c for c in comps if len(c) < min_px]

    keep_px = set()
    for comp in kept:
        keep_px.update(comp)

    out = im.copy()
    op = out.load()
    w, h = im.size
    for y in range(h):
        for x in range(w):
            if (x, y) not in keep_px:
                op[x, y] = (0, 0, 0, 0)

    if verbose:
        drop_px = sum(len(c) for c in dropped)
        pct_all = (drop_px / total_fg * 100.0) if total_fg else 0.0
        print(f"  [keep] {label or '<image>'}: 連通塊 {len(comps)} 個，"
              f"保留 {len(kept)} 塊（{total_fg - drop_px} px）、"
              f"丟棄 {len(dropped)} 塊（{drop_px} px，佔前景 {pct_all:.2f}%）")
        if dropped:
            dropped_sorted = sorted(dropped, key=len, reverse=True)
            for i, comp in enumerate(dropped_sorted, 1):
                x0, y0, x1, y1 = bbox_of(comp)
                pct = (len(comp) / total_fg * 100.0) if total_fg else 0.0
                print(f"         丟棄 #{i}: area={len(comp)} px ({pct:.3f}%) "
                      f"bbox=({x0},{y0})-({x1},{y1}) size={x1 - x0 + 1}x{y1 - y0 + 1}")
        else:
            print("         沒有丟棄任何連通塊")

    return out


def matte(
    path: Path,
    threshold: float = 36.0,
    min_component_px: int = MIN_COMPONENT_PX,
    verbose: bool = True,
) -> Image.Image:
    rgb = Image.open(path).convert("RGB")
    w, h = rgb.size
    bg = median_border(rgb)
    pix = rgb.load()
    visited = [[False] * w for _ in range(h)]
    mask = Image.new("L", (w, h), 0)
    mp = mask.load()
    q: deque[tuple[int, int]] = deque()

    def seed(x: int, y: int) -> None:
        if not visited[y][x] and color_dist(pix[x, y], bg) <= threshold:
            visited[y][x] = True
            q.append((x, y))

    for x in range(w):
        seed(x, 0)
        seed(x, h - 1)
    for y in range(h):
        seed(0, y)
        seed(w - 1, y)
    while q:
        x, y = q.popleft()
        mp[x, y] = 255
        for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
            if 0 <= nx < w and 0 <= ny < h and not visited[ny][nx]:
                if color_dist(pix[nx, ny], bg) <= threshold:
                    visited[ny][nx] = True
                    q.append((nx, ny))

    mask = mask.filter(ImageFilter.GaussianBlur(0.6))
    rgba = rgb.convert("RGBA")
    src = list(rgba.get_flattened_data())
    bg_mask = list(mask.get_flattened_data())
    out = []
    for (r, g, b, _), m in zip(src, bg_mask):
        a = 255 - m
        out.append((0, 0, 0, 0) if a <= 8 else (r, g, b, a))
    rgba.putdata(out)
    rgba = keep_largest(rgba, min_px=min_component_px, label=path.name, verbose=verbose)
    rgba = bleed_fringe(rgba, bg)
    bbox = rgba.getchannel("A").getbbox()
    if bbox is None:
        return rgba
    l, t, r, b = bbox
    return rgba.crop((max(0, l - 3), max(0, t - 3), min(w, r + 3), min(h, b + 3)))


def _lum(rgb: tuple[int, int, int]) -> float:
    return (rgb[0] + rgb[1] + rgb[2]) / 3.0


def bleed_fringe(im: Image.Image, bg: tuple[int, int, int]) -> Image.Image:
    """Keep pale robe interiors, but recolor light edge pixels so they do not halo on paper."""
    rgba = im.convert("RGBA")
    w, h = rgba.size
    pix = rgba.load()
    for _ in range(5):
        updates: list[tuple[int, int, tuple[int, int, int, int]]] = []
        for y in range(h):
            for x in range(w):
                r, g, b, a = pix[x, y]
                if a == 0:
                    continue
                best = None
                best_score = 1e9
                near_empty = False
                for nx, ny in (
                    (x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1),
                    (x - 1, y - 1), (x + 1, y - 1), (x - 1, y + 1), (x + 1, y + 1),
                ):
                    if 0 <= nx < w and 0 <= ny < h:
                        nr, ng, nb, na = pix[nx, ny]
                        if na <= 8:
                            near_empty = True
                        elif na >= max(a, 40):
                            score = _lum((nr, ng, nb)) - na * 0.02
                            if score < best_score:
                                best_score = score
                                best = (nr, ng, nb, na)
                if best is None:
                    continue
                lum = _lum((r, g, b))
                paperish = color_dist((r, g, b), bg) < 56
                lighter = lum > _lum(best[:3]) + 18
                if near_empty and a < 48 and (paperish or lum > 170):
                    updates.append((x, y, (0, 0, 0, 0)))
                elif near_empty and (paperish or lighter or lum > 168):
                    updates.append((x, y, (best[0], best[1], best[2], a)))
                elif paperish and a < 220:
                    updates.append((x, y, (best[0], best[1], best[2], a)))
        for x, y, color in updates:
            pix[x, y] = color
    return fill_transparent_rgb(rgba)


def fill_transparent_rgb(im: Image.Image) -> Image.Image:
    """Give fully transparent pixels nearby ink RGB so linear filtering does not pull paper white."""
    rgba = im.convert("RGBA")
    w, h = rgba.size
    pix = rgba.load()
    for _ in range(4):
        updates: list[tuple[int, int, tuple[int, int, int, int]]] = []
        for y in range(h):
            for x in range(w):
                r, g, b, a = pix[x, y]
                if a != 0:
                    continue
                acc = [0, 0, 0]
                n = 0
                for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
                    if 0 <= nx < w and 0 <= ny < h:
                        nr, ng, nb, na = pix[nx, ny]
                        if na > 0 or (nr + ng + nb) > 0:
                            acc[0] += nr
                            acc[1] += ng
                            acc[2] += nb
                            n += 1
                if n:
                    updates.append((x, y, (acc[0] // n, acc[1] // n, acc[2] // n, 0)))
        for x, y, color in updates:
            pix[x, y] = color
    return rgba


def main() -> int:
    ap = argparse.ArgumentParser(
        description="去背青煙立繪：保守紙底色鍵 + 邊緣補色。")
    ap.add_argument("--input", "-i", type=Path, default=None,
                    help="單一來源圖；省略時處理預設的兩張青煙來源圖")
    ap.add_argument("--output", "-o", type=Path, default=None,
                    help="輸出路徑（僅搭配 --input 使用）")
    ap.add_argument("--threshold", type=float, default=36.0,
                    help="紙底色鍵容差，預設 36")
    ap.add_argument("--min-component", type=int, default=MIN_COMPONENT_PX,
                    help=f"連通塊面積門檻，低於此值丟棄，預設 {MIN_COMPONENT_PX}")
    ap.add_argument("--quiet", "-q", action="store_true",
                    help="不印連通塊統計")
    args = ap.parse_args()

    verbose = not args.quiet

    if args.input is not None:
        if not args.input.exists():
            print(f"[X] 找不到輸入檔：{args.input}", file=sys.stderr)
            return 2
        out_path = args.output or (TEMP / (args.input.stem + "_cutout.png"))
        result = matte(args.input, threshold=args.threshold,
                       min_component_px=args.min_component, verbose=verbose)
        out_path.parent.mkdir(parents=True, exist_ok=True)
        result.save(out_path)
        print(f"wrote {out_path} {result.size}")
        return 0

    idle_src = TEMP / "Swordmaster.jpeg"
    atk_src = TEMP / "qingyan_attack_forward.jpg"
    missing = [str(p) for p in (idle_src, atk_src) if not p.exists()]
    if missing:
        print("[X] 預設來源圖不存在，請改用 --input 指定單一檔案：", file=sys.stderr)
        for m in missing:
            print(f"    {m}", file=sys.stderr)
        return 2

    idle = matte(idle_src, threshold=args.threshold,
                 min_component_px=args.min_component, verbose=verbose)
    atk = matte(atk_src, threshold=args.threshold,
                min_component_px=args.min_component, verbose=verbose)
    idle.save(TEMP / "qingyan_idle_cutout.png")
    atk.save(TEMP / "qingyan_attack_cutout.png")
    print("idle", idle.size, "atk", atk.size)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
