"""앱 아이콘 만들기: python3 tool/app_icon/make_icons.py A   (A·B·C 중 하나, apps/mobile 에서 실행)

1) icon_svgs.py 로 1024px SVG(전체·전경·배경)를 만들고
2) Playwright(크로미움)로 PNG 로 찍은 뒤(Pretendard 글꼴 사용)
3) 안드로이드(일반·적응형·테마 아이콘), iOS, 웹, 플레이스토어 512px 아이콘을 모두 덮어쓴다.
필요: Pillow, node + playwright(전역 설치).
"""
import json, os, shutil, subprocess, sys, tempfile
from PIL import Image, ImageDraw

choice = (sys.argv[1] if len(sys.argv) > 1 else 'A').upper()
here = os.path.dirname(os.path.abspath(__file__))
app = os.path.abspath(os.path.join(here, '..', '..'))
work = tempfile.mkdtemp()
shutil.copy(os.path.join(app, 'assets/fonts/Pretendard-ExtraBold.ttf'), work)
subprocess.run([sys.executable, '-I', os.path.join(here, 'icon_svgs.py')], cwd=work, check=True)
npm_root = subprocess.run(['npm', 'root', '-g'], capture_output=True, text=True).stdout.strip()
subprocess.run(['node', os.path.join(here, 'render.js'), choice, f'{choice}_fg', 'bg'], cwd=work, check=True,
               env={**os.environ, 'NODE_PATH': npm_root, 'ICON_DIR': work})
full = Image.open(os.path.join(work, f'{choice}.png')).convert('RGBA')
fg = Image.open(os.path.join(work, f'{choice}_fg.png')).convert('RGBA')
bg = Image.open(os.path.join(work, 'bg.png')).convert('RGBA')

def save(im, path, size, rgb=False):
    path = os.path.join(app, path)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    out = im.resize((size, size), Image.LANCZOS)
    (out.convert('RGB') if rgb else out).save(path, optimize=True)

def rounded(im, radius_ratio):
    m = Image.new('L', im.size, 0)
    ImageDraw.Draw(m).rounded_rectangle((0, 0, im.size[0] - 1, im.size[1] - 1), int(im.size[0] * radius_ratio), fill=255)
    out = Image.new('RGBA', im.size, (0, 0, 0, 0)); out.paste(im, (0, 0), m); return out

def shrink(im, ratio):
    # 적응형 아이콘은 가운데 66% 안만 늘 보이므로 전경을 줄여 가운데 둔다
    s = int(im.size[0] * ratio); small = im.resize((s, s), Image.LANCZOS)
    out = Image.new('RGBA', im.size, (0, 0, 0, 0)); off = (im.size[0] - s) // 2; out.paste(small, (off, off), small); return out

fg_safe = shrink(fg, 0.78)
mono = Image.new('RGBA', fg_safe.size, (255, 255, 255, 0)); mono.putalpha(fg_safe.getchannel('A'))
legacy = rounded(full, 0.22)
res = 'android/app/src/main/res'
for name, k in [('mdpi', 1), ('hdpi', 1.5), ('xhdpi', 2), ('xxhdpi', 3), ('xxxhdpi', 4)]:
    save(legacy, f'{res}/mipmap-{name}/ic_launcher.png', int(48 * k))
    save(fg_safe, f'{res}/mipmap-{name}/ic_launcher_foreground.png', int(108 * k))
    save(bg, f'{res}/mipmap-{name}/ic_launcher_background.png', int(108 * k), rgb=True)
    save(mono, f'{res}/mipmap-{name}/ic_launcher_monochrome.png', int(108 * k))
os.makedirs(os.path.join(app, f'{res}/mipmap-anydpi-v26'), exist_ok=True)
open(os.path.join(app, f'{res}/mipmap-anydpi-v26/ic_launcher.xml'), 'w').write(
    '<?xml version="1.0" encoding="utf-8"?>\n'
    '<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">\n'
    '    <background android:drawable="@mipmap/ic_launcher_background"/>\n'
    '    <foreground android:drawable="@mipmap/ic_launcher_foreground"/>\n'
    '    <monochrome android:drawable="@mipmap/ic_launcher_monochrome"/>\n'
    '</adaptive-icon>\n')
# iOS: 투명 없이 네모 그대로(모서리는 iOS 가 깎음)
ios = 'ios/Runner/Assets.xcassets/AppIcon.appiconset'
for img in json.load(open(os.path.join(app, ios, 'Contents.json')))['images']:
    px = round(float(img['size'].split('x')[0]) * int(img['scale'][:-1]))
    save(full, f"{ios}/{img['filename']}", px, rgb=True)
# 웹
save(legacy, 'web/icons/Icon-192.png', 192); save(legacy, 'web/icons/Icon-512.png', 512)
save(full, 'web/icons/Icon-maskable-192.png', 192, rgb=True); save(full, 'web/icons/Icon-maskable-512.png', 512, rgb=True)
save(legacy, 'web/favicon.png', 32)
# 앱 안 로고(로그인·가입 화면 위 동그라미, AppLogoHeader)
circle = Image.new('L', full.size, 0); ImageDraw.Draw(circle).ellipse((0, 0, full.size[0] - 1, full.size[1] - 1), fill=255)
logo = Image.new('RGBA', full.size, (0, 0, 0, 0)); logo.paste(full, (0, 0), circle)
save(logo, 'assets/images/logo.png', 264)
# 플레이스토어 아이콘(512x512, 32비트 PNG, 모서리는 구글이 깎음)
save(full, 'store/play-icon-512.png', 512)
print('아이콘', choice, '적용 완료')
