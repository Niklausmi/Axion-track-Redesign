#!/usr/bin/env python3
"""Regenerate every Axion Track brand asset from the single source logo.

Source : assets/branding/logo_source.png  (official logo, transparent RGBA)
Output : in-app logo, launcher icons (legacy + adaptive + monochrome),
         notification small icon, Android splash artwork, TV banner,
         iOS / macOS / web / Windows icons.

Run from the project root:   python3 tool/gen_brand_assets.py
Requires: Pillow, numpy.
"""
import os, math
from PIL import Image, ImageDraw, ImageFont, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
def P(*a): return os.path.join(ROOT, *a)
def save(img, *path):
    p = P(*path); os.makedirs(os.path.dirname(p), exist_ok=True); img.save(p); return p

NAVY = (8, 15, 31)           # #080F1F
BLUE = (53, 109, 255)
FONT_BOLD = P('assets', 'fonts', 'Inter-Bold.otf')
FONT_MED = P('assets', 'fonts', 'Inter-Medium.otf')

# ── source logo ──────────────────────────────────────────────────────────────
src = Image.open(P('assets', 'branding', 'logo_source.png')).convert('RGBA')
logo = src.crop(src.getchannel('A').point(lambda v: 255 if v > 8 else 0).getbbox())
LW, LH = logo.size                       # ~543 x 391
ASPECT = LH / LW

def fit_logo(width):
    return logo.resize((max(1, round(width)), max(1, round(width * ASPECT))), Image.LANCZOS)

def paste_center(canvas, im, cx=0.5, cy=0.5):
    x = round(canvas.width * cx - im.width / 2); y = round(canvas.height * cy - im.height / 2)
    canvas.alpha_composite(im, (x, y))

def rounded_mask(size, radius):
    s = 4
    m = Image.new('L', (size * s, size * s), 0)
    ImageDraw.Draw(m).rounded_rectangle([0, 0, size * s - 1, size * s - 1], radius=radius * s, fill=255)
    return m.resize((size, size), Image.LANCZOS)

def icon_square(size, logo_frac, bg=NAVY, rounded=0.0, opaque=True):
    c = Image.new('RGBA', (size, size), bg + (255,))
    paste_center(c, fit_logo(size * logo_frac))
    if rounded:
        c.putalpha(rounded_mask(size, int(size * rounded)))
    elif not opaque:
        pass
    return c

# ── simple vector glyph (for monochrome + notification icons) ───────────────
def glyph(size, color=(255, 255, 255)):
    """'A' with orbit ring + planet, drawn flat. Transparent background."""
    S = 4; W = size * S
    base = 1000.0
    def sc(v): return v * W / base
    img = Image.new('L', (W, W), 0); d = ImageDraw.Draw(img)
    # A polygon (apex flat top, notch)
    A = [(430, 90), (570, 90), (860, 880), (715, 880), (500, 300), (285, 880), (140, 880)]
    # orbit ring as rotated ellipse stroke
    ring = Image.new('L', (W, W), 0); rd = ImageDraw.Draw(ring)
    rd.ellipse([sc(40), sc(300), sc(960), sc(700)], outline=255, width=int(sc(52)))
    ring = ring.rotate(18, resample=Image.BICUBIC, center=(W / 2, W / 2))
    # cut ring where it passes behind the A (gap)
    gap = Image.new('L', (W, W), 0); gd = ImageDraw.Draw(gap)
    pts = [(sc(x), sc(y)) for x, y in A]
    gd.polygon(pts, fill=255)
    gd.line(pts + [pts[0]], fill=255, width=int(sc(70)), joint='curve')   # dilate for the gap
    ring = Image.composite(Image.new('L', (W, W), 0), ring, gap)
    d.polygon([(sc(x), sc(y)) for x, y in A], fill=255)
    out = Image.new('L', (W, W), 0)
    out.paste(255, mask=ring); out.paste(255, mask=img)
    d = ImageDraw.Draw(out)
    cx, cy, r = sc(835), sc(285), sc(62)
    d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=255)
    out = out.resize((size, size), Image.LANCZOS)
    res = Image.new('RGBA', (size, size), color + (0,))
    res.putalpha(out)
    return res

# ═════════════════════ 1. in-app logo + master icon ═════════════════════════
in_app = Image.new('RGBA', (1024, round(1024 * ASPECT)), (0, 0, 0, 0))
in_app.alpha_composite(fit_logo(1024), (0, 0))
save(in_app, 'assets', 'branding', 'logo.png')

master = icon_square(1024, 0.70)
save(master.convert('RGB'), 'assets', 'icon.png')

# adaptive foreground (432px = 108dp @xxxhdpi); logo width 52dp keeps the
# whole mark inside the 66dp safe circle.
def adaptive_fg(px):
    c = Image.new('RGBA', (px, px), (0, 0, 0, 0))
    paste_center(c, fit_logo(px * 52 / 108))
    return c
save(adaptive_fg(1024), 'assets', 'branding', 'icon_foreground.png')
mono_big = glyph(1024)
mono_canvas = Image.new('RGBA', (1024, 1024), (0, 0, 0, 0))
paste_center(mono_canvas, mono_big.resize((round(1024 * 52 / 108 * 1.1),) * 2, Image.LANCZOS))
save(mono_canvas, 'assets', 'branding', 'icon_monochrome.png')

# ═════════════════════ 2. Android ═══════════════════════════════════════════
RES = ('android', 'app', 'src', 'main', 'res')
DENS = {'mdpi': 1, 'hdpi': 1.5, 'xhdpi': 2, 'xxhdpi': 3, 'xxxhdpi': 4}
for d, m in DENS.items():
    # legacy launcher (API < 26): pre-masked rounded square, 48dp
    save(icon_square(round(48 * m), 0.68, rounded=0.22), *RES, f'mipmap-{d}', 'ic_launcher.png')
    # adaptive layers, 108dp
    save(adaptive_fg(round(108 * m)), *RES, f'mipmap-{d}', 'ic_launcher_foreground.png')
    mono = Image.new('RGBA', (round(108 * m),) * 2, (0, 0, 0, 0))
    paste_center(mono, glyph(round(52 * 1.1 * m)))
    save(mono, *RES, f'mipmap-{d}', 'ic_launcher_monochrome.png')
    # notification small icon: 24dp, white on transparent
    save(glyph(round(24 * m)), *RES, f'drawable-{d}', 'ic_stat_axion.png')
    # pre-Android-12 launch screen logo: 120dp wide
    lg = fit_logo(120 * m)
    save(lg, *RES, f'drawable-{d}', 'splash_logo.png')

# TV banner (320x180 @xhdpi)
def tv_banner(w, h):
    k = w / 320.0
    c = Image.new('RGBA', (w, h), NAVY + (255,))
    d = ImageDraw.Draw(c)
    lh = h * 0.58
    lg = fit_logo(lh / ASPECT)
    mx = 28 * k
    c.alpha_composite(lg, (round(mx), round((h - lg.height) / 2)))
    tx = mx + lg.width + 20 * k
    avail = w - tx - 20 * k
    f1 = ImageFont.truetype(FONT_BOLD, max(8, round(34 * k)))
    f2 = ImageFont.truetype(FONT_MED, max(6, round(13 * k)))
    # shrink until the wordmark fits (the old generator clipped here)
    size = 34 * k
    while f1.getlength('AXION') > avail and size > 6:
        size -= 1; f1 = ImageFont.truetype(FONT_BOLD, round(size))
    asc1 = f1.getbbox('AXION'); asc2 = f2.getbbox('FLEET TRACKING')
    th = (asc1[3] - asc1[1]) + 12 * k + (asc2[3] - asc2[1]) + 8 * k + 3 * k
    y = (h - th) / 2
    d.text((tx, y - asc1[1]), 'AXION', font=f1, fill=(244, 247, 252))
    y += (asc1[3] - asc1[1]) + 8 * k
    d.rectangle([tx, y, tx + 30 * k, y + 3 * k], fill=BLUE)
    y += 3 * k + 8 * k
    d.text((tx, y - asc2[1]), 'TRACK', font=f2, fill=(167, 180, 200))
    return c.convert('RGB')
for d, (w, h) in {'': (160, 90), '-hdpi': (240, 135), '-xhdpi': (320, 180),
                  '-xxhdpi': (480, 270), '-xxxhdpi': (640, 360)}.items():
    save(tv_banner(w, h), *RES, f'drawable{d}', 'tv_banner.png')

# ═════════════════════ 3. iOS ═══════════════════════════════════════════════
import json
ios_dir = P('ios', 'Runner', 'Assets.xcassets', 'AppIcon.appiconset')
contents = json.load(open(os.path.join(ios_dir, 'Contents.json')))
for im in contents['images']:
    fn = im.get('filename')
    if not fn: continue
    w = float(im['size'].split('x')[0]); sc_ = float(im['scale'].rstrip('x'))
    px = round(w * sc_)
    save(icon_square(px, 0.70).convert('RGB'), 'ios', 'Runner', 'Assets.xcassets', 'AppIcon.appiconset', fn)
lg = fit_logo(168 * 3)
for suffix, k in (('', 1), ('@2x', 2), ('@3x', 3)):
    save(fit_logo(168 * k), 'ios', 'Runner', 'Assets.xcassets', 'LaunchImage.imageset', f'LaunchImage{suffix}.png')

# ═════════════════════ 4. macOS (824px art on 1024 canvas) ═════════════════
def macos_icon(px):
    art = round(px * 824 / 1024)
    tile = icon_square(art, 0.70, rounded=0.225)
    c = Image.new('RGBA', (px, px), (0, 0, 0, 0))
    c.alpha_composite(tile, ((px - art) // 2, (px - art) // 2))
    return c
for n in (16, 32, 64, 128, 256, 512, 1024):
    save(macos_icon(n), 'macos', 'Runner', 'Assets.xcassets', 'AppIcon.appiconset', f'app_icon_{n}.png')

# ═════════════════════ 5. web ═══════════════════════════════════════════════
for n in (192, 512):
    save(icon_square(n, 0.64, rounded=0.22), 'web', 'icons', f'Icon-{n}.png')
    save(icon_square(n, 0.52), 'web', 'icons', f'Icon-maskable-{n}.png')   # full bleed, inside 80% safe zone
save(icon_square(48, 0.70, rounded=0.2), 'web', 'favicon.png')

# ═════════════════════ 6. Windows ═══════════════════════════════════════════
ico = icon_square(256, 0.70, rounded=0.2)
ico.save(P('windows', 'runner', 'resources', 'app_icon.ico'), sizes=[(16, 16), (24, 24), (32, 32), (48, 48), (64, 64), (128, 128), (256, 256)])
print('brand assets regenerated')
