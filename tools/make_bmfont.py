"""Render a digits-only BMFont (.fnt text + .png) from a TTF for Connect IQ.

Usage: make_bmfont.py FONT.ttf OUT_DIR NAME PIXEL_SIZE [VARIATION_NAME]

Prints the line height, the sheet size, and how far any glyph's ink reaches
past its advance on the left and right (italic tops lean out to the right).
"""
import sys
from PIL import Image, ImageDraw, ImageFont

ttf, out_dir, name, size = sys.argv[1], sys.argv[2], sys.argv[3], int(sys.argv[4])
variation = sys.argv[5].encode() if len(sys.argv) > 5 else None
chars = "0123456789.:- "
font = ImageFont.truetype(ttf, size)
if variation:
    font.set_variation_by_name(variation)
pad = 2
# Fit the line box to the digits so VCENTER centres on what is drawn.
top = min(font.getbbox(c)[1] for c in "0123456789")
bottom = max(font.getbbox(c)[3] for c in "0123456789")
line_h = bottom - top + pad * 2
ascent = line_h
glyphs = []
for ch in chars:
    l, t, r, b = font.getbbox(ch)
    adv = round(font.getlength(ch))
    w = max(1, r - l) + pad * 2
    h = max(1, b - t) + pad * 2
    glyphs.append((ch, l, t, r, w, h, adv))
sheet_w = sum(g[4] for g in glyphs) + len(glyphs)
sheet_h = max(g[5] for g in glyphs)
img = Image.new("RGBA", (sheet_w, sheet_h), (0, 0, 0, 0))
draw = ImageDraw.Draw(img)
x = 0
lines = []
for ch, l, t, r, w, h, adv in glyphs:
    draw.text((x + pad - l, pad - t), ch, font=font, fill=(255, 255, 255, 255))
    lines.append(f"char id={ord(ch)} x={x} y=0 width={w} height={h} xoffset={l - pad} yoffset={t - top} xadvance={adv} page=0 chnl=15")
    x += w + 1
img.save(f"{out_dir}/{name}.png")
with open(f"{out_dir}/{name}.fnt", "w") as f:
    f.write(f'info face="{name}" size={size} bold=1 italic=1 charset="" unicode=1 stretchH=100 smooth=1 aa=1 padding=0,0,0,0 spacing=1,1\n')
    f.write(f"common lineHeight={line_h} base={ascent} scaleW={sheet_w} scaleH={sheet_h} pages=1 packed=0\n")
    f.write(f'page id=0 file="{name}.png"\n')
    f.write(f"chars count={len(glyphs)}\n")
    f.write("\n".join(lines) + "\n")
ink = [g for g in glyphs if g[0] != " "]
left = max(0, -min(g[1] for g in ink))
right = max(0, max(g[3] - g[6] for g in ink))
print(f"{name}: size {size}, line {line_h}, sheet {sheet_w}x{sheet_h}, overhang left {left} right {right}")
