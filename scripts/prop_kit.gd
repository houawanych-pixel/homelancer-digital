class_name PropKit
## v13.574 (owner: "I made some Tripo panels for computer desks and futuristic scanning equipment ... we can use that
## for the doors ... clean them up with low poly"): the owner's Tripo props (three sheets of four: terminals, command
## consoles, door devices), split, cut to about 8 thousand triangles each, stood upright, screen facing +Z, bottom at
## y = 0 (tools/assetkit: decode.js, split.py, build.py, orient_struct.py, face_front.py). They come down in the pack
## "props_tripo"; until it is here make() gives null and the caller keeps its plain stand-in.
const DIR := "res://assets/props_tripo/"
static var _scenes := {}
static var _heights := {}
static var _mats := {}

static func has(n: String) -> bool:
	return ResourceLoader.exists(DIR + n + ".glb")

## The prop `n` (e.g. "hl_prop_devices_03") standing `h` game units tall, its foot at the node's origin, its screen
## toward +Z. null while its pack is not here.
static func make(n: String, h: float) -> Node3D:
	if not has(n): return null
	if not _scenes.has(n): _scenes[n] = load(DIR + n + ".glb")
	var ps := _scenes[n] as PackedScene
	if ps == null: return null
	var inst := ps.instantiate() as Node3D
	if not _heights.has(n): _heights[n] = maxf(ShipFactory._aabb(inst, Transform3D.IDENTITY).size.y, 0.001)
	inst.scale = Vector3.ONE * (h / float(_heights[n]))
	for mi in inst.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		for si in m.mesh.get_surface_count():
			var src := m.mesh.surface_get_material(si) as StandardMaterial3D
			if src == null: continue
			var key := "%s|%d" % [n, si]
			if not _mats.has(key):   # the Tripo metal map reads near-black without reflections: plain painted steel, and the
				var mm := src.duplicate() as StandardMaterial3D   # picture glows a little so the screens read in a dim room
				mm.metallic_texture = null
				mm.metallic = Data.PROP_METAL
				mm.roughness_texture = null
				mm.roughness = 0.6
				mm.emission_enabled = true
				mm.emission_texture = mm.albedo_texture
				mm.emission_energy_multiplier = Data.PROP_GLOW
				_mats[key] = mm
			m.set_surface_override_material(si, _mats[key])
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return inst

## A thin glowing box outline (12 edges) of `size`, centred: the frame that shows a door device's card colour.
static func outline(size: Vector3, col: Color, t: float) -> Node3D:
	var n := Node3D.new()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = col
	var h := size * 0.5
	for ax in 3:
		var a1 := (ax + 1) % 3
		var a2 := (ax + 2) % 3
		for s1: float in [-1.0, 1.0]:
			for s2: float in [-1.0, 1.0]:
				var e := MeshInstance3D.new()
				var bm := BoxMesh.new()
				var sz := Vector3(t, t, t)
				sz[ax] = size[ax] + t
				bm.size = sz
				e.mesh = bm
				e.material_override = m
				var p := Vector3.ZERO
				p[a1] = h[a1] * s1
				p[a2] = h[a2] * s2
				e.position = p
				e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				n.add_child(e)
	n.set_meta("mat", m)
	return n
