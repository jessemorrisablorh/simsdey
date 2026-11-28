#!/usr/bin/env python3
"""
Simsdey App Icon Generator
Generates high-resolution master icons and scales all platform assets:
- Android mipmaps (MDPI, HDPI, XHDPI, XXHDPI, XXXHDPI)
- iOS AppIcon set (iPhone, iPad, App Store)
- macOS AppIcon set (16px to 1024px)
- Web favicons and PWA icons
"""

import os
from PIL import Image, ImageDraw

PROJECT_ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SOURCE_PATH = "/Users/macjez/.gemini/antigravity/brain/f29edf0d-4729-4ff2-9328-91fcec7b4799/simsdey_app_icon_reduced_1795596695596.jpg"

def generate_icons():
    print(f"Loading source icon: {SOURCE_PATH}")
    src = Image.open(SOURCE_PATH).convert("RGBA")
    w, h = src.size

    # Ensure assets/icons directory exists
    icons_dir = os.path.join(PROJECT_ROOT, "assets", "icons")
    os.makedirs(icons_dir, exist_ok=True)

    # 1. Master Solid Icon (1024x1024, no alpha, for iOS & Store)
    master_solid = Image.new("RGB", (w, h), (10, 14, 25))
    master_solid.paste(src, mask=src.split()[3])
    solid_path = os.path.join(icons_dir, "icon_solid_1024.png")
    master_solid.save(solid_path, "PNG")
    print(f"Saved master solid: {solid_path}")

    # 2. Master Rounded Icon (1024x1024 with antialiased squircle corners)
    scale = 4
    mask_hi = Image.new("L", (w * scale, h * scale), 0)
    draw = ImageDraw.Draw(mask_hi)
    corner_radius = int(220 * scale)
    draw.rounded_rectangle([0, 0, w * scale - 1, h * scale - 1], radius=corner_radius, fill=255)
    mask = mask_hi.resize((w, h), Image.Resampling.LANCZOS)

    master_rounded = src.copy()
    master_rounded.putalpha(mask)
    rounded_path = os.path.join(icons_dir, "icon_rounded_1024.png")
    master_rounded.save(rounded_path, "PNG")
    print(f"Saved master rounded: {rounded_path}")

    # Helper function to resize and save
    def save_resized(img, target_path, width, height=None):
        height = height or width
        target_dir = os.path.dirname(target_path)
        os.makedirs(target_dir, exist_ok=True)
        resized = img.resize((width, height), Image.Resampling.LANCZOS)
        resized.save(target_path, "PNG", optimize=True)
        print(f"Saved: {target_path} ({width}x{height})")

    # 3. Android Mipmap Icons
    print("\n--- Generating Android Icons ---")
    android_sizes = {
        "mipmap-mdpi": 48,
        "mipmap-hdpi": 72,
        "mipmap-xhdpi": 96,
        "mipmap-xxhdpi": 144,
        "mipmap-xxxhdpi": 192,
    }
    for folder, dim in android_sizes.items():
        dest = os.path.join(PROJECT_ROOT, "android", "app", "src", "main", "res", folder, "ic_launcher.png")
        save_resized(master_rounded, dest, dim)

    # 4. iOS AppIcon Set
    print("\n--- Generating iOS Icons ---")
    ios_sizes = {
        "Icon-App-1024x1024@1x.png": 1024,
        "Icon-App-20x20@1x.png": 20,
        "Icon-App-20x20@2x.png": 40,
        "Icon-App-20x20@3x.png": 60,
        "Icon-App-29x29@1x.png": 29,
        "Icon-App-29x29@2x.png": 58,
        "Icon-App-29x29@3x.png": 87,
        "Icon-App-40x40@1x.png": 40,
        "Icon-App-40x40@2x.png": 80,
        "Icon-App-40x40@3x.png": 120,
        "Icon-App-60x60@2x.png": 120,
        "Icon-App-60x60@3x.png": 180,
        "Icon-App-76x76@1x.png": 76,
        "Icon-App-76x76@2x.png": 152,
        "Icon-App-83.5x83.5@2x.png": 167,
    }
    ios_base = os.path.join(PROJECT_ROOT, "ios", "Runner", "Assets.xcassets", "AppIcon.appiconset")
    for filename, dim in ios_sizes.items():
        dest = os.path.join(ios_base, filename)
        save_resized(master_solid, dest, dim)

    # 5. macOS AppIcon Set
    print("\n--- Generating macOS Icons ---")
    macos_sizes = {
        "app_icon_16.png": 16,
        "app_icon_32.png": 32,
        "app_icon_64.png": 64,
        "app_icon_128.png": 128,
        "app_icon_256.png": 256,
        "app_icon_512.png": 512,
        "app_icon_1024.png": 1024,
    }
    macos_base = os.path.join(PROJECT_ROOT, "macos", "Runner", "Assets.xcassets", "AppIcon.appiconset")
    for filename, dim in macos_sizes.items():
        dest = os.path.join(macos_base, filename)
        save_resized(master_rounded, dest, dim)

    # 6. Web PWA and Favicon
    print("\n--- Generating Web Icons ---")
    web_targets = [
        (master_rounded, os.path.join(PROJECT_ROOT, "web", "icons", "Icon-192.png"), 192),
        (master_rounded, os.path.join(PROJECT_ROOT, "web", "icons", "Icon-512.png"), 512),
        (master_solid, os.path.join(PROJECT_ROOT, "web", "icons", "Icon-maskable-192.png"), 192),
        (master_solid, os.path.join(PROJECT_ROOT, "web", "icons", "Icon-maskable-512.png"), 512),
        (master_rounded, os.path.join(PROJECT_ROOT, "web", "favicon.png"), 64),
    ]
    for img, dest, dim in web_targets:
        save_resized(img, dest, dim)

    print("\nAll platform icons successfully generated and updated!")

if __name__ == "__main__":
    generate_icons()
