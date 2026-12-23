#!/usr/bin/env python3
"""Imperium Capital v2: build ANY room of the traced decks with the lift-lobby kit (owner, Dec 13: "real rooms don't
look like that" about the bare extruded shells).

Same kit as tools/kit/imperium_lift_lobby_build.py (approved look): wall bands on the Imperium trim sheet, chamfered
pillars with red light strips, warm wall lamps, octagon door frames with light bars, trident banners, ceiling beams and
light panels, tiled floor. Each room type gets its own dressing:
  mech hall  - catwalk round the walls, hazard lanes, crate stacks, consoles, banners
  hub/core   - reactor column (lathed, glowing rings), hazard ring
  lift       - lift platform with a hazard ring and guide rails
  corridor   - ceiling pipe runs and light strips, wall consoles
  pilot room - consoles, benches, crates, banners
Doorways are left open (frames only); the game adds the leaves on the locked doors.
usage: python3 imperium_kit_room.py <deck> [room_id ... | all] [--render]
  -> assets/ships/imperium_capital_v2/<deck>/<room_id>.glb (textures not embedded: the game puts the shared trim on
     by material name) and with --render tools/trace/fleet_imperium_capital/decks_v2/renders/<room_id>.jpg"""
import sys, os, math, json
import bpy, bmesh
from mathutils import Vector, Matrix
from shapely.geometry import Polygon, Point, LineString, box as sbox, shape
from shapely.geometry.polygon import orient
from shapely.ops import unary_union

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "../.."))
PLANS = os.path.join(REPO, "tools/trace/fleet_imperium_capital/decks_v2")
OUT = os.environ.get("HL_KIT_OUT", os.path.join(REPO, "assets/ships/imperium_capital_v2"))   # a staging folder while a long build runs
RENDER = "--render" in sys.argv
ARGS = [a for a in sys.argv[1:] if not a.startswith("--")]
HEIGHT = {"mech": 24.0, "core": 24.0, "lift": 24.0, "hall": 12.0, "pilot": 10.0}
TRIM = os.path.join(HERE, "imperium_trim")
BRIDGE_ROOMS = {"upper2_4"}   # v13.560 (owner: "the bridge needs to look like a bridge"; picked the front room of the command deck, captain's-deck style)
CEILING_BEAMS = True    # v13.551: tapered beams + framed light panels (owner's hangar picture); v13.548 had them off
BANNERS = False      # v13.549 (owner: "remove those flags")
RIB_W = 1.4          # v13.566: hall ribs (pillar and ceiling beam) width
MECH_BAYS = False    # v13.557 (owner: the black frames with red lights "look like doors when they're not ... not necessary")
FLOOR_CLUTTER = False   # v13.559 (owner: "little boxes with the red things all over the ground ... not necessary"): no parking pads, crates or wall consoles in the mech halls
LIGHT_EVERY = 3      # v13.556 (owner: "too many lights on top"): a light panel in every third bay between the beams
FLAT_WALLS = True   # v13.548: each wall is one flat surface (no stacked bands, pillars or light boxes); the game paints the panel art on it   # v13.548: a flat ceiling with the owner's panel art


# ---------------------------------------------------------------- materials (as the lobby)
def mat(name, col, metal=0.8, rough=0.4, emit=None, es=0.0):
    m = bpy.data.materials.get(name)
    if m: return m
    m = bpy.data.materials.new(name); m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*col, 1); b.inputs["Metallic"].default_value = metal; b.inputs["Roughness"].default_value = rough
    if emit:
        b.inputs["Emission Color"].default_value = (*emit, 1); b.inputs["Emission Strength"].default_value = es
    return m


def materials():
    global M_METAL, M_PANEL, M_TRIM, M_DOOR, M_RED, M_WHITE, M_WARM, M_CLOTH, M_EMBLEM, M_YELLOW, M_SCREEN, M_LEATHER, M_STEEL, M_FLOOR, M_HAZ, M_SHEET, M_ORANGE, M_GLASS, M_BSHELL, M_BSCREEN, M_BAMBER, M_VIEW
    M_BSHELL = mat("bridge_shell", (0.2, 0.19, 0.18), 0.6, 0.4)            # v13.560: the bridge consoles (warm grey, his picture)
    M_BSCREEN = mat("bridge_screen", (0.03, 0.12, 0.18), 0.0, 0.3, (0.15, 0.55, 0.8), 0.7)
    global M_CARPET
    M_CARPET = mat("bridge_carpet", (0.05, 0.06, 0.08), 0.0, 0.9)
    M_BAMBER = mat("bridge_amber", (0.6, 0.4, 0.1), 0.0, 0.4, (1.0, 0.55, 0.12), 1.1)
    M_VIEW = mat("viewscreen", (0.01, 0.015, 0.03), 0.0, 0.2, (0.05, 0.08, 0.15), 0.5)
    M_METAL = mat("gunmetal", (0.085, 0.088, 0.095), 0.85, 0.36)
    M_PANEL = mat("panel", (0.05, 0.052, 0.058), 0.75, 0.45)
    M_TRIM = mat("trim", (0.12, 0.12, 0.13), 0.9, 0.3)
    M_DOOR = mat("door", (0.05, 0.05, 0.055), 0.8, 0.42)
    M_RED = mat("red_light", (0.4, 0.0, 0.0), 0.0, 0.5, (1.0, 0.03, 0.02), 5.0)
    M_WHITE = mat("ceiling_light", (0.9, 0.9, 0.9), 0.0, 0.5, (0.85, 0.9, 1.0), 12.0)
    M_WARM = mat("warm_lamp", (0.9, 0.6, 0.3), 0.0, 0.5, (1.0, 0.55, 0.25), 9.0)
    M_CLOTH = mat("banner", (0.28, 0.01, 0.015), 0.0, 0.85)
    M_EMBLEM = mat("trident", (0.9, 0.05, 0.03), 0.0, 0.4, (1.0, 0.06, 0.03), 6.0)
    M_YELLOW = mat("yellow", (0.85, 0.55, 0.02), 0.0, 0.5)
    M_SCREEN = mat("screen", (0.5, 0.02, 0.05), 0.0, 0.3, (1.0, 0.1, 0.15), 1.6)
    M_LEATHER = mat("seat", (0.02, 0.02, 0.02), 0.0, 0.35)
    M_STEEL = mat("steel", (0.5, 0.5, 0.52), 1.0, 0.2)
    M_ORANGE = mat("reactor_glow", (1.0, 0.35, 0.05), 0.0, 0.4, (1.0, 0.35, 0.05), 14.0)
    M_GLASS = mat("reactor_glass", (0.3, 0.05, 0.02), 0.2, 0.1, (1.0, 0.25, 0.05), 3.0)
    m = bpy.data.materials.get("floor_tiles")
    if not m:
        m = bpy.data.materials.new("floor_tiles"); m.use_nodes = True; nt = m.node_tree
        b = nt.nodes["Principled BSDF"]; b.inputs["Metallic"].default_value = 0.5; b.inputs["Roughness"].default_value = 0.16
        tc = nt.nodes.new("ShaderNodeTexCoord"); br = nt.nodes.new("ShaderNodeTexBrick")
        br.offset = 0.0; br.inputs["Scale"].default_value = 1.0; br.inputs["Mortar Size"].default_value = 0.02
        br.inputs["Brick Width"].default_value = 2.0; br.inputs["Row Height"].default_value = 2.0
        br.inputs["Color1"].default_value = (0.03, 0.03, 0.035, 1); br.inputs["Color2"].default_value = (0.045, 0.045, 0.05, 1)
        br.inputs["Mortar"].default_value = (0.11, 0.11, 0.12, 1)
        nt.links.new(tc.outputs["Object"], br.inputs["Vector"]); nt.links.new(br.outputs["Color"], b.inputs["Base Color"])
    M_FLOOR = m
    m = bpy.data.materials.get("hazard")
    if not m:
        m = bpy.data.materials.new("hazard"); m.use_nodes = True; nt = m.node_tree
        b = nt.nodes["Principled BSDF"]; b.inputs["Roughness"].default_value = 0.4
        tc = nt.nodes.new("ShaderNodeTexCoord"); mp = nt.nodes.new("ShaderNodeMapping"); mp.inputs["Rotation"].default_value[2] = math.radians(45)
        wv = nt.nodes.new("ShaderNodeTexWave"); wv.inputs["Scale"].default_value = 0.9; wv.inputs["Distortion"].default_value = 0.0; wv.wave_profile = "SAW"
        cr = nt.nodes.new("ShaderNodeValToRGB"); cr.color_ramp.interpolation = "CONSTANT"
        cr.color_ramp.elements[0].color = (0.85, 0.55, 0.02, 1); cr.color_ramp.elements[1].position = 0.5; cr.color_ramp.elements[1].color = (0.02, 0.02, 0.02, 1)
        nt.links.new(tc.outputs["Object"], mp.inputs["Vector"]); nt.links.new(mp.outputs["Vector"], wv.inputs["Vector"])
        nt.links.new(wv.outputs["Fac"], cr.inputs["Fac"]); nt.links.new(cr.outputs["Color"], b.inputs["Base Color"])
    M_HAZ = m
    m = bpy.data.materials.get("imperium_trim")
    if not m:
        m = bpy.data.materials.new("imperium_trim"); m.use_nodes = True; nt = m.node_tree
        b = nt.nodes["Principled BSDF"]; b.inputs["Metallic"].default_value = 0.55; b.inputs["Roughness"].default_value = 0.42
        ci = nt.nodes.new("ShaderNodeTexImage"); ci.image = bpy.data.images.load(os.path.join(TRIM, "imperium_trim_color.png"), check_existing=True)
        ni = nt.nodes.new("ShaderNodeTexImage"); ni.image = bpy.data.images.load(os.path.join(TRIM, "imperium_trim_normal.png"), check_existing=True)
        ni.image.colorspace_settings.name = "Non-Color"
        nm = nt.nodes.new("ShaderNodeNormalMap")
        nt.links.new(ci.outputs["Color"], b.inputs["Base Color"]); nt.links.new(ni.outputs["Color"], nm.inputs["Color"]); nt.links.new(nm.outputs["Normal"], b.inputs["Normal"])
    M_SHEET = m


TR_PANEL = [(248, 2, 417, 245), (417, 2, 586, 245), (2, 2, 245, 245)]
TR_VENT = (2, 254, 500, 333); TR_CLAMP = (2, 838, 876, 876); TR_DARK = (300, 840, 310, 850)


def uv_box(ob, M, a0, a1, z0, z1, rect, tile=None):
    """room-facing face -> rect on the trim sheet (repeated every `tile` metres along the wall), other faces dark"""
    me = ob.data; uvl = me.uv_layers.new(name="UVMap"); Mi = M.inverted(); nloc = Vector(M.col[1][:3])
    def uv(rc, fu, fv): return ((rc[0] + (rc[2] - rc[0]) * fu) / 878.0, 1.0 - (rc[3] - (rc[3] - rc[1]) * fv) / 878.0)
    for f in me.polygons:
        front = f.normal.dot(nloc) > 0.9
        for li in f.loop_indices:
            co = Mi @ me.vertices[me.loops[li].vertex_index].co
            fu = (co.x - a0) / max(1e-6, a1 - a0); fv = (co.z - z0) / max(1e-6, z1 - z0)
            uvl.data[li].uv = uv(rect, fu, fv) if front else uv(TR_DARK, 0.5, 0.5)


def uv_arc(ob, M, s0, H):
    """v13.548: UV = (distance along the whole outline, height) / room height, so the panel art runs on round a curve
    without a jump at each piece (the game's panel shader reads it on the room models)"""
    me = ob.data; uvl = me.uv_layers.new(name="UVMap"); Mi = M.inverted()
    for f in me.polygons:
        for li in f.loop_indices:
            co = Mi @ me.vertices[me.loops[li].vertex_index].co
            uvl.data[li].uv = ((s0 + co.x) / H, co.z / H)


# ---------------------------------------------------------------- geometry helpers (as the lobby)
COLL = {}
def coll(name):
    if name not in COLL:
        c = bpy.data.collections.new(name); bpy.context.scene.collection.children.link(c); COLL[name] = c
    return COLL[name]


def finish(bm, name, m, bevel, cname):
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    ob = bpy.data.objects.new(name, me); coll(cname).objects.link(ob); ob.data.materials.append(m)
    if bevel > 0:
        md = ob.modifiers.new("bev", "BEVEL"); md.width = bevel; md.segments = 1; md.limit_method = "ANGLE"
    return ob


def box(M, a0, a1, d0, d1, z0, z1, m, bevel=0.03, cname="walls"):
    bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1.0)
    S = Matrix.Diagonal((max(1e-3, abs(a1 - a0)), max(1e-3, abs(d1 - d0)), max(1e-3, abs(z1 - z0)), 1))
    T = Matrix.Translation(((a0 + a1) / 2, (d0 + d1) / 2, (z0 + z1) / 2))
    bmesh.ops.transform(bm, matrix=M @ T @ S, verts=bm.verts)
    return finish(bm, "box", m, bevel, cname)


def bar(M, P, Q, t, d0, d1, m, bevel=0.03, cname="walls"):
    L = math.hypot(Q[0] - P[0], Q[1] - P[1]); ang = math.atan2(Q[1] - P[1], Q[0] - P[0])
    cx, cz = (P[0] + Q[0]) / 2, (P[1] + Q[1]) / 2
    bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1.0)
    S = Matrix.Diagonal((max(1e-3, L), abs(d1 - d0), t, 1))
    bmesh.ops.transform(bm, matrix=M @ Matrix.Translation((cx, (d0 + d1) / 2, cz)) @ Matrix.Rotation(-ang, 4, "Y") @ S, verts=bm.verts)
    return finish(bm, "bar", m, bevel, cname)


def prism(poly, z0, z1, m, bevel=0.03, cname="floor", M=None, plane="xy"):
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


def slab(poly, z0, z1, m, cname):
    """a shapely polygon (with holes) as a flat slab, triangulated by bmesh"""
    bm = bmesh.new()
    rings = [poly.exterior] + list(poly.interiors)
    edges = []
    for r in rings:
        vs = [bm.verts.new((x, y, z1)) for x, y in list(r.coords)[:-1]]
        for a, b in zip(vs, vs[1:] + vs[:1]): edges.append(bm.edges.new((a, b)))
    bmesh.ops.triangle_fill(bm, use_beauty=True, use_dissolve=False, edges=edges)
    # drop faces that fill the holes
    for f in list(bm.faces):
        c = f.calc_center_median()
        if not poly.buffer(0.01).contains(Point(c.x, c.y)): bm.faces.remove(f)
    bm.normal_update()
    for f in bm.faces:
        if f.normal.z < 0: f.normal_flip()
    if z1 - z0 > 0:
        ext = bmesh.ops.extrude_face_region(bm, geom=list(bm.faces))
        bmesh.ops.translate(bm, vec=Vector((0, 0, z0 - z1)), verts=[e for e in ext["geom"] if isinstance(e, bmesh.types.BMVert)])
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    elif z1 < z0:   # v13.548: a ceiling (z1 under z0) is one sheet that faces DOWN into the room (it faced up: unseen, a black sky)
        for f in bm.faces: f.normal_flip()
    return finish(bm, "slab", m, 0.0, cname)


def tbeam(M, a0, a1, wtop, wbot, z_top, depth, m, cname="beams"):
    """v13.551 (owner's hangar picture): a ceiling beam with a tapered section, wide where it meets the ceiling and
    narrower underneath, running a0..a1 along M's x"""
    bm = bmesh.new(); V = []
    for a in (a0, a1):
        for d, z in ((-wtop / 2, z_top), (wtop / 2, z_top), (wbot / 2, z_top - depth), (-wbot / 2, z_top - depth)):
            V.append(bm.verts.new(M @ Vector((a, d, z))))
    for f in ((0, 1, 2, 3), (7, 6, 5, 4), (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0)):
        bm.faces.new([V[i] for i in f])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return finish(bm, "beam", m, 0.04, cname)


def frame(p0, p1):
    u = (Vector((p1[0], p1[1], 0)) - Vector((p0[0], p0[1], 0))).normalized(); n = Vector((-u.y, u.x, 0))
    M = Matrix.Identity(4)
    M.col[0][:3] = u; M.col[1][:3] = n; M.col[2][:3] = (0, 0, 1); M.col[3][:3] = (p0[0], p0[1], 0)
    return M


# ---------------------------------------------------------------- kit pieces
def door_frame(M, c, w, h, kind):
    """open doorway: octagon frame, hazard foot (mech), light bar above, red side strips (as the lobby, no leaves)"""
    a0, a1 = c - w / 2, c + w / 2
    if kind != "pilot":
        n = max(2, int(w / 0.8))
        for i in range(n):
            if i % 2 == 0: box(M, a0 + i * w / n, a0 + (i + 1) * w / n, 0.0, 0.6, 0.0, 0.03, M_YELLOW, 0.0, "doors")
    t = 0.7 if kind != "pilot" else 0.45
    ch = 0.0   # v13.558 (owner: "a very nice square" opening): square frame, no cut corners
    pts = [(a0 - t / 2, 0), (a0 - t / 2, h + t / 2), (a1 + t / 2, h + t / 2), (a1 + t / 2, 0)]
    if ch == 0.0:   # v13.558: a square frame: two jambs and a lintel meeting cleanly, the opening exactly w x h
        for x0, x1 in ((a0 - t, a0), (a1, a1 + t)): box(M, x0, x1, -0.3, 0.55, 0.0, h + t, M_METAL, 0.04, "doors")
        box(M, a0 - t, a1 + t, -0.3, 0.55, h, h + t, M_METAL, 0.04, "doors")
    else:
        for P, Q in zip(pts[:-1], pts[1:]): bar(M, P, Q, t, -0.3, 0.55, M_METAL, 0.08, "doors")
        for P, Q in zip(pts[:-1], pts[1:]): bar(M, P, Q, t * 0.35, 0.55, 0.62, M_TRIM, 0.02, "doors")
    box(M, c - w * 0.15, c + w * 0.15, 0.0, 0.45, h + t + 0.25, h + t + 0.5, M_RED, 0.02, "doors")
    for s in (a0 - t - 0.35, a1 + t + 0.15):
        box(M, s, s + 0.2, 0.0, 0.25, h * 0.15, h * 0.75, M_RED, 0.0, "doors")
    return h + t + 0.6


def banner(Mw, a, z_top, z_bot, d=0.45, w=1.8):
    s = max(1.0, (z_top - z_bot) / 8.2)
    w *= s
    prism([(a - w / 2, z_top), (a + w / 2, z_top), (a + w / 2, z_bot), (a, z_bot + 1.0 * s), (a - w / 2, z_bot)], d, d + 0.08, M_CLOTH, 0.0, "props", Mw, "az")
    box(Mw, a - w / 2 - 0.1, a + w / 2 + 0.1, d - 0.05, d + 0.25, z_top, z_top + 0.3 * s, M_TRIM, 0.03, "props")
    c = a; zb = z_bot + 2.0 * s; zt = z_top - 1.4 * s; zx = zb + (zt - zb) * 0.6
    for P, Q, t in [((c, zb), (c, zt), 0.16), ((c - 0.45 * s, zx), (c + 0.45 * s, zx), 0.14), ((c - 0.45 * s, zx), (c - 0.5 * s, zt - 0.4 * s), 0.12),
                    ((c + 0.45 * s, zx), (c + 0.5 * s, zt - 0.4 * s), 0.12), ((c - 0.5 * s, zt - 0.4 * s), (c - 0.62 * s, zt - 0.1 * s), 0.1),
                    ((c + 0.5 * s, zt - 0.4 * s), (c + 0.62 * s, zt - 0.1 * s), 0.1)]:
        bar(Mw, P, Q, t * s, d + 0.08, d + 0.12, M_EMBLEM, 0.0, "props")


def console(Mc, a0, a1, d0=0.45, deep=1.15, top=1.4, wall_screen=True):
    Mr = Mc @ Matrix.Rotation(math.radians(90), 4, "Z")
    d1 = d0 + deep
    prism([(d0, 0), (d1, 0), (d1, top * 0.68), (d1 - 0.35, top), (d0, top)], -a1, -a0, M_METAL, 0.05, "props", Mr, "az")
    bar(Mr, (d1 - 0.33, top - 0.02), (d1 - 0.02, top * 0.7), 0.03, -a1 + 0.1, -a0 - 0.1, M_SCREEN, 0.0, "props")
    box(Mc, a0, a1, d0, d1 + 0.02, 0.15, 0.25, M_RED, 0.0, "props")
    if wall_screen:
        box(Mc, a0 + 0.1, a1 - 0.1, d0 - 0.03, d0 + 0.05, top + 0.3, top + 1.0, M_SCREEN, 0.02, "props")


def crates(Mw, a, n=2, d0=0.45, size=1.25):
    Mc = Mw @ Matrix.Translation((a, d0, 0))
    k_ = size / 1.25
    for k in range(n):
        for lvl in range(2 if k == 0 else 1):
            aa = k * 1.35 * k_
            box(Mc, aa, aa + size, 0, 1.1 * k_, lvl * 1.05 * k_, (lvl * 1.05 + 1.0) * k_, M_METAL, 0.05, "props")
            box(Mc, aa + 0.1 * k_, aa + 1.15 * k_, 1.1 * k_, 1.14 * k_, (lvl * 1.05 + 0.45) * k_, (lvl * 1.05 + 0.55) * k_, M_RED, 0.0, "props")
            box(Mc, aa - 0.02, aa + size + 0.02, -0.02, 1.12 * k_, (lvl * 1.05 + 0.9) * k_, (lvl * 1.05 + 0.98) * k_, M_TRIM, 0.02, "props")


def bench(Mw, a, d0=0.4):
    Mc = Mw @ Matrix.Translation((a, d0, 0))
    box(Mc, -2.0, 2.0, 0.2, 0.75, 0.42, 0.55, M_LEATHER, 0.06, "props")
    box(Mc, -2.0, 2.0, 0.15, 0.3, 0.55, 1.1, M_LEATHER, 0.06, "props")
    box(Mc, -2.0, 2.0, 0.6, 0.75, 0.36, 0.42, M_RED, 0.0, "props")
    for k in range(4):
        sx0 = -2.0 + k * 1.0
        box(Mc, sx0 + 0.04, sx0 + 0.96, 0.25, 0.72, 0.55, 0.66, M_LEATHER, 0.08, "props")
        box(Mc, sx0 + 0.1, sx0 + 0.9, 0.2, 0.26, 0.75, 1.05, M_RED, 0.0, "props")
    for lx in (-1.7, 0, 1.7): box(Mc, lx - 0.08, lx + 0.08, 0.3, 0.6, 0, 0.42, M_TRIM, 0.02, "props")


def mech_bay(M, a, H, w=12.0):
    """a mech service gantry against the wall: two chamfered uprights, a top arm with lamps, service platforms with
    rails at two heights, a hazard pad in front"""
    hgt = min(H - 3.0, 17.0); dep = 6.5
    for s in (a - w / 2, a + w / 2):
        prism([(s - 0.6, 0), (s + 0.6, 0), (s + 0.6, hgt - 1.0), (s, hgt), (s - 0.6, hgt - 1.0)], 0.4, 1.6, M_METAL, 0.08, "props", M, "az")
        box(M, s - 0.1, s + 0.1, 1.6, 1.68, 2.0, hgt - 2.5, M_RED, 0.0, "props")
    box(M, a - w / 2 - 0.6, a + w / 2 + 0.6, 0.4, dep, hgt - 1.2, hgt, M_METAL, 0.06, "props")
    box(M, a - w / 2 + 0.5, a + w / 2 - 0.5, dep - 0.4, dep, hgt - 1.6, hgt - 1.2, M_TRIM, 0.02, "props")
    for k in range(3):
        box(M, a - w / 3 + k * w / 3 - 0.7, a - w / 3 + k * w / 3 + 0.7, 2.0, 3.0, hgt - 1.35, hgt - 1.25, M_WARM, 0.0, "props")
    for z in (hgt * 0.38, hgt * 0.7):
        for s, e in ((a - w / 2 - 0.6, a - w / 2 + 1.6), (a + w / 2 - 1.6, a + w / 2 + 0.6)):
            box(M, s, e, 0.4, dep - 0.5, z - 0.3, z, M_TRIM, 0.03, "props")
            box(M, s, e, dep - 0.6, dep - 0.5, z, z + 1.1, M_RED, 0.0, "props")
    pad = [(a - w / 2, dep), (a + w / 2, dep), (a + w / 2, dep + 1.0), (a - w / 2, dep + 1.0)]
    pts = [tuple((M @ Vector((x, y, 0)))[:2]) for x, y in pad]
    prism(pts, 0.0, 0.02, M_HAZ, 0.0, "floor")


def bridge_console(M):
    """v13.560: a bridge station from the owner's prop sheet: two side legs, a sloped desk with an inset screen, an
    upright monitor on a neck at the back, a kick plate; M's origin at the desk front centre, +y away from the crew"""
    Mr = M @ Matrix.Rotation(math.radians(90), 4, "Z")
    for x0, x1 in ((-1.25, -0.95), (0.95, 1.25)):   # the legs: a side profile with a toe and a slope
        prism([(0.0, 0), (1.0, 0), (1.0, 0.9), (0.85, 1.05), (0.15, 0.85), (0.0, 0.85)], x0, x1, M_BSHELL, 0.03, "props", Mr, "az")
    prism([(0.0, 0.72), (1.0, 0.95), (1.0, 1.05), (0.0, 0.82)], -1.25, 1.25, M_BSHELL, 0.03, "props", Mr, "az")   # sloped desk
    bar(Mr, (0.1, 0.84), (0.9, 1.03), 0.02, -1.1, 1.1, M_BSCREEN, 0.0, "props")
    box(M, -0.95, 0.95, 0.85, 0.95, 0.05, 0.7, M_TRIM, 0.02, "props")   # kick plate between the legs
    box(M, -0.08, 0.08, 0.95, 1.05, 1.0, 1.35, M_TRIM, 0.02, "props")    # monitor neck
    box(M, -0.85, 0.85, 0.95, 1.05, 1.35, 2.05, M_BSHELL, 0.03, "props")
    box(M, -0.78, 0.78, 0.93, 0.95, 1.42, 1.98, M_BSCREEN, 0.0, "props")
    box(M, -1.2, 1.2, -0.02, 0.02, 0.76, 0.8, M_BAMBER, 0.0, "props")   # amber edge light


def bridge_chair(M, big=False):
    """a bridge seat: a pedestal, a sculpted seat and a tall back (side profile pulled across), arm rests"""
    k = 1.2 if big else 1.0; Mr = M @ Matrix.Rotation(math.radians(90), 4, "Z")
    lathe([(0.35 * k, 0.0), (0.35 * k, 0.06), (0.12 * k, 0.12), (0.1 * k, 0.4)], M.translation.x, M.translation.y, M_TRIM, "props", 16)
    prism([(-0.3 * k, 0.4), (0.3 * k, 0.4), (0.32 * k, 0.5), (-0.28 * k, 0.55), (-0.38 * k, 1.35 * k), (-0.48 * k, 1.35 * k), (-0.42 * k, 0.45)],
          -0.3 * k, 0.3 * k, M_LEATHER, 0.03, "props", Mr, "az")
    for sx in (-1, 1):
        box(M, sx * 0.3 * k - 0.05, sx * 0.3 * k + 0.05, -0.25 * k, 0.25 * k, 0.6, 0.68, M_BSHELL, 0.02, "props")


BW_H = 4.4                 # v13.563: the bridge wall picture's height in metres (its desk then sits at about 1 m)
BW_SCREENS = (0.37, 0.80)  # the part of that picture (bottom, top) that is just its screens
BW_CAB = (0.02, 0.19)      # its lower cabinet panels, and BW_CAB_H their height on a plain wall
BW_CAB_H = 1.3
BW_VENT = (0.81, 0.98)     # its vented top panels, stacked in rows BW_VENT_H high on a plain wall
BW_VENT_H = 1.7
BW_STATION_HALF = math.radians(16)   # each of the two console arcs (port and starboard, toward the front)


def art_band(M, L, s0, z0, z1, v0, v1):
    """v13.563: a strip of the bridge wall picture on a ring piece, z0..z1, using the picture's rows v0..v1; along the
    ring the picture keeps its own shape (3 panels = 1.5 x its height)"""
    ob = box(M, 0.0, L, 0.0, 0.02, z0, z1, M_BSHELL, 0.0, "bridgewall")
    span = 1.5 * (z1 - z0) / max(1e-6, v1 - v0)
    me = ob.data; uvl = me.uv_layers.new(name="UVMap"); Mi = M.inverted()
    for f in me.polygons:
        for li in f.loop_indices:
            co = Mi @ me.vertices[me.loops[li].vertex_index].co
            uvl.data[li].uv = ((s0 + max(0.0, min(L, co.x))) / span, v0 + (v1 - v0) * (co.z - z0) / (z1 - z0))
    return ob


def rib_pillar(p, u, H, bd):
    """v13.566 (docs/INTERIOR_STYLE_GUIDE.md: ribs, leaning walls): one side of a hall rib at wall point p, u pointing
    into the hall: a wide equipment foot, an angled knee, a slim shaft with a light slot, a chamfer out to the ceiling
    beam. The foot is its own solid piece ("props"); the rest is "ribs" (no collision, so the lane stays clear)."""
    M = Matrix(((u.y, u.x, 0, p[0]), (-u.x, u.y, 0, p[1]), (0, 0, 1, 0), (0, 0, 0, 1)))   # +y into the hall
    Mr = M @ Matrix.Rotation(math.radians(90), 4, "Z")
    W = RIB_W / 2
    prism([(0.0, 0.0), (1.7, 0.0), (1.7, 0.9), (0.8, 2.6), (0.0, 2.6)], -W, W, M_METAL, 0.04, "props", Mr, "az")
    prism([(0.0, 2.6), (0.8, 2.6), (0.8, H - 3.4), (2.4, H - bd), (2.4, H), (0.0, H)], -W, W, M_METAL, 0.04, "ribs", Mr, "az")
    box(M, -0.09, 0.09, 0.8, 0.84, 3.1, H - 3.9, M_BAMBER, 0.0, "trim")          # the light slot in the shaft
    box(M, -W + 0.12, W - 0.12, 1.7, 1.74, 0.25, 0.7, M_PANEL, 0.0, "trim")      # a dark vent on the foot


def disc_uv(ob, C, R):
    """v13.562: a round picture laid flat on a round part: the picture's circle on the part's circle"""
    me = ob.data; uvl = me.uv_layers.new(name="UVMap")
    for f in me.polygons:
        for li in f.loop_indices:
            co = me.vertices[me.loops[li].vertex_index].co
            uvl.data[li].uv = ((co.x - C.x) / (2 * R) + 0.5, (co.y - C.y) / (2 * R) + 0.5)
    return ob


def bridge(poly, H):
    """v13.561 (owner: "the bridge image I gave you looks more round"): a ROUND bridge inside the room, after his
    picture: a ring wall of wraparound consoles and screens with amber light lines, a big viewscreen in its front,
    an inner ring of stations round two captain's chairs, a dark round ceiling with rings of light and a glowing well.
    The ring wall is cut into short pieces (each its own solid box in the game) with a gap at every doorway."""
    from shapely.ops import polylabel
    pole = polylabel(poly, tolerance=0.5); C = Vector((pole.x, pole.y, 0))
    R = min(poly.exterior.distance(pole) - 0.6, 24.0)
    fwd = math.pi / 2   # the ship's front is the high-y side (kit y = -plan y)
    # doorway directions (gaps in the ring)
    gaps = []
    for o in OPENINGS:
        ox, oy = o[0], -o[1]
        ang = math.atan2(oy - C.y, ox - C.x); half = math.asin(min(0.95, (o[4] / 2 + 0.5) / R))
        gaps.append((ang, half))
    def in_gap(a):
        for g, h in gaps:
            if abs((a - g + math.pi) % (2 * math.pi) - math.pi) < h: return True
        return False
    seg = 64; da = 2 * math.pi / seg
    T = 0.5   # ring wall thickness
    for i in range(seg):
        a0 = i * da; a1 = a0 + da; am = a0 + da / 2
        p0 = (C.x + R * math.cos(a0), C.y + R * math.sin(a0)); p1 = (C.x + R * math.cos(a1), C.y + R * math.sin(a1))
        M = frame(p0, p1); L = math.dist(p0, p1)
        if not poly.contains(Point((p0[0] + p1[0]) / 2, (p0[1] + p1[1]) / 2)): continue
        nrm = Vector((C.x, C.y, 0)) - Vector(((p0[0] + p1[0]) / 2, (p0[1] + p1[1]) / 2, 0))
        if (M.col[1].xyz).dot(nrm) < 0: M = frame(p1, p0)   # +y into the round room
        if in_gap(am):   # a doorway through the ring: open below, a lintel over it (not solid: the way stays clear)
            box(M, -0.01, L + 0.01, -T, 0.0, 4.6, H, M_BSHELL, 0.0, "trim")
            z = 4.6
            while z < H - 0.05:   # plain vented panels over the doorway
                z1 = min(H, z + BW_VENT_H)
                art_band(M, L, R * a0, z, z1, BW_VENT[0], BW_VENT[0] + (BW_VENT[1] - BW_VENT[0]) * (z1 - z) / BW_VENT_H)
                z = z1
            box(M, -0.01, L + 0.01, 0.0, 0.06, 4.6, 4.72, M_BAMBER, 0.0, "trim")
            continue
        front = abs((am - fwd + math.pi) % (2 * math.pi) - math.pi) < math.radians(32)
        box(M, -0.01, L + 0.01, -T, 0.0, 0.0, H, M_BSHELL, 0.0, "props")   # the ring wall piece (its own solid box)
        # v13.563 (owner: "scale it correctly"): his bridge wall art at people size: the whole picture (desk at ~1 m)
        # from the floor to BW_H, and above it a second row of just its screens up to the ceiling
        # v13.564 (owner: "some panels should not be screens ... a couple screens, and that's it"): his console
        # picture (with its screens) only on two station arcs; the rest of the ring is plain panelling from the same
        # picture (its lower cabinets, then rows of its vented top panels up to the ceiling)
        sta = any(abs((am - (fwd + side) + math.pi) % (2 * math.pi) - math.pi) < BW_STATION_HALF for side in (math.radians(78), -math.radians(78)))
        if sta:
            art_band(M, L, R * a0, 0.0, BW_H, 0.0, 1.0)
            z = BW_H
        else:
            art_band(M, L, R * a0, 0.0, BW_CAB_H, BW_CAB[0], BW_CAB[1])
            z = BW_CAB_H
        while z < H - 0.05:
            z1 = min(H, z + BW_VENT_H)
            art_band(M, L, R * a0, z, z1, BW_VENT[0], BW_VENT[0] + (BW_VENT[1] - BW_VENT[0]) * (z1 - z) / BW_VENT_H)
            z = z1
    # the viewscreen: a curved band of panels in the front arc, high (the doorway under it stays clear)
    k = 0
    for i in range(seg):
        a0 = i * da; a1 = a0 + da; am = a0 + da / 2
        if abs((am - fwd + math.pi) % (2 * math.pi) - math.pi) >= math.radians(32): continue
        r = R - 0.08
        p0 = (C.x + r * math.cos(a0), C.y + r * math.sin(a0)); p1 = (C.x + r * math.cos(a1), C.y + r * math.sin(a1))
        M = frame(p0, p1); L = math.dist(p0, p1)
        if (M.col[1].xyz).dot(Vector((C.x - p0[0], C.y - p0[1], 0))) < 0: M = frame(p1, p0)
        box(M, -0.01, L + 0.01, 0.0, 0.06, 4.8, H - 1.2, M_VIEW, 0.0, "viewscreen")
        box(M, -0.01, L + 0.01, 0.0, 0.12, 4.5, 4.8, M_BSHELL, 0.0, "trim")
        box(M, -0.01, L + 0.01, 0.0, 0.12, H - 1.2, H - 0.95, M_BSHELL, 0.0, "trim")
    # inner ring of stations round the middle, facing in to the captain (aisle front and back)
    ri = R * 0.55
    nst = max(6, int(2 * math.pi * ri / 3.6))
    for i in range(nst):
        ang = 2 * math.pi * (i + 0.5) / nst
        d = abs((ang - fwd + math.pi) % (2 * math.pi) - math.pi)
        if d < math.radians(26) or d > math.radians(160) or in_gap(ang): continue
        c = Vector((C.x + ri * math.cos(ang), C.y + ri * math.sin(ang), 0))
        to_c = (C - c).normalized()
        rot = Matrix(((to_c.y, to_c.x, 0, 0), (-to_c.x, to_c.y, 0, 0), (0, 0, 1, 0), (0, 0, 0, 1)))
        Mc = Matrix.Translation(c) @ rot
        bridge_console(Mc)
        bridge_chair(Mc @ Matrix.Translation((0, -0.8, 0)) @ Matrix.Rotation(math.pi, 4, "Z"))
    disc_uv(lathe([(R, 0.03), (0.0, 0.03)], C.x, C.y, M_CARPET, "carpet", 64), C, R)   # the round floor (the owner's floor art, by UV)
    # the middle: a low round dais, two captain's chairs facing the screen, a small holo table in front
    lathe([(4.2, 0.0), (4.2, 0.18), (4.0, 0.22), (0.0, 0.22)], C.x, C.y, M_BSHELL, "props", 48)
    lathe([(4.22, 0.14), (4.22, 0.18)], C.x, C.y, M_BAMBER, "props", 48)
    for sx in (-1.4, 1.4):
        bridge_chair(Matrix.Translation((C.x + sx, C.y - 0.8, 0.22)) @ Matrix.Rotation(math.pi, 4, "Z"), big=True)
    lathe([(0.7, 0.22), (0.45, 0.4), (0.35, 0.85), (1.1, 0.9), (1.1, 1.0), (0.0, 1.0)], C.x, C.y + 2.6, M_BSHELL, "props", 32)
    lathe([(1.0, 1.01), (0.0, 1.01)], C.x, C.y + 2.6, M_BSCREEN, "props", 32)
    # the ceiling: a dark round disc, rings of amber light, a glowing well in the middle (his picture)
    disc_uv(lathe([(0.0, H - 0.06), (R + T, H - 0.06)], C.x, C.y, M_PANEL, "dome", 64), C, R + T)   # the game lays the owner's round ceiling art on it   # (inner to outer: faces down into the room)
    # (v13.562: the rings of light and the glowing well are in the owner's ceiling art now)


def table_island(x, y):
    """crew table: a slab top on a chamfered pedestal, red edge light, two benches"""
    Mc = Matrix.Translation((x, y, 0))
    box(Mc, -2.4, 2.4, -0.7, 0.7, 0.72, 0.8, M_METAL, 0.03, "props")
    box(Mc, -2.3, 2.3, -0.72, -0.68, 0.74, 0.78, M_RED, 0.0, "props")
    box(Mc, -2.3, 2.3, 0.68, 0.72, 0.74, 0.78, M_RED, 0.0, "props")
    prism([(-0.4, 0), (0.4, 0), (0.25, 0.72), (-0.25, 0.72)], -1.8, 1.8, M_TRIM, 0.02, "props", Mc @ Matrix.Rotation(math.radians(90), 4, "Z"), "az")
    for sy in (-1, 1):
        box(Mc, -2.2, 2.2, sy * 1.3 - 0.25, sy * 1.3 + 0.25, 0.4, 0.48, M_LEATHER, 0.03, "props")
        box(Mc, -2.0, 2.0, sy * 1.3 - 0.12, sy * 1.3 + 0.12, 0.0, 0.4, M_TRIM, 0.0, "props")
        box(Mc, -2.2, 2.2, sy * 1.3 - 0.27, sy * 1.3 + 0.27, 0.05, 0.08, M_RED, 0.0, "props")


def console_island(x, y):
    """back-to-back sloped consoles round a screen column"""
    M = Matrix.Translation((x, y, 0))
    console(M, -2.0, 2.0, 0.15, 1.1, 1.2, False)
    console(M @ Matrix.Rotation(math.radians(180), 4, "Z"), -2.0, 2.0, 0.15, 1.1, 1.2, False)
    prism([(-0.3, 0), (0.3, 0), (0.3, 3.2), (-0.3, 3.2)], -0.3, 0.3, M_METAL, 0.04, "props", M, "az")
    box(M, -1.4, 1.4, -0.12, 0.12, 2.0, 3.0, M_SCREEN, 0.02, "props")


def lathe(prof, cx, cy, m, cname, n=32):
    bm = bmesh.new()
    rings = [[bm.verts.new((r * math.cos(2 * math.pi * k / n) + cx, r * math.sin(2 * math.pi * k / n) + cy, z)) for k in range(n)] for r, z in prof]
    for r0, r1 in zip(rings[:-1], rings[1:]):
        for k in range(n): bm.faces.new((r0[k], r0[(k + 1) % n], r1[(k + 1) % n], r1[k]))
    bm.normal_update()
    return finish(bm, "lathe", m, 0.0, cname)


# ---------------------------------------------------------------- one room
def _round_steps(pts, short=8.0, min_run=2, passes=6):
    """v13.546 (owner: "if there's so many stair steps, it needs to come into a round part ... if there is a part that
    does come to a corner, then it comes to a corner"): a run of >= min_run short edges (a staircase) becomes one smooth
    curve through it; long edges and the corners between them stay as they are"""
    n = len(pts)
    if n < 6: return pts
    L = [math.dist(pts[i], pts[(i + 1) % n]) for i in range(n)]
    sh = [l < short for l in L]
    if all(sh): return pts
    k0 = next(i for i in range(n) if not sh[i])   # start on a long edge so runs don't wrap
    order = [(k0 + 1 + i) % n for i in range(n)]
    out, run = [], []
    def flush():
        if len(run) >= min_run:
            seg = [pts[run[0]]] + [pts[(j + 1) % n] for j in run]
            P = [list(q) for q in seg]
            for _ in range(passes):   # smooth the inside points (the run's two ends stay put)
                P = [P[0]] + [[(P[i - 1][0] + 2 * P[i][0] + P[i + 1][0]) / 4, (P[i - 1][1] + 2 * P[i][1] + P[i + 1][1]) / 4] for i in range(1, len(P) - 1)] + [P[-1]]
            # resample the curve at ~1.5 m so it stays round
            C = [P[0]]
            for a, b in zip(P, P[1:]):
                m = max(1, int(math.dist(a, b) / 1.5))
                C += [[a[0] + (b[0] - a[0]) * t / m, a[1] + (b[1] - a[1]) * t / m] for t in range(1, m + 1)]
            out.extend([tuple(c) for c in C[:-1]])
        else:
            out.extend([pts[j] for j in run])
    for i in order:
        if sh[i]:
            run.append(i)
        else:
            flush(); run.clear()
            out.append(pts[i])
    flush()
    return out


def clean_outline(poly):
    """the traced outline as straight kit walls: no edge under 1.5 m, no near-straight kinks"""
    # v13.546: notches / bumps under ~3 m filled / cut away first (square joins: real corners stay square)
    q0 = poly.buffer(2.8, join_style=2, mitre_limit=6).buffer(-2.8, join_style=2, mitre_limit=6)
    q0 = q0.buffer(-2.8, join_style=2, mitre_limit=6).buffer(2.8, join_style=2, mitre_limit=6)
    if q0.geom_type == "MultiPolygon": q0 = max(q0.geoms, key=lambda g: g.area)
    if q0.geom_type == "Polygon" and not q0.is_empty and abs(q0.area - poly.area) < 0.08 * poly.area: poly = q0
    p = poly.simplify(1.4, preserve_topology=True)
    p = orient(p, 1.0)
    pts = list(p.exterior.coords)[:-1]
    changed = True
    while changed and len(pts) > 3:
        changed = False
        for i in range(len(pts)):
            a, b, c = pts[i - 1], pts[i], pts[(i + 1) % len(pts)]
            if math.dist(a, b) < 1.5 or abs((b[0] - a[0]) * (c[1] - b[1]) - (b[1] - a[1]) * (c[0] - b[0])) < 0.15 * math.dist(a, b) * math.dist(b, c):
                q = Polygon(pts[:i] + pts[i + 1:])
                if q.is_valid and abs(q.area - p.area) < 0.03 * p.area:
                    pts.pop(i); changed = True; break
    pts = _round_steps(pts)
    q = Polygon(pts)
    if not q.is_valid: q = q.buffer(0)
    if q.geom_type == "MultiPolygon": q = max(q.geoms, key=lambda g: g.area)
    return orient(q, 1.0)


OPENINGS = []   # v13.558: this room's door openings, saved beside the models so the game's door leaves fill them exactly


def build(room, doors_all, deck):
    kind = room["kind"]; H = HEIGHT[kind]; zs = H / 20.0
    if room["id"] in BRIDGE_ROOMS: kind = "bridge"
    # plan (x starboard, y aft) -> Blender (x, -y) so fore is +y; glTF export turns it back to z = aft
    src = shape(room["poly"])
    poly = clean_outline(Polygon([(x, -y) for x, y in src.exterior.coords]))
    OUT_ = list(poly.exterior.coords)[:-1]
    edges = list(zip(OUT_, OUT_[1:] + OUT_[:1]))
    # doors: on their nearest edge (plan point -> Blender), width clamped to the edge
    ops = {i: [] for i in range(len(edges))}
    for d in doors_all:
        P = Point(d["at"][0], -d["at"][1])
        i = min(range(len(edges)), key=lambda k: LineString(edges[k]).distance(P))
        L = math.dist(*edges[i]); a = LineString(edges[i]).project(P)
        w = min(d["w"], max(2.5, L - 1.6))
        a = min(max(a, w / 2 + 0.8), L - w / 2 - 0.8)
        kd = "pilot" if d["w"] < 10 else "mech"
        h = min(H - 2.0, 14.0 if kd == "mech" else 4.2)
        if all(abs(a - o[0]) > (w + o[1]) / 2 + 0.5 for o in ops[i]):
            ops[i].append((a, w, h, kd))
    # floor, ceiling
    slab(poly, -0.4, 0.0, M_FLOOR, "floor")
    slab(poly, H + 0.6, H, M_METAL, "ceiling")
    bands = [(0.0, 0.7, M_TRIM, 0.18), (0.75, 6.0 * zs, M_PANEL, 0.10), (6.05 * zs, 6.35 * zs, M_TRIM, 0.16), (6.4 * zs, 12.7 * zs, M_PANEL, 0.10),
             (12.75 * zs, 13.2 * zs, M_TRIM, 0.16), (13.25 * zs, H - 0.6, M_PANEL, 0.10), (H - 0.55, H, M_TRIM, 0.16)]
    pitch = max(4.5, H * 0.32)
    long_edges = []
    # v13.548 (owner: "tons of little ridges or ripples in the wall ... when they come so close together it should just
    # be either flat or rounded"): a pillar only stands at a real corner (the wall turns > 25 deg) or at the pitch along
    # a long straight run; at a gentle bend (a curve's pieces) nothing stands and the panels run on without a gap
    def _turn(v):
        a, b, c = OUT_[v - 1], OUT_[v], OUT_[(v + 1) % len(OUT_)]
        u1 = (b[0] - a[0], b[1] - a[1]); u2 = (c[0] - b[0], c[1] - b[1])
        n1 = math.hypot(*u1) or 1.0; n2 = math.hypot(*u2) or 1.0
        return math.degrees(math.acos(max(-1.0, min(1.0, (u1[0] * u2[0] + u1[1] * u2[1]) / (n1 * n2)))))
    sharp = [_turn(v) > 25.0 for v in range(len(OUT_))]
    arc = 0.0
    WT = 0.01 if FLAT_WALLS else 0.3   # v13.548: a skin, so no end caps stick out between the pieces of a curve (the game's collision is its own)
    OPENINGS.clear()
    for i, (p0, p1) in enumerate(edges):
        M = frame(p0, p1); L = math.dist(p0, p1); op = ops[i]
        for c, w, h, kd in op:   # plan coords (y = aft): centre on the wall line, the wall's direction, size in metres
            pc = M @ Vector((c, 0, 0)); u = M.col[0]
            OPENINGS.append([round(pc.x, 3), round(-pc.y, 3), round(u.x, 4), round(-u.y, 4), round(w, 3), round(h, 3)])
        sh0, sh1 = sharp[i], sharp[(i + 1) % len(OUT_)]
        # wall body (0.3 m: the neighbour owns the other half), open at the doors
        cuts = [0.0]
        for c, w, h, kd in sorted(op):
            ob = box(M, c - w / 2, c + w / 2, -WT, 0.0, h, H, M_METAL, 0.0, "walls")
            if FLAT_WALLS: uv_arc(ob, M, arc, H)
            cuts += [c - w / 2, c + w / 2]
        cuts.append(L)
        for a0, a1 in zip(cuts[0::2], cuts[1::2]):
            if a1 - a0 > 0.01:
                ob = box(M, a0, a1, -WT, 0.0, 0, H, M_METAL, 0.0, "walls")
                if FLAT_WALLS: uv_arc(ob, M, arc, H)
        arc += L
        if FLAT_WALLS:
            for c, w, h, kd in op: door_frame(M, c, w, h, kd)
            for f0, f1 in zip(([0.0] + sorted(x for c, w, h, kd in op for x in (c - w / 2 - 1.0, c + w / 2 + 1.0)))[0::2],
                              (sorted(x for c, w, h, kd in op for x in (c - w / 2 - 1.0, c + w / 2 + 1.0)) + [L])[0::2]):
                if f1 - f0 > 3.0: long_edges.append((M, f0 + 0.8, f1 - 0.8))
            continue
        stations = [0.0, L]
        n = max(1, round(L / pitch))
        for k in range(1, n): stations.append(L * k / n)
        stations = [s for s in stations if all(abs(s - c) > w / 2 + 1.5 for c, w, h, kd in op) or s in (0.0, L)]
        if L < pitch * 0.8: stations = [st for st in stations if st in (0.0, L)]   # (a short piece: no pillars along it)
        dspan = [(max(0.0, c - w / 2 - 1.0), min(L, c + w / 2 + 1.0)) for c, w, h, kd in op]
        for da0, da1 in dspan: stations += [da0, da1]
        stations = sorted(set(round(s, 3) for s in stations if -0.01 <= s <= L + 0.01))
        for a0, a1 in zip(stations[:-1], stations[1:]):
            if a1 - a0 < 0.6: continue
            door = [o for o, (da0, da1) in zip(op, dspan) if abs(a0 - da0) < 0.02 and abs(a1 - da1) < 0.02]
            top = 0.0
            if door:
                c, w, h, kd = door[0]; top = door_frame(M, c, w, h, kd)
            for z0, z1, mm, dd in bands:
                if z1 <= top: continue
                zz0 = max(z0, top)
                rect = TR_VENT if z1 <= 0.75 else (TR_PANEL[int(abs(a0) * 3 + zz0) % 3] if mm is M_PANEL else TR_CLAMP)
                m0 = 0.0 if (abs(a0) < 0.02 and not sh0) else 0.45   # (no gap where a bend just carries on)
                m1 = 0.0 if (abs(a1 - L) < 0.02 and not sh1) else 0.45
                ob = box(M, a0 + m0, a1 - m1, 0.0, dd, zz0, z1, M_SHEET, 0.0, "walls")
                uv_box(ob, M, a0 + m0, a1 - m1, zz0, z1, rect)
            if not door and a1 - a0 > 2.0:
                box(M, (a0 + a1) / 2 - 0.5, (a0 + a1) / 2 + 0.5, 0.0, 0.3, 9.6 * zs, 9.9 * zs, M_WARM, 0.02, "walls")
        free = [0.0]
        for da0, da1 in sorted(dspan): free += [da0, da1]
        free.append(L)
        for f0, f1 in zip(free[0::2], free[1::2]):
            if f1 - f0 > 3.0: long_edges.append((M, f0 + 0.8, f1 - 0.8))
        for s in stations:
            if (abs(s) < 0.02 and not sh0) or (abs(s - L) < 0.02 and not sh1): continue   # v13.548: no pillar at a gentle bend
            if abs(s - L) < 0.02 and sh1: continue   # (a corner's pillar is placed once, by the edge that starts there)
            prism([(-0.55, 0), (0.55, 0), (0.55, H), (-0.55, H)], 0.0, 0.42, M_METAL, 0.12, "walls", M @ Matrix.Translation((s, 0, 0)), "az")
            box(M, s - 0.09, s + 0.09, 0.42, 0.5, 3.0 * zs, 9.0 * zs, M_RED, 0.0, "walls")
            box(M, s - 0.09, s + 0.09, 0.42, 0.5, 14.5 * zs, 18.5 * zs, M_RED, 0.0, "walls")
    # v13.551 (owner's hangar picture: "a repeated pattern of a light panel ... a metal rectangle panel that runs across
    # the top ... the top surface is wider"): tapered beams across the short side, a framed light panel between each pair
    mnx, mny, mxx, mxy = poly.bounds
    across_x = (mxx - mnx) < (mxy - mny)
    step = min(14.0, max(6.0, H * 0.45))
    wtop = step * 0.3; wbot = wtop * 0.55; bd = max(0.9, H * 0.055)
    def span(tt):
        cut = LineString([(mnx - 1, tt), (mxx + 1, tt)] if across_x else [(tt, mny - 1), (tt, mxy + 1)]).intersection(poly)
        return [g for g in (getattr(cut, "geoms", None) or [cut]) if not g.is_empty and g.length >= 1]
    t = (mny if across_x else mnx) + step / 2
    stop = mxy if across_x else mxx
    if not CEILING_BEAMS or kind == "bridge": t = stop
    bay = -1
    while t < stop:
        for g in span(t):
            (x0, y0), (x1, y1) = list(g.coords)[0], list(g.coords)[-1]
            if kind == "hall" and g.length > 7.0:   # v13.566: a full rib: pillar, beam, pillar
                uu = Vector((x1 - x0, y1 - y0, 0)).normalized()
                tbeam(frame((x0, y0), (x1, y1)), 2.3, g.length - 2.3, RIB_W, RIB_W * 0.7, H, bd, M_METAL, "ribs")
                rib_pillar((x0, y0), uu, H, bd); rib_pillar((x1, y1), -uu, H, bd)
            else:
                tbeam(frame((x0, y0), (x1, y1)), 0.0, g.length, wtop, wbot, H, bd, M_METAL)
        bay += 1
        if t + step / 2 < stop and bay % (2 if kind == "hall" else LIGHT_EVERY) == 0:   # the light panel half way to the next beam (v13.556: every LIGHT_EVERY-th bay)
            for g in span(t + step / 2):
                (x0, y0), (x1, y1) = list(g.coords)[0], list(g.coords)[-1]
                Ml = frame((x0, y0), (x1, y1)); Ll = g.length
                if Ll < 6.0: continue
                lw = (step - wtop) * 0.4
                box(Ml, 2.5, Ll - 2.5, -lw / 2, lw / 2, H - 0.12, H - 0.02, M_WHITE, 0.0, "lights")
                for ed in (-lw / 2 - 0.2, lw / 2 + 0.2):   # the frame's long sides
                    box(Ml, 2.3, Ll - 2.3, ed - 0.2, ed + 0.2, H - 0.45, H, M_METAL, 0.02, "beams")
                k = 2.3
                while k <= Ll - 2.2:   # cross bars every few metres, so it reads as a framed panel, not one strip
                    box(Ml, k - 0.18, k + 0.18, -lw / 2 - 0.4, lw / 2 + 0.4, H - 0.4, H, M_METAL, 0.02, "beams")
                    k += max(3.0, (Ll - 4.6) / max(1, round((Ll - 4.6) / 4.0)))
        t += step
    inner = poly.buffer(-3.2, join_style=2)
    # dressing by room type
    long_edges.sort(key=lambda e: -(e[2] - e[1]))
    if kind == "mech":
        cz = 0.66 * H
        door_keep = unary_union([Point(e[0] @ Vector((c, 0, 0)) if False else (0, 0)).buffer(0) for e in []] or [Polygon()])
        # v13.548 (owner: "pointless to have a red stairway running across the top ... no building or facility in the
        # world is doing that"): no catwalk / red rail round the walls any more
        ring = Polygon() if True else poly.difference(poly.buffer(-3.0, join_style=2))
        for g in (getattr(ring, "geoms", None) or [ring]):
            if g.area > 1: slab(g, cz - 0.45, cz, M_TRIM, "catwalk")
        rail = Polygon() if True else poly.buffer(-3.0, join_style=2)
        for g in (getattr(rail, "geoms", None) or [rail]):
            if g.is_empty: continue
            pts = list(g.exterior.coords)
            for P, Q in zip(pts[:-1], pts[1:]):
                Ms = frame(P, Q); Ls = math.dist(P, Q)
                if Ls < 0.5: continue
                box(Ms, 0, Ls, -0.08, 0.08, cz + 1.05, cz + 1.15, M_RED, 0.0, "catwalk")
                box(Ms, 0, Ls, -0.12, 0.12, cz - 0.75, cz - 0.45, M_RED, 0.0, "catwalk")
                k = 0.0
                while k <= Ls:
                    box(Ms, k - 0.06, k + 0.06, -0.06, 0.06, cz, cz + 1.12, M_TRIM, 0.0, "catwalk"); k += 4.0
                k = 1.0
                while k < Ls:
                    bar(Ms, (k, cz - 0.45), (k, cz - 1.8), 0.25, 2.8, 3.0, M_METAL, 0.02, "catwalk"); k += 6.0
        # hazard lanes down the long axis
        for off in (-0.25, 0.25):
            if across_x:
                x = (mnx + mxx) / 2 + off * (mxx - mnx)
                lane = LineString([(x, mny), (x, mxy)]).intersection(inner)
            else:
                y = (mny + mxy) / 2 + off * (mxy - mny)
                lane = LineString([(mnx, y), (mxx, y)]).intersection(inner)
            for g in (getattr(lane, "geoms", None) or [lane]):
                if g.is_empty: continue
                Lg = g.length; P0 = Vector((*g.coords[0], 0)); P1 = Vector((*g.coords[-1], 0)); u = (P1 - P0).normalized()
                s = 0.0
                while s < Lg - 1.2:
                    a = P0 + u * s; b_ = P0 + u * (s + 1.2); nrm = Vector((-u.y, u.x, 0)) * 0.13
                    prism([tuple((a + nrm)[:2]), tuple((b_ + nrm)[:2]), tuple((b_ - nrm)[:2]), tuple((a - nrm)[:2])], 0.0, 0.015, M_YELLOW, 0.0, "floor")
                    s += 2.0
        big = poly.area > 4000
        for M, a0, a1 in long_edges[:4]:
            if BANNERS and a1 - a0 > 8: banner(M, (a0 + a1) / 2, 0.62 * H, 0.22 * H)
            if big and a1 - a0 > 24:   # mech service bays along the long walls, clear of the banner
                n = int((a1 - a0) // 18)
                for j in range(n):
                    k = a0 + (a1 - a0) * (j + 0.5) / n
                    if MECH_BAYS and (abs(k - (a0 + a1) / 2) > 9 or n == 1): mech_bay(M, k, H)
        if big and FLOOR_CLUTTER:   # parking pads down the middle: hazard-edged squares with a lit number plate
            core = poly.buffer(-16.0, join_style=2)
            gx = mnx + 14.0
            while gx < mxx - 14.0:
                gy = mny + 14.0
                while gy < mxy - 14.0:
                    sq = sbox(gx - 5.5, gy - 5.5, gx + 5.5, gy + 5.5)
                    if core.contains(sq):
                        slab(sq.difference(sq.buffer(-0.6, join_style=2)), 0.0, 0.02, M_HAZ, "floor")
                        box(Matrix.Translation((gx, gy - 5.0, 0)), -1.0, 1.0, -0.2, 0.2, 0.0, 0.03, M_RED, 0.0, "floor")
                    gy += 22.0
                gx += 22.0
        for M, a0, a1 in (long_edges[4:10] if FLOOR_CLUTTER else []):
            crates(M, a0 + 0.8, 2, 0.6, 1.8)
            if a1 - a0 > 7: console(M, a1 - 3.0, a1 - 1.0)
    elif kind == "core":
        c = poly.centroid; r = max(3.0, min(math.sqrt(poly.area / math.pi) * 0.32, 10.0))
        prof = [(r * 1.25, 0.0), (r * 1.25, 1.2), (r * 1.05, 1.6), (r * 0.9, 1.6), (r * 0.9, H - 1.6), (r * 1.05, H - 1.6), (r * 1.25, H - 1.2), (r * 1.25, H)]
        lathe(prof, c.x, c.y, M_METAL, "props")
        lathe([(r * 0.86, 1.6), (r * 0.86, H - 1.6)], c.x, c.y, M_GLASS, "props")
        for z in [2.5 + k * (H - 5) / 4 for k in range(5)]:
            lathe([(r * 0.93, z), (r * 0.98, z), (r * 0.98, z + 0.5), (r * 0.93, z + 0.5)], c.x, c.y, M_ORANGE, "props")
        ring = Point(c.x, c.y).buffer(r * 1.25 + 2.0).difference(Point(c.x, c.y).buffer(r * 1.25 + 0.8))
        slab(ring, 0.0, 0.015, M_HAZ, "floor")
        for M, a0, a1 in long_edges[:3]: console(M, (a0 + a1) / 2 - 1.5, (a0 + a1) / 2 + 1.5)
    elif kind == "lift":
        c = poly.centroid; half = min(mxx - mnx, mxy - mny) / 2 - 1.5
        sq = sbox(c.x - half, c.y - half, c.x + half, c.y + half)
        slab(sq.difference(sq.buffer(-0.8, join_style=2)), 0.0, 0.02, M_HAZ, "floor")
        slab(sq.buffer(-0.8, join_style=2), 0.02, 0.12, M_STEEL, "floor")
        for sx in (-1, 1):
            for sy in (-1, 1):
                box(Matrix.Translation((c.x + sx * (half + 0.3), c.y + sy * (half + 0.3), 0)), -0.25, 0.25, -0.25, 0.25, 0, H, M_TRIM, 0.04, "props")
                box(Matrix.Translation((c.x + sx * (half + 0.3), c.y + sy * (half + 0.3), 0)), -0.06, 0.06, 0.25, 0.3, 1.0, H - 1.0, M_RED, 0.0, "props")
    elif kind == "hall":
        # v13.566 (style guide): equipment along the foot of the walls, a lane down the floor; no loose pipes or consoles
        for M, a0, a1 in long_edges:
            if a1 - a0 < 3.0: continue
            Mr = M @ Matrix.Rotation(math.radians(90), 4, "Z")
            prism([(0.0, 0.0), (1.1, 0.0), (1.1, 0.45), (0.45, 1.25), (0.0, 1.25)], -a1, -a0, M_METAL, 0.03, "ribs", Mr, "az")
            box(M, a0 + 0.2, a1 - 0.2, 1.1, 1.13, 0.32, 0.38, M_BAMBER, 0.0, "trim")
        lane = poly.buffer(-max(2.6, min(mxx - mnx, mxy - mny) * 0.27), join_style=2)
        for ln in (getattr(lane, "geoms", None) or [lane]):   # (a bent hall's lane can come in pieces)
            if ln.is_empty or ln.area < 6.0: continue
            slab(ln, 0.02, 0.05, M_PANEL, "lane")
            edge = ln.difference(ln.buffer(-0.22, join_style=2))
            for eg in (getattr(edge, "geoms", None) or [edge]):
                if not eg.is_empty and eg.geom_type == "Polygon": slab(eg, 0.05, 0.06, M_BAMBER, "trim")
    elif kind == "bridge":
        bridge(poly, H)
    else:   # pilot room: islands across the floor (crew tables and console pods), so the room reads as used
        inner_f = poly.buffer(-4.5, join_style=2)
        gx0 = mnx + 6.0; k = 0
        gx = gx0
        while gx < mxx - 5.0:
            gy = mny + 6.0
            while gy < mxy - 5.0:
                foot = sbox(gx - 3.2, gy - 2.2, gx + 3.2, gy + 2.2)
                if inner_f.contains(foot):
                    (table_island if (k + int(gy // 9)) % 3 else console_island)(gx, gy); k += 1
                gy += 9.0
            gx += 10.0
        for M, a0, a1 in long_edges[:2]:
            if BANNERS and a1 - a0 > 8: banner(M, (a0 + a1) / 2, 0.85 * H, 0.35 * H)
        for M, a0, a1 in long_edges[2:6]:
            if a1 - a0 > 6: console(M, a0 + 1.0, min(a1 - 1.0, a0 + 5.0))
        for M, a0, a1 in long_edges[6:10]:
            if a1 - a0 > 5: bench(M, (a0 + a1) / 2)
        for M, a0, a1 in long_edges[10:14]:
            crates(M, a0 + 0.6, 2)
    return poly, H


def join_all():
    """one object per collection (modifiers applied), so a room is a handful of meshes"""
    for name, c in COLL.items():
        obs = [o for o in c.objects if o.type == "MESH"]
        if not obs: continue
        bpy.ops.object.select_all(action="DESELECT")
        for o in obs: o.select_set(True)
        bpy.context.view_layer.objects.active = obs[0]
        bpy.ops.object.convert(target="MESH")
        if len(obs) > 1: bpy.ops.object.join()
        bpy.context.view_layer.objects.active.name = name


def render(poly, H, path):
    sc = bpy.context.scene
    sc.world = bpy.data.worlds.new("w"); sc.world.use_nodes = True
    sc.world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.004, 0.004, 0.006, 1)
    c = poly.centroid; mnx, mny, mxx, mxy = poly.bounds; size = max(mxx - mnx, mxy - mny)
    for k in range(6):
        x = mnx + (mxx - mnx) * ((k % 3) + 0.5) / 3; y = mny + (mxy - mny) * ((k // 3) + 0.5) / 2
        ld = bpy.data.lights.new("a", "AREA"); ld.energy = 300 * size; ld.size = size / 5; ld.color = (0.9, 0.92, 1.0)
        lo = bpy.data.objects.new("a", ld); lo.location = (x, y, H - 1.5); sc.collection.objects.link(lo); lo.visible_glossy = False
    for x, y in ((c.x, c.y),):
        ld = bpy.data.lights.new("r", "POINT"); ld.energy = 30 * size; ld.color = (1.0, 0.15, 0.1)
        lo = bpy.data.objects.new("r", ld); lo.location = (x, y, H * 0.3); sc.collection.objects.link(lo)
    sc.render.engine = "BLENDER_EEVEE"
    sc.view_settings.view_transform = "AgX"
    try: sc.view_settings.look = "AgX - Medium High Contrast"
    except Exception: pass
    cd = bpy.data.cameras.new("cam"); co = bpy.data.objects.new("cam", cd); sc.collection.objects.link(co); sc.camera = co
    eye = Vector((c.x, c.y, 1.8)); look = Vector((c.x, mxy, H * 0.35))
    # eye level from the aft end looking forward, plus a cutaway from above
    ext = poly.buffer(-2.0)
    start = Point(c.x, mny + 3.0)
    if not poly.contains(start): start = poly.representative_point()
    co.location = (start.x, start.y, 1.8); d = Vector((c.x, mxy - 1.0, H * 0.3)) - Vector(co.location)
    co.rotation_euler = d.to_track_quat("-Z", "Y").to_euler(); cd.lens = 14; cd.clip_end = 2000
    COLL["ceiling"].hide_render = False
    sc.render.resolution_x = 1280; sc.render.resolution_y = 640
    sc.render.filepath = path.replace(".jpg", "_eye.png"); bpy.ops.render.render(write_still=True)
    COLL["ceiling"].hide_render = True
    co.location = (c.x + size * 0.55, c.y - size * 0.75, size * 0.75); d = Vector((c.x, c.y, 0)) - Vector(co.location)
    co.rotation_euler = d.to_track_quat("-Z", "Y").to_euler(); cd.lens = 30
    sc.render.resolution_x = 1280; sc.render.resolution_y = 800
    sc.render.filepath = path.replace(".jpg", "_iso.png"); bpy.ops.render.render(write_still=True)
    COLL["ceiling"].hide_render = False


def main():
    deck = ARGS[0]
    want = ARGS[1:] or ["all"]
    plan = json.load(open(os.path.join(PLANS, "plan_%s.json" % deck)))
    rooms = plan["rooms"]
    ids = [r["id"] for r in rooms] if want == ["all"] else want
    os.makedirs(os.path.join(OUT, deck), exist_ok=True)
    opath = os.path.join(OUT, deck, "openings.json")
    ops_all = json.load(open(opath)) if os.path.exists(opath) else {}
    for rid in ids:
        i = [k for k, r in enumerate(rooms) if r["id"] == rid][0]
        bpy.ops.wm.read_factory_settings(use_empty=True); COLL.clear(); materials()
        mine = [d for d in plan["doors"] if i in d["rooms"]]
        poly, H = build(rooms[i], mine, deck)
        join_all()
        ops_all[rid] = list(OPENINGS)
        json.dump(ops_all, open(opath, "w"), separators=(",", ":"))
        out = os.path.join(OUT, deck, rid + ".glb")
        bpy.ops.export_scene.gltf(filepath=out, export_apply=True, export_lights=False, export_cameras=False, export_image_format="NONE")
        print("built", rid, rooms[i]["kind"], "%.0f KB" % (os.path.getsize(out) / 1024), flush=True)
        if RENDER:
            render(poly, H, os.path.join(PLANS, "renders", rid + ".jpg"))


if __name__ == "__main__":
    main()
