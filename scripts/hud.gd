extends Control
## Freelancer-style mobile HUD: two button blocks in the top corners (v1.9 owner layout, Oct 19).
## Top left:  weapons FIRE · LIGHT MISSILE · HEAVY MISSILE · MINE, and under them speed STOP · ENGINE · THRUST · WARP.
## Top right: defence SHIELD · REPAIR (two spares beside them), and under them TRANSFORM · GROUND · SPECIAL · TRACTOR.
## Top centre: colour bars for SHIELD / HULL / ENERGY (no numbers), then MAP · VIEW · LOG · CALL · TARGET · GO TO.
## Bottom: FLIGHT stick, dashboard (SPEED · radar · WAYPOINT/SCAN), AIM stick. Lasers fire on their own.
## Each finger belongs to whatever it first touched, so dragging a stick never presses a button.

signal pressed(id: String)

const CYAN := Color(0.33, 0.8, 1.0)
const CYAN_HI := Color(0.6, 0.92, 1.0)
const BLUE := Color(0.13, 0.55, 1.0)
const PANEL := Color(0.02, 0.07, 0.14, 0.86)
const EDGE := Color(0.3, 0.72, 1.0, 0.85)
const WHITE := Color(0.94, 0.97, 1.0)
const RED := Color(1.0, 0.28, 0.25)
const GOLD := Color(1.0, 0.84, 0.3)
const GREEN := Color(0.45, 1.0, 0.55)
const YELLOW := Color(1.0, 0.92, 0.3)
const ORANGE := Color(1.0, 0.6, 0.2)

var space: SpaceSystem
var controls: Controls   # Job J: desktop keyboard + mouse (null-safe: touch never needs it)
var font: Font = ThemeDB.fallback_font
var owners := {} # touch index -> "move" | "aim" | button id
var origins := {}
var move_vec := Vector2.ZERO
var aim_vec := Vector2.ZERO
var buttons := {} # id -> Rect2 (touch areas)
var fs_on := false   # v1.9: the browser is in full screen (web only, polled)
var btn := 94.0 # corner button size
var log_rect := Rect2()
var held := {}
var msg := ""
var msg_t := 0.0
var damage_flash := 0.0
var radar_overview := 0.0   # v1.7o: seconds the radar stays zoomed out to show the station, bases and the job
var radar_range: float = Data.RADAR_RANGE   # what the radar shows right now (v1.4m: it zooms out when you are far from everything)
var objective := ""
var comms_open := false
var comms_line := ""
var comms_from := ""
var comms_mode := "" # incoming | talk | roster (= comms console open) | picker
var comms_hostile := false
## Side comms screens: "l" = enemies, "r" = friendlies. Both can be on at once. Each slot: from, line, face, expr,
## voice, female, hostile, mode (incoming | talk), timer, generic, anim (slide-in 0..1). Empty = closed.
var slots := {"l": {}, "r": {}}
var _last := "r"
var console_open := false
signal typed(text: String)
var _typer: LineEdit
## Seconds left on the newest incoming line (kept as one value for older callers).
var comms_timer: float:
	get: return float(slots[_last].get("timer", 0.0)) if not slots[_last].is_empty() else 0.0
	set(v):
		if not slots[_last].is_empty(): slots[_last]["timer"] = v
var comms_face := ""        # portrait set id (assets/portraits/<face>_<expr>.png), "" = no face (waveform)
var comms_expr := "normal"
var comms_voice := 1.0
var comms_voice_id := ""   # v1.4t: whose recorded voice the line on screen looks for
var comms_female := false
var comms_generic := false   # a generic enemy pilot (face "gp/<id>") is on the line
var _faces := {}
var contacts: Array = []
var map_deck := ""   # v12.19: the deck shown on a deck plan ("" = the one you're on)
var planet_map := false   # v1.8y: the planet map is open (on a planet the radar / MAP opens it)
var pick := ""   # v1.8q: who is picked in LOG ("" = nobody, "hail" = your target / control, or a character id): their picture is up on the friendly side with CALL
var history: Array = [] # recent messages and calls for LOG
var roster_t := 1.0 # drop-down animation 0..1
var roster_closing := false
var roster_idle := 0.0
var S := Vector2(1280, 720)
var stick_r := 92.0
var col_w := 140.0
var flash := {}
var t := 0.0

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	GS.changed.connect(queue_redraw)
	# typing box for the comms console (phones get their on-screen keyboard)
	_typer = LineEdit.new()
	_typer.visible = false
	_typer.placeholder_text = "Type a message…"
	_typer.max_length = 120
	_typer.add_theme_font_size_override("font_size", Data.ts(18))
	add_child(_typer)
	_typer.text_submitted.connect(func(txt: String):
		_typer.visible = false
		_typer.release_focus()
		txt = txt.strip_edges()
		_typer.text = ""
		if txt != "":
			_log("YOU: " + txt)
			typed.emit(txt))

## v13.220 (owner: "I need a bigger timer to show what's going on so you can see the suspense of it"): the escape
## countdown, big at the top centre once the generator blows; red and pulsing (with a beep a second) in the last 10 s.
var _esc_clock: Label
var _esc_last := -1
func _esc_clock_ui() -> void:
	if _esc_clock == null:
		_esc_clock = Label.new()
		_esc_clock.name = "EscapeClock"
		_esc_clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT   # v13.234 (owner): top left, yellow, red in the last minute
		_esc_clock.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
		_esc_clock.offset_left = Data.ts(24)
		_esc_clock.offset_right = Data.ts(24) + 400.0
		_esc_clock.offset_top = Data.ts(2)
		_esc_clock.add_theme_font_size_override("font_size", Data.ts(Data.ESCAPE_CLOCK_FONT))
		_esc_clock.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
		_esc_clock.add_theme_constant_override("outline_size", Data.ts(10))
		_esc_clock.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_esc_clock)
	var b: Dictionary = space.board if is_instance_valid(space) and space.boarding else {}
	var left := float(b.get("escape", -1.0))
	var on: bool = str(b.get("phase", "")) == "escape" and left >= 0.0 and left < 1.0e6 and not bool(b.get("breakout", false))
	_esc_clock.visible = on
	if not on:
		_esc_last = -1
		return
	var s := int(ceil(left))
	_esc_clock.text = "%d:%02d" % [s / 60, s % 60]
	var last: bool = left <= Data.ESCAPE_CLOCK_RED
	var k := 0.5 + 0.5 * sin(t * TAU * 2.0) if last else 0.0
	var warn: bool = left <= Data.ESCAPE_CLOCK_WARN
	_esc_clock.add_theme_color_override("font_color", Color(1.0, 0.15 + 0.25 * k, 0.1) if warn else Color(1.0, 0.86, 0.1))
	_esc_clock.scale = Vector2.ONE * (1.0 + 0.12 * k)
	_esc_clock.pivot_offset = Vector2(0.0, _esc_clock.size.y / 2.0)
	if last and s != _esc_last:
		Sfx.play("button", -3.0, 1.6)
	_esc_last = s

func _log(line: String) -> void:
	history.push_front(line)
	if history.size() > 30: history.pop_back()

func flash_message(txt: String) -> void:
	msg = txt
	msg_t = 4.0
	Diag.note(txt)   # v13.663: everything the pilot was told, for the problem report
	_log(txt)

func hurt() -> void:
	damage_flash = 0.6

func pulse(id: String) -> void:
	flash[id] = 0.6

## A voice on the radio. Enemies appear on the LEFT side screen, friendlies on the RIGHT; one of each can be on
## at the same time. Placing a call closes the comms console.
func open_comms(from: String, line: String, mode := "talk", hostile := false, face := "", voice := 1.0, female := false, voice_id := "", video := "") -> void:
	var expr := "angry" if hostile else "normal"
	if line.begins_with("[") and line.find("]") > 0:   # "[smile]Text" picks the face for this line
		expr = line.substr(1, line.find("]") - 1)
		line = line.substr(line.find("]") + 1).strip_edges()
	var side := "l" if hostile else "r"
	var old: Dictionary = slots[side]
	var v := voice if face != "" else (0.8 if hostile else 1.0)
	slots[side] = {"from": from, "line": line, "face": face, "expr": expr, "voice": v, "female": female, "hostile": hostile,
		"mode": mode, "timer": 7.0 if mode == "incoming" else 0.0, "generic": face.begins_with("gp/"),
		"anim": float(old.get("anim", 0.0)) if not old.is_empty() else 0.0, "video": video}
	_last = side
	comms_from = from
	comms_expr = expr
	comms_face = face
	comms_generic = face.begins_with("gp/")
	comms_line = line
	comms_voice = v
	comms_female = female
	comms_hostile = hostile
	if mode == "talk": console_open = false
	if false and side == "l" and console_open:   # (v11.64: the console is on the right now, a caller on the left leaves it alone) v1.8s (owner: no layering): a hostile caller takes the left side; the panel there goes away
		console_open = false
		if _typer: _typer.visible = false
	comms_voice_id = voice_id
	_cm_wait = 0.0   # (they answered: the mic waits for the voice, then opens again)
	if video != "": _play_video(video)   # v1.7r: an acted clip speaks for itself (its own voice and gestures)
	elif video_playing() and side == "l": pass   # (a hostile line shows as text while the guide's clip talks)
	elif Time.get_ticks_msec() / 1000.0 >= Sfx.keep_until or not Sfx.voice_busy(): Sfx.speak(line, v, female, voice_id)   # v1.7n: not over a brief
	_sync()
	_log("%s: %s" % [from, line])

## Is that side's screen busy with a call you placed (don't talk over it)?
func side_busy(hostile: bool) -> bool:
	return slots["l" if hostile else "r"].get("mode", "") == "talk"

## v1.7r: the guide's acted clips play in the comms portrait (same size as the other faces).
var vid: VideoStreamPlayer = null
func _play_video(path: String) -> void:
	var st := load(path) as VideoStream
	if st == null: return
	if vid == null:
		vid = VideoStreamPlayer.new()
		vid.name = "CommsVideo"
		vid.size = Vector2(2, 2)
		vid.modulate = Color(1, 1, 1, 0)   # (decoded here, drawn by _side into the portrait frame)
		vid.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(vid)
	Sfx.stop_voice()
	vid.stream = st
	vid.play()

func video_playing() -> bool:
	return vid != null and vid.is_playing()

func slot(side: String) -> Dictionary:
	return slots[side]

func close_side(side: String) -> void:
	slots[side] = {}
	if slots[_last].is_empty(): _last = "l" if side == "r" else "r"
	_sync()

## Keep the old single-panel view of the state (comms_open / comms_mode) in step with the side screens + console.
func _sync() -> void:
	var any: bool = not slots["l"].is_empty() or not slots["r"].is_empty()
	comms_open = any or console_open
	if console_open: comms_mode = "roster"
	elif not slots[_last].is_empty(): comms_mode = slots[_last]["mode"]
	elif any: comms_mode = (slots["l"] if not slots["l"].is_empty() else slots["r"])["mode"]
	else: comms_mode = ""

func open_picker(list: Array) -> void:
	contacts = list
	comms_open = true
	comms_mode = "picker"
	comms_hostile = false

## v1.8q (owner): a name tapped in LOG: the picture comes up on the friendly side (right) with a CALL button under it.
## info: {name, face, ok (can be called from here), sub (why not)}.
func pick_contact(id: String, info: Dictionary) -> void:
	var old: Dictionary = slots["r"]
	if old.get("mode", "") == "talk": return   # (a call is on that screen: hang up first)
	pick = id
	var face := str(info.get("face", ""))
	slots["r"] = {"from": str(info.get("name", "")), "line": "", "face": face, "expr": "normal", "voice": 1.0, "female": false, "hostile": false,
		"mode": "pick", "timer": 0.0, "generic": face.begins_with("gp/"), "anim": float(old.get("anim", 0.0)) if old.get("mode", "") == "pick" else 0.0, "video": "",
		"ok": bool(info.get("ok", true)), "sub": str(info.get("sub", ""))}
	roster_idle = 0.0
	_sync()

## LOG = the comms console: drops down under the centre buttons with your contacts (call anyone who is in THIS
## star system, like a codec but with names instead of frequencies), the chat log, and a box to type in.
## Tap LOG again (or wait) and it rolls back up.
var console_view := "list"   # v1.8s: what the left panel shows: "list" (LOG: who to call) or "chat" (the text screen of a call)

## The text screen: comes up on the left when you press CALL or tap a caller's screen. CLOSE (or LOG) puts it away.
func open_chat() -> void:
	if not console_open or roster_closing: roster_t = 0.0
	console_view = "chat"
	console_open = true
	roster_closing = false
	roster_idle = 0.0
	_sync()

func open_log() -> void:
	console_view = "list"
	console_open = true
	roster_t = 0.0
	roster_closing = false
	roster_idle = 0.0
	_sync()

## v1.4n: the console is two panels at the screen edges, so the middle (your ship, the view) stays clear.
## Contacts sit flush against the RIGHT edge, the message log against the LEFT edge. Both slide in from their side.
func _panel_w() -> float:
	return clampf(S.x * Data.COMMS_PANEL_FRAC, Data.COMMS_PANEL_W[0], Data.COMMS_PANEL_W[1])

func _panel_span() -> Vector2:   # top and bottom of both panels: under the corner buttons, above the sticks
	var top := 8.0 + btn * 2.0 + 8.0 + 14.0
	var bottom := _home("move").y - stick_r - 10.0
	return Vector2(top, maxf(top + 150.0, bottom))

func contacts_rect() -> Rect2:   # v1.8r (owner): the call list is on the LEFT; the picked face comes up on the right
	var w := _panel_w()
	var sp := _panel_span()
	var e := ease(roster_t, 0.35)
	return Rect2(S.x - w * e, sp.x, w, sp.y - sp.x)   # v11.64 (owner: "COMMS should only switch the RIGHT screen"): the right edge

func msglog_rect() -> Rect2:   # v1.8s: the text screen takes the call list's place (one panel, on the left)
	return contacts_rect()

## v1.8r (owner): who is on the call list: people you have met who are still on speaking terms with you (not enraged,
## and their faction, if they have one, yellow or better). Lose their good will and they drop off the list.
func call_list() -> Array:   # v5.0 (owner): Aurora rides with you, so she is always first on the list
	return ["assistant"] + GS.met.filter(func(id): return id != "assistant").filter(func(id): return Data.CHARACTERS.has(id) and GS.mood.get(id, "neutral") != "enraged" and not (Data.CHARACTERS[id].has("faction") and Factions.hostile(str(Data.CHARACTERS[id]["faction"]))))

var contact_scroll := 0   # the first person shown (UP / DOWN in the list's header)
func contact_at(k: int) -> String:
	var cl := call_list()
	return str(cl[k + contact_scroll]) if k >= 0 and k + contact_scroll < cl.size() else ""

func scroll_contacts(d: int) -> void:
	contact_scroll = clampi(contact_scroll + d * CONTACT_COLS, 0, maxi(0, call_list().size() - (contact_rows() - 1)))
	roster_idle = 0.0

## How many contact rows fit (up to 5).
func contact_rows() -> int:
	return maxi(1, int((contacts_rect().size.y - 32.0 - CONTACT_TOP) / (contact_tile_w() + 6.0))) * CONTACT_COLS + 1
## v13.664: the list as pictures, three across, under the TARGET / CONTROL row
const CONTACT_COLS := 3
const CONTACT_TOP := 40.0
func contact_tile_w() -> float: return (_panel_w() - 6.0 - 6.0 * CONTACT_COLS) / CONTACT_COLS
func contact_tile(k: int) -> Rect2:
	var rr := contacts_rect()
	var w := contact_tile_w()
	return Rect2(rr.position.x + 6.0 + (k % CONTACT_COLS) * (w + 6.0), rr.position.y + 32.0 + CONTACT_TOP + (k / CONTACT_COLS) * (w + 6.0), w, w)

## Kept for older callers: the area the console covers = the contacts panel.
func roster_rect() -> Rect2:
	return contacts_rect()

## Can you call this contact from here? Only people in the same star system answer.
static func in_range(id: String) -> bool:
	return Data.CHARACTERS[id].get("system", GS.system_id) == GS.system_id

func close_roster() -> void:
	roster_closing = true

func _face_tex(face: String, expr: String) -> Texture2D:
	var k := face + "_" + expr
	if face.begins_with("gp/"):   # generic enemy pilot: enemies pack, normal / damaged only; not cached until it exists
		var gp := "res://assets/enemy_pilots/%s_%s.jpg" % [face.substr(3), "damaged" if expr == "damaged" else "normal"]
		if expr != "damaged" and not ResourceLoader.exists(gp): gp = "res://assets/enemy_pilots/%s_clean.jpg" % face.substr(3)   # roster characters: clean / damaged
		if _faces.get(k) == null: _faces[k] = load(gp) if ResourceLoader.exists(gp) else null
		return _faces[k]
	if not _faces.has(k):
		var path := "res://assets/portraits/%s.png" % k
		_faces[k] = load(path) if ResourceLoader.exists(path) else null
		if _faces[k] == null and expr != "normal": _faces[k] = _face_tex(face, "normal")
	return _faces[k]

func close_comms() -> void:
	if not slots["l"].is_empty() or not slots["r"].is_empty(): Sfx.hang_up()
	slots = {"l": {}, "r": {}}
	console_open = false
	if _typer: _typer.visible = false
	_sync()

## Where a side screen sits: under the corner buttons, clear of the sticks.
# ---------------------------------------------------------------- v6.7 (owner, from Freelancer): contact list + ship panel
## LEFT, where the enemy calls come in: the contact list. Tap a row = target it (its red arrow then points the way).
## RIGHT, where your calls come in: hull, shield, repairs, and every gun on the ship to switch on or off.
## Each folds to a small tab. A call on that side covers it while it lasts.
var dock_l := true      # v10.6 (owner): the left tools (button block + CONTACTS) are out; the round tab on the radar folds them
var dock_r := true      # the right tools (button block + SHIP)
var dock_down := false  # the tab under the radar pushed everything down: only the target, the crosshair and the sticks
var cl_open := false   # v8.0 (owner): the windows start folded on top of the buttons; tap to open them out to the sides
var sp_open := false
const FL_ROWS := 6
const FL_TAB_H := 30.0   # v7.3: the WEAPONS / COMMS / VIEW row under the right window's title
const FL_TGT_H := 30.0   # v7.6: just the NEXT · GO TO · SCAN row (the target itself is the red card above)   # v6.9: the target block on top of the contact list (name, distance, shield + hull, SCAN, NEXT)
func fl_rect(side: String) -> Rect2:
	var sr := side_rect(side)
	var open: bool = cl_open if side == "l" else sp_open
	if not open:   # v8.0 (owner): folded, the title sits right on top of its button block, clear of the sides
		var blk: Rect2 = dash_geo()["blk_l" if side == "l" else "blk_r"]
		var hh := 26.0 + FL_TAB_H
		return Rect2(blk.position.x, blk.position.y - 8.0 - hh, blk.size.x, hh)
	var w := clampf(S.x * 0.2, 190.0, 250.0)
	var r := Rect2(sr.position.x if side == "l" else sr.end.x - w, sr.position.y, w, sr.size.y)
	return r

const FL_TABS := ["weapons", "hold", "log", "goto"]   # v13.295 (owner): + HOLD (the cargo window)
func fl_tab_rect(i: int) -> Rect2:
	var r := fl_rect("r")
	var bw := (r.size.x - 8.0 - 4.0 * (FL_TABS.size() - 1)) / FL_TABS.size()
	return Rect2(r.position + Vector2(4.0 + i * (bw + 4.0), 28.0), Vector2(bw, 26.0))

func fl_shown(side: String) -> bool:
	return space != null and space.controls and slots[side].is_empty() and not (console_open and side == "r") and not (planet_map and not _fl_beside_map()) and not dock_down and (dock_l if side == "l" else dock_r)

## v12.43 (owner: "I want TARGET and COMMS on the side when I have those out and push MAP"): the side windows stay
## open beside the planet map when there's room for them.
func _fl_beside_map() -> bool:
	var mr := planet_map_rect()
	return fl_rect("l").end.x <= mr.position.x + 4.0 and fl_rect("r").position.x >= mr.end.x - 4.0

## The contacts on the list: ships nearest first (hostiles, then others), then the places.
func fl_contacts() -> Array:
	var out: Array = []
	var p: Vector3 = space.player.global_position
	var ships: Array = space.enemies.duplicate()
	ships.sort_custom(func(a, b): return a["node"].global_position.distance_to(p) < b["node"].global_position.distance_to(p))
	for e in ships:
		if not space.board_known(e): continue   # v12.46: inside, only the ones in your room (or on to you)
		var hostile: bool = e["node"].get_meta("kind", "enemy") == "enemy" and Factions.hostile(str(e["def"].get("faction", "Enemy")))
		out.append({"node": e["node"], "name": str(e["node"].name), "kind": "ship", "col": RED if hostile else GOLD})
	for tr in space.traffic:
		if is_instance_valid(tr["node"]): out.append({"node": tr["node"], "name": str(tr["node"].name), "kind": "ship", "col": GREEN})
	for n in [space.station, space.planet] + space.gates:
		if is_instance_valid(n) and n.get_meta("kind", "") != "none" and n.visible: out.append({"node": n, "name": str(n.name), "kind": str(n.get_meta("kind", "")), "col": CYAN})
	return out

var cl_scroll := 0
var gun_scroll := 0
var _list_drag := {}   # v7.7 (owner): touch index -> {y, s0, side, moved}: a drag on a list scrolls it, a tap picks the row
const CL_ROW_H := 24.0
const GUN_ROW_H := 22.0
func cl_rows_fit() -> int:
	return maxi(2, int((fl_rect("l").size.y - (30.0 + FL_TGT_H + 4.0) - 6.0) / CL_ROW_H))
func gun_rows_fit() -> int:
	return maxi(1, int((fl_rect("r").size.y - (82.0 + FL_TAB_H) - 6.0) / GUN_ROW_H))
func list_max_scroll(side: String) -> int:
	return maxi(0, (fl_contacts().size() - cl_rows_fit()) if side == "l" else (gun_rows().size() - gun_rows_fit()))
func _fl_buttons() -> void:
	if space == null: return
	for side in ["l", "r"]:
		if not fl_shown(side): continue
		var r := fl_rect(side)
		buttons["fl_tab_" + side] = Rect2(r.position, Vector2(r.size.x, 26))
		if side == "r":
			for i in FL_TABS.size(): buttons[FL_TABS[i]] = fl_tab_rect(i)
		else:   # v8.3 (owner): TARGET (the one in front of you) · NEXT · GO TO (· SCAN), there even when folded
			var ids := ["tgt_front", "target", "scan"]   # v11.60 (owner): TARGET · NEXT · SCAN, always (no long red bar)
			var bw2: float = (r.size.x - 8.0 - 4.0 * (ids.size() - 1)) / ids.size()
			for i in ids.size(): buttons[ids[i]] = Rect2(r.position + Vector2(4.0 + i * (bw2 + 4.0), 28.0), Vector2(bw2, 26.0))
		if not (cl_open if side == "l" else sp_open): continue
		if side == "l":
			var list := fl_contacts()
			var y1: float = 30 + FL_TGT_H + 4
			cl_scroll = clampi(cl_scroll, 0, list_max_scroll("l"))
			for i in mini(cl_rows_fit(), list.size() - cl_scroll):
				buttons["cl_%d" % (cl_scroll + i)] = Rect2(r.position + Vector2(4, y1 + i * CL_ROW_H), Vector2(r.size.x - 14, 22))
		else:
			var gs := gun_rows()
			gun_scroll = clampi(gun_scroll, 0, list_max_scroll("r"))
			for i in mini(gun_rows_fit(), gs.size() - gun_scroll):
				buttons["gun_%s" % str(gs[gun_scroll + i][0])] = Rect2(r.position + Vector2(4, 82 + FL_TAB_H + i * GUN_ROW_H), Vector2(r.size.x - 14, 20))

## [slot key, name] for every gun on the ship (front guns, then the wing mounts).
func gun_rows() -> Array:
	var out: Array = []
	for k in GS.core_slots():
		var gid: String = GS.core_item(k)
		if Data.WEAPONS.has(gid): out.append(["core%d" % k, str(Data.WEAPONS[gid]["name"])])
	var items: Array = GS.mount_items()
	for g in items.size():
		if Data.WEAPONS.has(str(items[g])): out.append([str(g), str(Data.WEAPONS[str(items[g])]["name"])])
	return out

func fl_tap(id: String) -> bool:
	if id == "dock_l": dock_l = not dock_l   # v10.6 (owner): the round tabs on the radar fold each side away
	elif id == "dock_r": dock_r = not dock_r
	elif id == "dock_down": dock_down = true   # the tab under the radar pushes the whole console down
	elif id == "dock_up": dock_down = false
	elif id == "fl_tab_l": cl_open = not cl_open
	elif id == "fl_tab_r": sp_open = not sp_open
	elif id == "cl_more": cl_scroll = (cl_scroll + FL_ROWS) if cl_scroll + FL_ROWS < fl_contacts().size() else 0
	elif id.begins_with("cl_"):
		var list := fl_contacts()
		var i := int(id.substr(3))
		if i < list.size() and is_instance_valid(list[i]["node"]): space.pick_target(list[i]["node"])
	elif id.begins_with("gun_"):
		var k := id.substr(4)
		if GS.gun_off.has(k): GS.gun_off.erase(k)
		else: GS.gun_off[k] = true
	else: return false
	return true

## v6.9: the target (or the job) on top of the contact list, with its shield and hull, and SCAN / NEXT under it.
func _fl_target(r: Rect2) -> void:   # v7.6: the row of NEXT · GO TO · SCAN (the target is the red card above)
	for id in ["tgt_front", "target", "goto_l", "scan"]:
		if not buttons.has(id): continue
		var br: Rect2 = buttons[id]
		var on: bool = id == "goto_l" and space.autopilot != null
		var bc: Color = {"tgt_front": RED, "target": GOLD, "goto_l": GREEN, "scan": CYAN}[id]   # v7.7 (owner): NEXT yellow, GO TO green
		_box(br, Color(bc, 0.35 if on else 0.16), Color(bc, 0.85), 6, 1)
		_text(Vector2(br.position.x, br.position.y + 17), {"tgt_front": "TARGET", "target": "NEXT ▸", "scan": "SCAN", "goto_l": "GO TO"}[id], 12, WHITE, HORIZONTAL_ALIGNMENT_CENTER, br.size.x)

## v7.6 (owner's mockup): the enemy card over the contact list: only while there are hostiles. Your target if it is
## hostile, else the nearest hostile that is after you.
func card_enemy() -> Dictionary:
	if space == null: return {}
	var p: Vector3 = space.player.global_position
	var best := {}
	var bd := INF
	for e in space.enemies:
		var n: Node3D = e["node"]
		if not is_instance_valid(n) or n.get_meta("kind", "enemy") != "enemy": continue
		if n == space.target: return e
		if not e.get("aggro", false): continue
		var d := n.global_position.distance_to(p)
		if d < bd:
			bd = d
			best = e
	return best

func _card(r: Rect2, col: Color, title: String, k_sh: float, k_hp: float) -> void:
	var c := 14.0
	var pts := PackedVector2Array([r.position + Vector2(c, 0), Vector2(r.end.x - c, r.position.y), Vector2(r.end.x, r.position.y + c),
		Vector2(r.end.x, r.end.y - c), Vector2(r.end.x - c, r.end.y), Vector2(r.position.x + c, r.end.y), Vector2(r.position.x, r.end.y - c), Vector2(r.position.x, r.position.y + c)])
	draw_colored_polygon(pts, Color(col.darkened(0.75), 0.88))
	draw_polyline(pts + PackedVector2Array([pts[0]]), Color(col, 0.95), 2.5, true)
	var ic := r.position + Vector2(36, r.size.y * 0.5)
	_jet_icon(ic, 20.0, col.lightened(0.2))
	_text(r.position + Vector2(68, 22), title, 15, WHITE, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 76)
	var br := Rect2(r.position + Vector2(68, 30), Vector2(r.size.x - 82, 9))
	if k_sh >= 0.0: _seg_bar(Rect2(br.position, Vector2(br.size.x, 5)), k_sh, Color(0.45, 0.75, 1.0), 12)
	_seg_bar(Rect2(br.position + Vector2(0, 10), Vector2(br.size.x, 8)), k_hp, col if col != CYAN else Color(0.3, 0.75, 1.0), 12, k_hp < 0.25 and fmod(t, 0.6) < 0.3)

func _jet_icon(c: Vector2, s2: float, col: Color) -> void:   # v7.7 (owner): a delta fighter, no tail
	draw_colored_polygon(PackedVector2Array([c + Vector2(0, -s2), c + Vector2(s2 * 0.2, -s2 * 0.25), c + Vector2(s2, s2 * 0.42), c + Vector2(s2, s2 * 0.6),
		c + Vector2(s2 * 0.24, s2 * 0.45), c + Vector2(s2 * 0.16, s2 * 0.62), c + Vector2(-s2 * 0.16, s2 * 0.62), c + Vector2(-s2 * 0.24, s2 * 0.45),
		c + Vector2(-s2, s2 * 0.6), c + Vector2(-s2, s2 * 0.42), c + Vector2(-s2 * 0.2, -s2 * 0.25)]), col)

func _card_target(r: Rect2) -> void:
	var e := card_enemy()
	if e.is_empty(): return
	var n: Node3D = e["node"]
	var hp: float = clampf(float(e["hp"]) / maxf(float(e.get("max", e["hp"])), 1.0), 0.0, 1.0)
	var shm: float = float(e.get("sh_max", 0.0))
	_card(Rect2(r.position.x, r.position.y - 64.0, r.size.x, 58.0), RED, "%s  %s" % [str(n.name).to_upper(), _dist(space.distance_to(n))], clampf(float(e.get("sh", 0.0)) / shm, 0.0, 1.0) if shm > 0.0 else -1.0, hp)

func _card_ship(r: Rect2) -> void:
	_card(Rect2(r.position.x, r.position.y - 64.0, r.size.x, 58.0), CYAN, "YOUR SHIP", clampf(GS.shield / maxf(GS.max_shield(), 1.0), 0.0, 1.0), clampf(GS.hull / maxf(GS.max_hull(), 1.0), 0.0, 1.0))

func _fl_panels() -> void:
	for side in ["l", "r"]:
		if not fl_shown(side): continue
		var r := fl_rect(side)
		var open: bool = cl_open if side == "l" else sp_open
		_box(r, Color(PANEL, 0.72), Color(EDGE, 0.8), 8, 2)
		_text(r.position + Vector2(8, 18), ("CONTACTS" if side == "l" else "SHIP") + ("  ▾" if open else "  ▸"), 13, CYAN_HI)
		pass   # (v7.8 owner: no YOUR SHIP card: the rings round the radar already show it)
		if side == "l": _fl_target(Rect2())   # v8.3: TARGET · NEXT · GO TO, folded or open
		if side == "r":   # v7.3: WEAPONS · COMMS · VIEW
			var hold_full: bool = GS.hold_free() <= 0
			var lit := [weapons_shown(), hold_full, console_open or comms_open, space.autopilot != null]
			var names := ["WEAPONS", "HOLD %s" % GS.hold_text().replace(" ", ""), "COMMS", "AUTO ON" if space.autopilot != null else "GO TO"]
			var cols := [Color(0.25, 0.6, 1.0), RED if hold_full else GOLD, Color(0.7, 0.45, 1.0), GREEN]   # v7.7 (owner): WEAPONS blue, COMMS purple; GO TO green; v13.295: HOLD gold (red when full)
			for i in names.size():
				var tr: Rect2 = fl_tab_rect(i)
				_box(tr, Color(cols[i], 0.3 if lit[i] else 0.12), Color(cols[i], 0.85), 6, 1)
				_text(Vector2(tr.position.x, tr.position.y + 18), names[i], 12, WHITE, HORIZONTAL_ALIGNMENT_CENTER, tr.size.x)
		if not open: continue
		if side == "l":
			var list := fl_contacts()
			var tg: Node3D = space.target
			_card_target(r)
			_scrollbar(r, 30.0 + FL_TGT_H + 4.0, cl_scroll, cl_rows_fit(), list.size())
			for i in mini(cl_rows_fit(), list.size() - cl_scroll):
				var c: Dictionary = list[cl_scroll + i]
				var y: float = r.position.y + 30 + FL_TGT_H + 4 + i * 24
				var sel: bool = c["node"] == tg
				if sel: draw_rect(Rect2(r.position.x + 4, y, r.size.x - 8, 22), Color(c["col"], 0.22))
				_type_icon(Vector2(r.position.x + 13, y + 11), contact_type(c["node"]), c["col"], 6.0)   # v11.89: what it is
				_text(Vector2(r.position.x + 22, y + 16), _dist(space.player.global_position.distance_to(c["node"].global_position)), 12, Color(c["col"], 0.9), HORIZONTAL_ALIGNMENT_LEFT, 56)
				_text(Vector2(r.position.x + 80, y + 16), c["name"], 12, WHITE if sel else Color(WHITE, 0.85), HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 86)
			pass
		else:
			var x: float = r.position.x + 8
			var bw: float = r.size.x - 16
			var y0: float = r.position.y + 30 + FL_TAB_H
			_text(Vector2(x, y0 + 10), "HULL %d%%" % int(100.0 * GS.hull / maxf(GS.max_hull(), 1.0)), 12, GREEN, HORIZONTAL_ALIGNMENT_LEFT, bw * 0.5)
			_text(Vector2(x + bw * 0.5, y0 + 10), "SHIELD %d%%" % int(100.0 * GS.shield / maxf(GS.max_shield(), 1.0)), 12, Color(0.45, 0.75, 1.0), HORIZONTAL_ALIGNMENT_LEFT, bw * 0.5)
			_text(Vector2(x, y0 + 30), "REPAIR KITS %d   SHIELD CELLS %d" % [GS.repairs, GS.shield_charges], 11, Color(WHITE, 0.85), HORIZONTAL_ALIGNMENT_LEFT, bw)
			var gs := gun_rows()
			_scrollbar(r, 82.0 + FL_TAB_H, gun_scroll, gun_rows_fit(), gs.size())
			bw -= 6.0
			for i2 in mini(gun_rows_fit(), gs.size() - gun_scroll):
				var i := gun_scroll + i2
				var on: bool = not GS.gun_off.has(str(gs[i][0]))
				var y: float = r.position.y + 82 + FL_TAB_H + i2 * GUN_ROW_H
				draw_rect(Rect2(x - 4, y, bw + 8, 20), Color(GREEN if on else RED, 0.14))
				_text(Vector2(x, y + 15), "%d  %s" % [i + 1, gs[i][1]], 12, GREEN if on else Color(RED, 0.8), HORIZONTAL_ALIGNMENT_LEFT, bw - 34)
				_text(Vector2(x + bw - 34, y + 15), "ON" if on else "OFF", 11, GREEN if on else RED, HORIZONTAL_ALIGNMENT_RIGHT, 34)

## v7.7 (owner): a thin scroll bar down a window's right edge when its list is longer than the window.
func _scrollbar(r: Rect2, top: float, at: int, fit: int, total: int) -> void:
	if total <= fit: return
	var tr := Rect2(r.end.x - 7.0, r.position.y + top, 3.0, r.size.y - top - 6.0)
	draw_rect(tr, Color(CYAN, 0.18))
	var h := maxf(14.0, tr.size.y * fit / float(total))
	var y := tr.position.y + (tr.size.y - h) * (at / float(maxi(1, total - fit)))
	draw_rect(Rect2(tr.position.x - 1.0, y, 5.0, h), Color(CYAN_HI, 0.9))

## v13.666 (owner: Aurora "kind of blocked other people from coming out to talk on the comms ... her box just needs to come down a
## little bit ... she should be in the same place as the comms ... the comms should pop up on top of her, because comms come and
## go"): for the page her window is on: where it stands (shares of the screen: right edge, bottom edge, just over the COMMS
## button) and whether a call is on the right (it covers her) or on either side (her mic waits).
func aurora_spot() -> Dictionary:
	if S.x < 1.0 or S.y < 1.0: return {}
	var r := side_rect("r")
	var here: bool = is_visible_in_tree()
	var right: bool = here and not slots["r"].is_empty()
	return {"r": snappedf(r.end.x / S.x, 0.0001), "l": snappedf(r.position.x / S.x, 0.0001), "t": snappedf(r.position.y / S.y, 0.0001), "b": snappedf((comms_rect().position.y - 6.0) / S.y, 0.0001), "on": right, "talk": right or (here and not slots["l"].is_empty())}

func side_rect(side: String) -> Rect2:
	var w := clampf(S.x * 0.14, 150.0, 190.0)
	var top := 8.0 + 70.0   # v7.6: room for the target card above (v7.8: the small buttons moved down to the console)
	var bottom := _home("move").y - stick_r - 12.0
	var h := minf(w + 90.0, bottom - top)
	top = bottom - h   # v7.5 (owner): the two windows sit right above the sticks
	var inset := 8.0 + ((_panel_w() + 6.0) * ease(roster_t, 0.35) if console_open and side == "r" else 0.0)   # v1.4n: a caller floats in NEXT to the console panel (v1.8s: the panel is on the left only)
	return Rect2(inset if side == "l" else S.x - inset - w, top, w, h)

# ---------------------------------------------------------------- layout
func _home(which: String) -> Vector2:
	var x := 36 + stick_r if which == "move" else S.x - 36 - stick_r
	return Vector2(x, S.y - stick_r - 28)

## The radar screen (chase: centre dash panel; cockpit: the art's centre screen). It is a button: tap = radar map.
# ---------------------------------------------------------------- v13.144 (owner): the door keypad and the guard radar
## The keypad (step on a card door's floor pad): 4 digits, OK / CLEAR / CLOSE. ACCESS GRANTED opens the door.
var keypad_panel: PanelContainer
var keypad_code := ""
func _keypad_ui() -> void:
	var want: bool = space != null and not space.keypad.is_empty()
	if not want:
		if is_instance_valid(keypad_panel): keypad_panel.queue_free()
		keypad_panel = null
		return
	if is_instance_valid(keypad_panel): return
	keypad_code = ""
	keypad_panel = PanelContainer.new()
	keypad_panel.name = "Keypad"
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.02, 0.06, 0.1, 0.94)
	sb.border_color = ShipInterior.KEY_COL[int(space.keypad["level"])]
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(12)
	keypad_panel.add_theme_stylebox_override("panel", sb)
	var v := VBoxContainer.new()
	keypad_panel.add_child(v)
	var title := Label.new()
	title.text = "%s DOOR · PUNCH IN THE PASSWORD" % ShipInterior.KEY_NAME[int(space.keypad["level"])]
	title.add_theme_font_size_override("font_size", 16)
	v.add_child(title)
	var disp := Label.new()
	disp.name = "Display"
	disp.text = "_ _ _ _"
	disp.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	disp.add_theme_font_size_override("font_size", 34)
	v.add_child(disp)
	var g := GridContainer.new()
	g.columns = 3
	v.add_child(g)
	for k in ["1", "2", "3", "4", "5", "6", "7", "8", "9", "CLR", "0", "OK"]:
		var b := Button.new()
		b.name = "Key_" + k
		b.text = k
		b.custom_minimum_size = Vector2(76, 54)
		b.add_theme_font_size_override("font_size", 22)
		b.pressed.connect(keypad_press.bind(k))
		g.add_child(b)
	var cb := Button.new()
	cb.name = "KeypadClose"
	cb.text = "CLOSE"
	cb.custom_minimum_size = Vector2(0, 44)
	cb.pressed.connect(func(): space.keypad_close())
	v.add_child(cb)
	add_child(keypad_panel)
	keypad_panel.position = Vector2(S.x * 0.5 - 130.0, S.y * 0.5 - 220.0)

func keypad_press(k: String) -> void:
	if space == null or space.keypad.is_empty(): return
	Sfx.play("button", -10.0)
	if k == "CLR": keypad_code = ""
	elif k == "OK":
		var ok: bool = space.keypad_enter(keypad_code)
		keypad_code = ""
		if not ok and is_instance_valid(keypad_panel):   # v13.169: say so, and let him try again
			var dw := keypad_panel.find_child("Display", true, false) as Label
			if dw: dw.text = "WRONG PASSWORD"
		return
	elif keypad_code.length() < 4: keypad_code += k
	if is_instance_valid(keypad_panel):
		var disp := keypad_panel.find_child("Display", true, false) as Label
		var shown := ""
		for i in 4: shown += ("*" if i < keypad_code.length() else "_") + (" " if i < 3 else "")
		if disp: disp.text = shown

## The Metal Gear radar, top left (aboard a friendly ship): you in the middle facing up, the guards as dots with their
## view cones, the frame in the state's colour: NEUTRAL green, CAUTION yellow, ALERT red.
func stealth_radar_rect() -> Rect2:
	return Rect2(12, 92, 98, 98)   # (above the target card)
func _stealth_radar() -> void:
	if space == null or space.stealth == "" or not space.boarding or not is_instance_valid(space.player): return
	var rc := stealth_radar_rect()
	var col: Color = {"neutral": GREEN, "caution": GOLD, "alert": RED}.get(space.stealth, GREEN)
	draw_rect(rc, Color(0.0, 0.05, 0.03, 0.78))
	draw_rect(rc, col, false, 2.0)
	var c := rc.get_center()
	var k := rc.size.x * 0.5 / Data.STEALTH_RADAR_RANGE
	var fw: Vector3 = -space.player.global_basis.z
	var yaw := atan2(fw.x, fw.z)   # (the radar turns with you: forward is up)
	var to_r := func(w: Vector3) -> Vector2:
		var d: Vector3 = w - space.player.global_position
		var l := Vector2(d.x, d.z).rotated(yaw)   # (forward -> +y)
		return c + Vector2(-l.x, -l.y) * k
	for e in space.enemies:
		if not e.get("soldier", false) or not is_instance_valid(e.get("node")): continue
		var n: Node3D = e["node"]
		var p: Vector2 = to_r.call(n.global_position)
		if not rc.grow(-3).has_point(p): continue
		var f: Vector3 = -n.global_basis.z
		var fp: Vector2 = to_r.call(n.global_position + f * 10.0) - p
		var fa := fp.angle()
		var rr := Data.GUARD_SEE * k
		var cone := PackedVector2Array([p])
		for i in 7: cone.append(p + Vector2.from_angle(fa - 0.6 + 1.2 * float(i) / 6.0) * rr)
		draw_colored_polygon(cone, Color(col, 0.18))
		draw_circle(p, 4.0, Color(1.0, 0.3, 0.25) if e.get("aggro", false) else Color(1, 1, 1))
	draw_colored_polygon(PackedVector2Array([c + Vector2(0, -8), c + Vector2(6, 6), c + Vector2(-6, 6)]), Color(0.6, 1.0, 0.7))
	_text(Vector2(rc.end.x + 8, rc.position.y + 18), space.stealth.to_upper() + ("  %d" % int(ceil(space.stealth_t)) if space.stealth == "caution" else ""), 15, col)

func radar_rect() -> Rect2:
	var g := dash_geo()   # v7.1: the radar globe on the dash
	var rad: float = g["rad"]
	return Rect2((g["rc"] as Vector2) - Vector2(rad, rad), Vector2(rad, rad) * 2.0)

## Where a stick can be grabbed: the bottom corners only (not the radar / middle of the dash).
func stick_zone(which: String) -> Rect2:
	var top := btn * 2.0 + 30.0
	var w := clampf(S.x * 0.36, 260.0, 520.0)
	return Rect2(0.0, top, w, S.y - top) if which == "move" else Rect2(S.x - w, top, w, S.y - top)

func _console() -> Rect2:
	var l := _home("move").x + stick_r + 14
	var r := _home("aim").x - stick_r - 14
	return Rect2(l, S.y - 150, r - l, 140)

func _comms_rect() -> Rect2:
	# over the dashboard, between the two sticks
	var l := _home("move").x + stick_r + 10
	var r := _home("aim").x - stick_r - 10
	var w := minf(720.0, r - l)
	return Rect2(S.x * 0.5 - w * 0.5, S.y - 272, w, 262)

## Width of one corner block (three buttons).
func _block_w() -> float:
	return btn * 4 + 24   # v1.8q: four buttons wide

func _layout() -> void:
	S = get_viewport_rect().size
	stick_r = clampf(S.y * 0.105, 62.0, 84.0)   # v7.6 (owner's console mockup)
	btn = clampf(S.y * 0.118, 74.0, 96.0)
	btn = maxf(56.0, minf(btn, (S.x - 5 * 66.0 - 24.0 - 92.0) / 8.0))   # v1.8q: two blocks of four must leave room for the centre strip
	col_w = 24.0
	buttons.clear()
	# v7.6 (owner's console mockup): everything you fly with sits on one console at the bottom, between the sticks:
	#   left wing:  SHIELD bar (+ shield boost), HULL bar in three (+ repair), then MISSILE 1 · FIRE · ENGINE KILL · THRUST
	#   centre:     SPEED (tap = cockpit / chase view) over the RADAR (tap = map)
	#   right wing: POWER bar (+ MECH transform), SUPER bar (+ the super / barrel roll), then STOP · WARP · MINE · MISSILE 2
	# TRACTOR and GROUND pop up top-left when you open WEAPONS (or fight); FULL SCREEN sits top-right on the web.
	var dg := dash_geo()
	for id in ["fire", "kill", "thrust", "stop", "warp", "shield", "repair", "form", "special"]: buttons[id] = dg[id]
	for k in GS.slots.size():
		var it: String = GS.slots[k]
		var key: String = ["missile1", "missile2", "mine"][k] if k < 3 else ""   # v11.29 (owner): a slot keeps its spot whatever is fitted (the NUKE takes MISSILE 2's)
		if key != "": buttons["slot_%d" % k] = dg[key]
	# v7.8 (owner): TRACTOR and FULL SCREEN sit down with the other buttons: on top of each block, by the radar
	for id in ["tractor", "ground", "cloak", "cutter", "sidestep", "spare_l", "flash"]: buttons[id] = dg[id]   # v13.74 (owner): NEXT and TARGET off the console; CUTTER top left
	# (v11.1 (owner): FULL SCREEN left the SPEED readout: one button in the top-left corner on every screen, FsButton)
	if not weapons_shown():
		for id in COMBAT_IDS: buttons.erase(id)
	if space and space.build_mode: buttons["fire"] = dg["fire"]   # v12.25: PLACE is always there in BUILD
	if space and space.mech_fpv():   # v1.7z: looking out of the mech, KILL (no use to a mech) becomes the rifle's ZOOM
		buttons["zoom"] = buttons["kill"]
		buttons.erase("kill")
	var hm := _home("move")   # v7.4: GO TO is in the left window; this is only while that window is away
	# v7.3 (owner): WEAPONS, COMMS and VIEW sit in the right window (_fl_buttons); when that window is away (a call,
	# the comms console, the planet map) COMMS and VIEW stay reachable above the aim stick
	buttons["log"] = comms_rect()
	buttons["view"] = dg["view"]   # v8.3 (owner): COCKPIT is a console button
	log_rect = buttons["log"]
	if space and space.controls and not console_open: buttons["radar"] = radar_rect()
	if not scan.is_empty():
		if bool(scan.get("board", false)): buttons["req_board"] = req_board_rect()   # v13.143
		if bool(scan.get("formation", false)): buttons["formation"] = formation_rect()   # v13.164
		buttons["scan_view"] = scan_view_rect()   # v11.28 (before the card, so it wins the tap)
		buttons["scan_close"] = scan_rect()
	if space and space.controls:
		# v11.1 (owner: "a huge long button at the very top; it should just be DOCK, and if you don't want to you fly
		# by"): one small button just above the right-hand block, under your right thumb. It goes when you pass.
		var db := Rect2(dg["blk_r"].position.x, dg["blk_r"].position.y - 62.0, 132.0, 54.0)
		if dock_r and not dock_down and slots["r"].is_empty() and not console_open and not planet_map:   # v11.2 (owner: "move DOCK up a little, it's blocking words"): over the SHIP window, not on it
			db.position.y = dg["blk_r"].position.y - 8.0 - (26.0 + FL_TAB_H) - 60.0
		if dock_down:   # v11.2 (owner): everything pushed down: DOCK / LEAVE LANE sit bottom centre, over the tabs
			db = Rect2(S.x * 0.5 - 70.0, S.y - TAB_B_H - 2.0 - 64.0 - FS_LIFT, 140.0, 54.0)   # (v11.53: over the FULL SCREEN button)
		var pr: String = space.prompt()   # v1.4u: one prompt, the nearest thing wins
		# v11.13 (owner): GO TO is as big as DOCK, on the other side of the radar: the most important button (the
		# next objective, autopilot and warp all the way). Pushed down: it sits in the middle, sharing with DOCK.
		var gb := Rect2(dg["blk_l"].end.x - 132.0, dg["blk_l"].position.y - 62.0, 132.0, 54.0)
		if dock_l and not dock_down and slots["l"].is_empty() and not planet_map:   # (v11.64: COMMS leaves the left side alone)
			gb.position.y = minf(gb.position.y, fl_rect("l").position.y - 60.0) if fl_rect("l").intersects(gb) else gb.position.y
		if dock_down:
			gb = Rect2(S.x * 0.5 - 70.0, S.y - TAB_B_H - 2.0 - 64.0 - FS_LIFT, 140.0, 54.0)
			if pr != "":   # (shares the middle with DOCK / LANE / JUMP)
				gb.position.x = S.x * 0.5 - 146.0
				db.position.x = S.x * 0.5 + 6.0
		if pr != "": buttons[pr] = Rect2(S.x * 0.5 - 80.0, TOP_BAR_Y + TOP_BAR_H * 2.0 + 12.0, 160.0, 46.0)
		if space.driving: buttons["radio"] = Rect2(S.x * 0.5 - 330.0, TOP_BAR_Y + TOP_BAR_H * 2.0 + 12.0, 230.0, 46.0)   # v13.286: the car radio
		if space.call_ok(): buttons["call_ship"] = Rect2(S.x * 0.5 + 100.0, TOP_BAR_Y + TOP_BAR_H * 2.0 + 12.0, 230.0, 46.0)   # v13.299: CALL SHIP / CALL MECH
		if space.phone_ok(): buttons["phone"] = Rect2(S.x * 0.5 - 330.0, TOP_BAR_Y + TOP_BAR_H * 2.0 + (64.0 if space.driving else 12.0), 230.0, 46.0)   # v13.287: the phone   # v11.58 (owner): DOCK is the top-centre box (v11.60: under the second row)
		if pr == "lift_up" and not (space.lift_choice().get("down", []) as Array).is_empty():   # v13.175: a station lift: UP and DOWN side by side
			buttons["lift_up"] = Rect2(S.x * 0.5 - 166.0, TOP_BAR_Y + TOP_BAR_H * 2.0 + 12.0, 160.0, 46.0)
			buttons["lift_down"] = Rect2(S.x * 0.5 + 6.0, TOP_BAR_Y + TOP_BAR_H * 2.0 + 12.0, 160.0, 46.0)
		_prompt_now = pr
	_fl_buttons()   # v6.7: the Freelancer-style contact list (left) and ship panel (right)
	for side in ["l", "r"]:
		var sd: Dictionary = slots[side]
		if sd.is_empty(): continue
		var sr := side_rect(side)
		if sd["mode"] == "talk": buttons["hangup"] = Rect2(sr.end.x - 34, sr.position.y + 2, 32, 22)   # before the body, so it wins
		if sd["mode"] == "pick": buttons["call_pick"] = Rect2(sr.position.x + 5, sr.end.y - 63, sr.size.x - 10, 58)   # v1.8q: CALL under the picked face
		buttons["side_" + side] = sr
	if space and space.controls and not planet_map: _dock_filter(dg)
	if planet_map:   # v1.8y: the map is up: its own buttons only (it covers the view until closed)
		if space == null or not space.surface_mode:
			planet_map = false
		else:
			var mr := planet_map_rect()
			var keep := {}
			for side in ["l", "r"]:   # (v12.43: the side windows' own buttons stay)
				if not fl_shown(side): continue
				var fr := fl_rect(side)
				for id in buttons:
					if fr.encloses(buttons[id]): keep[id] = buttons[id]
			buttons.clear()
			buttons.merge(keep)
			buttons["pmap_close"] = Rect2(mr.end.x - 106, mr.end.y - 50, 96, 42)   # v12.0 (owner: FULL SCREEN covered CLOSE): bottom right
			if space.boarding and fmap_full():   # v13.382: the system map's buttons, and COMMS to call Aurora
				var g := _fmap_geo(mr)
				buttons.erase("pmap_close")
				for id in g["btn"]: buttons[id] = g["btn"][id]
				var rows: Array = _fmap_rooms()
				for i in mini(rows.size(), int(g["rows"])): buttons["pmap_room%d" % i] = Rect2(g["list"].position + Vector2(6, 64 + i * 42), Vector2(g["list"].size.x - 12, 38))
				return
			if space.boarding and _fleet_map_open():
				buttons["pmap_view"] = Rect2(mr.end.x - 176, mr.position.y + 70, 160, 42)   # v13.129: 3D / PLAN
				if pmap_3d: buttons["pmap_evee"] = Rect2(mr.end.x - 176, mr.position.y + 118, 160, 42)   # v13.130: Aurora marks the next step
			if space.boarding:   # (the dungeon map: CLOSE and a tab per deck)
				var dks := deck_list()
				if dks.size() > 1:
					for i in dks.size(): buttons["pmap_deck%d" % i] = Rect2(mr.position.x + 14 + i * 128, mr.end.y - 74, 120, 44)
				return
			buttons["pmap_wild"] = Rect2(mr.position.x + 10, mr.end.y - 50, 170, 42)   # v12.44 (owner: "make it a button on the planet map"): the wildlife test area
			var spots: Array = space.base_spots()
			for i in spots.size():
				var bp := _pmap_point(mr, int(spots[i]["tile"]), float(spots[i]["x"]), float(spots[i]["z"]))
				buttons["pmap_b%d" % i] = Rect2(bp - Vector2(70, 22), Vector2(140, 44))
			var fsp: Array = space.facility_spots()
			for i in fsp.size():
				var fp := _pmap_point(mr, int(fsp[i]["tile"]), float(fsp[i]["x"]), float(fsp[i]["z"]))
				buttons["pmap_f%d" % i] = Rect2(fp - Vector2(70, 22), Vector2(140, 44))
			for jp in pmap_job_points():   # v12.59: the job's next point (laid last: it wins a tap over a base under it)
				if jp["current"]:
					var jv := _pmap_point(mr, int(jp["tile"]), float(jp["x"]), float(jp["z"]))
					buttons["pmap_job"] = Rect2(jv - Vector2(30, 22), Vector2(60, 44))
					break
			return
	if console_open:
		var rr := contacts_rect()
		var lg := msglog_rect()
		if roster_t > 0.95 and not roster_closing and console_view == "chat":
			var hw2 := (lg.size.x - 24.0) / 3.0
			buttons["chat_close"] = Rect2(lg.end.x - 86, lg.position.y + 3, 78, 26)
			buttons["type"] = Rect2(lg.position.x + 6, lg.end.y - 44, hw2, 38)
			buttons["talk"] = Rect2(lg.position.x + 12 + hw2, lg.end.y - 44, hw2, 38)   # v1.5j hold-to-talk
			buttons["voice"] = Rect2(lg.position.x + 18 + hw2 * 2.0, lg.end.y - 44, hw2, 38)
		elif roster_t > 0.95 and not roster_closing:
			buttons["met_hail"] = Rect2(rr.position.x, rr.position.y + 32, rr.size.x - 6, CONTACT_TOP - 6.0)   # v1.8q: the first row: your target / control
			var cn := call_list().size()
			contact_scroll = clampi(contact_scroll, 0, maxi(0, cn - (contact_rows() - 1)))
			if cn > contact_rows() - 1:   # more people than fit: UP / DOWN in the header
				buttons["met_up"] = Rect2(rr.end.x - 108, rr.position.y + 3, 50, 26)
				buttons["met_down"] = Rect2(rr.end.x - 54, rr.position.y + 3, 50, 26)
			for k in mini(cn - contact_scroll, contact_rows() - 1):
				buttons["met_%d" % k] = contact_tile(k)

## v10.6 (owner): the fold tabs. Folded sides lose their buttons; pushed down, only calls, the comms console and the
## two small tabs at the bottom stay (the target box, the crosshair and the sticks are not buttons).
const DOWN_KEEP := ["start", "select", "goto", "dock", "board", "target", "scan", "lane", "jump", "hangup", "call_pick", "side_l", "side_r", "chat_close", "type", "talk", "voice", "met_hail", "met_up", "met_down"]
## v11.25 (owner): the pause menu (START / SELECT): the flight stops; each weapon slot can take any weapon (the NUKE
## too); RESUME carries on.
var pause_menu := false
var preview_pick := "imperium_capital"   # v13.411: the ship the pause menu's PREVIEW DECKS walks
var pause_tab := "loadout"   # v13.516 (owner: Metroid-style abilities screen): "loadout" or "abilities"
const AB_GROUP_COL := {"MOVEMENT": Color(0.33, 0.8, 1.0), "WEAPONS": Color(1.0, 0.6, 0.2), "DEFENSE": Color(0.45, 1.0, 0.55), "SPECIAL": Color(0.75, 0.4, 1.0)}
func pause_rect() -> Rect2:
	var w := minf(S.x - 40.0, 980.0 if pause_tab == "abilities" else 620.0)
	var h := minf(S.y - 40.0, 640.0 if pause_tab == "abilities" else 440.0)
	return Rect2((S.x - w) * 0.5, (S.y - h) * 0.5, w, h)

## v13.516: the tile of each ability on the abilities screen: one column per group (MOVEMENT, WEAPONS, DEFENSE, SPECIAL)
func ability_rects() -> Dictionary:
	var r := pause_rect()
	var out := {}
	var cols: Array = Data.ABILITY_GROUPS
	var cw := (r.size.x - 20.0 - 8.0 * (cols.size() - 1)) / cols.size()
	var top := r.position.y + 128.0
	var most := 0
	for g in cols: most = maxi(most, Data.ABILITY_ORDER.filter(func(a): return Data.ABILITIES[a]["group"] == g).size())
	var rh := minf(52.0, (r.end.y - 84.0 - top) / maxf(most, 1) - 6.0)
	for ci in cols.size():
		var n := 0
		for a in Data.ABILITY_ORDER:
			if Data.ABILITIES[a]["group"] != cols[ci]: continue
			out[a] = Rect2(r.position.x + 10.0 + ci * (cw + 8.0), top + n * (rh + 6.0), cw, rh)
			n += 1
	return out

func _pause_buttons() -> void:
	buttons.clear()
	var r := pause_rect()
	var tw := 170.0
	buttons["pm_tab_loadout"] = Rect2(r.position.x + r.size.x * 0.5 - tw - 6.0, r.position.y + 54.0, tw, 40.0)
	buttons["pm_tab_abilities"] = Rect2(r.position.x + r.size.x * 0.5 + 6.0, r.position.y + 54.0, tw, 40.0)
	if pause_tab == "abilities":
		var ar := ability_rects()
		for a in ar: buttons["pm_ab_" + str(a)] = ar[a]
		buttons["pm_lowpro"] = Rect2(r.position.x + 12.0, r.end.y - 70.0, minf(330.0, r.size.x * 0.5 - 136.0), 56.0)
		buttons["pm_resume"] = Rect2(r.end.x - 12.0 - 220.0, r.end.y - 70.0, 220.0, 56.0)
		return
	var bw := (r.size.x - 40.0) / 3.0
	for k in GS.slots.size():
		buttons["pm_slot_%d" % k] = Rect2(r.position.x + 10.0 + k * (bw + 10.0), r.position.y + 150.0, bw, 120.0)
	buttons["pm_resume"] = Rect2(r.position.x + r.size.x * 0.5 - 120.0, r.end.y - 74.0, 240.0, 56.0)
	# v13.411 (owner: "a preview check button. It'll be faster"): pick a ship (tap = the next one) and walk its decks as a guest
	buttons["pm_prev_pick"] = Rect2(r.position.x + 12.0, r.end.y - 136.0, r.size.x - 24.0 - 190.0, 50.0)
	buttons["pm_prev_go"] = Rect2(r.end.x - 12.0 - 180.0, r.end.y - 136.0, 180.0, 50.0)
	buttons["pm_tips"] = Rect2(r.position.x + 12.0, r.end.y - 74.0, minf(150.0, r.size.x * 0.5 - 136.0), 56.0)   # v12.61: Aurora's tips on / off

func _draw_pause() -> void:
	var r := pause_rect()
	draw_rect(Rect2(Vector2.ZERO, S), Color(0, 0, 0, 0.55))
	_box(r, Color(0.02, 0.06, 0.12, 0.95), Color(CYAN, 0.9), 14, 2)
	_text(Vector2(r.position.x, r.position.y + 40.0), "PAUSED", 30, WHITE, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	for t in ["loadout", "abilities"]:
		if buttons.has("pm_tab_" + t): _prompt_btn(buttons["pm_tab_" + t], t.to_upper(), CYAN if pause_tab == t else Color(1, 1, 1, 0.45), pause_tab == t)
	if pause_tab == "abilities":
		_draw_abilities(r)
		return
	_text(Vector2(r.position.x, r.position.y + 124.0), "Tap a slot to change its weapon", 15, Color(CYAN, 0.9), HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	for k in GS.slots.size():
		var id := "pm_slot_%d" % k
		if not buttons.has(id): continue
		var br: Rect2 = buttons[id]
		var item: String = GS.slots[k]
		var col: Color = Color(0.75, 0.4, 1.0) if item == "nuke" else (RED if item == "heavy_missile" else (ORANGE if item == "light_missile" else GOLD))
		_box(br, Color(col, 0.25 if held.has(id) else 0.12), Color(col, 0.95), 10, 2)
		_text(Vector2(br.position.x, br.position.y + 26.0), "SLOT %d" % (k + 1), 13, Color(1, 1, 1, 0.7), HORIZONTAL_ALIGNMENT_CENTER, br.size.x)
		_text(Vector2(br.position.x, br.position.y + 62.0), {"light_missile": "MISSILE", "heavy_missile": "SUPER MISSILE", "mine": "MINE", "nuke": "NUKE"}.get(item, item.to_upper()), 20, WHITE, HORIZONTAL_ALIGNMENT_CENTER, br.size.x)
		_text(Vector2(br.position.x, br.position.y + 94.0), "%d left  ·  TAP TO SWAP" % GS.slot_ammo(item), 12, Color(col.lightened(0.3), 0.95), HORIZONTAL_ALIGNMENT_CENTER, br.size.x)
	if buttons.has("pm_resume"):
		_prompt_btn(buttons["pm_resume"], "RESUME", GREEN, held.has("pm_resume"))
	if buttons.has("pm_tips"):
		_prompt_btn(buttons["pm_tips"], "TIPS: %s" % ("ON" if GS.tips_on else "OFF"), CYAN, held.has("pm_tips"))
	if buttons.has("pm_prev_pick"):
		_prompt_btn(buttons["pm_prev_pick"], "SHIP: %s  (tap: next)" % str(FleetCatalog.get_entry(preview_pick).get("name", preview_pick)).to_upper(), Color(0.75, 0.4, 1.0), held.has("pm_prev_pick"))
		_prompt_btn(buttons["pm_prev_go"], "PREVIEW DECKS", GOLD, held.has("pm_prev_go"))

## v13.516 (owner: "like how Metroid, you got your suit and it shows your abilities"): every ability in its group. Lit =
## yours and on; dim = yours but switched off (tap to switch); locked = not yet (tap: where you get it).
var abilities_drawn := 0   # (tests) tiles drawn last
func _draw_abilities(r: Rect2) -> void:
	var cols: Array = Data.ABILITY_GROUPS
	var cw := (r.size.x - 20.0 - 8.0 * (cols.size() - 1)) / cols.size()
	for ci in cols.size():
		_text(Vector2(r.position.x + 10.0 + ci * (cw + 8.0), r.position.y + 118.0), str(cols[ci]), 15, AB_GROUP_COL[cols[ci]], HORIZONTAL_ALIGNMENT_CENTER, cw)
	abilities_drawn = 0
	for a in Data.ABILITY_ORDER:
		var id: String = "pm_ab_" + a
		if not buttons.has(id): continue
		var br: Rect2 = buttons[id]
		var ab: Dictionary = Data.ABILITIES[a]
		var col: Color = AB_GROUP_COL[ab["group"]]
		var have: bool = GS.has_ability(a)
		var on: bool = GS.ability_on(a)
		if not have:
			_box(br, Color(0.0, 0.0, 0.0, 0.55), Color(1, 1, 1, 0.18), 8, 1)
			_text(Vector2(br.position.x, br.get_center().y + 5.0), "LOCKED", 13, Color(1, 1, 1, 0.3), HORIZONTAL_ALIGNMENT_CENTER, br.size.x)
		else:
			_box(br, Color(col, 0.28 if on else 0.06), Color(col, 0.95 if on else 0.35), 8, 2 if on else 1)
			var tag: String = "ALWAYS" if ab.get("passive", false) else ("ON" if on else "OFF")
			_text(Vector2(br.position.x + 10.0, br.get_center().y + 6.0), str(ab["name"]).to_upper(), 15 if str(ab["name"]).length() <= 11 else 12, WHITE if on else Color(1, 1, 1, 0.45), HORIZONTAL_ALIGNMENT_LEFT, br.size.x - 20.0)
			_text(Vector2(br.position.x, br.get_center().y + 6.0), tag, 11, Color(col.lightened(0.3), 0.95 if on else 0.45), HORIZONTAL_ALIGNMENT_RIGHT, br.size.x - 10.0)
		abilities_drawn += 1
	if buttons.has("pm_lowpro"):
		_prompt_btn(buttons["pm_lowpro"], "LOW PROFILE: %s" % ("ON" if GS.low_profile else "OFF"), Color(0.75, 0.4, 1.0), GS.low_profile)
	if buttons.has("pm_resume"): _prompt_btn(buttons["pm_resume"], "RESUME", GREEN, held.has("pm_resume"))

## START / SELECT under the radar: little angled tabs.
func _draw_start_select() -> void:
	for id in ["start", "select"]:
		if not buttons.has(id): continue
		var r: Rect2 = buttons[id]
		var on := held.has(id) or pause_menu
		var lean := 10.0 if id == "start" else -10.0   # (angled in toward the radar)
		var pts := PackedVector2Array([r.position + Vector2(maxf(lean, 0.0), 0), Vector2(r.end.x + minf(lean, 0.0), r.position.y), Vector2(r.end.x - maxf(lean, 0.0), r.end.y), Vector2(r.position.x - minf(lean, 0.0), r.end.y)])
		draw_colored_polygon(pts, Color(0.02, 0.08, 0.15, 0.95 if on else 0.82))
		draw_polyline(pts + PackedVector2Array([pts[0]]), Color(0.75, 0.4, 1.0) if id == "select" else Color(CYAN, 0.95), 2.0, true)
		_text(Vector2(r.position.x, r.get_center().y + 5.0), id.to_upper(), 13, WHITE, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)

func _dock_filter(dg: Dictionary) -> void:
	var tabs := {}
	if dock_down:
		for id in buttons.keys():
			if not (id in DOWN_KEEP or str(id).begins_with("met_")): buttons.erase(id)
		tabs["dock_up"] = Rect2(S.x * 0.5 - 78.0, S.y - TAB_B_H - 2.0, 156.0, TAB_B_H)   # v11.1: as big as the HIDE tab
		tabs["log"] = Rect2(S.x * 0.5 + 86.0, S.y - TAB_B_H - 2.0, 110.0, TAB_B_H)   # COMMS: bring the calls up without the rest
		tabs["tgt_front"] = Rect2(S.x * 0.5 - 86.0 - 110.0, S.y - TAB_B_H - 2.0, 110.0, TAB_B_H)   # TARGET (the hostile in front); v11.13: GO TO is the big button above
	else:
		for side in ["l", "r"]:
			if dock_l if side == "l" else dock_r: continue
			var blk: Rect2 = (dg["blk_l"] if side == "l" else dg["blk_r"]).grow(4.0)
			for id in buttons.keys():
				if blk.encloses(buttons[id]): buttons.erase(id)
		if not dock_r: buttons.erase("log")
		for k in ["l", "r", "b"]: tabs["dock_" + ("down" if k == "b" else k)] = dg["tab_" + k]
	# v11.58 (owner: "clear the bottom so the ship is visible"): ONE bar across the top, built round the mission A -> B
	# bar: START · SELECT · FULL SCREEN · SPEED · GO TO · A -> B / ETA, one row of word buttons. DOCK (or LANE / JUMP)
	# shows as the box at the top centre, just under it. EXIT FULL (when full screen) sits at the right end of the
	# bottom row. The bottom keeps only the action grids, the radar and the sticks.
	_top_bar(tabs)
	if space and space.build_mode:   # v12.25: the material slots, a row over the console
		for i in Data.BUILD_SLOTS: tabs["bslot_%d" % i] = build_slot_rect(i)
	if dock_down:   # v11.60: collapsed row: TARGET · NEXT · SCAN | CONSOLE | COMMS · GO TO
		var yb := S.y - TAB_B_H - 2.0
		var tr: Rect2 = tabs["tgt_front"]
		tabs["target"] = Rect2(tr.position.x - 8.0 - 96.0, yb, 96.0, TAB_B_H)
		tabs["scan"] = Rect2(tabs["target"].position.x - 8.0 - 86.0, yb, 86.0, TAB_B_H)
		var lr: Rect2 = tabs["log"]
		tabs["goto"] = Rect2(lr.end.x + 8.0, yb, 104.0, TAB_B_H)
	tabs.merge(buttons)   # the tabs win a tap over anything they touch
	buttons = tabs
	if pause_menu: _pause_buttons()

## v11.60 (owner): the top: the navigation readout (A -> B / ETA) on the very top in the middle; under it one row
## START · SPEED · SELECT · FULL SCREEN; DOCK / LANE / JUMP / BOARD under that. GO TO is in the SHIP window.
## v12.25: BUILD's material slots, a Minecraft-style bar across the middle above the console.
func build_slot_rect(i: int) -> Rect2:
	var sz := clampf(S.y * 0.075, 46.0, 64.0)
	var w: float = sz * Data.BUILD_SLOTS + 6.0 * (Data.BUILD_SLOTS - 1)
	var y: float = minf((buttons["fire"] as Rect2).position.y if buttons.has("fire") else S.y * 0.8, radar_rect().position.y) - sz - 14.0
	return Rect2(S.x * 0.5 - w * 0.5 + i * (sz + 6.0), y, sz, sz)

func _build_bar() -> void:
	for i in Data.BUILD_SLOTS:
		var r := build_slot_rect(i)
		var on: bool = space.build_slot == i
		_box(r, Color(0.02, 0.06, 0.12, 0.88), Color(GOLD, 1.0) if on else Color(1, 1, 1, 0.35), 6, 3 if on else 1)
		if i >= Data.BUILD_MATS.size(): continue
		var m: String = Data.BUILD_MATS[i]
		var cnt := GS.build_count(m)
		var col: Color = Data.BUILD_MAT_COLOR.get(m, Color.WHITE)
		var inner := r.grow(-r.size.x * 0.2)
		draw_rect(inner, Color(col, 1.0 if cnt > 0 else 0.3))   # a little block of it
		draw_rect(Rect2(inner.position, Vector2(inner.size.x, inner.size.y * 0.3)), Color(col.lightened(0.3), 1.0 if cnt > 0 else 0.3))
		_text(Vector2(r.position.x, r.end.y - 3.0), str(cnt), 13, WHITE if cnt > 0 else Color(1, 1, 1, 0.4), HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 5.0)
		if on: _text(Vector2(r.position.x - 40.0, r.position.y - 6.0), m.to_upper(), 12, GOLD, HORIZONTAL_ALIGNMENT_CENTER, r.size.x + 80.0)

func _top_bar(tabs: Dictionary) -> void:
	var gw: float = clampf(S.x * 0.42, 320.0, 560.0)
	top_gps = Rect2((S.x - gw) * 0.5, TOP_BAR_Y, gw, TOP_BAR_H)
	var y2: float = TOP_BAR_Y + TOP_BAR_H + 4.0
	var gap := 6.0
	var ws := [84.0, 118.0, 84.0, 150.0]
	var total := gap * 3.0
	for w in ws: total += w
	var x: float = S.x * 0.5 - (ws[0] + gap + ws[1] * 0.5)   # (SPEED sits right under the middle)
	if space and space.build_ok(): tabs["build"] = Rect2(x - gap - 84.0, y2, 84.0, TOP_BAR_H)   # v12.25 (owner): BUILD, left of START
	tabs["start"] = Rect2(x, y2, ws[0], TOP_BAR_H); x += ws[0] + gap
	top_speed = Rect2(x, y2, ws[1], TOP_BAR_H); x += ws[1] + gap
	tabs["cruise"] = top_speed   # v12.61 (owner): tap the SPEED readout = CRUISE at full speed (no holding forward)
	tabs["select"] = Rect2(x, y2, ws[2], TOP_BAR_H); x += ws[2] + gap
	fs_slot = Rect2(x, y2, ws[3], TOP_BAR_H)
	fs_exit_slot = fs_slot   # (one place, on or off)
	if space and space.loadout_can_swap(): tabs["swap"] = Rect2(x + ws[3] + gap, y2, 200.0, TOP_BAR_H)   # v12.67: SWAP weapon sets

## v12.67: the SWAP button: the set on the mounts, its weapons with their ammo, a heat bar each; dim while swapping
var swap_drawn := ""   # (tests) what it showed last
func _swap_btn(r: Rect2) -> void:
	var lo := Loadout.current(GS.form)
	var act := Loadout.active_set(lo)
	var busy: bool = space.swap_t > 0.0
	_box(r, Color(GOLD, 0.25) if busy else Color(0.02, 0.08, 0.15, 0.86), Color(GOLD, 0.95), 8, 2)
	var names: Array = []
	for m in act: names.append(str(Loadout.weapon(str(act[m])).get("short", "")))
	var line1 := "SWAP  ·  SET %d/%d" % [int(lo["active"]) + 1, (lo["sets"] as Array).size()]
	_text(Vector2(r.position.x + 6.0, r.position.y + 15.0), line1 if not busy else "SWAPPING...", 12, GOLD)
	var ws := act.values()
	var cw := (r.size.x - 12.0) / maxf(1.0, float(ws.size()))
	for i in ws.size():
		var wid := str(ws[i])
		var w := Loadout.weapon(wid)
		var st := Loadout.ensure_state(wid)
		var x0 := r.position.x + 6.0 + i * cw
		_icon("guns", Vector2(x0 + 6.0, r.position.y + 27.0), 5.0, w.get("color", WHITE))
		var am: int = int(st["ammo"])
		_text(Vector2(x0 + 13.0, r.position.y + 31.0), "%s %s" % [str(w.get("short", "")).left(7), "∞" if am < 0 else str(am)], 9, RED if bool(st["locked"]) else WHITE, HORIZONTAL_ALIGNMENT_LEFT, cw - 14.0)
		draw_rect(Rect2(x0 + 2.0, r.end.y - 5.0, (cw - 6.0), 3.0), Color(1, 1, 1, 0.15))
		draw_rect(Rect2(x0 + 2.0, r.end.y - 5.0, (cw - 6.0) * clampf(float(st["heat"]) / 100.0, 0.0, 1.0), 3.0), RED if bool(st["locked"]) else ORANGE)
	swap_drawn = "SET %d: %s" % [int(lo["active"]) + 1, ", ".join(names)]

func _top_bar_draw() -> void:
	if GS.heat > 0.0 and GS.heat_fac != "": _heat_bar()   # v13.284
	if buttons.has("build"):
		var rb: Rect2 = buttons["build"]
		var bon: bool = space.build_mode
		_box(rb, Color(GOLD, 0.35) if bon else Color(0.02, 0.08, 0.15, 0.86), Color(GOLD, 0.95), 8, 2)
		_text(Vector2(rb.position.x, rb.position.y + 23.0), "BUILD", 15, WHITE, HORIZONTAL_ALIGNMENT_CENTER, rb.size.x)
	if space.build_mode: _build_bar()
	for id in ["start", "select"]:
		if not buttons.has(id): continue
		var r: Rect2 = buttons[id]
		var col: Color = {"start": CYAN, "select": Color(0.75, 0.4, 1.0)}[id]
		var on: bool = held.has(id) or (id == "start" and pause_menu) or (id == "goto" and space.autopilot != null)
		_box(r, Color(col, 0.32) if on else Color(0.02, 0.08, 0.15, 0.86), Color(col, 0.95), 8, 2)
		var txt: String = {"start": "START", "select": "SELECT", "goto": "AUTO ON" if space.autopilot != null else "GO TO"}[id]
		_text(Vector2(r.position.x, r.position.y + 23.0), txt, 15, WHITE, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	if buttons.has("swap"): _swap_btn(buttons["swap"])
	var sr := top_speed   # the SPEED readout (with the flight mode under it)
	_box(sr, Color(GOLD, 0.3) if space.cruise_max else Color(0.02, 0.08, 0.15, 0.86), Color(GOLD, 0.95) if space.cruise_max else Color(CYAN, 0.8), 8, 2)
	var mode := ""
	if space.warp_state == "on": mode = "WARP"
	elif space.warp_state == "charging": mode = "CHARGING"
	elif space.engine_kill: mode = "DRIFT"
	elif space.braking: mode = "STOPPING"
	elif space.boosting: mode = "THRUST"
	elif space.cruise_max: mode = "CRUISE" + ("  ·  ALT %d" % int(space.altitude) if space.surface_mode else "")
	if space.surface_mode and mode == "": mode = "ALT %d m" % int(space.altitude)
	if mode == "" and not space.lane.is_empty(): mode = "TRADE LANE"
	if mode == "" and GS.form != "mech" and not space.on_foot: mode = "TAP = CRUISE"
	_text(Vector2(sr.position.x, sr.position.y + 19.0), "%d m/s" % int(space.speed_now), 17, WHITE, HORIZONTAL_ALIGNMENT_CENTER, sr.size.x)
	_text(Vector2(sr.position.x, sr.end.y - 3.0), mode if mode != "" else "SPEED", 9, GOLD if mode != "" else CYAN_HI, HORIZONTAL_ALIGNMENT_CENTER, sr.size.x)
	if space.nav_dest != null and is_instance_valid(space.nav_dest): _gps_strip(top_gps)
	else:
		gps_drawn = {}
		_box(top_gps, Color(0.02, 0.08, 0.15, 0.6), Color(Data.GPS_ROUTE_COLOR, 0.45), 8, 1)
		_text(Vector2(top_gps.position.x, top_gps.position.y + 22.0), "NO COURSE  ·  GO TO or the map sets one", 12, Color(WHITE, 0.6), HORIZONTAL_ALIGNMENT_CENTER, top_gps.size.x)

## v1.9k (owner: after a capture I didn't know where to go): the job line at the top is a button. Added after the
## layout, last, so a real button under it always wins.
func _objective_button() -> void:
	if false and objective != "" and space != null and not space.mission_waypoint().is_empty():   # (v7.0: the job line is gone; tap the target box for the job)
		var w := minf(S.x - col_w * 2.0, Data.OBJECTIVE_TAP_W)
		buttons["objective"] = Rect2((S.x - w) * 0.5, 144.0 - Data.OBJECTIVE_TAP_H * 0.5, w, Data.OBJECTIVE_TAP_H)

# ---------------------------------------------------------------- input
func _input(e: InputEvent) -> void:
	if not visible or space == null: return
	if _pmap_gesture(e): return
	if e is InputEventScreenTouch:
		_layout()
		_objective_button()
		if e.pressed:
			for id in buttons:
				if (buttons[id] as Rect2).grow(3).has_point(e.position):
					owners[e.index] = id
					if (id.begins_with("cl_") and id != "cl_more") or id.begins_with("gun_"):   # v7.7: a list row: scroll on drag, pick on release
						_list_drag[e.index] = {"y": e.position.y, "s0": cl_scroll if id.begins_with("cl_") else gun_scroll, "side": "l" if id.begins_with("cl_") else "r", "moved": false, "id": id}
						get_viewport().set_input_as_handled()
						return
					held[id] = true
					Sfx.play("button", -14.0)
					if id == "radar": radar_pick = radar_pick_at(e.position)   # v1.4p: which blip the tap landed on, if any
					if id == "talk":   # v1.5j: held, not tapped
						talk_press()
						get_viewport().set_input_as_handled()
						return
					if id != "thrust" and id != "special" and not (id == "sidestep" and GS.form == "mech"): pressed.emit(id)   # THRUST and SPECIAL work while held (v12.15: and the mech's SWORD)
					get_viewport().set_input_as_handled()
					return
			if console_open:
				if contacts_rect().has_point(e.position) or msglog_rect().has_point(e.position):
					owners[e.index] = "comms_body"
					roster_idle = 0.0
					return   # v1.4n: a touch anywhere else flies the ship; LOG (or leaving it alone) closes the console
			if _mouse_in_kbm(e): return   # Job J: in keyboard + mouse mode the MOUSE flies (left-drag); real touches are unchanged
			var on_side: bool = stick_zone("move").has_point(e.position) or stick_zone("aim").has_point(e.position)
			var by_stick: bool = e.position.distance_to(_home("move")) < stick_r * 1.7 or e.position.distance_to(_home("aim")) < stick_r * 1.7
			if space.controls and not by_stick:   # v1.5g: tap a ship = target it (v1.8u: also at the sides of the screen, right on its box)
				var tapped: Node3D = space.ship_at_screen(e.position, Data.SHIP_TAP_STICK if on_side else -1.0)
				if tapped != null:
					space.pick_target(tapped)
					Sfx.play("button", -14.0)
					get_viewport().set_input_as_handled()
					return
			if stick_zone("move").has_point(e.position) and not owners.values().has("move"):
				owners[e.index] = "move"
				origins["move"] = e.position
			elif stick_zone("aim").has_point(e.position) and not owners.values().has("aim"):
				owners[e.index] = "aim"
				origins["aim"] = e.position
		else:
			var o: String = owners.get(e.index, "")
			owners.erase(e.index)
			if _list_drag.has(e.index):
				var ld: Dictionary = _list_drag[e.index]
				_list_drag.erase(e.index)
				if not ld["moved"]:
					Sfx.play("button", -14.0)
					pressed.emit(str(ld["id"]))
				get_viewport().set_input_as_handled()
				return
			if o == "move":
				move_vec = Vector2.ZERO
				origins.erase("move")
			elif o == "aim":
				aim_vec = Vector2.ZERO
				origins.erase("aim")
			elif o != "":
				held.erase(o)
				if o == "talk": talk_release()
	elif e is InputEventScreenDrag:
		if _list_drag.has(e.index):
			var ld2: Dictionary = _list_drag[e.index]
			var dy: float = e.position.y - float(ld2["y"])
			if absf(dy) > 10.0: ld2["moved"] = true
			if ld2["moved"]:
				var rh := CL_ROW_H if ld2["side"] == "l" else GUN_ROW_H
				var ns := clampi(int(ld2["s0"]) - int(round(dy / rh)), 0, list_max_scroll(ld2["side"]))
				if ld2["side"] == "l": cl_scroll = ns
				else: gun_scroll = ns
			get_viewport().set_input_as_handled()
			return
		var o2: String = owners.get(e.index, "")
		if o2 == "move": move_vec = ((e.position - origins["move"]) / stick_r).limit_length(1.0)
		elif o2 == "aim": aim_vec = ((e.position - origins["aim"]) / stick_r).limit_length(1.0)

func _process(dt: float) -> void:
	if OS.has_feature("web") and Engine.get_process_frames() % 30 == 0:   # v1.9: is the browser in full screen (for the FULL / EXIT label)
		fs_on = bool(JavaScriptBridge.eval("window.__hlFsIsOn ? window.__hlFsIsOn() : false", true))
	if space == null: return
	if map3d != null and not _fleet_map_open(): map3d.pause()
	_keypad_ui()   # v13.144
	_esc_clock_ui()   # v13.220
	t += dt
	if vid != null and vid.is_playing() and str(slots["r"].get("video", "")) == "" and str(slots["l"].get("video", "")) == "": vid.stop()   # v1.7r: hung up: the clip stops
	_tick_scan(dt)
	_tick_talk(dt)
	_tick_call_mic(dt)   # v13.664
	msg_t = maxf(0.0, msg_t - dt)
	damage_flash = maxf(0.0, damage_flash - dt)
	for k in flash.keys(): flash[k] = maxf(0.0, float(flash[k]) - dt)
	var kb := Vector2(_axis("strafe_left", "strafe_right"), _axis("back", "forward"))
	var ka := Vector2(_axis("yaw_left", "yaw_right"), _axis("pitch_up", "pitch_down"))
	if kb.y == 0.0 and controls and controls.is_kbm() and not controls.blocked: kb.y = controls.wheel_throttle   # Job J: wheel throttle
	space.move = Vector2(move_vec.x, -move_vec.y) if kb == Vector2.ZERO else kb
	var a := aim_vec if ka == Vector2.ZERO else ka
	if a == Vector2.ZERO and controls: a = controls.mouse_steer(S)   # Job J: left-drag steer / mouse flight (keyboard + mouse only)
	space.aim = a * a.length()
	space.fire_held = controls.held("fire") if controls else Input.is_action_pressed("fire")   # Job J: right-click by default
	space.thrust_held = (held.has("thrust") or (controls != null and controls.held("afterburner"))) and not space.cloaked   # Job J: afterburner key (Tab) (v10.6: no thrust while cloaked)
	space.special_held = (held.has("special") or (controls != null and controls.held("special"))) and not space.cloaked   # v1.5o: SPECIAL (F)
	space.sword_held = held.has("sidestep") and not space.cloaked   # v12.15: SWORD (held = lock on); v12.55: the ship has it too
	if console_open:
		if roster_closing:
			roster_t = maxf(0.0, roster_t - dt * 6.0)
			if roster_t <= 0.0:
				console_open = false
				_typer.visible = false
				_sync()
		else:
			roster_t = minf(1.0, roster_t + dt * 6.0)
			if not _typer.visible: roster_idle += dt
			if roster_idle > Data.COMMS_IDLE_CLOSE: close_roster() # rolls itself back up if you leave it
	if not console_open and slots["r"].get("mode", "") == "pick":   # v1.8q: the picked face goes when LOG rolls up
		pick = ""
		close_side("r")
	for side in ["l", "r"]:
		var sd: Dictionary = slots[side]
		if sd.is_empty(): continue
		sd["anim"] = minf(1.0, float(sd["anim"]) + dt * 4.0)
		if sd["mode"] == "incoming":
			sd["timer"] = float(sd["timer"]) - dt
			if sd["timer"] <= 0.0: close_side(side)
	queue_redraw()

## Job J: a held keyboard axis (paused while the Settings screen is open).
func _axis(neg: String, pos: String) -> float:
	if controls and controls.blocked: return 0.0
	return Input.get_axis(neg, pos)

## Job J: an emulated touch made by the MOUSE (not a finger) while in keyboard + mouse mode.
func _mouse_in_kbm(e: InputEvent) -> bool:
	return controls != null and controls.is_kbm() and e.device == InputEvent.DEVICE_ID_EMULATION

## Job J: which HUD button (if any) is under a screen point.
func button_at(p: Vector2) -> String:
	if not visible: return ""
	_layout()
	_objective_button()
	for id in buttons:
		if (buttons[id] as Rect2).grow(3).has_point(p): return id
	return ""

# ---------------------------------------------------------------- drawing helpers
var _boxes := {}   # v1.7q: one style box per look, made once (not a new one for every box, every frame)
## v13.287: the phone: a gang job (or the one you're on, with its time).
func _phone_btn(r: Rect2) -> void:
	var job: Dictionary = GS.phone_job
	var col := Color(0.4, 1.0, 0.6) if job.is_empty() else GOLD
	_box(r, Color(col, 0.3) if held.has("phone") else Color(0.02, 0.05, 0.1, 0.88), Color(col, 0.95), 8, 2)
	_text(Vector2(r.position.x + 10.0, r.position.y + 17.0), "PHONE" if job.is_empty() else "PHONE · JOB · %s" % str(job.get("gang", "")).to_upper(), 10, Color(col.lightened(0.3), 1.0))
	var line: String = "Get a job" if job.is_empty() else {"boost": "Bring a %s" % str(job.get("want", "")), "courier": "Deliver · %ds" % int(maxf(0.0, float(job.get("t", 0.0)))), "hit": "Down the %s" % str(job.get("rival", ""))}.get(str(job.get("kind", "")), "")
	_text(Vector2(r.position.x + 10.0, r.position.y + 36.0), line, 14, WHITE)

## v13.286: the car radio: the station playing (tap for the next one).
func _radio_btn(r: Rect2) -> void:
	var rs: Dictionary = Data.RADIO_STATIONS[posmod(GS.radio, Data.RADIO_STATIONS.size())]
	var on := str(rs["mood"]) != ""
	var col := Color(1.0, 0.45, 0.85) if on else Color(0.6, 0.6, 0.65)
	_box(r, Color(col, 0.3) if held.has("radio") else Color(0.02, 0.05, 0.1, 0.88), Color(col, 0.95), 8, 2)
	_text(Vector2(r.position.x + 10.0, r.position.y + 17.0), "RADIO ▸", 10, Color(col.lightened(0.3), 1.0))
	_text(Vector2(r.position.x + 10.0, r.position.y + 36.0), str(rs["name"]), 15, WHITE)

## v13.284 (owner: "a heat bar in the faction's colour, not GTA stars"): how wanted you are, by whom, and what the
## place you're in means for the chase.
func _heat_bar() -> void:
	var col: Color = Factions.def(GS.heat_fac).get("primary_color", RED)
	var r := Rect2(S.x * 0.5 + 92.0, TOP_BAR_Y + TOP_BAR_H * 2.0 + 12.0, 230.0, 46.0)
	_box(r, Color(0.02, 0.05, 0.1, 0.88), Color(col, 0.95), 8, 2)
	_text(Vector2(r.position.x + 10.0, r.position.y + 15.0), "WANTED · %s" % str(Factions.def(GS.heat_fac).get("display_name", GS.heat_fac)).to_upper(), 11, Color(col.lightened(0.35), 1.0))
	var n := int(Data.HEAT_MAX)
	var w := (r.size.x - 20.0 - (n - 1) * 4.0) / n
	var pulse := 0.75 + 0.25 * sin(Time.get_ticks_msec() * 0.008)
	for i in n:
		var cell := Rect2(r.position.x + 10.0 + i * (w + 4.0), r.position.y + 21.0, w, 10.0)
		var fill := clampf(GS.heat - i, 0.0, 1.0)
		draw_rect(cell, Color(col, 0.18))
		if fill > 0.0: draw_rect(Rect2(cell.position, Vector2(cell.size.x * fill, cell.size.y)), Color(col.r, col.g, col.b, pulse))
	var z: String = space.heat_zone()
	var hint: String = {"home": "THEIR SPACE: MORE ARE COMING", "enemy": "ENEMY SPACE: NO BACKUP", "neutral": "NEUTRAL: LOSING THEM"}.get(z, "")
	_text(Vector2(r.position.x + 10.0, r.end.y - 4.0), hint, 9, CYAN_HI if z == "neutral" else GOLD)

func _box(r: Rect2, bg := PANEL, edge := EDGE, radius := 10, bw := 2) -> void:
	var key := Vector4i(bg.to_rgba32(), edge.to_rgba32(), radius, bw)
	var sb: StyleBoxFlat = _boxes.get(key)
	if sb == null:
		sb = StyleBoxFlat.new()
		sb.bg_color = bg
		sb.border_color = edge
		sb.set_border_width_all(bw)
		sb.set_corner_radius_all(radius)
		sb.corner_detail = 4   # (v1.7q: fewer points per rounded corner and no soft glow: much cheaper to draw every frame)
		if _boxes.size() > 400: _boxes.clear()
		_boxes[key] = sb
	draw_style_box(sb, r)

var _fit := {}   # v1.7q: label -> the size that fits its box
func _text(p: Vector2, txt: String, size := 18, col := WHITE, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	if size < Data.TEXT_BUMP_BELOW: size = maxi(Data.TEXT_MIN, size + Data.TEXT_BUMP)   # v1.4m: small print is a little bigger
	size = Data.ts(size)   # v1.7p: bigger for phones
	if width > 0.0:   # ...but a label in a box shrinks to fit it rather than being cut off (worked out once, remembered)
		var fk := "%s|%d|%d" % [txt, size, int(width)]
		if _fit.has(fk): size = _fit[fk]
		else:
			while size > 11 and font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > width: size -= 1
			if _fit.size() > 2000: _fit.clear()
			_fit[fk] = size
	draw_string_outline(font, p, txt, align, width, size, 5, Color(0, 0.03, 0.08, 0.8))
	draw_string(font, p, txt, align, width, size, col)

func _icon(id: String, c: Vector2, s: float, col: Color) -> void:
	draw_icon(self, id, c, s, col)

## v12.37: the same icons for any screen (the station escape's pad draws the mech's buttons with them).
static func draw_icon(ci: CanvasItem, id: String, c: Vector2, s: float, col: Color) -> void:
	match id:
		"target":   # v12.2: a crosshair
			ci.draw_arc(c, s * 0.9, 0, TAU, 20, col, 2.5, true)
			for d in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]: ci.draw_line(c + d * s * 0.45, c + d * s * 1.3, col, 2.5, true)
		"sword":   # v12.15: a saber
			ci.draw_line(c + Vector2(-s * 0.7, s * 0.7), c + Vector2(s * 0.75, -s * 0.75), Color(0.85, 0.97, 1.0), 3.5, true)
			ci.draw_line(c + Vector2(-s * 0.7, s * 0.7), c + Vector2(s * 0.75, -s * 0.75), Color(col, 0.5), 7.0, true)
			ci.draw_line(c + Vector2(-s * 0.95, s * 0.45), c + Vector2(-s * 0.45, s * 0.95), col, 3.0, true)
		"sidestep":   # v12.2: a dash to the side
			for k in 2: ci.draw_polyline(PackedVector2Array([c + Vector2(-s * 0.2 + k * s * 0.6, -s * 0.7), c + Vector2(s * 0.4 + k * s * 0.6, 0), c + Vector2(-s * 0.2 + k * s * 0.6, s * 0.7)]), col, 3.0, true)
		"flash":   # v13.663: a lightning bolt with its trail
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(s * 0.55, -s), c + Vector2(-s * 0.25, s * 0.12), c + Vector2(s * 0.2, s * 0.12), c + Vector2(-s * 0.05, s), c + Vector2(s * 0.95, -s * 0.22), c + Vector2(s * 0.42, -s * 0.22)]), col)
			for k in 3: ci.draw_line(c + Vector2(-s * (1.1 - k * 0.1), s * (-0.5 + k * 0.5)), c + Vector2(-s * (0.3 + k * 0.1), s * (-0.5 + k * 0.5)), Color(col, 0.75), 2.5, true)
		"cloak":   # v8.3: an eye, crossed
			ci.draw_arc(c + Vector2(0, s * 0.9), s * 1.3, -PI * 0.78, -PI * 0.22, 16, col, 2.5, true)
			ci.draw_arc(c - Vector2(0, s * 0.9), s * 1.3, PI * 0.22, PI * 0.78, 16, col, 2.5, true)
			ci.draw_circle(c, s * 0.35, col)
			ci.draw_line(c + Vector2(-s, s), c + Vector2(s, -s), col, 2.5)
		"view":   # v7.1: a pilot seat
			ci.draw_polyline(PackedVector2Array([c + Vector2(-s * 0.5, s), c + Vector2(-s * 0.55, -s * 0.2), c + Vector2(-s * 0.3, -s), c + Vector2(s * 0.3, -s), c + Vector2(s * 0.55, -s * 0.2), c + Vector2(s * 0.5, s)]), col, 2.5, true)
			ci.draw_line(c + Vector2(-s * 0.9, s * 0.3), c + Vector2(s * 0.9, s * 0.3), col, 2.5)
			ci.draw_line(c + Vector2(-s * 0.9, s), c + Vector2(s * 0.9, s), col, 2.5)
			return
		"goto":   # v7.1: a nav arrow
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(s, -s), c + Vector2(-s * 0.15, s), c + Vector2(-s * 0.05, s * 0.05), c + Vector2(-s, -s * 0.15)]), col)
			return
		"fullscreen":   # four corner brackets
			for sx in [-1.0, 1.0]:
				for sy in [-1.0, 1.0]:
					var k := c + Vector2(sx, sy) * s
					ci.draw_line(k, k - Vector2(sx * s * 0.7, 0), col, 3.0, true)
					ci.draw_line(k, k - Vector2(0, sy * s * 0.7), col, 3.0, true)
		"ground":   # v1.8r: an arrow down onto a line
			ci.draw_line(c + Vector2(-s * 1.1, s * 0.95), c + Vector2(s * 1.1, s * 0.95), col, 3.0, true)
			ci.draw_line(c + Vector2(0, -s), c + Vector2(0, s * 0.3), col, 3.0, true)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.55, s * 0.05), c + Vector2(s * 0.55, s * 0.05), c + Vector2(0, s * 0.75)]), col)
		"special":   # v1.5o: a burst in a lock ring
			ci.draw_arc(c, s * 0.95, 0, TAU, 28, col, 2.5, true)
			var pts := PackedVector2Array()
			for i in 16:
				var a := i * TAU / 16.0 - PI / 2
				pts.append(c + Vector2(cos(a), sin(a)) * (s * 0.7 if i % 2 == 0 else s * 0.3))
			ci.draw_colored_polygon(pts, col)
		"shield":
			var pts := PackedVector2Array([c + Vector2(0, -s), c + Vector2(s * 0.85, -s * 0.62), c + Vector2(s * 0.72, s * 0.25), c + Vector2(0, s), c + Vector2(-s * 0.72, s * 0.25), c + Vector2(-s * 0.85, -s * 0.62), c + Vector2(0, -s)])
			ci.draw_polyline(pts, col, 3.0, true)
			ci.draw_polyline(PackedVector2Array([c + Vector2(0, -s * 0.6), c + Vector2(s * 0.5, -s * 0.36), c + Vector2(s * 0.42, s * 0.14), c + Vector2(0, s * 0.6)]), Color(col, 0.6), 2.0, true)
		"hull":
			ci.draw_line(c + Vector2(-s * 0.7, s * 0.7), c + Vector2(s * 0.25, -s * 0.25), col, s * 0.28)
			ci.draw_arc(c + Vector2(s * 0.45, -s * 0.45), s * 0.42, deg_to_rad(-20), deg_to_rad(250), 16, col, s * 0.2)
		"repair":
			draw_icon(ci, "hull", c, s, col)
		"energy":
			ci.draw_rect(Rect2(c + Vector2(-s * 0.45, -s * 0.8), Vector2(s * 0.9, s * 1.7)), col, false, 3.0)
			ci.draw_rect(Rect2(c + Vector2(-s * 0.2, -s * 0.98), Vector2(s * 0.4, s * 0.18)), col)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(s * 0.12, -s * 0.6), c + Vector2(-s * 0.25, s * 0.08), c + Vector2(0, s * 0.08), c + Vector2(-s * 0.12, s * 0.62), c + Vector2(s * 0.25, -s * 0.08), c + Vector2(0, -s * 0.08)]), col)
		"guns":
			for dx in [-s * 0.55, 0.0, s * 0.55]:
				ci.draw_rect(Rect2(c + Vector2(dx - s * 0.16, -s * 0.5), Vector2(s * 0.32, s * 1.3)), col)
				ci.draw_colored_polygon(PackedVector2Array([c + Vector2(dx - s * 0.16, -s * 0.5), c + Vector2(dx, -s * 1.0), c + Vector2(dx + s * 0.16, -s * 0.5)]), col)
		"missile":
			var dir := Vector2(1, -1).normalized()
			var perp := Vector2(-dir.y, dir.x)
			ci.draw_line(c - dir * s * 0.8, c + dir * s * 0.55, col, s * 0.36)
			ci.draw_colored_polygon(PackedVector2Array([c + dir * s * 0.95, c + dir * s * 0.5 + perp * s * 0.19, c + dir * s * 0.5 - perp * s * 0.19]), col)
			ci.draw_colored_polygon(PackedVector2Array([c - dir * s * 0.55 + perp * s * 0.45, c - dir * s * 0.9, c - dir * s * 0.55 - perp * s * 0.45]), col)
		"mine":
			ci.draw_circle(c, s * 0.62, col)
			ci.draw_rect(Rect2(c + Vector2(-s * 1.0, -s * 0.1), Vector2(s * 2.0, s * 0.2)), Color(0.02, 0.07, 0.14))
			for k in 5: ci.draw_circle(c + Vector2(-s * 0.5 + k * s * 0.25, s * 0.3), s * 0.08, Color(0.02, 0.07, 0.14))
			ci.draw_rect(Rect2(c + Vector2(-s * 0.12, -s * 0.95), Vector2(s * 0.24, s * 0.35)), col)
		"heavy":
			var hdir := Vector2(1, -1).normalized()
			var hperp := Vector2(-hdir.y, hdir.x)
			ci.draw_line(c - hdir * s * 0.85, c + hdir * s * 0.5, col, s * 0.56)
			ci.draw_colored_polygon(PackedVector2Array([c + hdir * s * 1.05, c + hdir * s * 0.45 + hperp * s * 0.3, c + hdir * s * 0.45 - hperp * s * 0.3]), col)
			ci.draw_colored_polygon(PackedVector2Array([c - hdir * s * 0.5 + hperp * s * 0.6, c - hdir * s * 0.95, c - hdir * s * 0.5 - hperp * s * 0.6]), col)
			ci.draw_line(c - hdir * s * 0.1 + hperp * s * 0.3, c - hdir * s * 0.1 - hperp * s * 0.3, RED, 3.0)
		"cutter":   # v13.74: a hand cutter: grip, nozzle, a cutting beam across a plate, sparks
			ci.draw_rect(Rect2(c + Vector2(-s * 0.95, s * 0.15), Vector2(s * 0.75, s * 0.32)), col)
			ci.draw_rect(Rect2(c + Vector2(-s * 0.85, s * 0.45), Vector2(s * 0.28, s * 0.5)), col)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.2, s * 0.17), c + Vector2(s * 0.05, s * 0.24), c + Vector2(s * 0.05, s * 0.38), c + Vector2(-s * 0.2, s * 0.45)]), col.lightened(0.3))
			ci.draw_line(c + Vector2(s * 0.05, s * 0.31), c + Vector2(s * 0.95, -s * 0.85), Color(1.0, 0.85, 0.4), 3.0)
			ci.draw_line(c + Vector2(s * 0.35, -s * 0.95), c + Vector2(s * 0.9, s * 0.2), Color(col, 0.55), 2.0)
			for k in 4:
				var a := deg_to_rad(200.0 + 40.0 * k)
				ci.draw_line(c + Vector2(s * 0.95, -s * 0.85), c + Vector2(s * 0.95, -s * 0.85) + Vector2(cos(a), sin(a)) * s * 0.32, Color(1.0, 0.9, 0.5), 1.5)
			return
		"tractor":
			# a beam cone pulling a crate in
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.2, -s * 0.85), c + Vector2(s * 0.2, -s * 0.85), c + Vector2(s * 0.75, s * 0.35), c + Vector2(-s * 0.75, s * 0.35)]), Color(col, 0.35))
			ci.draw_rect(Rect2(c + Vector2(-s * 0.35, -s * 1.0), Vector2(s * 0.7, s * 0.25)), col)
			ci.draw_rect(Rect2(c + Vector2(-s * 0.4, s * 0.3), Vector2(s * 0.8, s * 0.6)), GOLD)
			ci.draw_rect(Rect2(c + Vector2(-s * 0.4, s * 0.3), Vector2(s * 0.8, s * 0.6)), Color(0.3, 0.2, 0.05), false, 2.0)
			for k in 3: ci.draw_arc(c + Vector2(0, -s * 0.8), s * (0.45 + k * 0.35), deg_to_rad(60), deg_to_rad(120), 10, Color(col, 0.8), 2.0)
		"warp":
			for k in 3: ci.draw_arc(c + Vector2(k * 1.5, 0), s * (0.35 + k * 0.28), deg_to_rad(40 + k * 60), deg_to_rad(330 + k * 60), 20, col, 3.0, true)
		"call":
			ci.draw_arc(c + Vector2(s * 0.3, -s * 0.3), s * 0.85, deg_to_rad(92), deg_to_rad(178), 16, col, s * 0.42)
			ci.draw_circle(c + Vector2(s * 0.28, s * 0.55), s * 0.3, col)
			ci.draw_circle(c + Vector2(-s * 0.55, -s * 0.28), s * 0.3, col)
		"log":
			for k in 3:
				var hc := c + Vector2((k - 1) * s * 0.62, -s * 0.2 + (0 if k == 1 else s * 0.1))
				ci.draw_circle(hc, s * 0.26, col)
				ci.draw_arc(hc + Vector2(0, s * 0.62), s * 0.36, PI, TAU, 12, col, s * 0.28)
		"hangup":
			ci.draw_arc(c + Vector2(0, s * 0.7), s * 0.95, deg_to_rad(215), deg_to_rad(325), 18, RED, s * 0.42)
			ci.draw_circle(c + Vector2(-s * 0.8, s * 0.2), s * 0.3, RED)
			ci.draw_circle(c + Vector2(s * 0.8, s * 0.2), s * 0.3, RED)
		"stop":
			ci.draw_rect(Rect2(c - Vector2(s * 0.6, s * 0.6), Vector2(s * 1.2, s * 1.2)), col)
		"form":   # two arrows chasing each other: ship <-> mech
			ci.draw_arc(c, s * 0.8, deg_to_rad(200), deg_to_rad(340), 16, col, 3.0, true)
			ci.draw_arc(c, s * 0.8, deg_to_rad(20), deg_to_rad(160), 16, col, 3.0, true)
			var a1 := c + Vector2(cos(deg_to_rad(340)), sin(deg_to_rad(340))) * s * 0.8
			var a2 := c + Vector2(cos(deg_to_rad(160)), sin(deg_to_rad(160))) * s * 0.8
			ci.draw_colored_polygon(PackedVector2Array([a1 + Vector2(-s * 0.35, -s * 0.1), a1 + Vector2(s * 0.25, -s * 0.05), a1 + Vector2(0, s * 0.4)]), col)
			ci.draw_colored_polygon(PackedVector2Array([a2 + Vector2(s * 0.35, s * 0.1), a2 + Vector2(-s * 0.25, s * 0.05), a2 + Vector2(0, -s * 0.4)]), col)
		"zoom":   # v1.7z: a scope reticle with a plus
			ci.draw_arc(c, s * 0.7, 0, TAU, 28, col, 3.0, true)
			for k in 4:
				var ang2 := k * PI / 2.0
				ci.draw_line(c + Vector2(cos(ang2), sin(ang2)) * s * 0.35, c + Vector2(cos(ang2), sin(ang2)) * s * 0.95, col, 2.5)
			ci.draw_circle(c, s * 0.1, col)
		"kill":
			ci.draw_circle(c, s * 0.55, col, false, 3.0)
			for k in 4:
				var ang := k * PI / 2.0
				ci.draw_line(c + Vector2(cos(ang), sin(ang)) * s * 0.55, c + Vector2(cos(ang), sin(ang)) * s * 0.9, col, 3.0)
			ci.draw_line(c + Vector2(-s, -s * 0.9), c + Vector2(s, s * 0.9), RED, 3.0)
		"thrust":
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -s), c + Vector2(s * 0.55, -s * 0.1), c + Vector2(s * 0.6, s * 0.45), c + Vector2(0, s * 0.95), c + Vector2(-s * 0.6, s * 0.45), c + Vector2(-s * 0.4, -s * 0.2)]), ORANGE)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -s * 0.3), c + Vector2(s * 0.3, s * 0.3), c + Vector2(0, s * 0.8), c + Vector2(-s * 0.3, s * 0.3)]), YELLOW)

## v1.5o SPECIAL button: locked until the hull is down to half (then critical); held while locked on.
func _special_button() -> void:
	var st: String = space.special_state
	var ready: String = space.special_ready()
	var sub := "HOLD"
	var cd := 0.0
	if st == "charging":   # v1.9c: hold to charge (missile locks build), let go to turn and fire
		var full: int = space.special_full()
		sub = "FULL · LET GO" if space.special_locks >= full else "CHARGE %d/%d" % [space.special_locks, full]
		cd = 1.0 - space.special_charge()
	elif st != "idle": sub = "FIRING"
	elif ready != "": sub = "LIGHTNING"   # v6.9: the electric storm
	elif ready == "": sub = "TAP · STICK"   # v1.9l (owner): until it arms, a tap is an evasive move (stick picks which)
	elif ready == "crit": sub = "CRITICAL · HOLD"
	var armed := ready != "" or st != "idle"
	var evade: bool = not armed and GS.form != "mech"
	pass   # (v8.3: the console draws SUPER)

## v7.5 (owner's UI sheet): the octagon-cut square frame for the action buttons: a thin inner line, a bright tab on top.
func _tech_square(f: Rect2, fill: Color, edge: Color, on: bool) -> void:
	var c := minf(f.size.x, f.size.y) * 0.16
	var pts := PackedVector2Array([f.position + Vector2(c, 0), Vector2(f.end.x - c, f.position.y), Vector2(f.end.x, f.position.y + c),
		Vector2(f.end.x, f.end.y - c), Vector2(f.end.x - c, f.end.y), Vector2(f.position.x + c, f.end.y), Vector2(f.position.x, f.end.y - c), Vector2(f.position.x, f.position.y + c)])
	draw_colored_polygon(pts, fill)
	draw_polyline(pts + PackedVector2Array([pts[0]]), edge, 3.0 if on else 2.0, true)
	var g := f.grow(-5.0)
	var c2 := c * 0.7
	var inner := PackedVector2Array([g.position + Vector2(c2, 0), Vector2(g.end.x - c2, g.position.y), Vector2(g.end.x, g.position.y + c2),
		Vector2(g.end.x, g.end.y - c2), Vector2(g.end.x - c2, g.end.y), Vector2(g.position.x + c2, g.end.y), Vector2(g.position.x, g.end.y - c2), Vector2(g.position.x, g.position.y + c2), g.position + Vector2(c2, 0)])
	draw_polyline(inner, Color(edge, 0.3), 1.0, true)
	draw_rect(Rect2(f.position.x + f.size.x * 0.3, f.position.y - 1.0, f.size.x * 0.4, 3.0), Color(edge, 0.95))

## v7.5 (owner's UI sheet): alert panels at the top: yellow WARNING when a missile is locked on you, red DANGER when
## the hull is critical. A cut frame, a title tab with ///, an icon box on the left and a strip of segments.
func _alerts() -> void:
	if space == null or not space.controls or space.player == null: return
	var list: Array = []
	var hk: float = GS.hull / maxf(GS.max_hull(), 1.0)
	if hk < 0.25: list.append(["DANGER", "Hull critical. Repair or get out.", RED, "danger", hk / 0.25])
	var inbound := 0
	for m in space.enemy_missiles:
		if not m.get("lost", false) and is_instance_valid(m["node"]): inbound += 1
	if inbound > 0 or space.missile_warn >= 0.0:
		var ln := "Missile lock. Evade!" if inbound <= 1 else "Missile lock: %d inbound. Evade!" % inbound
		if space.missile_warn >= 0.0: ln = "Missile %d m: %s" % [int(space.missile_warn), "BOOST SIDEWAYS NOW" if space.missile_warn < Data.DODGE_RANGE else "turn sideways"]
		list.append(["WARNING", ln, GOLD, "warning", 1.0])
	var y := 112.0
	for a in list:
		_alert_panel(Rect2(S.x * 0.5 - 170.0, y, 340.0, 62.0), a[0], a[1], a[2], a[3], a[4])
		y += 80.0

func _alert_panel(r: Rect2, title: String, line: String, col: Color, icon: String, level: float) -> void:
	var blink := fmod(t, 0.7) < 0.45
	var c := 12.0
	var pts := PackedVector2Array([r.position + Vector2(c, 0), Vector2(r.end.x - c, r.position.y), Vector2(r.end.x, r.position.y + c),
		Vector2(r.end.x, r.end.y - c), Vector2(r.end.x - c, r.end.y), Vector2(r.position.x + c, r.end.y), Vector2(r.position.x, r.end.y - c), Vector2(r.position.x, r.position.y + c)])
	draw_colored_polygon(pts, Color(0.02, 0.06, 0.1, 0.9))
	draw_polyline(pts + PackedVector2Array([pts[0]]), Color(col, 0.95 if blink else 0.6), 2.0, true)
	# title tab with ///
	var tx := r.position.x + 64.0
	var tab := PackedVector2Array([Vector2(tx, r.position.y - 14), Vector2(tx + 168, r.position.y - 14), Vector2(tx + 182, r.position.y + 8), Vector2(tx - 14, r.position.y + 8)])
	draw_colored_polygon(tab, col)
	_text(Vector2(tx + 4, r.position.y + 3), title, 15, Color(0.05, 0.05, 0.08), HORIZONTAL_ALIGNMENT_LEFT, 120)
	for k in 3: draw_line(Vector2(tx + 140 + k * 8, r.position.y + 4), Vector2(tx + 147 + k * 8, r.position.y - 10), Color(0.05, 0.05, 0.08), 3.0)
	# icon box
	var ib := Rect2(r.position + Vector2(8, 10), Vector2(46, 44))
	draw_rect(ib, Color(col, 0.12))
	draw_rect(ib, Color(col, 0.7), false, 1.5)
	var ic := ib.get_center()
	if icon == "warning":
		draw_polyline(PackedVector2Array([ic + Vector2(0, -15), ic + Vector2(16, 13), ic + Vector2(-16, 13), ic + Vector2(0, -15)]), col, 3.0, true)
		draw_line(ic + Vector2(0, -5), ic + Vector2(0, 4), col, 3.0)
		draw_circle(ic + Vector2(0, 9), 2.0, col)
	else:
		draw_arc(ic, 15, 0, TAU, 32, col, 2.5, true)
		for k in 3:
			var a0 := -PI / 2 + k * TAU / 3.0 - 0.45
			var fan := PackedVector2Array([ic])
			for j in 7: fan.append(ic + Vector2.from_angle(a0 + j * 0.15) * 12.0)
			draw_colored_polygon(fan, col)
		draw_circle(ic, 3.5, Color(0.02, 0.06, 0.1))
	_text(Vector2(r.position.x + 64, r.position.y + 34), line, 14, WHITE, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 74)
	for k in 8:   # the segment strip
		var sr := Rect2(r.position.x + 64 + k * 16, r.end.y - 14, 12, 6)
		if (k + 1) / 8.0 <= maxf(level, 0.13): draw_rect(sr, col)
		else: draw_rect(sr, Color(col, 0.6), false, 1.0)

## v7.5 (owner): the super meter. A slanted-stripe bar that fills while you fight (hits you land and take); the orb at
## its end pulses gold when full: tap it for the lightning storm. Until then a tap is an evasive move.
func _super_meter(armed: bool) -> void:
	var g := dash_geo()
	var r: Rect2 = g["super"]
	var oc: Vector2 = g["orb_c"]
	var orr: float = g["orb_r"]
	var k: float = clampf(GS.super_charge, 0.0, 1.0)
	var pulse := 0.5 + 0.5 * sin(t * 6.0)
	var col := GOLD if armed else CYAN
	_dash_frame(Rect2(r.position - Vector2(6, 4), r.size + Vector2(12, 8)), Color(col, 0.8))
	var n := 22
	var sw := r.size.x / n
	var sk := r.size.y * 0.55
	for i in n:
		var x := r.position.x + i * sw
		var lit := (i + 1) / float(n) <= k + 0.001
		var c2 := Color(GOLD.lerp(WHITE, pulse * 0.4), 1.0) if armed else (Color(0.3, 0.75, 1.0, 0.95) if lit else Color(0.1, 0.18, 0.26, 0.8))
		draw_colored_polygon(PackedVector2Array([Vector2(x + sk, r.position.y), Vector2(x + sw - 2.0 + sk, r.position.y), Vector2(x + sw - 2.0, r.end.y), Vector2(x, r.end.y)]), c2)
	draw_line(Vector2(r.end.x + 6.0, oc.y), oc - Vector2(orr, 0), Color(col, 0.8), 2.0)
	draw_circle(oc, orr + 3.0, Color(0.01, 0.05, 0.1, 0.9))
	if armed:
		draw_circle(oc, orr + 4.0 + pulse * 6.0, Color(GOLD, 0.25 * (1.0 - pulse)))
		draw_circle(oc, orr - 3.0, Color(GOLD.darkened(0.2), 0.55 + 0.35 * pulse))
	draw_arc(oc, orr, -PI / 2, -PI / 2 + TAU * k, 40, Color(col, 1.0), 3.5, true)
	draw_arc(oc, orr, 0, TAU, 40, Color(col, 0.35), 1.5, true)
	_icon("special", oc, orr * 0.5, WHITE if armed else Color(CYAN_HI, 0.8))

func _draw_special() -> void:
	if space == null: return
	var st: String = space.special_state
	if st == "charging" and is_instance_valid(space.special_target):
		var cam := get_viewport().get_camera_3d()
		var p: Vector3 = space.special_target.global_position
		if cam and not cam.is_position_behind(p):
			var c := cam.unproject_position(p)
			var k: float = space.special_charge()
			var rr := lerpf(70.0, 30.0, k)
			draw_arc(c, rr, -PI / 2, -PI / 2 + TAU * k, 48, GOLD, 4.0, true)
			for i in 4:
				var a := i * PI / 2 + t * 2.0
				draw_line(c + Vector2(cos(a), sin(a)) * (rr + 6), c + Vector2(cos(a), sin(a)) * (rr + 18), Color(GOLD, 0.9), 3.0)
			_text(c + Vector2(-130, rr + 34), ("%d MISSILE%s · LET GO TO FIRE" % [space.special_locks, "" if space.special_locks == 1 else "S"]) if space.special_locks > 0 else "CHARGING", 15, GOLD, HORIZONTAL_ALIGNMENT_CENTER, 260)
	if st != "cutin": return
	# the cut-in: a slanted band across the middle, the pilot large on it, "SPECIAL ATTACK"; bars and buttons stay visible
	var k := clampf(space.special_t / Data.SPECIAL_CUTIN_TIME, 0.0, 1.0)
	var slide := clampf(k * 5.0, 0.0, 1.0) * (1.0 - clampf((k - 0.85) * 6.7, 0.0, 1.0))
	var h := S.y * 0.34
	var y := S.y * 0.5 - h * 0.5
	var sk := h * 0.35
	var x0 := lerpf(-S.x, 0.0, slide)
	var band := PackedVector2Array([Vector2(x0 + sk, y), Vector2(x0 + S.x + sk, y), Vector2(x0 + S.x - sk, y + h), Vector2(x0 - sk, y + h)])
	draw_colored_polygon(band, Color(0.02, 0.05, 0.12, 0.82 * slide))
	draw_polyline(PackedVector2Array([band[0], band[1]]), Color(GOLD, slide), 4.0)
	draw_polyline(PackedVector2Array([band[3], band[2]]), Color(GOLD, slide), 4.0)
	for i in 6:   # speed lines
		var ly := y + h * (0.15 + i * 0.14)
		var lx := fmod(t * 1400.0 + i * 260.0, S.x + 400.0) - 200.0
		draw_line(Vector2(lx, ly), Vector2(lx + 180, ly), Color(1, 1, 1, 0.25 * slide), 2.0)
	# v1.5q (owner): the character's picture big in the middle of the screen, framed, the words under it
	var fsz := S.y * 0.46 * (0.85 + 0.15 * slide)
	var face_r := Rect2(Vector2(S.x * 0.5 - fsz * 0.5, S.y * 0.40 - fsz * 0.5), Vector2(fsz, fsz))
	draw_rect(face_r.grow(8), Color(0.02, 0.05, 0.12, 0.92 * slide))
	var tex: Texture2D = _face_tex(Data.PLAYER_PILOT_FACE, "normal") if Data.PLAYER_PILOT_FACE != "" else null
	if tex: draw_texture_rect(tex, face_r, false, Color(1, 1, 1, slide))
	else:   # no picture: a helmeted silhouette
		var fc := face_r.get_center()
		var fs := face_r.size.x * 0.32
		draw_circle(fc + Vector2(0, -fs * 0.2), fs, Color(0.1, 0.16, 0.26, slide))
		draw_colored_polygon(PackedVector2Array([fc + Vector2(-fs * 0.75, -fs * 0.3), fc + Vector2(fs * 0.75, -fs * 0.3), fc + Vector2(fs * 0.55, fs * 0.05), fc + Vector2(-fs * 0.55, fs * 0.05)]), Color(0.45, 0.85, 1.0, 0.9 * slide))
	draw_rect(face_r.grow(8), Color(GOLD, slide), false, 4.0)
	var crit: bool = space.special_which == "crit"
	_text(Vector2(0, face_r.end.y + 46), "SPECIAL ATTACK", 44, Color(GOLD, slide), HORIZONTAL_ALIGNMENT_CENTER, S.x)
	_text(Vector2(0, face_r.end.y + 72), "LAST STAND" if crit else "LOCK CONFIRMED", 22, Color(RED if crit else CYAN, slide), HORIZONTAL_ALIGNMENT_CENTER, S.x)

## One big corner button: raised face, icon, label, optional count badge and cooldown ring.
func _corner(id: String, label: String, icon: String, col: Color, active := false, badge := "", cd := 0.0, locked := false, sub := "") -> void:
	if not buttons.has(id): return
	if space != null and space.cloaked and not (id in ["cloak", "view", "kill"]): locked = true   # (v11.25: ENGINE KILL works cloaked)   # v10.6 (owner): cloaked, every tool is locked
	var r: Rect2 = buttons[id]
	var down := held.has(id) or float(flash.get(id, 0.0)) > 0.3
	var on := down or active
	var f := Rect2(r.position + (Vector2(0, 3) if down else Vector2.ZERO), r.size)
	_tech_square(f, Color(col.darkened(0.45), 0.92) if on else Color(0.02, 0.08, 0.15, 0.88), Color(col, 1.0) if on else Color(col, 0.8), on)
	var small := f.size.x < 92.0   # v7.6 (owner: clean and tight): console buttons show an icon and a name only
	if small: sub = ""
	_icon(icon, f.position + Vector2(f.size.x * 0.5, f.size.y * (0.36 if small and label.length() > 9 and label.find(" ") > 0 else 0.42)), f.size.x * 0.19, col.lightened(0.25) if icon != "tractor" else col)
	var fs := clampi(int(f.size.x * 0.145), 10, 15)
	if small and label.length() > 9 and label.find(" ") > 0:   # v7.7: SHIELD REPAIR / HULL REPAIR on two lines
		var sp := label.find(" ")
		_text(Vector2(f.position.x, f.end.y - 9 - fs), label.substr(0, sp), fs, WHITE, HORIZONTAL_ALIGNMENT_CENTER, f.size.x)
		_text(Vector2(f.position.x, f.end.y - 7), label.substr(sp + 1), fs, WHITE, HORIZONTAL_ALIGNMENT_CENTER, f.size.x)
	else: _text(Vector2(f.position.x, f.end.y - (22 if sub != "" else 9)), label, fs, WHITE, HORIZONTAL_ALIGNMENT_CENTER, f.size.x)
	if sub != "": _text(Vector2(f.position.x, f.end.y - 7), sub, 11, Color(col.lightened(0.35), 0.95), HORIZONTAL_ALIGNMENT_CENTER, f.size.x)
	if badge != "":
		var bc := f.position + Vector2(f.size.x - 17, 17)
		var empty := badge == "0" or badge == "00"
		draw_circle(bc, 14, RED if empty else Color(0.02, 0.07, 0.14))
		draw_arc(bc, 14, 0, TAU, 24, Color(col, 0.9), 2.0, true)
		_text(bc + Vector2(-14, 6), badge, 15, WHITE, HORIZONTAL_ALIGNMENT_CENTER, 28)
	if cd > 0.0:
		draw_arc(f.get_center(), f.size.x * 0.46, -PI / 2, -PI / 2 + TAU * (1.0 - cd), 40, Color(WHITE, 0.8), 3.0, true)
	if locked:
		draw_rect(f, Color(0, 0, 0, 0.62))
		_text(Vector2(f.position.x, f.get_center().y + 6), "LOCKED", 14, GOLD, HORIZONTAL_ALIGNMENT_CENTER, f.size.x)

## v1.8y (owner): the planet map: the sectors (with their land), every base (tap one = fly there), you, and the job.
func planet_map_rect() -> Rect2:
	if fmap_full():   # v13.382 (owner: "one universal look"): the ship map fills the screen like the system map (a call keeps its window on the right)
		var right := S.x - 12.0
		if not slots["r"].is_empty(): right = side_rect("r").position.x - 8.0
		return Rect2(12, 12, right - 12.0, S.y - 24.0)
	var side := minf(S.y - 40.0, S.x * 0.62)
	return Rect2(S.x * 0.5 - side * 0.5, S.y * 0.5 - side * 0.5, side, side)

func _pmap_point(mr: Rect2, t: int, x: float, z: float) -> Vector2:
	var g := Surface.grid(space.planet_id)
	var inner := Rect2(mr.position + Vector2(10, 52), mr.size - Vector2(20, 62))
	var cell := inner.size / float(g)
	return inner.position + Vector2((t % g) + (x + Surface.EDGE) / Surface.TILE, (t / g) + (z + Surface.EDGE) / Surface.TILE) * cell

## v12.0: a picture of the planet's land for the map (heights shaded, water blue), made once per planet.
var _land_tex := {}
func _pmap_land(pid: String) -> Texture2D:
	if _land_tex.has(pid): return _land_tex[pid]
	var g := Surface.grid(pid)
	var res := clampi(48 * g, 64, 160)
	var img := Image.create(res, res, false, Image.FORMAT_RGB8)
	var span := float(g) * Surface.TILE
	for y in res:
		for x in res:
			var gx := -Surface.EDGE + (x + 0.5) / res * span
			var gz := -Surface.EDGE + (y + 0.5) / res * span
			var sm: Array = Surface.sample(pid, gx, gz)
			var hgt: float = float(sm[0])
			var c: Color = sm[1] if sm[1] is Color else Color(0.5, 0.45, 0.35)
			if hgt <= 0.5: c = Color(0.12, 0.3, 0.55)
			else: c = c.darkened(0.45).lightened(clampf(hgt / 900.0, 0.0, 0.45))
			img.set_pixel(x, y, c)
	var tex := ImageTexture.create_from_image(img)
	_land_tex[pid] = tex
	return tex

## v12.0 (owner: a map inside the dungeons, fog of war): the areas you have walked through, the doorways onward
## (dim), you, and where the job is (the core, then the exit) once you have seen it.
## v12.19: the decks a deck plan has, top first.
func deck_list() -> Array:
	var seen := {}
	for k in Boarding.ROOMS:
		if not bool(Boarding.ROOMS[k]["hex"]): seen[Boarding.deck_name(float(Boarding.ROOMS[k]["y"][0]))] = true
	return Boarding.deck_names().filter(func(n): return seen.has(n))

func shown_deck() -> String:
	if map_deck != "" and deck_list().has(map_deck): return map_deck
	return Boarding.deck_name(Boarding.floor_at(space.player.global_position))

func _dungeon_map(mr: Rect2) -> void:
	if Boarding.INFO.has("plan_map") and str(Boarding.INFO.get("plan_tex", "")) != "":
		_fleet_map(mr)
		return
	# v12.18 (owner, deck-plan pictures): a glowing blue blueprint of the decks on a starfield: the areas you have been in
	# fill in, the ways on show as outlines, guards' rooms get a green marker, the core red, the way out gold.
	draw_rect(mr.grow(-2), Color(0.01, 0.035, 0.09))
	_box(mr, Color(0.01, 0.04, 0.1, 1.0), Color(CYAN, 0.8), 12, 2)
	var bg := mr.grow(-3)
	for i in 6:   # a soft nebula wash
		var cpt := bg.position + Vector2(bg.size.x * (0.2 + 0.13 * i), bg.size.y * (0.35 + 0.25 * sin(i * 1.7)))
		draw_circle(cpt, bg.size.y * (0.22 + 0.04 * (i % 3)), Color(0.08, 0.2, 0.42, 0.10))
	for i in 70:   # stars
		var sp := bg.position + Vector2(fposmod(i * 97.13, 1.0) * 0.0 + fposmod(i * 0.6180339 * 977.0, bg.size.x), fposmod(i * 0.41421 * 613.0, bg.size.y))
		draw_circle(sp, 1.0 + float(i % 3) * 0.4, Color(0.75, 0.88, 1.0, 0.35 + 0.1 * (i % 4)))
	_text(mr.position + Vector2(18, 34), str(space.board.get("ship", space.board.get("name", "INSIDE"))).to_upper(), 22, WHITE)
	_text(mr.position + Vector2(18, 54), ("DECK PLAN  ·  %s" % ("STATION" if Boarding.KIND in ["station", "hub"] else ("SHIP" if Boarding.KIND == "ship" else "FACILITY"))), 12, Color(CYAN_HI, 0.8))
	_pill("pmap_close", "CLOSE", false, CYAN)
	var R: Dictionary = Boarding.ROOMS
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for k in R:
		var r: Array = R[k]["r"]
		lo = Vector2(minf(lo.x, float(r[0])), minf(lo.y, float(r[2])))
		hi = Vector2(maxf(hi.x, float(r[1])), maxf(hi.y, float(r[3])))
	var inner := Rect2(mr.position + Vector2(18, 66), mr.size - Vector2(36, 120))
	var span := hi - lo
	var k2 := minf(inner.size.x / maxf(span.x, 1.0), inner.size.y / maxf(span.y, 1.0))
	var o := inner.position + (inner.size - span * k2) * 0.5
	var to_map := func(x: float, z: float) -> Vector2: return o + (Vector2(x, z) - lo) * k2
	var seen: Dictionary = space.board.get("seen", {})
	var near := {}
	for a in seen:
		for b in R:
			if not seen.has(b) and not Boarding.joint(str(a), str(b)).is_empty(): near[b] = true
	var labels: Array = []
	var cyan_fill := Color(0.12, 0.5, 0.68, 0.5)
	var cyan_line := Color(0.45, 0.92, 1.0, 0.95)
	var deck := shown_deck()
	var dks := deck_list()
	for i in dks.size():
		if buttons.has("pmap_deck%d" % i): _pill("pmap_deck%d" % i, str(dks[i]).replace(" DECK", ""), dks[i] == deck, CYAN, "DECK")
	_text(mr.position + Vector2(260, 54), deck, 12, Color(0.3, 0.95, 0.5, 0.9))
	var stairs: Array = []
	for pass_i in 2:   # corridors first, halls on top
		for k in R:
			var tun: bool = bool(R[k].get("hex", false)) and not R[k].has("shape")
			if (pass_i == 0) != tun: continue
			if not (seen.has(k) or near.has(k)): continue
			var y0 := float(R[k]["y"][0])
			var y1 := float(R[k]["y"][1])
			var on_deck: bool = Boarding.deck_name(y0) == deck or Boarding.deck_name(y1) == deck
			var r: Array = R[k]["r"]
			var a2: Vector2 = to_map.call(float(r[0]), float(r[2]))
			var b2: Vector2 = to_map.call(float(r[1]), float(r[3]))
			var rr := Rect2(a2, b2 - a2)
			var poly := _deck_shape(rr, str(R[k].get("shape", "rect")) if not tun else "rect")
			var wo := Boarding.outline(k) if not tun else PackedVector2Array()
			if not wo.is_empty():
				poly = PackedVector2Array()
				for wp in wo: poly.append(to_map.call(wp.x, wp.y))
			if tun and not is_equal_approx(y0, y1) and on_deck: stairs.append([rr.get_center(), str(R[k]["axis"]), y1 > y0, Boarding.deck_name(y0) == deck])
			if not on_deck:   # another deck: a faint ghost under this one
				draw_polyline(poly + PackedVector2Array([poly[0]]), Color(cyan_line, 0.13), 1.0, true)
				continue
			if seen.has(k):
				draw_colored_polygon(poly, cyan_fill if not tun else Color(0.1, 0.42, 0.58, 0.55))
				draw_polyline(poly + PackedVector2Array([poly[0]]), cyan_line, 1.6 if not tun else 1.0, true)
				if str(R[k].get("shape", "")) == "ring":
					draw_arc(rr.get_center(), minf(rr.size.x, rr.size.y) * 0.22, 0, TAU, 28, cyan_line, 1.4, true)
				if not tun and rr.size.x > 46.0:
					labels.append([rr, str(R[k]["label"])])
				if not tun and int(R[k].get("guards", 0)) > 0:   # a green marker where guards were posted
					var gp := rr.get_center() + Vector2(0, 6)
					draw_rect(Rect2(gp - Vector2(5, 5), Vector2(10, 10)), Color(0.2, 0.95, 0.45, 0.85))
					draw_rect(Rect2(gp - Vector2(5, 5), Vector2(10, 10)), Color(0.05, 0.3, 0.1), false, 1.0)
			else:
				draw_polyline(poly + PackedVector2Array([poly[0]]), Color(cyan_line, 0.32), 1.0, true)
	for st in stairs:   # ramps to another deck: rungs and an arrow the way it goes
		var sc: Vector2 = st[0]
		var along := Vector2(1, 0) if st[1] == "x" else Vector2(0, 1)
		var acr := Vector2(-along.y, along.x)
		for j in 4: draw_line(sc + along * (j - 1.5) * 4.0 - acr * 6.0, sc + along * (j - 1.5) * 4.0 + acr * 6.0, Color(1, 1, 1, 0.85), 1.4)
		var goes_up: bool = st[2] if st[3] else not st[2]
		_text(sc + acr * 10.0 + Vector2(-20, 4), "UP" if goes_up else "DOWN", 9, Color(0.3, 0.95, 0.5, 0.95), HORIZONTAL_ALIGNMENT_CENTER, 40)
	labels.sort_custom(func(a, b): return a[0].get_center().x < b[0].get_center().x)
	var last_y := {}   # rooms side by side take turns, label above / below, so names never run together
	for li in labels.size():
		var lr: Rect2 = labels[li][0]
		var row := int(lr.get_center().y / 8.0)
		var up: bool = not bool(last_y.get(row, false))
		last_y[row] = up
		var ly := lr.position.y - 4.0 if up else lr.end.y + 11.0
		_text(Vector2(lr.get_center().x - 60, ly), labels[li][1], 9, Color(0.85, 0.97, 1.0, 0.95), HORIZONTAL_ALIGNMENT_CENTER, 120)
	var hubk: bool = Boarding.KIND == "hub"   # v12.49: the breakout station: no reactor; the lockdown console instead
	var core: Vector3 = space.board.get("console", Vector3.INF) if hubk else Boarding.CORE_AT
	if hubk and core != Vector3.INF and Boarding.deck_name(core.y) == deck:
		var cp2: Vector2 = to_map.call(core.x, core.z)
		draw_circle(cp2, 7.0, Color(1.0, 0.75, 0.2))
		_text(cp2 + Vector2(10, 5), "CONSOLE", 12, Color(1.0, 0.8, 0.35))
	elif not hubk and seen.has(Boarding.room_at(core)) and Boarding.deck_name(core.y) == deck:
		var cp: Vector2 = to_map.call(core.x, core.z)
		draw_circle(cp, 7.0, Color(1.0, 0.4, 0.3))
		_text(cp + Vector2(10, 5), "CORE", 12, Color(1.0, 0.55, 0.45))
	if (str(space.board.get("phase", "")) == "escape" or hubk) and R.has("sbay"):
		var sr: Array = R["sbay"]["r"]
		var xp: Vector2 = to_map.call(float(sr[1]), (float(sr[2]) + float(sr[3])) * 0.5)
		draw_colored_polygon(PackedVector2Array([xp + Vector2(0, -8), xp + Vector2(10, 0), xp + Vector2(0, 8)]), GOLD)
		_text(xp + Vector2(-34, -12), "EXIT", 12, GOLD)
	var pp: Vector3 = space.player.global_position
	var yv: Vector2 = to_map.call(pp.x, pp.z)
	var f3: Vector3 = -space.player.global_basis.z
	var f2 := Vector2(f3.x, f3.z).normalized()
	if f2 == Vector2.ZERO: f2 = Vector2.UP
	var sd := Vector2(-f2.y, f2.x)
	if Boarding.deck_name(Boarding.floor_at(pp)) == deck: draw_colored_polygon(PackedVector2Array([yv + f2 * 11.0, yv - f2 * 6.0 + sd * 6.0, yv - f2 * 6.0 - sd * 6.0]), CYAN_HI)
	# legend (bottom right, like a deck plan's key)
	var lg := Rect2(mr.end - Vector2(196, 130), Vector2(180, 62))
	draw_rect(lg, Color(0.02, 0.07, 0.14, 0.9))
	draw_rect(lg, Color(cyan_line, 0.6), false, 1.0)
	draw_rect(Rect2(lg.position + Vector2(10, 10), Vector2(9, 9)), Color(0.2, 0.95, 0.45, 0.85))
	_text(lg.position + Vector2(26, 19), "GUARDS POSTED", 10, Color(1, 1, 1, 0.8))
	draw_circle(lg.position + Vector2(14, 33), 5.0, Color(1.0, 0.75, 0.2) if hubk else Color(1.0, 0.4, 0.3))
	_text(lg.position + Vector2(26, 37), "LOCKDOWN CONSOLE" if hubk else "REACTOR CORE", 10, Color(1, 1, 1, 0.8))
	draw_colored_polygon(PackedVector2Array([lg.position + Vector2(10, 46), lg.position + Vector2(19, 50), lg.position + Vector2(10, 54)]), CYAN_HI)
	_text(lg.position + Vector2(26, 55), "YOU", 10, Color(1, 1, 1, 0.8))
	_text(Vector2(mr.position.x, mr.end.y - 10), "Explored decks fill in as you go. Outlines: ways on you haven't taken.", 12, Color(1, 1, 1, 0.6), HORIZONTAL_ALIGNMENT_CENTER, mr.size.x - 200)

## A deck-plan room's outline on the map, by its shape.
func _deck_shape(rr: Rect2, shape: String) -> PackedVector2Array:
	var c := rr.get_center()
	var h := rr.size * 0.5
	match shape:
		"oct", "ring":
			var pts := PackedVector2Array()
			var n := 8 if shape == "oct" else 24
			for i in n:
				var a := TAU * (i + 0.5) / n
				pts.append(c + Vector2(cos(a) * h.x, sin(a) * h.y) * (1.08 if shape == "oct" else 1.0))
			return pts
		"hex":
			var pts2 := PackedVector2Array()
			for i in 6:
				var a2 := TAU * i / 6.0
				pts2.append(c + Vector2(cos(a2) * h.x, sin(a2) * h.y))
			return pts2
		"cross":
			var t := h * 0.45
			return PackedVector2Array([c + Vector2(-t.x, -h.y), c + Vector2(t.x, -h.y), c + Vector2(t.x, -t.y), c + Vector2(h.x, -t.y), c + Vector2(h.x, t.y), c + Vector2(t.x, t.y),
				c + Vector2(t.x, h.y), c + Vector2(-t.x, h.y), c + Vector2(-t.x, t.y), c + Vector2(-h.x, t.y), c + Vector2(-h.x, -t.y), c + Vector2(-t.x, -t.y)])
	var cut := minf(h.x, h.y) * 0.22   # chamfered corners, like ship decks
	return PackedVector2Array([rr.position + Vector2(cut, 0), Vector2(rr.end.x - cut, rr.position.y), Vector2(rr.end.x, rr.position.y + cut), Vector2(rr.end.x, rr.end.y - cut),
		Vector2(rr.end.x - cut, rr.end.y), Vector2(rr.position.x + cut, rr.end.y), Vector2(rr.position.x, rr.end.y - cut), Vector2(rr.position.x, rr.position.y + cut)])

## v12.59 (owner: "each rival and alliance has its own team colours: give them their two colours, a colour with the
## stroke"): a marker filled with the side's main colour, ringed in its second (a hexagon for a facility, a circle for
## a dock), a thin white rim so dark colours still read on the land
func _fac_marker(at: Vector2, fac: String, kind: String, on: bool, r: float) -> void:
	var d: Dictionary = Factions.def(fac)
	var c1: Color = d.get("primary_color", Color(0.6, 0.6, 0.6))
	var c2: Color = d.get("secondary_color", Color(0.15, 0.15, 0.15))
	if on: c1 = GOLD
	var pts := PackedVector2Array()
	var n := 6 if kind == "facility" else 20
	for k in n + 1: pts.append(at + Vector2(cos(TAU * k / n), sin(TAU * k / n)) * r)
	var fill := pts.duplicate()
	fill.remove_at(n)
	draw_colored_polygon(fill, c1)
	draw_polyline(pts, c2, maxf(2.0, r * 0.45))
	var rim := PackedVector2Array()
	for k in n + 1: rim.append(at + Vector2(cos(TAU * k / n), sin(TAU * k / n)) * (r + r * 0.32))
	draw_polyline(rim, Color(1, 1, 1, 0.75), 1.2)

## ALLY (the world's own side), RIVAL (its rival), ENEMY (anyone else hostile), and the colour to say it in.
func _fac_tag(fac: String, sides: Array) -> Array:
	if fac == "": return ["", WHITE]
	if not sides.is_empty() and fac == str(sides[0]): return ["ALLY", GREEN]
	if sides.size() > 1 and fac == str(sides[1]): return ["RIVAL", Color(1.0, 0.6, 0.25)]
	return ["ENEMY", Color(1.0, 0.35, 0.3)]

## v12.59: the job's points on this world for the map (see Missions.planet_job_points)
func pmap_job_points() -> Array: return Missions.planet_job_points(space)

func _planet_map() -> void:
	var mr := planet_map_rect()
	if space.boarding:
		_dungeon_map(mr)
		return
	var pid: String = space.planet_id
	var g := Surface.grid(pid)
	_box(mr, Color(0.01, 0.05, 0.1, 0.94), Color(CYAN, 0.8), 12, 2)
	_text(mr.position + Vector2(14, 32), "%s  ·  PLANET MAP" % str(Surface.PLANETS[pid]["name"]).to_upper(), 20, WHITE)
	var inner := Rect2(mr.position + Vector2(10, 52), mr.size - Vector2(20, 62))
	var cell := inner.size / float(g)
	var land := _pmap_land(pid)   # v12.0 (owner: "shouldn't it show the areas"): the real land, shaded by height
	if land != null: draw_texture_rect(land, inner, false)
	for t2 in g * g:
		var cr := Rect2(inner.position + Vector2(t2 % g, t2 / g) * cell, cell)
		var b: Dictionary = Surface.biome(pid, t2)
		if land == null: draw_rect(cr.grow(-2), Color((b.get("horizon", Color(0.3, 0.4, 0.5)) as Color).darkened(0.55), 0.9))
		else: draw_rect(cr.grow(-1), Color(1, 1, 1, 0.25), false, 1.0)
		if t2 == space.tile: draw_rect(cr.grow(-2), Color(CYAN, 0.9), false, 2.0)
		_text(cr.position + Vector2(6, 18), "%s%d %s" % ["ABCDEFG"[t2 / g], t2 % g + 1, str(b.get("name", "")).to_upper()], 12, Color(1, 1, 1, 0.75))
	# v13.515 (owner: "naming the cities"): each city, town and colony by name, a capital with a star
	for ct in CityPlan.city_tiles(pid):
		var cnm := CityPlan.city_name(pid, int(ct))
		var crr := CityPlan.rect(pid, int(ct))
		if cnm == "" or crr.size == Vector2i.ZERO: continue
		var cc := Vector2(-Surface.EDGE, -Surface.EDGE) + (Vector2(crr.position) + Vector2(crr.size) * 0.5) * Data.BLOCK_REGION
		var cp := _pmap_point(mr, int(ct), cc.x, cc.y)
		var capt := CityPlan.is_capital(pid, int(ct))
		for k in 3:   # a little skyline mark
			draw_rect(Rect2(cp + Vector2(-7 + k * 5, -(6 + (k % 2) * 4 + (3 if capt else 0))), Vector2(4, 6 + (k % 2) * 4 + (3 if capt else 0))), Color(1, 0.93, 0.75, 0.95))
		_text(cp + Vector2(-90, 16), ("★ " if capt else "") + cnm, 12 if capt else 11, Color(1, 0.93, 0.75) if capt else Color(1, 1, 1, 0.85), HORIZONTAL_ALIGNMENT_CENTER, 180)
	var sides: Array = Surface.planet_sides(pid, Surface.PLANETS[pid])
	var seen_fac: Array = []
	var spots: Array = space.base_spots()   # v12.59 (owner): every side in its own two colours (fill + stroke), ALLY / RIVAL / ENEMY
	for i in spots.size():
		var bp := _pmap_point(mr, int(spots[i]["tile"]), float(spots[i]["x"]), float(spots[i]["z"]))
		var on: bool = held.has("pmap_b%d" % i) or (not space.surf_goal.is_empty() and str(space.surf_goal.get("name", "")) == str(spots[i]["name"]))
		var bf := str(spots[i].get("faction", ""))
		if bf != "" and not seen_fac.has(bf): seen_fac.append(bf)
		_fac_marker(bp, bf, "dock", on, 11.0)
		_text(bp + Vector2(-80, 30), str(spots[i]["name"]), 12, WHITE, HORIZONTAL_ALIGNMENT_CENTER, 160)
		var btag := _fac_tag(bf, sides)
		_text(bp + Vector2(-80, 44), btag[0], 10, btag[1], HORIZONTAL_ALIGNMENT_CENTER, 160)
	var fsp: Array = space.facility_spots()   # v12.0: the facilities (bases and bunker entrances), with their level
	for i in fsp.size():
		var fp := _pmap_point(mr, int(fsp[i]["tile"]), float(fsp[i]["x"]), float(fsp[i]["z"]))
		var ff := str(fsp[i].get("faction", ""))
		if ff != "" and not seen_fac.has(ff): seen_fac.append(ff)
		var fon: bool = held.has("pmap_f%d" % i) or (not space.surf_goal.is_empty() and str(space.surf_goal.get("name", "")) == str(fsp[i]["name"]))
		_fac_marker(fp, ff, "facility", fon, 11.0)
		var tag := _fac_tag(ff, sides)
		_text(fp + Vector2(-90, 26), "%s  L%d" % [str(fsp[i]["name"]), int(fsp[i].get("difficulty", 1))], 12, WHITE, HORIZONTAL_ALIGNMENT_CENTER, 180)
		_text(fp + Vector2(-90, 40), tag[0], 10, tag[1], HORIZONTAL_ALIGNMENT_CENTER, 180)
	# v12.59 (owner: "planet missions need to be like the space ones: waypoints and where to go"): the job's points,
	# numbered, the route from you to the next one; tap it and the autopilot flies you there
	var jobs := pmap_job_points()
	var pp0: Vector3 = space.player.global_position
	var prev := _pmap_point(mr, space.tile, pp0.x, pp0.z)
	for j in jobs.size():
		var jp: Dictionary = jobs[j]
		var jv := _pmap_point(mr, int(jp["tile"]), float(jp["x"]), float(jp["z"]))
		var cur: bool = bool(jp["current"])
		if bool(jp["done"]):
			draw_circle(jv, 6.0, Color(0.6, 0.6, 0.6, 0.6))
			continue
		var segs := int(prev.distance_to(jv) / 10.0)
		for k in segs:   # a dashed course line
			if k % 2 == 0: draw_line(prev.lerp(jv, float(k) / segs), prev.lerp(jv, float(k + 1) / segs), Color(GOLD, 0.85 if cur else 0.45), 2.0)
		prev = jv
		var pr: float = 11.0 + (2.0 * sin(t * 5.0) if cur else 0.0)
		draw_colored_polygon(PackedVector2Array([jv + Vector2(0, -pr), jv + Vector2(pr, 0), jv + Vector2(0, pr), jv + Vector2(-pr, 0)]), GOLD if cur else Color(GOLD, 0.55))
		draw_polyline(PackedVector2Array([jv + Vector2(0, -pr - 3), jv + Vector2(pr + 3, 0), jv + Vector2(0, pr + 3), jv + Vector2(-pr - 3, 0), jv + Vector2(0, -pr - 3)]), Color(0.1, 0.06, 0, 0.9), 2.0)
		_text(jv + Vector2(-6, 5), str(j + 1), 12, Color(0.1, 0.06, 0))
		_text(jv + Vector2(14, 5), str(jp["label"]), 13, GOLD)
		if cur and held.has("pmap_job"): draw_arc(jv, pr + 8.0, 0, TAU, 24, WHITE, 2.0)
	if not GS.mission.is_empty() and jobs.is_empty() and str(GS.mission.get("planet", "")) == pid and not Missions.on_land(GS.mission):
		_text(Vector2(mr.position.x, mr.position.y + 70), "JOB: %s  —  up in ORBIT: launch from a dock" % str(GS.mission.get("title", "")), 13, GOLD, HORIZONTAL_ALIGNMENT_CENTER, mr.size.x)
	# the key: each side's colours on this world
	if not seen_fac.is_empty():
		var lg := Rect2(mr.end - Vector2(210, 70 + 20 * seen_fac.size()), Vector2(196, 14 + 20 * seen_fac.size()))
		draw_rect(lg, Color(0.02, 0.07, 0.14, 0.88))
		draw_rect(lg, Color(CYAN, 0.6), false, 1.0)
		for k in seen_fac.size():
			var tg := _fac_tag(str(seen_fac[k]), sides)
			_fac_marker(lg.position + Vector2(16, 17 + 20 * k), str(seen_fac[k]), "dock", false, 6.0)
			_text(lg.position + Vector2(30, 22 + 20 * k), str(Factions.def(str(seen_fac[k])).get("display_name", seen_fac[k])).to_upper(), 11, WHITE)
			_text(lg.position + Vector2(110, 22 + 20 * k), tg[0], 11, tg[1], HORIZONTAL_ALIGNMENT_RIGHT, 78)
	var pp: Vector3 = space.player.global_position   # you: an arrow the way you face
	var yv := _pmap_point(mr, space.tile, pp.x, pp.z)
	var f3: Vector3 = -space.player.global_basis.z
	var f2 := Vector2(f3.x, f3.z).normalized()
	if f2 == Vector2.ZERO: f2 = Vector2.UP
	var sd := Vector2(-f2.y, f2.x)
	draw_colored_polygon(PackedVector2Array([yv + f2 * 12.0, yv - f2 * 7.0 + sd * 7.0, yv - f2 * 7.0 - sd * 7.0]), CYAN_HI)
	_text(Vector2(mr.position.x, mr.end.y - 8), "Tap a base, a facility or the JOB point to fly there.", 12, Color(1, 1, 1, 0.6), HORIZONTAL_ALIGNMENT_CENTER, mr.size.x)
	_pill("pmap_wild", "WILDLIFE TEST", space.wild_park, CYAN)   # v12.44: every animal round you here (tap again: off)
	_pill("pmap_close", "CLOSE", false, CYAN)   # v12.43 (owner: "no close button"): drawn last, over the land picture

## v1.8q: a spare button: the frame, a small padlock, its name if it has one.

func _padlocked(id: String, label: String) -> void:
	if not buttons.has(id): return
	var r: Rect2 = buttons[id]
	var down := held.has(id)
	var f := Rect2(r.position + (Vector2(0, 4) if down else Vector2.ZERO), r.size)
	_box(f, Color(0.03, 0.07, 0.12, 0.8), Color(0.5, 0.6, 0.7, 0.55), 14, 2)
	var c := f.position + Vector2(f.size.x * 0.5, f.size.y * (0.42 if label != "" else 0.5))
	var s := f.size.x * 0.13
	var col := Color(0.75, 0.82, 0.9, 0.85)
	draw_arc(c + Vector2(0, -s * 0.5), s * 0.62, PI, TAU, 14, col, 3.0, true)
	draw_rect(Rect2(c + Vector2(-s, -s * 0.5), Vector2(s * 2.0, s * 1.5)), col)
	draw_circle(c + Vector2(0, s * 0.2), s * 0.22, Color(0.03, 0.07, 0.12))
	if label != "": _text(Vector2(f.position.x, f.end.y - 11), label, 14, Color(1, 1, 1, 0.7), HORIZONTAL_ALIGNMENT_CENTER, f.size.x)

## Freelancer-style status: segmented colour bars, no numbers. Shield blue, hull green→yellow→red, energy gold.
## v7.0 (owner mockup): COMMS sits above the aim stick, on the right.
func comms_rect() -> Rect2:
	var h := _home("aim")
	return Rect2(h.x - 70, h.y - stick_r - 62, 140, 42)

## v7.0 (owner): weapons and abilities pop up only when you fight. They show while hostiles are engaging you, or when
## you open them (WEAPONS); otherwise only the flight row (engine, stop, thrust, warp) stays on screen.
var weapons_open := false
var weapons_pinned := false   # (the route test keeps every button up)
const COMBAT_IDS := []   # (v7.6: the rest live on the console; v7.8 owner: TRACTOR always shows)   # (v7.5: SPECIAL is the super meter on the dash)
func weapons_shown() -> bool:
	return weapons_pinned or weapons_open or (space != null and is_instance_valid(space.player) and space.hostiles_engaged() > 0)

func _status_bars(at := Rect2(), pct := false) -> void:
	var w := clampf(S.x - (8 + _block_w() + 14) * 2 - 60, 220.0, 420.0)
	var x := S.x * 0.5 - w * 0.5 + 16
	var y0 := 6.0
	if at != Rect2():   # v6.9: drawn on the dash
		w = at.size.x - 44.0
		x = at.position.x + 38.0
		y0 = at.position.y
	var rows := [["shield", GS.shield / GS.max_shield(), Color(0.35, 0.7, 1.0)],
		["hull", GS.hull / GS.max_hull(), _hull_col(GS.hull / GS.max_hull())],
		["energy", GS.energy / Data.ENERGY_MAX, YELLOW]]
	_box(Rect2(x - 38, y0, w + 44, 66), Color(0.01, 0.05, 0.1, 0.72), Color(CYAN, 0.45), 10, 1)
	# (v1.8q, owner: the round green ship picture beside the bars is gone; the hull bar already shows left / core / right)
	for k in 3:
		var y := y0 + 6.0 + k * 20.0
		var v: float = clampf(rows[k][1], 0.0, 1.0)
		var col: Color = rows[k][2]
		var low := v < 0.25 and k < 2 and fmod(t, 0.6) < 0.3
		_icon(rows[k][0], Vector2(x - 18, y + 7), 7.0, RED if low else col)
		if pct: _text(Vector2(x + w - 40, y + 13), "%d%%" % int(round(v * 100.0)), 12, WHITE, HORIZONTAL_ALIGNMENT_RIGHT, 40)
		if k == 1:
			_three_part(Rect2(Vector2(x, y + 2), Vector2(w - (52 if pct else 8), 11)), GS.wing_l / GS.wing_max(), v, GS.wing_r / GS.wing_max(), low)
			continue
		var segs := 20
		var sw := (w - (52 if pct else 8)) / segs
		for i in segs:
			var fill := clampf(v * segs - i, 0.0, 1.0)
			var sr := Rect2(Vector2(x + i * sw, y + 2), Vector2(sw - 2, 11))
			draw_rect(sr, Color(col, 0.14))
			if fill > 0.0: draw_rect(Rect2(sr.position, Vector2(sr.size.x * fill, sr.size.y)), RED if low else col)

func _square(id: String, label: String, active := false, col := CYAN, sub := "") -> void:
	if not buttons.has(id): return
	var r: Rect2 = buttons[id]
	var on := held.has(id) or active
	_box(r, Color(col, 0.32) if on else PANEL, Color(col, 0.95) if on else EDGE, 10, 2)
	_icon(id, r.position + Vector2(r.size.x * 0.5, 28), 15.0, col if id != "hangup" else RED)
	_text(Vector2(r.position.x, r.end.y - (20 if sub != "" else 10)), label, 15, WHITE, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	if sub != "": _text(Vector2(r.position.x, r.end.y - 5), sub, 10, Color(col.lightened(0.3), 0.95), HORIZONTAL_ALIGNMENT_CENTER, r.size.x)

func _pill(id: String, label: String, active := false, col := CYAN, sub := "") -> void:
	if not buttons.has(id): return
	var r: Rect2 = buttons[id]
	if id in ["dock", "lane", "jump", "land", "launch"]:   # v11.1 (owner): just the word, small
		_prompt_btn(r, label, col, held.has(id))
		return
	var on := held.has(id) or active
	_box(r, Color(col, 0.35) if on else PANEL, Color(col, 0.95 if on else 0.65), 10, 2)
	var y := r.size.y * 0.5 + (6.0 if sub == "" else 0.0)
	_text(r.position + Vector2(0, y), label, 16, WHITE, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	if sub != "": _text(r.position + Vector2(0, y + 15), sub, 11, Color(col.lightened(0.2), 0.95), HORIZONTAL_ALIGNMENT_CENTER, r.size.x)

func _prompt_btn(r: Rect2, txt: String, col: Color, on: bool) -> void:
	var pulse := 0.5 + 0.5 * sin(t * 4.0)
	_box(r.grow(3.0 + 2.0 * pulse), Color(0, 0, 0, 0), Color(col, 0.25 + 0.35 * pulse), 13, 2)
	_box(r, Color(col.darkened(0.55), 0.95 if on else 0.82), Color(col, 1.0), 11, 3)
	_text(Vector2(r.position.x, r.get_center().y + 8.0), txt, 22 if txt.length() <= 6 else 16, WHITE, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)

func _prompt_pill(r: Rect2, txt: String, col: Color, on: bool) -> void:
	var c := r.size.y * 0.5
	var pts := PackedVector2Array([r.position + Vector2(c, 0), Vector2(r.end.x - c, r.position.y), Vector2(r.end.x, r.position.y + c),
		Vector2(r.end.x - c, r.end.y), Vector2(r.position.x + c, r.end.y), Vector2(r.position.x, r.position.y + c)])
	draw_colored_polygon(pts, Color(col.darkened(0.7), 0.85 if on else 0.7))
	draw_polyline(pts + PackedVector2Array([pts[0]]), Color(col, 0.95), 2.0, true)
	var pulse := 0.5 + 0.5 * sin(t * 4.0)
	for sgn in [-1.0, 1.0]:
		for k in 2:
			var x: float = (r.position.x - 10.0 - k * 10.0) if sgn < 0 else (r.end.x + 10.0 + k * 10.0)
			var cy := r.position.y + c
			draw_polyline(PackedVector2Array([Vector2(x - sgn * -6.0, cy - 9), Vector2(x + sgn * 4.0, cy), Vector2(x - sgn * -6.0, cy + 9)]), Color(col, 0.5 + 0.5 * pulse), 2.5, true)
	_text(Vector2(r.position.x, r.position.y + c + 6), txt.to_upper(), 16, WHITE, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)

func _stick(which: String, label: String) -> void:
	# v7.6 (owner's mockup): a thick ring in four glowing segments round a thin inner ring, a diamond for the knob
	var active := owners.values().has(which)
	var c: Vector2 = origins.get(which, _home(which))
	var v := move_vec if which == "move" else aim_vec
	draw_stick(self, c, stick_r, v, active)

## v11.1 (owner: "anything that's using the old analog stick, replace it with the new one"): the flight stick look,
## shared by every screen that has sticks (the station rooms too).
static func draw_stick(ci: CanvasItem, c: Vector2, R: float, v: Vector2, active: bool) -> void:
	ci.draw_circle(c, R, Color(0.01, 0.06, 0.12, 0.45 if active else 0.3))
	for k in 4:
		var a0 := k * TAU / 4.0 - PI / 4.0 + 0.12
		ci.draw_arc(c, R - 4.0, a0, a0 + TAU / 4.0 - 0.24, 24, Color(CYAN, 0.95 if active else 0.75), 7.0, true)
		ci.draw_arc(c, R + 4.0, a0 + 0.3, a0 + TAU / 4.0 - 0.54, 16, Color(CYAN, 0.35), 2.0, true)
	ci.draw_arc(c, R * 0.66, 0, TAU, 56, Color(CYAN, 0.5), 2.0, true)
	var knob := c + v * R * 0.55
	var d := R * 0.34
	var dia := PackedVector2Array([knob + Vector2(0, -d), knob + Vector2(d, 0), knob + Vector2(0, d), knob + Vector2(-d, 0)])
	ci.draw_colored_polygon(dia, Color(0.2, 0.55, 0.85, 0.75 if active else 0.55))
	ci.draw_polyline(dia + PackedVector2Array([dia[0]]), Color(CYAN_HI, 0.95), 3.0, true)
	var d2 := d * 0.62
	ci.draw_polyline(PackedVector2Array([knob + Vector2(0, -d2), knob + Vector2(d2, 0), knob + Vector2(0, d2), knob + Vector2(-d2, 0), knob + Vector2(0, -d2)]), Color(WHITE, 0.4), 1.5, true)

## v12.15: the SWORD's locks: a cyan diamond on each locked target, with how many hits it will take.
func _sword_locks() -> void:
	if space.sword_locks.is_empty(): return
	var seen := {}
	for e in space.sword_locks:
		if not is_instance_valid(e["node"]): continue
		seen[e] = int(seen.get(e, 0)) + 1
	for e in seen:
		var sp = _screen((e["node"] as Node3D).global_position)
		if sp == null: continue
		var c: Vector2 = sp
		var r := 26.0 + 3.0 * sin(t * 10.0)
		draw_polyline(PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0), c + Vector2(0, -r)]), Color(0.5, 0.95, 1.0), 3.0, true)
		_text(c + Vector2(r + 4, -r * 0.4), "x%d" % int(seen[e]), 16, Color(0.6, 0.97, 1.0))

func _screen(p3: Vector3) -> Variant:
	var cam: Camera3D = space.cam
	if cam.is_position_behind(p3): return null
	return cam.unproject_position(p3)

# ---------------------------------------------------------------- cockpit frame
var _cockpit_tex: Texture2D
const COCKPIT_PATH := "res://assets/cockpit/cockpit_b.png"
## The owner's cockpit art (cockpit pack): glass keyed out so space shows through. 1280 x 720, scaled to cover the
## screen and anchored to the bottom so the dashboard always shows.
## Scaled up 1.3x and pushed down so the dashboard sits low and you see more space; the spare margin lets the
## cockpit slide the opposite way when you look around (free-look), without showing its edges.
const COCKPIT_SCALE := 1.3
func cockpit_rect() -> Rect2:
	var sc := maxf(S.x / 1280.0, S.y / 720.0) * COCKPIT_SCALE
	var sz := Vector2(1280.0, 720.0) * sc
	var base := Vector2((S.x - sz.x) * 0.5, S.y - 4.0 - sz.y * 0.82)   # centre dash screen's bottom edge on the screen bottom
	var lk: Vector2 = space.look if space else Vector2.ZERO
	var mx := (sz.x - S.x) * 0.5 * 0.85
	base += Vector2(-lk.x * mx, clampf(-lk.y * 70.0, -40.0, maxf(0.0, -base.y)))
	return Rect2(base, sz)

## v1.7z: the scope view: a dark armoured frame round a clear window, cyan corner brackets and side lights, a reticle.
func _scope() -> void:
	var w := Rect2(S * Vector2(0.21, 0.17), S * Vector2(0.58, 0.66))
	var dark := Color(0.03, 0.04, 0.05, 0.96)
	draw_rect(Rect2(0, 0, S.x, w.position.y), dark)
	draw_rect(Rect2(0, w.end.y, S.x, S.y - w.end.y), dark)
	draw_rect(Rect2(0, w.position.y, w.position.x, w.size.y), dark)
	draw_rect(Rect2(w.end.x, w.position.y, S.x - w.end.x, w.size.y), dark)
	draw_rect(w.grow(10), Color(0.16, 0.17, 0.19), false, 14.0)
	draw_rect(w.grow(3), Color(0.08, 0.09, 0.1), false, 4.0)
	var c := CYAN
	var L := minf(w.size.x, w.size.y) * 0.16
	for corner in [w.position, Vector2(w.end.x, w.position.y), w.end, Vector2(w.position.x, w.end.y)]:
		var sx := 1.0 if corner.x < w.get_center().x else -1.0
		var sy := 1.0 if corner.y < w.get_center().y else -1.0
		var p0: Vector2 = corner + Vector2(sx, sy) * 18.0
		draw_line(p0, p0 + Vector2(sx * L, 0), c, 4.0)
		draw_line(p0, p0 + Vector2(0, sy * L), c, 4.0)
	for side in [-1.0, 1.0]:   # glowing side lights
		var x: float = w.position.x - 24.0 if side < 0.0 else w.end.x + 16.0
		draw_rect(Rect2(x, w.get_center().y - w.size.y * 0.18, 8, w.size.y * 0.36), Color(c, 0.85))
	var m := w.get_center()
	var r := minf(w.size.x, w.size.y) * 0.13
	draw_arc(m, r, 0, TAU, 40, c, 3.0, true)
	for k in 4:
		var d := Vector2.RIGHT.rotated(k * PI / 2.0)
		draw_line(m + d * r * 0.45, m + d * r * 1.9, c, 2.5)
	draw_circle(m, 4.0, c, false, 2.0)

func cockpit_texture() -> Texture2D:
	if GS.form == "mech": return null   # v1.7z: the mech's first-person view has no ship cockpit around it
	if _cockpit_tex == null and ResourceLoader.exists(COCKPIT_PATH): _cockpit_tex = load(COCKPIT_PATH)
	return _cockpit_tex

func _cockpit() -> void:
	var tex := cockpit_texture()
	if tex:
		var cr := cockpit_rect()
		var mod := Color.WHITE
		if space != null and (space.cloaked or space.cloak_zap > 0.0):   # v11.49 (owner): cloaked, the cockpit is see-through glass too
			var z: float = clampf(space.cloak_zap / maxf(0.01, Data.CLOAK_ZAP), 0.0, 1.0)
			var fl := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.05)
			var a: float = Data.CLOAK_COCKPIT_ALPHA if space.cloaked else 1.0
			mod = Color(0.62 + 0.38 * z * fl, 0.85 + 0.15 * z * fl, 1.0, lerpf(a, 1.0, z * 0.5))
		draw_texture_rect(tex, cr, false, mod)
		_cockpit_instruments(cr)
		return
	_cockpit_old()

## Cockpit-view instruments: the centre dash screen becomes the radar; heading tape, SPD and ALT/RNG bars and a
## ring reticle on the glass (like the owner's concept).
func _cockpit_instruments(cr: Rect2) -> void:
	var scr := Rect2(cr.position + cr.size * Vector2(0.433, 0.66), cr.size * Vector2(0.136, 0.155))
	_radar(scr.get_center(), minf(scr.size.x, scr.size.y) * 0.46, false)
	var c := S * 0.5
	var col := Color(0.55, 0.88, 1.0, 0.9)
	# heading tape
	var hdg := fposmod(rad_to_deg(-space.yaw), 360.0)
	var ty := c.y - 98.0   # between the DOCK / WARP GATE button and the reticle
	var span := 40.0
	var px := 260.0 / span
	draw_line(Vector2(c.x - 130, ty + 8), Vector2(c.x + 130, ty + 8), Color(col, 0.6), 1.5)
	var start := int(floor((hdg - span * 0.5) / 5.0)) * 5
	for k in range(start, int(hdg + span * 0.5) + 1, 5):
		var x := c.x + (k - hdg) * px
		if absf(x - c.x) > 130.0: continue
		var big := k % 10 == 0
		draw_line(Vector2(x, ty + 8), Vector2(x, ty + (0.0 if big else 4.0)), col, 1.5)
		if big and absf(x - c.x) > 18.0: _text(Vector2(x - 20, ty - 4), "%03d" % posmod(k, 360), 11, col, HORIZONTAL_ALIGNMENT_CENTER, 40)
	_box(Rect2(c.x - 24, ty - 18, 48, 20), Color(0.02, 0.08, 0.16, 0.8), col, 4, 1)
	_text(Vector2(c.x - 24, ty - 3), "%03d" % int(hdg), 13, WHITE, HORIZONTAL_ALIGNMENT_CENTER, 48)
	draw_colored_polygon(PackedVector2Array([Vector2(c.x - 5, ty + 10), Vector2(c.x + 5, ty + 10), Vector2(c.x, ty + 16)]), col)
	# speed (left) and altitude / range (right) bars
	var top_speed: float = float(GS.ship()["speed"]) * Data.THRUST_MULT
	_cockpit_bar(Vector2(c.x - 170, c.y), "SPD", "%d m/s" % int(space.speed_now), clampf(space.speed_now / top_speed, 0.0, 1.0), col, true)
	var right_lbl := "RNG"
	var right_val := "—"
	var right_k := 0.0
	if space.surface_mode:
		right_lbl = "ALT"
		right_val = "%d m" % int(space.altitude)
		right_k = clampf(space.altitude / Surface.CEILING, 0.0, 1.0)
	elif space.target and is_instance_valid(space.target):
		var dd: float = space.distance_to(space.target)
		right_val = _dist(dd)
		right_k = clampf(dd / 3000.0, 0.0, 1.0)
	_cockpit_bar(Vector2(c.x + 170, c.y), right_lbl, right_val, right_k, col, false)

func _cockpit_bar(p: Vector2, lbl: String, val: String, k: float, col: Color, left: bool) -> void:
	var h := 150.0
	var r := Rect2(p - Vector2(4, h * 0.5), Vector2(8, h))
	draw_rect(r, Color(col, 0.18))
	draw_rect(Rect2(Vector2(r.position.x, r.end.y - h * k), Vector2(8, h * k)), col)
	for i in 6: draw_line(Vector2(r.position.x - 4, r.position.y + i * h / 5.0), Vector2(r.end.x + 4, r.position.y + i * h / 5.0), Color(col, 0.6), 1)
	var tx := r.position.x - 92 if left else r.end.x + 10
	_text(Vector2(tx, p.y - 8), lbl, 12, col, HORIZONTAL_ALIGNMENT_RIGHT if left else HORIZONTAL_ALIGNMENT_LEFT, 82)
	_text(Vector2(tx, p.y + 14), val, 17, WHITE, HORIZONTAL_ALIGNMENT_RIGHT if left else HORIZONTAL_ALIGNMENT_LEFT, 82)

func _cockpit_old() -> void:
	var w := S.x
	var h := S.y
	var shell := Color(0.5, 0.54, 0.6)
	var shell_lt := Color(0.72, 0.75, 0.8)
	var metal := Color(0.13, 0.15, 0.2)
	var orange := Color(1.0, 0.62, 0.2)
	for side in [-1.0, 1.0]:
		var x0: float = w * 0.5 + side * (w * 0.5 - col_w - 8)
		draw_colored_polygon(PackedVector2Array([Vector2(x0, 0), Vector2(x0 - side * 26, 0), Vector2(x0 - side * w * 0.1, h * 0.62), Vector2(x0 - side * w * 0.06, h * 0.64), Vector2(x0, h * 0.3)]), shell)
		draw_line(Vector2(x0 - side * 16, h * 0.02), Vector2(x0 - side * w * 0.085, h * 0.6), Color(orange, 0.95), 4)
	var top := h * 0.66
	draw_colored_polygon(PackedVector2Array([Vector2(col_w, h * 0.72), Vector2(w * 0.3, top), Vector2(w * 0.7, top), Vector2(w - col_w, h * 0.72), Vector2(w - col_w, h), Vector2(col_w, h)]), shell_lt)
	draw_colored_polygon(PackedVector2Array([Vector2(col_w + 20, h * 0.76), Vector2(w * 0.32, top + 18), Vector2(w * 0.68, top + 18), Vector2(w - col_w - 20, h * 0.76), Vector2(w - col_w - 20, h), Vector2(col_w + 20, h)]), metal)
	for side in [-1.0, 1.0]:
		for k in 3:
			var cx: float = w * 0.5 + side * (w * 0.12 + k * w * 0.07)
			draw_colored_polygon(PackedVector2Array([Vector2(cx - 26, top + 30 + k * 6), Vector2(cx + 26, top + 26 + k * 6), Vector2(cx + 22, top + 42 + k * 6), Vector2(cx - 30, top + 46 + k * 6)]), Color(0.2, 0.6, 1.0, 0.85) if k != 1 else Color(orange, 0.9))

# ---------------------------------------------------------------- main draw
func _draw() -> void:
	_stealth_radar()   # v13.144
	if space == null or not is_instance_valid(space.player): return
	_layout()
	_objective_button()
	var cam: Camera3D = space.cam
	var cockpit := GS.view == "cockpit"
	if space.zoomed: _scope()   # v1.7z: looking down the rifle's scope (under everything else)
	if space.underwater: draw_rect(Rect2(Vector2.ZERO, S), Color(Data.UNDERWATER_TINT, Data.UNDERWATER_TINT.a * (0.85 + 0.15 * sin(t * 1.7))))   # v1.8j: light through water
	if space.in_nebula > 0.0:
		var lit: float = space.beacon_lit   # v1.4r: a light beacon lights the cloud: the haze thins and warms near the lamp
		draw_rect(Rect2(Vector2.ZERO, S), Color(space.nebula_tint.lerp(Data.BEACON_LIGHT_COLOR, lit * 0.6), Data.NEBULA_HUD_TINT * space.in_nebula * (1.0 - Data.BEACON_HAZE_CLEAR * lit)))   # (v1.9s: real fog does most of it now)
		if space.nebula_flash > 0.01: draw_rect(Rect2(Vector2.ZERO, S), Color(0.85, 0.92, 1.0, 0.22 * space.nebula_flash))   # lightning in the cloud
	if space.screen_flash > 0.01: draw_rect(Rect2(Vector2.ZERO, S), Color(1.0, 0.93, 0.8, space.screen_flash))   # v6.7: a big blast close by
	if space.sun_surface:   # on a star: everything is seen through a hot yellow haze (your heat shield, if you have one)
		draw_rect(Rect2(Vector2.ZERO, S), Color(1.0, 0.82, 0.25, 0.16 + 0.04 * sin(t * 3.1)))
	if space.sun_flare > 0.01:   # sun bloom: washes the view out the closer and more head-on you fly at it
		var sc: Color = (space.sys["star"] as Color).lerp(Color.WHITE, 0.55)
		draw_rect(Rect2(Vector2.ZERO, S), Color(sc, minf(0.92, space.sun_flare * 0.95)))
	for n in ([] if dock_down else [space.station, space.planet, space.gate]):   # (v10.6: pushed down, no labels)
		if not n.visible and (n.get_meta("kind", "") != "station" or bool(space.sys["station"].get("hidden_hub", false))): continue   # (v12.3: no marker for a hidden hub)
		if n.get_meta("kind", "") == "none": continue
		var pos: Vector3 = space.dock_point(n) if n != space.gate else n.global_position
		var sp = _screen(pos)
		var col := GOLD if n == space.gate else GREEN
		if sp != null and Rect2(Vector2(col_w, 0), Vector2(S.x - col_w * 2, S.y)).has_point(sp):
			_type_icon(sp, contact_type(n), Color(col, 0.9), 8.0)   # v11.89 (was a plain diamond)
			_text(sp + Vector2(20, 6), "%s  %s" % [n.name, _dist(space.distance_to(n))], 14, Color(col, 0.95))
	# v1.5a: the mission waypoint: a gold marker with what it is and how far, and an arrow at the screen edge when it is out of view
	var mw: Dictionary = {} if dock_down else space.mission_waypoint()
	if not mw.is_empty():
		var mnode: Node3D = mw["node"]
		var view := Rect2(Vector2(col_w + 30, 40), Vector2(S.x - col_w * 2 - 60, S.y - 80))
		var msp = _screen(mnode.global_position)
		if msp != null and view.has_point(msp):
			draw_colored_polygon(PackedVector2Array([msp + Vector2(0, -14), msp + Vector2(12, 0), msp + Vector2(0, 14), msp + Vector2(-12, 0)]), Color(GOLD, 0.25))
			draw_polyline(PackedVector2Array([msp + Vector2(0, -14), msp + Vector2(12, 0), msp + Vector2(0, 14), msp + Vector2(-12, 0), msp + Vector2(0, -14)]), GOLD, 2.5)
			_text(msp + Vector2(18, -8), "MISSION  " + _dist(space.distance_to(mnode)), 14, GOLD)
		else:
			_edge_arrow(mnode.global_position, GOLD, view, true)
	if space.on_foot and is_instance_valid(space.parked) and not dock_down:   # v13.299 (owner: "a marker to show where my ship is"): YOUR SHIP / MECH, and how far
		var pview := Rect2(Vector2(col_w + 30, 40), Vector2(S.x - col_w * 2 - 60, S.y - 80))
		var ptxt := "YOUR %s  %s" % [space.parked_name().to_upper(), _dist(space.parked_distance())]
		var psp = _screen(space.parked.global_position)
		if psp != null and pview.has_point(psp):
			draw_colored_polygon(PackedVector2Array([psp + Vector2(0, -14), psp + Vector2(12, 0), psp + Vector2(0, 14), psp + Vector2(-12, 0)]), Color(CYAN, 0.25))
			draw_polyline(PackedVector2Array([psp + Vector2(0, -14), psp + Vector2(12, 0), psp + Vector2(0, 14), psp + Vector2(-12, 0), psp + Vector2(0, -14)]), CYAN, 2.5)
			_text(psp + Vector2(18, -8), ptxt, 14, CYAN)
		else:
			_edge_arrow(space.parked.global_position, CYAN, pview, true)
	if not dock_down and is_instance_valid(space.waypoint):
		var wsp = _screen(space.waypoint.global_position)
		if wsp != null:
			draw_colored_polygon(PackedVector2Array([wsp + Vector2(0, -10), wsp + Vector2(10, 0), wsp + Vector2(0, 10), wsp + Vector2(-10, 0)]), Color(GOLD, 0.9))
			_text(wsp + Vector2(16, 6), "WAYPOINT  " + _dist(space.distance_to(space.waypoint)), 14, GOLD)
		elif space.autopilot == space.waypoint:
			_edge_arrow(space.waypoint.global_position, GOLD, Rect2(Vector2(col_w + 30, 40), Vector2(S.x - col_w * 2 - 60, S.y - 80)), true)
	for tr in ([] if dock_down else space.traffic):
		var tp0 = _screen(tr["node"].global_position)
		if tp0 != null and space.player.global_position.distance_to(tr["node"].global_position) < 900.0:
			_brackets(tp0, 18.0, Color(GREEN, 0.85))
	for al in ([] if dock_down else space.allies):   # v12.89 (owner): your alliance's ships: GREEN boxes, its battleship BLUE
		if not is_instance_valid(al["node"]): continue
		var apos = _screen(al["node"].global_position)
		if apos != null and space.player.global_position.distance_to(al["node"].global_position) < 2500.0:
			_brackets(apos, Data.SHIP_BOX * (1.4 if al.get("battleship", false) else 0.8), Color(Color(0.3, 0.6, 1.0) if al.get("battleship", false) else GREEN, 0.9))
	# off-screen hostiles: red arrows at the view edge; friendlies green
	var view := Rect2(Vector2(col_w + 30, 40), Vector2(S.x - col_w * 2 - 60, S.y - 80))
	for e in space.enemies:
		if dock_down and e["node"] != space.target: continue   # v10.6: pushed down, only your target shows
		if not space.board_known(e): continue   # v12.46: not through the walls
		_edge_arrow(e["node"].global_position, RED, view, e["node"] == space.target)
		if e["node"] == space.target: continue
		var ep = _screen(e["node"].global_position)
		var edist: float = space.player.global_position.distance_to(e["node"].global_position)
		if ep != null and view.has_point(ep):
			_brackets(ep, Data.SHIP_BOX, Color(RED if e["node"].get_meta("kind", "enemy") == "enemy" else GOLD, 0.95))   # v1.8u (owner): every ship has a lock box you can tap
			_type_icon(ep + Vector2(-Data.SHIP_BOX - 12.0, -Data.SHIP_BOX + 4.0), contact_type(e["node"]), Color(RED if e["node"].get_meta("kind", "enemy") == "enemy" else GOLD, 0.95), 6.0)   # v11.89
			for row in _lock_rows():   # v1.9r: the shared locks on this one: red pips on top, purple underneath
				var nl := _locks_on(row[0], e["node"])
				for k in nl: _lock_pip(ep + Vector2((k - (nl - 1) * 0.5) * 12.0, -Data.SHIP_BOX - 22.0 if row[1] else Data.SHIP_BOX + 9.0), row[2], true, 4.5)   # (red above its bars)
		if ep != null and view.has_point(ep) and edist < 900.0:
			_enemy_bars(ep + Vector2(-22, -30), 44.0, 4.0, e)
	for pu in space.popups:
		var pp = _screen(pu["pos"])
		if pp != null:
			var a: float = clampf(pu["life"] / 0.9, 0.0, 1.0)
			_text(pp - Vector2(110, 0), pu["text"], 18, Color(pu["col"], a), HORIZONTAL_ALIGNMENT_CENTER, 220)
	var tgt: Node3D = space.target
	if tgt and is_instance_valid(tgt):
		var tp = _screen(tgt.global_position)
		var tcol := RED if tgt.get_meta("kind", "") == "enemy" else GOLD
		if tp != null and view.has_point(tp):
			_brackets(tp, 30.0, tcol)
			_type_icon(tp + Vector2(-44.0, -24.0), contact_type(tgt), tcol, 8.0)   # v11.89 (owner): what you're locked on
			var ya: Vector2 = tp + Vector2(0, -48)   # v8.3 (owner): a yellow arrow over the one you're locked on
			draw_colored_polygon(PackedVector2Array([ya + Vector2(0, 12), ya + Vector2(-11, -6), ya + Vector2(11, -6)]), YELLOW)
			if tgt.get_meta("kind", "") == "enemy":
				var e2: Dictionary = space._enemy_entry(tgt)
				if not e2.is_empty(): _enemy_bars(tp + Vector2(-40, 38), 80.0, 7.0, e2, true)
				if not e2.is_empty():
					# The aim box (Freelancer style, v1.4l): a RED box ahead of the enemy, where your shots will meet it.
					# Put the crosshair on the box and fire. It shows for any targeted enemy on screen.
					var lp = _screen(space.lead_point(tgt))
					if lp != null and space.distance_to(tgt) < float(GS.weapon()["range"]) * Data.LEAD_BOX_RANGE:
						var on: bool = lp.distance_to(S * 0.5) < Data.LEAD_BOX_ON
						var lc := Color(1.0, 0.95, 0.3) if on else RED
						var hs: float = Data.LEAD_BOX_SIZE
						draw_line(tp, lp, Color(RED, 0.45), 1.5)
						draw_rect(Rect2(lp - Vector2(hs, hs), Vector2(hs, hs) * 2.0), Color(lc, 1.0), false, 3.0)
						draw_line(lp + Vector2(-hs * 0.45, 0), lp + Vector2(hs * 0.45, 0), lc, 2.0)
						draw_line(lp + Vector2(0, -hs * 0.45), lp + Vector2(0, hs * 0.45), lc, 2.0)
					# Job M / v1.9r: missile locks. The rack's full count as pips (filled = locks on THIS target; the shared
					# locks on other hostiles show on their own boxes): light missile RED on top, heavy PURPLE underneath.
					for row in _lock_rows():
						var item: String = row[0]
						var cap: int = mini(GS.max_locks(item), GS.slot_ammo(item))
						var on_me := _locks_on(item, tgt)
						var y: float = -46.0 if row[1] else 98.0   # (under the target's bars and their labels)
						for k in cap: _lock_pip(tp + Vector2((k - (cap - 1) * 0.5) * 16.0, y), row[2], k < on_me, 6.0)
						var all_n: int = space.lock_count(item)
						if all_n > 0: _text(tp + Vector2(-70, y - 28.0 if row[1] else y + 26.0), "%s %d/%d" % ["LOCK" if row[1] else "HEAVY", all_n, cap], 14, row[2], HORIZONTAL_ALIGNMENT_CENTER, 140)
		elif tgt.get_meta("kind", "") != "enemy":
			_edge_arrow(tgt.global_position, GOLD, view, true)
	if space.warp_state == "on":
		var cc0 := S * 0.5
		for i in 48:
			var a := i * 2.399 + t * 0.4
			var ph := fmod(i * 0.137 + t * 1.8, 1.0)
			var d0 := Vector2(cos(a), sin(a))
			var r0 := 60.0 + ph * ph * S.x * 0.6
			draw_line(cc0 + d0 * r0, cc0 + d0 * (r0 + 30 + 160 * ph), Color(0.75, 0.85, 1.0, 0.55 * ph), 1.5 + 2.0 * ph)
	if cockpit and GS.form != "mech": _cockpit()   # (v1.7z: the mech's first-person view has its own arms instead)
	# warp spool countdown and the planet warning
	if space.warp_state == "charging":
		var left := int(ceil(Data.WARP_CHARGE - space.warp_t))
		_text(Vector2(0, S.y * 0.5 - 62), str(maxi(1, left)), 60, Color(0.75, 0.85, 1.0), HORIZONTAL_ALIGNMENT_CENTER, S.x)
		_text(Vector2(0, S.y * 0.5 - 44), "WARP SPOOLING · WEAPONS LOCKED", 15, Color(0.75, 0.85, 1.0), HORIZONTAL_ALIGNMENT_CENTER, S.x)
	elif space.warp_flash > 0.0:
		_text(Vector2(0, S.y * 0.5 - 62), "WARP", 64, Color(0.85, 0.92, 1.0, minf(1.0, space.warp_flash * 2.0)), HORIZONTAL_ALIGNMENT_CENTER, S.x)
	if space.sun_hazard > 0 and fmod(t, 0.5) < 0.32:
		_text(Vector2(0, S.y * 0.5 - 132), "HEAT WARNING", 34, RED, HORIZONTAL_ALIGNMENT_CENTER, S.x)
		_text(Vector2(0, S.y * 0.5 - 100), "NO HEAT SHIELD — CLIMB OUT NOW" if space.sun_surface else "TURN AWAY FROM THE STAR", 24, RED, HORIZONTAL_ALIGNMENT_CENTER, S.x)
	elif space.sun_surface and space.heat_shielded:
		_text(Vector2(0, 182), "HEAT SHIELD HOLDING", 15, Color(1.0, 0.85, 0.4), HORIZONTAL_ALIGNMENT_CENTER, S.x)
	# (Job M's missile distance and the dodge tip: v7.6, in the WARNING panel at the top)
	if space.planet_hazard > 0 and fmod(t, 0.5) < 0.32:
		_text(Vector2(0, S.y * 0.5 - 132), "PLANETARY MASS DETECTED", 34, RED, HORIZONTAL_ALIGNMENT_CENTER, S.x)
		_text(Vector2(0, S.y * 0.5 - 100), "DROP WARP NOW", 24, RED, HORIZONTAL_ALIGNMENT_CENTER, S.x)
	# reticle (cockpit view: a wider ring with ticks and a chevron, like the concept)
	var c := S * 0.5
	var locked: bool = is_instance_valid(space.target) and space._in_fire_cone(space.target)
	var rc2 := RED if locked else WHITE
	if cockpit and cockpit_texture():
		var nose = _screen(space.player.global_position - space.player.global_basis.z * 400.0)
		if nose != null: c = nose   # the crosshair marks where the nose points, even while you look around
		var rcol := RED if locked else Color(0.6, 0.9, 1.0)
		draw_arc(c, 46, 0, TAU, 64, Color(rcol, 0.95), 2.0, true)
		draw_arc(c, 52, deg_to_rad(200), deg_to_rad(340), 32, Color(rcol, 0.5), 1.5, true)
		for d in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
			draw_line(c + d * 46, c + d * 60, Color(rcol, 0.95), 2.0)
		draw_line(c + Vector2(-110, 0), c + Vector2(-64, 0), Color(rcol, 0.5), 1.5)
		draw_line(c + Vector2(64, 0), c + Vector2(110, 0), Color(rcol, 0.5), 1.5)
		draw_polyline(PackedVector2Array([c + Vector2(-9, 64), c + Vector2(0, 74), c + Vector2(9, 64)]), rcol, 2.0)
		draw_circle(c, 3, rcol)
	else:
		draw_arc(c, 32, 0, TAU, 48, Color(rc2, 0.95), 2.5, true)
		for d in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
			draw_line(c + d * 20, c + d * 52, Color(rc2, 0.95), 2.5)
		draw_circle(c, 4, rc2)
	pass   # (v8.3 owner: the cockpit view uses the same console with the radar rings; no bars on top)
	_fl_panels()
	_alerts()
	# v7.0 (owner: what are those yellow words?): no standing hint line; the job is on the contact list. Short messages
	# still flash up, small and white, under the top prompt.
	if msg_t > 0.0: _text(Vector2(col_w, TOP_BAR_Y + TOP_BAR_H * 2.0 + 86.0), msg, 15, Color(WHITE, minf(1.0, msg_t * 2.0)), HORIZONTAL_ALIGNMENT_CENTER, S.x - col_w * 2)
	var zone := ""
	if space.boarding: zone = space.board_line()   # v11.70: where you are, what to do, the escape timer
	elif space.surface_mode: zone = "%s  ·  ALT %d m" % [Surface.tile_name(space.planet_id, space.tile), int(space.altitude)]
	elif space.in_nebula > 0.0:
		var wx: String = Data.NEBULA_WEATHER_NAME.get(space.nebula_weather(), "")
		zone = ("%s NEBULA" % space.nebula_name().to_upper()) if space.nebula_name() != "" else "NEBULA"
		zone += ("  ·  " + wx if wx != "" else "") + "  ·  SENSORS DEGRADED"   # v1.9z: the cloud's weather
	elif space.in_belt: zone = ("%s RINGS — MINE THE ROCKS" % str(Data.SYSTEMS[GS.system_id]["planet"]["name"]).to_upper()) if space.in_ring(space.player.global_position) else "%s — WATCH FOR ROCKS" % Data.SYSTEMS[GS.system_id]["asteroids"]["name"].to_upper()
	if zone != "" and not dock_down:   # (v11.70: under the flashed messages, not on them)
		var esc: bool = space.boarding and str(space.board.get("phase", "")) == "escape"
		_text(Vector2(col_w, TOP_BAR_Y + TOP_BAR_H * 2.0 + 110.0), zone, 18 if esc else 14, Color(1.0, 0.35, 0.25) if esc else CYAN_HI, HORIZONTAL_ALIGNMENT_CENTER, S.x - col_w * 2)
	# defence and special moves (right block), speed (left block)
	var sh_cd: float = space.shield_cd / Data.SHIELD_BOOST_COOLDOWN
	pass   # (v7.6 / v8.3: SHIELD and REPAIR are drawn by the console)
	_corner("tractor", "TRACTOR", "tractor", Color(0.45, 0.9, 1.0), space.tractor_t > 0.0, str(space.loot.size()) if space.loot.size() > 0 else "")
	var tf: bool = space.transform_t > 0.0
	pass   # (v8.3: TRANSFORM is drawn by the console)
	var wsub := ""
	if space.warp_state == "charging": wsub = "%d s" % int(ceil(Data.WARP_CHARGE - space.warp_t))
	elif space.warp_state == "on": wsub = "DROP OUT"
	if space.on_foot or space.escape_pilot or GS.form == "mech":   # v12.45 (owner): on foot WARP is the speed run; v13.142: in the mech too (no LOCKED)
		var rs: String = space.rush_state
		_corner("warp", "RUN", "warp", Color(0.45, 0.85, 1.0), rs != "off", "", 0.0, false, {"charging": "CHARGING", "on": "RUNNING"}.get(rs, "RUN"))
	else:
		_corner("warp", "WARP", "warp", Color(0.62, 0.55, 1.0), space.warp_state != "off", "", 0.0, GS.form == "mech", wsub)
	_special_button()   # v1.5o
	var gm: bool = space.ground_mode   # v1.8r: GROUND: gravity on, walk / land
	_corner("ground", "GROUND", "ground", GREEN, gm, "", 0.0, false, ("WALKING" if GS.form == "mech" else "LANDED") if gm and space.grounded else ("FALLING" if gm else ("WALK" if GS.form == "mech" else "LAND")))
	for lid in ["lock_a", "lock_c"]: _padlocked(lid, "")
	_corner("spare_l", "SHIELD", "shield", Color(0.4, 0.8, 1.0), space.laser_shield or space.ram_shield, "", 0.0, (space.on_foot or space.escape_pilot) and GS.form != "mech")   # v12.15 (owner): the mech's laser shield; v13.75: the ship's ram shield
	_sword_locks()
	_corner("cutter", "CUTTER", "cutter", Color(1.0, 0.6, 0.2), space.cut_a != Vector3.INF, "" if GS.has_cutter else "-")   # v13.74 (owner): ship, mech and pilot
	_corner("flash", "FLASH SKIP", "flash", Color(0.5, 0.9, 1.0), space.flash_t > 0.0, "", clampf(space.flash_cd / Data.FLASH_CD, 0.0, 1.0))   # v13.663
	_corner("sidestep", "SWORD", "sword", Color(0.55, 0.9, 1.0), space.sword_kind != "" or not space.boomers.is_empty(), str(space.sword_locks.size()) if not space.sword_locks.is_empty() else "")   # v12.15 (owner): the sword; v12.55: in the ship too (burst / evade / throw)
	pass   # (v8.3: FULL SCREEN is the SPEED readout)
	_corner("stop", "STOP", "stop", RED, space.braking or space.holding, "", 0.0, false, "STOPPED" if space.holding else "FULL STOP")
	if space.warp_state == "charging":
		var wr: Rect2 = buttons["warp"]
		draw_rect(Rect2(wr.position + Vector2(8, wr.size.y - 5), Vector2((wr.size.x - 16) * space.warp_t / Data.WARP_CHARGE, 3)), Color(0.8, 0.75, 1.0))
	# weapons (left block) and the rest of the speed row
	for k in GS.slots.size():
		var item: String = GS.slots[k]
		var it: Dictionary = Data.SLOT_ITEMS[item]
		var ammo := GS.slot_ammo(item)
		var scol := ORANGE if item == "light_missile" else (RED if item == "heavy_missile" else (Color(0.75, 0.4, 1.0) if item == "nuke" else GOLD))
		var cdk: float = (space.mine_cd / 2.5) if item == "mine" else (space.missile_cd / 1.2)
		var ssub: String = it["sub"]
		if item == "nuke": ssub = "LOCK" if space.lock_count("heavy_missile") > 0 else "STRAIGHT"
		elif item != "mine":   # Job M: how many this button fires, and the locks held right now
			var lk: int = space.lock_count(item)
			ssub = "LOCK %d/%d" % [lk, GS.max_locks(item)] if lk > 0 else "MISSILE ×%d" % GS.max_locks(item)
		var nm: String = {"light_missile": "MISSILE 1", "heavy_missile": "MISSILE 2", "mine": "MINE", "nuke": "NUKE"}.get(item, str(it["label"]))   # v7.6 (owner's names)
		_corner("slot_%d" % k, nm, it["icon"], scol, false, "%d" % ammo, cdk, space.warp_active(), ssub)
	var mech: bool = GS.form == "mech"
	_corner("thrust", "JUMP" if gm else ("BOOST" if mech else "THRUST"), "thrust", ORANGE, space.boosting, "", 0.0, false, "STICK = DASH" if mech or gm else "")
	if space.build_mode: _corner("fire", "PLACE", "guns", GOLD, false, str(GS.build_count(space.build_mat())), 0.0, false, space.build_mat().to_upper())   # v12.25: FIRE is PLACE in BUILD
	else: _corner("fire", "FIRE", "guns", RED, space.fire_lock, "", 0.0, space.warp_active() or not space.lane.is_empty(), "ON · TAP OFF" if space.fire_lock else "TAP = ON")
	_corner("kill", "ENGINE KILL", "kill", GOLD, space.engine_kill, "", 0.0, space.on_foot or space.escape_pilot, "DRIFTING" if space.engine_kill else "ENGINE")   # v13.142: the mech too
	_corner("zoom", "ZOOM", "zoom", CYAN, space.zoomed, "", 0.0, false, "SCOPE ON" if space.zoomed else "SCOPE")
	_corner("cloak", "CLOAK", "cloak", Color(0.7, 0.5, 1.0), space.cloaked)   # v8.3 (owner): fly unseen; no weapons, no warp
	_corner("view", "CHASE" if GS.view == "cockpit" else "COCKPIT", "view", CYAN, GS.view == "cockpit")
	if not fl_shown("r") and not dock_down:   # v7.3: these live in the right window; only when it's away do they float above the aim stick
		_pill("log", "COMMS", comms_mode == "roster", CYAN)
	if buttons.has("dock"): _prompt_btn(buttons["dock"], "DOCK", GREEN, held.has("dock"))
	if buttons.has("board"): _prompt_btn(buttons["board"], "INFILTRATE" if space.surface_mode and not space.boarding else "BOARD", ORANGE, held.has("board"))   # v11.60 (owner)   # v11.58 (owner): the top-centre box
	if buttons.has("eject"): _prompt_btn(buttons["eject"], "EJECT", CYAN, held.has("eject"))   # v12.39 (owner)
	if buttons.has("guard_talk"): _prompt_btn(buttons["guard_talk"], "TALK", GREEN, held.has("guard_talk"))   # v13.144
	if buttons.has("enter"): _prompt_btn(buttons["enter"], "ENTER", GREEN, held.has("enter"))
	if buttons.has("steal"): _prompt_btn(buttons["steal"], "STEAL", Color(1.0, 0.35, 0.3), held.has("steal"))   # v13.283
	if buttons.has("ride"): _prompt_btn(buttons["ride"], "RIDE BUS", GREEN, held.has("ride"))   # v13.350
	if buttons.has("get_off"): _prompt_btn(buttons["get_off"], "GET OFF", CYAN, held.has("get_off"))
	if buttons.has("call_ship"): _prompt_btn(buttons["call_ship"], ("%s COMING  %s" % [space.parked_name().to_upper(), _dist(space.parked_distance())]) if space.recall != "" else "CALL %s  %s" % [space.parked_name().to_upper(), _dist(space.parked_distance())], CYAN, held.has("call_ship") or space.recall != "")   # v13.299
	if space.on_foot and is_instance_valid(space.parked) and is_instance_valid(space.cam) and buttons.has("call_ship"):   # v13.299: a compass arrow: which way your ship is
		var cb: Rect2 = buttons["call_ship"]
		var cc := Vector2(cb.end.x + 30.0, cb.get_center().y)
		var to3: Vector3 = space.parked.global_position - space.cam.global_position
		var fw: Vector3 = -space.cam.global_basis.z
		var rt: Vector3 = space.cam.global_basis.x
		var a2 := Vector2(to3.dot(rt), -(to3.x * fw.x + to3.z * fw.z)).normalized()
		draw_circle(cc, 22.0, Color(0.02, 0.07, 0.13, 0.85))
		draw_arc(cc, 22.0, 0.0, TAU, 32, CYAN, 2.0)
		var pr2 := Vector2(-a2.y, a2.x)
		draw_colored_polygon(PackedVector2Array([cc + a2 * 16.0, cc - a2 * 9.0 + pr2 * 9.0, cc - a2 * 4.0, cc - a2 * 9.0 - pr2 * 9.0]), CYAN)
	if buttons.has("radio"): _radio_btn(buttons["radio"])   # v13.286
	if buttons.has("phone"): _phone_btn(buttons["phone"])   # v13.287
	if buttons.has("rest"): _prompt_btn(buttons["rest"], "REST", GREEN, held.has("rest"))   # v13.285: the safehouse
	if buttons.has("store_car"): _prompt_btn(buttons["store_car"], "STORE CAR", GOLD, held.has("store_car"))
	if buttons.has("take_car"): _prompt_btn(buttons["take_car"], "TAKE CAR (%d)" % GS.garage.size(), GOLD, held.has("take_car"))
	if buttons.has("form_break"): _prompt_btn(buttons["form_break"], "BREAK OFF", CYAN, held.has("form_break"))   # v13.164: out of formation
	if buttons.has("spot"): _prompt_btn(buttons["spot"], str(space.spot_near().get("label", "ENTER")), GREEN, held.has("spot"))   # v13.165: a station service
	for lid in ["lift_up", "lift_down"]:   # v13.175: a station's main lift
		if buttons.has(lid):
			var lc: Dictionary = space.lift_choice()
			var to: Array = lc.get("up" if lid == "lift_up" else "down", [])
			if not to.is_empty(): _prompt_btn(buttons[lid], "%s %s" % ["▲" if lid == "lift_up" else "▼", Boarding.deck_name(float(to[1])).replace(" DECK", "")], Color(1.0, 0.82, 0.25), held.has(lid))
	if buttons.has("lane"): _pill("lane", "LANE" if space.lane.is_empty() else "LEAVE LANE", true, CYAN)
	if buttons.has("jump"): _pill("jump", "JUMP", true, GOLD)
	if buttons.has("land"): _pill("land", "LAND", true, GREEN)
	if buttons.has("launch"): _pill("launch", "LAUNCH", true, GREEN)
	if dock_down: _down_tabs()   # v10.6 (owner): everything pushed down: just two small tabs
	else: _dashboard()   # v8.3 (owner): the console in the cockpit view too
	_top_bar_draw()   # v11.58 (owner): START · SELECT · FULL SCREEN · SPEED · GO TO · A -> B
	if pause_menu: _draw_pause()
	_stick("move", "FLIGHT")
	_stick("aim", "AIM")
	if comms_open: _comms()
	_draw_scan()   # v1.5g
	if planet_map: _planet_map()   # v1.8y
	_draw_special()   # v1.5o: lock ring + the pilot cut-in (drawn over the view, the HUD stays readable)
	if damage_flash > 0.0:
		for i in 6: draw_rect(Rect2(Vector2.ZERO, S), Color(RED, damage_flash * 0.08), false, 60.0 - i * 9.0)

func _hull_col(k: float) -> Color:
	return GREEN.lerp(YELLOW, clampf((0.75 - k) / 0.35, 0, 1)).lerp(RED, clampf((0.4 - k) / 0.3, 0, 1))

## Structural status: a circle split like a "Y" into three wedges — HULL (top, between the arms of the Y), LEFT and
## RIGHT wing (or arm, for a mech) — each green > yellow > red, dark grey when destroyed, with the silhouette on top.
func _damage_icon(c: Vector2, r: float, lk: float, ck: float, rk: float, mech := false) -> void:
	var wedges := [[-150.0, -30.0, ck, false], [90.0, 210.0, lk, true], [-30.0, 90.0, rk, true]]   # degrees, screen y down
	draw_circle(c, r + 3, Color(0.01, 0.05, 0.1, 0.85))
	for wd in wedges:
		var k: float = clampf(wd[2], 0.0, 1.0)
		var col := Color(0.25, 0.27, 0.3) if (wd[3] and k <= 0.0) else _hull_col(k)
		if not wd[3] and k <= 0.0: col = Color(0.25, 0.27, 0.3)
		var pts := PackedVector2Array([c])
		for i in 13:
			var a := deg_to_rad(lerpf(wd[0], wd[1], i / 12.0))
			pts.append(c + Vector2(cos(a), sin(a)) * r)
		draw_colored_polygon(pts, Color(col, 0.85))
	for a2 in [-150.0, -30.0, 90.0]:
		draw_line(c, c + Vector2(cos(deg_to_rad(a2)), sin(deg_to_rad(a2))) * r, Color(0.01, 0.05, 0.1), 2.5)
	draw_arc(c, r, 0, TAU, 40, Color(CYAN_HI, 0.9), 2.0, true)
	var s := r / 28.0
	var sil: PackedVector2Array
	if mech:
		sil = PackedVector2Array([Vector2(-5, -17), Vector2(5, -17), Vector2(6, -11), Vector2(16, -9), Vector2(18, 6), Vector2(12, 6), Vector2(10, -3), Vector2(7, -2),
			Vector2(8, 18), Vector2(2, 18), Vector2(0, 6), Vector2(-2, 18), Vector2(-8, 18), Vector2(-7, -2), Vector2(-10, -3), Vector2(-12, 6), Vector2(-18, 6), Vector2(-16, -9), Vector2(-6, -11)])
	else:
		sil = PackedVector2Array([Vector2(0, -19), Vector2(4, -7), Vector2(19, 6), Vector2(19, 10), Vector2(5, 7), Vector2(4, 15), Vector2(-4, 15), Vector2(-5, 7), Vector2(-19, 10), Vector2(-19, 6), Vector2(-4, -7)])
	for i in sil.size(): sil[i] = c + sil[i] * s
	sil.append(sil[0])
	draw_polyline(sil, WHITE, 2.0, true)

## [ LEFT ] [ CORE ] [ RIGHT ]: side sections are short bars at each end, the core is the long middle bar.
## A destroyed side shows as a dark red box with an X.
func _three_part(r: Rect2, lk: float, ck: float, rk: float, blink := false) -> void:
	var gap := maxf(2.0, r.size.x * 0.02)
	var sw := r.size.x * 0.2
	var parts := [[Rect2(r.position, Vector2(sw, r.size.y)), lk], [Rect2(r.position + Vector2(sw + gap, 0), Vector2(r.size.x - sw * 2 - gap * 2, r.size.y)), ck],
		[Rect2(r.position + Vector2(r.size.x - sw, 0), Vector2(sw, r.size.y)), rk]]
	for i in 3:
		var pr: Rect2 = parts[i][0]
		var k: float = clampf(parts[i][1], 0.0, 1.0)
		draw_rect(pr, Color(0, 0, 0, 0.55))
		if i != 1 and k <= 0.0:
			draw_rect(pr, Color(0.45, 0.05, 0.05, 0.9))
			draw_line(pr.position, pr.end, RED, 1.5)
			draw_line(Vector2(pr.position.x, pr.end.y), Vector2(pr.end.x, pr.position.y), RED, 1.5)
			continue
		var c := RED if (blink and i == 1) else _hull_col(k)
		draw_rect(Rect2(pr.position, Vector2(pr.size.x * k, pr.size.y)), c)

## Shield (cyan) over hull (green -> red) bars for one enemy.
func _enemy_bars(p: Vector2, w: float, h: float, e: Dictionary, labels := false) -> void:
	var shk: float = float(e["sh"]) / maxf(1.0, float(e["sh_max"]))
	var hk: float = clampf(float(e["hp"]) / float(e["max"]), 0.0, 1.0)
	draw_rect(Rect2(p - Vector2(1, 1), Vector2(w + 2, h * 2 + 5)), Color(0, 0, 0, 0.55))
	if float(e["sh_max"]) > 0.0:
		draw_rect(Rect2(p, Vector2(w * shk, h)), CYAN_HI)
	var sm: float = maxf(1.0, float(e.get("side_max", 1.0)))
	var capital: bool = e["def"].get("capital", false)   # v1.9n: a capital ship has one hull, no wings
	if capital: draw_rect(Rect2(p + Vector2(0, h + 2), Vector2(w * hk, h)), _hull_col(hk))
	else: _three_part(Rect2(p + Vector2(0, h + 2), Vector2(w, h)), float(e.get("l", sm)) / sm, hk, float(e.get("r", sm)) / sm)
	if labels and capital:
		_text(p + Vector2(w + 6, h + 1), "SH %d" % roundi(float(e["sh"])), 12, CYAN_HI)
		_text(p + Vector2(w + 6, h * 2 + 12), "HULL %d" % roundi(float(e["hp"])), 12, _hull_col(hk))
	elif labels:
		_text(p + Vector2(w + 6, h + 1), "SH %d" % roundi(float(e["sh"])), 12, CYAN_HI)
		_text(p + Vector2(w + 6, h * 2 + 12), "CORE %d" % roundi(float(e["hp"])), 12, _hull_col(hk))
		var lab := "ARM" if e.get("mech", false) else "WING"
		_text(p + Vector2(0, h * 2 + 16), "L " + lab, 10, Color(1, 1, 1, 0.75))
		_text(p + Vector2(0, h * 2 + 16), "R " + lab, 10, Color(1, 1, 1, 0.75), HORIZONTAL_ALIGNMENT_RIGHT, w)

func _edge_arrow(p3: Vector3, col: Color, view: Rect2, big: bool) -> void:
	var sp = _screen(p3)
	if sp != null and view.has_point(sp): return
	var cam: Camera3D = space.cam
	var v: Vector3 = cam.global_basis.inverse() * (p3 - cam.global_position)
	var dir := Vector2(v.x, -v.y).normalized()
	if dir == Vector2.ZERO: dir = Vector2.DOWN
	var half := view.size * 0.5
	var k := minf(half.x / maxf(absf(dir.x), 0.001), half.y / maxf(absf(dir.y), 0.001))
	var at := view.get_center() + dir * k
	var perp := Vector2(-dir.y, dir.x)
	var s := 16.0 if big else 11.0
	draw_colored_polygon(PackedVector2Array([at + dir * s * 1.2, at - dir * s * 0.6 + perp * s, at - dir * s * 0.6 - perp * s]), col)
	if big and space.target != null and is_instance_valid(space.target) and space.target.global_position.is_equal_approx(p3):   # v8.3 (owner): your target: a yellow arrow on top
		var a2 := at - dir * s * 1.3
		var s2 := s * 0.7
		draw_colored_polygon(PackedVector2Array([a2 + dir * s2 * 1.2, a2 - dir * s2 * 0.6 + perp * s2, a2 - dir * s2 * 0.6 - perp * s2]), YELLOW)

## v1.9r: the missile lock rows to draw: [item, on top?, colour] for each missile type fitted.
func _lock_rows() -> Array:
	var out: Array = []
	if "light_missile" in GS.slots: out.append(["light_missile", true, Data.LIGHT_LOCK_COLOR])
	if "heavy_missile" in GS.slots: out.append(["heavy_missile", not ("light_missile" in GS.slots), Data.HEAVY_LOCK_COLOR])
	return out

## v1.9r: how many of the shared locks of `item` sit on node `n` right now.
var _lock_cache := {}   # item -> [frame, spread]
func _locks_on(item: String, n: Node3D) -> int:
	var f := Engine.get_process_frames()
	if not _lock_cache.has(item) or int(_lock_cache[item][0]) != f: _lock_cache[item] = [f, space.lock_spread(item)]
	for pr in _lock_cache[item][1]:
		if pr[0] == n: return int(pr[1])
	return 0

func _lock_pip(pc: Vector2, col: Color, filled: bool, r: float) -> void:
	var dia := PackedVector2Array([pc + Vector2(0, -r), pc + Vector2(r, 0), pc + Vector2(0, r), pc + Vector2(-r, 0)])
	if filled: draw_colored_polygon(dia, col)
	dia.append(dia[0])
	draw_polyline(dia, Color(col, 0.95), 1.5)

## v11.89 (owner: "target silhouettes should have icons"): what a contact is, and a small icon of it.
func contact_type(n: Node3D) -> String:
	if n == null or not is_instance_valid(n): return ""
	var k := str(n.get_meta("kind", ""))
	if k in ["station", "planet", "gate", "landmark"]: return "planet" if k == "planet" else ("gate" if k == "gate" else "station")
	for tr in space.traffic: if tr["node"] == n: return "cargo"
	for fr in space.freighters: if fr["node"] == n: return "cargo"
	var e: Dictionary = space._enemy_entry(n)
	if e.is_empty(): return "ship"
	if bool(e.get("mech", false)): return "mech"
	var d: Dictionary = e.get("def", {})
	if bool(d.get("capital", false)) or str(d.get("class", "")) in ["battleship", "cruiser", "frigate", "carrier"]: return "capital"
	if str(d.get("class", "")).find("cargo") >= 0 or e.has("freighter"): return "cargo"
	return "ship"

func _type_icon(c: Vector2, kind: String, col: Color, s := 7.0) -> void:
	match kind:
		"capital":   # a long hull with a bridge tower
			draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 1.5, s * 0.35), c + Vector2(-s * 1.1, -s * 0.35), c + Vector2(s * 1.0, -s * 0.35), c + Vector2(s * 1.6, 0), c + Vector2(s * 1.0, s * 0.35)]), col)
			draw_rect(Rect2(c + Vector2(-s * 0.5, -s * 0.85), Vector2(s * 0.6, s * 0.55)), col)
		"station":   # a ring with its hub and spokes
			draw_arc(c, s, 0, TAU, 20, col, 2.0, true)
			draw_circle(c, s * 0.35, col)
			for i in 4: draw_line(c + Vector2.from_angle(i * PI / 2) * s * 0.35, c + Vector2.from_angle(i * PI / 2) * s, col, 1.5)
		"mech":   # head, body, arms and legs
			draw_circle(c + Vector2(0, -s * 0.8), s * 0.28, col)
			draw_rect(Rect2(c + Vector2(-s * 0.4, -s * 0.5), Vector2(s * 0.8, s * 0.75)), col)
			draw_line(c + Vector2(-s * 0.4, -s * 0.4), c + Vector2(-s * 0.85, s * 0.15), col, 2.0)
			draw_line(c + Vector2(s * 0.4, -s * 0.4), c + Vector2(s * 0.85, s * 0.15), col, 2.0)
			draw_line(c + Vector2(-s * 0.2, s * 0.25), c + Vector2(-s * 0.35, s), col, 2.0)
			draw_line(c + Vector2(s * 0.2, s * 0.25), c + Vector2(s * 0.35, s), col, 2.0)
		"planet":
			draw_circle(c, s * 0.7, col)
			draw_arc(c, s * 1.05, -0.5, PI - 0.5, 16, col, 1.5, true)
		"gate":
			draw_polyline(PackedVector2Array([c + Vector2(0, -s), c + Vector2(s, 0), c + Vector2(0, s), c + Vector2(-s, 0), c + Vector2(0, -s)]), col, 2.0)
			draw_circle(c, s * 0.25, col)
		"cargo":   # a freighter: a block of containers
			draw_rect(Rect2(c + Vector2(-s, -s * 0.5), Vector2(s * 2.0, s)), col, false, 2.0)
			draw_line(c + Vector2(-s * 0.33, -s * 0.5), c + Vector2(-s * 0.33, s * 0.5), col, 1.5)
			draw_line(c + Vector2(s * 0.33, -s * 0.5), c + Vector2(s * 0.33, s * 0.5), col, 1.5)
		_:   # a fighter: a swept arrowhead
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -s), c + Vector2(s * 0.9, s * 0.75), c + Vector2(0, s * 0.35), c + Vector2(-s * 0.9, s * 0.75)]), col)

func _brackets(p: Vector2, s: float, col: Color) -> void:
	for cr in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var corner: Vector2 = p + cr * s
		draw_line(corner, corner - Vector2(cr.x * s * 0.45, 0), col, 3)
		draw_line(corner, corner - Vector2(0, cr.y * s * 0.45), col, 3)

# ---------------------------------------------------------------- dashboard: SPEED · status/radar · WAYPOINT
## v7.1 (owner's dash art): one console between the sticks. Left: COCKPIT and GO TO stacked. Middle: the radar globe in
## its ring (tap = map) with SPEED under it. Right: SHIELDS, HULL (LEFT WING / CORE / RIGHT WING) and ENERGY, each with
## its percentage. Sized to the gap between the two sticks.
const TAB_W := 40.0     # v11.1 (owner: "the fold tabs are so small"): the side tabs' width
const TOP_BAR_Y := 6.0   # v11.58 (owner): the top bar
const TOP_BAR_H := 34.0
var target_menu := false # v11.58: TARGET's NEXT + SCAN are open
var fs_exit_slot := Rect2()   # v11.58: EXIT FULL (when full screen): the right end of the bottom row
var top_speed := Rect2()      # v11.58: the SPEED readout in the top bar
var top_gps := Rect2()        # v11.58: the mission A -> B bar in the top bar
var _prompt_now := ""
const FS_H := 32.0       # v11.53: the FULL SCREEN button's height in flight
const FS_LIFT := 38.0    # v11.53: GO TO / DOCK sit this much higher when pushed down (the button is under them)
var fs_slot := Rect2()   # v11.53: where the universal FULL SCREEN button goes in flight (fs_button.gd reads it)
const TAB_B_H := 34.0   # and the HIDE tab under the radar
func dash_geo() -> Dictionary:
	# v7.7 (owner's ring mockup): the radar in the middle of two rings. Inner ring: the hull (BODY on top, L WING and
	# R WING low on each side). Outer ring: SHIELD over the top, POWER low left, SUPER low right. SPEED sits on top.
	# Two blocks of six buttons, one each side:
	#   FIRE · TRANSFORM · SHIELD REPAIR        HULL REPAIR · SUPER · MINE
	#   MISSILE 1 · ENGINE KILL · THRUST        STOP · WARP · MISSILE 2
	var ro := clampf(S.y * 0.135, 84.0, 112.0)   # v7.8 / v8.0 (owner): smaller, so your ship shows above it
	var rad := ro - 38.0
	var rc := Vector2(S.x * 0.5, S.y - ro - TAB_B_H - 2.0)   # v10.6 / v11.1: lifted for the (bigger) HIDE tab under it
	var xl0 := _home("move").x + stick_r + 16.0
	var xl1 := rc.x - ro - 10.0
	var xr0 := rc.x + ro + 10.0
	var gap := 6.0
	var ww := xl1 - xl0 - TAB_W - gap   # v11.1 (owner): the side tab sits at the far outside end of each block
	var bsz := clampf((ww - gap * 4.0) / 5.0, 40.0, S.y * 0.11)   # v8.0 (owner): eight buttons a side; v12.2: ten (a column more each side)
	var by2 := S.y - 8.0 - bsz
	var by1 := by2 - gap - bsz
	var row := bsz * 5.0 + gap * 4.0
	var lx0 := xl1 - row
	var rx0 := xr0
	var lb := func(k: int, y: float) -> Rect2: return Rect2(lx0 + k * (bsz + gap), y, bsz, bsz)
	var rb := func(k: int, y: float) -> Rect2: return Rect2(rx0 + k * (bsz + gap), y, bsz, bsz)
	# v8.0 (owner): eight a side. Left: TRACTOR over SUPER on the outside, then the six. Right: the six, then
	# FULL SCREEN over GROUND on the outside; GO TO takes the old SUPER spot.
	return {"rc": rc, "rad": rad, "ro": ro, "bsz": bsz,
		# v11.1 (owner: "bigger; the side one on the far outside of all the buttons; pushed, it folds into the side of
		# the radar"): out = a tall tab at the outer end of the block; folded = a thick arc hugging the radar's side.
		"tab_l": Rect2(lx0 - gap - TAB_W, by1, TAB_W, bsz * 2.0 + gap) if dock_l else Rect2(rc.x - ro - 30.0, rc.y - ro * 0.55, 34.0, ro * 1.1),
		"tab_r": Rect2(rx0 + row + gap, by1, TAB_W, bsz * 2.0 + gap) if dock_r else Rect2(rc.x + ro - 4.0, rc.y - ro * 0.55, 34.0, ro * 1.1),
		"tab_b": Rect2(rc.x - 78.0, rc.y + ro + 2.0, 156.0, TAB_B_H),
		"speed": Rect2(rc.x - 82.0, rc.y - ro - 22.0, 164.0, 38.0),
		"blk_l": Rect2(lx0, by1, row, bsz * 2.0 + gap), "blk_r": Rect2(rx0, by1, row, bsz * 2.0 + gap),
		# v12.2 (owner: "another column ... on the right SIDESTEP and on top of that the SPECIAL; on the left NEXT, and one
		# that's not anything yet"): left outside NEXT over a spare; SUPER moved to the right outside over SIDESTEP;
		# TARGET (the hostile in front) takes SUPER's old place
		"cutter": lb.call(0, by1), "spare_l": lb.call(4, by2),   # v13.74 (owner): CUTTER where NEXT was; TARGET's spot is free; v13.75 (owner): SHIELD and JUMP/THRUST swapped
		"tractor": lb.call(1, by1), "flash": lb.call(1, by2),   # v13.663: FLASH SKIP in the empty slot
		"fire": lb.call(2, by1), "form": lb.call(3, by1), "shield": lb.call(4, by1),
		"missile1": lb.call(2, by2), "kill": lb.call(3, by2), "thrust": lb.call(0, by2),
		"repair": rb.call(0, by1), "cloak": rb.call(1, by1), "mine": rb.call(2, by1), "view": rb.call(3, by1),   # v8.3 (owner): CLOAK, COCKPIT
		"stop": rb.call(0, by2), "warp": rb.call(1, by2), "missile2": rb.call(2, by2), "ground": rb.call(3, by2),
		"special": rb.call(4, by1), "super_btn": rb.call(4, by1), "sidestep": rb.call(4, by2)}

func _ring_hull_col(v: float) -> Color:
	return YELLOW if v > 0.5 else (ORANGE if v > 0.25 else RED)

## A ring gauge: `segs` blocks along the arc a0 -> a1 (radians, Godot's y-down angles), lit from a0 by v.
func _ring_gauge(c: Vector2, r: float, w: float, a0: float, a1: float, v: float, col: Color, segs: int, blink := false) -> void:
	var step := (a1 - a0) / segs
	var pad := signf(step) * minf(0.025, absf(step) * 0.18)
	for i in segs:
		var b0 := a0 + i * step + pad
		var b1 := a0 + (i + 1) * step - pad
		var lit := (i + 1) / float(segs) <= v + 0.0001
		var part := clampf(v * segs - i, 0.0, 1.0)
		draw_arc(c, r, b0, b1, 6, Color(0.08, 0.15, 0.22, 0.85), w, true)
		if part > 0.0: draw_arc(c, r, b0, b0 + (b1 - b0) * part, 6, (RED if blink else col) if not lit or part > 0.0 else col, w, true)

func _dash_frame(r: Rect2, col := CYAN) -> void:   # the cut-corner tech frame of the art
	var c := minf(14.0, r.size.y * 0.3)
	var pts := PackedVector2Array([r.position + Vector2(c, 0), Vector2(r.end.x - c, r.position.y), Vector2(r.end.x, r.position.y + c),
		Vector2(r.end.x, r.end.y - c), Vector2(r.end.x - c, r.end.y), Vector2(r.position.x + c, r.end.y), Vector2(r.position.x, r.end.y - c), Vector2(r.position.x, r.position.y + c)])
	draw_colored_polygon(pts, Color(0.01, 0.05, 0.1, 0.82))
	draw_polyline(pts + PackedVector2Array([pts[0]]), Color(col, 0.95), 2.5, true)

func _seg_bar(r: Rect2, v: float, col: Color, segs: int, blink := false) -> void:
	_dash_frame(Rect2(r.position - Vector2(3, 3), r.size + Vector2(6, 6)), Color(col, 0.6))
	var sw := r.size.x / segs
	for i in segs:
		var sr := Rect2(Vector2(r.position.x + i * sw + 1, r.position.y), Vector2(sw - 2, r.size.y))
		var fill := clampf(v * segs - i, 0.0, 1.0)
		draw_rect(sr, Color(0.1, 0.18, 0.25, 0.8))
		if fill > 0.0: draw_rect(Rect2(sr.position, Vector2(sr.size.x * fill, sr.size.y)), RED if blink else col)

## A console bar: its name over it, segmented fill inside a cut frame.
func _console_bar(r: Rect2, label: String, v: float, col: Color, segs: int, blink := false) -> void:
	_text(Vector2(r.position.x + 10, r.position.y - 4), label, 12, Color(WHITE, 0.92))
	_seg_bar(r.grow(-3.0), v, col, segs, blink)

## A round icon button by the radar (shield, repair, mech, super).
func _icon_btn(id: String, icon: String, col: Color, active := false, badge := "", cd := 0.0, glow := false) -> void:
	if not buttons.has(id): return
	var r: Rect2 = buttons[id]
	var c := r.get_center()
	var rr := r.size.x * 0.5
	var down := held.has(id)
	var hexp := PackedVector2Array()
	for k in 7: hexp.append(c + Vector2.from_angle(TAU * k / 6.0 + PI / 6.0) * rr)
	if glow: draw_circle(c, rr + 4.0 + 5.0 * (0.5 + 0.5 * sin(t * 6.0)), Color(col, 0.25))
	draw_colored_polygon(hexp.slice(0, 6), Color(col.darkened(0.5), 0.95) if (active or down) else Color(0.02, 0.08, 0.15, 0.92))
	draw_polyline(hexp, Color(col, 1.0), 2.5, true)
	_icon(icon, c, rr * 0.48, WHITE if (active or down or glow) else col.lightened(0.3))
	if cd > 0.0: draw_arc(c, rr - 4.0, -PI / 2, -PI / 2 + TAU * (1.0 - cd), 32, Color(WHITE, 0.8), 2.5, true)
	if badge != "":
		var bc := c + Vector2(rr * 0.72, -rr * 0.62)
		draw_circle(bc, 10, RED if badge == "0" else Color(0.02, 0.07, 0.14))
		draw_arc(bc, 10, 0, TAU, 20, Color(col, 0.9), 1.5, true)
		_text(bc + Vector2(-10, 5), badge, 12, WHITE, HORIZONTAL_ALIGNMENT_CENTER, 20)

func _dashboard() -> void:
	way_rect = Rect2()
	var g := dash_geo()
	var rc: Vector2 = g["rc"]
	var rad: float = g["rad"]
	var ro: float = g["ro"]
	var blink := fmod(t, 0.6) < 0.3
	var pulse := 0.5 + 0.5 * sin(t * 6.0)
	# the rings' backing
	draw_circle(rc, ro + 4.0, Color(0.01, 0.04, 0.09, 0.88))
	draw_arc(rc, ro + 4.0, 0, TAU, 96, Color(CYAN, 0.8), 2.0, true)
	draw_arc(rc, rad + 22.0, 0, TAU, 96, Color(CYAN, 0.4), 1.5, true)
	# outer ring: SHIELD over the top (left to right), POWER low left, SUPER low right (both fill upward from the bottom)
	var sh: float = clampf(GS.shield / maxf(GS.max_shield(), 1.0), 0.0, 1.0)
	var en: float = clampf(GS.energy / Data.ENERGY_MAX, 0.0, 1.0)
	var sup: float = clampf(GS.super_charge, 0.0, 1.0)
	var orr := ro - 8.0
	# v10.6 (owner: "an even split, like a pie"): three equal thirds: SHIELD over the top, POWER low left, SUPER low right
	_ring_gauge(rc, orr, 12.0, PI * 7.0 / 6.0 + 0.06, PI * 11.0 / 6.0 - 0.06, sh, Color(0.2, 0.7, 1.0), 10, sh < 0.2 and blink)
	_ring_gauge(rc, orr, 12.0, PI * 0.5 + 0.06, PI * 7.0 / 6.0 - 0.06, en, GREEN, 10)
	_ring_gauge(rc, orr, 12.0, PI * 0.5 - 0.06, -PI / 6.0 + 0.06, sup, ORANGE.lerp(WHITE, 0.45 * pulse) if sup >= 1.0 else ORANGE, 10)
	if sup >= 1.0: draw_arc(rc, orr, -PI / 6.0 + 0.06, PI * 0.5 - 0.06, 24, Color(ORANGE, 0.3 * pulse), 24.0, true)
	# inner ring: the hull. BODY on top, L WING and R WING low on each side
	var hu: float = clampf(GS.hull / maxf(GS.max_hull(), 1.0), 0.0, 1.0)
	var wl: float = clampf(GS.wing_l / maxf(GS.wing_max(), 1.0), 0.0, 1.0)
	var wr: float = clampf(GS.wing_r / maxf(GS.wing_max(), 1.0), 0.0, 1.0)
	var hr := rad + 13.0   # v7.8 (owner): the hull ring is yellow (orange, then red as it breaks)
	_ring_gauge(rc, hr, 10.0, -PI * 0.78, -PI * 0.22, hu, _ring_hull_col(hu), 10, hu < 0.25 and blink)
	_ring_gauge(rc, hr, 10.0, PI * 0.95, PI * 0.55, wl, _ring_hull_col(wl), 6, wl < 0.25 and blink)
	_ring_gauge(rc, hr, 10.0, PI * 0.05, PI * 0.45, wr, _ring_hull_col(wr), 6, wr < 0.25 and blink)
	# the radar (tap = map)
	draw_circle(rc, rad + 2.0, Color(0.01, 0.05, 0.1, 0.9))
	draw_arc(rc, rad + 2.0, 0, TAU, 64, Color(CYAN, 0.6), 1.5, true)
	_radar(rc, rad - 2.0, false)
	if space.cloaked:   # v10.6 (owner): the cloak drains the radar: short range, purple static
		draw_circle(rc, rad, Color(0.45, 0.2, 0.8, 0.22 + 0.08 * sin(t * 9.0)))
		for k in 14:
			var a := fmod(k * 2.399 + t * 3.7, TAU)
			var r1 := fmod(k * 0.37 + t * 1.3, 1.0) * rad
			draw_line(rc + Vector2.from_angle(a) * r1, rc + Vector2.from_angle(a + 0.25) * r1, Color(0.8, 0.6, 1.0, 0.5), 1.5)
		_text(rc + Vector2(-50, -rad * 0.2), "CLOAK · LOW", 11, Color(0.85, 0.7, 1.0), HORIZONTAL_ALIGNMENT_CENTER, 100)
	_text(rc + Vector2(-40, -hr + 20), "BODY", 10, Color(WHITE, 0.85), HORIZONTAL_ALIGNMENT_CENTER, 80)
	_text(rc + Vector2(-hr - 6, hr * 0.5), "L WING", 10, Color(WHITE, 0.85), HORIZONTAL_ALIGNMENT_CENTER, 50)
	_text(rc + Vector2(hr - 44, hr * 0.5), "R WING", 10, Color(WHITE, 0.85), HORIZONTAL_ALIGNMENT_CENTER, 50)
	# (v11.58: SPEED moved to the top bar)
	# the four square buttons that used to be round
	var sh_cd: float = space.shield_cd / Data.SHIELD_BOOST_COOLDOWN
	_corner("shield", "SHIELD REPAIR", "shield", Color(0.35, 0.7, 1.0), false, str(GS.shield_charges), sh_cd)
	_corner("repair", "HULL REPAIR", "repair", GOLD, false, str(GS.repairs), space.repair_cd / 1.5)
	_corner("form", "TRANSFORM", "form", GREEN, space.transform_t > 0.0, "", 0.0, space.warp_state != "off")
	var armed: bool = space.special_ready() != "" or space.special_state != "idle"
	_corner("special", "SUPER", "special", ORANGE, armed and pulse > 0.4 and not space.boarding, "", 0.0, space.boarding)   # v13.653: locked inside a ship
	_dock_tabs(g)   # (v11.58: the A -> B bar and SPEED are in the top bar now)

## v10.6 / v11.1 (owner): the fold tabs. Out, a side's tab stands at the far outside end of its button block with an
## arrow pointing in; pushed, the side folds away and its tab wraps round the radar's side as a thick arc (arrow out).
## The HIDE tab under the radar pushes the whole console down.
func _dock_tabs(g: Dictionary) -> void:
	var rc: Vector2 = g["rc"]
	var ro: float = g["ro"]
	for k in ["l", "r", "b"]:
		var id: String = "dock_down" if k == "b" else "dock_" + k
		if not buttons.has(id): continue
		var r: Rect2 = buttons[id]
		var down := held.has(id)
		var open: bool = dock_l if k == "l" else (dock_r if k == "r" else true)
		var toward := Vector2.RIGHT if k == "l" else Vector2.LEFT   # toward the radar
		if k == "b":
			_box(r, Color(0.02, 0.08, 0.15, 0.95 if down else 0.82), Color(CYAN, 0.95), 12, 2)
			var c := Vector2(r.position.x + 22.0, r.get_center().y)
			draw_polyline(PackedVector2Array([c + Vector2(-8, -4), c + Vector2(0, 4), c + Vector2(8, -4)]), CYAN_HI, 3.0, true)
			_text(Vector2(r.position.x + 34.0, r.position.y + 23.0), "HIDE", 14, WHITE, HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 44.0)
		elif open:
			_box(r, Color(0.02, 0.08, 0.15, 0.95 if down else 0.82), Color(CYAN, 0.95), 12, 2)
			_chevron(r.get_center(), toward, 9.0)
		else:
			var mid: float = PI if k == "l" else 0.0
			var R := ro + 14.0
			var span := 0.5
			draw_arc(rc, R, mid - span, mid + span, 24, Color(0.02, 0.08, 0.15, 0.95), 26.0, true)
			draw_arc(rc, R + 13.0, mid - span, mid + span, 24, Color(CYAN, 1.0 if down else 0.9), 2.5, true)
			draw_arc(rc, R - 13.0, mid - span, mid + span, 24, Color(CYAN, 0.5), 1.5, true)
			_chevron(rc + Vector2.from_angle(mid) * R, -toward, 8.0)

func _chevron(c: Vector2, dir: Vector2, h: float) -> void:
	var side := Vector2(-dir.y, dir.x)
	for o in [-0.45, 0.45]:
		var cc: Vector2 = c + dir * h * o
		draw_polyline(PackedVector2Array([cc - dir * h * 0.4 + side * h * 0.8, cc + dir * h * 0.4, cc - dir * h * 0.4 - side * h * 0.8]), CYAN_HI, 3.0, true)

## v10.6 (owner): pushed down: a small tab to bring everything back up, and COMMS beside it.
func _down_tabs() -> void:
	for id in ["scan", "target", "tgt_front", "goto"]:   # v11.60 (owner): SCAN · NEXT · TARGET | CONSOLE | COMMS · GO TO
		if not buttons.has(id): continue
		var r2: Rect2 = buttons[id]
		var c2: Color = {"tgt_front": RED, "target": GOLD, "scan": CYAN, "goto": GREEN}[id]
		var on2: bool = held.has(id) or (id == "goto" and space.autopilot != null)
		_box(r2, Color(c2, 0.32) if on2 else Color(0.02, 0.08, 0.15, 0.72), Color(c2, 0.9), 12, 2)
		var t2: String = {"tgt_front": "TARGET", "target": "NEXT ▸", "scan": "SCAN", "goto": "AUTO ON" if space.autopilot != null else "GO TO"}[id]
		_text(Vector2(r2.position.x, r2.position.y + 23), t2, 14, WHITE, HORIZONTAL_ALIGNMENT_CENTER, r2.size.x)
	for id in ["dock_up", "log"]:
		if not buttons.has(id): continue
		var r: Rect2 = buttons[id]
		var on: bool = held.has(id) or (id == "log" and console_open)
		_box(r, Color(0.02, 0.08, 0.15, 0.9 if on else 0.72), Color(CYAN if id == "dock_up" else Color(0.7, 0.45, 1.0), 0.9), 12, 2)
		if id == "dock_up":
			var c := Vector2(r.position.x + 22, r.get_center().y)
			draw_polyline(PackedVector2Array([c + Vector2(-8, 4), c + Vector2(0, -4), c + Vector2(8, 4)]), CYAN_HI, 3.0, true)
			_text(Vector2(r.position.x + 34, r.position.y + 23), "CONSOLE", 14, WHITE, HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 44)
		else:
			_text(Vector2(r.position.x, r.position.y + 23), "COMMS", 14, WHITE, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)

## Radar (Job S, v1.4p): the same GPS-style view as the navigation map, small. A grid, faceted blips, a north
## marker, and the course line when one is set. North-up or heading-up, angled or overhead (NavGrid's setting).
## A tap on a blip opens the map with that object's info card.
var radar_blips: Array = []        # [world position, screen position, kind] of what was drawn (hit-testing, tests)
var radar_pick := Vector3.INF      # the world position of the blip the last radar tap landed on (INF = none)
var radar_view := NavGrid.new()
var radar_stats := {}
var radar_north := Vector2.ZERO    # where the N marker was drawn
var radar_route := {}              # {"from", "to"} when a course is drawn on the radar

func radar_pick_at(p: Vector2) -> Vector3:
	var best := Vector3.INF
	var best_d: float = Data.RADAR_HIT_RADIUS
	for bl in radar_blips:
		var d := (bl[1] as Vector2).distance_to(p)
		if d < best_d:
			best_d = d
			best = bl[0]
	return best

func _radar(rc: Vector2, rr: float, label: bool) -> void:
	var pp: Vector3 = space.player.global_position
	# v1.4m: normal range near things; far from everything (out by the sun, say) the radar zooms out until the
	# station, the planets and the gates all fit, so you can see where you are
	var want_rng: float = Data.RADAR_RANGE
	if not space.surface_mode:
		var near := INF
		var far := 0.0
		for n: Node3D in [space.station, space.planet] + space.gates + space.extras:
			if not is_instance_valid(n): continue
			var dn := pp.distance_to(n.global_position)
			near = minf(near, dn)
			far = maxf(far, dn)
		if near > Data.RADAR_RANGE: want_rng = far * Data.RADAR_FIT
	var mwr: Dictionary = space.mission_waypoint()
	var mnode: Node3D = mwr.get("node") if not mwr.is_empty() and is_instance_valid(mwr.get("node")) else null
	if radar_overview > 0.0:   # v1.7o: just after launch with a job: zoomed out over the station, the bases and the target
		radar_overview -= get_process_delta_time()
		var far2 := 0.0
		for n2: Node3D in [space.station, mnode, space.nav_dest] + space.extras:
			if n2 != null and is_instance_valid(n2) and n2.global_position.y > -500000.0: far2 = maxf(far2, pp.distance_to(n2.global_position))
		if far2 > 0.0: want_rng = maxf(want_rng, far2 * Data.RADAR_FIT)
	radar_range = lerpf(radar_range, want_rng, clampf(get_process_delta_time() * Data.RADAR_ZOOM_SPEED, 0.0, 1.0))
	var rng := radar_range * (1.0 + GS.mod("radar")) * (1.0 - 0.6 * space.in_nebula * (1.0 - Data.BEACON_SENSOR_HELP * space.beacon_lit))
	if space.cloaked: rng *= Data.CLOAK_RADAR   # v10.6 (owner): the cloak drains the radar
	var heading := Data.RADAR_HEADING_UP or NavGrid.orient == "heading"   # v6.9 (owner): the radar's arrow always points up
	var fwd3: Vector3 = -space.player.global_basis.z
	var anchor := rc + Vector2(0, rr * Data.RADAR_HEADING_ANCHOR) if heading else rc
	radar_view.major_px = 44.0
	radar_view.setup(anchor, Vector3(pp.x, 0, pp.z), rr / rng, fwd3 if heading else Vector3.ZERO, NavGrid.tilt == "angled", rr * Data.NAV_DEPTH)
	# the scope: a polygon disc, the grid cut to it, polygon range rings
	NavGrid.fill(self, NavGrid.poly(rc, rr, 16), Color(0.01, 0.05, 0.09, 0.55))
	radar_stats = radar_view.draw_grid(self, Rect2(rc - Vector2(rr, rr), Vector2(rr, rr) * 2.0), rr)
	var rim := NavGrid.poly(rc, rr, 16)
	draw_polyline(rim + PackedVector2Array([rim[0]]), Color(CYAN, 0.75), 2.0, true)
	var half := NavGrid.poly(anchor, rr * 0.5, 16)
	for i in 16:
		var seg := NavGrid.clip_circle(half[i], half[(i + 1) % 16], rc, rr)
		if not seg.is_empty(): draw_line(seg[0], seg[1], Color(CYAN, 0.3), 1.0)
	# the course line
	radar_route = {}
	var course: Node3D = space.autopilot if space.autopilot != null and is_instance_valid(space.autopilot) else (space.nav_dest if space.nav_dest != null and is_instance_valid(space.nav_dest) else null)   # v1.7o: the GPS too
	if course != null:
		var dest := radar_view.to_screen(course.global_position)
		var rseg := NavGrid.clip_circle(anchor, dest, rc, rr)
		if not rseg.is_empty():
			NavGrid.route(self, rseg[0], rseg[1], GREEN, t, dest.distance_to(rc) <= rr, 0.5)
			radar_route = {"from": rseg[0], "to": rseg[1]}
	var items: Array = []   # [position, colour, kind, node]
	for e in space.enemies: items.append([e["node"].global_position, RED if e["node"].get_meta("kind", "enemy") == "enemy" else GOLD, "ship", e["node"]])
	for tr in space.traffic: items.append([tr["node"].global_position, GREEN, "ship", tr["node"]])
	for al in space.allies: if is_instance_valid(al["node"]): items.append([al["node"].global_position, Color(0.3, 0.6, 1.0) if al.get("battleship", false) else GREEN, "ship", null])   # v12.89
	if space.station.get_meta("kind", "") == "station" and space.station.visible: items.append([space.station.global_position, GREEN, "station", null])
	if not space.surface_mode:
		items.append([space.planet.global_position, Color(0.5, 0.8, 1.0), "planet", null])
		for g in space.gates: items.append([g.global_position, GOLD, "gate", null])
		for x in space.extras:   # v1.7o: the other planets and stations always show (at the rim when far: their way)
			if not is_instance_valid(x): continue
			var big: bool = float(x.get_meta("radius", 0.0)) > 100.0
			items.append([x.global_position, Color(0.5, 0.8, 1.0) if big else GREEN, "planet" if big else "station", null])
		if radar_range > Data.RADAR_RANGE * 1.2 and space.sun_pos != Vector3.INF: items.append([space.sun_pos, Color(1.0, 0.9, 0.4), "star", null])
	if space.surface_mode:   # v1.8y (owner): on a planet the radar shows every base (at the rim when far: their way)
		for b in space.base_spots():
			if space.station.get_meta("kind", "") == "station" and (b["pos"] as Vector3).distance_to(space.station.global_position) < 200.0: continue
			items.append([b["pos"], GREEN, "station", null])
	if mnode != null: items.append([mnode.global_position, GOLD, "mission", null])   # v1.7o: the job's waypoint
	radar_blips.clear()
	for it in items:
		var v: Vector2 = radar_view.to_screen(it[0])
		var off := v - rc
		if off.length() > rr - 5.0: v = rc + off.normalized() * (rr - 5.0)
		match it[2]:
			"planet": NavGrid.sphere(self, v, 6.0, it[1], 12, false)
			"station": NavGrid.ring(self, v, 6.0, it[1], 8, 0.4, 0.2)
			"gate": NavGrid.ring(self, v, 6.0, it[1], 12, 0.3, 0.15, 0.85)
			"star": NavGrid.star(self, v, 3.5, it[1])
			"mission":   # a gold diamond, pulsing
				var ds := 7.0 + 1.5 * sin(t * 5.0)
				NavGrid.fill(self, PackedVector2Array([v + Vector2(0, -ds), v + Vector2(ds, 0), v + Vector2(0, ds), v + Vector2(-ds, 0)]), Color(GOLD, 0.95))
			_:
				var nf: Vector3 = -(it[3] as Node3D).global_basis.z if is_instance_valid(it[3]) else Vector3.FORWARD
				NavGrid.dart(self, v, 5.5, Vector2(nf.x, nf.z).rotated(radar_view.rot), it[1])
		radar_blips.append([it[0], v, it[2]])
	# you: the arrow. Heading-up: fixed, pointing up. North-up: it turns with the ship.
	var hullc := GREEN.lerp(RED, 1.0 - GS.hull / GS.max_hull())
	NavGrid.dart(self, anchor, 11.0, Vector2(fwd3.x, fwd3.z).rotated(radar_view.rot), hullc.lightened(0.2), true)
	# north marker on the rim: straight up in north-up, wherever true north is in heading-up
	var nd := Vector2(0, -1).rotated(radar_view.north_angle())
	radar_north = rc + nd * rr
	var np := Vector2(-nd.y, nd.x)
	NavGrid.fill(self, PackedVector2Array([radar_north + nd * 7.0, radar_north - nd * 3.0 + np * 5.0, radar_north - nd * 3.0 - np * 5.0]), Color(1.0, 0.45, 0.4))
	draw_string(font, radar_north + nd * 15.0 + Vector2(-4, 5), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, Data.ts(13), WHITE)
	_text(Vector2(rc.x - rr, rc.y + rr + (-2.0 if label else 2.0)), "RADAR %s" % _dist(rng), 10, Color(CYAN, 0.8), HORIZONTAL_ALIGNMENT_CENTER, rr * 2.0)

# ---------------------------------------------------------------- v1.5i GPS strip
var gps_drawn := {}   # what the strip showed last frame (tests): {name, dist, eta, k}

## Point A (you) and point B (the destination) on a blue line; your marker slides toward B as the distance closes
## (and back if you fly away), with the name, the distance and the ETA at your current effective speed.
func _gps_strip(rc: Rect2) -> void:
	gps_drawn = {}
	var n: Node3D = space.nav_dest
	if n == null or not is_instance_valid(n): return
	var d: float = space.distance_to(n)
	var full: float = maxf(space.nav_start, d)
	var k := clampf(1.0 - d / maxf(full, 1.0), 0.0, 1.0)
	var eta: float = space.nav_eta()
	_box(rc, Color(0.01, 0.05, 0.1, 0.82), Color(Data.GPS_ROUTE_COLOR, 0.9), 8, 2)
	var x0 := rc.position.x + 34.0
	var x1 := rc.end.x - 34.0
	var y := rc.position.y + 24.0
	var col: Color = Data.GPS_ROUTE_COLOR
	draw_line(Vector2(x0, y), Vector2(x1, y), Color(col, 0.35), 4.0)
	var xa := lerpf(x0, x1, k)
	draw_line(Vector2(xa, y), Vector2(x1, y), col, 4.0)   # the part still to fly
	draw_circle(Vector2(x1, y), 7.0, col)
	_text(Vector2(x1 + 10, y + 5), "B", 13, WHITE)
	var tri := PackedVector2Array([Vector2(xa + 9, y), Vector2(xa - 6, y - 7), Vector2(xa - 6, y + 7)])
	draw_colored_polygon(tri, WHITE)
	_text(Vector2(x0 - 24, y + 5), "A", 13, Color(1, 1, 1, 0.7))
	var eta_s := "--" if eta < 0.0 else ("%dm %02ds" % [int(eta) / 60, int(eta) % 60] if eta >= 60.0 else "%ds" % int(eta))
	var nst: int = space.nav_route.size()
	var lead := "GPS  %s" % n.name if nst <= 1 else "STOP 1/%d  %s" % [nst, n.name]
	var plan: Dictionary = space.nav_plan()
	if plan.get("via", "") == "lane":   # v1.5m: the fastest way is a trade lane: say so, and mark its mouth
		lead = ("RIDING THE LANE  ·  " if plan.get("riding", false) else "VIA TRADE LANE  ·  ") + lead
		if not plan.get("riding", false):
			var ep = _screen(plan["entry"])
			if ep != null:
				draw_arc(ep, 16.0, 0, TAU, 24, Color(0.55, 0.85, 1.0), 3.0)
				_text(ep + Vector2(20, 5), "LANE  %s" % _dist(space.player.global_position.distance_to(plan["entry"])), 12, Color(0.55, 0.85, 1.0))
	_text(Vector2(rc.position.x + 10, rc.position.y + 12), lead, 11, WHITE, HORIZONTAL_ALIGNMENT_LEFT, rc.size.x * 0.5)
	var right := "%s  ·  ETA %s" % [_dist(d), eta_s]
	var total := d
	if nst > 1:   # the whole route too
		total = float(space.route_lengths()[1])
		var te: float = total / maxf(space.eff_speed(), 1.0)
		right += "   ROUTE %s · %s" % [_dist(total), "%dm %02ds" % [int(te) / 60, int(te) % 60] if te >= 60.0 else "%ds" % int(te)]
	_text(Vector2(rc.position.x, rc.position.y + 12), right, 11, col, HORIZONTAL_ALIGNMENT_RIGHT, rc.size.x - 10)
	gps_drawn = {"name": str(n.name), "dist": d, "eta": eta, "k": k, "stops": nst, "total": total, "via": plan.get("via", "direct")}

# ---------------------------------------------------------------- v1.5g ship scan
var way_rect := Rect2()     # where the waypoint / target box was drawn (tap = scan)
var scan := {}              # the scan on screen ({} = none): space.scan_info() of scan_node
var scan_node: Node3D = null
var scan_t := 0.0           # > 0 while a scan is running

## Start a scan of the current target: in range, a ship, takes SCAN_TIME. Returns what to say.
func start_scan() -> String:
	var n: Node3D = space.target
	if n == null or not is_instance_valid(n): return "No target to scan."
	var si: Dictionary = space.scan_info(n)
	if si.is_empty(): return "%s can't be scanned." % n.name
	var reach: float = Data.SCAN_RANGE * (3.0 if si.get("structure", false) else 1.0) + (float(n.get_meta("radius", 0.0)) if si.get("structure", false) else 0.0)   # v11.28: big things scan from further out
	if bool(si.get("far", false)): reach = maxf(reach, Data.SCAN_FAR)   # v13.164 (owner: "I scanned those big cruisers, it didn't say anything"): the big fleet ships scan from far off
	if space.distance_to(n) > reach: return "Too far to scan: get within %s." % _dist(reach)
	scan_node = n
	scan = {}
	scan_t = Data.SCAN_TIME
	Sfx.play("tractor", -10.0)
	return "Scanning %s..." % n.name

func close_scan() -> void:
	scan = {}
	scan_node = null
	scan_t = 0.0

func scan_rect() -> Rect2:
	var meter := 58 if scan_meter() else 0   # v13.164: the STANDING meter
	return Rect2(S.x * 0.5 - 300, 132, 600, 64 + 30 * maxi(1, (scan.get("lines", []) as Array).size()) + 52 + meter)

## v13.164 (owner: "a colour meter, ten and negative ten, neutral in the centre: blue very calm ... green, yellow,
## orange, red; orange and red you're hostile"): your standing with the scanned ship's faction
func scan_meter() -> bool:
	var f := str(scan.get("faction", ""))
	return f != "" and Factions.has(f) and Factions.normal(f)

## FORMATION on the scan card of a ship that'll take you on its wing (left of REQUEST BOARDING / 3D VIEW)
func formation_rect() -> Rect2:
	var vb := scan_view_rect()
	var x := (req_board_rect().position.x if bool(scan.get("board", false)) else vb.position.x) - 12.0 - 160.0
	return Rect2(x, vb.position.y, 160, vb.size.y)

static func meter_col(v: float) -> Color:   # -100..100
	if v >= 40.0: return Color(0.3, 0.6, 1.0).lerp(Color(0.15, 0.4, 1.0), clampf((v - 40.0) / 60.0, 0.0, 1.0))
	if v >= 5.0: return Color(0.4, 0.95, 0.55)
	if v >= -20.0: return Color(1.0, 0.9, 0.35)
	if v >= -60.0: return Color(1.0, 0.6, 0.2)
	return Color(1.0, 0.3, 0.25)

## v11.28 (owner: "bring that view into anything you scan"): the 3D VIEW button along the bottom of the scan card.
func scan_view_rect() -> Rect2:
	var rc := scan_rect()
	return Rect2(rc.end.x - 176, rc.end.y - 50, 160, 40)

## v13.143 (owner): REQUEST BOARDING on a big fleet ship's scan card, left of 3D VIEW
func req_board_rect() -> Rect2:
	var vb := scan_view_rect()
	return Rect2(vb.position.x - 236, vb.position.y, 224, vb.size.y)

func _tick_scan(dt: float) -> void:
	if scan_node == null: return
	if not is_instance_valid(scan_node) or space.target != scan_node:
		close_scan()
		return
	if scan_t > 0.0:
		scan_t -= dt
		if scan_t <= 0.0:
			scan = space.scan_info(scan_node)
			Sfx.play("pickup", -10.0)
	elif not scan.is_empty() and int(t * 2.0) != int((t - dt) * 2.0):
		scan = space.scan_info(scan_node)   # live hull / weapons while it is open

func _draw_scan() -> void:
	if scan_node == null or not is_instance_valid(scan_node): return
	var sp = _screen(scan_node.global_position)
	if scan_t > 0.0:   # scanning: a sweeping bracket on the ship and a progress bar
		var k := 1.0 - scan_t / Data.SCAN_TIME
		if sp != null:
			var r := 40.0 + 10.0 * sin(t * 12.0)
			draw_arc(sp, r, -PI * 0.5, -PI * 0.5 + TAU * k, 40, CYAN_HI, 3.0)
			_text(sp + Vector2(-40, -r - 10), "SCANNING %d%%" % int(k * 100.0), 13, CYAN_HI)
		return
	if scan.is_empty(): return
	var rc := scan_rect()
	var col: Color = RED if scan.get("hostile", false) else CYAN_HI
	_box(rc, Color(0.02, 0.06, 0.1, 0.9), col, 10, 2)
	_text(rc.position + Vector2(16, 28), str(scan["title"]), 18, WHITE, HORIZONTAL_ALIGNMENT_LEFT, rc.size.x - 60)
	_text(rc.position + Vector2(16, 50), str(scan["sub"]), 13, col)
	_text(Vector2(rc.end.x - 30, rc.position.y + 26), "X", 16, Color(1, 1, 1, 0.7))
	var y := rc.position.y + 80
	for ln in scan["lines"]:
		_text(Vector2(rc.position.x + 16, y), str(ln[0]), 12, GOLD)
		_text(Vector2(rc.position.x + 110, y), str(ln[1]), 13, WHITE, HORIZONTAL_ALIGNMENT_LEFT, rc.size.x - 126)
		y += 30
	if scan_meter():   # v13.164: STANDING -10 .. +10
		var fac := str(scan["faction"])
		var v := Factions.standing(fac)
		var lvl := clampi(int(round(v / 10.0)), -10, 10)
		var inf: Dictionary = Factions.info(fac)
		_text(Vector2(rc.position.x + 16, y), "STANDING", 12, GOLD)
		_text(Vector2(rc.position.x + 128, y), "%s%d  ·  %s  ·  %s" % ["+" if lvl > 0 else "", lvl, str(inf["name"]), "HOSTILE" if Factions.hostile(fac) else "you're welcome"], 13, meter_col(v))
		var cw := (rc.size.x - 32.0) / 21.0
		var my := y + 10.0
		for i in 21:
			var cv := float(i - 10) * 10.0
			var cr := Rect2(rc.position.x + 16 + cw * i + 1, my, cw - 2, 14)
			var cc := meter_col(cv)
			draw_rect(cr, Color(cc, 1.0 if i - 10 == lvl else 0.45))
			if i == 10: draw_rect(Rect2(cr.position.x, my - 3, cr.size.x, 20), Color(1, 1, 1, 0.6), false, 1.0)
		var mx := rc.position.x + 16 + cw * (lvl + 10) + cw * 0.5
		draw_colored_polygon(PackedVector2Array([Vector2(mx, my + 16), Vector2(mx - 7, my + 28), Vector2(mx + 7, my + 28)]), WHITE)
	if bool(scan.get("formation", false)):
		var fb := formation_rect()
		var on: bool = space.formation == scan_node
		_box(fb, Color(0.05, 0.2, 0.35, 0.95), CYAN_HI, 8, 2)
		_text(fb.position + Vector2(0, 26), "BREAK OFF" if on else "FORMATION", 15, WHITE, HORIZONTAL_ALIGNMENT_CENTER, fb.size.x)
	var vb := scan_view_rect()
	_box(vb, Color(0.05, 0.25, 0.4, 0.95), CYAN_HI, 8, 2)
	_text(vb.position + Vector2(0, 26), "3D VIEW", 15, WHITE, HORIZONTAL_ALIGNMENT_CENTER, vb.size.x)
	if bool(scan.get("board", false)):
		var rb := req_board_rect()
		_box(rb, Color(0.3, 0.06, 0.06, 0.95) if scan.get("hostile", false) else Color(0.05, 0.3, 0.15, 0.95), RED if scan.get("hostile", false) else GREEN, 8, 2)
		_text(rb.position + Vector2(0, 26), "REQUEST BOARDING", 15, WHITE, HORIZONTAL_ALIGNMENT_CENTER, rb.size.x)
	if sp != null: draw_arc(sp, 34.0, 0, TAU, 32, Color(col, 0.8), 2.0)

## Waypoint box: autopilot destination, else the current target.
func _way_box(way_r: Rect2) -> void:
	_box(way_r, PANEL, EDGE, 10, 2)
	var wp: Node3D = space.autopilot if space.autopilot != null else space.target
	var mission := false   # v1.5a: nothing picked: the box shows the mission waypoint
	if not (wp and is_instance_valid(wp)):
		var mwb: Dictionary = space.mission_waypoint()
		if not mwb.is_empty():
			wp = mwb["node"]
			mission = true
	var dcol := GOLD
	if wp and is_instance_valid(wp):
		if wp.get_meta("kind", "") == "enemy": dcol = RED
		var dia := way_r.position + Vector2(20, 24)
		draw_colored_polygon(PackedVector2Array([dia + Vector2(0, -9), dia + Vector2(9, 0), dia + Vector2(0, 9), dia + Vector2(-9, 0)]), dcol)
		_text(way_r.position + Vector2(36, 22), "MISSION" if mission else ("WAYPOINT" if space.autopilot != null else "TARGET"), 12, CYAN_HI)
		_text(way_r.position + Vector2(36, 44), _dist(space.distance_to(wp)), 20, WHITE)
		_text(way_r.position + Vector2(12, 62), wp.name, 11, dcol, HORIZONTAL_ALIGNMENT_LEFT, way_r.size.x - 20)
		var th: float = space.target_health()
		if wp == space.target and th >= 0.0:
			var ts: float = space.target_shield()
			var bw := way_r.size.x - 24
			if ts >= 0.0:
				draw_rect(Rect2(way_r.position + Vector2(12, 64), Vector2(bw, 3)), Color(0, 0, 0, 0.6))
				draw_rect(Rect2(way_r.position + Vector2(12, 64), Vector2(bw * ts, 3)), CYAN_HI)
			draw_rect(Rect2(way_r.position + Vector2(12, 68), Vector2(bw, 4)), Color(0, 0, 0, 0.6))
			draw_rect(Rect2(way_r.position + Vector2(12, 68), Vector2(bw * th, 4)), _hull_col(th))
	else:
		_text(way_r.position + Vector2(12, 34), "NO WAYPOINT", 13, Color(1, 1, 1, 0.6))
	var sens := "NORMAL"
	var scol := GREEN
	if space.in_nebula > 0.0:
		sens = "DEGRADED"
		scol = GOLD
	elif space.hostiles_near(900.0) > 0:
		sens = "%d HOSTILE" % space.hostiles_near(900.0)
		scol = RED
	_text(way_r.position + Vector2(12, 82), "SCAN  " + sens, 12, scol)
	if space.target != null and is_instance_valid(space.target) and not space.scan_info(space.target).is_empty():
		_text(way_r.position + Vector2(12, -6), "TAP = SCAN", 10, CYAN_HI, HORIZONTAL_ALIGNMENT_RIGHT, way_r.size.x - 24)   # (over the box: clear of TARGET)

# ---------------------------------------------------------------- comms: side screens + console
func _comms() -> void:
	if console_open: _roster()
	for side in ["l", "r"]: _side(side)   # callers draw over / beside the console panels

## One holo screen sliding in from its side: name strip, portrait, and the line on a white see-through panel under it.
func _side(side: String) -> void:
	var d: Dictionary = slots[side]
	if d.is_empty(): return
	var r := side_rect(side)
	var e := ease(float(d["anim"]), 0.4)
	r.position.x += (1.0 - e) * (r.size.x + 24.0) * (-1.0 if side == "l" else 1.0)
	var accent := RED if d["hostile"] else CYAN_HI
	var a := 0.55 + 0.45 * e
	_box(r, Color(0.02, 0.07, 0.14, 0.5 * a), Color(accent, 0.9 * a), 8, 2)
	# name strip
	var head := Rect2(r.position, Vector2(r.size.x, 26))
	draw_rect(head, Color(accent.darkened(0.35), 0.85 * a))
	var parts := (d["from"] as String).split(" — ", true, 1)
	var nm := parts[0].to_upper()
	var fs := 15
	var nw := r.size.x - (44 if d["mode"] == "talk" else 12)
	while fs > 10 and font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > nw: fs -= 1
	_text(head.position + Vector2(6, 18), nm, fs, WHITE)
	if d["mode"] == "talk" and buttons.has("hangup"):
		var hb: Rect2 = buttons["hangup"]
		hb.position.x += (1.0 - e) * (r.size.x + 24.0) * (-1.0 if side == "l" else 1.0)
		draw_rect(hb, Color(RED, 0.9))
		_text(hb.position + Vector2(0, 16), "END", 12, WHITE, HORIZONTAL_ALIGNMENT_CENTER, hb.size.x)
	# v13.664 (owner: "the comm button and all those people you're talking to ... it needs to be redone, like Aurora in a way: you can
	# talk to her with a free mic ... and it should just be like a nice picture"): the picture fills the screen; no text panel
	var pr := Rect2(r.position + Vector2(3, 27), Vector2(r.size.x - 6, r.size.y - 30))
	var clip := str(d.get("video", "")) != ""
	var tex: Texture2D = _face_tex(d["face"], d["expr"]) if d["face"] != "" else null
	var talk: float = Sfx.talking if side == _last else 0.0
	if clip and vid != null and vid.get_video_texture() != null and vid.get_video_texture().get_width() > 0:
		tex = vid.get_video_texture()   # (the clip, last frame held when it ends)
		talk = 0.0
	if tex:
		draw_texture_rect_region(tex, Rect2(pr.position + Vector2(0, -2.0 * talk), pr.size), cover(tex.get_size(), pr.size), Color(1, 1, 1, a).lerp(Color(1.12, 1.12, 1.12, a), talk))
	else:
		draw_rect(pr, Color(0.02, 0.1, 0.2, 0.8 * a))
		var cc := pr.get_center()
		for q in 15:
			var hgt := 6.0 + 26.0 * absf(sin(t * 7.0 + q * 0.9)) * (0.35 + 0.65 * Sfx.talking)
			var x := cc.x - 42 + q * 6
			draw_line(Vector2(x, cc.y - hgt * 0.5), Vector2(x, cc.y + hgt * 0.5), accent, 3)
	draw_rect(pr, Color(accent, 0.7 * a), false, 1.5)
	if e < 1.0:   # digital materialise: bright bands sweep while it slides in
		for k in 6: draw_rect(Rect2(r.position.x, r.position.y + fmod(k * 53.0 + t * 900.0, r.size.y), r.size.x, 3), Color(accent, 0.5 * (1.0 - e)))
	if clip: return
	if d["mode"] == "pick":   # v1.8q: a picked contact: CALL under the face
		var cb := Rect2(r.position.x + 5, r.end.y - 63, r.size.x - 10, 58)
		var okc: bool = d.get("ok", true)
		var cc2 := GREEN if okc else Color(0.55, 0.6, 0.66)
		_box(cb, Color(cc2.darkened(0.5), 0.92 * a) if not held.has("call_pick") else Color(cc2, 0.6), Color(cc2, a), 10, 2)
		_text(Vector2(cb.position.x, cb.position.y + (30 if okc else 24)), "CALL" if okc else "OUT OF RANGE", 22 if okc else 13, WHITE, HORIZONTAL_ALIGNMENT_CENTER, cb.size.x)
		if okc: _text(Vector2(cb.position.x, cb.position.y + 48), "TAP TO CALL", 10, Color(cc2.lightened(0.4), a), HORIZONTAL_ALIGNMENT_CENTER, cb.size.x)
		elif str(d.get("sub", "")) != "": _text(Vector2(cb.position.x, cb.position.y + 44), str(d["sub"]), 10, Color(1, 1, 1, 0.7 * a), HORIZONTAL_ALIGNMENT_CENTER, cb.size.x)
		return
	# along the bottom of the picture: the mic crystal, as on Aurora (blue: ready, red: listening); with no mic, or a caller you
	# didn't ring, the words
	var bh := 34.0
	if d["mode"] == "talk" and call_mic != "":
		var mc := RED if call_mic == "listening" else CYAN_HI
		for q in 8: draw_rect(Rect2(pr.position.x, pr.end.y - bh - 12.0 + q * 6.0, pr.size.x, 6.0 if q < 7 else 4.0), Color(0, 0.03, 0.07, 0.1 * (q + 1) * a))
		var mp := Vector2(pr.position.x + 18.0, pr.end.y - bh * 0.5)
		var s1 := 7.0 + (2.0 * sin(t * 6.0) if call_mic == "listening" else 0.0)
		draw_circle(mp, s1 * 1.9, Color(mc, 0.25))
		draw_colored_polygon(PackedVector2Array([mp + Vector2(0, -s1), mp + Vector2(s1, 0), mp + Vector2(0, s1), mp + Vector2(-s1, 0)]), mc)
		_text(Vector2(mp.x + 16.0, mp.y + 5.0), {"listening": "LISTENING", "talking": "TALKING", "thinking": "..."}.get(call_mic, ""), 13, WHITE)
		return
	var need := int(ceil(font.get_multiline_string_size(str(d["line"]), HORIZONTAL_ALIGNMENT_LEFT, pr.size.x - 12, 13).y / font.get_height(13)))
	var lines_n := clampi(need, 1, maxi(3, int(pr.size.y * 0.5 / 15.0)))
	var tr := Rect2(Vector2(pr.position.x, pr.end.y - lines_n * 15.0 - 10.0), Vector2(pr.size.x, lines_n * 15.0 + 10.0))
	draw_rect(tr, Color(0, 0.04, 0.09, 0.72 * a))
	draw_multiline_string(font, tr.position + Vector2(6, 16), d["line"], HORIZONTAL_ALIGNMENT_LEFT, tr.size.x - 12, 13, lines_n, Color(1, 1, 1, a))

## The part of a picture that fills a frame without stretching it: the middle, a little high (the face).
static func cover(ts: Vector2, fs: Vector2) -> Rect2:
	var k := minf(ts.x / fs.x, ts.y / fs.y)
	var sz := fs * k
	return Rect2((ts.x - sz.x) * 0.5, (ts.y - sz.y) * 0.25, sz.x, sz.y)

## v13.664: the open mic on a call you placed: it listens, hands your words to them, waits while they think and speak, and
## listens again, until you hang up. Aurora's own window has the mic while it is open. "" = no call, or no mic here.
var call_mic := ""
var _cm_on := false
var _cm_t := 0.0
var _cm_wait := 0.0   # > 0: waiting for their answer
var mic_override := ""   # (tests) "on" = pretend this browser can listen
var mic_heard := ""      # (tests) what it heard
func _mic_js(code: String) -> String:
	if mic_override != "":
		if code == "take":
			var w := mic_heard
			mic_heard = ""
			return w
		return "on"
	if not OS.has_feature("web"): return "none"
	return str(JavaScriptBridge.eval({"start": "(()=>{if(window.__hlAurOpen)return 'aurora';const H=window.hlSpeech;if(!H)return 'none';H.heard=[];H.paused=false;window.hlListen(true);return H.status()})()",
		"stop": "window.hlStopListen && window.hlStopListen()", "hold": "window.hlSpeech.pause(true)", "go": "window.hlSpeech.pause(false)",
		"state": "window.__hlAurOpen ? 'aurora' : window.hlSpeech.status()", "take": "window.hlSpeech.take()"}[code], true))

func _tick_call_mic(dt: float) -> void:
	var up: bool = slots["r"].get("mode", "") == "talk" or slots["l"].get("mode", "") == "talk"
	_cm_wait = maxf(0.0, _cm_wait - dt)
	_cm_t -= dt
	if _cm_t > 0.0 and up == _cm_on: return
	_cm_t = 0.2
	if up and not _cm_on:
		var st := _mic_js("start")
		if st == "none" or st == "aurora": return
		_cm_on = true
		_cm_wait = 0.0
	if not up:
		if _cm_on: _mic_js("stop")
		_cm_on = false
		call_mic = ""
		return
	var now := _mic_js("state")
	if now == "aurora" or now == "none" or now.begins_with("err:not") or now.begins_with("err:serv") or now.begins_with("err:audio"):   # (she has the mic, or it is blocked: the words show instead)
		if now == "aurora": _cm_on = false
		call_mic = ""
		return
	if listening or _typer.visible or _cm_wait > 0.0 or Sfx.voice_busy():
		_mic_js("hold")
		call_mic = "talking" if Sfx.voice_busy() else "thinking"
		return
	_mic_js("go")
	call_mic = "listening"
	var said := _mic_js("take").strip_edges()
	if said == "": return
	_log("YOU: " + said)
	_cm_wait = Data.AI_BRAIN_TIMEOUT + 2.0
	call_mic = "thinking"
	typed.emit(said)

func _dist(d: float) -> String:
	return "%.1f km" % (d / 1000.0) if d >= 1000.0 else "%d m" % int(d)

## Comms console (LOG, v1.8q): tap a name and the picture comes up beside the list with CALL under it.
## Comms console (LOG): contacts on the left (only people in this star system pick up), the chat log on the right,
## TYPE and VOICE along the bottom.
func _roster() -> void:
	if console_view == "chat":
		_chat_panel()
		return
	var r := contacts_rect()
	# ---- left edge (v1.8r): who you can call. Faces flush left, names beside them; tap a row and the picture comes up on the right.
	draw_rect(r, Color(0.02, 0.07, 0.14, 0.9))
	draw_line(Vector2(r.end.x, r.position.y), r.end, CYAN_HI, 2)
	_text(r.position + Vector2(10, 22), "CALL LIST", 15, WHITE)
	var cl := call_list()
	if buttons.has("met_up"):
		_pill("met_up", "UP", false, CYAN)
		_pill("met_down", "DOWN", false, CYAN)
	# the first row is whoever CALL used to reach: your target, or control / the guide
	var hr := Rect2(r.position.x, r.position.y + 32, r.size.x - 6, CONTACT_TOP - 6.0)
	var hsel := pick == "hail"
	draw_rect(hr, Color(GREEN, 0.3) if hsel or held.has("met_hail") else Color(0.05, 0.13, 0.23, 1.0))
	draw_rect(hr, Color(GREEN, 1.0 if hsel else 0.7), false, 2.0 if hsel else 1.0)
	_text(Vector2(hr.position.x + 10, hr.position.y + 22), "TARGET / CONTROL", 14, WHITE)
	if cl.is_empty():
		draw_multiline_string(font, Vector2(r.position.x + 10, hr.end.y + 22), "Nobody yet. Friendly people you meet appear here.", HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 20, 12, 3, Color(1, 1, 1, 0.7))
	for k in mini(cl.size() - contact_scroll, contact_rows() - 1):   # v13.664: everyone is a picture; tap one and you are talking
		var br := contact_tile(k)
		var id: String = cl[k + contact_scroll]
		var c: Dictionary = Data.CHARACTERS[id]
		var ok := in_range(id)
		var mc: Color = {"friendly": GREEN, "neutral": CYAN_HI, "enraged": RED}[GS.mood.get(id, "neutral")] if ok else Color(0.55, 0.6, 0.66)
		var ftex: Texture2D = _face_tex(c.get("face", ""), "normal") if c.get("face", "") != "" else null
		draw_rect(br, Color(0.05, 0.13, 0.23))
		if ftex: draw_texture_rect_region(ftex, br, cover(ftex.get_size(), br.size), Color(1, 1, 1, 1.0 if ok else 0.35))
		else: draw_circle(br.get_center(), br.size.x * 0.3, Color(c["color"], 0.9))
		draw_rect(Rect2(br.position.x, br.end.y - 18.0, br.size.x, 18.0), Color(0, 0.03, 0.08, 0.75))
		_text(Vector2(br.position.x, br.end.y - 5.0), str(c["name"]) if ok else "OUT OF RANGE", 11, WHITE if ok else Color(1, 1, 1, 0.55), HORIZONTAL_ALIGNMENT_CENTER, br.size.x)
		draw_rect(br, Color(mc, 1.0 if pick == id or held.has("met_%d" % k) else 0.7), false, 2.5 if pick == id or held.has("met_%d" % k) else 1.5)

## v1.8s (owner: less on the screen): the text screen of a call: the message log with TYPE / HOLD TO TALK / VOICE, on the
## left in place of the call list, with CLOSE. It comes up when you press CALL (or tap a caller's screen).
func _chat_panel() -> void:
	var lg := msglog_rect()
	# ---- right edge (v1.8r): the message log, newest at the top; TYPE and VOICE under it
	draw_rect(lg, Color(0.02, 0.07, 0.14, 0.9))
	draw_line(Vector2(lg.end.x, lg.position.y), lg.end, CYAN_HI, 2)
	_text(lg.position + Vector2(10, 22), "MESSAGES", 15, WHITE)
	if buttons.has("chat_close"): _pill("chat_close", "CLOSE", false, CYAN)
	var lr := Rect2(lg.position.x + 6, lg.position.y + 32, lg.size.x - 12, lg.size.y - 32 - 50)
	draw_rect(lr, Color(1, 1, 1, 0.08))
	var y := lr.position.y + 16
	for line in history:
		if y > lr.end.y - 6: break
		var mine := (line as String).begins_with("YOU:")
		var lines := maxi(1, int(ceil(font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x / (lr.size.x - 12))))
		var room := maxi(1, int((lr.end.y - y) / 15.0) + 1)
		draw_multiline_string(font, Vector2(lr.position.x + 6, y), line, HORIZONTAL_ALIGNMENT_LEFT, lr.size.x - 12, 12, mini(4, room), GOLD if mine else Color(0.85, 0.92, 1.0))
		y += 15.0 * mini(lines, 4) + 5.0
	if roster_t > 0.95 and not roster_closing:
		_pill("type", "TYPE", _typer.visible, CYAN)
		_pill("talk", "LISTENING" if listening else "HOLD TO TALK", listening, GREEN if listening else CYAN, heard_text.left(18) if listening and heard_text != "" else "")
		_pill("voice", "VOICE", false, CYAN, "REPLAY")   # v1.9a: one voice option (clone, else device voice): this replays the line
	if _typer.visible:
		_typer.size = Vector2(minf(420.0, S.x - lg.end.x - side_rect("r").size.x - 32), 40)
		_typer.position = Vector2(lg.end.x + 8, lg.end.y - 44)

## TYPE: open the message box (the phone keyboard comes up).
# ---------------------------------------------------------------- v1.5j hold-to-talk
var listening := false
var heard_text := ""
var _listen_wait := 0.0     # after release: waiting for the browser's last words (seconds left)
var speech_override := ""   # tests: pretend the browser heard this ("" = use the browser)

## Can this device turn speech into text? (Web only, and only where the browser has speech recognition.)
func speech_supported() -> bool:
	if speech_override != "" or mic_override != "": return true
	if not OS.has_feature("web"): return false
	return bool(JavaScriptBridge.eval("!!(window.__hlSR && window.__hlSR.supported)", true))

func talk_press() -> void:
	roster_idle = 0.0
	if not speech_supported():
		flash_message("Voice input isn't available on this device or browser: type instead.")
		start_typing()
		return
	listening = true
	heard_text = ""
	_listen_wait = 0.0
	Sfx.stop_voice()   # nobody talks over you
	Sfx.play("comm_open", -10.0)
	if speech_override == "" and OS.has_feature("web"): JavaScriptBridge.eval("window.__hlListenStart && window.__hlListenStart()", true)

func talk_release() -> void:
	if not listening: return
	listening = false
	if speech_override == "" and OS.has_feature("web"): JavaScriptBridge.eval("window.__hlListenStop && window.__hlListenStop()", true)
	_listen_wait = Data.TALK_FINISH_WAIT

## Every frame while listening or just after: read what the browser heard; when it is done, hand the words to the
## same place typed text goes (the character's brain answers, and the voice provider speaks the answer).
func _tick_talk(dt: float) -> void:
	if not listening and _listen_wait <= 0.0: return
	var st := "listening"
	if speech_override != "":
		heard_text = speech_override
		st = "done" if not listening else "listening"
	elif OS.has_feature("web"):
		heard_text = str(JavaScriptBridge.eval("(window.__hlSR && window.__hlSR.text) || ''", true))
		st = str(JavaScriptBridge.eval("(window.__hlSR && window.__hlSR.state) || 'error'", true))
	if listening: return
	_listen_wait -= dt
	if st == "error" and heard_text == "":
		_listen_wait = 0.0
		flash_message("Didn't catch that: type instead.")
		start_typing()
		return
	if st == "done" or _listen_wait <= 0.0:
		_listen_wait = 0.0
		var said := heard_text.strip_edges()
		heard_text = ""
		if said == "":
			flash_message("Didn't catch that: hold TALK and speak, or type.")
			return
		_log("You: %s" % said)
		typed.emit(said)

func start_typing() -> void:
	roster_idle = 0.0
	_typer.visible = true
	_typer.grab_focus()

## v13.89 (owner: "the map should be in the center ... it should pull the ship map"): on a fleet ship the MAP is the
## ship's own HoloDeck plan, with you on it, the next place to go and the cards you carry.
var _plan_tex: Texture2D
var _plan_tex_path := ""
## v13.129: the 3D ship map (ShipMap3D) in the map window: drag turns it, pinch zooms; the cards you carry below.
func _fleet_map3d(inner: Rect2) -> void:
	if map3d == null or _map3d_for != space.board:
		if map3d != null: map3d.queue_free()
		map3d = ShipMap3D.new()
		add_child(map3d)
		var ptex: Texture2D = load(str(Boarding.INFO.get("plan_tex", ""))) if ResourceLoader.exists(str(Boarding.INFO.get("plan_tex", ""))) else null
		var dtex := {}   # v13.138: the other decks' plans (shown when you are on that deck)
		for dn in (Boarding.INFO.get("plan_tex_decks", {}) as Dictionary):
			var dp := str(Boarding.INFO["plan_tex_decks"][dn])
			if ResourceLoader.exists(dp): dtex[dn] = dp   # v13.345: the path; the map loads the deck you are on only (ten 3300 px floor plans were a phone's whole memory)
		map3d.setup(Boarding.ROOMS, space.board_doors, ptex, Boarding.INFO.get("plan_map", {}), dtex)
		_map3d_for = space.board
	var fl: Dictionary = space.board.get("fleet", {})
	var pp: Vector3 = space.player.global_position
	var goal = null
	var bc = fl.get("beacon")
	if bc != null and is_instance_valid(bc): goal = (bc as Node3D).global_position - Vector3(0, 15, 0)
	map3d.fit_r = map3d.grid_square().size.x * 0.56 if fmap_full() else 0.0
	map3d.mapped = fl.get("mapped", {})   # v13.536: fog of war / map rooms
	map3d.map_rooms = fl.get("map_rooms", {})
	map3d.refresh(fl.get("seen", {}), fmap_view_y() if fmap_full() else Boarding.deck_y(pp), pp, -space.player.global_basis.z, goal, pmap_yaw, pmap_pitch, pmap_zoom, space.escape_pilot)
	var steps: Array = space.fleet_route() if bool(fl.get("wp_on", false)) else []   # v13.130: only Aurora's next step
	if not steps.is_empty(): steps = [steps[0]]
	map3d.set_route(pp, steps)
	var side := minf(inner.size.x, inner.size.y)
	var r := Rect2(inner.position + (inner.size - Vector2(side, side)) * 0.5, Vector2(side, side))
	var want := Vector2i(720, 720)
	if fmap_full():   # v13.382: the full-screen map uses the whole space (the picture takes its shape)
		r = inner
		want = Vector2i(clampi(int(720.0 * inner.size.x / maxf(1.0, inner.size.y)), 360, 1600), 720)
	if map3d.size != want: map3d.size = want
	draw_texture_rect(map3d.get_texture(), r, false)
	_map3d_rect = r
	# v13.380 (owner: "the letters on the map"): the rooms' names, like the system map; the one you picked in gold
	var pick: Dictionary = fl.get("pick", {})
	var spots: Array = map3d.room_spots(fl.get("seen", {}))
	spots.sort_custom(func(a, b): return str(a["key"]) == str(pick.get("key", "")) and str(b["key"]) != str(pick.get("key", "")))   # (the picked one is written first, always)
	var taken: Array = []   # names already written: one that would cover another waits for you to zoom in
	for sp in spots:
		var at: Vector2 = r.position + (sp["at"] as Vector2) / Vector2(map3d.size) * r.size
		if not r.has_point(at): continue
		var box := Rect2(at + Vector2(-float(str(sp["label"]).length()) * 5.2 - 4.0, -16), Vector2(float(str(sp["label"]).length()) * 10.4 + 8.0, 21))   # v13.535: a little gap round each name
		var hit := false
		for tb: Rect2 in taken: hit = hit or tb.intersects(box)
		if hit: continue
		taken.append(box)
		var is_pick: bool = str(pick.get("key", "")) == str(sp["key"])
		var col := Color(1.0, 0.82, 0.25) if is_pick else (Data.SHIP_MAP_ROOM_COL if bool(sp.get("map", false)) else (Color(WHITE, 0.9) if bool(sp["seen"]) else Color(CYAN_HI, 0.55)))
		_text(at + Vector2(-60, 0), str(sp["label"]), 10 if not is_pick else 12, col, HORIZONTAL_ALIGNMENT_CENTER, 120)
	if fmap_full():   # v13.382: the full-screen map has its own legend, list and bars
		_text(Vector2(inner.position.x, inner.end.y - 6.0), "tap a room: go there  ·  drag: move  ·  pinch: zoom" if DisplayServer.is_touchscreen_available() else "click a room: go there  ·  drag: move  ·  wheel: zoom", 11, Color(CYAN_HI, 0.6), HORIZONTAL_ALIGNMENT_CENTER, inner.size.x)
		return
	var lx := inner.position.x + 4.0
	var ly := inner.position.y + 60.0
	for row in [[ShipMap3D.COL["mech"], "MECH"], [ShipMap3D.COL["pilot"], "PILOT"], [ShipMap3D.COL["lift"], "LIFT"], [Color(ShipMap3D.FOG, 0.5), "NOT SEEN"]]:
		draw_rect(Rect2(lx, ly, 16, 12), row[0])
		_text(Vector2(lx + 22, ly + 11), row[1], 11, Color(WHITE, 0.85))
		ly += 20.0
	_text(Vector2(inner.position.x + 4.0, inner.end.y - 52.0), "tap a room: go there  ·  drag: move  ·  pinch: zoom" if DisplayServer.is_touchscreen_available() else "click a room: go there  ·  drag: move  ·  wheel: zoom  ·  R reset", 11, Color(CYAN_HI, 0.7))
	var sy := inner.position.y + 150.0   # the steps, in order (the gold line on the model joins them)
	_pill("pmap_evee", "ASK AURORA", false, Color(1.0, 0.82, 0.25))
	_text(Vector2(lx, sy), "AURORA'S WAYPOINT" if not steps.is_empty() else "", 12, Color(1.0, 0.82, 0.25))
	for i in steps.size():
		sy += 18.0
		_text(Vector2(lx, sy), "%s  %s" % [char(65 + i), str(steps[i]["label"])], 11, steps[i].get("col", WHITE))
	for k in range(1, maxi(4, (fl.get("cards", []) as Array).size())):   # the cards you carry (v13.239: purple too, where there is one)
		var has: bool = (fl.get("cards", []) as Array).size() > k and bool(fl["cards"][k])
		var cr := Rect2(Vector2(inner.position.x + (k - 1) * 68, inner.end.y - 28), Vector2(60, 22))
		draw_rect(cr, Color(ShipInterior.KEY_COL[k], 0.9 if has else 0.15))
		draw_rect(cr, Color(ShipInterior.KEY_COL[k], 0.9), false, 1.5)
		_text(cr.position + Vector2(0, 16), ShipInterior.KEY_NAME[k], 10, Color(0.05, 0.05, 0.05) if has else Color(ShipInterior.KEY_COL[k], 0.8), HORIZONTAL_ALIGNMENT_CENTER, 60)

## v13.126 (owner: "the map needs pinch to zoom in, zoom out"): the fleet deck plan zooms (two-finger pinch, the
## mouse wheel or a trackpad pinch) and pans (one finger / mouse drag) once zoomed; it opens whole each time.
var pmap_zoom := 1.0
var pmap_c := Vector2(0.5, 0.5)       # the part of the plan at the middle of the window (0..1 of the picture)
var _pmap_pic := Rect2()              # where the plan was last drawn
var _pinch := {}                      # touch index -> position (touches on the plan)
var _pmap_mouse := false
var _pmap_mouse_pan := false
var _pinch_lock := false              # v13.170: two fingers went down: the one left over doesn't turn the map
var pmap_3d := true                   # v13.129: the fleet map opens as the 3D model (PLAN: the deck picture)
var pmap_yaw := 0.0   # v13.382: north (the bow) up, like the system map (was 0.6)
var pmap_pitch := 1.45   # v13.395: the ship map opens straight down, like a game map (ANGLED tilts it)
var map3d: ShipMap3D
var _map3d_rect := Rect2()            # v13.380: where the 3D map picture was drawn
var _tap_from := {}                   # touch index (or -1 for the mouse) -> [where it went down, how far it has moved]
var _map3d_for = null                 # the board it was built for
func _fleet_map_open() -> bool:
	return planet_map and space != null and space.boarding and Boarding.INFO.has("plan_map") and str(Boarding.INFO.get("plan_tex", "")) != ""

func _pmap_zoom_by(f: float, at: Vector2) -> void:
	if _pmap_pic.size.x <= 0.0: return
	if pmap_3d:
		pmap_zoom = clampf(pmap_zoom * f, 0.6, Data.PLAN_MAP_ZOOM_MAX)
		return
	var z0 := pmap_zoom
	pmap_zoom = clampf(pmap_zoom * f, 1.0, Data.PLAN_MAP_ZOOM_MAX)
	# keep the plan point under the fingers where it is
	var off := (at - _pmap_pic.get_center()) / _pmap_pic.size
	pmap_c += off / z0 - off / pmap_zoom
	_pmap_clamp()

func _pmap_clamp() -> void:
	var h := 0.5 / pmap_zoom
	pmap_c = Vector2(clampf(pmap_c.x, h, 1.0 - h), clampf(pmap_c.y, h, 1.0 - h))

## v13.380 (owner: "you should be able to click a room and it should navigate you to that place"): a tap on a room
## of the 3D ship map sets it as your waypoint (the gold marker in the ship and on the map; lifts first if it is on
## another deck). Tap it again to clear it.
func _map3d_tap(p: Vector2) -> void:
	if not pmap_3d or map3d == null or not _map3d_rect.has_point(p) or space == null or not space.board.has("fleet"): return
	var px := (p - _map3d_rect.position) / _map3d_rect.size * Vector2(map3d.size)
	var key := map3d.room_at(px, space.board["fleet"].get("seen", {}))
	if key == "": return
	space.message.emit(space.fleet_pick(key))

func _pmap_gesture(e: InputEvent) -> bool:
	if not _fleet_map_open():
		_pinch.clear()
		_pmap_mouse = false
		return false
	var on_btn := func(p: Vector2) -> bool:
		for id in buttons:
			if (buttons[id] as Rect2).grow(3).has_point(p): return true
		return false
	if e is InputEventScreenTouch:
		if e.pressed:
			if not _pmap_pic.has_point(e.position) or on_btn.call(e.position): return false
			_pinch[e.index] = e.position
			_tap_from[e.index] = [e.position, 0.0]
			if _pinch.size() >= 2: _pinch_lock = true
			get_viewport().set_input_as_handled()
			return true
		if _pinch.has(e.index):
			if _tap_from.has(e.index) and float(_tap_from[e.index][1]) < 12.0 and _pinch.size() == 1 and not _pinch_lock: _map3d_tap(e.position)   # v13.380
			_tap_from.erase(e.index)
			_pinch.erase(e.index)
			if _pinch.is_empty(): _pinch_lock = false   # (all fingers up: a one-finger drag turns it again)
			get_viewport().set_input_as_handled()
			return true
		return false
	if e is InputEventScreenDrag and _pinch.has(e.index):
		if _tap_from.has(e.index): _tap_from[e.index][1] = float(_tap_from[e.index][1]) + (e.relative as Vector2).length()
		if _pinch.size() >= 2:
			# v13.170 (owner: "if I pinch and move with the pinch it should pan; it flops around"): two fingers zoom by
			# their spread AND pan by their middle; they never turn it
			var other: Vector2 = Vector2.ZERO
			for k in _pinch:
				if k != e.index: other = _pinch[k]
			var d0: float = (_pinch[e.index] as Vector2).distance_to(other)
			var d1: float = e.position.distance_to(other)
			if d0 > 8.0: _pmap_zoom_by(d1 / d0, (e.position + other) * 0.5)
			var mid_move: Vector2 = (e.position - (_pinch[e.index] as Vector2)) * 0.5
			if pmap_3d and map3d != null: map3d.pan_by(mid_move, _pmap_pic.size.x, pmap_yaw, pmap_zoom)
			elif pmap_zoom > 1.0:
				pmap_c -= mid_move / (_pmap_pic.size * pmap_zoom)
				_pmap_clamp()
		elif _pinch_lock: pass   # (one finger left over from a pinch: ignored until it lifts, so the view doesn't jump)
		elif pmap_3d:   # v13.x (owner: "I don't like how the maps rotate"): one finger drags (pans) the map; it never turns
			if map3d != null: map3d.pan_by((e.relative as Vector2).limit_length(60.0), _pmap_pic.size.x, pmap_yaw, pmap_zoom)
		elif pmap_zoom > 1.0:
			pmap_c -= e.relative / (_pmap_pic.size * pmap_zoom)
			_pmap_clamp()
		_pinch[e.index] = e.position
		get_viewport().set_input_as_handled()
		return true
	if e is InputEventMagnifyGesture:
		_pmap_zoom_by(e.factor, e.position)
		return true
	if e is InputEventMouseButton:
		if e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			_pmap_zoom_by(1.15 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.15, e.position)
			return true
		if e.button_index == MOUSE_BUTTON_LEFT:
			if not e.pressed and _pmap_mouse and _tap_from.has(-1) and float(_tap_from[-1][1]) < 8.0: _map3d_tap(e.position)   # v13.380: a click (not a drag)
			_pmap_mouse = e.pressed and _pmap_pic.has_point(e.position) and not on_btn.call(e.position)
			if _pmap_mouse: _tap_from[-1] = [e.position, 0.0]
			else: _tap_from.erase(-1)
			return false
		if e.button_index in [MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:   # v13.170 (owner: PC players): right / middle drag pans
			_pmap_mouse_pan = e.pressed and _pmap_pic.has_point(e.position)
			return _pmap_mouse_pan
	if e is InputEventMouseMotion and _pmap_mouse_pan and not DisplayServer.is_touchscreen_available():
		if pmap_3d and map3d != null: map3d.pan_by(e.relative, _pmap_pic.size.x, pmap_yaw, pmap_zoom)
		else:
			pmap_c -= e.relative / (_pmap_pic.size * maxf(1.0, pmap_zoom))
			_pmap_clamp()
		return true
	if e is InputEventKey and e.pressed and not e.echo:   # v13.170 (PC): + / - zoom, Q / E turn, R recentres
		match e.keycode:
			KEY_EQUAL, KEY_KP_ADD: _pmap_zoom_by(1.2, _pmap_pic.get_center()); return true
			KEY_MINUS, KEY_KP_SUBTRACT: _pmap_zoom_by(1.0 / 1.2, _pmap_pic.get_center()); return true
			KEY_R:
				pmap_zoom = 1.0
				pmap_c = Vector2(0.5, 0.5)
				if map3d != null: map3d.pan = Vector3.ZERO
				pmap_yaw = 0.0
				return true
	if e is InputEventMouseMotion and _pmap_mouse and _tap_from.has(-1): _tap_from[-1][1] = float(_tap_from[-1][1]) + (e.relative as Vector2).length()
	if e is InputEventMouseMotion and _pmap_mouse and pmap_3d and not DisplayServer.is_touchscreen_available():
		if map3d != null: map3d.pan_by(e.relative, _pmap_pic.size.x, pmap_yaw, pmap_zoom)   # (left-drag pans too; no turning)
		return true
	if e is InputEventMouseMotion and _pmap_mouse and pmap_zoom > 1.0 and not DisplayServer.is_touchscreen_available():
		pmap_c -= e.relative / (_pmap_pic.size * pmap_zoom)
		_pmap_clamp()
		return true
	return false

## v13.264 (owner: "the Alien: Isolation map icons - lifts, lock pads, keycards, terminals, exits - a library of icons and
## their functions on our maps"): the deck plan's icons. Lifts and the way out always show; card pads and service
## terminals once you have been in that room (the map fills in as you explore).
var map_icons_drawn := {}   # (tests) icons drawn on the deck plan by kind
func _map_icon(kind: String, at: Vector2, col: Color, r := 8.0, count := true) -> void:
	if count: map_icons_drawn[kind] = int(map_icons_drawn.get(kind, 0)) + 1
	match kind:
		"lift":   # a car with up / down arrows
			draw_rect(Rect2(at - Vector2(r, r), Vector2(r, r) * 2.0), Color(0.05, 0.05, 0.02, 0.85))
			draw_rect(Rect2(at - Vector2(r, r), Vector2(r, r) * 2.0), col, false, 2.0)
			draw_colored_polygon(PackedVector2Array([at + Vector2(0, -r * 0.8), at + Vector2(r * 0.5, -r * 0.15), at + Vector2(-r * 0.5, -r * 0.15)]), col)
			draw_colored_polygon(PackedVector2Array([at + Vector2(0, r * 0.8), at + Vector2(r * 0.5, r * 0.15), at + Vector2(-r * 0.5, r * 0.15)]), col)
		"pad":   # a lock pad: a small keypad in its card colour
			draw_rect(Rect2(at - Vector2(r * 0.7, r * 0.9), Vector2(r * 1.4, r * 1.8)), Color(0.03, 0.03, 0.05, 0.9))
			draw_rect(Rect2(at - Vector2(r * 0.7, r * 0.9), Vector2(r * 1.4, r * 1.8)), col, false, 2.0)
			for i in 2:
				for j in 2: draw_circle(at + Vector2(-r * 0.3 + i * r * 0.6, -r * 0.35 + j * r * 0.6), r * 0.16, col)
		"terminal":   # a screen on a stand
			draw_rect(Rect2(at + Vector2(-r, -r * 0.9), Vector2(r * 2.0, r * 1.3)), Color(0.02, 0.06, 0.1, 0.9))
			draw_rect(Rect2(at + Vector2(-r, -r * 0.9), Vector2(r * 2.0, r * 1.3)), col, false, 2.0)
			draw_line(at + Vector2(0, r * 0.4), at + Vector2(0, r * 0.9), col, 2.0)
			draw_line(at + Vector2(-r * 0.5, r * 0.9), at + Vector2(r * 0.5, r * 0.9), col, 2.0)
		"exit":   # a door with an arrow out
			draw_rect(Rect2(at + Vector2(-r * 0.8, -r), Vector2(r * 1.1, r * 2.0)), Color(0.02, 0.08, 0.03, 0.9))
			draw_rect(Rect2(at + Vector2(-r * 0.8, -r), Vector2(r * 1.1, r * 2.0)), col, false, 2.0)
			draw_line(at + Vector2(-r * 0.2, 0), at + Vector2(r * 1.1, 0), col, 2.5)
			draw_colored_polygon(PackedVector2Array([at + Vector2(r * 1.3, 0), at + Vector2(r * 0.7, -r * 0.45), at + Vector2(r * 0.7, r * 0.45)]), col)

func _map_icons(mr: Rect2, to_map: Callable, deck: String, fl: Dictionary) -> void:
	map_icons_drawn = {}
	var seen: Dictionary = space.board.get("seen", {})
	var on_deck := func(k: String) -> bool: return Boarding.ROOMS.has(k) and Boarding.deck_name(float(Boarding.ROOMS[k]["y"][0])) == deck
	var mid := func(k: String) -> Vector2:
		var r: Array = Boarding.ROOMS[k]["r"]
		return to_map.call((float(r[0]) + float(r[1])) * 0.5, (float(r[2]) + float(r[3])) * 0.5)
	var F: Dictionary = Boarding.INFO.get("fleet", {})
	for e in F.get("elev", []):   # LIFTS (always: you need them to find your way)
		for k in e.get("rooms", []):
			if on_deck.call(str(k)): _map_icon("lift", mid.call(str(k)), Color(1.0, 0.85, 0.2), 8.0)
	for d in space.board_doors:   # CARD PADS, in the rooms you have seen
		if int(d.get("key", 0)) <= 0 or not d.has("pads"): continue
		for at: Vector3 in d["pads"]:
			var rk := Boarding.room_at(at)
			if rk == "" or not on_deck.call(rk) or not seen.has(rk): continue
			_map_icon("pad", to_map.call(at.x, at.z), ShipInterior.KEY_COL[int(d["key"])], 6.0)
	if Boarding.INFO.has("cards"):   # (a station of the tabletop's rooms: its signs; a ship has none)
		for sp in space.station_spots:
			var rs := str(sp.get("room", ""))
			if rs == "" or not on_deck.call(rs) or not seen.has(rs): continue
			var qs: Vector2 = mid.call(rs)
			_map_icon("terminal", qs, CYAN_HI, 7.0)
			_text(qs + Vector2(10, 4), str(sp["label"]), 9, Color(CYAN_HI, 0.9))
	elif bool(Boarding.INFO.get("station", false)):   # SERVICE TERMINALS (a station's shops, medical, missions ...): one per service, its biggest room
		var best := {}
		for k in Boarding.ROOMS:
			if not seen.has(k) or not on_deck.call(k): continue
			var lab := str(Boarding.ROOMS[k].get("label", ""))
			for sv in SpaceSystem.STATION_ROOM_SCREENS:
				if lab.containsn(str(sv[0])) and not lab.containsn("Crew Room"):
					var r: Array = Boarding.ROOMS[k]["r"]
					var ar: float = (float(r[1]) - float(r[0])) * (float(r[3]) - float(r[2]))
					if not best.has(sv[2]) or ar > float(best[sv[2]][1]): best[sv[2]] = [k, ar]
					break
		for nm in best:
			var q: Vector2 = mid.call(str(best[nm][0]))
			_map_icon("terminal", q, CYAN_HI, 7.0)
			_text(q + Vector2(10, 4), str(nm), 9, Color(CYAN_HI, 0.9))
	var ex := str((F.get("exit", {}) as Dictionary).get("room", "sbay"))   # THE WAY OUT
	if on_deck.call(ex): _map_icon("exit", mid.call(ex), Color(0.35, 1.0, 0.5), 9.0)
	# the key, bottom right
	var lx := mr.end.x - 430.0
	var ly := mr.end.y - 28.0
	for it in [["lift", "LIFT", Color(1.0, 0.85, 0.2)], ["pad", "CARD PAD", ShipInterior.KEY_COL[1]], ["terminal", "TERMINAL", CYAN_HI], ["exit", "WAY OUT", Color(0.35, 1.0, 0.5)]]:
		_map_icon(str(it[0]), Vector2(lx, ly), it[2], 6.0, false)
		_text(Vector2(lx + 12, ly + 4), str(it[1]), 9, Color(it[2], 0.9))
		lx += 104.0

func _fleet_map(mr: Rect2) -> void:
	var deck := Boarding.deck_name(Boarding.deck_y(space.player.global_position))   # v13.96: the deck you are on
	var path := str((Boarding.INFO.get("plan_tex_decks", {}) as Dictionary).get(deck, Boarding.INFO["plan_tex"]))
	if _plan_tex_path != path:
		_plan_tex_path = path
		_plan_tex = load(path) if ResourceLoader.exists(path) else null
	if fmap_full():
		_fleet_map_full(mr, deck)
		return
	draw_rect(mr.grow(-2), Color(0.01, 0.035, 0.09))
	_box(mr, Color(0.01, 0.04, 0.1, 1.0), Color(CYAN, 0.8), 12, 2)
	_text(mr.position + Vector2(18, 34), str(space.board.get("ship", "SHIP")).to_upper(), 22, WHITE)
	_text(mr.position + Vector2(18, 54), "DECK PLAN  ·  " + deck, 12, Color(CYAN_HI, 0.8))
	_pill("pmap_close", "CLOSE", false, CYAN)
	var pm: Dictionary = Boarding.INFO["plan_map"]
	var inner := Rect2(mr.position + Vector2(18, 64), mr.size - Vector2(36, 76))
	var aspect: float = float(pm["w"]) / maxf(1.0, float(pm["h"]))
	var sz := Vector2(inner.size.y * aspect, inner.size.y)
	if sz.x > inner.size.x: sz = Vector2(inner.size.x, inner.size.x / aspect)
	var pic := Rect2(inner.position + (inner.size - sz) * 0.5, sz)
	_pmap_pic = pic
	_pill("pmap_view", "PLAN" if pmap_3d else "3D MAP", false, CYAN)
	if pmap_3d:
		_pmap_pic = inner
		_fleet_map3d(inner)
		return
	if map3d != null: map3d.pause()
	_pmap_clamp()
	var z := pmap_zoom
	var v0 := pmap_c - Vector2(0.5, 0.5) / z     # the shown part of the plan (0..1)
	if _plan_tex != null:
		var ts := _plan_tex.get_size()
		draw_texture_rect_region(_plan_tex, pic, Rect2(v0 * ts, ts / z))
	var to_map := func(x: float, zz: float) -> Vector2:
		var px := x / float(pm["scale"]) + float(pm["ax"])
		var py := zz / float(pm["scale"]) + float(pm["cy"])
		var uv := Vector2(px / float(pm["w"]), py / float(pm["h"]))
		var q: Vector2 = pic.position + (uv - v0) * z * pic.size
		return q.clamp(pic.position, pic.end)   # (zoomed in: off the shown part, held at its edge)
	var fl: Dictionary = space.board.get("fleet", {})
	var bc = fl.get("beacon")
	if bc != null and is_instance_valid(bc):   # the next place to go: a gold diamond
		var bp: Vector2 = to_map.call((bc as Node3D).global_position.x, (bc as Node3D).global_position.z)
		var pr := 9.0 + 2.0 * sin(t * 5.0)
		var bdeck := Boarding.deck_name(Boarding.deck_y((bc as Node3D).global_position - Vector3(0, 15.0, 0)))
		draw_colored_polygon(PackedVector2Array([bp + Vector2(0, -pr), bp + Vector2(pr, 0), bp + Vector2(0, pr), bp + Vector2(-pr, 0)]), GOLD if bdeck == deck else Color(GOLD, 0.35))
		if bdeck != deck: _text(bp + Vector2(12, 4), bdeck, 10, Color(GOLD, 0.8))
	var pp: Vector3 = space.player.global_position   # you: an arrow the way you face
	var yv: Vector2 = to_map.call(pp.x, pp.z)
	var f3: Vector3 = -space.player.global_basis.z
	var fv := Vector2(f3.x, f3.z).normalized() if Vector2(f3.x, f3.z).length() > 0.01 else Vector2(0, -1)
	draw_colored_polygon(PackedVector2Array([yv + fv * 12.0, yv + fv.orthogonal() * 7.0 - fv * 6.0, yv - fv.orthogonal() * 7.0 - fv * 6.0]), WHITE)
	draw_arc(yv, 14.0, 0, TAU, 20, Color(CYAN_HI, 0.9), 2.0)
	if Data.MAP_ICONS: _map_icons(mr, to_map, deck, fl)   # v13.264
	for k in range(1, maxi(4, (fl.get("cards", []) as Array).size())):   # the cards you carry (bottom left, clear of CLOSE)
		var has: bool = (fl.get("cards", []) as Array).size() > k and bool(fl["cards"][k])
		var cr := Rect2(Vector2(mr.position.x + 18 + (k - 1) * 68, mr.end.y - 40), Vector2(60, 22))
		draw_rect(cr, Color(ShipInterior.KEY_COL[k], 0.9 if has else 0.15))
		draw_rect(cr, Color(ShipInterior.KEY_COL[k], 0.9), false, 1.5)
		_text(cr.position + Vector2(0, 16), ShipInterior.KEY_NAME[k], 10, Color(0.05, 0.05, 0.05) if has else Color(ShipInterior.KEY_COL[k], 0.8), HORIZONTAL_ALIGNMENT_CENTER, 60)

# ------------------------------------------------------------------ v13.382: the ship map, the system map's look
## Owner (Dec 1 2026): "it needs to have the overall interface ... the letters so you can pinpoint exactly where
## you're at on the grid ... the only thing different: the comms right there where you can call Aurora, because she's
## the one that tells you where to go." The 3D ship map fills the screen like the system map: the title and your
## square up top with COMMS · CALL AURORA, PLAN and CLOSE; the room list (GPS: tap a room to go) on the left; the
## lettered A-J / 1-10 grid in gold on the deck; OVERHEAD and -, +, FIT along the bottom.
var _fmap_list: Array = []    # the room keys of the list, in the order drawn

func fmap_full() -> bool:
	return pmap_3d and _fleet_map_open() and space.board.has("fleet")

func _fmap_geo(mr: Rect2) -> Dictionary:
	var bh := 50.0
	var top := mr.position.y + 10.0
	var b := {}
	b["pmap_close"] = Rect2(mr.end.x - 10 - 130, top, 130, bh)
	b["pmap_view"] = Rect2(b["pmap_close"].position.x - 10 - 120, top, 120, bh)
	b["pmap_call"] = Rect2(b["pmap_view"].position.x - 10 - 230, top, 230, bh)
	var lw := minf(320.0, mr.size.x * 0.28)
	var head := Rect2(mr.position.x + 10, top + bh + 12, lw, 44)
	var by := mr.end.y - 56.0
	var lst := Rect2(head.position.x, head.end.y + 4, lw, by - 10 - head.end.y - 4)
	b["pmap_tilt"] = Rect2(mr.position.x + 10, by, 150, 46)
	b["pmap_fit"] = Rect2(mr.end.x - 10 - 46, by, 46, 46)
	b["pmap_zin"] = Rect2(b["pmap_fit"].position.x - 8 - 46, by, 46, 46)
	b["pmap_zout"] = Rect2(b["pmap_zin"].position.x - 8 - 46, by, 46, 46)
	var area := Rect2(lst.end.x + 10, head.position.y, mr.end.x - 10 - lst.end.x - 10, by - 8 - head.position.y)
	var nd := fmap_decks().size() if is_instance_valid(space) else 0
	if nd > 1:   # v13.536: the floor tabs, a column at the right
		var tw2 := 118.0
		for i in nd: b["pmap_floor%d" % i] = Rect2(area.end.x - tw2, area.position.y + i * 50.0, tw2, 44)
		area.size.x -= tw2 + 8.0
	var pic := area
	var fs := Rect2(b["pmap_call"].position.x - 10 - 176, top + 3, 176, 44)   # the FULL SCREEN button's place (fs_button.gd)
	return {"fs": fs, "btn": b, "head": head, "list": lst, "pic": pic, "rows": maxi(0, int((lst.size.y - 64 - 110) / 42.0))}

## The rooms of the deck you are on (not the halls), nearest first: [key, label, cell, metres].
var _fmap_reps := {}
var _fmap_reps_n := -1
var fmap_view := ""   # v13.536: the floor the map shows ("" = the one you are on)
## v13.536: [y, name] of each floor, top first
func fmap_decks() -> Array:
	var dl: Array = (Boarding.INFO.get("deck_names", []) as Array).duplicate()
	dl.sort_custom(func(a, b): return float(a[0]) > float(b[0]))
	return dl
func fmap_view_y() -> float:
	var you_y := Boarding.deck_y(space.player.global_position)
	if fmap_view == "": return you_y
	for d in fmap_decks():
		if str(d[1]) == fmap_view: return float(d[0])
	return you_y
func _fmap_rooms() -> Array:
	var pp: Vector3 = space.player.global_position
	var dk := Boarding.deck_name(fmap_view_y())
	var fl0: Dictionary = space.board.get("fleet", {})
	var out: Array = []
	if _fmap_reps_n != Boarding.ROOMS.size():   # v13.535: worked out once per ship
		_fmap_reps = ShipMap3D.room_reps(Boarding.ROOMS)
		_fmap_reps_n = Boarding.ROOMS.size()
	var reps: Dictionary = _fmap_reps
	for k in Boarding.ROOMS:
		var R: Dictionary = Boarding.ROOMS[k]
		if bool(R.get("hex", false)) or bool(R.get("flow", false)) or bool(R.get("conn", false)): continue
		if Boarding.deck_name(float(R["y"][0])) != dk: continue
		if ShipMap3D.is_piece(str(k), reps): continue
		if map3d != null and map3d.slabs.has(k) and not map3d.known(str(k), fl0.get("seen", {})): continue   # v13.536: fog of war   # v13.535: a room's box pieces are not rooms of their own
		var r: Array = R["r"]
		var c := Vector3((float(r[0]) + float(r[1])) * 0.5, pp.y, (float(r[2]) + float(r[3])) * 0.5)
		if map3d != null and map3d.slabs.has(k): c = (map3d.slabs[k] as Node).get_meta("mid", c) as Vector3
		c.y = pp.y
		var lab := str(k)
		if map3d != null and map3d.slabs.has(k): lab = str((map3d.slabs[k] as Node).get_meta("label", k))
		var mrk0 := str((fl0.get("map_rooms", {}) as Dictionary).get(dk, ""))
		if mrk0 != "" and ShipMap3D.room_base(mrk0) == ShipMap3D.room_base(str(k)) and not (fl0.get("mapped", {}) as Dictionary).has(dk): lab = "MAP DATA"   # v13.536
		out.append([str(k), lab, map3d.grid_cell(c) if map3d != null else "", c.distance_to(pp)])
	out.sort_custom(func(a, b): return float(a[3]) < float(b[3]))
	_fmap_list = out.map(func(o): return o[0])
	return out

func _fleet_map_full(mr: Rect2, deck: String) -> void:
	var g := _fmap_geo(mr)
	var fl: Dictionary = space.board.get("fleet", {})
	var pp: Vector3 = space.player.global_position
	draw_rect(mr, Color(0.01, 0.03, 0.07))
	draw_rect(mr, Color(CYAN, 0.5), false, 2.0)
	var pic: Rect2 = g["pic"]
	_pmap_pic = pic
	_fleet_map3d(pic)   # the model, room names, your marker, Aurora's line (and the map's own legend / cards are moved off: see below)
	if map3d == null: return
	# the lettered grid on the deck
	var sq: Rect2 = map3d.grid_square()
	var dy := fmap_view_y()   # v13.536: the floor you picked
	var on_deck := absf(dy - Boarding.deck_y(pp)) < 1.0
	var n: int = ShipMap3D.GRID_N
	var w := sq.size.x / n
	var to := func(x: float, z: float):
		var q = map3d.on_pic(x, z, dy)
		return null if q == null else pic.position + (q as Vector2) / Vector2(map3d.size) * pic.size
	var lines := PackedVector2Array()
	for i in range(0, n + 1):
		var v := i * w
		var a = to.call(sq.position.x + v, sq.position.y)
		var b = to.call(sq.position.x + v, sq.end.y)
		var c = to.call(sq.position.x, sq.position.y + v)
		var d = to.call(sq.end.x, sq.position.y + v)
		if a != null and b != null: lines.append_array([a, b])
		if c != null and d != null: lines.append_array([c, d])
	if lines.size() >= 2: draw_multiline(lines, Color(CYAN, 0.32), 1.4)
	var cn: Array = [to.call(sq.position.x, sq.position.y), to.call(sq.end.x, sq.position.y), to.call(sq.end.x, sq.end.y), to.call(sq.position.x, sq.end.y)]
	if not cn.has(null):
		var border := PackedVector2Array([cn[0], cn[1], cn[2], cn[3], cn[0]])
		draw_polyline(border, Color(CYAN, 0.3), 7.0)
		draw_polyline(border, Color(CYAN.lightened(0.35), 0.9), 2.2)
	# your square lit, and a ring where you stand
	var yc := int(floor((pp.x - sq.position.x) / w))
	var yr := int(floor((pp.z - sq.position.y) / w))
	if on_deck and yc >= 0 and yr >= 0 and yc < n and yr < n:
		var q: Array = [to.call(sq.position.x + yc * w, sq.position.y + yr * w), to.call(sq.position.x + (yc + 1) * w, sq.position.y + yr * w), to.call(sq.position.x + (yc + 1) * w, sq.position.y + (yr + 1) * w), to.call(sq.position.x + yc * w, sq.position.y + (yr + 1) * w)]
		if not q.has(null):
			draw_colored_polygon(PackedVector2Array(q), Color(CYAN_HI, 0.22))
			draw_polyline(PackedVector2Array(q + [q[0]]), Color(WHITE, 0.9), 2.0)
	var yo = to.call(pp.x, pp.z) if on_deck else null
	if yo != null:
		draw_arc(yo, 11.0 + 2.0 * sin(t * 5.0), 0, TAU, 24, Color(WHITE, 0.95), 2.5)
		_text((yo as Vector2) + Vector2(-30, -16), "YOU", 12, WHITE, HORIZONTAL_ALIGNMENT_CENTER, 60)
	var gold := Color(1.0, 0.82, 0.25, 0.95)
	var cen: Vector2 = pic.get_center()
	for i in n:
		var mid := (i + 0.5) * w
		for at in [to.call(sq.position.x + mid, sq.position.y), to.call(sq.position.x + mid, sq.end.y)]:
			if at != null and pic.grow(-6).has_point(at): _text((at as Vector2) + ((at as Vector2) - cen).normalized() * 14.0 + Vector2(-20, 6), "ABCDEFGHIJ"[i], 16, gold, HORIZONTAL_ALIGNMENT_CENTER, 40)
		for at in [to.call(sq.position.x, sq.position.y + mid), to.call(sq.end.x, sq.position.y + mid)]:
			if at != null and pic.grow(-6).has_point(at): _text((at as Vector2) + ((at as Vector2) - cen).normalized() * 16.0 + Vector2(-20, 6), str(i + 1), 16, gold, HORIZONTAL_ALIGNMENT_CENTER, 40)
	# the top bar: the ship, the deck and your square
	var cell: String = map3d.grid_cell(pp)
	var tw: float = g["fs"].position.x - mr.position.x - 28.0
	_text(mr.position + Vector2(18, 32), str(space.board.get("ship", "SHIP")).to_upper(), 19, WHITE, HORIZONTAL_ALIGNMENT_LEFT, tw)
	var vdeck := Boarding.deck_name(dy)
	var mtag := "" if not Data.SHIP_MAP_FOG else ("  ·  MAPPED" if (fl.get("mapped", {}) as Dictionary).has(vdeck) else ("  ·  FIND A TERMINAL" if Boarding.INFO.has("terminal") else "  ·  FIND THE MAP ROOM"))
	_text(mr.position + Vector2(18, 56), vdeck + ((("  ·  YOU ARE IN " + cell) if cell != "" else "") if on_deck else "  ·  VIEWING") + mtag, 15, Color(1.0, 0.82, 0.25), HORIZONTAL_ALIGNMENT_LEFT, tw)
	_fmap_floor_tabs(g, fl)
	_pill("pmap_call", "COMMS · CALL AURORA", on_call_evee(), Color(1.0, 0.82, 0.25), "she tells you where to go")
	_pill("pmap_view", "PLAN", false, CYAN)
	_pill("pmap_close", "CLOSE", false, CYAN)
	# the room list (GPS)
	var head: Rect2 = g["head"]
	draw_rect(head, Color(0.02, 0.06, 0.1, 0.9))
	draw_rect(head, Color(CYAN, 0.6), false, 2)
	var rows: Array = _fmap_rooms()
	_text(head.position + Vector2(12, 29), "▾ ROOMS  ·  %d" % rows.size(), 17, CYAN, HORIZONTAL_ALIGNMENT_LEFT, head.size.x - 24)
	var lst: Rect2 = g["list"]
	draw_rect(lst, Color(0.01, 0.04, 0.09, 0.88))
	draw_rect(lst, Color(CYAN, 0.35), false, 2)
	var pick: Dictionary = fl.get("pick", {})
	var going := str(pick.get("label", "")) if not pick.is_empty() else (str(fl.get("wp_label", "")) if bool(fl.get("wp_on", false)) else "")
	var gr := Rect2(lst.position + Vector2(6, 6), Vector2(lst.size.x - 12, 50))
	draw_rect(gr, Color(1.0, 0.82, 0.25, 0.16 if going != "" else 0.05))
	_text(gr.position + Vector2(8, 20), ("GOING TO: " + going) if going != "" else "NO WAYPOINT", 14, WHITE if going != "" else Color(WHITE, 0.6), HORIZONTAL_ALIGNMENT_LEFT, gr.size.x - 16)
	_text(gr.position + Vector2(8, 41), "GPS  ·  TAP A ROOM TO GO" if going == "" or not pick.is_empty() else "Aurora's waypoint  ·  tap a room to go", 11, Color(CYAN_HI, 0.8), HORIZONTAL_ALIGNMENT_LEFT, gr.size.x - 16)
	for i in mini(rows.size(), int(g["rows"])):
		var rr: Rect2 = buttons.get("pmap_room%d" % i, Rect2())
		if rr.size.x <= 0.0: continue
		var on: bool = str(pick.get("key", "")) == str(rows[i][0])
		draw_rect(rr, Color(1.0, 0.82, 0.25, 0.3) if on else Color(CYAN, 0.08 if not held.has("pmap_room%d" % i) else 0.3))
		_text(rr.position + Vector2(8, 17), str(rows[i][1]).to_upper(), 13, Color(1.0, 0.85, 0.3) if on else (Data.SHIP_MAP_ROOM_COL if str(rows[i][1]) == "MAP DATA" else WHITE), HORIZONTAL_ALIGNMENT_LEFT, rr.size.x - 70)
		_text(rr.position + Vector2(8, 33), "%d m" % int(rows[i][3]), 11, Color(CYAN_HI, 0.75), HORIZONTAL_ALIGNMENT_LEFT, 100)
		_text(rr.position + Vector2(rr.size.x - 60, 25), str(rows[i][2]), 16, Color(1.0, 0.82, 0.25), HORIZONTAL_ALIGNMENT_RIGHT, 52)
	var ly := lst.end.y - 103.0   # the legend, at the foot of the list
	for row in [[ShipMap3D.COL["mech"], "MECH"], [ShipMap3D.COL["pilot"], "PILOT"], [ShipMap3D.COL["lift"], "LIFT"], [Color(ShipMap3D.FOG, 0.5), "NOT SEEN"], [Data.SHIP_MAP_ROOM_COL, "MAP DATA ROOM"]]:
		draw_rect(Rect2(lst.position.x + 10, ly, 14, 11), row[0])
		_text(Vector2(lst.position.x + 30, ly + 10), row[1], 11, Color(WHITE, 0.85))
		ly += 19.0
	# the bottom bar: OVERHEAD, the cards you carry, the hint, -, +, FIT
	_pill("pmap_tilt", "OVERHEAD" if pmap_pitch < 1.3 else "ANGLED", false, CYAN)
	for id in ["pmap_zout", "pmap_zin", "pmap_fit"]: _pill(id, {"pmap_zout": "−", "pmap_zin": "+", "pmap_fit": "FIT"}[id], false, CYAN)
	var cx: float = g["btn"]["pmap_tilt"].end.x + 12.0
	for k in range(1, maxi(4, (fl.get("cards", []) as Array).size())):
		var has: bool = (fl.get("cards", []) as Array).size() > k and bool(fl["cards"][k])
		var cr := Rect2(Vector2(cx + (k - 1) * 66, g["btn"]["pmap_tilt"].position.y + 12), Vector2(60, 22))
		draw_rect(cr, Color(ShipInterior.KEY_COL[k], 0.9 if has else 0.15))
		draw_rect(cr, Color(ShipInterior.KEY_COL[k], 0.9), false, 1.5)
		_text(cr.position + Vector2(0, 16), ShipInterior.KEY_NAME[k], 10, Color(0.05, 0.05, 0.05) if has else Color(ShipInterior.KEY_COL[k], 0.8), HORIZONTAL_ALIGNMENT_CENTER, 60)

## v13.536 (owner: "the map should have different floor levels to choose from"): a lift-panel column of floors at the
## map's right edge, top floor first; yours is marked YOU, mapped floors MAPPED
func _fmap_floor_tabs(g: Dictionary, fl: Dictionary) -> void:
	var dl := fmap_decks()
	var you := Boarding.deck_name(Boarding.deck_y(space.player.global_position))
	var view := Boarding.deck_name(fmap_view_y())
	for i in dl.size():
		var id := "pmap_floor%d" % i
		if not (g["btn"] as Dictionary).has(id): continue
		var r: Rect2 = g["btn"][id]
		var dn := str(dl[i][1])
		var short := dn.get_slice(" - ", 0)
		var on := dn == view
		var col := CYAN if dn != you else Color(1.0, 0.82, 0.25)
		_box(r, Color(col, 0.35) if on else PANEL, Color(col, 0.95 if on else 0.6), 8, 2)
		_text(r.position + Vector2(0, 19), short, 14, WHITE, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		var sub := "YOU" if dn == you else ("MAPPED" if (fl.get("mapped", {}) as Dictionary).has(dn) else ("" if not Data.SHIP_MAP_FOG else "?"))
		if dn == you and (fl.get("mapped", {}) as Dictionary).has(dn): sub = "YOU · MAPPED"
		_text(r.position + Vector2(0, 35), sub, 10, Color(col.lightened(0.2), 0.95), HORIZONTAL_ALIGNMENT_CENTER, r.size.x)

func on_call_evee() -> bool:
	return str(slots["r"].get("from", "")).begins_with(str(Data.CHARACTERS["assistant"]["name"]))

func fmap_fs_rect() -> Rect2:
	return _fmap_geo(planet_map_rect())["fs"] if fmap_full() else Rect2()
