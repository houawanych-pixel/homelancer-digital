extends MeshInstance3D
class_name BotwGround
## v13.366 (owner: Breath of the Wild look; blocks shelved): the near ground on a test world. The tile's own terrain is
## a coarse sheet (64 m between points: fine from the air, too blocky to walk on and grass floats over it). Round you,
## each 500 m region is drawn again from the same generated land at Data.BOTW_GROUND_STEP (5 m), painted the same,
## and the coarse sheet is cut out under it (the old block regions' cut mask). Built a few rows a frame, no hitch.

var pid := ""
var tile := 0
var region := Vector2i.ZERO
var origin := Vector2.ZERO   # world x, z of the region's north-west corner
var tile_off := Vector2.ZERO # world x, z of its tile's middle (the tile's own frame)
var built := false
var _row := 0
var _hs := PackedFloat32Array()
var _cols := PackedColorArray()
var _n := 0

func start(p: String, t: int, r: Vector2i, world_nw: Vector2, t_off: Vector2) -> void:
	tile_off = t_off
	pid = p
	tile = t
	region = r
	origin = world_nw
	_n = int(round(Data.BLOCK_REGION / Data.BOTW_GROUND_STEP))
	_hs.resize((_n + 1) * (_n + 1))
	_cols.resize((_n + 1) * (_n + 1))
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

## Do the next rows; true once the mesh is up.
func step(rows: int) -> bool:
	if built: return true
	var g := Surface.grid(pid)
	var ox := float(tile % g) * Surface.TILE
	var oz := float(tile / g) * Surface.TILE
	var tile_w := tile_off
	var S: float = Data.BOTW_GROUND_STEP
	for j in range(_row, mini(_row + rows, _n + 1)):
		for i in _n + 1:
			var lx := origin.x - tile_w.x + i * S
			var lz := origin.y - tile_w.y + j * S
			var hc: Array = Surface.sample(pid, ox + lx, oz + lz)
			_hs[j * (_n + 1) + i] = hc[0]
			_cols[j * (_n + 1) + i] = hc[1]
	_row = mini(_row + rows, _n + 1)
	if _row <= _n: return false
	_finish()
	return true

func _finish() -> void:
	var S: float = Data.BOTW_GROUND_STEP
	var n := _n
	var verts := PackedVector3Array()
	var nrms := PackedVector3Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	verts.resize((n + 1) * (n + 1))
	nrms.resize((n + 1) * (n + 1))
	for j in n + 1:
		for i in n + 1:
			var k := j * (n + 1) + i
			verts[k] = Vector3(i * S, _hs[k], j * S)
			var hl := _hs[j * (n + 1) + maxi(i - 1, 0)]
			var hr := _hs[j * (n + 1) + mini(i + 1, n)]
			var hd := _hs[maxi(j - 1, 0) * (n + 1) + i]
			var hu := _hs[mini(j + 1, n) * (n + 1) + i]
			nrms[k] = Vector3(hl - hr, 2.0 * S, hd - hu).normalized()
	for j in n:
		for i in n:
			var a := j * (n + 1) + i
			idx.append_array([a, a + 1, a + n + 1, a + 1, a + n + 2, a + n + 1])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = nrms
	arr[Mesh.ARRAY_COLOR] = _cols
	arr[Mesh.ARRAY_INDEX] = idx
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	mesh = am
	position = Vector3(origin.x, 0.0, origin.y)
	var kind := str(Surface.PLANETS[pid]["tiles"][tile])
	var mt := Surface.paint_material(float(Surface.biome(pid, tile).get("strata", 0.1)))
	if mt is ShaderMaterial:
		var sm := mt as ShaderMaterial
		sm.set_shader_parameter("cliff_rock", float(Data.TERRAIN_ALIEN.get(kind, 0.0)))
		sm.set_shader_parameter("green_land", Surface.green_land(pid, tile))
		sm.set_shader_parameter("cut_area", Vector4(0, 0, 500, 0))   # (never cut itself)
	material_override = mt
	_hs = PackedFloat32Array()
	_cols = PackedColorArray()
	built = true

## The height of this ground at a world point inside it (between the drawn points, as the mesh has it).
func height_at(x: float, z: float) -> float:
	return Surface.height(pid, tile, x - tile_off.x, z - tile_off.y)
