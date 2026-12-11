#!/usr/bin/env python3
"""Dennō plates: turn the two source photographs into printed pages.

    python3 render.py <out_dir> [--src <dir>]

Reads   wallpaper/src/3qq8jd.jpg (main) and 8o3v8o.jpg (side); see README for
        where they come from. They are not redistributed with this project.
Writes  wall.png        main screen: night street, graded to the palette, film
                        grain, faint scanlines, crop marks and a print colour bar
        side.png        second screen: the sake barrels as a worn photocopy on
                        aged paper, with toner speckle and drum streaks
        hero.jpg        launcher strip cut from the photocopy
        grain.png       256px RGBA noise tile the widgets lay over their surfaces
        scan.png        4px scanline tile
        wall-preview.png, side-preview.png
Everything is deterministic (fixed seeds); rerun after editing tokens.json.
"""
from __future__ import annotations

import json
import subprocess
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

HERE = Path(__file__).resolve().parent
T = json.loads((HERE.parent / "design" / "tokens.json").read_text())
INK, ACC = T["ink"], T["accent"]
W, H = 2560, 1440


def rgb(h: str) -> np.ndarray:
    h = h.lstrip("#")
    return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], dtype=np.float32) / 255


def font(family: str, size: int, style: str = "") -> ImageFont.FreeTypeFont:
    q = family + (":style=" + style if style else "")
    path = subprocess.run(["fc-match", "-f", "%{file}", q], capture_output=True, text=True).stdout
    return ImageFont.truetype(path, size)


def slug(d: ImageDraw.ImageDraw, xy, parts, fill, size=15) -> None:
    """A slug line: Latin in Plex Mono, Japanese in Noto Sans CJK, alternating."""
    mono, jp = font("IBM Plex Mono", size), font("Noto Sans CJK JP", size, "Medium")
    x, y = xy
    for part in parts:
        f = jp if any(ord(c) > 0x2E80 for c in part) else mono
        d.text((x, y - (2 if f is jp else 0)), part, font=f, fill=fill)
        x += d.textlength(part, font=f)


def cover(im: Image.Image, w: int, h: int, fx=0.5, fy=0.5) -> Image.Image:
    """Scale to cover w×h, then crop around the focus point (fx, fy)."""
    s = max(w / im.width, h / im.height)
    im = im.resize((round(im.width * s), round(im.height * s)), Image.LANCZOS)
    x = round((im.width - w) * fx)
    y = round((im.height - h) * fy)
    return im.crop((x, y, x + w, y + h))


def grain(shape, rng, sigma: float, size: float = 1.0) -> np.ndarray:
    """Film grain: gaussian noise, softened so a grain is ~size px across."""
    n = rng.normal(0, 1, shape[:2]).astype(np.float32)
    if size > 1.01:
        img = Image.fromarray(((n * 40) + 128).clip(0, 255).astype(np.uint8))
        img = img.filter(ImageFilter.GaussianBlur(size * 0.5))
        n = (np.asarray(img, dtype=np.float32) - 128) / 40
        n /= max(n.std(), 1e-6)
    return n * sigma


# --------------------------------------------------------------------------- main plate
def plate_main(src: Path, out: Path) -> Image.Image:
    rng = np.random.default_rng(26)
    im = cover(Image.open(src).convert("RGB"), W, H, 0.5, 0.5)
    a = np.asarray(im, dtype=np.float32) / 255

    # grade: the photo's lifted blacks (#1D1D1D) go down to warm ink, the
    # highlights keep their neon; shadows lean a touch warm, like old stock
    lum = a @ np.array([0.2126, 0.7152, 0.0722], dtype=np.float32)
    sumi = rgb(INK["sumi"])
    shadow = np.clip(1 - lum / 0.22, 0, 1)[..., None]
    a = a * (1 - 0.55 * shadow) + sumi * (0.55 * shadow) * 0.9
    a = np.clip((a - 0.025) / 0.975, 0, 1) ** 1.06
    warm = np.array([1.02, 1.0, 0.95], dtype=np.float32)
    a = a * (warm * (1 - lum[..., None]) + lum[..., None])

    # the side fields where the panels sit fall off a little more
    xs = np.linspace(0, 1, W, dtype=np.float32)
    field = 1 - 0.28 * (np.clip((0.30 - xs) / 0.30, 0, 1) ** 1.4 + np.clip((xs - 0.74) / 0.26, 0, 1) ** 1.4)
    ys = np.linspace(-1, 1, H, dtype=np.float32)[:, None]
    vign = 1 - 0.22 * (ys ** 2)
    a *= (field[None, :] * vign)[..., None]

    # two-colour misregistration: the red plate sits 1px off
    a[..., 0] = np.roll(a[..., 0], 1, axis=1)

    # film grain (stronger in the mids, as on film), and faint scanlines
    g = grain(a.shape, rng, 0.034, 1.6)
    mids = (4 * lum * (1 - lum))[..., None] * 0.7 + 0.3
    a += g[..., None] * mids
    a[1::3, :, :] *= 0.965
    a = np.clip(a, 0, 1)
    img = Image.fromarray((a * 255).astype(np.uint8))

    # printer's furniture: crop marks, a colour control bar, a slug line
    d = ImageDraw.Draw(img)
    paper = tuple(int(c * 255) for c in rgb(INK["paper"]))
    grey = tuple(int(c * 255) for c in rgb(INK["greyLo"]))
    m, L = 34, 26
    for (cx, cy, sx, sy) in ((m, m + 40, 1, 1), (W - m, m + 40, -1, 1), (m, H - m, 1, -1), (W - m, H - m, -1, -1)):
        d.line([(cx, cy), (cx + sx * L, cy)], fill=grey, width=1)
        d.line([(cx, cy), (cx, cy + sy * L)], fill=grey, width=1)
    # registration target, bottom centre
    rx, ry = W // 2, H - m - 6
    d.ellipse([rx - 9, ry - 9, rx + 9, ry + 9], outline=grey, width=1)
    d.line([(rx - 15, ry), (rx + 15, ry)], fill=grey, width=1)
    d.line([(rx, ry - 15), (rx, ry + 15)], fill=grey, width=1)
    # colour control bar: the palette as printed patches, slightly faded
    bar = [INK["sumi"], INK["dirt"], INK["grey"], INK["paper"], ACC["red"], ACC["amber"], ACC["forest"], ACC["teal"]]
    bx, by, bw = W - m - 8 * 22 - 40, H - m - 18, 22
    for i, c in enumerate(bar):
        col = tuple(int(v * 255 * 0.86) for v in rgb(c))
        d.rectangle([bx + i * bw, by, bx + i * bw + bw - 3, by + 12], fill=col)
    slug(d, (m + 40, H - m - 20), ["DENNŌ  ", "電脳", "  ·  PLATE 01  ·  ", "夜の街角", "  ·  STREET CORNER AT NIGHT  ·  175 LPI"], grey)
    img.save(out / "wall.png", optimize=True)
    img.resize((640, 360), Image.LANCZOS).save(out / "wall-preview.png")
    return img


# --------------------------------------------------------------------------- side plate
def plate_side(src: Path, out: Path) -> Image.Image:
    rng = np.random.default_rng(98)
    im = cover(Image.open(src).convert("L"), W, H, 0.5, 0.5)
    im = im.filter(ImageFilter.UnsharpMask(radius=2.2, percent=140, threshold=2))
    a = np.asarray(im, dtype=np.float32) / 255
    # photocopy curve: crushed blacks, blown paper, a hard middle
    a = np.clip((a - 0.10) / 0.70, 0, 1)
    a = a * a * (3 - 2 * a)
    a = a ** 1.15
    # toner: speckle, drum streaks and uneven fusing
    speck = rng.random(a.shape) < 0.0016
    a[speck] *= rng.uniform(0.0, 0.5, speck.sum()).astype(np.float32)
    cols = rng.normal(0, 1, W).astype(np.float32)
    cols = np.convolve(cols, np.ones(9) / 9, mode="same")
    a -= np.clip(cols, 0, None)[None, :] * 0.05
    fuse = np.asarray(Image.fromarray((rng.random((H // 64, W // 64)) * 255).astype(np.uint8))
                      .resize((W, H), Image.BICUBIC), dtype=np.float32) / 255
    a = a * (0.94 + 0.08 * fuse)
    a += grain(a.shape, rng, 0.05, 1.3)
    a = np.clip(a, 0, 1)
    # print it on aged paper with warm ink
    ink, paper = rgb(INK["sumi"]), rgb(INK["paper"]) * 0.93
    c = ink + (paper - ink) * a[..., None]
    img = Image.fromarray((np.clip(c, 0, 1) * 255).astype(np.uint8))

    # a red stamp: 複写 (fukusha, "copy"), the mark a copy shop leaves
    d = ImageDraw.Draw(img, "RGBA")
    red = tuple(int(v * 255) for v in rgb(ACC["red"])) + (210,)
    sx, sy, s = W - 214, H - 196, 124
    d.rectangle([sx, sy, sx + s, sy + s], outline=red, width=5)
    stamp = font("Noto Serif CJK JP", 44, "Bold")
    for i, ch in enumerate("複写電脳"):
        cx, cy = sx + s * (0.27 + 0.46 * (i % 2)), sy + s * (0.27 + 0.46 * (i // 2))
        d.text((cx, cy), ch, font=stamp, fill=red, anchor="mm")
    # a paper label taped over the corner carries the plate's slug
    lx, ly = 40, H - 74
    lab = font("IBM Plex Mono", 15)
    parts = ["PLATE 02  ·  ", "明治神宮  奉献酒樽", "  ·  SAKE BARRELS, MEIJI JINGU  ·  COPY 1/1"]
    lw = sum(d.textlength(t, font=font("Noto Sans CJK JP", 15, "Medium") if any(ord(c) > 0x2E80 for c in t) else lab) for t in parts)
    paper2 = tuple(int(v * 255) for v in rgb(INK["paperHi"])) + (236,)
    d.rectangle([lx - 12, ly - 9, lx + lw + 12, ly + 27], fill=paper2)
    d.rectangle([lx - 12, ly - 9, lx + lw + 12, ly + 27], outline=(40, 37, 33, 255), width=1)
    slug(d, (lx, ly), parts, (30, 28, 25, 255))
    img = img.convert("RGB")
    img.save(out / "side.png", optimize=True)
    img.resize((640, 360), Image.LANCZOS).save(out / "side-preview.png")
    return img


def tiles(out: Path) -> None:
    rng = np.random.default_rng(7)
    n = rng.normal(0, 1, (256, 256)).astype(np.float32)
    v = np.where(n > 0, 255, 0).astype(np.uint8)
    alpha = (np.abs(n).clip(0, 2.5) / 2.5 * 255).astype(np.uint8)
    Image.fromarray(np.dstack([v, v, v, alpha]), "RGBA").save(out / "grain.png")
    s = np.zeros((4, 4, 4), np.uint8)
    s[3, :, 3] = 255
    Image.fromarray(s, "RGBA").save(out / "scan.png")


def main() -> int:
    if len(sys.argv) < 2:
        print(__doc__)
        return 2
    out = Path(sys.argv[1])
    src = Path(sys.argv[sys.argv.index("--src") + 1]) if "--src" in sys.argv else HERE / "src"
    out.mkdir(parents=True, exist_ok=True)
    main_src, side_src = src / T["wallpaper"]["main"]["src"], src / T["wallpaper"]["side"]["src"]
    for p in (main_src, side_src):
        if not p.is_file():
            print(f"missing source photo: {p} (see README: Wallpapers)", file=sys.stderr)
            return 1
    plate_main(main_src, out)
    side = plate_side(side_src, out)
    # the launcher's hero: a band across the barrels' calligraphy
    side.crop((0, 380, W, 380 + 860)).resize((1600, 538), Image.LANCZOS).save(out / "hero.jpg", quality=88)
    tiles(out)
    print(f"plates rendered into {out}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
