"""solid_props.py DECK : solid boxes (model space) of each room model's "props" parts -> assets/ships/imperium_capital_v2/solid_props.json
(v13.548: kept as a tool so every room rebuild recomputes them the same way)"""
import json, struct, sys, glob, os
import numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
def props_boxes(p):
    d = open(p, 'rb').read(); n = struct.unpack('<I', d[12:16])[0]; j = json.loads(d[20:20 + n]); b = d[20 + n + 8:]
    out = []
    for nd in j['nodes']:
        if 'mesh' not in nd or not nd['name'].startswith('props'): continue
        T = np.array(nd.get('translation', [0, 0, 0])); S = np.array(nd.get('scale', [1, 1, 1]))
        for pr in j['meshes'][nd['mesh']]['primitives']:
            a = j['accessors'][pr['attributes']['POSITION']]; bv = j['bufferViews'][a['bufferView']]
            P = np.frombuffer(b, np.float32, a['count'] * 3, bv.get('byteOffset', 0) + a.get('byteOffset', 0)).reshape(-1, 3) * S + T
            ia = j['accessors'][pr['indices']]; ib = j['bufferViews'][ia['bufferView']]
            dt = {5125: np.uint32, 5123: np.uint16}[ia['componentType']]
            I = np.frombuffer(b, dt, ia['count'], ib.get('byteOffset', 0) + ia.get('byteOffset', 0)).reshape(-1, 3).astype(np.int64)
            q = np.round(P * 200).astype(np.int64); _, inv = np.unique(q, axis=0, return_inverse=True); inv = inv.ravel(); t = inv[I]; nv = inv.max() + 1
            ea = np.r_[t[:, 0], t[:, 1]]; eb = np.r_[t[:, 1], t[:, 2]]
            nc, lab = connected_components(coo_matrix((np.ones(len(ea)), (ea, eb)), shape=(nv, nv)), directed=False)
            vl = lab[inv]
            for c in range(nc):
                V = P[vl == c]
                if len(V) < 4: continue
                mn, mx = V.min(0), V.max(0); sz = mx - mn
                if sz[1] >= 1.2 and max(sz[0], sz[2]) >= 0.8: out.append([[round(float(x), 2) for x in mn], [round(float(x), 2) for x in mx]])
    return out
root = 'assets/ships/imperium_capital_v2/'; p = root + 'solid_props.json'; res = json.load(open(p))
for f in sorted(glob.glob(root + sys.argv[1] + '/*.glb')): res[os.path.basename(f)[:-4]] = props_boxes(f)
json.dump(res, open(p, 'w'), separators=(',', ':'))
print('solid props', sum(len(v) for v in res.values()))
