extends Control
## Navigation screen (Job S, v1.4p): a GPS-style map of the current system.
##  - holographic grid that keeps going as you zoom (pinch, wheel, + / -), drag to pan
##  - NORTH-UP (angled GPS view or flat overhead) or HEADING-UP (you are the arrow, the map turns round you)
##  - tap anything to identify it: glowing brackets and an info card with its picture; then SET COURSE
##  - a set course is drawn as a thick glowing route with a pulsing pin
## The projection, grid and shapes live in NavGrid (shared with the HUD radar).

signal closed
signal course_set(node: Node3D)
signal galaxy_requested

const CYAN := Color(0.4, 0.86, 1.0)
const GOLD := Color(1.0, 0.82, 0.4)
const GREEN := Color(0.45, 1.0, 0.6)
const RED := Color(1.0, 0.36, 0.3)
const PLANET := Color(0.42, 0.72, 1.0)
const PANEL := Color(0.02, 0.06, 0.1, 0.94)

var space: SpaceSystem = null # null while docked (map built from data only)
var font: Font = ThemeDB.fallback_font
var selected := ""            # "" | "point" | an object key: "station", "planet", "gate", "gate1".., "planet1".., "station1".., "belt", "nebula", "star", "enemy0".., "traffic0"..
var hits := {}                # key -> screen position (this frame's projection, so it follows any rotation)
var objs := {}                # key -> {type, name, pos, col, r, data, node}
var btn_close := Rect2()
var btn_course := Rect2()
var btn_galaxy := Rect2()
var btn_orient := Rect2()
var btn_tilt := Rect2()
var btn_zoom_in := Rect2()
var btn_zoom_out := Rect2()
var btn_fit := Rect2()
var btn_m_set := Rect2()   # v1.9p (owner): beside CURRENT MISSION: SET WAYPOINT (blue) and GO (green)
var btn_m_go := Rect2()
signal mission_go
var btn_mission := Rect2()   # v1.7v (owner): CURRENT MISSION, on the left of the map: one tap makes the job the GPS destination
var btn_card_x := Rect2()
var btn_wild := Rect2()   # v12.61: the planet map's WILDLIFE TEST (moved over from the old planet map)
signal wild_toggle
var list_open := true        # v8.9 (owner): the place list is a fold-down on the left, like the flight CONTACTS
var list_head := Rect2()
var list_rect := Rect2()
var tile_view := true         # v8.9 (owner, Freelancer): north-up shows the whole square of the system
var card_rect := Rect2()
var compass_pos := Vector2.ZERO
var map_rect := Rect2()
var scale_k := 1.0            # pixels per metre right now
var center := Vector3.ZERO    # world point at the middle of the fitted system
var way_pos := Vector3.INF    # a custom waypoint picked by tapping empty space on the map
var view := NavGrid.new()
var zoom := 1.0
var pan := Vector3.ZERO       # north-up only: how far the view has been dragged (world metres)
var grid_stats := {}          # what the grid drew last frame (tests)
var route := {}               # the drawn course: {"from", "to", "dist", "eta", "name"} (screen points), {} when none
var t := 0.0
var _press := {}              # pointer index -> [start, last, moved]
var _pinch := 0.0
var _last_press_frame := -1
var _last_press_pos := Vector2.INF
var clip: Control
var canvas: Control
var over: Control

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	if not NavGrid._loaded: NavGrid.load_prefs()
	clip = Control.new()   # the map window: everything the canvas draws is cut off at its edge
	clip.clip_contents = true
	clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(clip)
	canvas = Control.new()
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.draw.connect(_draw_map)
	clip.add_child(canvas)
	over = Control.new()   # panels, buttons and the info card, on top of the map
	over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	over.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	over.draw.connect(_draw_over)
	add_child(over)

## v12.61 (owner: "the planet map should be like the space map: zoom, pinch, GO TO, waypoints, views, the letters"):
## on a planet this same map shows the planet: its sectors on the grid, the land, the docks and facilities in their
## sides' colours, the job's points, you. Positions on it are planet-wide ("abs": the planet's square, A1 top left);
## the scene's own coordinates (the current sector in the middle) are turned into them and back.
var planet_mode := false
var pid := ""
var pg := 1
func open(sp: SpaceSystem) -> void:
	space = sp
	planet_mode = sp != null and sp.surface_mode and not sp.boarding and sp.planet_id != "" and Surface.PLANETS.has(sp.planet_id)
	if planet_mode:
		pid = sp.planet_id
		pg = Surface.grid(pid)
	selected = ""
	zoom = 1.0
	pan = Vector3.ZERO
	_press.clear()
	visible = true
	_layout()
	queue_redraw()

## v11.97: the info card's planet globe (a TextureRect over the card, drawn by GLOBE_SHADER).
const GLOBE_SHADER := """
shader_type canvas_item;
uniform float spin = 0.0;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r2 = dot(p, p);
	if (r2 > 1.0) { COLOR = vec4(0.0); }
	else {
		float z = sqrt(1.0 - r2);
		vec3 n = vec3(p.x, -p.y, z);
		float lon = atan(n.x, n.z) + spin;
		float lat = asin(clamp(n.y, -1.0, 1.0));
		vec2 uv = vec2(fract(lon / 6.2831853 + 0.5), 0.5 - lat / 3.1415927);
		vec3 c = texture(TEXTURE, uv).rgb;
		float light = clamp(dot(n, normalize(vec3(-0.55, 0.45, 0.75))), 0.0, 1.0) * 0.95 + 0.12;
		float rim = pow(1.0 - z, 3.0);
		COLOR = vec4(c * light + vec3(0.35, 0.55, 1.0) * rim * 0.55, smoothstep(1.0, 0.97, r2));
	}
}
"""
var globe: TextureRect = null
var _globe_want := {}
func _update_globe() -> void:
	if globe == null:
		globe = TextureRect.new()
		globe.name = "PlanetGlobe"
		globe.mouse_filter = Control.MOUSE_FILTER_IGNORE
		globe.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		globe.stretch_mode = TextureRect.STRETCH_SCALE
		var sh := Shader.new()
		sh.code = GLOBE_SHADER
		var mt := ShaderMaterial.new()
		mt.shader = sh
		globe.material = mt
		add_child(globe)
	globe.visible = not _globe_want.is_empty() and selected != ""
	if globe.visible:
		globe.texture = _globe_want["tex"]
		var gr: Rect2 = _globe_want["rect"]
		globe.position = gr.position
		globe.size = gr.size
		(globe.material as ShaderMaterial).set_shader_parameter("spin", t * 0.15)
	_globe_want = {}

func _process(dt: float) -> void:
	if not visible: return
	t += dt
	_update_globe()
	queue_redraw()
	canvas.queue_redraw()
	over.queue_redraw()

# ---------------------------------------------------------------- v12.61: planet coordinates
func _edge() -> float: return float(pg) * Surface.TILE * 0.5 if planet_mode else Data.SPACE_EDGE
func tile_abs(tl: int) -> Vector3:
	var E := _edge()
	return Vector3((tl % pg + 0.5) * Surface.TILE - E, 0.0, (tl / pg + 0.5) * Surface.TILE - E)
## a scene point (or a spot in a sector) on the planet's square
func to_abs(q: Vector3) -> Vector3:
	if not planet_mode or space == null: return q
	var E := _edge()
	var v := tile_abs(space.tile) + Vector3(q.x, 0.0, q.z)
	return Vector3(fposmod(v.x + E, 2.0 * E) - E, q.y, fposmod(v.z + E, 2.0 * E) - E)
func spot_abs(tl: int, x: float, z: float) -> Vector3: return tile_abs(tl) + Vector3(x, 0.0, z)
func tile_at(a: Vector3) -> int:
	var E := _edge()
	var col := clampi(int((a.x + E) / Surface.TILE), 0, pg - 1)
	var row := clampi(int((a.z + E) / Surface.TILE), 0, pg - 1)
	return row * pg + col
## where you are (on the map's own coordinates)
func _pp() -> Vector3: return to_abs(space.player.global_position) if space != null and is_instance_valid(space.player) else Vector3.ZERO
func _np(n: Node3D) -> Vector3: return to_abs(n.global_position)

# ---------------------------------------------------------------- view state
func heading_up() -> bool:
	return NavGrid.orient == "heading" and space != null and is_instance_valid(space.player)

func toggle_orient() -> void:
	NavGrid.toggle_orient()
	pan = Vector3.ZERO
	_layout()

func toggle_tilt() -> void:
	NavGrid.toggle_tilt()
	_layout()

var user_rot := 0.0   # v13.288: how far you've turned the map with one finger
func zoom_by(f: float) -> void:
	zoom = clampf(zoom * f, Data.NAV_ZOOM[0], Data.NAV_ZOOM[1])
	_layout()

func fit() -> void:
	zoom = 1.0
	pan = Vector3.ZERO
	user_rot = 0.0
	_layout()

# ---------------------------------------------------------------- input (mouse and touch share one path)
func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		accept_event()
		if map_rect.has_point(e.position): zoom_by(Data.NAV_ZOOM_STEP if e.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / Data.NAV_ZOOM_STEP)
		return
	var idx := -1
	var pos := Vector2.ZERO
	var down := false
	var up := false
	var motion := false
	if e is InputEventScreenTouch:
		idx = e.index
		pos = e.position
		down = e.pressed
		up = not e.pressed
	elif e is InputEventScreenDrag:
		idx = e.index
		pos = e.position
		motion = true
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		idx = 99
		pos = e.position
		down = e.pressed
		up = not e.pressed
	elif e is InputEventMouseMotion and _press.has(99):
		idx = 99
		pos = e.position
		motion = true
	else: return
	accept_event()
	if down:
		# a mouse click arrives twice when touch emulation is on (as a click and as a touch): take it once
		if Engine.get_process_frames() == _last_press_frame and pos.distance_to(_last_press_pos) < 2.0: return
		_last_press_frame = Engine.get_process_frames()
		_last_press_pos = pos
		_press[idx] = [pos, pos, false]
		if _press.size() == 2: _pinch = _spread()
	elif motion and _press.has(idx):
		var pr: Array = _press[idx]
		if _press.size() >= 2:   # v13.288 (owner: "universal: pinch zooms, two fingers move, one finger rotates")
			var before := pr[1] as Vector2
			pr[1] = pos
			pr[2] = true
			var sp := _spread()
			if _pinch > 10.0 and sp > 10.0: zoom_by(sp / _pinch)
			_pinch = sp
			if not heading_up():   # the two fingers' middle moved half as far as this finger: the map follows it
				var w0 := view.to_world(before - map_rect.position)
				var w1 := view.to_world(before + (pos - before) * 0.5 - map_rect.position)
				pan += w0 - w1
				_layout()
		else:
			if (pr[0] as Vector2).distance_to(pos) > Data.NAV_TAP_SLOP: pr[2] = true
			if pr[2] and map_rect.has_point(pr[0]) and not heading_up() and idx != 99:   # one finger turns the map round its middle
				var c := map_rect.position + view.anchor
				var a0 := ((pr[1] as Vector2) - c).angle()
				var a1 := (pos - c).angle()
				user_rot = wrapf(user_rot + (a1 - a0), -PI, PI)
				_layout()
			elif pr[2] and map_rect.has_point(pr[0]) and not heading_up():   # the mouse drags the map (PC)
				var w0m := view.to_world((pr[1] as Vector2) - map_rect.position)
				var w1m := view.to_world(pos - map_rect.position)
				pan += w0m - w1m
				_layout()
			pr[1] = pos
	elif up and _press.has(idx):
		var pr2: Array = _press[idx]
		_press.erase(idx)
		if not pr2[2] and _press.is_empty(): tap(pos)

func _spread() -> float:
	var v := _press.values()
	return ((v[0][1] as Vector2).distance_to(v[1][1])) if v.size() >= 2 else 0.0

## One tap / click at a screen point. Buttons first, then the info card, then objects, then empty space.
func tap(p: Vector2) -> void:
	_layout()
	if btn_galaxy.has_point(p):
		galaxy_requested.emit()
		return
	if planet_mode and btn_wild.has_point(p):
		visible = false
		closed.emit()
		wild_toggle.emit()
		return
	if btn_close.has_point(p):
		visible = false
		closed.emit()
		return
	if selected != "" and btn_course.has_point(p):
		if space != null and space.controls: set_course()
		return
	if list_head.has_point(p):   # v8.9: fold the place list away to see the map
		list_open = not list_open
		return
	if btn_m_go.size.x > 0.0 and btn_m_go.has_point(p):   # v1.9p: GO: fly the job, all the way
		gps_note = pick_mission()
		visible = false
		mission_go.emit()
		return
	if (btn_m_set.size.x > 0.0 and btn_m_set.has_point(p)) or (btn_mission.size.x > 0.0 and btn_mission.has_point(p)):
		gps_note = pick_mission()
		return
	if list_open and space != null:   # v1.5i GPS: the route panel and the destination rows (v8.9: the fold-down list)
		for k in route_btns:
			if (route_btns[k] as Rect2).has_point(p):
				var parts: PackedStringArray = str(k).split("_")
				var i := int(parts[1]) if parts.size() > 1 else -1
				match parts[0]:
					"up": space.move_stop(i, -1)
					"down": space.move_stop(i, 1)
					"x": space.remove_stop(i)
					"clear": space.clear_route()
					"go":
						gps_note = space.route_go()
						visible = false
						closed.emit()   # back to flying: the autopilot takes it from here
					"stop": armed = -1 if armed == i else i
				if parts[0] != "stop": armed = -1
				return
		for k in dest_rows:
			if (dest_rows[k] as Rect2).has_point(p):
				if armed >= 0:
					var n := _dest_node(k)
					space.replace_stop(armed, n)
					gps_note = "Stop %d is now %s." % [armed + 1, n.name] if n != null else ""
					armed = -1
				else: set_destination(k)
				return
	if btn_orient.has_point(p):
		if space != null: toggle_orient()
		return
	if btn_tilt.has_point(p):
		toggle_tilt()
		return
	if btn_zoom_in.has_point(p):
		zoom_by(Data.NAV_ZOOM_STEP)
		return
	if btn_zoom_out.has_point(p):
		zoom_by(1.0 / Data.NAV_ZOOM_STEP)
		return
	if btn_fit.has_point(p):
		fit()
		return
	if selected != "" and btn_card_x.has_point(p):
		selected = ""
		return
	if selected != "" and card_rect.has_point(p): return   # reading the card
	var key := pick(p)
	if key != "":
		selected = key
		return
	if selected != "":   # a tap outside closes the card
		selected = ""
		return
	# v1.7v (owner: "too much on setting points"): a tap on empty space does nothing; places are picked from the list

## The object under a screen point ("" = none). Uses this frame's projected positions, so it works in any rotation.
func pick(p: Vector2) -> String:
	if not map_rect.has_point(p): return ""
	var best := ""
	var best_d: float = Data.NAV_HIT_RADIUS
	for k in hits:
		if not objs[k].get("seen", true): continue
		var d := (hits[k] as Vector2).distance_to(p)
		var reach: float = maxf(Data.NAV_HIT_RADIUS, float(objs[k].get("px", 0.0)))
		if d < reach and (best == "" or d < best_d):
			best = k
			best_d = d
	if best == "":   # v11.97: a tap on a trade lane's line picks the lane
		var lp := p - map_rect.position
		var bl: float = Data.NAV_HIT_RADIUS * 0.8
		for k in objs:
			if objs[k]["type"] != "lane": continue
			var a := view.to_screen(objs[k]["a"])
			var b := view.to_screen(objs[k]["b"])
			var q := Geometry2D.get_closest_point_to_segment(lp, a, b)
			if q.distance_to(lp) < bl:
				bl = q.distance_to(lp)
				best = k
	return best

func select(key: String) -> void:
	_layout()
	if objs.has(key): selected = key

## Select whatever is nearest this world position (a tap on a radar blip opens the map on that object).
func select_near(world: Vector3) -> String:
	_layout()
	world = to_abs(world)
	var best := ""
	var best_d := INF
	for key in objs:
		var d := Vector2(objs[key]["pos"].x - world.x, objs[key]["pos"].z - world.z).length()
		if d < best_d:
			best = key
			best_d = d
	if best != "": selected = best
	return best

## SET COURSE: fly to the selected place or waypoint on autopilot.
func set_course() -> void:
	var n: Node3D = null
	if planet_mode and objs.has(selected) and objs[selected].has("spot"):   # v12.61: a dock, facility or job point down here: the surface GPS marker
		n = space.set_surface_goal(objs[selected]["spot"], false)
		visible = false
		course_set.emit(n)
		return
	if selected == "point": n = space.waypoint_at(way_pos)
	elif objs.has(selected) and objs[selected]["type"] == "lane": n = _lane_node(selected)
	else:
		n = _node(selected)
		if n == null and objs.has(selected):   # a zone with no node of its own (belt, nebula): fly to its middle
			var op: Vector3 = objs[selected]["pos"]
			n = space.waypoint_at(Vector3(op.x, space.player.global_position.y if selected != "star" else op.y, op.z))
			n.name = str(objs[selected]["name"]).validate_node_name()
	visible = false
	course_set.emit(n)

## v1.5i GPS: the known places of this system, nearest first: [{key, name, kind, dist}]. Ships are left out (they
## move); the mission waypoint comes first when there is one. Only what the map already shows (nothing hidden).
func dest_list() -> Array:
	var out: Array = []
	if space == null or not is_instance_valid(space.player): return out
	var pp: Vector3 = _pp()
	var mw: Dictionary = space.mission_waypoint()
	if not mw.is_empty() and is_instance_valid(mw["node"]):
		out.append({"key": "mission", "name": "MISSION: %s" % mw["title"], "kind": "Mission", "dist": space.player.global_position.distance_to((mw["node"] as Node3D).global_position)})
	var rest: Array = []
	for k in objs:
		var o: Dictionary = objs[k]
		if o.get("ship", false) or k == "star" or not o.get("seen", true) or o.get("far", false) or o["type"] == "job": continue
		var kind: String = {"planet": "Planet", "station": "Station", "gate": "Gate", "belt": "Asteroid field", "nebula": "Nebula", "beacon": "Beacon", "lane": "Trade lane", "dock": "Dock", "facility": "Facility"}.get(str(o["type"]), str(o["type"]).capitalize())
		if o["type"] in ["dock", "facility"]:
			var tg: Array = fac_tag(str(o["data"].get("faction", "")), Surface.planet_sides(pid, Surface.PLANETS[pid]))
			kind = "%s%s%s" % [kind, ("  L%d" % int(o["data"].get("difficulty", 1))) if o["type"] == "facility" else "", ("  ·  " + str(tg[0])) if str(tg[0]) != "" else ""]
		if o["type"] == "gate": kind = "%s Gate > %s" % [str(o["data"].get("gkind", "jump")).capitalize(), Data.SYSTEMS[o["data"]["to"]]["name"]]
		rest.append({"key": k, "name": str(o["name"]), "kind": kind, "dist": pp.distance_to(o["pos"])})
	rest.sort_custom(func(a, b): return a["dist"] < b["dist"])
	return out + rest

## v11.97: a trade lane's nearest ring, as a GPS marker the autopilot docks into (Space: "lane_mouth").
func _lane_node(key: String) -> Node3D:
	var n := space.waypoint_at(objs[key]["pos"])
	n.name = str(objs[key]["name"]).validate_node_name()
	n.set_meta("lane_mouth", true)
	return n

## The node a list entry stands for (a zone or point gets a GPS marker of its own).
func _dest_node(key: String) -> Node3D:
	if objs.has(key) and objs[key]["type"] == "lane":
		var ln := space.nav_marker(objs[key]["pos"], str(objs[key]["name"]))
		if ln != null: ln.set_meta("lane_mouth", true)
		return ln
	if key == "mission":
		var mw: Dictionary = space.mission_waypoint()
		return mw["node"] if not mw.is_empty() else null
	if planet_mode and objs.has(key) and objs[key].has("spot"): return space.set_surface_goal(objs[key]["spot"], false)   # v12.61
	var n: Node3D = _node(key)
	if n == null and objs.has(key):
		var op: Vector3 = objs[key]["pos"]
		n = space.nav_marker(Vector3(op.x, space.player.global_position.y, op.z), str(objs[key]["name"]))
	return n

## v1.7v (owner): CURRENT MISSION: the job's waypoint becomes the GPS destination (highlighted on the map) and the
## target, so GO TO on the flight screen flies it. "" when there is no job here.
func mission_ready() -> bool:
	return space != null and is_instance_valid(space.player) and not space.mission_waypoint().is_empty()

func pick_mission() -> String:
	if not mission_ready(): return "No mission waypoint in this system."
	var mw: Dictionary = space.mission_waypoint()
	var n: Node3D = mw["node"]
	space.gps_mission = true
	space.set_destination(n)
	space.target = n
	selected = ""
	return "Mission set. Tap GO, or GO TO in flight."

## Make a list entry the GPS destination (the route becomes just this stop) without flying it.
func set_destination(key: String) -> void:
	if space == null: return
	var n := _dest_node(key)
	if n != null:
		space.gps_mission = (n == space.mission_waypoint().get("node"))   # v1.7o: picking the job keeps it following
		space.set_destination(n)
		armed = -1

## ADD WAYPOINT: the entry becomes the next stop of the route.
func add_waypoint(key: String) -> String:
	if space == null: return ""
	var n := _dest_node(key)
	var said: String = space.add_stop(n)
	if n != null and not (n in space.nav_route) and n.get_meta("gps_marker", false): n.queue_free()
	return said

var armed := -1   # a stop picked for replacing: the next list entry tapped takes its place (-1 = none)
var route_btns := {}   # "up_i" / "down_i" / "x_i" / "stop_i" / "clear" -> Rect2
var add_btns := {}     # key -> Rect2 of the row's ADD (+) button
var gps_note := ""     # the last thing the route panel said

## Map keys: "station", "planet", "gate" (the first gate), "gate1", "gate2" ... (the system's other gates).
func _gate_index(key: String) -> int: return 0 if key == "gate" else int(key.substr(4))
func _node(key: String) -> Node3D:
	if space == null: return null
	if key == "station": return space.station
	if key == "planet": return space.planet
	if key.begins_with("gate"): return space.gates[mini(_gate_index(key), space.gates.size() - 1)]
	if objs.has(key) and objs[key].get("node") != null and is_instance_valid(objs[key]["node"]): return objs[key]["node"]
	return null
func _data(key: String) -> Dictionary:
	var sys: Dictionary = Data.SYSTEMS[GS.system_id]
	if key == "station" or key == "planet": return sys[key]
	if key.begins_with("gate"): return sys["gates"][mini(_gate_index(key), sys["gates"].size() - 1)]
	return objs[key].get("data", {}) if objs.has(key) else {}

## Pick a spot on the map as a waypoint (used by the route test, same as a tap).
func pick_point(world: Vector3) -> void:
	way_pos = world
	selected = "point"

func _w2m(p: Vector3) -> Vector2:
	return view.to_screen(p) + map_rect.position

func _txt(ci: CanvasItem, p: Vector2, s_txt: String, s := 16, c := Color.WHITE, align := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0) -> void:
	if s < Data.TEXT_BUMP_BELOW: s = maxi(Data.TEXT_MIN, s + Data.TEXT_BUMP)   # v1.4m: small print is a little bigger
	s = Data.ts(s)   # v1.7p: bigger for phones
	ci.draw_string_outline(font, p, s_txt, align, w, s, 4, Color(0, 0, 0, 0.8))
	ci.draw_string(font, p, s_txt, align, w, s, c)

# ---------------------------------------------------------------- what is on the map
## Everything that can be shown and tapped, from the system data plus (in flight) the live contacts.
func _collect() -> void:
	objs.clear()
	if planet_mode:
		_collect_planet()
		return
	var sys: Dictionary = Data.SYSTEMS[GS.system_id]
	var st: Dictionary = sys["station"]
	if not bool(st.get("hidden_hub", false)): objs["station"] = {"type": "station", "name": st["name"], "pos": st["pos"], "col": GREEN, "r": 60.0, "data": st, "main": true}   # (v12.3: no port in the uncharted areas)
	var pl: Dictionary = sys["planet"]
	objs["planet"] = {"type": "planet", "name": pl["name"], "pos": pl["pos"], "col": PLANET, "r": float(pl["radius"]), "data": pl, "main": true}
	for gi in sys["gates"].size():
		var gd: Dictionary = sys["gates"][gi]
		objs["gate" if gi == 0 else "gate%d" % gi] = {"type": "gate", "name": gd["name"], "pos": gd["pos"], "col": GOLD, "r": 70.0, "data": gd}
	var k := 1
	for xd: Dictionary in sys.get("more_planets", []):
		objs["planet%d" % k] = {"type": "planet", "name": xd["name"], "pos": xd["pos"], "col": PLANET.darkened(0.12), "r": float(xd["radius"]), "data": xd, "node": _extra_at(xd["pos"])}
		k += 1
	k = 1
	for xd: Dictionary in sys.get("more_stations", []):
		if xd.get("hidden", false) and not (str(xd.get("id", "")) in GS.found_stations): continue   # v11.54: hidden until found
		objs["station%d" % k] = {"type": "station", "name": xd["name"], "pos": xd["pos"], "col": GREEN.darkened(0.15), "r": 45.0, "data": xd, "node": _extra_at(xd["pos"])}
		k += 1
	var belt: Dictionary = sys["asteroids"]
	objs["belt"] = {"type": "belt", "name": belt["name"], "pos": belt["center"], "col": Color(0.82, 0.72, 0.56), "r": float(belt["radius"]), "data": belt}
	var nebs := SpaceSystem.nebulae_of(GS.system_id, sys)   # v1.9s: the grown main cloud plus the extra ones
	for ni in nebs.size():
		var neb: Dictionary = nebs[ni]
		if bool(neb.get("backdrop", false)): continue   # (v12.2: the backdrop clouds are past the map's edge)
		objs["nebula" if ni == 0 else "nebula%d" % ni] = {"type": "nebula", "name": (str(neb["name"]) + " nebula") if str(neb["name"]) != "" else "Nebula",
			"pos": neb["center"], "col": neb["color"], "r": float(neb["radius"]), "data": neb}
	if space != null and is_instance_valid(space.player):   # v11.97 (owner): trade lanes you can pick on the map and fly into
		for li in space.lanes.size():
			var ln: Dictionary = space.lanes[li]
			var up: Array = ln["up"]
			var dn: Array = ln["down"]
			if up.size() < 2 or dn.size() < 2: continue
			var pp: Vector3 = space.player.global_position
			var fwd: bool = pp.distance_to(up[0]) <= pp.distance_to(dn[0])
			var mouth: Vector3 = up[0] if fwd else dn[0]
			objs["lane%d" % li] = {"type": "lane", "name": "Trade Lane %s > %s" % [str(ln["a"] if fwd else ln["b"]), str(ln["b"] if fwd else ln["a"])],
				"pos": mouth, "mid": ((up[0] as Vector3) + (up[-1] as Vector3)) * 0.5, "a": up[0], "b": up[-1], "col": Data.LANE_TINT, "r": 30.0, "data": ln, "rings": up.size()}
	var star_pos: Vector3 = space.sun_pos if space != null and space.sun_pos != Vector3.INF else SystemBuilder.sun_pos_of(sys)
	objs["star"] = {"type": "star", "name": "%s's Star" % sys["name"], "pos": star_pos, "col": sys.get("star", Color(1.0, 0.9, 0.5)), "r": 900.0, "data": {}}
	if space != null and is_instance_valid(space.player):
		var i := 0
		for e in space.enemies:
			if is_instance_valid(e["node"]):
				objs["enemy%d" % i] = {"type": "enemy", "name": e["def"].get("name", "Hostile"), "pos": (e["node"] as Node3D).global_position, "col": RED if (e["node"] as Node3D).get_meta("kind", "enemy") == "enemy" else GOLD, "r": 8.0, "data": e["def"], "node": e["node"], "ship": true}
			i += 1
		i = 0
		for tr in space.traffic:
			if is_instance_valid(tr["node"]):
				objs["traffic%d" % i] = {"type": "traffic", "name": str((tr["node"] as Node3D).name), "pos": (tr["node"] as Node3D).global_position, "col": GREEN, "r": 8.0, "data": {}, "node": tr["node"], "ship": true}
			i += 1
		i = 0
		for fv in space.fleet_visitors:   # v13.357 (owner brief "ELYZA FLEET - MAP SPRITES"): a faction's fleet by its own top-down art
			var sp := FleetCatalog.map_sprite(str(fv["id"]))
			if sp != "" and is_instance_valid(fv["node"]):
				var fe: Dictionary = FleetCatalog.get_entry(str(fv["id"]))
				objs["fleet%d" % i] = {"type": "fleet", "name": str(fe["name"]), "pos": (fv["node"] as Node3D).global_position, "col": GOLD if bool(fe["is_capital"]) else CYAN_FLEET,
					"r": 10.0, "data": fe, "node": fv["node"], "ship": true, "sprite": sp, "capital": bool(fe["is_capital"]), "cls": str(fe["class"])}
			i += 1

## v12.61: a planet's things: its docks and facilities (each side in its own colours), the job's points, the ships.
func _collect_planet() -> void:
	if space == null: return
	var i := 0
	for b in space.base_spots():
		var fc := str(b.get("faction", ""))
		var loc: Dictionary = {}
		for l in Surface.PLANETS[pid].get("locations", []): if str(l.get("id", "")) == str(b["id"]): loc = l
		objs["dock%d" % i] = {"type": "dock", "name": str(b["name"]), "pos": spot_abs(int(b["tile"]), float(b["x"]), float(b["z"])), "col": fac_col(fc)[0], "r": 60.0,
			"data": loc.merged({"faction": fc}), "spot": b, "main": true}
		i += 1
	i = 0
	for f in space.facility_spots():
		objs["fac%d" % i] = {"type": "facility", "name": str(f["name"]), "pos": spot_abs(int(f["tile"]), float(f["x"]), float(f["z"])), "col": fac_col(str(f.get("faction", "")))[0], "r": 50.0,
			"data": f, "spot": f}
		i += 1
	i = 0
	for jp in Missions.planet_job_points(space):
		if bool(jp["done"]): continue
		var tl := int(jp["tile"])
		objs["job%d" % i] = {"type": "job", "name": str(jp["label"]), "pos": spot_abs(tl, float(jp["x"]), float(jp["z"])), "col": GOLD, "r": 30.0, "data": jp,
			"spot": {"name": str(jp["label"]), "tile": tl, "x": float(jp["x"]), "z": float(jp["z"]), "pos": space.surface_offset(tl) + Vector3(float(jp["x"]), Surface.pad_top(pid, tl) + 40.0, float(jp["z"]))}, "current": bool(jp["current"]), "num": i + 1}
		i += 1
	if is_instance_valid(space.player):
		i = 0
		for e in space.enemies:
			if is_instance_valid(e["node"]):
				var big: bool = e["def"].get("capital", false) or e.get("inv_role", "") != ""
				objs["enemy%d" % i] = {"type": "enemy", "name": str(e["node"].name) if big else e["def"].get("name", "Hostile"), "pos": _np(e["node"]), "col": RED if bool(e.get("aggro", false)) else GOLD, "r": 8.0, "data": e["def"], "node": e["node"], "ship": true, "big": big}
			i += 1

const CYAN_FLEET := Color(0.55, 0.8, 1.0)
static var _fleet_tex := {}
## v13.357: a fleet ship on the map: its top-down sprite (nose up in the art) turned to the way it flies, the capital
## Data.FLEET_MAP_PX tall and the rest smaller by class; the flagship gets a pulsing gold ring, a crown pip and its name.
static func draw_fleet_sprite(ci: CanvasItem, c: Vector2, o: Dictionary, rot: float, t: float) -> void:
	var path := str(o["sprite"])
	if not _fleet_tex.has(path): _fleet_tex[path] = load(path) if ResourceLoader.exists(path) else null
	var tex: Texture2D = _fleet_tex[path]
	var nd: Node3D = o["node"]
	var f: Vector3 = -nd.global_basis.z
	var v := Vector2(f.x, f.z).rotated(rot)
	var ang := (atan2(v.y, v.x) + PI * 0.5) if v.length() > 0.001 else 0.0
	var h: float = Data.FLEET_MAP_PX * float(FleetCatalog.MAP_SCALE.get(str(o.get("cls", "")), 0.5))
	if bool(o.get("capital", false)):
		var pr := h * 0.62 + 3.0 * sin(t * 3.0)
		ci.draw_arc(c, pr, 0.0, TAU, 40, Color(GOLD, 0.9), 2.5)
		ci.draw_arc(c, pr + 4.0, 0.0, TAU, 40, Color(GOLD, 0.35), 1.5)
		var top := c + Vector2(0, -pr - 9.0)   # a crown pip over the ring
		ci.draw_colored_polygon(PackedVector2Array([top + Vector2(-8, 4), top + Vector2(-8, -3), top + Vector2(-4, 1), top + Vector2(0, -6), top + Vector2(4, 1), top + Vector2(8, -3), top + Vector2(8, 4)]), GOLD)
	if tex == null:
		NavGrid.dart(ci, c, 10.0, v, o["col"])
		return
	var ts := Vector2(tex.get_size())
	var w := h * ts.x / maxf(1.0, ts.y)
	ci.draw_set_transform(c, ang, Vector2.ONE)
	ci.draw_texture_rect(tex, Rect2(Vector2(-w * 0.5, -h * 0.5), Vector2(w, h)), false)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

## v12.61: a side's two colours (main, stroke)
static func fac_col(fac: String) -> Array:
	var d: Dictionary = Factions.def(fac)
	return [d.get("primary_color", Color(0.75, 0.8, 0.85)), d.get("secondary_color", Color(0.15, 0.15, 0.18))]

## ALLY (the world's own side), RIVAL (its rival), ENEMY (anyone else), and the colour to say it in
static func fac_tag(fac: String, sides: Array) -> Array:
	if fac == "": return ["", Color.WHITE]
	if not sides.is_empty() and fac == str(sides[0]): return ["ALLY", GREEN]
	if sides.size() > 1 and fac == str(sides[1]): return ["RIVAL", Color(1.0, 0.6, 0.25)]
	return ["ENEMY", RED]

## v12.59 / v12.61 (owner: "each side its two colours, a colour with the stroke"): a dock is a ringed circle, a
## facility a hexagon (bunker), both filled with the side's main colour, stroked with its second, a white rim
static func fac_marker(ci: CanvasItem, at: Vector2, fac: String, kind: String, on: bool, r: float) -> void:
	var cc := fac_col(fac)
	var c1: Color = GOLD if on else cc[0]
	var n := 6 if kind == "facility" else 20
	var fill := PackedVector2Array()
	for k in n: fill.append(at + Vector2(cos(TAU * k / n - PI * 0.5), sin(TAU * k / n - PI * 0.5)) * r)
	ci.draw_colored_polygon(fill, c1)
	var ring := fill.duplicate()
	ring.append(fill[0])
	ci.draw_polyline(ring, cc[1], maxf(2.0, r * 0.45))
	var rim := PackedVector2Array()
	for k in n + 1: rim.append(at + Vector2(cos(TAU * k / n - PI * 0.5), sin(TAU * k / n - PI * 0.5)) * r * 1.32)
	ci.draw_polyline(rim, Color(1, 1, 1, 0.8), 1.4)
	if kind == "facility":   # a bunker door
		ci.draw_rect(Rect2(at + Vector2(-r * 0.28, -r * 0.05), Vector2(r * 0.56, r * 0.45)), Color(cc[1], 0.95))
	else:   # a landing pad cross
		ci.draw_line(at + Vector2(-r * 0.45, 0), at + Vector2(r * 0.45, 0), Color(cc[1], 0.9), 2.0)
		ci.draw_line(at + Vector2(0, -r * 0.45), at + Vector2(0, r * 0.45), Color(cc[1], 0.9), 2.0)

## v8.9 (owner, Freelancer fog of war): what you have not flown near stays hidden on the map. The main station, the
## main planet, the gates and the star are charted from the start.
func _mark_seen() -> void:
	if planet_mode:   # v12.61: docks and the job always; a facility once its sector is charted (flown over, or the atlas)
		for k in objs:
			var o0: Dictionary = objs[k]
			o0["seen"] = o0["type"] in ["dock", "job", "enemy"] or GS.sector_seen(pid, tile_at(o0["pos"]))
		return
	for k in objs:
		var o: Dictionary = objs[k]
		var always: bool = o.get("main", false) or o["type"] in ["gate", "star", "enemy", "traffic", "fleet", "planet", "lane"]
		# v11.94 (owner: "put an alliance station where the lanes pinch"): the system's planets, its friendly stations
		# and its lane network are charted from the start; the rest (rivals, clouds, rocks) is found by flying out
		var dd: Dictionary = o.get("data", {})
		if o["type"] == "station" and not bool(dd.get("hidden", false)) and str(dd.get("role", "")) in ["ally", "outpost", "hub"]: always = true
		o["seen"] = always or GS.seen_at(GS.system_id, o["pos"])
		# v13.666 (owner: "the other star systems don't have any nebula clouds"): you can see the big clouds and the asteroid fields from
		# anywhere in the system, so they are on its map from the start. A cloud with a secret gate in it stays hidden until found.
		if (o["type"] == "nebula" and not dd.has("gate")) or o["type"] == "belt":
			o["far"] = not o["seen"]   # (drawn, but not in the list of places until you have been near)
			o["seen"] = true

func _extra_at(p: Vector3) -> Node3D:
	if space == null: return null
	for x: Node3D in space.extras:
		if is_instance_valid(x) and x.global_position.distance_to(p) < 5.0: return x
	return null

## What the info card says about an object: {"name", "type", "lines": [...], "picture": Texture2D or null,
## "fallback": the type picture was used, "region": part of the picture to show, "distance": metres or -1}
func info(key: String) -> Dictionary:
	if key == "point":
		var d0 := space.player.global_position.distance_to(way_pos) if space != null and is_instance_valid(space.player) else -1.0
		return {"name": "Custom waypoint", "type": "Waypoint", "lines": ["A point you picked on the map."], "picture": null, "fallback": true, "region": Rect2(), "distance": d0, "col": GOLD}
	if not objs.has(key): return {}
	var o: Dictionary = objs[key]
	var d: Dictionary = o["data"]
	if planet_mode: return _info_planet(key, o, d)
	var sys: Dictionary = Data.SYSTEMS[GS.system_id]
	var out := {"name": o["name"], "type": "", "lines": [], "picture": null, "fallback": false, "region": Rect2(), "distance": -1.0, "col": o["col"]}
	var own := ""
	var pic_type: String = o["type"]
	match o["type"]:
		"planet":
			out["type"] = "Planet" + ("  ·  %s" % str(d["palette"]).capitalize() if d.has("palette") else "")
			own = NavGrid.planet_picture(d)
			if d.has("desc"): out["lines"].append(d["desc"])
			out["lines"].append("Dockable: land at the surface port." if key == "planet" else "Fly down into its atmosphere to enter.")
		"station":
			out["type"] = "Station"
			own = "res://assets/nav/station_wheel.jpg" if d.get("model", "") == "wheel_station" else ""
			var fac: String = d.get("faction", sys.get("faction", ""))
			if fac != "": out["lines"].append("Faction: %s" % fac)
			out["faction"] = fac
			var sv: Array = d.get("services", [] if d.get("placeholder", false) else Data.NAV_STATION_SERVICES)
			out["services"] = sv
			out["lines"].append("Services: %s" % ("  ·  ".join(sv) if not sv.is_empty() else "none yet (landmark)"))
			if d.has("desc"): out["lines"].append(d["desc"])
		"gate":
			var gk: String = str(d.get("gkind", "jump"))   # v10.6 (owner): a warp gate says WARP GATE and shows the warp hole
			out["type"] = {"warp": "Warp Gate", "rift": "Rift Gate"}.get(gk, "Jump Gate")
			if gk == "warp": pic_type = "warp_gate"
			var dest: String = Data.SYSTEMS[d["to"]]["name"]
			out["destination"] = dest
			out["name"] = "%s > %s" % [o["name"], dest]
			out["lines"].append("Destination: %s%s" % [dest, "" if d["to"] in GS.discovered else "  (uncharted)"])
			out["lines"].append("Fly to it and press DOCK to jump.")
		"belt":
			out["type"] = "Asteroid Belt"
			out["lines"].append("%d rocks, about %d m across. Mind your hull." % [Data.ASTEROID_COUNT if Data.ASTEROIDS_BLOCK else int(d.get("count", 0)), int(o["r"] * 2.0)])
			if Data.ASTEROIDS_BLOCK: out["lines"].append("Block asteroids: shoot them to mine. Some hide gold or diamond inside; TRACTOR the pieces in.")
		"nebula":
			out["type"] = "Nebula"
			out["lines"].append("About %.1f km across. Thick fog inside: radar range drops." % (float(o["r"]) * 2.0 / 1000.0))
		"lane":
			out["type"] = "Trade Lane"
			out["lines"].append("%d rings. SET COURSE flies you to the nearest ring and the lane takes you in." % int(o.get("rings", 0)))
			out["lines"].append("Lanes can run through nebula clouds, never through asteroids or the star.")
		"star":
			out["type"] = "Star"
			out["lines"].append("Too hot to approach: shields and repairs fail close in.")
		"enemy":
			out["type"] = "Ship  ·  Hostile"
			out["lines"].append("Hull %d  ·  Shield %d" % [int(d.get("hull", 0)), int(d.get("shield", 0))])
		"traffic":
			out["type"] = "Ship  ·  Civilian"
			out["lines"].append("Local traffic on its route.")
		"fleet":   # v13.357
			out["type"] = "%s fleet  ·  %s%s" % [str(d.get("faction", "")), str(FleetCatalog.CLASS_NAME.get(str(d.get("class", "")), "")), "  ·  FLAGSHIP" if bool(d.get("is_capital", false)) else ""]
			out["lines"].append(str(FleetCatalog.MAP_ROLE.get(str(d.get("class", "")), d.get("role", ""))))
	var pic := NavGrid.picture(own, pic_type)
	out["picture"] = pic[0]
	out["fallback"] = pic[1]
	if pic[0] != null:
		var ts: Vector2 = (pic[0] as Texture2D).get_size()
		out["region"] = Rect2(ts.x * 0.5 - ts.y * 0.6667, 0, ts.y * 1.3333, ts.y) if ts.x > ts.y * 1.5 else Rect2(Vector2.ZERO, ts)   # world maps are 2:1: show the middle
	if space != null and is_instance_valid(space.player):
		var n := _node(key)
		out["distance"] = space.distance_to(n) if n != null else space.player.global_position.distance_to(o["pos"])
	return out

func _info_planet(key: String, o: Dictionary, d: Dictionary) -> Dictionary:
	var out := {"name": o["name"], "type": "", "lines": [], "picture": null, "fallback": true, "region": Rect2(), "distance": -1.0, "col": o["col"]}
	var sides := Surface.planet_sides(pid, Surface.PLANETS[pid])
	var fac := str(d.get("faction", ""))
	var tg := fac_tag(fac, sides)
	var sec := Missions.sector_name(pid, tile_at(o["pos"]))
	match str(o["type"]):
		"dock":
			out["type"] = "Dock  ·  %s" % (str(tg[0]) if str(tg[0]) != "" else "port")
			var pic := NavGrid.picture("", "station")
			out["picture"] = pic[0]
			if fac != "": out["lines"].append("Faction: %s  (%s)" % [fac, tg[0]])
			if d.has("role"): out["lines"].append(str(d["role"]))
			out["lines"].append("Sector %s. SET COURSE and the autopilot flies you there; DOCK when you're over the pad." % sec)
		"facility":
			out["type"] = "Facility  ·  Level %d  ·  %s" % [int(d.get("difficulty", 1)), tg[0]]
			if fac != "": out["lines"].append("Held by %s (%s)." % [fac, tg[0]])
			out["lines"].append("A base to raid: land by it, go in as the mech, break its reactor." if str(d.get("side", "")) == "hostile" else "Friendly: their people won't shoot.")
			out["lines"].append("Sector %s." % sec)
		"job":
			out["type"] = "Mission point"
			out["lines"].append(str(GS.mission.get("title", "")))
			out["lines"].append("Sector %s. SET COURSE flies you there." % sec)
		"enemy":
			out["type"] = "Ship  ·  " + ("Hostile" if o["col"] == RED else "On patrol")
			out["lines"].append("Hull %d  ·  Shield %d" % [int(d.get("hull", 0)), int(d.get("shield", 0))])
	if out["picture"] != null:
		var ts: Vector2 = (out["picture"] as Texture2D).get_size()
		out["region"] = Rect2(Vector2.ZERO, ts)
	if space != null and is_instance_valid(space.player):
		out["distance"] = _pp().distance_to(Vector3(o["pos"].x, 0, o["pos"].z)) if o["type"] != "enemy" else space.player.global_position.distance_to((o["node"] as Node3D).global_position)
	return out

# ---------------------------------------------------------------- layout and projection
func _layout() -> void:
	var S := get_viewport_rect().size
	# v8.9 (owner, Freelancer maps): the map fills the screen; a fold-down place list on the left, the info card on the
	# right only when something is picked, GALAXY / CLOSE in the top bar.
	map_rect = Rect2(16, 72, S.x - 32, S.y - 88)
	var sys: Dictionary = Data.SYSTEMS[GS.system_id]
	var E: float = _edge()
	var pts: Array = [Vector3.ZERO] if planet_mode else (SystemBuilder._positions(sys) if sys.has("more_planets") else [sys["station"]["pos"], sys["planet"]["pos"]])
	center = Vector3.ZERO
	var span := Vector2(E, E) * 2.0 * 1.08
	var lw0 := minf(340.0, map_rect.size.x * 0.3) + 20.0 if list_open else 0.0   # v8.9: the square sits in the space the list leaves
	var free_w := map_rect.size.x - lw0
	var fit_k := minf(free_w / span.x, (map_rect.size.y - 40.0) / span.y)
	var angled := NavGrid.tilt == "angled"
	var depth: float = map_rect.size.y * 0.5 * Data.NAV_DEPTH
	if heading_up():
		scale_k = map_rect.size.x / Data.NAV_HEADING_SPAN * zoom
		var pp: Vector3 = _pp()
		view.setup(Vector2(map_rect.size.x * 0.5, map_rect.size.y * Data.NAV_HEADING_ANCHOR), Vector3(pp.x, 0, pp.z), scale_k, -space.player.global_basis.z, angled, depth)
	else:
		scale_k = fit_k * zoom * (0.9 if angled else 1.0)
		view.setup(Vector2(lw0 + free_w * 0.5, map_rect.size.y * 0.5 - 10.0), center + pan, scale_k, Vector3.ZERO, angled, depth)
		view.rot += user_rot
	clip.position = map_rect.position
	clip.size = map_rect.size
	canvas.position = Vector2.ZERO
	canvas.size = map_rect.size
	_collect()
	_mark_seen()
	hits.clear()
	for key in objs:
		var o: Dictionary = objs[key]
		hits[key] = _w2m(o["pos"])
		o["px"] = _px(o)
	# top bar
	var bh := 50.0
	btn_close = Rect2(S.x - 16 - 140, 12, 140, bh)
	btn_galaxy = Rect2(btn_close.position.x - 10 - 140, 12, 140, bh)
	# the place list (left) and the info card (right), both over the map
	var lw := minf(340.0, map_rect.size.x * 0.3)
	list_head = Rect2(map_rect.position.x + 10, map_rect.position.y + 10, lw, 44)
	list_rect = Rect2(list_head.position.x, list_head.end.y + 4, lw, map_rect.size.y - 140) if list_open else Rect2()
	var cw := minf(340.0, map_rect.size.x * 0.3)
	card_rect = Rect2(map_rect.end.x - 10 - cw, map_rect.position.y + 10, cw, map_rect.size.y - 150)
	btn_course = Rect2(card_rect.position.x, card_rect.end.y + 8, cw, 56)
	btn_card_x = Rect2(card_rect.end.x - 50, card_rect.position.y + 6, 44, 44)
	# view buttons along the bottom of the map
	var y := map_rect.end.y - 56.0
	var x := map_rect.position.x + 10.0
	btn_orient = Rect2(x, y, 168, 46)
	btn_tilt = Rect2(x + 176, y, 150, 46)
	btn_zoom_out = Rect2(map_rect.end.x - 10 - 46 * 3 - 16, y, 46, 46)
	btn_zoom_in = Rect2(map_rect.end.x - 10 - 46 * 2 - 8, y, 46, 46)
	btn_fit = Rect2(map_rect.end.x - 10 - 46, y, 46, 46)
	compass_pos = Vector2(map_rect.end.x - 210, map_rect.end.y - 34)
	btn_wild = Rect2(x + 176 + 158, y, 170, 46) if planet_mode else Rect2()
	var mx0 := maxf(S.x * 0.40, FS_W + 340.0)
	btn_mission = Rect2(mx0, 12, minf(300.0, btn_galaxy.position.x - mx0 - 290), bh) if mission_ready() else Rect2()
	btn_m_set = Rect2(btn_mission.end.x + 8, 12, 170, bh) if mission_ready() else Rect2()
	btn_m_go = Rect2(btn_m_set.end.x + 8, 12, 90, bh) if mission_ready() else Rect2()
	if pts.is_empty(): return

## v12.61 (owner: "move the full screen button up top, left of the yellow mission block"): where it sits on the map
const FS_W := 176.0
func fs_left() -> float:
	var S := get_viewport_rect().size
	var mx0 := maxf(S.x * 0.40, FS_W + 340.0)
	return mx0 - FS_W - 10.0
func fs_rect() -> Rect2: return Rect2(fs_left(), 15, FS_W, 44)

## How big an object is drawn (pixels): its true size, but never smaller than a readable token.
func _px(o: Dictionary) -> float:
	var s := view.persp(o["pos"])
	match o["type"]:
		"planet": return clampf(float(o["r"]) * scale_k * s, 12.0 if o.get("main", false) else 9.0, 220.0)
		"star": return clampf(float(o["r"]) * scale_k * s, 16.0, 120.0)
		"station": return clampf(float(o["r"]) * scale_k * s, 15.0 if o.get("main", false) else 11.0, 90.0)
		"gate": return clampf(float(o["r"]) * scale_k * s, 14.0, 90.0)
		"belt", "nebula": return maxf(float(o["r"]) * scale_k * s, 14.0)
		"dock", "facility", "job": return 13.0
	return 9.0

func _draw() -> void:
	var S := get_viewport_rect().size
	_layout()
	draw_rect(Rect2(Vector2.ZERO, S), Color(0.01, 0.03, 0.06, 0.96))
	var sys: Dictionary = Data.SYSTEMS[GS.system_id]
	if planet_mode: _txt(self, Vector2(24, 48), "%s  ·  %s%d" % [str(Surface.PLANETS[pid]["name"]).to_upper(), "ABCDEFGHIJ"[space.tile / pg], space.tile % pg + 1], 26, CYAN, HORIZONTAL_ALIGNMENT_LEFT, fs_left() - 34.0)
	else: _txt(self, Vector2(24, 48), "%s  ·  %s" % [sys["name"].to_upper(), sys.get("tile", "")], 28, CYAN, HORIZONTAL_ALIGNMENT_LEFT, fs_left() - 34.0)
	draw_rect(map_rect, Color(0.01, 0.02, 0.045))

# ---------------------------------------------------------------- the map itself (clipped to the map window)
func _draw_map() -> void:
	var ci := canvas
	var sys: Dictionary = Data.SYSTEMS[GS.system_id]
	var local := Rect2(Vector2.ZERO, map_rect.size)
	if planet_mode:
		grid_stats = view.draw_grid(ci, local, 0.0, [], false, font, 0.35)
		_draw_planet_tile(ci)
		_draw_rest(ci, sys, local)
		return
	var through: Array = []
	for key in objs:
		if objs[key]["type"] in ["planet", "station", "gate", "star"]: through.append(objs[key]["pos"])
	grid_stats = view.draw_grid(ci, local, 0.0, through, false, font, 0.35)
	_draw_tile(ci, sys)
	# orbit paths: a polygon circle through each planet, round the middle of the system
	for key in objs:
		var o: Dictionary = objs[key]
		if o["type"] != "planet": continue
		if not sys.get("sun_center", false) or not o.get("seen", true): continue   # v8.9: orbits only round a sun in the middle
		var rad := Vector2(o["pos"].x, o["pos"].z).length()
		if rad > 50.0: ci.draw_polyline(view.plane_ring(Vector3.ZERO, rad, Data.NAV_SIDES["orbit"]), Color(PLANET, 0.22), 1.5)
	# zones lying on the grid
	for nk in objs:
		if objs[nk]["type"] != "nebula" or not objs[nk].get("seen", true): continue
		var neb: Dictionary = objs[nk]
		var np := PackedVector2Array()
		for i in 14:
			var a := TAU * i / 14.0
			var rr: float = float(neb["r"]) * (0.78 + 0.22 * sin(i * 2.3 + 1.0 + nk.length()))
			np.append(view.to_screen(neb["pos"] + Vector3(cos(a) * rr, 0, sin(a) * rr)))
		NavGrid.cloud(ci, np, view.to_screen(neb["pos"]), neb["col"])
		if str((neb["data"] as Dictionary).get("weather", "")) == "rocks" and not bool((neb["data"] as Dictionary).get("main", false)): _map_rocks(ci, neb)   # v13.666: the second asteroid field
		if str((neb["data"] as Dictionary).get("name", "")) != "" and not bool(neb.get("far", false)): _txt(ci, view.to_screen(neb["pos"]) + Vector2(-90, 5), neb["name"], 14, (neb["col"] as Color).lightened(0.45), HORIZONTAL_ALIGNMENT_CENTER, 180)
	var belt: Dictionary = objs["belt"]
	var bc := view.to_screen(belt["pos"])
	if belt.get("seen", true): _draw_belt(ci, belt, bc)
	# patrol areas
	for p in sys["patrols"]:
		if GS.seen_at(GS.system_id, p): ci.draw_polyline(view.plane_ring(p, 2500.0, 12), Color(RED, 0.4), 1.5)
	_draw_lanes(ci, sys)
	_draw_rest(ci, sys, local)

func _draw_belt(ci: CanvasItem, belt: Dictionary, bc: Vector2) -> void:
	ci.draw_polyline(view.plane_ring(belt["pos"], belt["r"], Data.NAV_SIDES["ring"]), Color(belt["col"], 0.8), 2.0)
	ci.draw_polyline(view.plane_ring(belt["pos"], float(belt["r"]) * 0.55, Data.NAV_SIDES["ring"]), Color(belt["col"], 0.3), 1.0)
	_map_rocks(ci, belt)
	_txt(ci, bc + Vector2(-90, float(belt["px"]) * 0.8 + 20), belt["name"], 14, (belt["col"] as Color).lightened(0.2), HORIZONTAL_ALIGNMENT_CENTER, 180)

func _map_rocks(ci: CanvasItem, belt: Dictionary) -> void:
	for i in 26:
		var a2 := i * 2.4
		var rp: Vector3 = belt["pos"] + Vector3(cos(a2), 0, sin(a2)) * float(belt["r"]) * (0.25 + 0.75 * fmod(i * 0.37, 1.0))
		NavGrid.rock(ci, view.to_screen(rp), clampf(float(belt["r"]) * scale_k * 0.09, 3.0, 14.0) * (0.7 + 0.5 * fmod(i * 0.61, 1.0)), belt["col"], i)

## v8.9 (owner, Freelancer maps): the system's square: 10 x 10 squares A-J / 1-10 (v10.3; was 8 x 8), a bright border where the system
## ends, and the fog over the squares you have not flown near yet.
func _draw_tile(ci: CanvasItem, sys: Dictionary) -> void:
	var E: float = Data.SPACE_EDGE
	var n: int = Data.MAP_CELLS
	var w := 2.0 * E / n
	for row in n:   # the squares you have seen are lit; the rest stay dark (fog of war)
		for col in n:
			var x0 := -E + col * w
			var z0 := -E + row * w
			var quad := PackedVector2Array([view.to_screen(Vector3(x0, 0, z0)), view.to_screen(Vector3(x0 + w, 0, z0)), view.to_screen(Vector3(x0 + w, 0, z0 + w)), view.to_screen(Vector3(x0, 0, z0 + w))])
			NavGrid.fill(ci, quad, Data.SYS_MAP_SEEN if GS.cell_seen(GS.system_id, Vector2i(col, row)) else Data.SYS_MAP_FOG)
	var lines := PackedVector2Array()
	for i in range(1, n):
		var v := -E + i * w
		lines.append(view.to_screen(Vector3(v, 0, -E)))
		lines.append(view.to_screen(Vector3(v, 0, E)))
		lines.append(view.to_screen(Vector3(-E, 0, v)))
		lines.append(view.to_screen(Vector3(E, 0, v)))
	ci.draw_multiline(lines, Color(CYAN, 0.42), 1.6)
	var border := PackedVector2Array([view.to_screen(Vector3(-E, 0, -E)), view.to_screen(Vector3(E, 0, -E)), view.to_screen(Vector3(E, 0, E)), view.to_screen(Vector3(-E, 0, E)), view.to_screen(Vector3(-E, 0, -E))])
	ci.draw_polyline(border, Color(CYAN, 0.35), 8.0)
	ci.draw_polyline(border, Color(CYAN.lightened(0.35), 0.95), 2.5)
	for i in n:   # the square names round the edge
		var mid := -E + (i + 0.5) * w
		_txt(ci, view.to_screen(Vector3(mid, 0, -E)) + Vector2(-10, -10), "ABCDEFGHIJK"[i], 18, Color(GOLD, 0.95))
		_txt(ci, view.to_screen(Vector3(mid, 0, E)) + Vector2(-10, 26), "ABCDEFGHIJK"[i], 18, Color(GOLD, 0.95))
		_txt(ci, view.to_screen(Vector3(-E, 0, mid)) + Vector2(-26, 7), str(i + 1), 18, Color(GOLD, 0.95))
		_txt(ci, view.to_screen(Vector3(E, 0, mid)) + Vector2(10, 7), str(i + 1), 18, Color(GOLD, 0.95))

## v12.61: the planet's square: its land (the real heights, water blue), a sector per square with its name, the
## letters (rows) and numbers (columns) round the edge as in the sector names ("B2"), and the fog over the sectors you
## have not flown over yet (an ATLAS from a dock's supplies charts them all).
static var _land_tex := {}
static func land_texture(p: String) -> Texture2D:
	if _land_tex.has(p): return _land_tex[p]
	var g := Surface.grid(p)
	var res := clampi(64 * g, 96, 224)
	var img := Image.create(res, res, false, Image.FORMAT_RGB8)
	var span := float(g) * Surface.TILE
	for y in res:
		for x in res:
			var sm: Array = Surface.sample(p, -Surface.EDGE + (x + 0.5) / res * span, -Surface.EDGE + (y + 0.5) / res * span)
			var hgt: float = float(sm[0])
			var c: Color = sm[1] if sm[1] is Color else Color(0.5, 0.45, 0.35)
			if hgt <= 0.5: c = Color(0.12, 0.3, 0.55)
			else: c = c.darkened(0.45).lightened(clampf(hgt / 900.0, 0.0, 0.45))
			img.set_pixel(x, y, c)
	var tex := ImageTexture.create_from_image(img)
	_land_tex[p] = tex
	return tex

func _draw_planet_tile(ci: CanvasItem) -> void:
	var E := _edge()
	var n := pg
	var w := 2.0 * E / n
	var tex := land_texture(pid)
	var sub := 4   # each sector drawn as 4 x 4 small quads so the angled view bends the land with the grid
	for row in n:
		for col in n:
			var tl := row * n + col
			var seen := GS.sector_seen(pid, tl)
			for sy in sub:
				for sx in sub:
					var x0 := -E + col * w + sx * w / sub
					var z0 := -E + row * w + sy * w / sub
					var q := PackedVector2Array([view.to_screen(Vector3(x0, 0, z0)), view.to_screen(Vector3(x0 + w / sub, 0, z0)), view.to_screen(Vector3(x0 + w / sub, 0, z0 + w / sub)), view.to_screen(Vector3(x0, 0, z0 + w / sub))])
					var u0 := (x0 + E) / (2.0 * E)
					var v0 := (z0 + E) / (2.0 * E)
					var du := 1.0 / (n * sub)
					var uv := PackedVector2Array([Vector2(u0, v0), Vector2(u0 + du, v0), Vector2(u0 + du, v0 + du), Vector2(u0, v0 + du)])
					ci.draw_colored_polygon(q, Color(1, 1, 1, 1) if seen else Color(0.16, 0.2, 0.26, 1), uv, tex)
			var c := view.to_screen(Vector3(-E + (col + 0.5) * w, 0, -E + (row + 0.5) * w))
			var nm := "%s%d %s" % ["ABCDEFGHIJ"[row], col + 1, str(Surface.biome(pid, tl).get("name", "")).to_upper()]
			_txt(ci, c + Vector2(-110, -w * scale_k * 0.36), nm, 13, Color(1, 1, 1, 0.8 if seen else 0.45), HORIZONTAL_ALIGNMENT_CENTER, 220)
			if not seen: _txt(ci, c + Vector2(-110, 6), "UNCHARTED", 14, Color(CYAN, 0.55), HORIZONTAL_ALIGNMENT_CENTER, 220)
			if tl == space.tile:
				var cur := PackedVector2Array([view.to_screen(Vector3(-E + col * w, 0, -E + row * w)), view.to_screen(Vector3(-E + (col + 1) * w, 0, -E + row * w)), view.to_screen(Vector3(-E + (col + 1) * w, 0, -E + (row + 1) * w)), view.to_screen(Vector3(-E + col * w, 0, -E + (row + 1) * w))])
				cur.append(cur[0])
				ci.draw_polyline(cur, Color(CYAN.lightened(0.3), 0.95), 2.5)
	var lines := PackedVector2Array()
	for i in range(1, n * 2):   # sector lines, and a finer line through each sector
		var v := -E + i * w * 0.5
		lines.append(view.to_screen(Vector3(v, 0, -E)))
		lines.append(view.to_screen(Vector3(v, 0, E)))
		lines.append(view.to_screen(Vector3(-E, 0, v)))
		lines.append(view.to_screen(Vector3(E, 0, v)))
	ci.draw_multiline(lines, Color(CYAN, 0.3), 1.2)
	var border := PackedVector2Array([view.to_screen(Vector3(-E, 0, -E)), view.to_screen(Vector3(E, 0, -E)), view.to_screen(Vector3(E, 0, E)), view.to_screen(Vector3(-E, 0, E)), view.to_screen(Vector3(-E, 0, -E))])
	ci.draw_polyline(border, Color(CYAN, 0.35), 8.0)
	ci.draw_polyline(border, Color(CYAN.lightened(0.35), 0.95), 2.5)
	for i in n:   # the sector names round the edge: numbers along the top and bottom, letters down the sides
		var mid := -E + (i + 0.5) * w
		_txt(ci, view.to_screen(Vector3(mid, 0, -E)) + Vector2(-6, -10), str(i + 1), 18, Color(GOLD, 0.95))
		_txt(ci, view.to_screen(Vector3(mid, 0, E)) + Vector2(-6, 26), str(i + 1), 18, Color(GOLD, 0.95))
		_txt(ci, view.to_screen(Vector3(-E, 0, mid)) + Vector2(-26, 7), "ABCDEFGHIJ"[i], 18, Color(GOLD, 0.95))
		_txt(ci, view.to_screen(Vector3(E, 0, mid)) + Vector2(10, 7), "ABCDEFGHIJ"[i], 18, Color(GOLD, 0.95))

## v8.9 (owner, Freelancer maps): the trade lanes as dotted lines (in flight: the real lanes; docked: from the data).
func _draw_lanes(ci: CanvasItem, sys: Dictionary) -> void:
	var segs: Array = []
	if space != null and not space.lanes.is_empty():
		for ln in space.lanes:
			var rows: Array = ln["up"]
			if rows.size() >= 2: segs.append([rows[0], rows[-1], rows])
	elif sys.has("lane_plan"):   # v11.65: the hand-made network
		for sg in SystemBuilder.layout_segments(sys): segs.append([sg[0], sg[1], []])
	elif not SystemBuilder.is_enemy_space(sys) and not sys.get("open", false):
		# v11.48 (owner: "fix trade lanes"): docked, the map drew a star of lanes out of the station; draw the real lane
		# network (SystemBuilder.lane_tree, as in flight): a lane close to another one chains on from the nearer place
		var pts: Array = [sys["station"]["pos"], sys["planet"]["pos"]]
		for g in sys["gates"]: pts.append(g["pos"])
		for e in SystemBuilder.lane_tree(pts): segs.append([pts[e[0]], pts[e[1]], []])
	for sg in segs:
		var a := view.to_screen(sg[0])
		var b := view.to_screen(sg[1])
		ci.draw_line(a, b, Color(Data.LANE_TINT, 0.25), 7.0)
		ci.draw_line(a, b, Color(Data.LANE_TINT, 0.85), 2.0)
		for rp in sg[2]: ci.draw_circle(view.to_screen(rp), 3.0, Color(Data.LANE_TINT.lightened(0.4), 0.9))
	for jn in sys.get("junctions", {}):   # v11.65: the choke points, where lanes meet and split
		var jp := view.to_screen(sys["junctions"][jn])
		ci.draw_circle(jp, 7.0, Color(1.0, 0.7, 0.2, 0.95))
		ci.draw_arc(jp, 11.0, 0, TAU, 20, Color(1.0, 0.8, 0.4, 0.9), 2.0)
		_txt(ci, jp + Vector2(12, -8), str(jn).to_upper(), 12, Color(1.0, 0.8, 0.4, 0.95))

func _draw_rest(ci: CanvasItem, sys: Dictionary, local: Rect2) -> void:
	# the course: under the bodies, over the grid
	route = {}
	var dest_n: Node3D = null
	if space != null and is_instance_valid(space.player):
		if space.nav_dest != null and is_instance_valid(space.nav_dest): dest_n = space.nav_dest   # v1.5i: the GPS destination
		elif space.autopilot != null and is_instance_valid(space.autopilot): dest_n = space.autopilot
	if dest_n != null:
		var a3 := view.to_screen(_pp())
		var b3 := view.to_screen(_np(dest_n))
		var dist: float = space.distance_to(dest_n)
		route = {"from": a3 + map_rect.position, "to": b3 + map_rect.position, "dist": dist, "eta": space.nav_eta() if dest_n == space.nav_dest else space.trip_time(dist), "name": str(dest_n.name)}
		var plan: Dictionary = space.nav_plan() if dest_n == space.nav_dest else {}
		if plan.get("via", "") == "lane" and not plan.get("riding", false):   # v1.5m: fastest by trade lane: fly to its mouth, ride it, fly on
			var e3 := view.to_screen(plan["entry"])
			var x3 := view.to_screen(plan["exit"])
			NavGrid.route(ci, a3, e3, Data.GPS_ROUTE_COLOR, t)
			ci.draw_line(e3, x3, Color(0.55, 0.85, 1.0), 6.0)
			NavGrid.route(ci, x3, b3, Data.GPS_ROUTE_COLOR, t)
			ci.draw_circle(e3, 7.0, Color(0.55, 0.85, 1.0))
			_txt(ci, (e3 + x3) * 0.5 + Vector2(10, 14), "TRADE LANE", 13, Color(0.55, 0.85, 1.0))
			route["via"] = "lane"
		else:
			NavGrid.route(ci, a3, b3, Data.GPS_ROUTE_COLOR, t)
			route["via"] = "direct"
		_txt(ci, a3 + Vector2(-26, -14), "A", 15, Color.WHITE)
		_txt(ci, (a3 + b3) * 0.5 + Vector2(12, -8), "%s  ·  ETA %s" % [_dist(dist), _eta(route["eta"])], 16, Color.WHITE)
		# v1.5i stage 2: the later stops, joined in order; numbered (the last is B)
		var stops: Array = space.nav_route if dest_n == space.nav_dest else [dest_n]
		var prev := b3
		for i in stops.size():
			var sp := view.to_screen(_np(stops[i] as Node3D))
			if i > 0: NavGrid.route(ci, prev, sp, Color(Data.GPS_ROUTE_COLOR, 0.75), t)
			ci.draw_circle(sp, 10.0, Data.GPS_ROUTE_COLOR)
			if i == stops.size() - 1: ci.draw_arc(sp, 16.0 + 3.0 * sin(t * 4.0), 0, TAU, 24, Color(Data.GPS_ROUTE_COLOR, 0.7), 2.0)
			_txt(ci, sp + Vector2(-5, 5), str(i + 1) if stops.size() > 1 else "B", 13, Color.WHITE)
			prev = sp
		route["stops"] = stops.size()
	# bodies, far ones first so near ones overlap them in the angled view
	var order: Array = objs.keys()
	order.sort_custom(func(a4, b4): return (hits[a4] as Vector2).y < (hits[b4] as Vector2).y)
	var placed: Array = []   # v11.53 (owner: labels overlap round F4-F6): label boxes drawn so far; a new one steps clear
	for key in order:
		var o2: Dictionary = objs[key]
		if not o2.get("seen", true): continue   # v8.9: still in the fog
		var c := view.to_screen(o2["pos"])
		var r: float = o2["px"]
		if not local.grow(r * 2.0 + 160.0).has_point(c): continue   # outside the map window
		match o2["type"]:
			"dock", "facility": fac_marker(ci, c, str(o2["data"].get("faction", "")), o2["type"], selected == key, 11.0 if o2["type"] == "dock" else 10.0)
			"job":
				var cur: bool = o2.get("current", false)
				var pr2: float = 11.0 + (2.0 * sin(t * 5.0) if cur else 0.0)
				NavGrid.fill(ci, PackedVector2Array([c + Vector2(0, -pr2), c + Vector2(pr2, 0), c + Vector2(0, pr2), c + Vector2(-pr2, 0)]), GOLD if cur else Color(GOLD, 0.55))
				ci.draw_polyline(PackedVector2Array([c + Vector2(0, -pr2 - 3), c + Vector2(pr2 + 3, 0), c + Vector2(0, pr2 + 3), c + Vector2(-pr2 - 3, 0), c + Vector2(0, -pr2 - 3)]), Color(0.1, 0.06, 0, 0.9), 2.0)
				_txt(ci, c + Vector2(-5, 5), str(o2.get("num", "")), 12, Color(0.1, 0.06, 0))
			"planet": NavGrid.sphere(ci, c, r, o2["col"], Data.NAV_SIDES["planet"])
			"star": NavGrid.star(ci, c, r, o2["col"])
			"station": NavGrid.station(ci, c, r, o2["col"])
			"gate": NavGrid.gate(ci, c, r, o2["col"])
			"fleet":   # v13.357: the ship's own top-down picture, turned to its heading, sized by its class; the flagship marked
				draw_fleet_sprite(ci, c, o2, view.rot, t)
				if bool(o2.get("capital", false)): _txt(ci, c + Vector2(Data.FLEET_MAP_PX * 0.7, -8), "FLAGSHIP  ·  %s" % str(o2["name"]), 13, GOLD)
			"enemy", "traffic":
				var nd: Node3D = o2["node"]
				var f: Vector3 = -nd.global_basis.z
				NavGrid.dart(ci, c, 14.0 if o2.get("big", false) else 8.0, Vector2(f.x, f.z).rotated(view.rot), o2["col"])
				if o2.get("big", false): _txt(ci, c + Vector2(14, -8), str(o2["name"]), 12, o2["col"])
		if o2["type"] in ["planet", "station", "gate", "star", "dock", "facility", "job"]:
			var main_obj: bool = o2.get("main", false) or o2["type"] in ["gate", "job"]
			var label: String = o2["name"]
			if o2["type"] == "facility": label = "%s  L%d" % [o2["name"], int(o2["data"].get("difficulty", 1))]
			if o2["type"] in ["dock", "facility"]:
				var tg2 := fac_tag(str(o2["data"].get("faction", "")), Surface.planet_sides(pid, Surface.PLANETS[pid]))
				if str(tg2[0]) != "": label += "  ·  " + str(tg2[0])
			if o2["type"] == "gate": label = "%s > %s" % [o2["name"], Data.SYSTEMS[o2["data"]["to"]]["name"]]
			var fs: int = 16 if main_obj else 13
			var lw: float = ThemeDB.fallback_font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			var at := c + Vector2(r + 8, 6)
			var box := Rect2(at + Vector2(0, -fs), Vector2(lw, fs + 4.0))
			for tries in 8:   # right, then below / above, then the left side
				var hit := false
				for q: Rect2 in placed:
					if q.intersects(box): hit = true; break
				if not hit: break
				var step: Array = [Vector2(0, fs + 4.0), Vector2(0, -(fs + 4.0)), Vector2(0, 2.0 * (fs + 4.0)), Vector2(0, -2.0 * (fs + 4.0))]
				var dx := 0.0 if tries < 4 else -(lw + 2.0 * r + 16.0)
				at = c + Vector2(r + 8 + dx, 6) + (step[tries % 4] as Vector2)
				box = Rect2(at + Vector2(0, -fs), Vector2(lw, fs + 4.0))
			placed.append(box)
			if (at - (c + Vector2(r + 8, 6))).length() > fs: ci.draw_line(c + Vector2(r * 0.7, 0), at + Vector2(-2, -fs * 0.35), Color(o2["col"], 0.45), 1.0)   # (a leader line back to its icon)
			var lc: Color = o2["col"]
			if o2["type"] in ["dock", "facility"]: lc = Color.WHITE
			_txt(ci, at, label, fs, lc if main_obj else Color(lc, 0.85))
	if selected == "point" and way_pos != Vector3.INF:
		var wp := view.to_screen(way_pos)
		NavGrid.fill(ci, PackedVector2Array([wp + Vector2(0, -12), wp + Vector2(12, 0), wp + Vector2(0, 12), wp + Vector2(-12, 0)]), GOLD)
		NavGrid.brackets(ci, wp, 20.0, Color.WHITE, 0.5 + 0.5 * sin(t * 5.0))
		_txt(ci, wp + Vector2(26, 6), "WAYPOINT", 15, GOLD)
	elif selected != "" and objs.has(selected):
		NavGrid.brackets(ci, view.to_screen(objs[selected]["pos"]), maxf(18.0, float(objs[selected]["px"]) + 8.0), Color(0.75, 0.95, 1.0), 0.5 + 0.5 * sin(t * 5.0))
	if planet_mode:   # v12.61: the job's points joined in order, from the next one on
		var jprev := Vector2.INF
		for k2 in objs:
			if objs[k2]["type"] != "job": continue
			var jc := view.to_screen(objs[k2]["pos"])
			if jprev != Vector2.INF:
				var segs := int(jprev.distance_to(jc) / 10.0)
				for k3 in segs:
					if k3 % 2 == 0: ci.draw_line(jprev.lerp(jc, float(k3) / segs), jprev.lerp(jc, float(k3 + 1) / segs), Color(GOLD, 0.5), 2.0)
			jprev = jc
	# v1.5e: the mission waypoint (gold diamond, as on the HUD)
	if space != null and is_instance_valid(space.player):
		var mw: Dictionary = space.mission_waypoint()
		if not mw.is_empty() and is_instance_valid(mw["node"]):
			var mp := view.to_screen(_np(mw["node"] as Node3D))
			NavGrid.fill(ci, PackedVector2Array([mp + Vector2(0, -11), mp + Vector2(11, 0), mp + Vector2(0, 11), mp + Vector2(-11, 0)]), GOLD)
			ci.draw_polyline(PackedVector2Array([mp + Vector2(0, -16), mp + Vector2(16, 0), mp + Vector2(0, 16), mp + Vector2(-16, 0), mp + Vector2(0, -16)]), Color(GOLD, 0.5 + 0.5 * sin(t * 4.0)), 2.0)
			_txt(ci, mp + Vector2(22, -10), "MISSION", 14, GOLD)
	# you
	if space != null and is_instance_valid(space.player):
		var pp := view.to_screen(_pp())
		var fw: Vector3 = -space.player.global_basis.z
		var dir := Vector2(fw.x, fw.z).rotated(view.rot)
		if not planet_mode:
			for rr2 in [Data.FOG_REVEAL]:   # v8.9: the ring you uncover the map within
				ci.draw_polyline(view.plane_ring(space.player.global_position, rr2, Data.NAV_SIDES["ring"]), Color(1, 1, 1, 0.16), 1.0)
		NavGrid.fill(ci, NavGrid.poly(pp, 22.0, 12), Color(1, 1, 1, 0.1))
		NavGrid.dart(ci, pp, 17.0, dir, Color.WHITE, true)
		var readout := "YOU  ·  %d m/s" % int(space.speed_now)
		if planet_mode: readout += "  ·  ALT %d m" % int(space.altitude)
		if not route.is_empty(): readout += "  ·  ETA %s" % _eta(route["eta"])
		_txt(ci, pp + Vector2(22, 18), readout, 13, Color.WHITE)
	ci.draw_rect(local, Color(CYAN, 0.45), false, 2.0)

static func _dist(d: float) -> String:
	return "%.1f km" % (d / 1000.0) if d >= 1000.0 else "%d m" % int(d)

static func _eta(sec: float) -> String:
	var s := int(sec)
	return "%d:%02d" % [s / 60, s % 60]

# ---------------------------------------------------------------- panels, buttons and the info card (over the map)
func _draw_over() -> void:
	var ci := over
	var S := get_viewport_rect().size
	var sys: Dictionary = Data.SYSTEMS[GS.system_id]
	# compass: always there, always points at true north
	NavGrid.compass(ci, compass_pos, 26.0, view.north_angle(), font)
	_btn(ci, btn_orient, "HEADING-UP" if not heading_up() else "NORTH-UP", space != null, CYAN, 16)
	_btn(ci, btn_tilt, "OVERHEAD" if NavGrid.tilt == "angled" else "ANGLED", true, CYAN, 16)
	_btn(ci, btn_zoom_out, "−", zoom > Data.NAV_ZOOM[0] + 0.001, CYAN, 26)
	_btn(ci, btn_zoom_in, "+", zoom < Data.NAV_ZOOM[1] - 0.001, CYAN, 26)
	_btn(ci, btn_fit, "FIT", true, CYAN, 14)
	if planet_mode: _btn(ci, btn_wild, "WILDLIFE TEST", true, GREEN, 14)
	if btn_mission.size.x > 0.0:   # v1.7v: CURRENT MISSION (v8.9: in the top bar)
		var mw: Dictionary = space.mission_waypoint()
		var on: bool = space.gps_mission and space.nav_dest != null and space.nav_dest == mw.get("node")
		ci.draw_rect(btn_mission, Color(GOLD, 0.85) if on else Color(0.12, 0.09, 0.02, 0.88))
		ci.draw_rect(btn_mission, GOLD, false, 2.5)
		var tc: Color = Color(0.08, 0.06, 0.0) if on else GOLD
		_txt(ci, btn_mission.position + Vector2(10, 21), "★ MISSION" + ("  ·  SET" if on else ""), 15, tc, HORIZONTAL_ALIGNMENT_LEFT, btn_mission.size.x - 20)
		_txt(ci, btn_mission.position + Vector2(10, 42), str(mw.get("title", "")), 12, tc if on else Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, btn_mission.size.x - 20)
		_btn(ci, btn_m_set, "SET WAYPOINT" if not on else "WAYPOINT SET", true, Color(0.3, 0.6, 1.0), 14)
		_btn(ci, btn_m_go, "GO", true, GREEN, 22)
	_btn(ci, btn_galaxy, "GALAXY", true, CYAN, 18)
	_btn(ci, btn_close, "CLOSE", true, CYAN, 18)
	# v8.9 (owner): the place list folds down on the left, like CONTACTS in flight
	var hc := Color(0.02, 0.06, 0.1, 0.9)
	ci.draw_rect(list_head, hc)
	ci.draw_rect(list_head, Color(CYAN, 0.6), false, 2)
	_txt(ci, list_head.position + Vector2(12, 29), ("▾ " if list_open else "▸ ") + "PLACES" + ("" if space == null else "  ·  %d" % dest_list().size()), 17, CYAN, HORIZONTAL_ALIGNMENT_LEFT, list_head.size.x - 24)
	if list_open:
		if space != null and is_instance_valid(space.player): _dest_panel(ci, list_rect)
		else: _known_panel(ci, list_rect, sys)
	if selected != "":
		_card(ci)
		var can := space != null and space.controls
		_btn(ci, btn_course, "SET COURSE", can, GREEN)

## Docked (no ship in space): what is known about this system.
func _known_panel(ci: CanvasItem, sm: Rect2, sys: Dictionary) -> void:
	ci.draw_rect(sm, PANEL)
	ci.draw_rect(sm, Color(CYAN, 0.35), false, 2)
	_txt(ci, sm.position + Vector2(14, 28), "KNOWN SPACE", 16, CYAN)
	_txt(ci, sm.position + Vector2(14, 52), "%s  ·  tile %s  ·  %s" % [sys["name"], sys.get("tile", "?"), sys.get("faction", "")], 15, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, sm.size.x - 28)
	var gy := 78.0
	for gd in sys["gates"]:
		if gy > sm.size.y - 40: break
		var known2: bool = gd["to"] in GS.discovered
		_txt(ci, sm.position + Vector2(14, gy), "%s > %s" % [gd["name"], Data.SYSTEMS[gd["to"]]["name"] + ("" if known2 else "  (uncharted)")], 14, GOLD if known2 else Color(1, 1, 1, 0.6), HORIZONTAL_ALIGNMENT_LEFT, sm.size.x - 28)
		gy += 22.0
	_txt(ci, sm.position + Vector2(14, sm.size.y - 14), "%d of %d systems charted." % [GS.discovered.size(), Data.SYSTEMS.size()], 13, Color(0.85, 0.9, 0.95), HORIZONTAL_ALIGNMENT_LEFT, sm.size.x - 28)

var dest_rows := {}   # key -> Rect2 (screen) of the destination list rows drawn last frame

func _dest_panel(ci: CanvasItem, rc: Rect2) -> void:
	dest_rows = {}
	route_btns = {}
	add_btns = {}
	ci.draw_rect(rc, PANEL)
	ci.draw_rect(rc, Color(CYAN, 0.35), false, 2)
	var col: Color = Data.GPS_ROUTE_COLOR
	var y := rc.position.y + 26.0
	# ---- v1.7v (owner: "too much"): just the destination, with GO and CLEAR
	var stops: Array = space.nav_route
	if not stops.is_empty():
		var lens: Array = space.route_lengths()
		var d0: Node3D = stops[0]
		var dr := Rect2(rc.position.x + 8, y - 18, rc.size.x - 16, 52)
		ci.draw_rect(dr, Color(col, 0.22))
		_txt(ci, dr.position + Vector2(8, 20), "GOING TO: %s" % d0.name, 14, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, dr.size.x - 160)
		_txt(ci, dr.position + Vector2(8, 42), "%s  ·  ETA %s%s" % [_dist(lens[1]), _eta(space.trip_time(lens[1])), ("  ·  %d stops" % stops.size()) if stops.size() > 1 else ""], 12, col, HORIZONTAL_ALIGNMENT_LEFT, dr.size.x - 160)
		var gb := Rect2(dr.end.x - 148, dr.position.y + 8, 70, 36)   # fly it on autopilot
		ci.draw_rect(gb, Color(0.15, 0.6, 0.3, 0.85) if not space.nav_go else Color(0.15, 0.6, 0.3, 0.4))
		_txt(ci, gb.position + Vector2(0, 24), "GO", 16, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, gb.size.x)
		route_btns["go"] = gb
		var cb := Rect2(dr.end.x - 74, dr.position.y + 8, 66, 36)
		ci.draw_rect(cb, Color(1, 1, 1, 0.1))
		_txt(ci, cb.position + Vector2(0, 23), "CLEAR", 12, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, cb.size.x)
		route_btns["clear"] = cb
		y += 44.0
		if gps_note != "": _txt(ci, Vector2(rc.position.x + 14, y + 6), gps_note, 12, Color(1, 1, 1, 0.75), HORIZONTAL_ALIGNMENT_LEFT, rc.size.x - 28)
		y += 18.0
	elif gps_note != "":
		_txt(ci, Vector2(rc.position.x + 14, y), gps_note, 12, Color(1, 1, 1, 0.75), HORIZONTAL_ALIGNMENT_LEFT, rc.size.x - 28)
		y += 14.0
	# ---- the places: tap = go there (the route becomes this one stop); + = ADD WAYPOINT
	_txt(ci, Vector2(rc.position.x + 14, y + 16), "GPS  ·  TAP A PLACE TO GO", 15, CYAN)
	y += 26.0
	var rows: Array = dest_list()
	var cur: Node3D = space.nav_dest if space.nav_dest != null and is_instance_valid(space.nav_dest) else null
	for i in rows.size():
		if y + 36.0 > rc.end.y - 4.0: break
		var r: Dictionary = rows[i]
		var rr := Rect2(rc.position.x + 8, y, rc.size.x - 16, 34)
		var mine: bool = cur != null and (str(cur.name) == str(r["name"]).validate_node_name() or str(cur.name) == r["name"] or (r["key"] != "mission" and _node(str(r["key"])) == cur))
		ci.draw_rect(rr, Color(col, 0.28) if mine else Color(1, 1, 1, 0.04))
		_txt(ci, rr.position + Vector2(8, 15), str(r["name"]), 13, GOLD if r["key"] == "mission" else Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, rr.size.x - 112)
		_txt(ci, rr.position + Vector2(8, 29), str(r["kind"]), 10, Color(0.75, 0.85, 0.95), HORIZONTAL_ALIGNMENT_LEFT, rr.size.x - 130)
		_txt(ci, rr.position + Vector2(rr.size.x - 100, 22), _dist(float(r["dist"])), 13, CYAN, HORIZONTAL_ALIGNMENT_RIGHT, 92)
		dest_rows[str(r["key"])] = Rect2(rr.position + position, rr.size)
		y += 37.0

func _card(ci: CanvasItem) -> void:
	var inf := info(selected)
	if inf.is_empty():
		selected = ""
		return
	var r := card_rect
	var col: Color = inf["col"]
	ci.draw_rect(r, PANEL)
	ci.draw_rect(r, Color(col, 0.7), false, 2)
	var pw := r.size.x - 20.0
	var ph := minf(pw * 0.75, r.size.y * 0.5)
	var pr := Rect2(r.position + Vector2(10, 10), Vector2(pw, ph))
	ci.draw_rect(pr, Color(0.0, 0.02, 0.05))
	var tex: Texture2D = inf["picture"]
	if tex != null:
		var src: Rect2 = inf["region"]
		var want := pr.size.x / pr.size.y
		if src.size.x / src.size.y > want: src = Rect2(src.position.x + (src.size.x - src.size.y * want) * 0.5, src.position.y, src.size.y * want, src.size.y)
		else: src = Rect2(src.position.x, src.position.y + (src.size.y - src.size.x / want) * 0.5, src.size.x, src.size.x / want)
		var world_map: bool = objs.has(selected) and str(objs[selected]["type"]) == "planet" and tex.get_size().x > tex.get_size().y * 1.5
		if world_map:   # v11.97 (owner): show the planet itself (its texture on a turning globe), not a flat world map
			_globe_want = {"rect": Rect2(pr.get_center() - Vector2(ph, ph) * 0.46, Vector2(ph, ph) * 0.92), "tex": tex}
			var sv := NavGrid.new()
			sv.setup(pr.get_center(), Vector3.ZERO, 1.0, Vector3.ZERO, false, 900.0)
			sv.draw_grid(ci, pr)
		else: ci.draw_texture_rect_region(tex, pr, src)
	else:   # no picture at all: a code-made token, never a broken image
		var c := pr.get_center()
		var pv := NavGrid.new()
		pv.setup(c, Vector3.ZERO, 1.0, Vector3.ZERO, false, 900.0)
		pv.draw_grid(ci, pr)
		var tp: String = objs[selected]["type"] if objs.has(selected) else "point"
		match tp:
			"planet": NavGrid.sphere(ci, c, ph * 0.3, col)
			"star": NavGrid.star(ci, c, ph * 0.2, col)
			"station": NavGrid.station(ci, c, ph * 0.3, col)
			"gate": NavGrid.gate(ci, c, ph * 0.3, col)
			"belt":
				for i in 7: NavGrid.rock(ci, c + Vector2(cos(i * 2.4), sin(i * 2.4) * 0.6) * ph * 0.28 * fmod(i * 0.37 + 0.3, 1.0), ph * 0.1, col, i)
			"nebula": NavGrid.cloud(ci, NavGrid.poly(c, ph * 0.34, 14), c, col)
			"point": NavGrid.route(ci, c + Vector2(-pw * 0.3, ph * 0.25), c + Vector2(0, ph * 0.15), GOLD, t)
			"dock", "facility": fac_marker(ci, c, str(objs[selected]["data"].get("faction", "")), tp, false, ph * 0.22)
			"job": NavGrid.fill(ci, PackedVector2Array([c + Vector2(0, -ph * 0.25), c + Vector2(ph * 0.25, 0), c + Vector2(0, ph * 0.25), c + Vector2(-ph * 0.25, 0)]), GOLD)
			_: NavGrid.dart(ci, c, ph * 0.22, Vector2(0.4, -1), col, true)
	ci.draw_rect(pr, Color(col, 0.6), false, 1.5)
	_btn(ci, btn_card_x, "X", true, CYAN, 20)
	var y := pr.end.y + 30.0
	var nm: String = inf["name"]
	var fs := 22
	while fs > 14 and font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > r.size.x - 24: fs -= 1
	_txt(ci, Vector2(r.position.x + 12, y), nm, fs, GOLD)
	y += 24.0
	_txt(ci, Vector2(r.position.x + 12, y), str(inf["type"]).to_upper(), 14, col.lightened(0.3))
	if float(inf["distance"]) >= 0.0:
		_txt(ci, Vector2(r.position.x, y), _dist(inf["distance"]), 15, CYAN, HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 12)
	y += 22.0
	for line: String in inf["lines"]:
		if y > r.end.y - 10: break
		var rows := maxi(1, int(ceil(font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x / (r.size.x - 24))))
		rows = mini(rows, maxi(1, int((r.end.y - y) / 18.0) + 1))
		ci.draw_multiline_string(font, Vector2(r.position.x + 12, y), line, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 24, 14, rows, Color(0.86, 0.91, 0.96))
		y += 18.0 * rows + 4.0

func _btn(ci: CanvasItem, r: Rect2, label: String, enabled: bool, col: Color, size := 21) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(col.darkened(0.6), 0.9) if enabled else Color(0.03, 0.06, 0.1, 0.85)
	sb.border_color = Color(col, 0.9 if enabled else 0.25)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	ci.draw_style_box(sb, r)
	_txt(ci, r.position + Vector2(0, r.size.y * 0.5 + size * 0.36), label, size, Color(1, 1, 1, 1.0 if enabled else 0.35), HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
