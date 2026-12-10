"""플레이스토어 스크린샷(1080x1920)과 그래픽 이미지(1024x500)를 만든다.

    python3 -I tool/store_screens/compose.py <찍은 화면 폴더>     (apps/mobile 에서 실행)

찍은 화면 폴더에는 capture.js 로 찍은 h1.png~h6.png(412x892 화면, 배율 2.625)가 있어야 한다.
결과: store/screenshots/01~06.png, store/feature-graphic-1024x500.png
"""
import os, sys
from PIL import Image, ImageDraw, ImageFilter, ImageFont

src = sys.argv[1] if len(sys.argv) > 1 else '/tmp/shots'
app = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..'))
fonts = os.path.join(app, 'assets/fonts')
bold = lambda s: ImageFont.truetype(os.path.join(fonts, 'Pretendard-ExtraBold.ttf'), s)
reg = lambda s: ImageFont.truetype(os.path.join(fonts, 'Pretendard-SemiBold.ttf'), s)
INK, ACCENT, ACCENT_DEEP = '#2B2540', '#7C5CE0', '#5B3FC4'

SHOTS = [
    ('h1', '오늘 하루, 내 사주로 미리 보기', '매일 아침 점수와 다정한 풀이를 받아 보세요'),
    ('h2', '정확한 만세력으로 세운 내 사주', '절기 시각까지 계산한 여덟 글자와 오행'),
    ('h3', '재물·애정·직장·건강 한눈에', '오늘·주간·월간 운세와 행운의 색·숫자'),
    ('h4', '한 해의 흐름, 신년운세', '분야별 총평부터 달마다 풀이까지'),
    ('h5', '새해엔 토정비결', '괘로 읽는 한 해의 흐름과 달별 조언'),
    ('h6', '그 사람과 나의 궁합', '잘 맞는 점과 서로 맞춰 갈 점까지'),
]

def gradient(w, h):
    # 새벽 파스텔: 복숭아 → 분홍 → 라벤더 (왼쪽 위 → 오른쪽 아래)
    stops = [(0, (0xFF, 0xE3, 0xD6)), (0.5, (0xF4, 0xD9, 0xF5)), (1, (0xDC, 0xD6, 0xFF))]
    small = Image.new('RGB', (64, 64))
    for y in range(64):
        for x in range(64):
            t = (x + y) / 126
            for (a, ca), (b, cb) in zip(stops, stops[1:]):
                if a <= t <= b:
                    k = (t - a) / (b - a)
                    small.putpixel((x, y), tuple(round(ca[i] + (cb[i] - ca[i]) * k) for i in range(3)))
    return small.resize((w, h), Image.BICUBIC)

def center_text(d, y, text, font, fill, w):
    tw = d.textlength(text, font=font)
    d.text(((w - tw) / 2, y), text, font=font, fill=fill)

out_dir = os.path.join(app, 'store', 'screenshots'); os.makedirs(out_dir, exist_ok=True)
W, H = 1080, 1920
for i, (name, title, sub) in enumerate(SHOTS, 1):
    canvas = gradient(W, H).convert('RGBA'); d = ImageDraw.Draw(canvas)
    center_text(d, 150, title, bold(66), INK, W)
    center_text(d, 250, sub, reg(38), ACCENT_DEEP, W)
    shot = Image.open(os.path.join(src, f'{name}.png')).convert('RGBA')
    sw = 800; sh = round(shot.height * sw / shot.width); shot = shot.resize((sw, sh), Image.LANCZOS)
    x, y = (W - sw) // 2, 380
    # 휴대폰 테두리 느낌: 흰 테두리 + 그림자, 위 모서리만 둥글게(아래는 화면 밖으로)
    pad, r = 18, 56
    shadow = Image.new('RGBA', canvas.size, (0, 0, 0, 0))
    ImageDraw.Draw(shadow).rounded_rectangle((x - pad, y - pad + 14, x + sw + pad, H + 200), r + pad, fill=(91, 63, 196, 70))
    canvas.alpha_composite(shadow.filter(ImageFilter.GaussianBlur(28)))
    ImageDraw.Draw(canvas).rounded_rectangle((x - pad, y - pad, x + sw + pad, H + 200), r + pad, fill='#FFFFFF')
    mask = Image.new('L', (sw, sh), 0); ImageDraw.Draw(mask).rounded_rectangle((0, 0, sw - 1, sh + 200), r, fill=255)
    canvas.paste(shot, (x, y), mask)
    canvas.convert('RGB').save(os.path.join(out_dir, f'{i:02d}.png'), optimize=True)

# 그래픽 이미지(플레이스토어 맨 위 배너) 1024x500
fw, fh = 1024, 500
g = gradient(fw, fh).convert('RGBA'); d = ImageDraw.Draw(g)
icon = Image.open(os.path.join(app, 'assets/images/logo.png')).convert('RGBA').resize((260, 260), Image.LANCZOS)
ring = Image.new('RGBA', (290, 290), (0, 0, 0, 0)); ImageDraw.Draw(ring).ellipse((0, 0, 289, 289), fill=(255, 255, 255, 200))
g.alpha_composite(ring, (95, 105)); g.alpha_composite(icon, (110, 120))
d.text((450, 150), '갓생사주', font=bold(96), fill=INK)
d.text((454, 280), '오늘의 운세 · 사주 · 토정비결', font=reg(36), fill=ACCENT_DEEP)
d.text((454, 334), '매일 아침, 다정한 사주 한 줄', font=reg(30), fill='#8B84A3')
g.convert('RGB').save(os.path.join(app, 'store', 'feature-graphic-1024x500.png'), optimize=True)
print('완료:', out_dir)
