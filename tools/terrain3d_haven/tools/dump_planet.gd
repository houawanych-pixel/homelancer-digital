extends Node
func _ready() -> void:
	var pid := ""
	for k in Surface.PLANETS:
		if str(Surface.PLANETS[k].get("name","")).to_lower() == "haven": pid = str(k)
	var P: Dictionary = Surface.PLANETS[pid]
	print("HAVEN id=", pid, " grid=", Surface.grid(pid), " tiles=", P["tiles"], " botw=", Surface.botw(pid), " locs=", P.get("locations",[]).size())
	var g := Surface.grid(pid)
	var span := float(g) * Surface.TILE
	var N := 1024 * g
	var hi := Image.create(N, N, false, Image.FORMAT_RF)
	var ci := Image.create(N, N, false, Image.FORMAT_RGB8)
	var mn := 1e9; var mx := -1e9
	var t0 := Time.get_ticks_msec()
	for j in N:
		for i in N:
			var gx := -Surface.EDGE + (i + 0.5) / N * span
			var gz := -Surface.EDGE + (j + 0.5) / N * span
			var s: Array = Surface.sample(pid, gx, gz)
			var h := float(s[0]); mn = minf(mn, h); mx = maxf(mx, h)
			hi.set_pixel(i, j, Color(h, 0, 0))
			var c: Color = s[1]; c.a = 1.0
			ci.set_pixel(i, j, c)
	hi.save_exr("/home/claude/haven_dump/haven_height.exr", true)
	ci.save_png("/home/claude/haven_dump/haven_color.png")
	var f := FileAccess.open("/home/claude/haven_dump/haven.json", FileAccess.WRITE)
	f.store_string(JSON.stringify({"id": pid, "grid": g, "tiles": P["tiles"], "span_m": span, "px": N, "min": mn, "max": mx, "sea": Surface.BIOMES[str(P["tiles"][0])].get("sea"), "biome": Surface.BIOMES[str(P["tiles"][0])].keys(), "locations": P.get("locations", [])}, " "))
	print("DUMP done ", N, "px ", mn, "..", mx, " in ", Time.get_ticks_msec() - t0, " ms")
	get_tree().quit()
