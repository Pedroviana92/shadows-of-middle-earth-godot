#!/usr/bin/env python3
"""
Generates radial PointLight2D cookie texture + high-craft painterly Isildur & Training Dummy sprites
with matching tangent-space normal maps (until optional regenerated art is swapped in).
"""
import os
import math
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from process_sprites import generate_normal_map

OUT_ROOT = "/Users/pedroviana/Documents/projects/shadows-of-middle-earth-godot/assets/sprites"


def make_radial_light(path: str, size: int = 256):
    y, x = np.ogrid[-1:1:complex(size), -1:1:complex(size)]
    r = np.sqrt(x * x + y * y)
    falloff = np.clip(1.0 - r, 0.0, 1.0) ** 2.1
    rgba = np.zeros((size, size, 4), dtype=np.uint8)
    val = np.clip(falloff * 255.0, 0, 255).astype(np.uint8)
    rgba[:, :, 0] = val
    rgba[:, :, 1] = val
    rgba[:, :, 2] = val
    rgba[:, :, 3] = val
    os.makedirs(os.path.dirname(path), exist_ok=True)
    Image.fromarray(rgba, mode="RGBA").save(path, "PNG")
    print("Created:", path)


def make_isildur_sprite(path: str, size: int = 256):
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    cx, cy = size // 2, int(size * 0.84)

    # Billowing royal midnight-purple cloak
    d.polygon([(cx - 40, cy - 132), (cx + 40, cy - 132), (cx + 68, cy - 14), (cx, cy + 4), (cx - 68, cy - 14)],
              fill=(44, 32, 68, 255), outline=(12, 12, 18, 255), width=5)
    # Spectral emerald rim glow along cloak hem
    d.line([(cx - 62, cy - 14), (cx, cy + 2), (cx + 62, cy - 14)], fill=(98, 242, 176, 190), width=4)

    # Armored boots & greaves
    d.rounded_rectangle([cx - 30, cy - 52, cx - 8, cy - 4], radius=7, fill=(42, 48, 64, 255), outline=(10, 10, 16, 255), width=4)
    d.rounded_rectangle([cx + 8, cy - 52, cx + 30, cy - 4], radius=7, fill=(42, 48, 64, 255), outline=(10, 10, 16, 255), width=4)

    # Numenorean steel-and-gold torso plate
    d.polygon([(cx - 38, cy - 132), (cx + 38, cy - 132), (cx + 30, cy - 50), (cx - 30, cy - 50)],
              fill=(34, 44, 62, 255), outline=(10, 10, 16, 255), width=5)
    # Gold chevron engraving
    d.line([(cx - 26, cy - 122), (cx, cy - 82), (cx + 26, cy - 122)], fill=(232, 185, 84, 255), width=6)
    d.rectangle([cx - 30, cy - 64, cx + 30, cy - 52], fill=(214, 168, 72, 255), outline=(12, 12, 18, 255), width=3)

    # Steel-gold shoulder pauldrons
    d.ellipse([cx - 54, cy - 142, cx - 18, cy - 110], fill=(56, 66, 86, 255), outline=(10, 10, 16, 255), width=4)
    d.ellipse([cx + 18, cy - 142, cx + 54, cy - 110], fill=(56, 66, 86, 255), outline=(10, 10, 16, 255), width=4)

    # Head + dark hair + tall winged Numenorean crown
    d.ellipse([cx - 24, cy - 182, cx + 24, cy - 134], fill=(222, 184, 150, 255), outline=(10, 10, 16, 255), width=4)
    d.pieslice([cx - 26, cy - 188, cx + 26, cy - 142], 180, 360, fill=(28, 24, 34, 255), outline=(10, 10, 16, 255), width=4)
    # Tall Winged Silver-Gold Crown
    d.polygon([
        (cx - 24, cy - 172), (cx - 20, cy - 216), (cx - 8, cy - 190),
        (cx, cy - 224), (cx + 8, cy - 190), (cx + 20, cy - 216), (cx + 24, cy - 172)
    ], fill=(238, 198, 96, 255), outline=(10, 10, 16, 255), width=4)

    # Colossal Greatsword Narsil held diagonally with emerald-gold gleam
    d.line([(cx + 30, cy - 92), (cx + 92, cy - 194)], fill=(10, 10, 16, 255), width=18)
    d.line([(cx + 30, cy - 92), (cx + 90, cy - 190)], fill=(242, 224, 174, 255), width=10)
    d.line([(cx + 34, cy - 96), (cx + 88, cy - 188)], fill=(120, 252, 198, 210), width=4)
    # Crossguard
    d.line([(cx + 18, cy - 106), (cx + 48, cy - 86)], fill=(232, 185, 84, 255), width=9)

    os.makedirs(os.path.dirname(path), exist_ok=True)
    img.save(path, "PNG")
    generate_normal_map(img, strength=2.6, seamless=False).save(path[:-4] + "_n.png", "PNG")
    print("Created:", path, "+ normal map")


def make_training_dummy_sprite(path: str, size: int = 256):
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    cx, cy = size // 2, int(size * 0.88)

    # Heavy timber base & central post
    d.ellipse([cx - 46, cy - 24, cx + 46, cy + 6], fill=(92, 62, 36, 255), outline=(12, 10, 10, 255), width=5)
    d.rectangle([cx - 12, cy - 160, cx + 12, cy - 10], fill=(116, 78, 44, 255), outline=(12, 10, 10, 255), width=5)

    # Cross-arms with iron spikes
    d.rectangle([cx - 74, cy - 134, cx + 74, cy - 112], fill=(126, 86, 48, 255), outline=(12, 10, 10, 255), width=5)
    d.polygon([(cx - 64, cy - 134), (cx - 56, cy - 156), (cx - 48, cy - 134)], fill=(148, 163, 184, 255), outline=(12, 10, 10, 255), width=3)
    d.polygon([(cx + 48, cy - 134), (cx + 56, cy - 156), (cx + 64, cy - 134)], fill=(148, 163, 184, 255), outline=(12, 10, 10, 255), width=3)

    # Burlap-stuffed torso with rope bindings & Mordor target paint
    d.rounded_rectangle([cx - 40, cy - 150, cx + 40, cy - 58], radius=16, fill=(182, 146, 98, 255), outline=(12, 10, 10, 255), width=5)
    # Crude crimson bullseye paint
    d.ellipse([cx - 22, cy - 122, cx + 22, cy - 78], fill=(195, 42, 34, 220), outline=(250, 204, 21, 255), width=3)
    d.ellipse([cx - 9, cy - 109, cx + 9, cy - 91], fill=(250, 204, 21, 255))
    # Rope lashings
    d.line([(cx - 38, cy - 136), (cx + 38, cy - 136)], fill=(124, 88, 52, 255), width=6)
    d.line([(cx - 36, cy - 68), (cx + 36, cy - 68)], fill=(124, 88, 52, 255), width=6)

    # Burlap head + chipped Orc iron helmet
    d.ellipse([cx - 26, cy - 196, cx + 26, cy - 146], fill=(194, 158, 108, 255), outline=(12, 10, 10, 255), width=5)
    d.pieslice([cx - 30, cy - 204, cx + 30, cy - 156], 180, 360, fill=(72, 78, 88, 255), outline=(12, 10, 10, 255), width=5)
    # Painted angry eyes
    d.rectangle([cx - 12, cy - 174, cx - 4, cy - 168], fill=(220, 38, 38, 255))
    d.rectangle([cx + 4, cy - 174, cx + 12, cy - 168], fill=(220, 38, 38, 255))

    os.makedirs(os.path.dirname(path), exist_ok=True)
    img.save(path, "PNG")
    generate_normal_map(img, strength=2.6, seamless=False).save(path[:-4] + "_n.png", "PNG")
    print("Created:", path, "+ normal map")


if __name__ == "__main__":
    make_radial_light(f"{OUT_ROOT}/vfx/light_radial.png", 256)
    make_isildur_sprite(f"{OUT_ROOT}/heroes/isildur.png", 256)
    make_training_dummy_sprite(f"{OUT_ROOT}/props/training_dummy.png", 256)
