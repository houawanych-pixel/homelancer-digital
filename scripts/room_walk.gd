class_name RoomWalk
extends Control
## v13.486 (owner, Dec 13: "fix those four and put it in the game so I can walk it"): walk one built 3D room on foot.
## The room is a GLB made in Blender from the owner's kit sheet (tools/kit/imperium_lift_lobby_build.py). Every mesh
## in it is solid (trimesh collision). Over-the-shoulder camera as on the ship decks (ShipInterior). Its own 3D world
## over everything; LEAVE puts you back. Opened from the station's ship dealer (WALK ROOM), see Data.ROOM_WALK.
## Keys: WASD walk, Shift run, drag the right side to look. Touch: left side walks, right side looks.

signal left

const WALK_SPEED := 4.6
const RUN_SPEED := 7.2
const GRAV := 18.0
const SHOULDER := Vector3(0.8, 0.3, 3.4)
const PILOT_GLB := "res://assets/pilot/hl_hova.glb"

var room_id := ""
var info := {}
var world: Node3D
var vp: SubViewport
var cam: Camera3D
var body: CharacterBody3D
var yaw := 0.0
var pitch := -0.05
var move_override := Vector2.ZERO
var _stick_id := -1
var _stick_from := Vector2.ZERO
var _look_id := -1
var _look_last := Vector2.ZERO
var solid_meshes := 0   # (tests) meshes given collision

static func can_open(id: String) -> bool:
	return Data.ROOM_WALK.has(id) and ResourceLoader.exists(str((Data.ROOM_WALK[id] as Dictionary)["glb"]))

static func create(id: String) -> RoomWalk:
	if not can_open(id): return null
	var r := RoomWalk.new()
	r.room_id = id
	r.info = Data.ROOM_WALK[id]
	r.name = "RoomWalk"
	r._build()
	return r

func _build() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var svc := SubViewportContainer.new()
	svc.stretch = true
	svc.set_anchors_preset(Control.PRESET_FULL_RECT)
	svc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(svc)
	vp = SubViewport.new()
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_2X
	svc.add_child(vp)
	world = Node3D.new()
	world.name = "Room"
	vp.add_child(world)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.01, 0.01, 0.015)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.55, 0.57, 0.62)
	e.ambient_light_energy = float(info.get("ambient", 0.55))
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.glow_enabled = true   # the red strips and ceiling panels bloom, as in the renders
	e.glow_intensity = 0.7
	e.glow_bloom = 0.08
	env.environment = e
	world.add_child(env)
	_room()
	_player()
	_ui()

## The room GLB: solid everywhere, the floor tiles and hazard stripes given their look (Blender's procedural materials
## don't export), and the ceiling light panels turned into real lights.
func _room() -> void:
	var inst: Node3D = (load(str(info["glb"])) as PackedScene).instantiate()
	world.add_child(inst)
	var floor_mat := StandardMaterial3D.new()
	floor_mat.albedo_texture = _tiles()
	floor_mat.uv1_triplanar = true
	floor_mat.uv1_world_triplanar = true
	floor_mat.uv1_scale = Vector3(0.25, 0.25, 0.25)   # one 2 m tile per half texture
	floor_mat.metallic = 0.15
	floor_mat.roughness = 0.3
	var haz := StandardMaterial3D.new()
	haz.albedo_texture = _stripes()
	haz.uv1_triplanar = true
		haz.uv1_scale = Vector3(0.5, 0.5, 0.5)
	haz.roughness = 0.45
	for m in inst.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		for s in mi.mesh.get_surface_count():
			var mat := mi.mesh.surface_get_material(s)
			var nm := mat.resource_name if mat else ""
			if nm.begins_with("floor_tiles"): mi.set_surface_override_material(s, floor_mat)
			elif nm.begins_with("hazard"): mi.set_surface_override_material(s, haz)
		mi.create_trimesh_collision()
		solid_meshes += 1
	for p in info.get("lights", []):   # a few soft lights under the ceiling panels
		var l := OmniLight3D.new()
		l.position = p
		l.omni_range = 28.0
		l.light_energy = 2.6
		l.light_color = Color(0.9, 0.93, 1.0)
		world.add_child(l)

static func _tiles() -> ImageTexture:
	var n := 128
	var img := Image.create(n, n, false, Image.FORMAT_RGB8)
	img.fill(Color(0.13, 0.13, 0.15))
	for i in n:
		for k in [0, n / 2]:
			img.set_pixel(i, k, Color(0.32, 0.32, 0.36))
			img.set_pixel(k, i, Color(0.32, 0.32, 0.36))
	return ImageTexture.create_from_image(img)

static func _stripes() -> ImageTexture:
	var n := 64
	var img := Image.create(n, n, false, Image.FORMAT_RGB8)
	for y in n:
		for x in n:
			img.set_pixel(x, y, Color(0.85, 0.55, 0.02) if (x + y) % n < n / 2 else Color(0.03, 0.03, 0.03))
	return ImageTexture.create_from_image(img)

func _player() -> void:
	body = CharacterBody3D.new()
	body.name = "Player"
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.75
	cs.shape = cap
	cs.position.y = 0.9
	body.add_child(cs)
	world.add_child(body)
	body.position = info.get("start", Vector3(0, 0.1, 5.0))
	if ResourceLoader.exists(PILOT_GLB):
		var inst: Node3D = (load(PILOT_GLB) as PackedScene).instantiate()
		var bb := AABB()
		var first := true
		for m in inst.find_children("*", "MeshInstance3D", true, false):
			var mi := m as MeshInstance3D
			var x := mi.transform
			var par := mi.get_parent()
			while par != null and par != inst and par is Node3D:
				x = (par as Node3D).transform * x
				par = par.get_parent()
			var a := x * mi.get_aabb()
			bb = a if first else bb.merge(a)
			first = false
		if not first:
			var k := 1.8 / maxf(0.01, bb.size.y)
			inst.scale = Vector3.ONE * k
			inst.rotation.y = PI / 2 if bb.size.z > bb.size.x * 1.3 else PI
			inst.position = Vector3(0, -bb.position.y * k, 0)
			body.add_child(inst)
	cam = Camera3D.new()
	cam.fov = 62.0
	cam.current = true
	world.add_child(cam)

func _ready() -> void:
	_cam_shoulder()

func _cam_shoulder() -> void:
	var pivot := body.global_position + Vector3(0, 1.55, 0)
	var b := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch)
	var want := pivot + b * SHOULDER
	var q := PhysicsRayQueryParameters3D.create(pivot, want)   # never through a wall: pull the camera in
	q.exclude = [body.get_rid()]
	var hit := body.get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty(): want = pivot + (hit["position"] - pivot) * 0.86
	cam.global_position = want
	cam.global_transform.basis = b

func look(d: Vector2) -> void:
	yaw -= d.x * 0.006
	pitch = clampf(pitch - d.y * 0.005, -0.9, 0.9)

func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventScreenTouch or ev is InputEventMouseButton:
		var pressed: bool = ev.pressed
		var idx: int = ev.index if ev is InputEventScreenTouch else 0
		var is_left: bool = ev.position.x < size.x * 0.5
		if pressed:
			if is_left and _stick_id == -1: _stick_id = idx; _stick_from = ev.position
			elif not is_left and _look_id == -1: _look_id = idx; _look_last = ev.position
		else:
			if idx == _stick_id: _stick_id = -1; move_override = Vector2.ZERO
			if idx == _look_id: _look_id = -1
	elif ev is InputEventScreenDrag or ev is InputEventMouseMotion:
		var idx2: int = ev.index if ev is InputEventScreenDrag else (_stick_id if _stick_id != -1 else _look_id)
		if idx2 == _stick_id and _stick_id != -1:
			var d: Vector2 = (ev.position - _stick_from) / 70.0
			move_override = Vector2(clampf(d.x, -1, 1), clampf(-d.y, -1, 1))
		elif idx2 == _look_id and _look_id != -1:
			look(ev.position - _look_last)
			_look_last = ev.position

func _physics_process(dt: float) -> void:
	if not is_instance_valid(body): return
	var v := move_override
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT): v.x -= 1
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): v.x += 1
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP): v.y += 1
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN): v.y -= 1
	if v.length() > 1.0: v = v.normalized()
	var sp := RUN_SPEED if Input.is_key_pressed(KEY_SHIFT) else WALK_SPEED
	var dir := Basis(Vector3.UP, yaw) * Vector3(v.x, 0, -v.y)   # walk where the camera looks
	body.velocity.x = dir.x * sp
	body.velocity.z = dir.z * sp
	body.velocity.y = 0.0 if body.is_on_floor() else body.velocity.y - GRAV * dt
	body.move_and_slide()
	if dir.length() > 0.1: body.rotation.y = lerp_angle(body.rotation.y, atan2(-dir.x, -dir.z), clampf(dt * 12.0, 0.0, 1.0))
	_cam_shoulder()

func _ui() -> void:
	var top := Label.new()
	top.name = "RoomName"
	top.text = str(info.get("title", room_id)).to_upper()
	top.position = Vector2(20, 14)
	top.add_theme_font_size_override("font_size", 22)
	top.add_theme_color_override("font_color", Color(1.0, 0.85, 0.8))
	top.add_theme_constant_override("outline_size", 6)
	top.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	add_child(top)
	var hint := Label.new()
	hint.text = "WASD walk · Shift run · drag right side to look  |  touch: left side walks, right side looks"
	hint.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	hint.position = Vector2(20, -40)
	hint.add_theme_font_size_override("font_size", 15)
	hint.add_theme_color_override("font_color", Color(0.85, 0.85, 0.9, 0.85))
	add_child(hint)
	var leave := Button.new()
	leave.name = "Leave"
	leave.text = "LEAVE"
	leave.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	leave.custom_minimum_size = Vector2(150, 56)
	leave.position = Vector2(-170, -76)
	leave.add_theme_font_size_override("font_size", 20)
	leave.pressed.connect(close)
	add_child(leave)

func close() -> void:
	left.emit()
	queue_free()
