#!/usr/bin/env python3
"""Imperium ship LIFT LOBBY, built in 3D from the owner's kit sheet v2 (Dec 13 2026,
tools/trace/fleet_imperium_capital/rooms360/lift_lobby_kit_sheet_v2.png).
Room 28 m x 18 m (sheet's written sizes). Front wall: two 12 m mech lifts in bays either side of a banner pillar.
Back wall: main door between two benches and two plants. Side walls: one pilot door each, consoles near the front,
crate stacks at the corners. Chamfered back corners. Catwalk round the back and sides at 13.2 m.
Walls are kit pieces: panel bays with seams, chamfered pillars with red light strips, warm lamps, octagon door frames.
usage: python3 imperium_lift_lobby_build.py OUTDIR [--fast]   -> plan.png, iso.png, front.png, back.png, .glb, .blend"""
import sys, os, math
import bpy, bmesh
from mathutils import Vector, Matrix
from shapely.geometry import Polygon, box as sbox, LineString
OUT = sys.argv[1] if len(sys.argv) > 1 else "."
FAST = "--fast" in sys.argv
os.makedirs(OUT, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
H = 20.0          # clear height
CAT_Z = 13.2      # catwalk deck
CAT_W = 3.0
# ---------------------------------------------------------------- materials
def mat(name, col, metal=0.8, rough=0.4, emit=None, es=0.0):
    m = bpy.data.materials.new(name); m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*col, 1); b.inputs["Metallic"].default_value = metal; b.inputs["Roughness"].default_value = rough
    if emit:
        b.inputs["Emission Color"].default_value = (*emit, 1); b.inputs["Emission Strength"].default_value = es
    return m
M_METAL = mat("gunmetal", (0.085, 0.088, 0.095), 0.85, 0.36)
M_PANEL = mat("panel", (0.05, 0.052, 0.058), 0.75, 0.45)
M_TRIM = mat("trim", (0.12, 0.12, 0.13), 0.9, 0.3)
M_DOOR = mat("door", (0.05, 0.05, 0.055), 0.8, 0.42)
M_RED = mat("red_light", (0.4, 0.0, 0.0), 0.0, 0.5, (1.0, 0.03, 0.02), 5.0)
M_REDDIM = mat("red_trim", (0.35, 0.01, 0.01), 0.3, 0.4, (1.0, 0.02, 0.02), 2.0)
M_WHITE = mat("ceiling_light", (0.9, 0.9, 0.9), 0.0, 0.5, (0.85, 0.9, 1.0), 12.0)
M_WARM = mat("warm_lamp", (0.9, 0.6, 0.3), 0.0, 0.5, (1.0, 0.55, 0.25), 9.0)
M_CLOTH = mat("banner", (0.28, 0.01, 0.015), 0.0, 0.85)
M_EMBLEM = mat("trident", (0.9, 0.05, 0.03), 0.0, 0.4, (1.0, 0.06, 0.03), 6.0)
M_YELLOW = mat("yellow", (0.85, 0.55, 0.02), 0.0, 0.5)
M_SCREEN = mat("screen", (0.5, 0.02, 0.05), 0.0, 0.3, (1.0, 0.1, 0.15), 5.0)
M_LEATHER = mat("seat", (0.02, 0.02, 0.02), 0.0, 0.35)
M_PLANT = mat("plant", (0.16, 0.45, 0.08), 0.0, 0.5)
M_STEEL = mat("steel", (0.5, 0.5, 0.52), 1.0, 0.2)
M_POT = mat("pot_steel", (0.62, 0.63, 0.66), 0.55, 0.25)
def floor_mat():
    m = bpy.data.materials.new("floor_tiles"); m.use_nodes = True; nt = m.node_tree
    b = nt.nodes["Principled BSDF"]; b.inputs["Metallic"].default_value = 0.5; b.inputs["Roughness"].default_value = 0.16
    tc = nt.nodes.new("ShaderNodeTexCoord"); br = nt.nodes.new("ShaderNodeTexBrick")
    br.offset = 0.0; br.inputs["Scale"].default_value = 1.0; br.inputs["Mortar Size"].default_value = 0.02
    br.inputs["Brick Width"].default_value = 2.0; br.inputs["Row Height"].default_value = 2.0
    br.inputs["Color1"].default_value = (0.03, 0.03, 0.035, 1); br.inputs["Color2"].default_value = (0.045, 0.045, 0.05, 1)
    br.inputs["Mortar"].default_value = (0.11, 0.11, 0.12, 1)
    nt.links.new(tc.outputs["Object"], br.inputs["Vector"]); nt.links.new(br.outputs["Color"], b.inputs["Base Color"])
    return m
def hazard_mat():
    m = bpy.data.materials.new("hazard"); m.use_nodes = True; nt = m.node_tree
    b = nt.nodes["Principled BSDF"]; b.inputs["Roughness"].default_value = 0.4
    tc = nt.nodes.new("ShaderNodeTexCoord"); mp = nt.nodes.new("ShaderNodeMapping"); mp.inputs["Rotation"].default_value[2] = math.radians(45)
    wv = nt.nodes.new("ShaderNodeTexWave"); wv.inputs["Scale"].default_value = 0.9; wv.inputs["Distortion"].default_value = 0.0; wv.wave_profile = "SAW"
    cr = nt.nodes.new("ShaderNodeValToRGB"); cr.color_ramp.interpolation = "CONSTANT"
    cr.color_ramp.elements[0].color = (0.85, 0.55, 0.02, 1); cr.color_ramp.elements[1].position = 0.5; cr.color_ramp.elements[1].color = (0.02, 0.02, 0.02, 1)
    nt.links.new(tc.outputs["Object"], mp.inputs["Vector"]); nt.links.new(mp.outputs["Vector"], wv.inputs["Vector"])
    nt.links.new(wv.outputs["Fac"], cr.inputs["Fac"]); nt.links.new(cr.outputs["Color"], b.inputs["Base Color"])
    return m
M_FLOOR = floor_mat(); M_HAZ = hazard_mat()
TRIM = os.path.join(os.path.dirname(os.path.abspath(__file__)), "imperium_trim")
def trim_mat():
    m = bpy.data.materials.new("imperium_trim"); m.use_nodes = True; nt = m.node_tree
    b = nt.nodes["Principled BSDF"]; b.inputs["Metallic"].default_value = 0.55; b.inputs["Roughness"].default_value = 0.42
    ci = nt.nodes.new("ShaderNodeTexImage"); ci.image = bpy.data.images.load(os.path.join(TRIM, "imperium_trim_color.png"))
    ni = nt.nodes.new("ShaderNodeTexImage"); ni.image = bpy.data.images.load(os.path.join(TRIM, "imperium_trim_normal.png")); ni.image.colorspace_settings.name = "Non-Color"
    nm = nt.nodes.new("ShaderNodeNormalMap"); nm.inputs["Strength"].default_value = 1.0
    nt.links.new(ci.outputs["Color"], b.inputs["Base Color"]); nt.links.new(ni.outputs["Color"], nm.inputs["Color"]); nt.links.new(nm.outputs["Normal"], b.inputs["Normal"])
    return m
M_SHEET = trim_mat()
# regions of the trim sheet (pixels on the 878 px sheet, x0, y0, x1, y1 from the top left)
TR_PANEL = [(248, 2, 417, 245), (417, 2, 586, 245), (2, 2, 245, 245)]
TR_VENT = (2, 254, 500, 333); TR_CLAMP = (2, 838, 876, 876); TR_DARK = (300, 840, 310, 850)
def uv_box(ob, M, a0, a1, z0, z1, rect):
    """map the box's room-facing face to rect on the trim sheet, every other face to a dark trim spot"""
    me = ob.data; uvl = me.uv_layers.new(name="UVMap"); Mi = M.inverted(); nloc = Vector(M.col[1][:3])
    def uv(rc, fu, fv): return ((rc[0] + (rc[2] - rc[0]) * fu) / 878.0, 1.0 - (rc[3] - (rc[3] - rc[1]) * fv) / 878.0)
    for f in me.polygons:
        front = f.normal.dot(nloc) > 0.9
        for li in f.loop_indices:
            co = Mi @ me.vertices[me.loops[li].vertex_index].co
            fu = (co.x - a0) / max(1e-6, a1 - a0); fv = (co.z - z0) / max(1e-6, z1 - z0)
            uvl.data[li].uv = uv(rect, fu, fv) if front else uv(TR_DARK, 0.5, 0.5)
# ---------------------------------------------------------------- geometry helpers
COLL = {}
def coll(name):
    if name not in COLL:
        c = bpy.data.collections.new(name); bpy.context.scene.collection.children.link(c); COLL[name] = c
    return COLL[name]
CUR_EDGE = None
def finish(bm, name, m, bevel, cname):
    if cname in ("walls", "doors") and CUR_EDGE is not None: cname = "%s_e%d" % (cname, CUR_EDGE)
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    ob = bpy.data.objects.new(name, me); coll(cname).objects.link(ob); ob.data.materials.append(m)
    if bevel > 0:
        md = ob.modifiers.new("bev", "BEVEL"); md.width = bevel; md.segments = 2; md.limit_method = "ANGLE"
    return ob
def box(M, a0, a1, d0, d1, z0, z1, m, bevel=0.03, cname="walls", rot=None):
    """a box in a local frame M (x = along the wall, y = into the room, z = up)"""
    bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1.0)
    S = Matrix.Diagonal((abs(a1 - a0), abs(d1 - d0), abs(z1 - z0), 1))
    T = Matrix.Translation(((a0 + a1) / 2, (d0 + d1) / 2, (z0 + z1) / 2))
    R = rot if rot is not None else Matrix.Identity(4)
    bmesh.ops.transform(bm, matrix=M @ T @ R @ S, verts=bm.verts)
    return finish(bm, "box", m, bevel, cname)
def bar(M, P, Q, t, d0, d1, m, bevel=0.03, cname="walls"):
    """a bar in the wall plane from P=(a,z) to Q=(a,z), t thick"""
    L = math.hypot(Q[0] - P[0], Q[1] - P[1]); ang = math.atan2(Q[1] - P[1], Q[0] - P[0])
    cx, cz = (P[0] + Q[0]) / 2, (P[1] + Q[1]) / 2
    bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1.0)
    S = Matrix.Diagonal((L, abs(d1 - d0), t, 1))
    bmesh.ops.transform(bm, matrix=M @ Matrix.Translation((cx, (d0 + d1) / 2, cz)) @ Matrix.Rotation(-ang, 4, "Y") @ S, verts=bm.verts)
    return finish(bm, "bar", m, bevel, cname)
def prism(poly, z0, z1, m, bevel=0.03, cname="floor", M=None, plane="xy"):
    """extrude a 2D polygon: plane xy -> along z (world); plane az -> in the wall plane, along d (local frame M)"""
    bm = bmesh.new()
    if plane == "xy": vs = [bm.verts.new((x, y, z0)) for x, y in poly]
    else: vs = [bm.verts.new((a, z0, z)) for a, z in poly]
    f = bm.faces.new(vs); bm.normal_update()
    if (f.normal.z < 0 and plane == "xy") or (f.normal.y > 0 and plane == "az"): f.normal_flip()
    ext = bmesh.ops.extrude_face_region(bm, geom=[f])
    dv = Vector((0, 0, z1 - z0)) if plane == "xy" else Vector((0, z1 - z0, 0))
    bmesh.ops.translate(bm, vec=dv, verts=[e for e in ext["geom"] if isinstance(e, bmesh.types.BMVert)])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if M is not None: bmesh.ops.transform(bm, matrix=M, verts=bm.verts)
    return finish(bm, "prism", m, bevel, cname)
def frame(p0, p1):
    u = (Vector((p1[0], p1[1], 0)) - Vector((p0[0], p0[1], 0))).normalized(); n = Vector((-u.y, u.x, 0))
    M = Matrix.Identity(4)
    M.col[0][:3] = u; M.col[1][:3] = n; M.col[2][:3] = (0, 0, 1); M.col[3][:3] = (p0[0], p0[1], 0)
    return M
# ---------------------------------------------------------------- the room outline (CCW, inside on the left)
OUTLINE = [(-11.5, -9), (11.5, -9), (14, -6.5), (14, 9), (1, 9), (1, 6.5), (-1, 6.5), (-1, 9), (-14, 9), (-14, -6.5)]
# openings per edge index: (centre along edge, width, height, kind)
OPEN = {0: [(11.5, 9.0, 9.0, "main")], 2: [(4.5, 4.0, 5.0, "pilot")], 3: [(6.5, 12.0, 12.0, "lift")],
        7: [(6.5, 12.0, 12.0, "lift")], 8: [(11.0, 4.0, 5.0, "pilot")]}
floor_poly = Polygon(OUTLINE)
prism(OUTLINE, -0.4, 0.0, M_FLOOR, 0.0, "floor")
prism(OUTLINE, H, H + 0.6, M_METAL, 0.0, "ceiling")
BANDS = [(0.0, 0.7, M_TRIM, 0.18), (0.75, 6.0, M_PANEL, 0.10), (6.05, 6.35, M_TRIM, 0.16), (6.4, 12.7, M_PANEL, 0.10),
         (12.75, 13.2, M_TRIM, 0.16), (13.25, H - 0.6, M_PANEL, 0.10), (H - 0.55, H, M_TRIM, 0.16)]
def door_unit(M, c, w, h, kind):
    a0, a1 = c - w / 2, c + w / 2
    # leaves (slightly recessed), X plating, hazard foot, octagon frame, light bar above
    gap = 0.06
    for s0, s1 in ((a0, c - gap), (c + gap, a1)):
        box(M, s0, s1, -0.35, -0.2, 0.0, h, M_DOOR, 0.04, "doors")
        bar(M, (s0 + 0.4, 0.6), (s1 - 0.4, h - 0.8), 0.28, -0.2, -0.12, M_TRIM, 0.03, "doors")
        bar(M, (s0 + 0.4, h - 0.8), (s1 - 0.4, 0.6), 0.28, -0.2, -0.12, M_TRIM, 0.03, "doors")
        box(M, s0 + 0.25, s1 - 0.25, -0.2, -0.1, h * 0.25, h * 0.75, M_DOOR, 0.02, "doors")
        box(M, s0 + 0.15, s0 + 0.3, -0.2, -0.1, h * 0.35, h * 0.65, M_RED, 0.0, "doors")
    if kind != "pilot":
        n = int(w / 0.8)
        for i in range(n):
            if i % 2 == 0: box(M, a0 + i * w / n, a0 + (i + 1) * w / n, -0.2, -0.05, 0.05, 0.55, M_YELLOW, 0.0, "doors")
    t = 0.7 if kind != "pilot" else 0.45
    ch = min(w, h) * 0.22
    pts = [(a0 - t / 2, 0), (a0 - t / 2, h - ch), (a0 + ch - t / 2, h + t / 2), (a1 - ch + t / 2, h + t / 2), (a1 + t / 2, h - ch), (a1 + t / 2, 0)]
    for P, Q in zip(pts[:-1], pts[1:]): bar(M, P, Q, t, 0.0, 0.55, M_METAL, 0.08, "doors")
    for P, Q in zip(pts[:-1], pts[1:]): bar(M, P, Q, t * 0.35, 0.55, 0.62, M_TRIM, 0.02, "doors")
    box(M, c - w * 0.15, c + w * 0.15, 0.0, 0.45, h + t + 0.25, h + t + 0.5, M_RED, 0.02, "doors")
    for s in (a0 - t - 0.35, a1 + t + 0.15):
        box(M, s, s + 0.2, 0.0, 0.25, h * 0.15, h * 0.75, M_RED, 0.0, "doors")
    return h + t + 0.6
def wall_edge(i, p0, p1):
    M = frame(p0, p1); L = math.dist(p0, p1)
    global CUR_EDGE
    CUR_EDGE = i
    ops = OPEN.get(i, [])
    cuts = [0.0]   # the wall body, open where the doors are
    for c, w, h, kd in ops:
        box(M, c - w / 2, c + w / 2, -0.9, 0.0, h, H, M_METAL, 0.0, "walls")
        box(M, c - w / 2, c + w / 2, -0.9, -0.8, 0, h, M_METAL, 0.0, "walls")
        cuts += [c - w / 2, c + w / 2]
    cuts.append(L)
    for a0, a1 in zip(cuts[0::2], cuts[1::2]):
        if a1 - a0 > 0.01: box(M, a0, a1, -0.9, 0.0, 0, H, M_METAL, 0.0, "walls")
    # pillar stations: ends and about every 4.5 m, clear of door frames
    stations = [0.0, L]
    n = max(1, round(L / 4.5))
    for k in range(1, n): stations.append(L * k / n)
    stations = sorted(s for s in stations if all(abs(s - c) > w / 2 + 3.0 for c, w, h, kd in ops) or s in (0.0, L))
    dspan = [(max(0.0, c - w / 2 - 1.0), min(L, c + w / 2 + 1.0)) for c, w, h, kd in ops]
    for da0, da1 in dspan: stations += [da0, da1]
    stations = sorted(set(round(s, 3) for s in stations if -0.01 <= s <= L + 0.01))
    for a0, a1 in zip(stations[:-1], stations[1:]):
        if a1 - a0 < 0.6: continue
        door = [o for o, (da0, da1) in zip(ops, dspan) if abs(a0 - da0) < 0.02 and abs(a1 - da1) < 0.02]
        top = 0.0
        if door:
            c, w, h, kd = door[0]; top = door_unit(M, c, w, h, kd)
        for z0, z1, mm, d in BANDS:
            if z1 <= top: continue
            zz0 = max(z0, top)
            # v13.493: every wall band wears the owner's Imperium trim sheet (panels, vents, clamp trim)
            rect = TR_VENT if z1 <= 0.75 else (TR_PANEL[int(abs(a0) * 3 + zz0) % 3] if mm is M_PANEL else TR_CLAMP)
            ob = box(M, a0 + 0.45, a1 - 0.45, 0.0, d, zz0, z1, M_SHEET, 0.0, "walls")
            uv_box(ob, M, a0 + 0.45, a1 - 0.45, zz0, z1, rect)
        if not door and a1 - a0 > 2.0:
            box(M, (a0 + a1) / 2 - 0.5, (a0 + a1) / 2 + 0.5, 0.0, 0.3, 9.6, 9.9, M_WARM, 0.02, "walls")

    for s in stations:   # chamfered pillar with a red strip
        prism([(-0.55, 0), (0.55, 0), (0.55, H), (-0.55, H)], 0.0, 0.42, M_METAL, 0.12, "walls", M @ Matrix.Translation((s, 0, 0)), "az")
        box(M, s - 0.09, s + 0.09, 0.42, 0.5, 3.0, 9.0, M_RED, 0.0, "walls")
        box(M, s - 0.09, s + 0.09, 0.42, 0.5, 14.5, 18.5, M_RED, 0.0, "walls")
for i, (p0, p1) in enumerate(zip(OUTLINE, OUTLINE[1:] + OUTLINE[:1])):
    wall_edge(i, p0, p1)
CUR_EDGE = None
# ---------------------------------------------------------------- banner on the centre pillar
Mb = frame((1, 6.5), (-1, 6.5))
prism([(0.15, 18.6), (1.85, 18.6), (1.85, 8.4), (1.0, 9.4), (0.15, 8.4)], 0.48, 0.56, M_CLOTH, 0.0, "props", Mb, "az")
box(Mb, 0.0, 2.0, 0.42, 0.7, 18.6, 18.9, M_TRIM, 0.03, "props")
for P, Q, t in [((1.0, 10.6), (1.0, 15.6), 0.16), ((0.55, 13.4), (1.45, 13.4), 0.14), ((0.55, 13.4), (0.5, 15.0), 0.12),
                ((1.45, 13.4), (1.5, 15.0), 0.12), ((1.0, 15.6), (1.0, 16.4), 0.12), ((0.5, 15.0), (0.38, 15.3), 0.1), ((1.5, 15.0), (1.62, 15.3), 0.1)]:
    bar(Mb, P, Q, t, 0.56, 0.6, M_EMBLEM, 0.0, "props")
def banner(Mw, a, z_top, z_bot, d=0.2, w=1.8):
    prism([(a - w / 2, z_top), (a + w / 2, z_top), (a + w / 2, z_bot), (a, z_bot + 1.0), (a - w / 2, z_bot)], d, d + 0.08, M_CLOTH, 0.0, "props", Mw, "az")
    box(Mw, a - w / 2 - 0.1, a + w / 2 + 0.1, d - 0.05, d + 0.25, z_top, z_top + 0.3, M_TRIM, 0.03, "props")
    c = a; zb = z_bot + 2.0; zt = z_top - 1.4; zx = zb + (zt - zb) * 0.6
    for P, Q, t in [((c, zb), (c, zt), 0.16), ((c - 0.45, zx), (c + 0.45, zx), 0.14), ((c - 0.45, zx), (c - 0.5, zt - 0.4), 0.12),
                    ((c + 0.45, zx), (c + 0.5, zt - 0.4), 0.12), ((c - 0.5, zt - 0.4), (c - 0.62, zt - 0.1), 0.1), ((c + 0.5, zt - 0.4), (c + 0.62, zt - 0.1), 0.1)]:
        bar(Mw, P, Q, t, d + 0.08, d + 0.12, M_EMBLEM, 0.0, "props")
MS = frame((-11.5, -9), (11.5, -9))
banner(MS, 11.5 - 6.6, 12.6, 4.4); banner(MS, 11.5 + 6.6, 12.6, 4.4)
# little kiosk at the banner's foot
def console(Mc, a0, a1, d0=0.45, deep=1.15, top=1.4, wall_screen=True):
    """a sloped-top console against a wall: profile drawn in (depth, z), run along the wall from a0 to a1"""
    Mr = Mc @ Matrix.Rotation(math.radians(90), 4, "Z")
    d1 = d0 + deep
    prism([(d0, 0), (d1, 0), (d1, top * 0.68), (d1 - 0.35, top), (d0, top)], -a1, -a0, M_METAL, 0.05, "props", Mr, "az")
    bar(Mr, (d1 - 0.33, top - 0.02), (d1 - 0.02, top * 0.7), 0.03, -a1 + 0.1, -a0 - 0.1, M_SCREEN, 0.0, "props")
    box(Mc, a0, a1, d0, d1 + 0.02, 0.15, 0.25, M_RED, 0.0, "props")
    if wall_screen:
        box(Mc, a0 + 0.1, a1 - 0.1, d0 - 0.03, d0 + 0.05, top + 0.3, top + 1.0, M_SCREEN, 0.02, "props")
console(Mb, 0.55, 1.45, 0.6, 0.6, 1.2, False)
# ---------------------------------------------------------------- floor markings
for sx in (1, -1):
    cx = sx * 7.5
    o = prism([(cx - 6, 6.6), (cx + 6, 6.6), (cx + 6, 8.4), (cx - 6, 8.4)], 0.0, 0.015, M_HAZ, 0.0, "floor")
    for lx in (cx - 3.5, cx + 3.5):
        y = 6.0
        while y > -4.5:
            prism([(lx - 0.13, y - 1.2), (lx + 0.13, y - 1.2), (lx + 0.13, y), (lx - 0.13, y)], 0.0, 0.015, M_YELLOW, 0.0, "floor"); y -= 2.0
# ---------------------------------------------------------------- props
W0 = Matrix.Identity(4)
def crates(Mw, a, n=2, d0=0.45):
    Mc = Mw @ Matrix.Translation((a, d0, 0))
    for k in range(n):
        for lvl in range(2 if k == 0 else 1):
            a = k * 1.35
            box(Mc, a, a + 1.25, 0, 1.1, lvl * 1.05, lvl * 1.05 + 1.0, M_METAL, 0.05, "props")
            box(Mc, a + 0.1, a + 1.15, 1.1, 1.14, lvl * 1.05 + 0.45, lvl * 1.05 + 0.55, M_RED, 0.0, "props")
            box(Mc, a - 0.02, a + 1.27, -0.02, 1.12, lvl * 1.05 + 0.9, lvl * 1.05 + 0.98, M_TRIM, 0.02, "props")
def bench(x, y):
    Mc = Matrix.Translation((x, y, 0))
    box(Mc, -2.0, 2.0, 0.2, 0.75, 0.42, 0.55, M_LEATHER, 0.06, "props")
    box(Mc, -2.0, 2.0, 0.15, 0.3, 0.55, 1.1, M_LEATHER, 0.06, "props")
    box(Mc, -2.0, 2.0, 0.6, 0.75, 0.36, 0.42, M_RED, 0.0, "props")
    for k in range(4):   # four seats, each with a red stripe and a red glow underneath
        sx0 = -2.0 + k * 1.0
        box(Mc, sx0 + 0.04, sx0 + 0.96, 0.25, 0.72, 0.55, 0.66, M_LEATHER, 0.08, "props")
        box(Mc, sx0 + 0.1, sx0 + 0.9, 0.72, 0.74, 0.55, 0.62, M_RED, 0.0, "props")
        box(Mc, sx0 + 0.1, sx0 + 0.9, 0.2, 0.26, 0.75, 1.05, M_RED, 0.0, "props")
    box(Mc, -1.9, 1.9, 0.3, 0.65, 0.02, 0.06, M_RED, 0.0, "props")
    for lx in (-1.7, 0, 1.7): box(Mc, lx - 0.08, lx + 0.08, 0.3, 0.6, 0, 0.42, M_TRIM, 0.02, "props")
def plant(x, y):
    """an agave-style plant like the sheet's: a tapered steel pot with a rim and soil, broad leaves that arch out and droop"""
    bm = bmesh.new()   # the pot: a lathed profile (wider at the top, a lip, soil sunk inside)
    prof = [(0.0, 0.0), (0.34, 0.0), (0.42, 0.95), (0.47, 1.0), (0.47, 1.08), (0.40, 1.08), (0.36, 0.98), (0.0, 0.98)]
    n = 28
    rings = [[bm.verts.new((r * math.cos(2 * math.pi * k / n) + x, r * math.sin(2 * math.pi * k / n) + y, z)) for k in range(n)] for r, z in prof]
    for r0, r1 in zip(rings[:-1], rings[1:]):
        for k in range(n): bm.faces.new((r0[k], r0[(k + 1) % n], r1[(k + 1) % n], r1[k]))
    ob = finish(bm, "pot", M_POT, 0.0, "props")
    bm = bmesh.new()
    for k in range(26):   # leaves: a folded (V-section) blade along an arching curve, tapering to a point
        ang = k * 2.39996
        lift = (1.35, 1.1, 0.8, 0.5)[k % 4]; ln = (1.25, 1.45, 1.55, 1.4)[k % 4]; wd = (0.11, 0.13, 0.15, 0.14)[k % 4]
        dx, dy = math.cos(ang), math.sin(ang)
        px, py = -dy, dx
        prev = None
        segs = 8
        for i in range(segs + 1):
            t = i / segs
            out = ln * t
            up = lift * math.sin(t * math.pi * 0.62) - 0.35 * t * t   # rises, then droops at the tip
            cx, cy, cz = x + dx * (0.05 + out * 0.9), y + dy * (0.05 + out * 0.9), 1.0 + up
            w = wd * (1.0 - t) ** 0.8 + 0.004
            fold = w * 0.5
            row = [bm.verts.new((cx + px * w, cy + py * w, cz + fold)), bm.verts.new((cx, cy, cz)), bm.verts.new((cx - px * w, cy - py * w, cz + fold))]
            if prev:
                bm.faces.new((prev[0], prev[1], row[1], row[0])); bm.faces.new((prev[1], prev[2], row[2], row[1]))
            prev = row
    lf = finish(bm, "leaves", M_PLANT, 0.0, "props")
    sol = lf.modifiers.new("thick", "SOLIDIFY"); sol.thickness = 0.015
ME, MW = frame((14, -6.5), (14, 9)), frame((-14, 9), (-14, -6.5))
console(ME, 11.4, 13.4); console(MW, 2.1, 4.1)
crates(ME, 8.0, 2); crates(MW, 4.9, 2)
crates(frame((11.5, -9), (14, -6.5)), 0.5, 2); crates(frame((-14, -6.5), (-11.5, -9)), 0.5, 2)
for sx in (1, -1):
    bench(sx * 8.2, -8.95)
    plant(sx * 5.4, -7.95)
# ---------------------------------------------------------------- catwalk round the back and sides
inner = floor_poly.buffer(-CAT_W, join_style=2)
deck = floor_poly.difference(inner).difference(sbox(-30, 5.0, 30, 30)).difference(sbox(-5, 0, 5, 30))
for g in (deck.geoms if hasattr(deck, "geoms") else [deck]):
    if g.area > 1: prism(list(g.exterior.coords)[:-1], CAT_Z - 0.45, CAT_Z, M_TRIM, 0.03, "catwalk")
ring = list(inner.exterior.coords)
segs = []
for P, Q in zip(ring[:-1], ring[1:]):
    ln = LineString([P, Q]).intersection(sbox(-30, -30, 30, 5.0))
    if not ln.is_empty and ln.length > 0.3 and not (abs(P[0]) < 5 and P[1] > 0 and abs(Q[0]) < 5): segs.append(list(ln.coords))
for sx in (1, -1): segs.append([(sx * 14, 5.0), (sx * (14 - CAT_W), 5.0)])
for P, Q in segs:
    Ms = frame(P, Q); L = math.dist(P, Q)
    box(Ms, 0, L, -0.08, 0.08, CAT_Z + 1.05, CAT_Z + 1.15, M_RED, 0.0, "catwalk")
    box(Ms, 0, L, -0.05, 0.05, CAT_Z + 0.55, CAT_Z + 0.62, M_TRIM, 0.0, "catwalk")
    box(Ms, 0, L, -0.12, 0.12, CAT_Z - 0.75, CAT_Z - 0.45, M_RED, 0.0, "catwalk")
    k = 0.0
    while k <= L + 0.01:
        box(Ms, k - 0.06, k + 0.06, -0.06, 0.06, CAT_Z, CAT_Z + 1.12, M_TRIM, 0.0, "catwalk"); k += 2.0
    k = 1.0
    while k < L:   # brackets under the deck
        bar(Ms, (k, CAT_Z - 0.45), (k, CAT_Z - 1.8), 0.25, -CAT_W + 0.2, -CAT_W + 0.5, M_METAL, 0.02, "catwalk"); k += 4.0
# ---------------------------------------------------------------- ceiling beams and lights
x = -12.0
while x <= 12.01:
    box(W0, x - 0.35, x + 0.35, -9, 9, H - 1.2, H, M_METAL, 0.06, "ceiling")
    x += 4.0
for x in (-10, -6, -2, 2, 6, 10):
    for y in (-5.5, 0.0, 5.0):
        box(W0, x - 1.1, x + 1.1, y - 0.5, y + 0.5, H - 0.25, H - 0.1, M_WHITE, 0.0, "ceiling")
# ---------------------------------------------------------------- scale figure (1.8 m)
def person(x, y):
    for z0, z1, w in ((0, 0.85, 0.32), (0.85, 1.5, 0.45), (1.55, 1.8, 0.22)):
        box(W0, x - w / 2, x + w / 2, y - 0.14, y + 0.14, z0, z1, M_REDDIM if z1 < 1.6 else M_METAL, 0.06, "props")
person(-4.0, 5.2); person(4.0, 5.2)
# ---------------------------------------------------------------- lights, world, render
sc = bpy.context.scene
sc.world = bpy.data.worlds.new("w"); sc.world.use_nodes = True
sc.world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.004, 0.004, 0.006, 1)
for x, y in ((-7, -3), (7, -3), (0, 3), (-7, 5), (7, 5)):
    ld = bpy.data.lights.new("a", "AREA"); ld.energy = 5000; ld.size = 5; ld.color = (0.9, 0.92, 1.0)
    lo = bpy.data.objects.new("a", ld); lo.location = (x, y, H - 1.5); sc.collection.objects.link(lo); lo.visible_glossy = False
for x, y, z in ((0, 0, 6), (-10, 2, 5), (10, 2, 5)):
    ld = bpy.data.lights.new("r", "POINT"); ld.energy = 50; ld.color = (1.0, 0.15, 0.1); ld.shadow_soft_size = 2
    lo = bpy.data.objects.new("r", ld); lo.location = (x, y, z); sc.collection.objects.link(lo)
sc.render.engine = "CYCLES"; sc.cycles.device = "CPU"; sc.cycles.samples = 16 if FAST else 40
sc.cycles.use_denoising = True; sc.cycles.max_bounces = 4
sc.view_settings.view_transform = "AgX"
try: sc.view_settings.look = "AgX - Medium High Contrast"
except Exception: pass
def cam(name, loc, target, lens=14, ortho=None):
    cd = bpy.data.cameras.new(name); co = bpy.data.objects.new(name, cd); sc.collection.objects.link(co)
    co.location = loc; d = Vector(target) - Vector(loc); co.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()
    if ortho: cd.type = "ORTHO"; cd.ortho_scale = ortho
    else: cd.lens = lens
    cd.clip_end = 500
    return co
def hide(names, on):
    for n in names:
        if n in COLL: COLL[n].hide_render = on
def shot(co, fn, w, h, hidden=()):
    hide(hidden, True); sc.camera = co; sc.render.resolution_x = w; sc.render.resolution_y = h
    sc.render.filepath = os.path.join(OUT, fn); bpy.ops.render.render(write_still=True); hide(hidden, False)
    print("rendered", fn, flush=True)
shot(cam("front", (0, -7.5, 1.8), (0, 9, 7.5), 12), "front.png", 1280, 640)
shot(cam("back", (0, 5.5, 1.8), (0, -9, 7.5), 12), "back.png", 1280, 640)
shot(cam("iso", (30, -34, 32), (0, 1, 4), 36), "iso.png", 1280, 800, ("ceiling", "walls_e0", "walls_e1", "walls_e2", "doors_e0", "doors_e1", "doors_e2"))
shot(cam("plan", (0, 0, 60), (0, 0.001, 0), ortho=34), "plan.png", 1200, 800, ("ceiling", "catwalk"))
# ---------------------------------------------------------------- save + export (modifiers applied)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, "imperium_lift_lobby_WIP_NOT_APPROVED.blend"))
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "imperium_lift_lobby.glb"), export_apply=True, export_lights=False, export_cameras=False)
print("done", flush=True)
