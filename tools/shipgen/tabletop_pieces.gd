extends SceneTree
## The tabletop's finished 3D rooms (homelancer-tabletop/walk/rooms: one .gltf a card, light baked on the corners) -> one light Mesh a room
## for the game: metres (4 a square), the card's middle at 0,0, every plain colour in ONE surface (colour x light on the corners), one
## surface per picture, named after the picture's file. scripts/card_rooms.gd puts the materials on. No pictures inside: they are shared
## in <out>/tex. Runs in an empty project, so it never touches the game's import:
##   godot --headless --path <empty project> -s <this file> -- <folder of .gltf> <out folder> <card,card,...>
const SQ := 4.0
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(a[1] + "/tex")
	for id in a[2].split(","):
		var st := GLTFState.new()
		var doc := GLTFDocument.new()
		if doc.append_from_file("%s/%s.gltf" % [a[0], id], st) != OK:
			printerr("CANNOT READ ", id); quit(1); return
		var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("%s/%s.gltf" % [a[0], id]))
		var pic := {}   # material name -> its picture's file
		for m in raw["materials"]:
			var bt: Dictionary = (m.get("pbrMetallicRoughness", {}) as Dictionary).get("baseColorTexture", {})
			if bt.is_empty(): continue
			var t: Dictionary = raw["textures"][int(bt["index"])]
			var si := int(((t.get("extensions", {}) as Dictionary).get("EXT_texture_webp", t) as Dictionary)["source"])
			pic[str(m["name"])] = str(raw["images"][si]["uri"]).get_file()
		var groups := {}   # "flat" or a picture -> [verts, colours, uvs, indices]
		var root := doc.generate_scene(st)
		for mi in root.find_children("*", "", true, false) + [root]:
			var mesh: Mesh = null
			if mi is MeshInstance3D: mesh = (mi as MeshInstance3D).mesh
			elif mi is ImporterMeshInstance3D: mesh = (mi as ImporterMeshInstance3D).mesh.get_mesh()
			if mesh == null: continue
			var xf: Transform3D = (mi as Node3D).transform
			for s in mesh.get_surface_count():
				var m := mesh.surface_get_material(s) as BaseMaterial3D
				var ar := mesh.surface_get_arrays(s)
				var vs: PackedVector3Array = ar[Mesh.ARRAY_VERTEX]
				var cs = ar[Mesh.ARRAY_COLOR]
				var us = ar[Mesh.ARRAY_TEX_UV]
				var ix: PackedInt32Array = ar[Mesh.ARRAY_INDEX]
				var glow := m.emission_enabled and (m.emission.r + m.emission.g + m.emission.b) > 0.05
				var col: Color = m.emission.srgb_to_linear().lerp(Color.WHITE, 0.25) if glow else m.albedo_color.srgb_to_linear()
				var key: String = pic.get(m.resource_name, "flat")
				if not groups.has(key): groups[key] = [PackedVector3Array(), PackedColorArray(), PackedVector2Array(), PackedInt32Array()]
				var g: Array = groups[key]
				var base := (g[0] as PackedVector3Array).size()
				var nv: PackedVector3Array = g[0]
				var nc: PackedColorArray = g[1]
				var nu: PackedVector2Array = g[2]
				var ni: PackedInt32Array = g[3]
				for i in vs.size():
					var p := xf * vs[i]
					nv.append(Vector3((p.x - 12.0) * SQ, p.y * SQ, (p.z + 8.0) * SQ))
					var l: Color = Color.WHITE if glow or cs == null else cs[i]
					nc.append(Color(minf(1.0, col.r * l.r), minf(1.0, col.g * l.g), minf(1.0, col.b * l.b)))
					if key != "flat": nu.append(us[i] if us != null else Vector2.ZERO)
				if ix.is_empty():
					for i in vs.size(): ni.append(base + i)
				else:
					for i in ix: ni.append(base + i)
				groups[key] = [nv, nc, nu, ni]
		root.free()
		var out := ArrayMesh.new()
		var tris := 0
		for key in groups:
			var g: Array = groups[key]
			var ar := []
			ar.resize(Mesh.ARRAY_MAX)
			ar[Mesh.ARRAY_VERTEX] = g[0]
			ar[Mesh.ARRAY_COLOR] = g[1]
			if key != "flat":
				ar[Mesh.ARRAY_TEX_UV] = g[2]
				DirAccess.copy_absolute("%s/tex/%s" % [a[0], key], "%s/tex/%s" % [a[1], key])
			ar[Mesh.ARRAY_INDEX] = g[3]
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ar)
			out.surface_set_name(out.get_surface_count() - 1, key)
			tris += (g[3] as PackedInt32Array).size() / 3
		out.resource_name = id
		var f := "%s/%s.res" % [a[1], id]
		var err := ResourceSaver.save(out, f, ResourceSaver.FLAG_COMPRESS)
		print("%s: %d triangles, %d surfaces, %d KB %s" % [id, tris, out.get_surface_count(), FileAccess.get_file_as_bytes(f).size() / 1024, "" if err == OK else "SAVE FAILED"])
	quit()
