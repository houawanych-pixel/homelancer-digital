extends SceneTree
func _init():
	var bad := 0; var n := 0
	for k in DirAccess.get_directories_at("res://assets/chars3d"):
		var files := []
		for f in DirAccess.get_files_at("res://assets/chars3d/" + k):
			if f.ends_with(".glb"): files.append(f)
		files.sort()
		if files.size() != 12: print("BAD count ", k, " ", files.size()); bad += 1
		for i in files.size():
			var p: String = "res://assets/chars3d/%s/%s" % [k, files[i]]
			var ps: PackedScene = load(p)
			if ps == null: print("MISSING ", p); bad += 1; continue
			var inst := ps.instantiate()
			var sk := inst.find_children("*", "Skeleton3D", true, false)
			var ap := inst.find_children("*", "AnimationPlayer", true, false)
			var ok := sk.size() == 1 and (sk[0] as Skeleton3D).get_bone_count() == (23 if i < 6 else 22) and ap.size() == 1 and (ap[0] as AnimationPlayer).has_animation("Walk") and (ap[0] as AnimationPlayer).has_animation("Idle")
			var gun := inst.find_child("Weapon", true, false) != null
			if not ok or gun != (i < 6): print("BAD ", p, " bones/anims ", ok, " gun ", gun); bad += 1
			n += 1
			inst.free()
	print("FACTION CHARS ", n, " loaded, ", bad, " bad")
	quit()
