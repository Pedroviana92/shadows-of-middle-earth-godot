#!/usr/bin/env python3
"""
High-Craft Painted 2D Sprite Processor & Tangent-Space Normal Map Generator
for Shadows of Middle-earth (Godot 4.7 Edition).

- Flood-fills & cleanly keys out chroma backgrounds (magenta/solid edge color) with soft anti-aliased fringe removal.
- Tightly crops character/prop sprites with clean padding and resizes to crisp game dimensions.
- Generates tangent-space Sobel normal maps (`*_n.png`) so Godot's PointLight2D illuminates every brush stroke, armor bevel, and stone flagstone!
"""

import os
import sys
from collections import deque
import numpy as np
from PIL import Image, ImageFilter


def generate_normal_map(img_rgba: Image.Image, strength: float = 2.6, seamless: bool = False) -> Image.Image:
    arr = np.asarray(img_rgba, dtype=np.float32) / 255.0
    # Perceptual luminance heightfield
    height = 0.299 * arr[:, :, 0] + 0.587 * arr[:, :, 1] + 0.114 * arr[:, :, 2]
    alpha = arr[:, :, 3]

    # Subtle smoothing to eliminate noisy micro-speckle while preserving painterly bevels
    h_img = Image.fromarray(np.clip(height * 255.0, 0, 255).astype(np.uint8))
    h_img = h_img.filter(ImageFilter.GaussianBlur(radius=0.8))
    h = np.asarray(h_img, dtype=np.float32) / 255.0

    if seamless:
        p = np.pad(h, 1, mode="wrap")
    else:
        p = np.pad(h, 1, mode="edge")

    # Sobel horizontal & vertical gradients
    gx = (
        (p[:-2, 2:] + 2.0 * p[1:-1, 2:] + p[2:, 2:])
        - (p[:-2, :-2] + 2.0 * p[1:-1, :-2] + p[2:, :-2])
    )
    gy = (
        (p[2:, :-2] + 2.0 * p[2:, 1:-1] + p[2:, 2:])
        - (p[:-2, :-2] + 2.0 * p[:-2, 1:-1] + p[:-2, 2:])
    )

    nx = -gx * strength
    ny = -gy * strength
    nz = np.ones_like(nx)
    length = np.sqrt(nx * nx + ny * ny + nz * nz) + 1e-6
    nx /= length
    ny /= length
    nz /= length

    # Keep transparent pixels flat normal (128, 128, 255)
    mask = alpha > 0.05
    r = np.where(mask, (nx * 0.5 + 0.5) * 255.0, 128.0)
    g = np.where(mask, (ny * 0.5 + 0.5) * 255.0, 128.0)
    b = np.where(mask, (nz * 0.5 + 0.5) * 255.0, 255.0)

    out = np.stack([r, g, b, arr[:, :, 3] * 255.0], axis=-1)
    return Image.fromarray(np.clip(out, 0, 255).astype(np.uint8), mode="RGBA")


def key_out_background(img: Image.Image, tolerance: float = 68.0) -> Image.Image:
    rgba = img.convert("RGBA")
    arr = np.asarray(rgba, dtype=np.float32).copy()
    h, w, _ = arr.shape

    # Sample border corners to detect exact background color (magenta or flat backdrop)
    corners = np.array([
        arr[2, 2, :3],
        arr[2, w - 3, :3],
        arr[h - 3, 2, :3],
        arr[h - 3, w - 3, :3],
    ])
    bg = np.median(corners, axis=0)

    # Distance from detected background color + magenta chromaticity bonus
    diff = np.linalg.norm(arr[:, :, :3] - bg[None, None, :], axis=-1)
    is_magenta_bg = (bg[0] > 180 and bg[2] > 180 and bg[1] < 90)
    if is_magenta_bg:
        # Extra clean magenta spill/halo detection
        mag_score = np.minimum(arr[:, :, 0], arr[:, :, 2]) - arr[:, :, 1]
        bg_candidate = (diff < tolerance) | (mag_score > 95.0)
    else:
        bg_candidate = diff < tolerance

    # Edge-connected flood fill so interior details matching bg color are preserved!
    visited = np.zeros((h, w), dtype=bool)
    q = deque()
    for x in range(w):
        if bg_candidate[0, x]:
            visited[0, x] = True
            q.append((0, x))
        if bg_candidate[h - 1, x]:
            visited[h - 1, x] = True
            q.append((h - 1, x))
    for y in range(h):
        if bg_candidate[y, 0] and not visited[y, 0]:
            visited[y, 0] = True
            q.append((y, 0))
        if bg_candidate[y, w - 1] and not visited[y, w - 1]:
            visited[y, w - 1] = True
            q.append((y, w - 1))

    while q:
        cy, cx = q.popleft()
        for ny, nx in ((cy - 1, cx), (cy + 1, cx), (cy, cx - 1), (cy, cx + 1)):
            if 0 <= ny < h and 0 <= nx < w and not visited[ny, nx] and bg_candidate[ny, nx]:
                visited[ny, nx] = True
                q.append((ny, nx))

    arr[visited, 3] = 0.0

    # Also clear isolated interior pure-magenta pockets (between legs, cloak folds, bowstrings)
    if is_magenta_bg:
        mag_score = np.minimum(arr[:, :, 0], arr[:, :, 2]) - arr[:, :, 1]
        interior_mag = (~visited) & (mag_score > 105.0)
        arr[interior_mag, 3] = 0.0
        visited = visited | interior_mag

    # Despill magenta fringe on immediate 2px boundary
    if is_magenta_bg:
        fringe = (~visited) & (diff < tolerance * 1.65) & (
            (np.minimum(arr[:, :, 0], arr[:, :, 2]) - arr[:, :, 1]) > 35.0
        )
        # Neutralize purple cast on fringe pixels & soften alpha slightly
        avg_rb = (arr[:, :, 0] + arr[:, :, 2]) * 0.5
        arr[fringe, 0] = np.minimum(arr[fringe, 0], arr[fringe, 1] + 24.0)
        arr[fringe, 2] = np.minimum(arr[fringe, 2], arr[fringe, 1] + 24.0)
        arr[fringe, 3] = np.clip(arr[fringe, 3] * 0.65, 0, 255)

    out = Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), mode="RGBA")

    # Tightly crop non-transparent content with clean square padding
    bbox = out.getbbox()
    if bbox:
        cropped = out.crop(bbox)
        cw, ch = cropped.size
        side = int(max(cw, ch) * 1.08)
        canvas = Image.new("RGBA", (side, side), (0, 0, 0, 0))
        # Bottom-align characters slightly so feet sit cleanly near bottom-center!
        ox = (side - cw) // 2
        oy = side - ch - max(4, int(side * 0.04))
        canvas.paste(cropped, (ox, max(0, oy)), cropped)
        return canvas
    return out


def process_sprite(raw_path: str, out_path: str, target_size: int = 256, is_tile: bool = False):
    img = Image.open(raw_path).convert("RGBA")
    if is_tile:
        clean = img.resize((target_size, target_size), Image.Resampling.LANCZOS)
        normal = generate_normal_map(clean, strength=3.0, seamless=True)
    else:
        keyed = key_out_background(img)
        clean = keyed.resize((target_size, target_size), Image.Resampling.LANCZOS)
        normal = generate_normal_map(clean, strength=2.4, seamless=False)

    os.makedirs(os.path.dirname(out_path), exist_ok=True)
    clean.save(out_path, "PNG")
    norm_path = out_path[:-4] + "_n.png"
    normal.save(norm_path, "PNG")
    print(f"Processed: {os.path.basename(out_path)} + {os.path.basename(norm_path)} ({target_size}x{target_size})")


if __name__ == "__main__":
    if len(sys.argv) < 4:
        print("Usage: process_sprites.py <raw_path> <out_path> <size> [tile|sprite]")
        sys.exit(1)
    process_sprite(sys.argv[1], sys.argv[2], int(sys.argv[3]), len(sys.argv) > 4 and sys.argv[4] == "tile")
