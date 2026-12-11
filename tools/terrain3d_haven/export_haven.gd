extends SceneTree
# Haven heightmap from the game's own Surface.sample (the terrain already in the game), for Terrain3D.
var done := false
func _process(_d):
	if done: return true
	done = true
	var Surface = load("res://scripts/surface.gd")
	var pid := "solara_haven"
	var N := int(OS.get_environment("HN")) if OS.get_environment("HN") != "" else 513
	var size := 5000.0
	var img := Image.create(N, N, false, Image.FORMAT_RF)
	var col := Image.create(N, N, false, Image.FORMAT_RGB8)
	var lo := 1e9; var hi := -1e9
	var t0 := Time.get_ticks_msec()
	for j in N:
		if j % 32 == 0: print("row ", j, " ", Time.get_ticks_msec() - t0, " ms")
		for i in N:
			var gx := -size * 0.5 + size * i / (N - 1)
			var gz := -size * 0.5 + size * j / (N - 1)
			var s: Array = Surface.sample(pid, gx, gz)
			var h: float = s[0]
			lo = min(lo, h); hi = max(hi, h)
			img.set_pixel(i, j, Color(h, 0, 0))
			col.set_pixel(i, j, s[1])
	img.save_exr("res://haven_height.exr", true)
	col.save_png("res://haven_color.png")
	print("HAVEN height range ", lo, " .. ", hi)
	quit()
	return true
