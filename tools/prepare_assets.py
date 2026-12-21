# -*- coding: utf-8 -*-
"""从逆向出的 MG Live 包中提取可复用素材，生成 SwiftUI 工程的 Assets.xcassets / Fonts。"""
from PIL import Image, ImageFile
ImageFile.LOAD_TRUNCATED_IMAGES = True
import os, shutil, json

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, '..', 'mglive', 'extracted', 'Payload', 'MGProject_PD.app')
A = os.path.join(ROOT, 'MGLiveLite', 'Resources', 'Assets.xcassets')
os.makedirs(A, exist_ok=True)
json.dump({"info": {"author": "xcode", "version": 1}}, open(os.path.join(A, 'Contents.json'), 'w'), indent=2)


def colorset(name, r, g, b):
    d = os.path.join(A, name + '.colorset')
    os.makedirs(d, exist_ok=True)
    payload = {
        "colors": [{
            "idiom": "universal",
            "color": {"color-space": "srgb", "components": {
                "alpha": "1.000", "red": "0x%02X" % r, "green": "0x%02X" % g, "blue": "0x%02X" % b}}
        }],
        "info": {"author": "xcode", "version": 1}
    }
    json.dump(payload, open(os.path.join(d, 'Contents.json'), 'w'), indent=2)


def imageset(name, im):
    d = os.path.join(A, name + '.imageset')
    os.makedirs(d, exist_ok=True)
    fn = name.lower() + '.png'
    im.save(os.path.join(d, fn))
    payload = {
        "images": [
            {"filename": fn, "idiom": "universal", "scale": "1x"},
            {"idiom": "universal", "scale": "2x"},
            {"idiom": "universal", "scale": "3x"}
        ],
        "info": {"author": "xcode", "version": 1}
    }
    json.dump(payload, open(os.path.join(d, 'Contents.json'), 'w'), indent=2)
    print('img', name, im.size)


colorset('AccentColor', 0xF9, 0x42, 0x39)
colorset('LaunchBackground', 0xF9, 0x42, 0x39)

# 白色车身图
im = Image.open(os.path.join(SRC, 'Frameworks/App.framework/flutter_assets/packages/saic_flutter_power_center/assets/images/body_car.png')).convert('RGBA')
imageset('CarBody', im)

# 消息空状态
im = Image.open(os.path.join(SRC, 'Frameworks/App.framework/flutter_assets/packages/saic_flutter_vehicle_message_reminding/assets/images/message_reminding_empty_data_source.png')).convert('RGBA')
imageset('MsgEmpty', im)

# 登录页素材（原包 MGLoginModule.bundle）：红色渐变背景 + 一键登录页紫色 MG07 主视觉
im = Image.open(os.path.join(SRC, 'MGLoginModule.bundle/MGLoginModule_login_backgroundImage@3x.png')).convert('RGB')
imageset('LoginBg', im)
im = Image.open(os.path.join(SRC, 'MGLoginModule.bundle/MGLoginModule_login_ip_oneLogin@3x.png')).convert('RGBA')
imageset('LoginHero', im)

# 电池包 3D 图（绿色 10%..100%），按 alpha 包围盒裁剪
bb = (326, 349, 808, 478)
pad = 12
box = (bb[0] - pad, bb[1] - pad, bb[2] + pad, bb[3] + pad)
for lv in range(10, 101, 10):
    p = os.path.join(SRC, 'Frameworks/App.framework/flutter_assets/packages/zone_power_center/assets/images/battery/battery_green_%d.png' % lv)
    try:
        im = Image.open(p).convert('RGBA').crop(box)
        imageset('BatteryGreen%d' % lv, im)
    except Exception as e:
        print('fail', lv, e)

# 字体
fonts = {
    'MiSans-Regular.ttf': 'MGTheme.bundle/fonts/MiSans-Regular.ttf',
    'MiSans-Demibold.ttf': 'MGTheme.bundle/fonts/MiSans-Demibold.ttf',
    'MiSans-Bold.ttf': 'MGTheme.bundle/fonts/MiSans-Bold.ttf',
    'Saira-Regular.ttf': 'MGTheme.bundle/fonts/Saira-Regular.ttf',
    'Saira-Medium.ttf': 'MGTheme.bundle/fonts/Saira-Medium.ttf',
    'Saira-Bold.ttf': 'MGTheme.bundle/fonts/Saira-Bold.ttf',
}
fdst = os.path.join(ROOT, 'MGLiveLite', 'Resources', 'Fonts')
os.makedirs(fdst, exist_ok=True)
for dst, src in fonts.items():
    shutil.copy(os.path.join(SRC, src), os.path.join(fdst, dst))
print('fonts:', sorted(os.listdir(fdst)))
