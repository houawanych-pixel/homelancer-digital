"""mech_plain.py RAW_DIR OUT.glb : a decoded Tripo mech (decode.js output) -> a plain GLB standing up for the rig
(centred on x / z, feet on y = 0, 1 m tall, its three texture files kept as they are)."""
import sys, glob
sys.path.insert(0, "/home/claude/homelancer-digital/tools/assetkit")
import numpy as np
from glbio import load_raw, write_glb
R = sys.argv[1].rstrip("/") + "/"
pos, nrm, uv, idx = load_raw(R)
p = pos.astype(np.float64); n64 = nrm.astype(np.float64)
turned = False
if np.ptp(p[:, 2]) > np.ptp(p[:, 0]):   # these Tripo files face +X (arms spread along z): a quarter turn so the mech faces +Z
    p = np.stack([-p[:, 2], p[:, 1], p[:, 0]], 1); n64 = np.stack([-n64[:, 2], n64[:, 1], n64[:, 0]], 1); turned = True
nrm = n64.astype(np.float32)
lo, hi = p.min(0), p.max(0)
p[:, 0] -= (lo[0] + hi[0]) / 2; p[:, 2] -= (lo[2] + hi[2]) / 2; p[:, 1] -= lo[1]; p /= (hi[1] - lo[1])
def tex(i):
    f = sorted(glob.glob(R + "tex%d.*" % i))[0]; return (open(f, "rb").read(), "image/png" if f.endswith(".png") else "image/jpeg")
mat = {"name": "body", "pbrMetallicRoughness": {"baseColorTexture": {"index": 0}, "metallicRoughnessTexture": {"index": 1}}, "normalTexture": {"index": 2}}
write_glb(sys.argv[2], [{"pos": p.astype(np.float32), "nrm": nrm, "uv": uv, "idx": idx, "mat": 0}], [mat], [tex(0), tex(1), tex(2)], "mech")
print(sys.argv[2], "turned" if turned else "as is", "tris", len(idx), "size before", np.round(hi - lo, 3))
