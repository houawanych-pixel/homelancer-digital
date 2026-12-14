class_name TowerBreak
extends Node3D
## v13.471 (owner, Dec 12: "destructible buildings test on Haven's city. Each building stays one solid model until a
## missile hits it. Then only the area around the hit swaps to blocks in the building's colours. Hit those blocks again
## and they break loose and fall as debris; if enough of the bottom goes, the part above comes down. Not the capitol
## dock building."):
## the city's towers (CityTowers, the solid models standing on the 5 m block podiums) stay one cheap mesh until a blast
## reaches them. Then:
##   1. the tower's mesh is cut away inside the blast (a hole in the shader: no new mesh) and that piece of wall is
##      filled with blocks (Data.TOWER_VOXEL cubes) in the world's own tower colours: panel, glass, a trim line;
##   2. a blast that reaches those blocks breaks them loose: they fly and tumble as debris and settle on the ground;
##   3. when a 5 m band of a tower has lost Data.TOWER_COLLAPSE_FRAC of its wall, everything of that tower above the band
##      comes down: it tips and falls as one piece, then bursts into debris where it lands, and its solid goes.
## The capitol and the skyways (CityTowers.city_links) are not towers: they are never touched. The 5 m block podiums
## under the towers already break like the ground (BlockField).
## Works in the tile frame (the frame tower solids and the player share in surface mode).

var space: Node = null
var pid := ""
var tile := 0
var towers: Array = []        # [{parts: [AABB], live: [bool], centre: Vector2, base: float, top: float, fallen: bool, broken: {band: count}}]
var cuts: Array = []          # [Vector4(x, y, z, r)] holes in the tower meshes
var box_cuts: Array = []      # [[Vector3 lo, Vector3 hi]] whole pieces gone (a fallen top)
var vox := {}                 # Vector3i cell -> {"t": tower, "c": Color}
var debris: Array = []        # [{node, vel, spin, rest, life}]
var falling: Array = []       # [{node, vel, ang, axis, t, cells: [Vector3 local], tower}]
var hits := 0                 # (tests) blasts that reached a tower
var made := 0                 # (tests) blocks made from tower wall
var broke := 0                # (tests) blocks broken loose
var floor_broke := 0          # (tests) floor pieces knocked out (v13.479)
var collapsed := 0            # (tests) towers that came down
var last_mode := ""            # (tests) how the last tower came down: "tip" or "drop"
var last_gone := 0.0          # (tests) share of the wall gone round the cut
var last_pieces := 0          # (tests) chunks it was given
var crumbled := 0             # (tests) chunks shed while dropping
var merged := 0               # (tests) settled pieces merged into the rubble object
var landed := 0               # (tests) falling tops that burst on the ground
var _hit_at := Vector4(0, 0, 0, -1)
var fell_loose := 0           # (tests) v13.508 hanging blocks that fell because nothing held them
var _mm: MultiMeshInstance3D
var rubble: Array = []        # v13.472: settled pieces merged into one object: [{x: Transform3D, c: Color, life}]
var _rm: MultiMeshInstance3D
var _rubble_dirty := false
var _fm: MultiMeshInstance3D  # v13.473: the floors inside holed towers
var _fmat: ShaderMaterial
var _slabs: Array = []   # v13.479: [AABB, tower index] of every floor drawn now (shots can hit them)
var _dirty := false
var _theme := {}
var _tone_col := Color(0.1, 0.12, 0.15)   # (the tower being turned into blocks right now)
var _box: BoxMesh
var _mat: StandardMaterial3D

func setup(sp: Node, planet: String, t: int) -> void:
	space = sp
	pid = planet
	tile = t
	_theme = CityTheme.of(pid)
	towers.clear()
	if not (Data.TOWER_BREAK and Data.CITY_TOWERS and CityPlan.is_city_tile(pid, tile)): return
	var cr := CityPlan.rect(pid, tile)
	for rz in cr.size.y:
		for rx in cr.size.x:
			for tw in CityPlan.towers(pid, tile, cr.position + Vector2i(rx, rz)):
				var ps: Array = CityTowers.solids(tw)
				if ps.is_empty(): continue
				var lo := INF
				var hi := -INF
				for a: AABB in ps:
					lo = minf(lo, a.position.y)
					hi = maxf(hi, a.end.y)
				var live: Array = []
				live.resize(ps.size())
				live.fill(true)
				towers.append({"parts": ps, "live": live, "centre": tw["c"], "base": lo, "top": hi, "fallen": false, "broken": {}, "side": {}, "main": bool(tw.get("main", false)),
					"col": _own_colour(tw)})
	_box = BoxMesh.new()
	_box.size = Vector3.ONE * Data.TOWER_VOXEL * 0.96
	_mat = StandardMaterial3D.new()
	_mat.vertex_color_use_as_albedo = true
	_mat.roughness = 0.35
	_mat.metallic = 0.5
	_box.material = _mat
	_mm = MultiMeshInstance3D.new()
	_mm.name = "TowerBlocks"
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = _box
	_mm.multimesh = mm
	add_child(_mm)
	var ub := BoxMesh.new()
	ub.material = _mat
	_rm = MultiMeshInstance3D.new()
	_rm.name = "TowerRubble"
	var rm := MultiMesh.new()
	rm.transform_format = MultiMesh.TRANSFORM_3D
	rm.use_colors = true
	rm.mesh = ub
	_rm.multimesh = rm
	add_child(_rm)
	var fb := BoxMesh.new()
	_fmat = ShaderMaterial.new()   # v13.479: floors in the tower's own colour, darker, with the same ragged holes as the walls
	_fmat.shader = _floor_shader()
	fb.material = _fmat
	_fm = MultiMeshInstance3D.new()
	_fm.name = "TowerFloors"
	var fmm := MultiMesh.new()
	fmm.transform_format = MultiMesh.TRANSFORM_3D
	fmm.use_colors = true
	fmm.mesh = fb
	_fm.multimesh = fmm
	add_child(_fm)
	_push_cuts()

## Where the segment a -> b first meets a standing tower wall or one of its blocks (Vector3.INF if it doesn't).
func ray(a: Vector3, b: Vector3) -> Vector3:
	if towers.is_empty(): return Vector3.INF
	var seg := b - a
	var L := seg.length()
	if L < 0.001: return Vector3.INF
	var bb := AABB(a, Vector3.ZERO).expand(b).grow(1.0)
	var best := INF
	for t in towers:
		var ps: Array = t["parts"]
		var lv: Array = t["live"]
		for i in ps.size():
			if not lv[i]: continue
			var p: AABB = ps[i]
			if not p.intersects(bb): continue
			var hit = p.intersects_segment(a, b)
			if hit == null: continue
			var hp: Vector3 = hit
			var d := a.distance_to(hp)
			if d >= best: continue
			if _in_cut(hp) and not _vox_near(hp): continue   # (a hole: the shot goes on through it)
			best = d
	for st in _slabs:   # v13.479: the floors inside a holed tower stop a shot too
		var f: AABB = st[0]
		if not f.intersects(bb): continue
		var fh = f.intersects_segment(a, b)
		if fh == null: continue
		var fp: Vector3 = fh
		var fd := a.distance_to(fp)
		if fd < best and not _in_cut(fp): best = fd
	if best == INF: return Vector3.INF
	return a + seg / L * best

func _in_cut(p: Vector3) -> bool:
	for c: Vector4 in cuts:
		if p.distance_to(Vector3(c.x, c.y, c.z)) < reach(c, p) - 0.5: return true
	return false

## v13.476 (owner: "not a circle cutout, a more realistic cutout"): how far a hole reaches toward p: a ragged edge, from
## half to a little over the blast radius, different for every hole. The tower shader (city_towers.gd, cut_reach) uses the
## very same formula, so the drawn hole and the blocks round it agree.
static func reach(c: Vector4, p: Vector3) -> float:
	var q := p + Vector3(c.x, c.y, c.z) * 0.13
	var j := sin(q.x * 0.31 + sin(q.y * 0.47) * 1.7) * cos(q.z * 0.37 - q.y * 0.23)
	j += 0.5 * sin(q.y * 0.83 + q.x * 0.29 - q.z * 0.19) * sin(q.z * 0.71 + q.x * 0.53)
	j += 0.25 * sin(q.x * 1.9 + q.y * 1.3) * sin(q.z * 2.1 - q.y * 1.7)
	return c.w * (0.8 + 0.3 * j / 1.75)

## v13.472 (owner, Dec 12: "it seems like I can't fly inside it ... can it just be like a subtraction?"): a blown hole
## is cut out of the tower's solid too. A spot in a hole with no blocks left in it lets the ship through.
func passable(p: Vector3) -> bool:
	return _in_cut(p) and not vox.has(_cell(p))

## A tower part with a hole blown in it is a hollow shell: the ship can be inside it (its walls are one block thick).
func holed(a: AABB) -> bool:
	for c: Vector4 in cuts:
		if a.grow(c.w).has_point(Vector3(c.x, c.y, c.z)): return true
	return false

## v13.473 (owner, Dec 12: "we need some floors in there ... mech size floors"): a holed tower part gets floor slabs
## inside, one every Data.TOWER_FLOOR_H (tall enough for a 6 m mech to fly in and land), only once it has a hole.
func floors_of(a: AABB) -> Array:
	var out: Array = []
	var w: float = Data.TOWER_VOXEL
	var lo := a.position + Vector3(w, 0, w)
	var sz := a.size - Vector3(w * 2.0, 0, w * 2.0)
	if sz.x <= 0.0 or sz.z <= 0.0: return out
	var y: float = a.position.y + Data.TOWER_FLOOR_H
	while y < a.end.y - 3.0:
		out.append(AABB(Vector3(lo.x, y - Data.TOWER_FLOOR_T, lo.z), Vector3(sz.x, Data.TOWER_FLOOR_T, sz.z)))
		y += Data.TOWER_FLOOR_H
	return out

func floor_slabs() -> Array:
	var out: Array = []
	for st in _floor_slabs_t(): out.append(st[0])
	return out

func _floor_slabs_t() -> Array:
	var out: Array = []
	if cuts.is_empty(): return out
	for ti in towers.size():
		var t: Dictionary = towers[ti]
		var ps: Array = t["parts"]
		var lv: Array = t["live"]
		for i in ps.size():
			if lv[i] and holed(ps[i]):
				for f in floors_of(ps[i]): out.append([f, ti])
	return out

## v13.479 (owner, Dec 13: "if you hit the floor, don't you think you should have a chunk cut out of the floor too?"):
## floors draw with the towers' hole formula (cut_reach), so a blast near a floor takes a ragged bite out of it too.
func _floor_shader() -> Shader:
	var sh := Shader.new()
	sh.code = """shader_type spatial;
uniform vec4 cut_s[32];
uniform int cut_n = 0;
varying vec3 wpos;
float cut_reach(vec4 c, vec3 p) {
	vec3 q = p + c.xyz * 0.13;
	float j = sin(q.x * 0.31 + sin(q.y * 0.47) * 1.7) * cos(q.z * 0.37 - q.y * 0.23);
	j += 0.5 * sin(q.y * 0.83 + q.x * 0.29 - q.z * 0.19) * sin(q.z * 0.71 + q.x * 0.53);
	j += 0.25 * sin(q.x * 1.9 + q.y * 1.3) * sin(q.z * 2.1 - q.y * 1.7);
	return c.w * (0.8 + 0.3 * j / 1.75);
}
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float soot = 0.0;
	for (int i = 0; i < cut_n; i++) {
		float re = cut_reach(cut_s[i], wpos);
		float d = distance(wpos, cut_s[i].xyz);
		if (d < re) discard;
		soot = max(soot, 1.0 - smoothstep(re, re + cut_s[i].w * 0.6, d));
	}
	ALBEDO = COLOR.rgb * (1.0 - 0.75 * soot);
	ROUGHNESS = 0.85;
}
"""
	return sh

func _redraw_floors() -> void:
	if _fm == null: return
	_slabs = _floor_slabs_t()
	var mm := _fm.multimesh
	mm.instance_count = _slabs.size()
	for i in _slabs.size():
		var b: AABB = _slabs[i][0]
		mm.set_instance_transform(i, Transform3D(Basis().scaled(b.size), b.get_center()))
		mm.set_instance_color(i, _floor_col(int(_slabs[i][1])))

## A floor's colour: its tower's own colour, darker than the blocks (the inside, out of the light).
func _floor_col(ti: int) -> Color:
	return (towers[ti]["col"] as Color).darkened(Data.TOWER_BLOCK_DARKEN + Data.TOWER_FLOOR_DARKEN)

func _vox_near(p: Vector3) -> bool:
	return vox.has(_cell(p))

func _cell(p: Vector3) -> Vector3i:
	var s: float = Data.TOWER_VOXEL
	return Vector3i(floori(p.x / s), floori(p.y / s), floori(p.z / s))

func _centre(c: Vector3i) -> Vector3:
	var s: float = Data.TOWER_VOXEL
	return (Vector3(c) + Vector3(0.5, 0.5, 0.5)) * s

## A blast at p of this kind (Data.BLOCK_BLAST). Returns true if it reached a tower.
func hit(p: Vector3, kind: String) -> bool:
	if towers.is_empty(): return false
	var r: float = (Data.BLOCK_BLAST.get(kind, Data.BLOCK_BLAST["gun"]) as Array)[0]
	var touched := {}   # tower index -> true
	# 1. blocks already made that the blast reaches break loose
	var s: float = Data.TOWER_VOXEL
	var lo := _cell(p - Vector3(r, r, r))
	var hi := _cell(p + Vector3(r, r, r))
	var loose: Array = []
	for x in range(lo.x, hi.x + 1):
		for y in range(lo.y, hi.y + 1):
			for z in range(lo.z, hi.z + 1):
				var c := Vector3i(x, y, z)
				if not vox.has(c): continue
				if _centre(c).distance_to(p) > r: continue
				loose.append(c)
	var fresh := {}
	for c in loose:
		var v: Dictionary = vox[c]
		var ti: int = v["t"]
		touched[ti] = true
		var t: Dictionary = towers[ti]
		var band := int(floor(_centre(c).y / Data.BLOCK_MIN))
		t["broken"][band] = int(t["broken"].get(band, 0)) + 1
		var mid2 := t["centre"] as Vector2   # v13.475: which side of its own part (the wall it was made from) it went from
		if v.has("a"):
			var pa: AABB = t["parts"][int(v["a"])]
			mid2 = Vector2(pa.get_center().x, pa.get_center().z)
		var off := Vector2(p.x, p.z) - mid2   # (the side the blast came in from: a thin tower's blast goes right through)
		t["side"][band] = (t["side"].get(band, Vector2.ZERO) as Vector2) + (off.normalized() if off.length() > 0.01 else Vector2.ZERO)
		_throw(_centre(c), v["c"], p)
		vox.erase(c)
		broke += 1
	# 2. standing wall the blast reaches (outside the holes made before) turns into blocks
	var made_here := 0
	for ti in towers.size():
		var t: Dictionary = towers[ti]
		var ps: Array = t["parts"]
		var lv: Array = t["live"]
		for i in ps.size():
			if not lv[i]: continue
			var a: AABB = ps[i]
			if not a.grow(r).has_point(p): continue
			var c0 := _cell(Vector3(maxf(a.position.x, p.x - r), maxf(a.position.y, p.y - r), maxf(a.position.z, p.z - r)))
			var c1 := _cell(Vector3(minf(a.end.x, p.x + r), minf(a.end.y, p.y + r), minf(a.end.z, p.z + r)))
			for x in range(c0.x, c1.x + 1):
				for y in range(c0.y, c1.y + 1):
					for z in range(c0.z, c1.z + 1):
						var c := Vector3i(x, y, z)
						var q := _centre(c)
						if q.distance_to(p) > reach(Vector4(p.x, p.y, p.z, r), q): continue
						if not a.has_point(q): continue
						var edge := minf(minf(minf(q.x - a.position.x, a.end.x - q.x), minf(q.z - a.position.z, a.end.z - q.z)), minf(q.y - a.position.y, a.end.y - q.y))
						if edge > s * 1.01: continue   # (only the wall: the towers are shells)
						if vox.has(c) or _in_cut(q) or loose.has(c): continue
						_tone_col = t["col"]
						fresh[c] = {"t": ti, "c": _tone(q, a), "a": i}
						touched[ti] = true
	# 2b. v13.479: a floor the blast reaches loses a ragged chunk (the cut below hides it); its pieces fall as debris
	for st in _slabs:
		var f: AABB = st[0]
		if not f.grow(r).has_point(p): continue
		var ti: int = st[1]
		var fy := f.get_center().y
		var fc := _floor_col(ti)
		var n := 0
		var x := maxf(f.position.x, p.x - r) + s * 0.5
		while x < minf(f.end.x, p.x + r) and n < Data.TOWER_FLOOR_CHUNKS:
			var z := maxf(f.position.z, p.z - r) + s * 0.5
			while z < minf(f.end.z, p.z + r) and n < Data.TOWER_FLOOR_CHUNKS:
				var q := Vector3(x, fy, z)
				if q.distance_to(p) < reach(Vector4(p.x, p.y, p.z, r), q) and not _in_cut(q):
					_throw(q, fc.lightened(randf_range(-0.05, 0.05)) if randf() < 0.5 else fc, p)
					floor_broke += 1
					n += 1
					touched[ti] = true
				z += s
			x += s
	for c in fresh:
		vox[c] = fresh[c]
		made_here += 1
	made += made_here
	if touched.is_empty(): return false
	hits += 1
	cuts.append(Vector4(p.x, p.y, p.z, r))
	if cuts.size() > Data.TOWER_CUTS_MAX: cuts.remove_at(0)
	_push_cuts()
	_dirty = true
	_hit_at = Vector4(p.x, p.y, p.z, r)
	for ti in touched: _check_collapse(ti)
	for ti in touched: _drop_unsupported(ti)
	_settle_vox(p, r)
	return true

## The block's colour: the tower's own look at that spot. v13.472 (owner, Dec 12: "why are they so colourful? they
## should be based more on the object itself, a darker tone"): the towers are dark glass on a black frame grid, so the
## blocks are that dark glass, a little lighter or darker block by block, some black like the frames; blocks deeper
## in than the outer wall are darker still (the inside). No white bands, no glowing trim stripes.
func _tone(q: Vector3, a: AABB) -> Color:
	var base: Color = _tone_col
	var h := absf(sin(q.x * 12.9898 + q.z * 78.233 + q.y * 3.1) * 43758.5453)
	h -= floorf(h)
	return base.darkened(Data.TOWER_BLOCK_DARKEN + (h - 0.5) * Data.TOWER_BLOCK_VARY)   # v13.476 (owner: "one colour, the building's own, a bit darker, not all these different block colours")

## v13.476: a tower's own colour: the material most of its wall is made of (white panel, dark glass or dark metal), in
## this world's tints.
func _own_colour(tw: Dictionary) -> Color:
	var area := {}
	for p in CityTowers.parts(tw):
		var k := str(p["k"])
		if not (k in ["white", "glass", "dark", "solid", "pod"]): continue
		var sz: Vector3 = p["s"]
		area[k] = float(area.get(k, 0.0)) + 2.0 * (sz.x + sz.z) * sz.y
	var best := "glass"
	var most := -1.0
	for k in area:
		if area[k] > most: most = area[k]; best = k
	var tint: Color = _theme.get("glass", Color.WHITE)
	match best:
		"white", "solid", "pod": return (_theme.get("panel", Color(0.92, 0.92, 0.9)) as Color) * Color(0.94, 0.94, 0.94)
		"dark": return Color(0.17, 0.18, 0.2)
	return Color(0.1, 0.12, 0.15) * tint

func _check_collapse(ti: int) -> void:
	var t: Dictionary = towers[ti]
	if t["fallen"]: return
	# v13.508 (owner, Dec 14: "there's parts floating in the air after I already destroyed the base ... everything should
	# be tumbling down, tipping over"): besides the count of blocks knocked out, look at what is really left of the wall
	# at every height: where the holes (wherever they came from, how many shots) have taken most of the wall round the
	# tower, it comes down from there.
	var lo_y := INF
	var hi_y := -INF
	for i in (t["parts"] as Array).size():
		if not t["live"][i]: continue
		lo_y = minf(lo_y, (t["parts"][i] as AABB).position.y)
		hi_y = maxf(hi_y, (t["parts"][i] as AABB).end.y)
	# (only the heights this shot could have changed: round the last hit)
	if _hit_at.w > 0.0:
		lo_y = maxf(lo_y, _hit_at.y - _hit_at.w * 1.2)
		hi_y = minf(hi_y, _hit_at.y + _hit_at.w * 1.2)
	if lo_y < hi_y:
		var yb := lo_y + Data.BLOCK_MIN * 0.5
		while yb < hi_y:
			var cs := _cut_shape(t["parts"], t["live"], yb)
			if float(cs[0]) >= Data.TOWER_COLLAPSE_FRAC:
				if OS.has_environment("HL_TOWERBREAK"): print("[towerbreak] tower %d wall gone %.2f at y %.0f: collapse" % [ti, float(cs[0]), yb])
				_collapse(ti, maxf(lo_y, yb - Data.BLOCK_MIN * 0.5))
				return
			yb += Data.BLOCK_MIN
	var ps: Array = t["parts"]
	var lv: Array = t["live"]
	var s: float = Data.TOWER_VOXEL
	var bands: Array = (t["broken"] as Dictionary).keys()
	bands.sort()
	for band in bands:
		var y := (float(band) + 0.5) * Data.BLOCK_MIN
		var per := 0.0   # the wall's length round the tower at this height (in blocks, one 5 m band = 2 layers)
		for i in ps.size():
			if not lv[i]: continue
			var a: AABB = ps[i]
			if y < a.position.y or y > a.end.y: continue
			per += 2.0 * (a.size.x + a.size.z) / s
		if per <= 0.0: continue
		var gone: float = float(t["broken"][band]) / (per * Data.BLOCK_MIN / s)
		if gone >= Data.TOWER_COLLAPSE_FRAC:
			_collapse(ti, float(band) * Data.BLOCK_MIN)
			return

## Everything of tower ti above height y comes down.
func _collapse(ti: int, y: float) -> void:
	var t: Dictionary = towers[ti]
	_tone_col = t["col"]
	t["fallen"] = true
	collapsed += 1
	var ps: Array = t["parts"]
	var lv: Array = t["live"]
	var cells: Array = []
	var cen2: Vector2 = t["centre"]
	var pivot := Vector3(cen2.x, y, cen2.y)
	var step: float = Data.TOWER_FALL_BLOCK
	var cols: Array = []
	var vol := 0.0   # (v13.475) how much building comes down
	for i in ps.size():
		var a: AABB = ps[i]
		if lv[i] and a.end.y > y: vol += a.size.x * a.size.z * (a.end.y - maxf(a.position.y, y))
	var cut := _cut_shape(ps, lv, y + Data.BLOCK_MIN * 0.5)
	var gone_frac: float = cut[0]
	var lean: Vector2 = cut[1]
	for i in ps.size():
		if not lv[i]: continue
		var a: AABB = ps[i]
		if a.end.y <= y: continue
		var lo := Vector3(a.position.x, maxf(a.position.y, y), a.position.z)
		box_cuts.append([lo - Vector3(0.6, 0.0, 0.6), a.end + Vector3(0.6, 0.6, 0.6)])   # (a little wider than the part: its own wall faces go too)
		# the falling piece: this part's walls (and roof) as coarse blocks
		var nx := maxi(1, int(round(a.size.x / step)))
		var nz := maxi(1, int(round(a.size.z / step)))
		var ny := maxi(1, int(round((a.end.y - lo.y) / step)))
		for ix in nx:
			for iy in ny:
				for iz in nz:
					if not (ix == 0 or iz == 0 or ix == nx - 1 or iz == nz - 1 or iy == ny - 1): continue
					var q := Vector3(lo.x + (ix + 0.5) * a.size.x / nx, lo.y + (iy + 0.5) * (a.end.y - lo.y) / ny, lo.z + (iz + 0.5) * a.size.z / nz)
					cells.append(q - pivot)
					cols.append(_tone(q, a))
		if a.position.y >= y: lv[i] = false
		else:   # the part the cut runs through keeps its foot
			ps[i] = AABB(a.position, Vector3(a.size.x, y - a.position.y, a.size.z))
	# the blocks above the cut go with it
	for c in vox.keys():
		if int(vox[c]["t"]) == ti and _centre(c).y > y:
			vox.erase(c)
	_dirty = true
	_push_cuts()
	_rebuild_solids()
	if cells.is_empty(): return
	var node := MultiMeshInstance3D.new()
	node.name = "FallingTop"
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var bm := BoxMesh.new()
	bm.size = Vector3.ONE * step * 0.98
	bm.material = _mat
	mm.mesh = bm
	mm.instance_count = cells.size()
	for k in cells.size():
		mm.set_instance_transform(k, Transform3D(Basis(), cells[k]))
		mm.set_instance_color(k, cols[k])
	node.multimesh = mm
	add_child(node)
	node.position = pivot
	# v13.475 (owner: "if they make a certain cut, like a tree, then it would tip over ... take out the whole base and
	# it crumbles down like a real building"): the way the wall went decides the fall. Blown out on one side, the top
	# tips over toward that side like a felled tree; blown out all round, it drops straight down and crumbles from the
	# bottom as it comes, floor by floor.
	var mode := "drop" if gone_frac >= Data.TOWER_DROP_FRAC or lean.length() < Data.TOWER_TIP_OFF * float(cut[2]) else "tip"
	last_mode = mode
	last_gone = gone_frac
	var dir := lean.normalized() if mode == "tip" else Vector2.RIGHT
	# how big a mess: the chunks scale with how much building comes down (owner: "two hundred is a lot ... if you cut
	# it halfway, like you're blowing up half the building")
	var pieces := clampi(int(vol / Data.TOWER_CHUNK_VOL), Data.TOWER_LAND_MIN, Data.TOWER_LAND_PIECES)
	last_pieces = pieces
	falling.append({"node": node, "vel": Vector3.ZERO, "ang": 0.0, "spin": 0.05 if mode == "tip" else 0.0, "axis": Vector3(dir.y, 0, -dir.x).normalized(),
		"cells": cells, "cols": cols, "t": 0.0, "tower": ti, "mode": mode, "pieces": pieces, "shed": 0.0, "lean": dir})

## v13.508: a part still standing must stand on something: the ground, or another standing part right under it. Parts
## left with nothing under them (the part below fell, or the floor they sat on is gone) come down and tip over.
func _drop_unsupported(ti: int) -> void:
	var t: Dictionary = towers[ti]
	var ps: Array = t["parts"]
	var lv: Array = t["live"]
	var now := _held(ps, lv)
	var all_live: Array = []
	for i in ps.size(): all_live.append(true)
	var built := _held(ps, all_live)   # (parts the city itself built hanging off nothing are left as they are)
	var drop: Array = []
	for i in ps.size():
		if lv[i] and not now.has(i) and built.has(i): drop.append(i)
	if drop.is_empty(): return
	_drop_parts(ti, drop)

## Which parts stand: on the ground, on a standing part right under them, or fixed to the side of one (the same
## heights, faces touching).
func _held(ps: Array, lv: Array) -> Dictionary:
	var ok := {}
	for i in ps.size():
		var a: AABB = ps[i]
		if lv[i] and a.position.y <= _ground_y(a.get_center().x, a.get_center().z) + 1.5: ok[i] = true
	var grew := true
	while grew:
		grew = false
		for i in ps.size():
			if not lv[i] or ok.has(i): continue
			var a: AABB = ps[i]
			for j in ok.keys():
				var b: AABB = ps[j]
				var over := a.position.x < b.end.x and a.end.x > b.position.x and a.position.z < b.end.z and a.end.z > b.position.z
				var on_top := over and (absf(b.end.y - a.position.y) < 1.2 or (b.position.y < a.position.y and b.end.y > a.position.y))
				var ya := maxf(a.position.y, b.position.y)
				var yb := minf(a.end.y, b.end.y)
				var g := a.grow(1.0)
				var side := yb - ya > 2.0 and g.position.x < b.end.x and g.end.x > b.position.x and g.position.z < b.end.z and g.end.z > b.position.z
				if on_top or side:
					ok[i] = true
					grew = true
					break
	return ok

## v13.508: the given parts of tower ti fall as one piece and tip over away from the tower's middle.
func _drop_parts(ti: int, idx: Array) -> void:
	var t: Dictionary = towers[ti]
	if OS.has_environment("HL_TOWERBREAK"): print("[towerbreak] tower %d drops %d unsupported parts" % [ti, idx.size()])
	_tone_col = t["col"]
	var ps: Array = t["parts"]
	var lv: Array = t["live"]
	var step: float = Data.TOWER_FALL_BLOCK
	var lo := Vector3(INF, INF, INF)
	var hi := Vector3(-INF, -INF, -INF)
	for i in idx:
		var a: AABB = ps[i]
		lo = lo.min(a.position)
		hi = hi.max(a.end)
	var pivot := Vector3((lo.x + hi.x) * 0.5, lo.y, (lo.z + hi.z) * 0.5)
	var cells: Array = []
	var cols: Array = []
	var vol := 0.0
	for i in idx:
		var a: AABB = ps[i]
		vol += a.size.x * a.size.y * a.size.z
		box_cuts.append([a.position - Vector3(0.6, 0.0, 0.6), a.end + Vector3(0.6, 0.6, 0.6)])
		var nx := maxi(1, int(round(a.size.x / step)))
		var nz := maxi(1, int(round(a.size.z / step)))
		var ny := maxi(1, int(round(a.size.y / step)))
		for ix in nx:
			for iy in ny:
				for iz in nz:
					if not (ix == 0 or iz == 0 or ix == nx - 1 or iz == nz - 1 or iy == ny - 1 or iy == 0): continue
					var q := Vector3(a.position.x + (ix + 0.5) * a.size.x / nx, a.position.y + (iy + 0.5) * a.size.y / ny, a.position.z + (iz + 0.5) * a.size.z / nz)
					cells.append(q - pivot)
					cols.append(_tone(q, a))
		lv[i] = false
		for c in vox.keys():   # its blocks go with it
			if int(vox[c]["t"]) == ti and a.grow(0.6).has_point(_centre(c)): vox.erase(c)
	collapsed += 1
	_dirty = true
	_push_cuts()
	_rebuild_solids()
	if cells.is_empty(): return
	var node := MultiMeshInstance3D.new()
	node.name = "FallingPart"
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var bm := BoxMesh.new()
	bm.size = Vector3.ONE * step * 0.98
	bm.material = _mat
	mm.mesh = bm
	mm.instance_count = cells.size()
	for k in cells.size():
		mm.set_instance_transform(k, Transform3D(Basis(), cells[k]))
		mm.set_instance_color(k, cols[k])
	node.multimesh = mm
	add_child(node)
	node.position = pivot
	var away := Vector2(pivot.x, pivot.z) - (t["centre"] as Vector2)
	var dir := away.normalized() if away.length() > 0.5 else Vector2.from_angle(randf() * TAU)
	last_mode = "tip"
	falling.append({"node": node, "vel": Vector3.ZERO, "ang": 0.0, "spin": 0.08, "axis": Vector3(dir.y, 0, -dir.x).normalized(),
		"cells": cells, "cols": cols, "t": 0.0, "tower": ti, "mode": "tip", "pieces": clampi(int(vol / Data.TOWER_CHUNK_VOL), Data.TOWER_LAND_MIN, Data.TOWER_LAND_PIECES), "shed": 0.0, "lean": dir})

## v13.508: a loose block must hang on to something: standing wall below it or beside it (outside the holes), the
## ground, or a block that does. Blocks left hanging in the air with nothing holding them fall.
func _solid_wall_at(q: Vector3, ti: int) -> bool:
	if q.y <= _ground_y(q.x, q.z) + 0.5: return true
	if _in_cut(q): return false
	var t: Dictionary = towers[ti]
	var s: float = Data.TOWER_VOXEL
	for i in (t["parts"] as Array).size():
		if not t["live"][i]: continue
		var a: AABB = t["parts"][i]
		if not a.has_point(q): continue
		var edge := minf(minf(q.x - a.position.x, a.end.x - q.x), minf(q.z - a.position.z, a.end.z - q.z))
		if edge <= s * 1.01 or q.y >= a.end.y - s: return true
	return false

func _settle_vox(p: Vector3, r: float) -> void:
	if vox.is_empty(): return
	var s: float = Data.TOWER_VOXEL
	# only round this shot: from just under it to well above it (what it cut loose); cells on the edge of that box
	# count as held (they join the wall outside it)
	var lo := _cell(p - Vector3(r * 2.5, r * 1.2, r * 2.5))
	var hi := _cell(p + Vector3(r * 2.5, Data.TOWER_LOOSE_UP, r * 2.5))
	var area: Array = []
	for c in vox:
		if c.x >= lo.x and c.x <= hi.x and c.y >= lo.y and c.y <= hi.y and c.z >= lo.z and c.z <= hi.z: area.append(c)
	if area.is_empty(): return
	var dirs := [Vector3i(0, -1, 0), Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1), Vector3i(0, 1, 0)]
	var held := {}
	var queue: Array = []
	for c in area:
		if c.x == lo.x or c.x == hi.x or c.z == lo.z or c.z == hi.z or c.y == hi.y or c.y == lo.y:
			held[c] = true
			queue.append(c)
			continue
		var ti: int = vox[c]["t"]
		var q := _centre(c)
		for k in 5:   # below or beside (not above: nothing hangs from what is on top of it)
			var d: Vector3i = dirs[k]
			if vox.has(c + d): continue
			if _solid_wall_at(q + Vector3(d) * s, ti):
				held[c] = true
				queue.append(c)
				break
	while not queue.is_empty():
		var c: Vector3i = queue.pop_back()
		for d in dirs:
			var n: Vector3i = c + d
			if vox.has(n) and not held.has(n):
				held[n] = true
				queue.append(n)
	var gone := 0
	for c in area:
		if held.has(c) or not vox.has(c): continue
		_throw(_centre(c), vox[c]["c"], _centre(c) + Vector3(randf_range(-1, 1), 2.0, randf_range(-1, 1)), 1.0, 0.25)
		vox.erase(c)
		gone += 1
	if gone > 0:
		fell_loose += gone
		_dirty = true

## Tell the ship's collisions what is left of the towers (space.tower_solids).
func _rebuild_solids() -> void:
	if space == null or not ("tower_solids" in space): return
	var keep: Array = []
	for t in towers:
		var ps: Array = t["parts"]
		var lv: Array = t["live"]
		for i in ps.size():
			if lv[i]: keep.append(ps[i])
	keep.append_array(CityTowers.parts_solids(CityTowers.city_links(pid, tile)[0]))
	space.tower_solids = keep

func standing_parts() -> int:
	var n := 0
	for t in towers:
		for l in t["live"]: if l: n += 1
	return n

func _push_cuts() -> void:
	var m: ShaderMaterial = CityTheme.material(pid)
	var arr := PackedVector4Array()
	for c in cuts: arr.append(c)
	while arr.size() < Data.TOWER_CUTS_MAX: arr.append(Vector4(0, -1e6, 0, 0))
	m.set_shader_parameter("cut_s", arr)
	m.set_shader_parameter("cut_n", cuts.size())
	var blo := PackedVector3Array()
	var bhi := PackedVector3Array()
	for b in box_cuts:
		blo.append(b[0])
		bhi.append(b[1])
	while blo.size() < Data.TOWER_BOX_CUTS_MAX:
		blo.append(Vector3(0, -1e6, 0))
		bhi.append(Vector3(0, -1e6, 0))
	m.set_shader_parameter("cut_lo", blo.slice(0, Data.TOWER_BOX_CUTS_MAX))
	m.set_shader_parameter("cut_hi", bhi.slice(0, Data.TOWER_BOX_CUTS_MAX))
	m.set_shader_parameter("cut_bn", mini(box_cuts.size(), Data.TOWER_BOX_CUTS_MAX))
	if _fmat:
		_fmat.set_shader_parameter("cut_s", arr)
		_fmat.set_shader_parameter("cut_n", cuts.size())
	_redraw_floors()

## Forget every hole (a new tile, or leaving the planet): the towers stand whole again next visit.
func clear_cuts() -> void:
	rubble.clear()
	if _rm != null: _redraw_rubble()
	cuts.clear()
	box_cuts.clear()
	_push_cuts()

func _throw(at: Vector3, col: Color, from: Vector3, big := 1.0, speed := 1.0, life := -1.0) -> void:
	if debris.size() >= Data.TOWER_DEBRIS_MAX:
		var old: Dictionary = debris.pop_front()
		if is_instance_valid(old["node"]): old["node"].queue_free()
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	var sz: float = Data.TOWER_VOXEL * randf_range(0.45, 0.95) * big
	bm.size = Vector3(sz, sz * randf_range(0.6, 1.0), sz * randf_range(0.6, 1.0))
	var mt := StandardMaterial3D.new()
	mt.albedo_color = col
	mt.roughness = 0.7
	bm.material = mt
	mi.mesh = bm
	add_child(mi)
	mi.position = at
	var out := (at - from)
	out.y = maxf(out.y, 0.2)
	var v := (out.normalized() * randf_range(8.0, 22.0) + Vector3(randf_range(-3, 3), randf_range(2, 8), randf_range(-3, 3))) * speed
	debris.append({"node": mi, "vel": v, "spin": Vector3(randf_range(-4, 4), randf_range(-4, 4), randf_range(-4, 4)), "rest": false, "life": Data.TOWER_DEBRIS_LIFE if life < 0.0 else life})

func _ground_y(x: float, z: float) -> float:
	if space != null and space.has_method("_ground"): return float(space._ground(x, z))
	return CityPlan.ground(pid, tile)

func _process(dt: float) -> void:
	if _dirty: _redraw()
	var g: float = Data.TOWER_GRAVITY
	for d in debris:
		var n: Node3D = d["node"]
		if not is_instance_valid(n): continue
		d["life"] = float(d["life"]) - dt
		if d["rest"]: continue
		var v: Vector3 = d["vel"]
		v.y -= g * dt
		n.position += v * dt
		n.rotation += (d["spin"] as Vector3) * dt
		var gy := _ground_y(n.position.x, n.position.z) + 0.6
		if n.position.y < gy:
			n.position.y = gy
			if absf(v.y) < 3.0:
				d["rest"] = true
				v = Vector3.ZERO
				_merge(d)
			else:
				v = Vector3(v.x * 0.45, -v.y * 0.3, v.z * 0.45)
				d["spin"] = (d["spin"] as Vector3) * 0.5
		d["vel"] = v
	for k in range(debris.size() - 1, -1, -1):
		if float(debris[k]["life"]) <= 0.0:
			if is_instance_valid(debris[k]["node"]): debris[k]["node"].queue_free()
			debris.remove_at(k)
	for k in range(debris.size() - 1, -1, -1):
		if debris[k]["rest"]: debris.remove_at(k)
	for k in range(rubble.size() - 1, -1, -1):
		rubble[k]["life"] = float(rubble[k]["life"]) - dt
		if float(rubble[k]["life"]) <= 0.0:
			rubble.remove_at(k)
			_rubble_dirty = true
	if _rubble_dirty: _redraw_rubble()
	for k in range(falling.size() - 1, -1, -1):
		var f: Dictionary = falling[k]
		var node: Node3D = f["node"]
		f["t"] = float(f["t"]) + dt
		if f.get("mode", "tip") == "tip":
			f["spin"] = float(f["spin"]) + dt * 0.35
			f["ang"] = minf(float(f["ang"]) + float(f["spin"]) * dt, PI * 0.5)
		else:   # dropping straight down: it crumbles at the bottom as it comes, with a slight lean
			f["ang"] = minf(float(f["ang"]) + dt * 0.02, 0.06)
			f["shed"] = float(f["shed"]) + dt
			if float(f["shed"]) > 0.06 and f["t"] > 0.3:
				f["shed"] = 0.0
				_crumble(f)
		var v: Vector3 = f["vel"]
		v.y -= g * dt
		f["vel"] = v
		node.position += v * dt
		node.basis = Basis(f["axis"], float(f["ang"]))
		var lowest := INF
		var low_at := node.position
		var cells: Array = f["cells"]
		var stride := maxi(1, int(cells.size() / 60.0))
		for i in range(0, cells.size(), stride):
			var w: Vector3 = node.to_global(cells[i])
			if w.y < lowest:
				lowest = w.y
				low_at = w
		if lowest <= _ground_y(low_at.x, low_at.z) + 1.0 or float(f["t"]) > 12.0:
			_land(f)
			falling.remove_at(k)

## A falling top meets the ground: it bursts into debris (some of its blocks), the rest is dust.
## v13.475: what the cut looks like at height y: walk the wall round every live part at that height and see which of it
## is blown away (inside a hole). Returns [share gone, where the gap is: from the middle of the footprint toward the
## middle of the gone wall, in metres].
func _cut_shape(ps: Array, lv: Array, y: float) -> Array:
	var all_sum := Vector2.ZERO
	var gone_sum := Vector2.ZERO
	var n := 0
	var g := 0
	for i in ps.size():
		if not lv[i]: continue
		var a: AABB = ps[i]
		if y < a.position.y or y > a.end.y: continue
		var corners := [Vector2(a.position.x, a.position.z), Vector2(a.end.x, a.position.z), Vector2(a.end.x, a.end.z), Vector2(a.position.x, a.end.z)]
		for e in 4:
			var p0: Vector2 = corners[e]
			var p1: Vector2 = corners[(e + 1) % 4]
			var steps := maxi(2, int(p0.distance_to(p1) / 2.0))
			for k in steps:
				var q := p0.lerp(p1, (k + 0.5) / steps)
				all_sum += q
				n += 1
				if _in_cut(Vector3(q.x, y, q.y)):
					gone_sum += q
					g += 1
	if n == 0 or g == 0: return [0.0, Vector2.ZERO, 1.0]
	var mid := all_sum / n
	var rad := 0.0
	for i in ps.size():
		if lv[i] and y >= (ps[i] as AABB).position.y and y <= (ps[i] as AABB).end.y:
			var a: AABB = ps[i]
			rad = maxf(rad, Vector2(a.end.x, a.end.z).distance_to(mid))
			rad = maxf(rad, Vector2(a.position.x, a.position.z).distance_to(mid))
	return [float(g) / n, gone_sum / g - mid, maxf(rad, 1.0)]

## v13.475: a dropping top sheds chunks and dust from its bottom edge as it falls.
func _crumble(f: Dictionary) -> void:
	var node: Node3D = f["node"]
	var cells: Array = f["cells"]
	var cols: Array = f["cols"]
	var low := INF
	for i in range(0, cells.size(), maxi(1, cells.size() / 40)):
		low = minf(low, (cells[i] as Vector3).y)
	var picked := 0
	for k in 12:
		var i := randi() % cells.size()
		var q: Vector3 = cells[i]
		if q.y > low + Data.TOWER_FALL_BLOCK * 1.5: continue
		var w: Vector3 = node.to_global(q)
		_throw(w, (cols[i] as Color).darkened(0.2), node.to_global(Vector3(0, low + 10.0, 0)), randf_range(0.5, 1.4), 0.6, Data.TOWER_RUBBLE_LIFE)
		picked += 1
		if picked >= 3: break
	crumbled += picked

func _land(f: Dictionary) -> void:
	landed += 1
	var node: Node3D = f["node"]
	var cells: Array = f["cells"]
	var cols: Array = f["cols"]
	var n := mini(int(f.get("pieces", Data.TOWER_LAND_PIECES)), cells.size())
	var stride := maxi(1, int(float(cells.size()) / maxi(1, n)))
	var mid: Vector3 = node.to_global(Vector3.ZERO)
	# v13.472 (owner: "when it fell over it just left a little mess; it should leave a bigger mess at the bottom"):
	# big chunks, slow, so they heap up where the top came down, and they stay a good while
	for i in range(0, cells.size(), stride):
		var w: Vector3 = node.to_global(cells[i])
		_throw(w, (cols[i] as Color).darkened(0.15), mid - Vector3(0, 20, 0), randf_range(1.2, 2.4), 0.35, Data.TOWER_RUBBLE_LIFE)
	if space != null and space.has_method("_blast"):
		space._blast(mid, Data.BLAST_WING, "ground")
	node.queue_free()

## v13.472 (owner: "the pile of rubble stays there a bit, then disappears ... it becomes one object, merge after it
## settles ... it just becomes the blocks, with colours"): a piece that has come to rest leaves its own node and joins
## one rubble object (a MultiMesh of coloured blocks), so a big heap costs one draw.
func _merge(d: Dictionary) -> void:
	var n: MeshInstance3D = d["node"]
	if not is_instance_valid(n): return
	var bm: BoxMesh = n.mesh
	var col: Color = (bm.material as StandardMaterial3D).albedo_color
	var x := Transform3D(Basis.from_euler(n.rotation).scaled(bm.size), n.position)
	rubble.append({"x": x, "c": col, "life": float(d["life"])})
	merged += 1
	if rubble.size() > Data.TOWER_RUBBLE_MAX: rubble.pop_front()
	n.queue_free()
	_rubble_dirty = true

func _redraw_rubble() -> void:
	_rubble_dirty = false
	var mm := _rm.multimesh
	mm.instance_count = rubble.size()
	for i in rubble.size():
		mm.set_instance_transform(i, rubble[i]["x"])
		mm.set_instance_color(i, rubble[i]["c"])

func _redraw() -> void:
	_dirty = false
	var mm := _mm.multimesh
	mm.instance_count = vox.size()
	var i := 0
	for c in vox:
		mm.set_instance_transform(i, Transform3D(Basis(), _centre(c)))
		mm.set_instance_color(i, vox[c]["c"])
		i += 1
