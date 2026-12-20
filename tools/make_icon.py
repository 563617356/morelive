# -*- coding: utf-8 -*-
"""生成 1024 App 图标：品牌红渐变 + 白色车身 + MG 字标。"""
from PIL import Image, ImageDraw, ImageFont, ImageFilter
import os, json

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, '..', 'mglive', 'extracted', 'Payload', 'MGProject_PD.app')
A = os.path.join(ROOT, 'MGLiveLite', 'Resources', 'Assets.xcassets', 'AppIcon.appiconset')
os.makedirs(A, exist_ok=True)
S = 1024

base = Image.new('RGB', (S, S))
px = base.load()
for y in range(S):
    for x in range(S):
        t = (x * 0.55 + y * 0.45) / S
        r = int(255 + (210 - 255) * t)
        g = int(94 + (30 - 94) * t)
        b = int(78 + (24 - 78) * t)
        px[x, y] = (r, g, b)

glow = Image.new('L', (S, S), 0)
gd = ImageDraw.Draw(glow)
gd.ellipse((-300, -420, 760, 420), fill=90)
glow = glow.filter(ImageFilter.GaussianBlur(120))
base = Image.composite(Image.new('RGB', (S, S), (255, 190, 180)), base, glow)
img = base.convert('RGBA')

car = Image.open(os.path.join(SRC, 'Frameworks/App.framework/flutter_assets/packages/saic_flutter_power_center/assets/images/body_car.png')).convert('RGBA')
cw = int(S * 0.86)
ch = int(car.height * cw / car.width)
car = car.resize((cw, ch), Image.LANCZOS)
cx = (S - cw) // 2
cy = int(S * 0.44)

sh = Image.new('RGBA', (S, S), (0, 0, 0, 0))
sd = ImageDraw.Draw(sh)
sd.ellipse((cx + 40, cy + ch - 70, cx + cw - 40, cy + ch + 20), fill=(90, 0, 0, 120))
sh = sh.filter(ImageFilter.GaussianBlur(26))
img = Image.alpha_composite(img, sh)
img.alpha_composite(car, (cx, cy))
img.alpha_composite(car, (cx, cy))

f = ImageFont.truetype(os.path.join(SRC, 'Antonio-Bold.ttf'), 210)
d = ImageDraw.Draw(img)
d.text((78, 58), 'MG', font=f, fill=(255, 255, 255, 255))
f2 = ImageFont.truetype(os.path.join(ROOT, 'MGLiveLite/Resources/Fonts/MiSans-Bold.ttf'), 58)
d.text((88, 300), '爱车', font=f2, fill=(255, 255, 255, 225))

img.convert('RGB').save(os.path.join(A, 'appicon-1024.png'))
json.dump({"images": [{"filename": "appicon-1024.png", "idiom": "universal", "platform": "ios", "size": "1024x1024"}], "info": {"author": "xcode", "version": 1}}, open(os.path.join(A, 'Contents.json'), 'w'), indent=2)
print('icon done')
