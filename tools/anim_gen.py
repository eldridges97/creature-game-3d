# Gen 5-style idle animation for battle sprites that have none: the body
# breathes (stretches up from the feet) and the upper part sways, with the
# head lagging behind; whole pixels only, so it stays crisp pixel art.
# Run after gif2sheet.py; merges into assets/mon/anim.json.
import sys, os, json, math
from PIL import Image
dst = sys.argv[1] if len(sys.argv) > 1 else 'assets/mon'
N, FPS = 30, 10.0
mp = os.path.join(dst, 'anim.json')
meta = json.load(open(mp)) if os.path.exists(mp) else {}
made = 0
for sp in sorted(os.listdir(dst)):
    for side in ['front', 'back']:
        if side in meta.get(sp, {}): continue
        src = os.path.join(dst, sp, side + '.png')
        if not os.path.exists(src): continue
        im = Image.open(src).convert('RGBA')
        box = im.getbbox()
        if box is None: continue
        x0, y0, x1, y1 = box
        H = y1 - y0
        amp = (2.0 if side == 'front' else 1.5) * max(1.0, H / 70.0)
        breath = 0.035 if side == 'front' else 0.025
        pad, top = int(amp) + 2, int(H * breath) + 2
        fw, fh = (x1 - x0) + pad * 2, H + top
        seed = sum(map(ord, sp)) % 628 / 100.0
        cols = min(N, 2048 // fw)
        rows = -(-N // cols)
        sheet = Image.new('RGBA', (cols * fw, rows * fh), (0, 0, 0, 0))
        for f in range(N):
            t = 2 * math.pi * f / N
            sy = 1.0 + breath * math.sin(t)
            fr = Image.new('RGBA', (fw, fh), (0, 0, 0, 0))
            for oy in range(fh):
                up = fh - 1 - oy                       # rows above the feet
                sr = y1 - 1 - int(round(up / sy))      # source row
                if sr < y0 or sr >= y1: continue
                h = up / H
                dx = int(round(amp * h ** 1.5 * math.sin(t - h * 1.2 + seed)))
                row = im.crop((x0, sr, x1, sr + 1))
                fr.paste(row, (pad + dx, oy), row)
            sheet.paste(fr, ((f % cols) * fw, (f // cols) * fh))
        sheet.save(os.path.join(dst, sp, side + '_anim.png'), optimize=True)
        meta.setdefault(sp, {})[side] = [cols, rows, N, FPS]
        made += 1
json.dump(meta, open(mp, 'w'), separators=(',', ':'), sort_keys=True)
print('generated', made)
