"""Check render: one deck's room pieces put together (ceilings hidden), Imperium trim on the walls.
python3 render_deck.py <deck> <out.png> [room_id]   (room_id: render just that room, close up)"""
import bpy, json, math, os, sys
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "../../../.."))
deck, out = sys.argv[1], sys.argv[2]
only = sys.argv[3] if len(sys.argv) > 3 else None
man = json.load(open(os.path.join(REPO, "assets/ships/imperium_capital_v2/manifest.json")))
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene

def mat(name, col, img=None, rough=0.6, metal=0.4, emit=0.0):
    m = bpy.data.materials.new(name); m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*col, 1); b.inputs["Roughness"].default_value = rough; b.inputs["Metallic"].default_value = metal
    if img:
        t = m.node_tree.nodes.new("ShaderNodeTexImage"); t.image = bpy.data.images.load(img)
        mix = m.node_tree.nodes.new("ShaderNodeMixRGB"); mix.blend_type = "MULTIPLY"; mix.inputs[0].default_value = 1.0
        mix.inputs[2].default_value = (*col, 1)
        m.node_tree.links.new(t.outputs[0], mix.inputs[1]); m.node_tree.links.new(mix.outputs[0], b.inputs["Base Color"])
    if emit:
        b.inputs["Emission Color"].default_value = (*col, 1); b.inputs["Emission Strength"].default_value = emit
    return m

TRIM = os.path.join(REPO, "tools/kit/imperium_trim/imperium_trim_color.png")
FLOOR = {"mech": (0.16, 0.05, 0.05), "core": (0.5, 0.18, 0.02), "lift": (0.55, 0.45, 0.05), "hall": (0.2, 0.2, 0.22), "pilot": (0.12, 0.15, 0.22)}
M_WALL = mat("wall", (1, 1, 1), TRIM, 0.5, 0.6)
M_FLOOR = {k: mat("floor_" + k, c, None, 0.7, 0.3) for k, c in FLOOR.items()}

objs = []
for r in man["decks"][deck]:
    if only and r["id"] != only: continue
    bpy.ops.import_scene.gltf(filepath=os.path.join(REPO, r["glb"]))
    for o in bpy.context.selected_objects:
        if o.type != "MESH": continue
        nm = o.name.lower()
        if "ceiling" in nm or "catwalk" in nm: o.hide_render = True; continue
        for i, m in enumerate(o.data.materials):
            if m and m.name.startswith("imperium_trim"): o.data.materials[i] = M_WALL
        objs.append(o)

pts = [o.matrix_world @ Vector(c) for o in objs for c in o.bound_box]
mn = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
mx = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
ctr = (mn + mx) / 2; size = max(mx.x - mn.x, mx.y - mn.y)
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); sc.collection.objects.link(cam); sc.camera = cam
cam.data.type = "ORTHO"; cam.data.ortho_scale = size * (0.75 if not only else 1.1)
d = Vector((0.75, -0.75, 1.0)).normalized() if not only else Vector((0.6, -0.9, 0.8)).normalized()
cam.location = ctr + d * size * 2; cam.data.clip_end = size * 10
cam.rotation_euler = (ctr - cam.location).to_track_quat("-Z", "Y").to_euler()
sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN")); sc.collection.objects.link(sun)
sun.data.energy = 6.0; sun.rotation_euler = (math.radians(40), math.radians(15), math.radians(30))
w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (0.02, 0.02, 0.025, 1)
w.node_tree.nodes["Background"].inputs[1].default_value = 1.5
sc.render.engine = "BLENDER_EEVEE_NEXT" if "BLENDER_EEVEE_NEXT" in [e.identifier for e in bpy.types.RenderSettings.bl_rna.properties["engine"].enum_items] else "BLENDER_EEVEE"
sc.render.resolution_x = 1400; sc.render.resolution_y = 1400 if not only else 1000
sc.render.filepath = out
try:
    sc.view_settings.view_transform = "AgX"
except Exception: pass
bpy.ops.render.render(write_still=True)
print("rendered", out, len(objs))
