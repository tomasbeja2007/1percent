"""Turn award renders with a baked checkerboard into true-transparent PNGs.

The supplied JPG renders have a light two-tone checkerboard painted into the
image instead of an alpha channel. The checker is hand-drawn-irregular, so it
is detected by texture rather than by fitting a grid:

1. Background seeds: light, neutral pixels whose neighbourhood contains both
   checker tones and nothing dark. Background grows a short distance from the
   seeds through light, neutral pixels, then the object silhouette is closed so
   thin rim highlights are not mistaken for background.
2. Edge band: a few pixels next to the background, matted against the nearest
   background value (dark object edges).
3. Glass openings: large enclosed light regions still showing checker texture
   (the arch window). They become evenly translucent smoked glass.
4. Halo: light, warm glow around the object becomes partly transparent warm
   light instead of an opaque peach smear.

Usage: python3 Tools/cutout_awards.py <in_dir> <out_dir>
Writes <name>.png 1024 px masters plus 180/360/540 px catalog renditions.
"""
import sys, os, glob
import numpy as np
from PIL import Image
from scipy import ndimage

LUMA = np.array([0.299, 0.587, 0.114])


def disk(r):
    y, x = np.ogrid[-r:r + 1, -r:r + 1]
    return x * x + y * y <= r * r


def cutout(rgb):
    p = rgb.astype(np.float64)
    lum = p @ LUMA
    chroma = p.max(axis=2) - p.min(axis=2)
    h, w = lum.shape
    s = w / 1408.0  # scale constants to source size

    neutral = chroma < 24
    light = lum > 200
    win = int(round(25 * s)) | 1
    lmax = ndimage.maximum_filter(lum, size=win)
    lmin = ndimage.minimum_filter(lum, size=win)
    seeds = neutral & light & (lmax > 242) & (lmin > 198)

    cand = neutral & (lum > 196)
    labels, _ = ndimage.label(cand)
    seeded = np.unique(labels[seeds])
    grown = np.isin(labels, seeded[seeded > 0])
    seed_dist = ndimage.distance_transform_edt(~seeds)
    bg = grown & (seed_dist <= 13 * s)
    bg = ndimage.binary_opening(bg, structure=disk(1))

    # Close the silhouette so thin rim highlights stay part of the object.
    sil = ndimage.binary_closing(~bg, structure=disk(int(round(8 * s))), border_value=0)
    sil = ndimage.binary_fill_holes(sil) & ~(bg & ~ndimage.binary_closing(~bg, structure=disk(int(round(8 * s)))))
    bg = ~ndimage.binary_closing(~bg, structure=disk(int(round(8 * s))))
    # Enclosed pure-checker regions (open centre of the ring) are background too.
    enclosed = grown & seeds
    if enclosed.any():
        el, n = ndimage.label(grown)
        keep = np.unique(el[seeds])
        bg |= np.isin(el, keep[keep > 0]) & (seed_dist <= 13 * s)
        bg = ndimage.binary_opening(bg, structure=disk(1))

    alpha = np.where(bg, 0.0, 1.0)
    bgc = np.zeros_like(p)

    # Edge band: matte against the nearest background value.
    dist, (iy, ix) = ndimage.distance_transform_edt(~bg, return_indices=True)
    band = (~bg) & (dist <= 2.5 * s)
    near = p[iy, ix]
    b_l = lum[iy, ix]
    f_l = 33.0
    a_band = np.clip((b_l - lum) / np.maximum(b_l - f_l, 1), 0, 1)
    a_band = np.maximum(a_band, np.clip((chroma - 40) / 50, 0, 1))
    alpha = np.where(band, a_band, alpha)
    bgc = np.where(band[..., None], near, bgc)

    # Glass openings: big enclosed regions that still show checker-scale texture.
    texture = (lmax - lmin)
    highpass = np.abs(lum - ndimage.gaussian_filter(lum, 6 * s))
    win_cand = (~bg) & ~band & (lum > 125) & (chroma < 110) & (texture > 14)
    wl, n = ndimage.label(win_cand)
    windows = np.zeros_like(bg)
    if n:
        idx = np.arange(1, n + 1)
        areas = ndimage.sum(np.ones_like(lum), wl, index=idx)
        hp = ndimage.median(highpass, wl, index=idx)
        keep = idx[(areas >= 40000 * s * s) & (np.asarray(hp) >= 6)]
        windows = np.isin(wl, keep)
        windows = ndimage.binary_closing(windows, structure=disk(int(round(12 * s))))
        windows = ndimage.binary_fill_holes(windows)
        windows &= ~bg & ~band
        # The sun and copper inside the opening stay solid.
        solid = windows & (chroma > 110) & (lum < 235)
        sl, sn = ndimage.label(solid)
        if sn:
            sizes = ndimage.sum(np.ones_like(lum), sl, index=np.arange(1, sn + 1))
            solid = sl == (int(np.argmax(sizes)) + 1)
            solid = ndimage.binary_opening(ndimage.binary_fill_holes(solid), structure=disk(int(round(7 * s))))
        windows &= ~solid
        windows = ndimage.binary_opening(windows, structure=disk(2))
    if windows.any():
        sigma = 14 * s
        wf = windows.astype(float)
        norm = np.maximum(ndimage.gaussian_filter(wf, sigma), 1e-6)
        smooth = np.dstack([ndimage.gaussian_filter(p[..., c] * wf, sigma) / norm for c in range(3)])
        level = 238.0
        a_win = np.clip((level - smooth @ LUMA) / (level - 30.0), 0, 1) * 0.85 + 0.15
        f_win = np.clip((smooth - (1 - a_win[..., None]) * level) / a_win[..., None], 0, 255)
        weight = np.clip(ndimage.gaussian_filter(wf, 1.5 * s), 0, 1)
        weight = np.where(windows, np.maximum(weight, 0.5), weight)
        alpha = alpha * (1 - weight) + a_win * weight
        p = p * (1 - weight[..., None]) + f_win * weight[..., None]
        windows = weight > 0.01

    # Warm halo outside the body: colour-to-alpha against white.
    body_dist = ndimage.distance_transform_edt(~bg)
    halo = (~windows) & (lum > 185) & (chroma >= 10) & (chroma < 95) & (body_dist < 70 * s) & ~band
    halo &= ndimage.binary_dilation(bg, iterations=int(round(40 * s)))
    if halo.any():
        a_halo = np.clip(((255.0 - p).max(axis=2)) / 255.0 * 1.25, 0, 1)
        alpha = np.where(halo, np.minimum(alpha, a_halo), alpha)
        bgc = np.where(halo[..., None], 255.0, bgc)

    soft = (alpha > 0) & (alpha < 0.999) & ~windows
    a3 = alpha[..., None]
    f = (p - (1 - a3) * bgc) / np.maximum(a3, 1e-3)
    color = np.where(soft[..., None], np.clip(f, 0, 255), p)
    color = np.where(bg[..., None], 0, color)

    rgba = np.dstack([color, alpha * 255]).round().clip(0, 255).astype(np.uint8)
    return Image.fromarray(rgba, "RGBA")


def resize(img, side):
    return img.convert("RGBa").resize((side, side), Image.LANCZOS).convert("RGBA")


def main(src, dst):
    os.makedirs(dst, exist_ok=True)
    for path in sorted(glob.glob(os.path.join(src, "award-*.jpg"))):
        name = os.path.splitext(os.path.basename(path))[0]
        img = cutout(np.asarray(Image.open(path).convert("RGB")))
        resize(img, 1024).save(os.path.join(dst, f"{name}.png"), optimize=True)
        for scale, side in ((1, 180), (2, 360), (3, 540)):
            suffix = "" if scale == 1 else f"@{scale}x"
            resize(img, side).save(os.path.join(dst, f"{name}{suffix}-catalog.png"), optimize=True)
        print("ok", name)


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
