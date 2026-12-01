"""despill.py IN.glb OUT.glb [strength] : green-screen spill out of the colour texture (g pulled down to max(r, b)),
for sets made from a lineup on #00FF00 whose paint has no green (Solrath). Writes a NEW file."""
import io, json, struct, sys
import numpy as np
from PIL import Image
src, dst = sys.argv[1], sys.argv[2]
k = float(sys.argv[3]) if len(sys.argv) > 3 else 1.0
d = open(src, 'rb').read(); n = struct.unpack('<I', d[12:16])[0]; j = json.loads(d[20:20 + n]); b = bytearray(d[20 + n + 8:])
ci = j['materials'][0]['pbrMetallicRoughness']['baseColorTexture']['index']; im_i = j['textures'][ci]['source']
views = j['bufferViews']; im = j['images'][im_i]; bv = views[im['bufferView']]
pic = Image.open(io.BytesIO(bytes(b[bv.get('byteOffset', 0):bv.get('byteOffset', 0) + bv['byteLength']]))).convert('RGB')
a = np.asarray(pic).astype(np.float32)
lim = np.maximum(a[..., 0], a[..., 2])
a[..., 1] = np.where(a[..., 1] > lim, a[..., 1] - (a[..., 1] - lim) * k, a[..., 1])
out = io.BytesIO(); Image.fromarray(np.clip(a, 0, 255).astype(np.uint8)).save(out, 'JPEG', quality=90); nb = out.getvalue()
# rebuild the binary chunk with the new image in place of the old one
off = bv.get('byteOffset', 0); old = bv['byteLength']; delta = len(nb) - old
pad = (-len(nb)) % 4
newbin = bytes(b[:off]) + nb + b'\0' * pad + bytes(b[off + old + ((-old) % 4):]) if False else None
parts = []; cursor = 0; newviews = []
order = sorted(range(len(views)), key=lambda i: views[i].get('byteOffset', 0))
nbin = bytearray()
for i in order:
    v = views[i]; o = v.get('byteOffset', 0); data = nb if i == im['bufferView'] else bytes(b[o:o + v['byteLength']])
    while len(nbin) % 4: nbin.append(0)
    v['byteOffset'] = len(nbin); v['byteLength'] = len(data); nbin.extend(data)
while len(nbin) % 4: nbin.append(0)
im['mimeType'] = 'image/jpeg'; j['buffers'][0]['byteLength'] = len(nbin)
js = json.dumps(j, separators=(',', ':')).encode()
while len(js) % 4: js += b' '
open(dst, 'wb').write(b'glTF' + struct.pack('<II', 2, 12 + 8 + len(js) + 8 + len(nbin)) + struct.pack('<I', len(js)) + b'JSON' + js + struct.pack('<I', len(nbin)) + b'BIN\x00' + bytes(nbin))
print(dst, 'ok')
