extends SceneTree
## 1,600 deals of the random ships and facilities (scripts/card_shuffle.gd): every one found, and what must stay put on a ship stays put.
##   godot --headless --path . -s tools/shipgen/shuffle_test.gd
func _init() -> void:
	var worst := 0; var tot := 0; var n := 0; var bad := 0; var t0 := Time.get_ticks_msec(); var tm := 0; var seen := {}; var why := {}; var put := {}; var moved := 0
	for w in ["ship", "facility"]:
		for f in ["unity", "elyza", "covenant", "solarion", "orion", "savagers", "liberator", "imperium"]:
			for i in 40:
				var t := Time.get_ticks_msec()
				var b: Dictionary = CardShuffle.board("shuffle:%s:%s:%d" % [w, f, i])
				tm = maxi(tm, Time.get_ticks_msec() - t); n += 1; tot += CardShuffle.last_tries; worst = maxi(worst, CardShuffle.last_tries)
				if b.is_empty(): bad += 1
				elif w == "ship":
					var fx := str(b["start"]) + str((b["fleet"]["targets"] as Dictionary).keys().map(func(g): return b["fleet"]["targets"][g]["at"])) + str(b["fleet"]["elev"]) + str((b["rooms"] as Dictionary).keys().filter(func(k): return "lift" in k or "stairs" in k).map(func(k): return b["rooms"][k]["r"]))
					if put.has(f) and put[f] != fx: moved += 1
					put[f] = fx
				if not b.is_empty(): seen[hash(str((b["rooms"] as Dictionary).keys()) + str(b["start"]))] = true
	print("deals %d failed %d tries avg %.1f worst %d slowest %d ms, avg %d ms, different %d, ships whose fixed parts moved %d" % [n, bad, float(tot) / n, worst, tm, (Time.get_ticks_msec() - t0) / n, seen.size(), moved])
	var r := RandomNumberGenerator.new(); r.seed = 5
	for i in 300:
		var b2: Dictionary = CardShuffle._deal("ship" if i % 2 == 0 else "facility", "unity", r)
		var c := "no room" if b2.is_empty() else CardShuffle.check(b2); why[c.left(26)] = int(why.get(c.left(26), 0)) + 1
	print(why)
	quit()
