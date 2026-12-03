class_name CityTheme
## v13.394 (owner: "build the other allies' and rivals' cities in their colour theme, change the building order,
## similar to New Terra"): which theme (Data.CITY_THEMES) a world's cities wear: its owner's (Surface.planet_sides),
## "Enemy" on a world no side holds, New Terra's own Unity look on New Terra.

static var _cache := {}

static func of(pid: String) -> Dictionary:
	if _cache.has(pid): return _cache[pid]
	var f := "Unity"
	if pid != "new_terra" and Surface.PLANETS.has(pid):
		var sides: Array = Surface.planet_sides(pid, Surface.PLANETS[pid])
		f = str(sides[0]) if not sides.is_empty() else "Enemy"
	var th: Dictionary = (Data.CITY_THEMES.get(f, Data.CITY_THEMES["Unity"]) as Dictionary).duplicate()
	th["faction"] = f
	_cache[pid] = th
	return th

static var _mats := {}
## The city kit's material in this world's colours (one per theme, shared).
static func material(pid: String) -> ShaderMaterial:
	var th := of(pid)
	var f: String = th["faction"]
	if _mats.has(f): return _mats[f]
	var m: ShaderMaterial = CityTowers.material().duplicate()
	var c: Color = th["panel"]
	m.set_shader_parameter("panel_tint", Vector3(c.r, c.g, c.b))
	c = th["trim"]
	m.set_shader_parameter("trim_to", Vector3(c.r, c.g, c.b))
	c = th["glass"]
	m.set_shader_parameter("glass_tint", Vector3(c.r, c.g, c.b))
	c = th["lit"]
	m.set_shader_parameter("lit_col", Vector3(c.r, c.g, c.b))
	_mats[f] = m
	return m

## This world's glowing trim colour (for parts built with their own material: lamps, bollards, hover pads).
static func trim(pid: String) -> Color:
	return of(pid)["trim"]
