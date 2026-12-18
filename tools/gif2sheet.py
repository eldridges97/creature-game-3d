# Animated GIF -> sprite sheet PNG (frames in a grid) + anim.json entry.
# Frames are cropped to the union box of all frames (bottom kept so the
# feet stay put) and capped so sheets stay small on the phone.
import sys, os, json
from PIL import Image, ImageSequence
src, dst = sys.argv[1], sys.argv[2]     # build/gen5ani, assets/mon
MAXF = 48
meta = {}
mp = os.path.join(dst, 'anim.json')
for side in ['front', 'back']:
    d = os.path.join(src, side)
    for fn in sorted(os.listdir(d)):
        sp = fn[:-4]
        if not os.path.isdir(os.path.join(dst, sp)): continue
        try:
            im = Image.open(os.path.join(d, fn))
            frames, durs = [], []
            for fr in ImageSequence.Iterator(im):
                frames.append(fr.convert('RGBA'))
                durs.append(fr.info.get('duration', 80) or 80)
        except Exception as e:
            print('skip', fn, e); continue
        if len(frames) < 2: continue
        step = max(1, -(-len(frames) // MAXF))
        frames = frames[::step]
        dur = sum(durs) / len(durs) * step
        box = None
        for f in frames:
            b = f.getbbox()
            if b is None: continue
            box = b if box is None else (min(box[0], b[0]), min(box[1], b[1]), max(box[2], b[2]), max(box[3], b[3]))
        if box is None: continue
        w, h = box[2] - box[0], box[3] - box[1]
        cols = min(len(frames), max(1, 2048 // w))
        rows = -(-len(frames) // cols)
        if rows * h > 2048:
            keep = cols * (2048 // h); frames = frames[:keep]; rows = -(-len(frames) // cols)
        sheet = Image.new('RGBA', (cols * w, rows * h), (0, 0, 0, 0))
        for i, f in enumerate(frames):
            sheet.paste(f.crop(box), ((i % cols) * w, (i // cols) * h))
        sheet.save(os.path.join(dst, sp, side + '_anim.png'), optimize=True)
        meta.setdefault(sp, {})[side] = [cols, rows, len(frames), round(1000.0 / dur, 2)]
json.dump(meta, open(mp, 'w'), separators=(',', ':'), sort_keys=True)
print('species', len(meta))
