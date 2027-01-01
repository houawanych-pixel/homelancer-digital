class_name Diag
extends RefCounted
## v13.583 (owner: "if she can report the problem and see what's going on, I can copy the text and paste it back ...
## would she be able to see the screen at the moment and see the black screen, and find a location on the map and find
## out what's actually happening"): a problem report. Everything the game knows about this moment, as one block of
## text for the owner to copy and paste to the builder: build, where you are, the camera, what is being drawn, how
## bright the picture on screen really is, the graphics load, the mic and brain, and errors the browser caught.

static var msgs: Array = []     # the last messages the game showed
static func note(t: String) -> void:
	msgs.append("%s %s" % [Time.get_time_string_from_system(), t])
	while msgs.size() > 14: msgs.pop_front()

## v13.663 (owner, after a job: the ship blew up, the mission was done, and Aurora had nothing to say about it): how the last
## jobs ended, kept after you are out of the ship, so a problem told afterwards still says what came before it.
static var jobs: Array = []
static func job(t: String) -> void:
	jobs.append("%s %s" % [Time.get_time_string_from_system(), t])
	while jobs.size() > 6: jobs.pop_front()

static func _job_line(d: Dictionary) -> String:
	if d.is_empty(): return "none"
	var out: Array = []
	for k in ["title", "kind", "id", "ship", "name", "site", "sys", "level", "pay", "stage", "left", "deliver", "boarded"]:
		if d.has(k): out.append("%s %s" % [k, str(d[k]).left(60)])
	return ", ".join(out)

## How bright the 3D picture on screen is right now (0 = black, 1 = white), and how flat (0 = one colour).
static func screen(vp: Viewport) -> Array:
	var im: Image = vp.get_texture().get_image()
	if im == null: return [-1.0, -1.0, Color.BLACK]
	im.resize(32, 18, Image.INTERPOLATE_BILINEAR)
	var s := 0.0
	var lo := 9.0
	var hi := -9.0
	var mid: Color = im.get_pixel(16, 9)
	for y in 18:
		for x in 32:
			var l := im.get_pixel(x, y).get_luminance()
			s += l
			lo = minf(lo, l)
			hi = maxf(hi, l)
	return [s / 576.0, hi - lo, mid]

static func report(main: Node) -> String:
	var L: Array = []
	L.append("=== HOMELANCER PROBLEM REPORT ===")
	L.append("build %s   %s   %s" % [Data.VERSION, Time.get_datetime_string_from_system(false, true), OS.get_name()])
	var vp := main.get_viewport()
	var sz := vp.get_visible_rect().size
	L.append("screen %dx%d   fps %d   state %s   view %s   form %s" % [int(sz.x), int(sz.y), int(Engine.get_frames_per_second()), str(main.get("state")), GS.view, GS.form])
	var sc := screen(vp)
	var look := "BLACK / ONE FLAT COLOUR" if float(sc[1]) < 0.06 and float(sc[0]) < 0.2 else ("one flat colour" if float(sc[1]) < 0.06 else "a normal picture")
	L.append("picture: brightness %.2f, spread %.2f, centre colour #%s  => %s  (buttons and text are part of this)" % [float(sc[0]), float(sc[1]), (sc[2] as Color).to_html(false), look])
	var sp = main.get("space")
	if sp != null and is_instance_valid(sp) and is_instance_valid(sp.get("player")):
		var p: Vector3 = sp.player.global_position
		L.append("system %s   boarding %s   on planet %s   ground mode %s   grounded %s   on foot %s" % [str(GS.system_id), sp.boarding, sp.surface_mode, sp.ground_mode, sp.grounded, sp.on_foot])
		L.append("player pos %s   speed %d m/s   mech frame %s   model shown %s" % [str(p.snappedf(0.1)), int((sp.vel as Vector3).length()), GS.mech_frame(), is_instance_valid(sp.model) and (sp.model as Node3D).is_visible_in_tree()])
		var cam := vp.get_camera_3d()
		if cam != null:
			var cf: Vector3 = -cam.global_basis.z
			L.append("camera pos %s   looking %s   fov %d   near %.2f far %d   pulled in %.1f m   offset from player %s" % [str(cam.global_position.snappedf(0.1)), str(cf.snappedf(0.01)), int(cam.fov), cam.near, int(cam.far), float(sp.cam_clipped), str((cam.global_position - p).snappedf(0.1))])
		if sp.boarding:
			var here := Boarding.room_at(p)
			var croom := Boarding.room_at(cam.global_position) if cam != null else ""
			var R: Dictionary = Boarding.ROOMS.get(here, {})
			L.append("ship %s   phase %s   room %s (%s)   camera's room %s   deck %s" % [str(sp.board.get("ship", "?")), str(sp.board.get("phase", "?")), here if here != "" else "NONE", str(R.get("label", "")), croom if croom != "" else "NONE", str(sp._deck_seen)])
			L.append("floor here %.1f   roof here %.1f   room box %s" % [Boarding.floor_at(p), Boarding.roof_at(p), str(R.get("r", []))])
			var vis := 0
			var tree := 0
			var hid_deck := 0
			var own := 0
			var own_vis := 0
			for n0 in sp._stream_nodes:
				if not is_instance_valid(n0): continue
				var n := n0 as Node3D
				if n.visible: vis += 1
				if n.is_visible_in_tree(): tree += 1
				if bool(n.get_meta("deck_hid", false)): hid_deck += 1
				if n.has_meta("room") and ShipMap3D.room_base(str(n.get_meta("room"))) == ShipMap3D.room_base(here):
					own += 1
					if n.is_visible_in_tree(): own_vis += 1
			L.append("room pieces: %d switched on, %d really showing, %d hidden by deck, of %d   this room's own pieces showing %d of %d   rooms in range %d   camera's room in range %s" % [vis, tree, hid_deck, sp._stream_nodes.size(), own_vis, own, sp.stream_rooms, sp._stream_near.has(croom) if croom != "" else false])
			L.append("guards live on this floor %d (awake %d)   waiting on other floors %d   faction %s" % [sp.enemies.size(), sp.guards_awake, sp._parked.size(), str(sp.board.get("faction", "?"))])
	L.append("mission now: %s" % _job_line(GS.mission))
	L.append("boarding job now: %s" % _job_line(main.board_job() if main.has_method("board_job") else {}))
	L.append("how the last jobs ended: " + (" | ".join(jobs) if not jobs.is_empty() else "none this session"))
	var ri := func(k: int) -> int: return int(RenderingServer.get_rendering_info(k))
	L.append("graphics: %d objects, %d triangles, %d draw calls in the last frame; video memory %d MB (textures %d MB)   renderer %s / %s" % [
		ri.call(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME), ri.call(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), ri.call(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		ri.call(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576, ri.call(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576,
		RenderingServer.get_video_adapter_name(), RenderingServer.get_video_adapter_vendor()])
	L.append("memory: game %d MB   nodes %d" % [int(OS.get_static_memory_usage() / 1048576), int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))])
	var br = Brain.responder.get_object() if Brain.responder.is_valid() else null
	L.append("aurora brain: %s   answers from the brain %s   last error '%s'" % ["on" if br != null else "rule engine only", str(br.answered) if br != null else "-", str(br.last_error) if br != null else ""])
	if OS.has_feature("web"):
		L.append("browser: " + str(JavaScriptBridge.eval("window.hlDiag ? window.hlDiag.text() : 'no page diagnostics'")))
	L.append("last messages: " + (" | ".join(msgs) if not msgs.is_empty() else "none"))
	L.append("=== END ===")
	return "\n".join(L)

## Is the pilot telling Aurora something is broken? ("report a problem", "I'm stuck", "the screen went black", "can't move" ...)
static var _want_re: RegEx
static func wants(t: String) -> bool:
	if _want_re == null:
		_want_re = RegEx.new()
		_want_re.compile("(?i)\\b(report|bug|glitch|black screen|went (black|dark)|blacked out|what('s| is) (going on|happening|wrong)|problem|issue|broken|not working|i('m| am) stuck|stuck|can('t|not| not) move|won't move|soft ?block|frozen|froze|copy block|block (to|i can) (copy|paste)|diagnos|troubleshoot)")
	return _want_re.search(t) != null

## Show it so it can be copied: in the browser game a page box with a real Copy button; elsewhere the clipboard.
static func show(main: Node) -> String:
	var t := report(main)
	DisplayServer.clipboard_set(t)
	if OS.has_feature("web"): JavaScriptBridge.eval("window.hlShowReport && window.hlShowReport(%s)" % JSON.stringify(t))
	else: print(t)
	return t
