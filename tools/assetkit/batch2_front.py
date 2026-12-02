"""front.py DIR OUT.jpg [labels.npy] : the lineup seen from the front (x right, y up), textured points; with labels, each ship tinted + numbered."""
import sys, os, glob, numpy as np
sys.path.insert(0, '/home/claude/assetwork/kit')
from glbio import load_raw
from PIL import Image, ImageDraw
Image.MAX_IMAGE_PIXELS = None
D = sys.argv[1].rstrip('/') + '/'
pos, nrm, uv, idx = load_raw(D + 'raw/')
tex = np.asarray(Image.open(sorted(glob.glob(D + 'raw/tex0.*'))[0]).convert('RGB').resize((1024, 1024)))
W = 1600
mn, mx = pos.min(0), pos.max(0); k = (W - 20) / (mx[0] - mn[0]); H = int((mx[1] - mn[1]) * k) + 20
px = ((pos[:, 0] - mn[0]) * k + 10).astype(int); py = (H - 10 - (pos[:, 1] - mn[1]) * k).astype(int)
col = tex[np.clip((uv[:, 1] % 1) * 1023, 0, 1023).astype(int), np.clip((uv[:, 0] % 1) * 1023, 0, 1023).astype(int)].astype(float)
shade = 0.55 + 0.45 * np.clip(nrm[:, 2], 0, 1)
col = col * shade[:, None]
order = np.argsort(pos[:, 2])
img = np.zeros((H, W, 3), np.uint8) + 25
img[py[order], px[order]] = col[order].astype(np.uint8)
im = Image.fromarray(img); d = ImageDraw.Draw(im)
if len(sys.argv) > 3:
    lab = np.load(sys.argv[3]); vl = np.full(len(pos), -1); vl[idx[:, 0]] = lab
    for L in range(lab.max() + 1):
        m = vl == L
        if m.sum() == 0: continue
        x0, x1, y0, y1 = px[m].min(), px[m].max(), py[m].min(), py[m].max()
        d.rectangle([x0, y0, x1, y1], outline=(255, 220, 0), width=2); d.text((x0 + 4, y0 + 2), str(L), fill=(255, 255, 0))
im.save(sys.argv[2], quality=85)
print(W, H, 'x %.3f..%.3f y %.3f..%.3f z %.3f..%.3f' % (mn[0], mx[0], mn[1], mx[1], mn[2], mx[2]))
