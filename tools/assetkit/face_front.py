"""face_front.py IN.glb OUT.glb : turns an upright, axis-squared prop by a multiple of 90 degrees so its screen (the
glowing cyan / green part of its texture) faces +Z. Geometry is rewritten (no node turn), bottom stays at y = 0."""
import sys, os, io, json, struct
sys.path.insert(0, "/home/claude/homelancer-digital/tools/assetkit")
import numpy as np
from PIL import Image
from rsg import read_simple_glb
src, dst = sys.argv[1], sys.argv[2]
d = open(src, "rb").read(); n = struct.unpack("<I", d[12:16])[0]; js = json.loads(d[20:20 + n]); b = d[20 + n + 8:]
P, N, U, I = read_simple_glb(src)
bv = js["bufferViews"][js["images"][0]["bufferView"]]
im = np.asarray(Image.open(io.BytesIO(b[bv.get("byteOffset", 0):bv.get("byteOffset", 0) + bv["byteLength"]])).convert("RGB")).astype(np.float32)
H, W = im.shape[:2]
uvc = U[I].mean(1); px = np.clip((uvc[:, 0] % 1.0) * W, 0, W - 1).astype(int); py = np.clip((uvc[:, 1] % 1.0) * H, 0, H - 1).astype(int)
c = im[py, px]; mx = c.max(1); mn = c.min(1)
glow = (mx > 150) & ((mx - mn) > 70) & (c[:, 0] < c[:, 1])          # bright, saturated, green/cyan-ish (not the orange lights)
# square it first: the turn about Y (0..90) whose footprint box is smallest
from scipy.spatial import ConvexHull
hp = P[:, [0, 2]].astype(np.float64); hp = hp[ConvexHull(hp).vertices]
best = (1e18, 0.0)
for deg in np.arange(0.0, 90.0, 0.25):
    t = np.radians(deg); q = hp @ np.array([[np.cos(t), -np.sin(t)], [np.sin(t), np.cos(t)]])
    ar = np.ptp(q[:, 0]) * np.ptp(q[:, 1])
    if ar < best[0]: best = (ar, deg)
t = np.radians(best[1]); Rs = np.array([[np.cos(t), 0, np.sin(t)], [0, 1, 0], [-np.sin(t), 0, np.cos(t)]])
P = (P.astype(np.float64) @ Rs.T).astype(np.float32); N = (N.astype(np.float64) @ Rs.T).astype(np.float32)
tri = P[I]; fn = np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0]); area = np.linalg.norm(fn, axis=1)
v = (fn[glow]).sum(0); v[1] = 0.0
axes = {"+z": 0, "+x": -90, "-z": 180, "-x": 90}      # yaw (deg, about +Y) that brings that side to +Z
k = max(axes, key=lambda a: v[2] * (a == "+z") - v[2] * (a == "-z") + v[0] * (a == "+x") - v[0] * (a == "-x"))
a = np.radians(axes[k]); R = np.array([[np.cos(a), 0, np.sin(a)], [0, 1, 0], [-np.sin(a), 0, np.cos(a)]])
P2 = (P.astype(np.float64) @ R.T); N2 = (N.astype(np.float64) @ R.T)
P2[:, 0] -= (P2[:, 0].min() + P2[:, 0].max()) / 2; P2[:, 2] -= (P2[:, 2].min() + P2[:, 2].max()) / 2; P2[:, 1] -= P2[:, 1].min()
from glbio import write_glb
imgs = []
for imj in js["images"]:
    v2 = js["bufferViews"][imj["bufferView"]]; imgs.append((b[v2.get("byteOffset", 0):v2.get("byteOffset", 0) + v2["byteLength"]], imj["mimeType"]))
write_glb(dst, [{"pos": P2.astype(np.float32), "nrm": N2.astype(np.float32), "uv": U, "idx": I, "mat": 0}], js["materials"], imgs, os.path.basename(dst)[:-4])
print(os.path.basename(dst), "squared %.1f" % best[1], "screen faced", k, "glow share %.3f" % (area[glow].sum() / area.sum()), "size", np.round(P2.max(0) - P2.min(0), 3))
