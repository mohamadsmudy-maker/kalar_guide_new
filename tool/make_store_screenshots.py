#!/usr/bin/env python3
"""Google Play phone screenshots (1080x1920) with a Kurdish caption.

Usage:  python3 tool/make_store_screenshots.py <dir with app screenshots>
Each input is a raw app screen (e.g. from the screenshot harness or a phone).
Needs Pillow built with libraqm (for Arabic-script shaping).
"""
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parent.parent
RABAR = str(ROOT / 'assets/fonts/Rabar.ttf')
OUT = ROOT / 'docs/play-store/screenshots'
W, H = 1080, 1920
TOP, BOTTOM = (14, 27, 69), (8, 13, 44)
GOLD = (242, 196, 140)

# (input file, title, subtitle)
SHOTS = [
    ('prayer_ku.png', 'کاتەکانی بانگ', 'کاتی نوێژ و ئاگادارکردنەوە بۆ کەلار'),
    ('places_ku.png', 'هەموو شوێنەکانی کەلار', 'دوکان، نەخۆشخانە، بانک و زیاتر'),
    ('fueltypes_ku.png', 'نرخی سووتەمەنی', 'نرخی ڕۆژانەی بەنزینخانەکان'),
    ('daily_ku.png', 'ڕۆژانە', 'دراو، سووتەمەنی، ڕووداو و کەشوهەوا'),
    ('services_ku.png', 'خزمەتگوزارییەکان', 'فەرمانگەکان، سکاڵا، ونبوو و زیاتر'),
    ('gallery_ku.png', 'گەلەری کەلار', 'ئەلبومی سروشت و فێستیڤاڵەکان'),
]


def background():
    img = Image.new('RGB', (W, H))
    d = ImageDraw.Draw(img)
    for y in range(H):
        t = y / H
        d.line([(0, y), (W, y)], fill=tuple(int(a + (b - a) * t) for a, b in zip(TOP, BOTTOM)))
    return img.convert('RGBA')


def font(size):
    return ImageFont.truetype(RABAR, size, layout_engine=ImageFont.Layout.RAQM)


def centered(d, text, y, f, fill):
    kw = {'direction': 'rtl', 'language': 'ku'}
    w = d.textlength(text, font=f, **kw)
    d.text(((W - w) / 2, y), text, font=f, fill=fill, **kw)


def make(src, title, subtitle, n):
    img = background()
    d = ImageDraw.Draw(img)
    centered(d, title, 95, font(92), (255, 255, 255))
    d.rounded_rectangle(((W - 120) / 2, 235, (W + 120) / 2, 243), radius=4, fill=GOLD)
    centered(d, subtitle, 270, font(46), GOLD)

    shot = Image.open(src).convert('RGB')
    sh = H - 420 - 70
    sw = int(shot.width * sh / shot.height)
    shot = shot.resize((sw, sh), Image.LANCZOS).convert('RGBA')
    r = 46
    mask = Image.new('L', (sw * 2, sh * 2), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, sw * 2, sh * 2), radius=r * 2, fill=255)
    shot.putalpha(mask.resize((sw, sh), Image.LANCZOS))
    x, y = (W - sw) // 2, 420

    shadow = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    ImageDraw.Draw(shadow).rounded_rectangle((x - 6, y + 4, x + sw + 6, y + sh + 14), radius=r + 6, fill=(0, 0, 0, 150))
    img.alpha_composite(shadow.filter(ImageFilter.GaussianBlur(24)))
    frame = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    ImageDraw.Draw(frame).rounded_rectangle((x - 10, y - 10, x + sw + 10, y + sh + 10), radius=r + 10, fill=(255, 255, 255, 40))
    img.alpha_composite(frame)
    img.alpha_composite(shot, (x, y))
    img.convert('RGB').save(OUT / f'{n:02d}_{Path(src).stem}.png')


def main():
    src_dir = Path(sys.argv[1] if len(sys.argv) > 1 else '/tmp/shots')
    OUT.mkdir(parents=True, exist_ok=True)
    n = 0
    for name, title, subtitle in SHOTS:
        p = src_dir / name
        if not p.exists():
            print('skip (missing):', p)
            continue
        n += 1
        make(p, title, subtitle, n)
    print(f'{n} screenshots → {OUT}')


if __name__ == '__main__':
    main()
