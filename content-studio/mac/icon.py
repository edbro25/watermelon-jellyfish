"""Draws the Watermelon Jellyfish app icon: python3 icon.py -> icon.svg"""
import math, random
random.seed(7)
o = ['''<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" viewBox="0 0 1024 1024"><defs>
<radialGradient id="bg" gradientUnits="userSpaceOnUse" cx="512" cy="430" r="560"><stop offset="0" stop-color="#4a1027"/><stop offset=".55" stop-color="#1d0710"/><stop offset="1" stop-color="#0c0306"/></radialGradient>
<linearGradient id="rind" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#6fcf4a"/><stop offset="1" stop-color="#1f9f2c"/></linearGradient>
<radialGradient id="flesh" gradientUnits="userSpaceOnUse" cx="512" cy="520" r="250"><stop offset="0" stop-color="#ff7d9b"/><stop offset="1" stop-color="#ff3363"/></radialGradient>
<clipPath id="tile"><rect x="100" y="100" width="824" height="824" rx="186"/></clipPath>
<clipPath id="bell"><path d="M222 500C222 285 350 196 512 196S802 285 802 500Z"/></clipPath></defs><g clip-path="url(#tile)">
<rect x="100" y="100" width="824" height="824" fill="url(#bg)"/>''']
for _ in range(26):
    x, y = random.randint(125, 899), random.randint(125, 899)
    o.append(f'<circle cx="{x}" cy="{y}" r="{random.choice([2,3,3,4])}" fill="#fdf1de" fill-opacity="{random.choice([.35,.6,.85])}"/>')
def arm(x0, x1, y1, sway, w, c, op=1):
    y0 = 525
    d = f'M{x0} {y0}C{x0+sway} {y0+(y1-y0)*.35:.0f} {x1-sway} {y0+(y1-y0)*.65:.0f} {x1} {y1}'
    o.append(f'<path d="{d}" fill="none" stroke="{c}" stroke-width="{w}" stroke-linecap="round" stroke-opacity="{op}"/>')
    o.append(f'<circle cx="{x1}" cy="{y1}" r="{w*.85:.0f}" fill="{c}"/>')
# back rind of the open rim, then flesh
o.append('<path d="M222 500C222 285 350 196 512 196S802 285 802 500Z" fill="url(#rind)"/>')
o.append('<g clip-path="url(#bell)">')
for k, w in [(-1.0, 30), (-.62, 40), (-.22, 40), (.22, 40), (.62, 40), (1.0, 30)]:
    x = 512 + k * 262
    o.append(f'<path d="M{512+k*30:.0f} 190C{512+k*170:.0f} 240 {x:.0f} 340 {x:.0f} 520" fill="none" stroke="#0b5a1b" stroke-width="{w}" stroke-linecap="round"/>')
o.append('<path d="M330 330C362 268 420 240 470 232" fill="none" stroke="#ffffff" stroke-opacity=".5" stroke-width="20" stroke-linecap="round"/></g>')
o.append('<ellipse cx="512" cy="500" rx="290" ry="92" fill="#1f9f2c"/><ellipse cx="512" cy="503" rx="272" ry="78" fill="#f1fbe0"/><ellipse cx="512" cy="506" rx="250" ry="65" fill="url(#flesh)"/>')
for a, b, c, d, e, f in [(300, 262, 760, -34, 13, '#9ae84f'), (724, 762, 760, 34, 13, '#9ae84f'), (368, 340, 830, 46, 17, '#fcb7ce'), (656, 684, 830, -46, 17, '#fcb7ce'),
                         (436, 430, 790, -50, 22, '#ff3363'), (588, 594, 790, 50, 22, '#ff3363'), (512, 512, 855, 60, 24, '#ff7d9b')]:
    arm(a, b, c, d, e, f)
for x, y in [(330, 498), (402, 482), (474, 474), (550, 474), (622, 482), (694, 498)]:
    o.append(f'<ellipse cx="{x}" cy="{y}" rx="9" ry="14" fill="#2a0912"/>')
o.append('</g></svg>')
open('icon.svg', 'w').write('\n'.join(o))
