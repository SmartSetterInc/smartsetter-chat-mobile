#!/usr/bin/env python3
"""Builds every SmartSetter Chat icon and splash image the phone apps need from smartsetter/logo512.png.

Run from the repo root:  python3 smartsetter/make-assets.py   (needs Pillow and numpy)
It overwrites the Mattermost images in ios/ and android/ (and assets/override for the
JS bundle). Re-run it after merging an upstream release.
"""
import json
import os

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, 'smartsetter')
LOGO = Image.open(os.path.join(SRC, 'logo512.png')).convert('RGBA')
AUBERGINE = (20, 19, 46)  # navy #14132e (Dec 2026 brand; name kept), splash background

IOS = os.path.join(ROOT, 'ios', 'Mattermost', 'Images.xcassets')
RES = os.path.join(ROOT, 'android', 'app', 'src', 'main', 'res')
DENSITIES = {'mdpi': 1, 'hdpi': 1.5, 'xhdpi': 2, 'xxhdpi': 3, 'xxxhdpi': 4}


def big_logo(size=1024):
    return LOGO.resize((size, size), Image.LANCZOS)


def glyph_mask(img):
    """Alpha mask of the white 'tt' people mark (bright, low saturation pixels)."""
    r, g, b, _ = img.split()
    low = ImageChops.darker(ImageChops.darker(r, g), b)
    return low.point(lambda v: max(0, min(255, int((v - 170) * 255 / 85))))


def background_only(size=1024):
    """The logo's gradient with the glyph painted out (diffusion fill), for the adaptive icon."""
    img = big_logo(size).convert('RGB')
    mask = glyph_mask(big_logo(size)).filter(ImageFilter.MaxFilter(9))
    a = np.asarray(img, dtype=np.float32)
    m = np.asarray(mask, dtype=np.float32) > 10
    small = 128
    a_s = np.asarray(img.resize((small, small), Image.BILINEAR), dtype=np.float32)
    m_s = np.asarray(mask.resize((small, small), Image.BILINEAR)) > 5
    known = ~m_s
    fill = a_s.copy()
    fill[m_s] = a_s[known].mean(axis=0)
    for _ in range(1500):
        p = np.pad(fill, ((1, 1), (1, 1), (0, 0)), mode='edge')
        avg = (p[:-2, 1:-1] + p[2:, 1:-1] + p[1:-1, :-2] + p[1:-1, 2:]) / 4
        fill = np.where(m_s[..., None], avg, a_s)
    up = np.asarray(Image.fromarray(fill.clip(0, 255).astype(np.uint8)).resize((size, size), Image.BICUBIC), dtype=np.float32)
    soft = np.asarray(mask.filter(ImageFilter.GaussianBlur(6)), dtype=np.float32)[..., None] / 255
    soft = np.maximum(soft, m[..., None].astype(np.float32))
    out = a * (1 - soft) + up * soft
    return Image.fromarray(out.clip(0, 255).astype(np.uint8)).convert('RGBA')


def white_glyph(size, inner_ratio):
    """White glyph centred on a transparent square; its box is inner_ratio of the side."""
    m = glyph_mask(big_logo(1024))
    m = m.crop(m.getbbox())
    w, h = m.size
    inner = int(size * inner_ratio)
    scale = inner / max(w, h)
    m = m.resize((max(1, int(w * scale)), max(1, int(h * scale))), Image.LANCZOS)
    canvas = Image.new('RGBA', (size, size), (0, 0, 0, 0))
    fill = Image.new('RGBA', m.size, (255, 255, 255, 255))
    fill.putalpha(m)
    canvas.alpha_composite(fill, ((size - m.size[0]) // 2, (size - m.size[1]) // 2))
    return canvas


def rounded(size, radius_ratio=0.2237):
    logo = big_logo(1024)
    mask = Image.new('L', (4096, 4096), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, 4095, 4095), radius=int(4096 * radius_ratio), fill=255)
    logo.putalpha(mask.resize((1024, 1024), Image.LANCZOS))
    return logo.resize((size, size), Image.LANCZOS)


def circle(size):
    logo = big_logo(1024)
    mask = Image.new('L', (4096, 4096), 0)
    ImageDraw.Draw(mask).ellipse((0, 0, 4095, 4095), fill=255)
    logo.putalpha(mask.resize((1024, 1024), Image.LANCZOS))
    return logo.resize((size, size), Image.LANCZOS)


def save(img, path, opaque=False):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    if opaque:
        img = img.convert('RGB')
    img.save(path, optimize=True)


def ios_icons():
    folder = os.path.join(IOS, 'AppIcon.appiconset')
    contents = json.load(open(os.path.join(folder, 'Contents.json')))
    src = big_logo(1024).convert('RGB')  # App Store icons must be opaque; iOS rounds them itself
    for item in contents['images']:
        name = item.get('filename')
        if not name:
            continue
        pt = float(item['size'].split('x')[0])
        scale = int(item['scale'].rstrip('x'))
        px = int(round(pt * scale))
        save(src.resize((px, px), Image.LANCZOS), os.path.join(folder, name), opaque=True)


def ios_splash():
    bg = Image.new('RGB', (896, 896), AUBERGINE)
    folder = os.path.join(IOS, 'SplashBackground.imageset')
    for suffix, k in (('', 1), ('@2x', 2), ('@3x', 3)):
        for dark in ('', 'Dark'):
            save(bg.resize((896 * k, 896 * k)), os.path.join(folder, f'SplashBackground{dark}{suffix}.png'), opaque=True)
    folder = os.path.join(IOS, 'SplashIcon.imageset')
    for suffix, k in (('', 1), ('@2x', 2), ('@3x', 3)):
        icon = Image.new('RGBA', (300 * k, 300 * k), (0, 0, 0, 0))
        logo = rounded(int(150 * k))
        icon.alpha_composite(logo, ((icon.size[0] - logo.size[0]) // 2, (icon.size[1] - logo.size[1]) // 2))
        for dark in ('', '_Dark'):
            save(icon, os.path.join(folder, f'SplashIcon{dark}{suffix}.png'))
    # Launch screen background colour (light and dark) = navy #14132e
    cs = os.path.join(IOS, 'SplashBackgroundColor.colorset', 'Contents.json')
    data = json.load(open(cs))
    for c in data['colors']:
        c['color']['components'] = {'alpha': '1.000', 'red': '0x61', 'green': '0x1F', 'blue': '0x69'}
    json.dump(data, open(cs, 'w'), indent=2)


def android_icons():
    bg = background_only(1024)
    for d, k in DENSITIES.items():
        folder = os.path.join(RES, f'mipmap-{d}')
        legacy = int(48 * k)
        save(rounded(legacy, 0.18), os.path.join(folder, 'ic_launcher.png'))
        save(circle(legacy), os.path.join(folder, 'ic_launcher_round.png'))
        adaptive = int(108 * k)
        save(bg.resize((adaptive, adaptive), Image.LANCZOS), os.path.join(folder, 'ic_launcher_background.png'))
        # glyph inside the 66dp safe zone (about 58% of the 108dp canvas, leaving room for the mask)
        save(white_glyph(adaptive, 0.44), os.path.join(folder, 'ic_launcher_foreground.png'))
        # status bar notification icon: white glyph, transparent, 24dp (file is 22dp + padding upstream)
        save(white_glyph(int(22 * k), 0.92), os.path.join(folder, 'ic_notification.png'))


def android_splash():
    for d, k in DENSITIES.items():
        for night in ('', 'night-'):
            folder = os.path.join(RES, f'drawable-{night}{d}')
            if not os.path.isdir(folder):
                continue
            size = int(120 * k)
            icon = Image.new('RGBA', (size, size), (0, 0, 0, 0))
            logo = rounded(int(80 * k))
            icon.alpha_composite(logo, ((size - logo.size[0]) // 2, (size - logo.size[1]) // 2))
            save(icon, os.path.join(folder, 'splash.png'))
            bgpath = os.path.join(folder, 'splash_background.png')
            if os.path.exists(bgpath):
                w, h = Image.open(bgpath).size
                save(Image.new('RGB', (w, h), AUBERGINE), bgpath, opaque=True)
    for values in ('values', 'values-night'):
        path = os.path.join(RES, values, 'colors.xml')
        text = open(path).read()
        import re
        text = re.sub(r'<color name="splashscreen_bg">#[0-9A-Fa-f]+</color>', '<color name="splashscreen_bg">#14132E</color>', text)
        open(path, 'w').write(text)


def js_images():
    """Images bundled in the JS app (assets/override wins over assets/base)."""
    folder = os.path.join(ROOT, 'assets', 'override', 'images')
    save(rounded(667, 0.2237), os.path.join(folder, 'logo.png'))
    save(rounded(152, 0.2237), os.path.join(folder, 'icon.png'))  # in-app notification banner icon


if __name__ == '__main__':
    ios_icons()
    ios_splash()
    android_icons()
    android_splash()
    js_images()
    print('SmartSetter Chat icons and splash images written')
