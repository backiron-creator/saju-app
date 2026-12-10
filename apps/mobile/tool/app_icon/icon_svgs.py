# 아이콘 SVG 3안: 1024x1024, 전체 채움(full-bleed). fg 만 따로도 뽑는다.
BG = '''<defs><linearGradient id="g" x1="0" y1="0" x2="1" y2="1">
<stop offset="0" stop-color="#FFE3D6"/><stop offset="0.5" stop-color="#F4D9F5"/><stop offset="1" stop-color="#DCD6FF"/></linearGradient>
<linearGradient id="m" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#7C5CE0"/><stop offset="1" stop-color="#5B3FC4"/></linearGradient></defs>'''
def star(cx, cy, r, fill):
    # 네 갈래 반짝이
    k = r*0.28
    return f'<path d="M{cx},{cy-r} Q{cx+k},{cy-k} {cx+r},{cy} Q{cx+k},{cy+k} {cx},{cy+r} Q{cx-k},{cy+k} {cx-r},{cy} Q{cx-k},{cy-k} {cx},{cy-r}Z" fill="{fill}"/>'
moon = ('<mask id="cm"><rect width="1024" height="1024" fill="#fff"/><circle cx="600" cy="430" r="250" fill="#000"/></mask>'
        '<circle cx="480" cy="540" r="290" fill="url(#m)" mask="url(#cm)"/>' + star(660, 440, 95, '#7C5CE0') + star(790, 250, 44, '#9B6FE8'))
A_fg = moon
B_fg = ('<text x="512" y="600" text-anchor="middle" font-family="P" font-size="300" fill="url(#m)" letter-spacing="-10">갓생</text>'
        + star(830, 250, 62, '#7C5CE0') + star(250, 760, 36, '#9B6FE8'))
C_fg = ('<rect x="232" y="232" width="560" height="560" rx="150" fill="url(#m)"/>'
        '<text x="512" y="650" text-anchor="middle" font-family="P" font-size="380" fill="#FFF4EE">갓</text>'
        + star(800, 225, 48, '#7C5CE0'))
FONT = '<style>@font-face{font-family:P;src:url(Pretendard-ExtraBold.ttf)}</style>'
def svg(fg, bg=True):
    b = '<rect width="1024" height="1024" fill="url(#g)"/>' if bg else ''
    return f'<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" viewBox="0 0 1024 1024">{FONT}{BG}{b}{fg}</svg>'
for n, fg in [('A', A_fg), ('B', B_fg), ('C', C_fg)]:
    open(f'{n}.svg', 'w').write(svg(fg))
    open(f'{n}_fg.svg', 'w').write(svg(fg, bg=False))
open('bg.svg','w').write(svg('', True))
