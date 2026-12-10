#!/usr/bin/env python3
"""Blender build of a traced deck stack (blender_trace.py output). Runs with the bpy module (python3), in the cloud.
  python3 blender_build.py <ship id> review   -> eng/blender/review_<deck>.png : the sheet's top plan as a reference
                                                 plane (real metres, nose +Y) with the trace drawn over it in red
                                                 (rooms, walkways, outer wall), doors in blue, lifts/stairs in yellow;
                                                 and eng/blender/<ship>_trace_WIP_NOT_APPROVED.blend
  (extrusion comes only after the owner approves the trace)"""
import json, os, sys, glob, math
import bpy
import cv2, numpy as np

TR = os.path.dirname(os.path.abspath(__file__))
SID, MODE = sys.argv[1], (sys.argv[2] if len(sys.argv) > 2 else "review")
HERE = os.path.join(TR, "fleet_" + SID, "eng"); OUT = os.path.join(HERE, "blender")
CFG = json.load(open(os.path.join(HERE, "sheet.json")))
DECKS = [json.load(open(f)) for f in sorted(glob.glob(os.path.join(OUT, "trace_*.json"))) if "report" not in f]
order = CFG.get("blender", {}).get("order") or list(CFG["panels"].keys())
DECKS.sort(key=lambda d: order.index(d["deck"]))
sheet = cv2.imread(os.path.join(HERE, CFG["sheet"]))

def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)

def mat(name, rgb, emit=True):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree; nt.nodes.clear()
    o = nt.nodes.new("ShaderNodeOutputMaterial")
    e = nt.nodes.new("ShaderNodeEmission"); e.inputs[0].default_value = (*rgb, 1); e.inputs[1].default_value = 1.0
    nt.links.new(e.outputs[0], o.inputs[0])
    m.diffuse_color = (*rgb, 1)
    return m

def ring_obj(name, pts, z, m, w):
    """a closed outline as a flat ribbon mesh of width w (metres)"""
    cu = bpy.data.curves.new(name, "CURVE"); cu.dimensions = "2D"
    sp = cu.splines.new("POLY"); sp.points.add(len(pts) - 1)
    for i, (x, y) in enumerate(pts): sp.points[i].co = (x, y, 0, 1)
    sp.use_cyclic_u = True
    cu.offset = 0; cu.extrude = 0; cu.bevel_depth = 0
    ob = bpy.data.objects.new(name, cu); bpy.context.collection.objects.link(ob)
    ob.location.z = z
    # a ribbon: solidify-like width via curve offset trick is fiddly, so use bevel with a flat profile
    cu.dimensions = "3D"; cu.bevel_depth = w / 2; cu.bevel_resolution = 0
    ob.data.materials.append(m)
    return ob

def rect_ring(name, a, b, z, m, w):
    return ring_obj(name, [(a[0], a[1]), (b[0], a[1]), (b[0], b[1]), (a[0], b[1])], z, m, w)

def ref_plane(d):
    c = d["crop"]; ppm = d["px_per_m"]
    pan = sheet[c["y0"]:c["y0"] + c["h"]]
    rot = cv2.rotate(pan, cv2.ROTATE_90_COUNTERCLOCKWISE)     # nose (sheet right) -> image top
    path = os.path.join(OUT, "_ref_%s.png" % d["deck"]); cv2.imwrite(path, rot)
    H, W = pan.shape[:2]
    w_m, h_m = H / ppm, W / ppm
    cx = (H / 2 - c["cy_px"]) / ppm; cy = (W / 2 - c["x0_px"]) / ppm
    bpy.ops.mesh.primitive_plane_add(size=1, location=(cx, cy, -0.05))
    pl = bpy.context.active_object; pl.name = "REF_" + d["deck"]; pl.scale = (w_m, h_m, 1)
    im = bpy.data.images.load(path)
    m = bpy.data.materials.new("ref_" + d["deck"]); m.use_nodes = True
    nt = m.node_tree; nt.nodes.clear()
    o = nt.nodes.new("ShaderNodeOutputMaterial"); e = nt.nodes.new("ShaderNodeEmission")
    t = nt.nodes.new("ShaderNodeTexImage"); t.image = im
    nt.links.new(t.outputs[0], e.inputs[0]); nt.links.new(e.outputs[0], o.inputs[0])
    pl.data.materials.append(m)
    return pl, (cx, cy, w_m, h_m)

def review():
    reset()
    sc = bpy.context.scene
    sc.render.engine = "BLENDER_WORKBENCH"
    sc.display.shading.light = "FLAT"; sc.display.shading.color_type = "TEXTURE"
    sc.display.render_aa = "8"
    sc.view_settings.view_transform = "Standard"
    red = mat("trace_red", (1, 0, 0)); dred = mat("trace_wall", (0.75, 0, 0.1)); blue = mat("door_blue", (0, 0.2, 1)); yel = mat("lift_yel", (0.9, 0.6, 0))
    mag = mat("fix_magenta", (0.9, 0, 0.9)); grn = mat("fix_door_green", (0, 0.7, 0))
    cam_d = bpy.data.cameras.new("cam"); cam_d.type = "ORTHO"
    cam = bpy.data.objects.new("cam", cam_d); sc.collection.objects.link(cam); sc.camera = cam
    W = 0.18
    for d in DECKS:
        for ob in list(bpy.data.objects):
            if ob.name != "cam": bpy.data.objects.remove(ob)
        pl, (cx, cy, wm, hm) = ref_plane(d)
        for k, P in enumerate(d["outline"]):
            ring_obj("wall_%d" % k, P["outer"], 0.02, dred, 0.3)
            for j, h in enumerate(P["holes"]): ring_obj("wallh_%d_%d" % (k, j), h, 0.02, dred, 0.3)
        for r in d["rooms"]:
            for k, P in enumerate(r["poly"]):
                ring_obj("room_%s_%d" % (r["name"], k), P["outer"], 0.03, red, W)
                for j, h in enumerate(P["holes"]): ring_obj("roomh_%s_%d_%d" % (r["name"], k, j), h, 0.03, red, W)
        for kind in ("pilot", "mech"):
            for k, P in enumerate(d["ways"][kind]):
                ring_obj("way_%s_%d" % (kind, k), P["outer"], 0.03, red, W)
                for j, h in enumerate(P["holes"]): ring_obj("wayh_%s_%d_%d" % (kind, k, j), h, 0.03, red, W)
        for k, P in enumerate(d.get("added_ways", [])): ring_obj("fix_way_%d" % k, P["outer"], 0.035, mag, 0.25)
        for k, (x, y) in enumerate(d.get("added_doors", [])):
            bpy.ops.mesh.primitive_circle_add(vertices=16, radius=0.7, fill_type="NGON", location=(x, y, 0.06))
            bpy.context.active_object.data.materials.append(grn)
        for l in d["lifts"]: rect_ring("lift_" + l["name"], l["min"], l["max"], 0.04, yel, 0.25)
        for k, s in enumerate(d["stairs"]): rect_ring("stair_%d" % k, s["min"], s["max"], 0.04, yel, 0.15)
        for k, (x, y) in enumerate(d["door_marks"]):
            bpy.ops.mesh.primitive_circle_add(vertices=16, radius=0.45, fill_type="NGON", location=(x, y, 0.05))
            bpy.context.active_object.data.materials.append(blue)
        cam.location = (cx, cy, 50); cam.rotation_euler = (0, 0, 0)
        cam_d.ortho_scale = max(wm, hm)
        ppm_out = 18.0
        sc.render.resolution_x = int(wm * ppm_out); sc.render.resolution_y = int(hm * ppm_out)
        sc.render.filepath = os.path.join(OUT, "review_%s.png" % d["deck"])
        bpy.ops.render.render(write_still=True)
        print("rendered", sc.render.filepath)

if MODE == "review": review()
