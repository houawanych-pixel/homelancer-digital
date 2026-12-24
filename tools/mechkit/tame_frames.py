#!/usr/bin/env python3
"""v13.575 tame_frames.py RIG_DIR NAME=fid ... : makes a chrome-like Tripo mech read in the game, which has no
reflections (a mirror-metal surface draws as its dark base colour: a near-black silhouette).
For each rigged mech RIG_DIR/NAME_rigged.glb already installed as assets/mech_frames/mf_<fid>_{0,1}.jpg:
  * the colour picture (_0) is brightened where the model is metal: colour x (1 + LIFT x metal), so polished armour
    shows the light it would have reflected
  * the metal / roughness picture (_1) is clamped: metal <= 0.03 (the older frames carry about 0.01), roughness >= 0.55
Always starts from the pictures inside the rigged GLB, so it can be re-run. Then let Godot re-import.
  python3 tools/mechkit/tame_frames.py /path/rig HL_MECH_T23_01=t23_01 ..."""
import io, json, os, struct, sys, numpy as np
from PIL import Image
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
LIFT = float(os.environ.get("LIFT", "1.6"))
def images(path):
    d = open(path, "rb").read(); n = struct.unpack("<I", d[12:16])[0]; js = json.loads(d[20:20 + n]); b = d[20 + n + 8:]
    out = []
    for im in js["images"]:
        v = js["bufferViews"][im["bufferView"]]; out.append(Image.open(io.BytesIO(b[v.get("byteOffset", 0):v.get("byteOffset", 0) + v["byteLength"]])).convert("RGB"))
    mat = js["materials"][0]; pbr = mat["pbrMetallicRoughness"]
    tex = lambda t: js["textures"][t["index"]]["source"]
    return out[tex(pbr["baseColorTexture"])], out[tex(pbr["metallicRoughnessTexture"])]
for arg in sys.argv[2:]:
    name, fid = arg.split("=")
    col, orm = images(os.path.join(sys.argv[1], name + "_rigged.glb"))
    c = np.asarray(col).astype(np.float32) / 255; o = np.asarray(orm.resize(col.size)).astype(np.float32) / 255
    metal = o[..., 2:3]
    c2 = np.clip(c * (1.0 + LIFT * metal), 0, 1)
    dst = os.path.join(ROOT, "assets/mech_frames/mf_%s" % fid)
    Image.fromarray((c2 * 255).astype(np.uint8)).save(dst + "_0.jpg", quality=88)
    o2 = np.asarray(orm).astype(np.float32) / 255; o2[..., 1] = np.maximum(o2[..., 1], 0.55); o2[..., 2] = np.minimum(o2[..., 2], 0.03)
    Image.fromarray((o2 * 255).astype(np.uint8)).save(dst + "_1.jpg", quality=88)
    print("tamed mf_%s: metal %.2f, colour %.2f -> %.2f" % (fid, metal.mean(), c.mean(), c2.mean()))
