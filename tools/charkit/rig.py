"""rig.py WORKDIR FACTION OUTDIR
Split a slimmed Tripo 12-character sheet (pos/uv/idx/tl from split.py) into 12 characters, fit the game's 22-bone
guard skeleton (assets/crowd3d/future_soldier.glb) to each A-pose mesh, weight it, and write one GLB per character
carrying the soldier's own Walk and Idle clips. The texture is the faction's shared atlas, referenced by file name.
"""
import sys, os, json, struct
import numpy as np
from scipy.sparse import coo_matrix
from scipy import ndimage

SRC = os.environ.get('HL_REPO', '/home/claude/homelancer-digital') + '/assets/crowd3d/future_soldier.glb'
FIGHTERS = {
    'imperium': ['trooper', 'vexa', 'garrik', 'nyx', 'dominion_guard', 'kraeg'],
    'unity': ['trooper', 'mira', 'rowan', 'selene', 'elite_guard', 'elara'],
    'elyza': ['soldier', 'serin', 'cael', 'lyra', 'elite_guard', 'aurelia'],
    'covenant': ['acolyte', 'nerea', 'kael', 'lyra', 'hierarch_guard', 'selen'],
    'solarion': ['trooper', 'lira', 'taron', 'seraph', 'guard', 'valen'],
    'orion': ['survey_trooper', 'ryan', 'syra', 'korvax', 'vanguard', 'caleb'],
    'savagers': ['soldier', 'jackal', 'razor', 'veil', 'brakk', 'dreadmaw'],
    'liberator': ['trooper', 'lena', 'brok', 'kai', 'vanguard', 'marcus'],
}
CIVS = ['scientist_a', 'scientist_b', 'medic_a', 'medic_b', 'technician', 'engineer']
H = 1.8
BONES = ['Hips', 'Spine', 'Chest', 'UpperChest', 'Neck', 'Head', 'LeftShoulder', 'LeftUpperArm', 'LeftLowerArm', 'LeftHand',
         'LeftUpperLeg', 'LeftLowerLeg', 'LeftFoot', 'LeftToes', 'RightShoulder', 'RightUpperArm', 'RightLowerArm', 'RightHand',
         'RightUpperLeg', 'RightLowerLeg', 'RightFoot', 'RightToes']
PARENT = [-1, 0, 1, 2, 3, 4, 3, 6, 7, 8, 0, 10, 11, 12, 3, 14, 15, 16, 0, 18, 19, 20]


def load_src():
    d = open(SRC, 'rb').read(); n = struct.unpack('<I', d[12:16])[0]; j = json.loads(d[20:20 + n]); b = d[20 + n + 8:]
    def acc(i):
        a = j['accessors'][i]; bv = j['bufferViews'][a['bufferView']]
        off = bv.get('byteOffset', 0) + a.get('byteOffset', 0)
        comp = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4, 'MAT4': 16}[a['type']]
        dt = {5126: np.float32, 5125: np.uint32, 5123: np.uint16, 5121: np.uint8}[a['componentType']]
        return np.frombuffer(b, dt, a['count'] * comp, off).reshape(-1, comp).copy()
    def img(i):
        bv = j['bufferViews'][j['images'][i]['bufferView']]
        return bytes(b[bv.get('byteOffset', 0):bv.get('byteOffset', 0) + bv['byteLength']])
    return j, acc, img


def quat_between(a, b):
    a = a / np.linalg.norm(a); b = b / np.linalg.norm(b)
    c = np.cross(a, b); w = 1.0 + float(a @ b)
    if w < 1e-6: return np.array([1.0, 0, 0, 0])
    q = np.array([c[0], c[1], c[2], w]); return q / np.linalg.norm(q)


def qmat(q):
    x, y, z, w = q
    return np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
                     [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
                     [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])


def seg_dist(P, a, b):
    ab = b - a; L2 = float(ab @ ab) + 1e-12
    t = np.clip((P - a) @ ab / L2, 0, 1)
    return np.linalg.norm(P - (a + t[:, None] * ab), axis=1), t


class Sil:
    """Front silhouette (x across, y up) on a 1 cm grid."""
    def __init__(s, V, F):
        s.c = 0.01
        P = np.concatenate([V, V[F].mean(1), (V[F[:, 0]] + V[F[:, 1]]) / 2, (V[F[:, 1]] + V[F[:, 2]]) / 2, (V[F[:, 2]] + V[F[:, 0]]) / 2])
        s.nx = 240; s.ny = 190
        ix = np.clip(((P[:, 0] + 1.2) / s.c).astype(int), 0, s.nx - 1); iy = np.clip((P[:, 1] / s.c).astype(int), 0, s.ny - 1)
        g = np.zeros((s.ny, s.nx), bool); g[iy, ix] = True
        s.g = ndimage.binary_closing(g, np.ones((3, 3)))
    def runs(s, y):
        r = s.g[int(np.clip(y / s.c, 0, s.ny - 1))]
        d = np.diff(np.concatenate([[0], r.astype(np.int8), [0]]))
        a = np.where(d == 1)[0]; b = np.where(d == -1)[0]
        return [(x0 * s.c - 1.2, x1 * s.c - 1.2) for x0, x1 in zip(a, b) if x1 - x0 >= 2]
    def central(s, y):
        for x0, x1 in s.runs(y):
            if x0 < 0.0 < x1: return (x0, x1)
        return None


def fit_joints(V, F):
    S = Sil(V, F); J = {}
    def zmid(x, y, rx=0.05 * H, ry=0.025 * H):
        m = (np.abs(V[:, 0] - x) < rx) & (np.abs(V[:, 1] - y) < ry)
        if m.sum() < 5: return 0.0
        z = V[m, 2]; return float((np.percentile(z, 5) + np.percentile(z, 95)) / 2)
    # crotch: lowest height where the two legs join
    cro = 0.47 * H
    for y in np.arange(0.36 * H, 0.56 * H, 0.01):
        if all(S.central(y + k * 0.01) is not None for k in range(4)): cro = y; break
    cro = float(np.clip(cro, 0.43 * H, 0.50 * H))
    def leg_c(y, sg):
        best = None
        for x0, x1 in S.runs(y):
            lo, hi = (max(x0, 0.0), x1) if sg > 0 else (x0, min(x1, 0.0))
            if hi - lo < 0.02: continue
            c = (lo + hi) / 2
            if abs(c) > 0.3 * H: continue
            if best is None or hi - lo > best[1]: best = (c, hi - lo)
        return best[0] if best else sg * 0.09 * H
    top = float(V[:, 1].max())
    # neck: narrowest part of the middle column under the head
    wn = []
    for y in np.arange(0.78 * H, 0.885 * H, 0.01):
        c = S.central(y); wn.append((min(c[1], 0.14 * H) - max(c[0], -0.14 * H)) if c else 9.0)
    k = int(np.argmin(wn)); ny = 0.78 * H + k * 0.01
    if wn[k] > 0.15 * H: ny = 0.845 * H
    hips = np.array([0.0, cro + 0.065 * H, 0.0]); neck = np.array([0.0, ny - 0.012 * H, 0.0])
    for nm, fr in (('Spine', 0.222), ('Chest', 0.472), ('UpperChest', 0.694)):
        J[nm] = hips + (neck - hips) * fr
    J['Hips'] = hips; J['Neck'] = neck; J['Head'] = np.array([0.0, ny + 0.025 * H, 0.0])
    for nm in ('Hips', 'Spine', 'Chest', 'UpperChest'):
        J[nm][2] = zmid(0.0, J[nm][1], 0.06 * H)
    J['Neck'][2] = zmid(0.0, J['Neck'][1], 0.04 * H); J['Head'][2] = J['Neck'][2] + 0.01 * H
    J['_top'] = np.array([0.0, top, J['Head'][2]])
    for side, sg in (('Left', 1.0), ('Right', -1.0)):
        # leg
        hx = float(np.clip(abs(leg_c(cro - 0.05 * H, sg)), 0.05 * H, 0.09 * H)) * sg
        hip = np.array([hx, cro + 0.035 * H, 0.0])
        ay = 0.075 * H; ax = leg_c(0.10 * H, sg); ank = np.array([ax, ay, 0.0])
        ky = (hip[1] + ay) / 2 + 0.01 * H; knee = np.array([leg_c(ky, sg), ky, 0.0])
        hip[2] = zmid(hip[0], hip[1] - 0.04 * H); knee[2] = zmid(knee[0], knee[1]); ank[2] = zmid(ank[0], 0.11 * H)
        m = (V[:, 1] < 0.06 * H) & (np.sign(V[:, 0]) == sg) & (np.abs(V[:, 0] - ax) < 0.12 * H)
        zt = float(np.percentile(V[m, 2], 98)) if m.sum() > 5 else ank[2] + 0.08 * H
        toes = np.array([ax, 0.025 * H, ank[2] + 0.6 * (zt - ank[2])])
        J[side + 'UpperLeg'] = hip; J[side + 'LowerLeg'] = knee; J[side + 'Foot'] = ank; J[side + 'Toes'] = toes
        J['_' + side + 'ToeTip'] = np.array([ax, 0.02 * H, zt])
        # arm: the hand tip is the far point on that side
        m = np.sign(V[:, 0]) == sg; o = np.argsort(-np.abs(V[m, 0]))[:30]; tip = V[m][o].mean(0)
        pit = None; edge = 0.11 * H
        for y in np.arange(0.84 * H, cro, -0.01):
            c = S.central(y)
            if c is None: continue
            e = c[1] if sg > 0 else -c[0]
            if e > 0.24 * H: continue      # arm still joined to the body at this height
            out = [r for r in S.runs(y) if (r[0] > c[1] + 0.005 if sg > 0 else r[1] < c[0] - 0.005)]
            if out: pit = y; edge = e; break
        if pit is None: pit = 0.74 * H
        sy = float(np.clip(pit + 0.045 * H, 0.745 * H, 0.83 * H)); sx = float(np.clip(edge * 0.9, 0.075 * H, 0.125 * H))
        sh = np.array([sx * sg, sy, 0.0]); sh[2] = zmid(sh[0], sh[1], 0.04 * H)
        tip[2] = float(np.clip(tip[2], sh[2] - 0.15 * H, sh[2] + 0.15 * H))
        el = sh + (tip - sh) * 0.44; wr = sh + (tip - sh) * 0.77
        for p in (el, wr):
            m = np.linalg.norm(V[:, :2] - p[:2], axis=1) < 0.05 * H
            if m.sum() > 5: p[2] = float((np.percentile(V[m, 2], 5) + np.percentile(V[m, 2], 95)) / 2)
        J[side + 'Shoulder'] = np.array([0.03 * H * sg, sy + 0.005 * H, J['UpperChest'][2]])
        J[side + 'UpperArm'] = sh; J[side + 'LowerArm'] = el; J[side + 'Hand'] = wr; J['_' + side + 'Tip'] = tip
    J['_cro'] = cro
    return J


def weights(V, F, J):
    nv = len(V); cro = J['_cro']
    segs = [(J['Hips'] - [0, 0.07 * H, 0], J['Spine'], 0.11), (J['Spine'], J['Chest'], 0.11), (J['Chest'], J['UpperChest'], 0.11),
            (J['UpperChest'], J['Neck'], 0.11), (J['Neck'], J['Head'], 0.05), (J['Head'], J['_top'], 0.13)]
    for side in ('Left', 'Right'):
        segs += [(J[side + 'Shoulder'], J[side + 'UpperArm'], 0.05), (J[side + 'UpperArm'], J[side + 'LowerArm'], 0.055),
                 (J[side + 'LowerArm'], J[side + 'Hand'], 0.05), (J[side + 'Hand'], J['_' + side + 'Tip'], 0.05),
                 (J[side + 'UpperLeg'], J[side + 'LowerLeg'], 0.08), (J[side + 'LowerLeg'], J[side + 'Foot'], 0.065),
                 (J[side + 'Foot'], J[side + 'Toes'], 0.05), (J[side + 'Toes'], J['_' + side + 'ToeTip'], 0.04)]
    E = np.zeros((nv, 22))
    for i, (a, b, r) in enumerate(segs):
        d, _ = seg_dist(V, np.asarray(a, float), np.asarray(b, float)); E[:, i] = d / (r * H)
    BIG = 1e3
    for side, sg, o in (('Left', 1.0, 6), ('Right', -1.0, 14)):
        wrong = np.sign(V[:, 0]) != sg
        E[wrong, o:o + 8] = BIG
        E[V[:, 1] > cro + 0.03 * H, o + 4:o + 8] = BIG        # legs stay below the hips
        sh = J[side + 'UpperArm']; tip = J['_' + side + 'Tip']
        d, t = seg_dist(V, sh, tip)
        arm = (d < 0.085 * H) & (t > 0.12)
        E[arm, 0:6] = BIG; E[arm, 10:14] = BIG; E[arm, 18:22] = BIG
        E[~((d < 0.11 * H) & (t > 0.0)), o + 1:o + 4] = BIG   # arm bones hold only what is on the arm
    E[V[:, 1] < cro - 0.02 * H, 0:6] = np.maximum(E[V[:, 1] < cro - 0.02 * H, 0:6], 1.2)
    lab = np.argmin(E, axis=1)
    W = np.zeros((nv, 22)); W[np.arange(nv), lab] = 1.0
    # smooth over the surface (welded by position so UV seams don't split it)
    q = np.round(V * 2000).astype(np.int64); _, inv = np.unique(q, axis=0, return_inverse=True); inv = inv.ravel(); nw = inv.max() + 1
    f = inv[F]; a = np.concatenate([f[:, 0], f[:, 1], f[:, 2], f[:, 1], f[:, 2], f[:, 0]]); b = np.concatenate([f[:, 1], f[:, 2], f[:, 0], f[:, 0], f[:, 1], f[:, 2]])
    A = coo_matrix((np.ones(len(a)), (a, b)), shape=(nw, nw)).tocsr(); A.data[:] = 1.0
    deg = np.asarray(A.sum(1)).ravel(); deg[deg == 0] = 1
    Ww = np.zeros((nw, 22)); cnt = np.bincount(inv, minlength=nw).astype(float)
    np.add.at(Ww, inv, W); Ww /= cnt[:, None]
    for _ in range(26):
        Ww = 0.45 * Ww + 0.55 * (A @ Ww) / deg[:, None]
    W = Ww[inv]
    # keep the four strongest
    o = np.argsort(-W, axis=1)[:, :4]; w4 = np.take_along_axis(W, o, 1); w4[w4 < 0.02] = 0
    w4 /= w4.sum(1, keepdims=True)
    o[w4 == 0] = 0
    return o.astype(np.uint8), w4.astype(np.float32), inv


def normals(V, F, inv):
    fn = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]])
    N = np.zeros((inv.max() + 1, 3))
    for k in range(3): np.add.at(N, inv[F[:, k]], fn)
    N = N[inv]; N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9)
    return N.astype(np.float32)


def bind(J, srcT, civilian=False):
    """Bind world rotation per bone turns the soldier's bone direction onto this character's limb direction, so the
    soldier's clips (absolute local rotations, identity at rest) pose this body the way they pose the soldier."""
    P = np.array([J[n] for n in BONES]); Q = [np.array([0, 0, 0, 1.0])] * 22; Q = list(Q)
    srcT = [list(t) for t in srcT]
    if civilian:      # no rifle to hold: arms hang closer in and straighter than the soldier's ready stance
        for o, sg in ((6, 1.0), (14, -1.0)):
            srcT[o + 2] = [0.10 * sg, -0.27, 0.0]; srcT[o + 3] = [0.05 * sg, -0.18, 0.03]
    def child_dir(i, c): return quat_between(np.array(srcT[c], float), P[c] - P[i])
    for o in (6, 14):
        Q[o + 1] = child_dir(o + 1, o + 2); Q[o + 2] = child_dir(o + 2, o + 3); Q[o + 3] = Q[o + 2]
        Q[o + 4] = child_dir(o + 4, o + 5); Q[o + 5] = child_dir(o + 5, o + 6)
    R = [qmat(q) for q in Q]
    T = np.zeros((22, 3)); IB = np.zeros((22, 16), np.float32)
    for i in range(22):
        p = PARENT[i]
        T[i] = P[i] if p < 0 else R[p].T @ (P[i] - P[p])
        M = np.eye(4); M[:3, :3] = R[i]; M[:3, 3] = P[i]
        IB[i] = np.linalg.inv(M).T.reshape(-1)       # column-major
    return T, IB, R, P


def write_glb(path, name, V, N, UV, F, JI, JW, T, IB, src, atlas, weapon):
    j, acc, img = src
    bin_ = bytearray(); views = []; accs = []
    def view(b, target=None):
        while len(bin_) % 4: bin_.append(0)
        v = {'buffer': 0, 'byteOffset': len(bin_), 'byteLength': len(b)}
        if target: v['target'] = target
        bin_.extend(b); views.append(v); return len(views) - 1
    def A(arr, ctype, typ, target=None, mm=False):
        arr = np.ascontiguousarray(arr)
        a = {'bufferView': view(arr.tobytes(), target), 'componentType': ctype, 'count': int(len(arr)), 'type': typ}
        if mm: a['min'] = [float(x) for x in arr.reshape(len(arr), -1).min(0)]; a['max'] = [float(x) for x in arr.reshape(len(arr), -1).max(0)]
        accs.append(a); return len(accs) - 1
    idx = F.reshape(-1).astype(np.uint16 if len(V) < 65536 else np.uint32)
    prim = {'attributes': {'POSITION': A(V.astype(np.float32), 5126, 'VEC3', 34962, True), 'NORMAL': A(N, 5126, 'VEC3', 34962),
                           'TEXCOORD_0': A(UV.astype(np.float32), 5126, 'VEC2', 34962), 'JOINTS_0': A(JI, 5121, 'VEC4', 34962),
                           'WEIGHTS_0': A(JW, 5126, 'VEC4', 34962)},
            'indices': A(idx, 5123 if idx.dtype == np.uint16 else 5125, 'SCALAR', 34963), 'material': 0}
    nodes = []
    kids = {i: [c for c in range(22) if PARENT[c] == i] for i in range(22)}
    for i, n in enumerate(BONES):
        nd = {'name': n, 'translation': [float(x) for x in T[i]]}
        if kids[i]: nd['children'] = list(kids[i])
        nodes.append(nd)
    nodes.append({'name': 'Body', 'mesh': 0, 'skin': 0})
    nodes.append({'name': name, 'children': [0, 22]})
    meshes = [{'name': 'Body', 'primitives': [prim]}]
    mats = [{'name': 'atlas', 'pbrMetallicRoughness': {'baseColorTexture': {'index': 0}, 'metallicFactor': 0.0, 'roughnessFactor': 0.85}}]
    images = [{'uri': atlas}]; textures = [{'source': 0, 'sampler': 0}]
    if weapon:
        wp = j['meshes'][1]['primitives'][0]
        wprim = {'attributes': {'POSITION': A(acc(wp['attributes']['POSITION']), 5126, 'VEC3', 34962, True),
                                'NORMAL': A(acc(wp['attributes']['NORMAL']), 5126, 'VEC3', 34962),
                                'TEXCOORD_0': A(acc(wp['attributes']['TEXCOORD_0']), 5126, 'VEC2', 34962)},
                 'indices': A(acc(wp['indices']).reshape(-1).astype(np.uint32), 5125, 'SCALAR', 34963), 'material': 1}
        meshes.append({'name': 'Weapon', 'primitives': [wprim]})
        mats.append({'name': 'weapon', 'pbrMetallicRoughness': {'baseColorTexture': {'index': 1}, 'metallicFactor': 0.0, 'roughnessFactor': 0.6}})
        images.append({'uri': 'guard_rifle.jpg'}); textures.append({'source': 1, 'sampler': 0})
        nodes.append({'name': 'Weapon', 'mesh': 1, 'translation': j['nodes'][24]['translation']})
        nodes[17]['children'] = [24]
    skin = {'name': 'Humanoid', 'joints': list(range(22)), 'inverseBindMatrices': A(IB.reshape(22, 16), 5126, 'MAT4'), 'skeleton': 0}
    anims = []
    k = T[0][1] / j['nodes'][0]['translation'][1]
    for an in j['animations']:
        ch = []; sm = []
        for c in an['channels']:
            s = an['samplers'][c['sampler']]
            tin = acc(s['input']).reshape(-1).astype(np.float32); out = acc(s['output']).astype(np.float32)
            if c['target']['path'] == 'translation':
                out = (T[0][None, :] + (out - np.array(j['nodes'][c['target']['node']]['translation'])[None, :]) * k).astype(np.float32)
            ia = A(tin, 5126, 'SCALAR', None, True)
            oa = A(out, 5126, 'VEC3' if out.shape[1] == 3 else 'VEC4')
            sm.append({'input': ia, 'output': oa, 'interpolation': s.get('interpolation', 'LINEAR')})
            ch.append({'sampler': len(sm) - 1, 'target': {'node': c['target']['node'], 'path': c['target']['path']}})
        anims.append({'name': an['name'], 'channels': ch, 'samplers': sm})
    js = {'asset': {'version': '2.0', 'generator': 'homelancer charkit'}, 'scene': 0, 'scenes': [{'nodes': [23]}], 'nodes': nodes,
          'meshes': meshes, 'skins': [skin], 'animations': anims, 'materials': mats, 'images': images, 'textures': textures,
          'samplers': [{'magFilter': 9729, 'minFilter': 9987, 'wrapS': 10497, 'wrapT': 10497}],
          'accessors': accs, 'bufferViews': views, 'buffers': [{'byteLength': len(bin_)}]}
    jb = json.dumps(js, separators=(',', ':')).encode()
    while len(jb) % 4: jb += b' '
    while len(bin_) % 4: bin_.append(0)
    with open(path, 'wb') as f:
        f.write(b'glTF' + struct.pack('<II', 2, 12 + 8 + len(jb) + 8 + len(bin_)))
        f.write(struct.pack('<I', len(jb)) + b'JSON' + jb + struct.pack('<I', len(bin_)) + b'BIN\x00' + bytes(bin_))


def characters(d):
    pos = np.fromfile(d + '/pos.bin', np.float32).reshape(-1, 3); uv = np.fromfile(d + '/uv.bin', np.float32).reshape(-1, 2)
    idx = np.fromfile(d + '/idx.bin', np.uint32).reshape(-1, 3); tl = np.load(d + '/tl.npy')
    comps = [c for c in np.argsort(-np.bincount(tl))[:12]]
    cells = []
    for c in comps:
        f = idx[tl == c]; u = np.unique(f); cells.append((c, (pos[u].min(0) + pos[u].max(0)) / 2))
    cells.sort(key=lambda t: -t[1][1]); out = []
    for r in range(3):
        row = sorted(cells[r * 4:r * 4 + 4], key=lambda t: -t[1][2])
        for c, _ in row:
            f = idx[tl == c]; u, inv = np.unique(f, return_inverse=True); p = pos[u].astype(np.float64)
            V = np.stack([-p[:, 2], p[:, 1], p[:, 0]], 1)          # Tripo sheet: faces +X, Z across. Game: faces +Z, left is +X
            V[:, 1] -= V[:, 1].min(); V *= H / V[:, 1].max()
            S = Sil(V, inv.reshape(-1, 3)); c0 = S.central(0.62 * H)
            band = (V[:, 1] > 0.5 * H) & (V[:, 1] < 0.72 * H) & (np.abs(V[:, 0] - np.median(V[:, 0])) < 0.1 * H)
            V[:, 0] -= np.median(V[band, 0]); V[:, 2] -= (np.percentile(V[band, 2], 5) + np.percentile(V[band, 2], 95)) / 2
            out.append((V, uv[u], inv.reshape(-1, 3)))
    return out


def main():
    d, fac, outdir = sys.argv[1], sys.argv[2], sys.argv[3]
    os.makedirs(outdir, exist_ok=True)
    src = load_src(); srcT = [n.get('translation', [0, 0, 0]) for n in src[0]['nodes'][:22]]
    names = FIGHTERS[fac] + CIVS; rep = []
    for k, (V, UV, F) in enumerate(characters(d)):
        nm = '%s_%02d_%s' % (fac, k + 1, names[k])
        J = fit_joints(V, F)
        JI, JW, inv = weights(V, F, J)
        N = normals(V, F, inv)
        T, IB, R, P = bind(J, srcT, k >= 6)
        write_glb('%s/%s.glb' % (outdir, nm), nm, V, N, UV, F, JI, JW, T, IB, src, fac + '_atlas.jpg', k < 6)
        np.savez('%s/%s_dbg.npz' % (d, nm), V=V, F=F, P=P, JI=JI, JW=JW, UV=UV)
        rep.append({'name': nm, 'tris': int(len(F)), 'verts': int(len(V)), 'crotch': round(J['_cro'] / H, 3), 'neck': round(J['Neck'][1] / H, 3),
                    'shoulderL': [round(float(x) / H, 3) for x in J['LeftUpperArm'][:2]], 'tipL': [round(float(x) / H, 3) for x in J['_LeftTip'][:2]],
                    'hipL': round(float(J['LeftUpperLeg'][0]) / H, 3), 'ankL': round(float(J['LeftFoot'][0]) / H, 3)})
        print(rep[-1])
    json.dump(rep, open(d + '/rig_report.json', 'w'), indent=1)


if __name__ == '__main__':
    main()
