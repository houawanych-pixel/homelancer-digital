import sys, numpy as np
from PIL import Image
from scipy import ndimage as nd
src, name, out, xmax = sys.argv[1], sys.argv[2], sys.argv[3], float(sys.argv[4]); GAP = int(sys.argv[5]) if len(sys.argv) > 5 else 12
a = np.asarray(Image.open(src).convert("RGB")).astype(float); H, W = a.shape[:2]
X = int(W * xmax)
# background per row (handles gradients): median of the leftmost 1% and the gap just left of X
cols = np.r_[0:max(4, W // 100)]
bgrow = np.median(a[:, cols], 1)                      # H x 3
d = np.abs(a - bgrow[:, None, :]).max(2)
fg = d > 28
TOP = float(sys.argv[7]) if len(sys.argv) > 7 else .07
fg[:, X:] = False; fg[:int(H * TOP)] = False; fg[:int(H * .07), :int(W * .16)] = False;
for box in (sys.argv[8].split(';') if len(sys.argv) > 8 and sys.argv[8] else []):
    bx0, by0, bx1, by1 = [int(v) for v in box.split(',')]; fg[by0:by1, bx0:bx1] = False
fg[int(H * .90):] = False   # bottom label plates
fg = nd.binary_opening(fg, iterations=1)
prof = fg[int(H*.1):int(H*.85)].sum(0)
on = prof > 3
runs = []; x = 0
while x < X:
    if on[x]:
        s = x
        while x < X and (on[x] or on[x:x+GAP].any()): x += 1
        runs.append((s, x))
    x += 1
SPLIT = [int(v) for v in sys.argv[6].split(',') if v] if len(sys.argv) > 6 else []
for sp in SPLIT:
    runs = sum([[(s0, sp), (sp, e0)] if s0 < sp < e0 else [(s0, e0)] for s0, e0 in runs], [])
runs = [r for r in runs if r[1] - r[0] > W * 0.03]
heights = []
for s, e in runs:
    ys = np.where(fg[:, s:e].any(1))[0]; heights.append(ys.max() - ys.min())
big = [r for r, h in zip(runs, heights) if h > H * 0.45]
print(name, "runs", [(r, h) for r, h in zip(runs, heights)], "-> mechs", len(big))
bgc = np.median(bgrow[int(H*.2):int(H*.8)], 0)
raw = a.copy()
t = int(H * max(TOP, .08)); bgrow[:t] = bgrow[t]; bgrow = nd.median_filter(bgrow, size=(41, 1))   # titles never leak into the background
for box in (sys.argv[8].split(';') if len(sys.argv) > 8 and sys.argv[8] else []):   # paint the scale pilot out
    bx0, by0, bx1, by1 = [int(v) for v in box.split(',')]
    raw[by0:by1, bx0:bx1] = bgrow[by0:by1][:, None, :]
low = np.abs(raw - bgrow[:, None, :]).max(2) > 14
low[:int(H * TOP)] = False; low[:int(H * .07), :int(W * .16)] = False; low[int(H * .90):] = False
NEAR = int(sys.argv[10]) if len(sys.argv) > 10 else 28
YR = [int(v) for v in sys.argv[9].split(',')] if len(sys.argv) > 9 and sys.argv[9] else None
for view, (s, e) in zip(["front", "side", "back"], big):
    m = fg[:, s:e]
    lab, n = nd.label(nd.binary_dilation(m, iterations=3))
    sizes = nd.sum(m, lab, range(1, n + 1))
    keep = np.isin(lab, [i + 1 for i in range(n) if sizes[i] > 0.01 * sizes.max()])
    ys, xs = np.where(keep)
    y0, y1 = (YR if YR else (max(ys.min() - 14, 0), min(ys.max() + 14, H)))
    x0, x1 = max(xs.min() + s - 14, 0), min(xs.max() + s + 14, W)
    crop = raw[y0:y1, x0:x1].copy()               # the sheet's own pixels; only far-off stray marks are cleared
    K = np.zeros((H, W), bool); K[:, s:e] = keep
    near = nd.binary_dilation(K, iterations=NEAR)[y0:y1, x0:x1]
    soft = nd.gaussian_filter(near.astype(float), 6)[..., None]
    rb = np.repeat(bgrow[y0:y1][:, None, :], x1 - x0, 1)
    crop = crop * soft + rb * (1 - soft)
    h, w = crop.shape[:2]; side = int(max(h, w) * 1.12)
    py, px = (side - h) // 2, (side - w) // 2
    rows = np.clip(np.arange(side) - py, 0, h - 1)
    canvas = np.repeat(rb[rows, :1, :], side, 1)    # each row's own sheet background, so no visible box
    canvas[py:py + h, px:px + w] = crop
    img = Image.fromarray(canvas.clip(0, 255).astype(np.uint8))
    if side < 1024: img = img.resize((1024, 1024), Image.LANCZOS)
    img.save(f"{out}/{name}_{view}.png"); print(" ", view, (w, h), img.size)
