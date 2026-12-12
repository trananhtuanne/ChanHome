"""Tạo biểu tượng app + màn hình khởi động ChanHome từ assets/logo/logo_mark.png.

Chạy lại khi đổi logo:  python scripts/make_icons.py   (cần: pip install pillow)
"""
import os
from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RES = os.path.join(ROOT, 'android', 'app', 'src', 'main', 'res')
WEB = os.path.join(ROOT, 'web')
mark = Image.open(os.path.join(ROOT, 'assets', 'logo', 'logo_mark.png')).convert('RGBA')
mark = mark.crop(mark.getbbox())
WHITE = (255, 255, 255, 255)


def place(size, frac, bg=None, radius=0):
    """Logo nằm giữa ô vuông `size`, cạnh dài logo = frac * size."""
    canvas = Image.new('RGBA', (size, size), (0, 0, 0, 0))
    if bg:
        if radius:
            ImageDraw.Draw(canvas).rounded_rectangle([0, 0, size - 1, size - 1], radius=radius, fill=bg)
        else:
            canvas.paste(Image.new('RGBA', (size, size), bg))
    w, h = mark.size
    s = frac * size / max(w, h)
    m = mark.resize((max(1, round(w * s)), max(1, round(h * s))), Image.LANCZOS)
    canvas.alpha_composite(m, ((size - m.width) // 2, (size - m.height) // 2))
    return canvas


def save(img, path):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    img.save(path, optimize=True)


densities = {'mdpi': 1, 'hdpi': 1.5, 'xhdpi': 2, 'xxhdpi': 3, 'xxxhdpi': 4}
for d, k in densities.items():
    # biểu tượng thường (Android < 8): nền trắng bo góc
    n = round(48 * k)
    save(place(n, 0.66, WHITE, radius=round(n * 0.18)), os.path.join(RES, f'mipmap-{d}', 'ic_launcher.png'))
    # lớp trước của biểu tượng thích ứng (Android 8+): 108dp, logo nằm trong vùng an toàn 66dp
    n = round(108 * k)
    save(place(n, 0.50), os.path.join(RES, f'mipmap-{d}', 'ic_launcher_foreground.png'))
    # màn hình khởi động (Android < 12)
    save(place(round(160 * k), 0.75), os.path.join(RES, f'drawable-{d}', 'splash_logo.png'))

os.makedirs(os.path.join(RES, 'mipmap-anydpi-v26'), exist_ok=True)
with open(os.path.join(RES, 'mipmap-anydpi-v26', 'ic_launcher.xml'), 'w', encoding='utf-8') as f:
    f.write('''<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@color/ic_launcher_background"/>
    <foreground android:drawable="@mipmap/ic_launcher_foreground"/>
    <monochrome android:drawable="@mipmap/ic_launcher_foreground"/>
</adaptive-icon>
''')

# web
save(place(192, 0.7, WHITE, radius=36), os.path.join(WEB, 'icons', 'Icon-192.png'))
save(place(512, 0.7, WHITE, radius=96), os.path.join(WEB, 'icons', 'Icon-512.png'))
save(place(192, 0.55, WHITE), os.path.join(WEB, 'icons', 'Icon-maskable-192.png'))
save(place(512, 0.55, WHITE), os.path.join(WEB, 'icons', 'Icon-maskable-512.png'))
save(place(64, 0.8), os.path.join(WEB, 'favicon.png'))
# ảnh xem trước
save(place(512, 0.66, WHITE, radius=92), os.path.join(ROOT, 'scripts', 'app_icon_preview.png'))
print('OK')
