#!/usr/bin/env python3
"""Android native splash images that match the Flutter splash's first frame.

The Flutter splash (lib/screens/splash/splash_screen.dart) first draws the logo
at 132 logical px, centred, with a 1.5 px gold frame and 8% corner radius, on
#0E1946. These images draw the same thing, so the hand-off is invisible.

  splash.png          Android 5-11: centred bitmap, exactly the logo (132dp)
  android12splash.png Android 12+: 288dp icon canvas; the logo must fit the
                      192dp circle the system shows, which 132dp does.

Usage: python3 tool/make_native_splash.py
"""
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
RES = ROOT / 'android/app/src/main/res'
LOGO = ROOT / 'assets/images/kalar.png'
GOLD = (242, 196, 140, 255)
LOGO_DP, FRAME_DP, CANVAS12_DP = 132, 1.5, 288
DENSITIES = {'mdpi': 1, 'hdpi': 1.5, 'xhdpi': 2, 'xxhdpi': 3, 'xxxhdpi': 4}
SS = 4  # supersampling for smooth corners


def rounded_mask(size, radius):
    m = Image.new('L', (size * SS, size * SS), 0)
    ImageDraw.Draw(m).rounded_rectangle((0, 0, size * SS - 1, size * SS - 1), radius=radius * SS, fill=255)
    return m.resize((size, size), Image.LANCZOS)


def framed_logo(px):
    frame = max(1, round(FRAME_DP * px / LOGO_DP))
    radius = px * 0.08
    out = Image.new('RGBA', (px, px), (0, 0, 0, 0))
    out.paste(Image.new('RGBA', (px, px), GOLD), (0, 0), rounded_mask(px, radius))
    inner = px - 2 * frame
    logo = Image.open(LOGO).convert('RGBA').resize((inner, inner), Image.LANCZOS)
    out.paste(logo, (frame, frame), rounded_mask(inner, radius - frame))
    return out


def main():
    for name, scale in DENSITIES.items():
        logo = framed_logo(round(LOGO_DP * scale))
        canvas = Image.new('RGBA', (round(CANVAS12_DP * scale),) * 2, (0, 0, 0, 0))
        off = (canvas.width - logo.width) // 2
        canvas.paste(logo, (off, off), logo)
        for folder in (f'drawable-{name}', f'drawable-night-{name}'):
            d = RES / folder
            d.mkdir(exist_ok=True)
            logo.save(d / 'splash.png', optimize=True)
            canvas.save(d / 'android12splash.png', optimize=True)
        print(name, logo.size, canvas.size)


if __name__ == '__main__':
    main()
