extends Control
## Docked base screens: Hub, Equipment Dealer, Ship Dealer, Repair/Resupply. Map and Launch are handled by main.

signal launch_requested
signal record_cleared(faction: String)   # v13.345: the Fixer cleared your record with a faction (main makes its ships stand down)
signal creator_finished   # v12.90: START FLYING in the PILOT CREATOR
signal escape_requested(faction: String)   # v12.30: the 3D on-foot escape (main runs it)
signal map_requested
signal galaxy_requested   # v3.1: the GALAXY MAP tile on HOME
signal descend_requested(planet_id: String, location_id: String)
signal walk_requested(station_id: String)   # v13.02: walk the rebuilt station you are docked at (StationInterior)
signal room_walk_requested(room_id: String)   # v13.486: walk a built 3D room (RoomWalk)
signal interior_requested(ship_id: String)   # v12.97: walk a fleet ship's deck plan (ShipInterior)

const CYAN := Color(0.4, 0.86, 1.0)
const HudStick := preload("res://scripts/hud.gd")
const GOLD := Color(1.0, 0.82, 0.4)
const INK := Color(0.03, 0.07, 0.12, 0.74)
const TAB_H := 54.0        # v3.1: the tab bar
const TOP_Y := 56.0        # v11.2 (owner: "push the station title up a little"; was 68). v3.1: station name, credits and LAUNCH sit under the tabs
const CONTENT_Y := 140.0   # v3.1: where the page starts
const TILE_H := 150.0      # v3.1: the picture tiles along the bottom of HOME

var base: Dictionary = {} # station or planet info from Data
var kind := "station"
var screen := "hub"
var font: Font = ThemeDB.fallback_font
var theme_obj: Theme
var left: BoxContainer   # v3.1: the tab bar along the top (was the menu column)
var subtabs: HBoxContainer   # v8.2: the pages of the active category
var content: Control
var status: Label
var header: Label
var subheader: Label
var credits_label: Label
var launch_btn: Button   # v1.5k: always there, upper right
var board_tab := "missions"   # v1.5k: the MISSION BOARD's open tab: "missions" | "bounty"
var preview_vp: SubViewport
var preview_pivot: Node3D
var _bay_art_node: Control
var _bay_node: Control
var bay_yaw := 0.0    # v2.6: the hangar turntable's turn
var bay_hold := 0.0   # s the turntable waits after you drag it or pick a slot
var preview_key := ""
var t := 0.0
# ship inspector: tap the showroom (or VIEW) to look the ship over: drag to turn it, pinch / wheel to zoom, full stats
var asst_hit: Control
var crew: StationCrew   # v11.14
var alarm_btn: Button   # v11.18
var sell_all_btn: Button   # v13.296 (owner: "at any station, a SELL ALL inventory option")
var walk_btn: Button    # v13.02
var supplies_btn: Button   # v13.187: SUPPLIES in the docking bay
var dock_bay: bool = Data.DOCK_TO_BAY   # v13.187 (the older route tests dock onto the station page: HL_DOCKBAY tests the bay)
var deck_mode := false   # v13.165: opened from a sign on the station's deck (LAUNCH reads BACK TO DECK)
var asst: VideoStreamPlayer   # v3.7 (owner): the station assistant, standing in the HOME room
var asst_chat: Panel       # v11.4: the comms bar under the call screen
var phone_frame: Panel     # v13.339: your phone on the right: one frame round the call and its comms bar
var comms_panel: Panel     # v11.4 (owner): CONTACTS / chat LOG, on the left like the flight comms
var comms_view := ""       # "" | "contacts" | "log"
var comms_big := false     # the log brought big into the middle (FULL)
var typing := false        # the type line is out (TYPE)
var talk_side := "r"       # whose call you are talking to
var asst_greeted := false
var calls := {"l": {}, "r": {}}   # v5.6 (owner): the same call screens as in flight: {from, sub, line, face, min}
var call_ctl := {}
var asst_free := false        # v3.8 (owner): hands-free talk (the mic stays open between lines)
var asst_log_open := false    # v3.8: the chat log (folded away by default)
var asst_log: Array = []      # [who, line]
var _speech_t := 0.0
var asst_idle := 0
var crowd: Crowd3D
var crowd_edit: Control   # v12.11: dev tool
var room_view: ColorRect   # v3.5 (owner): the 360 room you stand in
var leftwin: Panel         # v3.5: the left digital window
var look_ui: Control
var look_bar: HBoxContainer
var show_btn: Button       # v3.5: brings the folded windows back
var fs_btn: Button         # v9.9 (owner): FULL SCREEN on the station pages too
var back_hub: Button       # v11.59: ◀ MAIN HUB, on every page but the hub
var device_btn: Button     # v13.338: the work device: PHONE size or TABLET
## v13.338 (owner: "one layout on every screen: the work device on the left, phone size or maximised to a tablet"):
## one setting for every page, kept while you are docked and between stations.
static var device_big := false
var _call_top := -1.0      # v9.9: how far the page starts below the calls stacked at the panel's top
var panels_hidden := false # v3.5: both windows folded away (only the top bar stays)
var look_motion := false   # v3.5: false = drag / stick to look; true = turn the phone
var room_override := ""    # (tests) pretend the station's faction has rooms
var room_yaw := 0.0
var room_pitch := 0.0
var room_idle := 0.0
var room_key := ""
var room_hostile := false   # v9.3: the lockdown version of the room is showing
var _motion0 := -999.0
var _motion_yaw0 := 0.0
var bg_tex: Texture2D     # v1.4s: ONE static picture behind the interface (station's own > faction's > none)
var bg := {}              # Factions.hub_background() of the place you are docked at
var inspect: Control = null
var insp_id := ""
var insp_pivot: Node3D
var insp_cam: Camera3D
var insp_yaw := 0.7
var insp_pitch := 0.25
var insp_dist := 18.0
var insp_stats: RichTextLabel
var _touches := {}   # index -> position (for pinch)
var _pinch0 := 0.0

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme_obj = _make_theme()
	theme = theme_obj
	room_view = ColorRect.new()
	room_view.name = "RoomView"
	room_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	room_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rm := ShaderMaterial.new()
	rm.shader = Shader.new()
	rm.shader.code = ROOM_SHADER
	room_view.material = rm
	room_view.visible = false
	add_child(room_view)
	asst = VideoStreamPlayer.new()   # v3.7: in front of the room, behind the windows
	asst.name = "Assistant"
	asst.expand = true
	asst.volume_db = -80.0
	asst.visible = false
	var am := ShaderMaterial.new()
	am.shader = Shader.new()
	am.shader.code = ASST_SHADER
	am.set_shader_parameter("key", Data.ASST_KEY)
	asst.material = am
	asst.finished.connect(_asst_next)
	asst.mouse_filter = Control.MOUSE_FILTER_IGNORE   # v5.7: she is big now; only her body takes a tap (asst_hit)
	asst_hit = Control.new()
	asst_hit.name = "AssistantHit"
	asst_hit.mouse_filter = Control.MOUSE_FILTER_STOP
	asst_hit.gui_input.connect(func(e: InputEvent):
		if (e is InputEventMouseButton and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT and not (e as InputEventMouseButton).pressed) \
				or (e is InputEventScreenTouch and not (e as InputEventScreenTouch).pressed): asst_talk())
	add_child(asst)
	add_child(asst_hit)
	crew = StationCrew.new()   # v11.14 (owner): the faction's crew stand in the rooms like Aurora
	add_child(crew)
	crew.setup(self)
	crowd = Crowd3D.new()   # v11.84 (owner): a crowd of the rigged 3D characters (toon shaded) on the room's floor
	add_child(crowd)
	crowd.setup(self)
	if Data.DEV_TOOLS:   # v12.11 (owner): the Crowd Edit tool on every room (a dev tool: off before launch)
		crowd_edit = load("res://scripts/crowd_editor.gd").new()
		add_child(crowd_edit)
		crowd_edit.setup(self)
	header = _label(32, Color(1, 1, 1))
	header.position = Vector2(28, TOP_Y)
	add_child(header)
	subheader = _label(15, CYAN)
	subheader.position = Vector2(30, TOP_Y + 44)
	add_child(subheader)
	credits_label = _label(22, GOLD)
	credits_label.anchor_left = 1.0
	credits_label.anchor_right = 1.0
	credits_label.offset_left = -36 - 250   # (v5.3: the box hugs the credits)
	credits_label.offset_right = -36
	credits_label.offset_top = 12   # v8.2 (owner's mockup): the credits sit up in the top bar, right
	credits_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(credits_label)
	# v1.5k: LAUNCH is always on screen (upper right, under the credits), on every page: you can never be stuck here
	launch_btn = Button.new()
	launch_btn.name = "LaunchButton"
	launch_btn.text = "LAUNCH"
	launch_btn.anchor_left = 1.0
	launch_btn.anchor_right = 1.0
	launch_btn.offset_left = -36 - Data.HUB_LAUNCH_SIZE.x
	launch_btn.offset_right = -36
	launch_btn.offset_top = TOP_Y
	launch_btn.offset_bottom = TOP_Y + Data.HUB_LAUNCH_SIZE.y
	launch_btn.add_theme_font_size_override("font_size", Data.ts(26))
	launch_btn.add_theme_color_override("font_color", Color(1, 1, 1))
	launch_btn.add_theme_color_override("font_hover_color", Color(1, 1, 1))
	var lsb := StyleBoxFlat.new()
	lsb.bg_color = Color(0.12, 0.62, 0.28)
	lsb.border_color = Color(0.55, 1.0, 0.65)
	lsb.set_border_width_all(3)
	lsb.set_corner_radius_all(10)
	launch_btn.add_theme_stylebox_override("normal", lsb)
	var lsh := lsb.duplicate() as StyleBoxFlat
	lsh.bg_color = Color(0.18, 0.75, 0.36)
	launch_btn.add_theme_stylebox_override("hover", lsh)
	launch_btn.add_theme_stylebox_override("pressed", lsh)
	launch_btn.pressed.connect(func(): launch_requested.emit())
	# v13.02 (station rebuild): at a station that has been rebuilt, WALK THE STATION under LAUNCH on the station page
	walk_btn = Button.new()
	walk_btn.name = "WalkStation"
	walk_btn.text = "EXPLORE STATION"
	walk_btn.anchor_left = 1.0
	walk_btn.anchor_right = 1.0
	walk_btn.offset_left = -36 - Data.HUB_LAUNCH_SIZE.x
	walk_btn.offset_right = -36
	walk_btn.offset_top = TOP_Y + Data.HUB_LAUNCH_SIZE.y + 10
	walk_btn.offset_bottom = TOP_Y + Data.HUB_LAUNCH_SIZE.y + 10 + 46
	walk_btn.add_theme_font_size_override("font_size", Data.ts(17))
	walk_btn.visible = false
	walk_btn.pressed.connect(func(): walk_requested.emit(walk_target()))   # v13.165: "" = the station's own deck (main)
	add_child(walk_btn)
	# v13.187 (owner: "when you dock you should be in the docking bay 360 ... sometimes people just want to restock and go:
	# a toggle that says SUPPLIES"): in the bay, SUPPLIES (restock, repair) next to LAUNCH; EXPLORE STATION walks in
	supplies_btn = Button.new()
	supplies_btn.name = "SuppliesQuick"
	supplies_btn.text = "SUPPLIES"
	supplies_btn.anchor_left = 1.0
	supplies_btn.anchor_right = 1.0
	supplies_btn.offset_left = -36 - Data.HUB_LAUNCH_SIZE.x
	supplies_btn.offset_right = -36
	supplies_btn.offset_top = TOP_Y + Data.HUB_LAUNCH_SIZE.y + 10 + 56
	supplies_btn.offset_bottom = TOP_Y + Data.HUB_LAUNCH_SIZE.y + 10 + 56 + 46
	supplies_btn.add_theme_font_size_override("font_size", Data.ts(17))
	supplies_btn.visible = false
	supplies_btn.pressed.connect(func(): show_screen("supplies"))
	add_child(supplies_btn)
	# v3.1 (owner's concept art): the station's services as a tab bar along the top
	left = HBoxContainer.new()
	left.name = "Tabs"
	left.anchor_right = 1.0
	left.offset_left = 10
	left.offset_right = -10
	left.offset_top = 6
	left.offset_bottom = 6 + TAB_H - 8
	left.alignment = BoxContainer.ALIGNMENT_CENTER   # v8.2: the five categories in the middle of the top bar
	left.add_theme_constant_override("separation", 6)
	add_child(left)
	subtabs = HBoxContainer.new()   # v8.2: the active category's pages, small, under it
	subtabs.name = "SubTabs"
	subtabs.mouse_filter = Control.MOUSE_FILTER_IGNORE   # v13.76 (owner: "CROWD EDIT doesn't work, nothing happens"): its empty box sat over the button and ate the tap (its own tab buttons still work)
	subtabs.anchor_right = 1.0
	subtabs.offset_top = 6 + TAB_H - 4
	subtabs.offset_bottom = 6 + TAB_H + 28
	subtabs.alignment = BoxContainer.ALIGNMENT_CENTER
	subtabs.add_theme_constant_override("separation", 10)
	add_child(subtabs)
	content = Panel.new()
	content.anchor_left = 0.0
	content.anchor_right = 1.0
	content.anchor_bottom = 1.0
	content.offset_left = 24
	content.offset_top = CONTENT_Y
	content.offset_right = -24
	content.offset_bottom = -66
	add_child(content)
	for lb in [header, subheader, credits_label]: move_child(lb, get_child_count() - 1)   # (drawn over the full-screen hangar)
	for lb in [header, subheader, credits_label]:   # v5.3 (owner): a dark digital box behind the name and the credits so they read
		var gb := StyleBoxFlat.new()
		gb.bg_color = Color(0.01, 0.04, 0.09, 0.78)
		gb.border_color = Color(CYAN, 0.45)
		gb.set_border_width_all(1)
		gb.border_width_left = 3
		tech_cut(gb, 10)
		gb.content_margin_left = 10
		gb.content_margin_right = 10
		gb.content_margin_top = 1
		gb.content_margin_bottom = 2
		lb.add_theme_stylebox_override("normal", gb)
	leftwin = Panel.new()   # v3.5: the left digital window (where you are, your ship, the view buttons)
	leftwin.name = "LeftWindow"
	leftwin.offset_left = 24
	leftwin.offset_top = CONTENT_Y
	leftwin.anchor_right = Data.ROOM_SPLIT
	leftwin.offset_right = -6
	leftwin.anchor_bottom = 1.0
	leftwin.offset_bottom = -66
	leftwin.visible = false
	add_child(leftwin)
	asst_chat = Panel.new()   # v11.4 (owner): the comms bar under the call screen: CONTACTS, LOG, MIC, HANDS-FREE, TYPE
	asst_chat.name = "AssistantChat"
	asst_chat.visible = false
	var csb := StyleBoxFlat.new()   # (solid, so the room under it doesn't fight the words)
	csb.bg_color = Color(0.02, 0.05, 0.1, 0.92)
	csb.border_color = Color(CYAN, 0.6)
	csb.set_border_width_all(2)
	tech_cut(csb, 10)
	asst_chat.add_theme_stylebox_override("panel", csb)
	var cv := VBoxContainer.new()
	cv.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cv.offset_left = 6
	cv.offset_top = 6
	cv.offset_right = -6
	cv.offset_bottom = -6
	cv.add_theme_constant_override("separation", 5)
	asst_chat.add_child(cv)
	var said := _label(16, Color.WHITE)
	said.name = "Said"
	said.visible = false   # (the line shows in the call screen)
	cv.add_child(said)
	var small := StyleBoxFlat.new()   # small buttons: thin margins so three fit across the call's width
	small.bg_color = Color(0.03, 0.1, 0.18, 0.95)
	small.border_color = Color(CYAN, 0.6)
	small.set_border_width_all(1)
	tech_cut(small, 6)
	small.content_margin_left = 3
	small.content_margin_right = 3
	var row1 := HBoxContainer.new()
	row1.add_theme_constant_override("separation", 5)
	cv.add_child(row1)
	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 5)
	cv.add_child(row2)
	var row3 := HBoxContainer.new()
	cv.add_child(row3)
	var mk := func(nm: String, txt: String, row: HBoxContainer, f: Callable) -> Button:
		var bb := Button.new()
		bb.name = nm
		bb.text = txt
		bb.custom_minimum_size = Vector2(0, 40)
		bb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bb.clip_text = true
		bb.add_theme_font_size_override("font_size", Data.ts(13))
		for st in ["normal", "hover", "pressed"]: bb.add_theme_stylebox_override(st, small)
		bb.pressed.connect(f)
		row.add_child(bb)
		return bb
	mk.call("ContactsButton", "CONTACTS", row1, func(): open_comms("" if comms_view == "contacts" else "contacts"))
	(mk.call("ComeButton", "COME HERE", row1, func(): asst_ask("Come here, please.")) as Button).visible = false   # v13.340
	mk.call("LogButton", "LOG", row2, func(): set_log_open(not asst_log_open))
	mk.call("MicButton", "MIC", row2, func(): asst_listen())
	mk.call("TypeButton", "TYPE", row2, func(): set_typing(not typing))
	mk.call("HandsFree", "HANDS-FREE", row3, func(): set_hands_free(not asst_free))
	var row := HBoxContainer.new()   # the type line: only when TYPE is on (the phone keyboard comes up)
	row.name = "TypeRow"
	row.visible = false
	cv.add_child(row)
	var ed := LineEdit.new()
	ed.name = "AskLine"
	ed.placeholder_text = "Say something..."
	ed.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ed.add_theme_font_size_override("font_size", Data.ts(14))
	ed.text_submitted.connect(func(t: String): asst_ask(t))
	row.add_child(ed)
	var sb := Button.new()
	sb.name = "AskSend"
	sb.text = "SEND"
	sb.add_theme_font_size_override("font_size", Data.ts(13))
	for st in ["normal", "hover", "pressed"]: sb.add_theme_stylebox_override(st, small)
	sb.pressed.connect(func(): asst_ask(ed.text))
	row.add_child(sb)
	add_child(asst_chat)
	phone_frame = Panel.new()   # v13.339 (owner: "my phone on the right for calls and contacts, it can minimise away")
	phone_frame.name = "PhoneFrame"
	phone_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	phone_frame.visible = false
	var pfb := StyleBoxFlat.new()
	pfb.bg_color = Data.HUB_DEVICE_BEZEL
	pfb.border_color = Color(0.6, 0.9, 1.0, 0.85)
	pfb.set_border_width_all(2)
	pfb.set_corner_radius_all(Data.HUB_DEVICE_ROUND)
	pfb.corner_detail = 6
	phone_frame.add_theme_stylebox_override("panel", pfb)
	add_child(phone_frame)
	# v11.4 (owner): CONTACTS and the chat LOG come up on the LEFT, like the flight comms; FULL brings the log big into the middle
	comms_panel = Panel.new()
	comms_panel.name = "CommsPanel"
	comms_panel.visible = false
	var cpb := StyleBoxFlat.new()
	cpb.bg_color = Color(0.02, 0.06, 0.12, 0.99)   # (v13.339: solid: it opens over the call on your phone)
	cpb.border_color = Color(CYAN, 0.75)
	cpb.set_border_width_all(2)
	tech_cut(cpb, 12)
	comms_panel.add_theme_stylebox_override("panel", cpb)
	var pv := VBoxContainer.new()
	pv.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pv.offset_left = 10
	pv.offset_top = 8
	pv.offset_right = -10
	pv.offset_bottom = -10
	pv.add_theme_constant_override("separation", 6)
	comms_panel.add_child(pv)
	var ph := HBoxContainer.new()
	ph.add_theme_constant_override("separation", 6)
	pv.add_child(ph)
	var ttl := _label(17, Color.WHITE)
	ttl.name = "CommsTitle"
	ttl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ttl.clip_text = true
	ph.add_child(ttl)
	for bdef in [["CommsFull", "FULL"], ["CommsClose", "X"]]:
		var hb2 := Button.new()
		hb2.name = bdef[0]
		hb2.text = bdef[1]
		hb2.custom_minimum_size = Vector2(64 if bdef[1] == "FULL" else 44, 38)
		hb2.add_theme_font_size_override("font_size", Data.ts(14))
		for st in ["normal", "hover", "pressed"]: hb2.add_theme_stylebox_override(st, small)
		ph.add_child(hb2)
	(ph.get_node("CommsFull") as Button).pressed.connect(func(): comms_big = not comms_big; _place_calls())
	(ph.get_node("CommsClose") as Button).pressed.connect(func(): open_comms(""))
	var psc := ScrollContainer.new()
	psc.name = "CommsScroll"
	psc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	psc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	pv.add_child(psc)
	var pl := VBoxContainer.new()
	pl.name = "CommsList"
	pl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pl.add_theme_constant_override("separation", 6)
	psc.add_child(pl)
	add_child(comms_panel)
	for sd in ["l", "r"]:   # v5.6: a call screen each side, the same look and size as a call in flight
		var cc := Control.new()
		cc.name = "Call_" + sd
		cc.visible = false
		cc.mouse_filter = Control.MOUSE_FILTER_STOP
		var sdd: String = sd
		cc.draw.connect(func(): _draw_call(cc, sdd))
		cc.gui_input.connect(func(e: InputEvent): _call_input(e, sdd))
		add_child(cc)
		call_ctl[sd] = cc
	move_child(asst, room_view.get_index() + 1)   # v5.7: she stands in the room, behind the windows
	move_child(asst_hit, asst_chat.get_index())   # v3.7 (owner): in front of the windows, so a tap on her always reaches her
	alarm_btn = Button.new()   # v11.18 (owner): a red ALARM button on every station screen to test the lockdown fight
	alarm_btn.name = "AlarmButton"
	alarm_btn.text = "⚠ ALARM"
	alarm_btn.position = Vector2(196, 8)
	alarm_btn.size = Vector2(150, 42)
	alarm_btn.add_theme_font_size_override("font_size", Data.ts(16))
	alarm_btn.add_theme_color_override("font_color", Color.WHITE)
	for st in ["normal", "hover", "pressed", "focus"]:
		var rb := StyleBoxFlat.new()
		rb.bg_color = Color(0.75, 0.08, 0.06, 0.95) if st != "pressed" else Color(1.0, 0.2, 0.15)
		rb.border_color = Color(1, 0.6, 0.55)
		rb.set_border_width_all(2)
		rb.set_corner_radius_all(6)
		alarm_btn.add_theme_stylebox_override(st, rb)
	alarm_btn.pressed.connect(test_alarm)
	add_child(alarm_btn)
	sell_all_btn = Button.new()   # v13.296: a gold SELL ALL CARGO button over the station while you carry something it buys
	sell_all_btn.name = "SellAllCargo"
	sell_all_btn.anchor_left = 0.5
	sell_all_btn.anchor_right = 0.5
	sell_all_btn.anchor_top = 1.0
	sell_all_btn.anchor_bottom = 1.0
	sell_all_btn.offset_left = -180
	sell_all_btn.offset_right = 180
	sell_all_btn.offset_top = -176
	sell_all_btn.offset_bottom = -118
	sell_all_btn.add_theme_font_size_override("font_size", Data.ts(20))
	sell_all_btn.add_theme_color_override("font_color", Color(0.1, 0.07, 0.0))
	for st in ["normal", "hover", "pressed", "focus"]:
		var gb := StyleBoxFlat.new()
		gb.bg_color = Color(1.0, 0.8, 0.25, 0.95) if st != "pressed" else Color(1.0, 0.92, 0.5)
		gb.border_color = Color(1, 0.95, 0.7)
		gb.set_border_width_all(2)
		gb.set_corner_radius_all(8)
		sell_all_btn.add_theme_stylebox_override(st, gb)
	sell_all_btn.visible = false
	sell_all_btn.pressed.connect(func():
		status.text = GS.sell_all(str(base["name"]), str(base.get("kind", "station")), GS.system_id)
		Sfx.play("pickup", -6.0)
		show_screen(screen))
	add_child(sell_all_btn)
	show_btn = Button.new()
	show_btn.name = "ShowPanels"
	show_btn.text = "HIDE PANELS"
	show_btn.anchor_top = 1.0
	show_btn.anchor_bottom = 1.0
	show_btn.offset_left = 24
	show_btn.offset_right = 214
	show_btn.offset_top = -64
	show_btn.offset_bottom = -12
	show_btn.add_theme_font_size_override("font_size", Data.ts(16))
	show_btn.visible = false
	show_btn.pressed.connect(func(): set_panels_hidden(not panels_hidden))
	back_hub = Button.new()   # v11.59 (owner: "stuck in a room with no way back"): ◀ MAIN HUB on every page but the hub, always on top
	back_hub.name = "BackToHub"
	back_hub.text = "◀ MAIN HUB"
	back_hub.anchor_top = 1.0
	back_hub.anchor_bottom = 1.0
	back_hub.offset_left = 222
	back_hub.offset_right = 392
	back_hub.offset_top = -64
	back_hub.offset_bottom = -12
	back_hub.add_theme_font_size_override("font_size", Data.ts(16))
	back_hub.add_theme_color_override("font_color", Color(0.55, 1.0, 0.65))
	back_hub.visible = false
	back_hub.pressed.connect(func():
		if panels_hidden: set_panels_hidden(false)
		show_screen("hub"))
	device_btn = Button.new()
	device_btn.name = "DeviceSize"
	device_btn.anchor_top = 1.0
	device_btn.anchor_bottom = 1.0
	device_btn.offset_left = 400
	device_btn.offset_right = 570
	device_btn.offset_top = -64
	device_btn.offset_bottom = -12
	device_btn.add_theme_font_size_override("font_size", Data.ts(16))
	device_btn.visible = false
	device_btn.pressed.connect(func(): set_device_big(not device_big))
	add_child(device_btn)
	look_ui = Control.new()   # v5.7: look mode: the two sticks
	look_ui.name = "LookSticks"
	look_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	look_ui.mouse_filter = Control.MOUSE_FILTER_PASS
	look_ui.visible = false
	look_ui.draw.connect(_draw_look)
	look_ui.gui_input.connect(_look_input)
	add_child(look_ui)
	look_bar = HBoxContainer.new()   # ... and the bar at the bottom centre (where the radar sits in flight)
	look_bar.name = "LookBar"
	look_bar.anchor_left = 0.5
	look_bar.anchor_right = 0.5
	look_bar.anchor_top = 1.0
	look_bar.anchor_bottom = 1.0
	look_bar.offset_left = -170
	look_bar.offset_right = 170
	look_bar.offset_top = -66
	look_bar.offset_bottom = -12
	look_bar.add_theme_constant_override("separation", 8)
	look_bar.visible = false
	if Data.DEV_TOOLS:   # v13.78 (owner: "the crowd edit button needs to be moved onto the bottom column ... I can't even click on it")
		look_bar.offset_left = -360   # (shifted left: FULL SCREEN sits just right of the middle)
		look_bar.offset_right = 110
	for b in [["Panels", "◉ PANELS"], ["Lock", "LOCK"], ["Call", "CALL AURORA"]] + ([["Crowd", "CROWD EDIT"]] if Data.DEV_TOOLS else []):
		var bb := Button.new()
		bb.name = b[0]
		bb.text = b[1]
		bb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bb.add_theme_font_size_override("font_size", Data.ts(14))
		bb.clip_text = true
		look_bar.add_child(bb)
	(look_bar.get_node("Panels") as Button).pressed.connect(func(): set_panels_hidden(false))
	(look_bar.get_node("Lock") as Button).pressed.connect(func():
		set_look_motion(not look_motion)
		_photo_words())
	(look_bar.get_node("Call") as Button).pressed.connect(func(): asst_tap())
	if look_bar.has_node("Crowd"): (look_bar.get_node("Crowd") as Button).pressed.connect(func(): if crowd_edit != null: crowd_edit._on("edit"))
	add_child(look_bar)
	add_child(show_btn)
	fs_btn = Button.new()   # v9.9 (owner: "no full screen button"): the browser's full screen on / off, above HIDE PANELS
	fs_btn.name = "FullScreen"
	fs_btn.anchor_top = 1.0
	fs_btn.anchor_bottom = 1.0
	fs_btn.offset_left = 24
	fs_btn.offset_right = 214
	fs_btn.offset_top = -124
	fs_btn.offset_bottom = -72
	fs_btn.add_theme_font_size_override("font_size", Data.ts(16))
	fs_btn.grow_vertical = Control.GROW_DIRECTION_BEGIN   # (a bigger text size grows it upward, never over HIDE PANELS)
	fs_btn.visible = false
	fs_btn.pressed.connect(toggle_fullscreen)
	add_child(fs_btn)
	_fs_text()
	status = _label(17, GOLD)
	status.anchor_top = 1.0
	status.anchor_bottom = 1.0
	status.anchor_right = 1.0
	status.offset_left = 230
	status.offset_top = -106   # v11.53: up, clear of the FULL SCREEN button now bottom middle
	status.offset_bottom = -56
	status.offset_right = -24
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(status)
	add_child(back_hub)
	add_child(launch_btn)   # last child: drawn over everything, nothing can cover it
	GS.changed.connect(_refresh_credits)
	Packs.pack_ready.connect(func(pk: String):
		if visible and pk == bg.get("pack", "-"): _load_background()
		# v13.08 (owner's screenshot: a white capsule and "3D model coming" in the PILOT CREATOR): the pilot opened before
		# his models were downloaded and never redrew. When they arrive, the garage is rebuilt with the real pilot.
		if visible and pk == PilotRig.PACK and screen == "loadout" and lo_frame == "pilot":
			gar_cam = {}
			show_screen("loadout")
			_gar_cat_camera())
	visibility_changed.connect(func():
		if not visible:
			bg_tex = null
			if room_vid != null: room_vid.stop()
			for p in room_snd: (p as AudioStreamPlayer).volume_db = -80.0)   # leaving the station lets the picture go
	visible = false

## The static faction picture for this station: asked for when you dock, shown as soon as it is in.
## v13.391: start loading the room for `info` in the background (the docking film covers it).
var _pre_path := ""
func preload_room(info: Dictionary) -> void:
	var b: Dictionary = Factions.hub_background(info, Data.SYSTEMS[GS.system_id])
	_pre_path = ""
	if str(b.get("path", "")) == "": return
	Packs.request(str(b["pack"]))
	if ResourceLoader.exists(b["path"]) and ResourceLoader.load_threaded_request(b["path"]) == OK: _pre_path = b["path"]
## Wait (up to `most` s) for the room picture asked for in preload_room.
func room_ready(most: float) -> void:
	var t0 := Time.get_ticks_msec()
	while _pre_path != "" and ResourceLoader.load_threaded_get_status(_pre_path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS and Time.get_ticks_msec() - t0 < int(most * 1000.0):
		await get_tree().process_frame

func _load_background() -> void:
	bg = Factions.hub_background(base, Data.SYSTEMS[GS.system_id])
	bg_tex = null
	if bg["path"] != "":
		Packs.request(bg["pack"])
		if bg["path"] == _pre_path and ResourceLoader.load_threaded_get_status(_pre_path) == ResourceLoader.THREAD_LOAD_LOADED:
			bg_tex = ResourceLoader.load_threaded_get(_pre_path)   # v13.391: loaded during the docking film
			_pre_path = ""
		elif ResourceLoader.exists(bg["path"]): bg_tex = load(bg["path"])
	queue_redraw()

func _label(size: int, col: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", Data.ts(size))
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("outline_size", 5)
	return l

func _make_theme() -> Theme:
	var th := Theme.new()
	var mk := func(bg: Color, edge: Color) -> StyleBoxFlat:
		var sb := StyleBoxFlat.new()
		sb.bg_color = bg
		sb.border_color = edge
		sb.set_border_width_all(2)
		tech_cut(sb, 12)
		sb.content_margin_left = 16
		sb.content_margin_right = 16
		sb.content_margin_top = 10
		sb.content_margin_bottom = 10
		return sb
	th.set_stylebox("normal", "Button", mk.call(Color(0.03, 0.08, 0.14, Data.HUB_BUTTON_ALPHA), Color(CYAN, 0.6)))
	th.set_stylebox("hover", "Button", mk.call(Color(0.08, 0.2, 0.32, 0.9), CYAN))
	th.set_stylebox("pressed", "Button", mk.call(Color(0.15, 0.35, 0.5, 0.98), CYAN))
	th.set_stylebox("focus", "Button", mk.call(Color(0, 0, 0, 0), Color(0, 0, 0, 0)))
	th.set_stylebox("disabled", "Button", mk.call(Color(0.03, 0.05, 0.08, Data.HUB_BUTTON_ALPHA * 0.85), Color(1, 1, 1, 0.15)))
	th.set_font_size("font_size", "Button", Data.ts(21))
	th.set_color("font_color", "Button", Color(0.93, 0.97, 1.0))
	th.set_color("font_disabled_color", "Button", Color(1, 1, 1, 0.35))
	th.set_stylebox("panel", "Panel", mk.call(Color(INK, Data.HUB_PANEL_ALPHA), Color(CYAN, 0.35)))
	# v3.1: the top tabs (dark glass, the open one lit blue with a bright edge underneath)
	th.set_type_variation("HubTab", "Button")
	var tab := func(bg: Color, edge: Color, under: int) -> StyleBoxFlat:
		var sb := StyleBoxFlat.new()
		sb.bg_color = bg
		sb.border_color = edge
		sb.set_border_width_all(1)
		sb.border_width_bottom = under
		sb.corner_radius_top_left = 8
		sb.corner_radius_top_right = 8
		sb.content_margin_left = 4
		sb.content_margin_right = 4
		return sb
	th.set_stylebox("normal", "HubTab", tab.call(Color(0.02, 0.05, 0.1, 0.88), Color(CYAN, 0.22), 2))
	th.set_stylebox("hover", "HubTab", tab.call(Color(0.05, 0.14, 0.24, 0.92), Color(CYAN, 0.6), 2))
	th.set_stylebox("pressed", "HubTab", tab.call(Color(0.08, 0.26, 0.44, 0.95), CYAN, 4))
	th.set_stylebox("focus", "HubTab", StyleBoxEmpty.new())
	th.set_font_size("font_size", "HubTab", Data.ts(15))
	th.set_color("font_color", "HubTab", Color(0.8, 0.9, 1.0))
	th.set_color("font_hover_color", "HubTab", Color.WHITE)
	th.set_font_size("font_size", "Label", Data.ts(18))
	return th

func open(station_or_planet: Dictionary) -> void:
	base = station_or_planet
	evee_here = not Data.EVEE_COMES   # v13.340: she is on your phone until you ask her to come
	evee_walk = -1.0
	kind = base.get("kind", "station")
	visible = true
	_load_background()
	calls = {"l": {}, "r": {}}
	comms_view = ""
	market_pick = ""   # v13.309
	comms_big = false
	typing = false
	lockdown = lockdown_due()
	if not lockdown and not deck_mode:   # v13.307 (owner: "I'm locked into the station, I can't leave"): a lockdown that ended any other way (towed back after the escape) no longer leaves LAUNCH locked
		launch_btn.disabled = false
		launch_btn.text = "LAUNCH"
		if alarm_btn != null: alarm_btn.visible = true
	if kind == "station" and Packs.PACKS.has("alarm_" + lockdown_faction()): Packs.request("alarm_" + lockdown_faction())   # v13.13: ready for the ALARM
	if kind == "station" and dock_bay and not lockdown:   # v13.187 (owner): you dock into the docking bay (the hangar 360)
		eq_tab = "hangar"
		show_screen("equipment")
	else: show_screen("hub")
	if lockdown:
		_start_lockdown()
		return
	var folk: Array = Factions.people_at(base, Data.SYSTEMS[GS.system_id])   # v5.6 (owner): whoever greets you (v11.4: your side = right)
	if not folk.is_empty():
		var p: Dictionary = folk[0]["pilot"]
		open_call(side_for(str(p.get("faction", ""))), str(p["name"]), str(Factions.owner_of(base, Data.SYSTEMS[GS.system_id])) + " · " + ("leader" if folk[0]["role"] == "leader" else "coordinator"),
			("%s. Welcome to %s." % [str(p["name"]), base["name"]]) if folk[0]["role"] == "leader" else ("%s here. Welcome to %s. I have work for you on the Mission Board." % [p["name"], base["name"]]), str(p["portrait_clean"]), Data.CALL_FOLD_AFTER,
			{"id": str(p["id"]), "voice_id": str(p.get("voice_id", p["id"])), "voice": float(p.get("voice", 1.0)), "female": str(p.get("sex", "")) == "female"})
	status.text = "Docked at %s. Shields and energy restored. REPAIR and RESTOCK are in SUPPLIES." % base["name"]   # v13.98 (owner: "we will need repairs and ammo restock"): in the supplies room
	var sa_worth: int = GS.sell_all_worth(str(base["name"]), str(base.get("kind", "station")), GS.system_id)
	if sa_worth > 0: status.text = "Docked at %s. Your cargo is worth %d cr here: SUPPLIES > SELL ALL CARGO." % [base["name"], sa_worth]   # v13.296

## v9.2 (owner): the lockdown. A station whose people are HOSTILE to you (or worse) sounds the alarm when you dock:
## security comes for you, you can't launch, and you have to fight through the hub to the hangar (Breakout).
var lockdown := false
var escape_3d := Data.ESCAPE_3D   # v12.30 (tests of the older panorama fight turn it off)
var breakout: Breakout
func lockdown_due() -> bool:
	if not Data.BREAKOUT_ON or kind != "station": return false
	var own: String = Factions.owner_of(base, Data.SYSTEMS[GS.system_id])
	return own != "" and Factions.has(own) and Factions.hostile(own)

func lockdown_faction() -> String:
	var f := str(Factions.owner_of(base, Data.SYSTEMS[GS.system_id])).to_lower()
	if f.begins_with("liberator"): f = "liberator"
	if f.begins_with("savager"): f = "savagers"
	return f

## v11.17 (owner): "an alarm test button": start the lockdown here on demand (the faction with fighter clips when this
## station's own have none yet), to try the fight from any station.
func test_alarm() -> void:
	if lockdown or alarm_clip != null: return
	# v13.13 (owner: "load in the alarm video anytime you press that alarm button ... the faction video that I sent"):
	# this station's faction's 15 s clip plays full screen first (tap to skip), then the lockdown starts as before.
	await play_alarm_clip(lockdown_faction())
	if lockdown: return
	if screen == "equipment": show_screen("hub")
	var f := lockdown_faction()
	if not Data.BREAKOUT_ART.has(f) and not Data.BREAKOUT_ART.is_empty(): f = str(Data.BREAKOUT_ART.keys()[0])
	lockdown = true
	show_screen("hub")
	_start_lockdown(f)

## v13.13: the faction's alarm clip (assets/alarm/alarm_<faction>.ogv, its own pack "alarm_<faction>"), full screen with
## sound, TAP TO SKIP. Returns when it ends or is skipped; at once when there is no clip (or it can't be fetched).
var alarm_clip: CanvasLayer = null
var alarm_clip_played := ""   # (tests) the last faction whose clip started
func play_alarm_clip(f: String) -> void:
	var pk := "alarm_" + f
	var path := "res://assets/alarm/alarm_%s.ogv" % f
	if not Packs.PACKS.has(pk): return
	var lay := CanvasLayer.new()
	lay.name = "AlarmClip"
	lay.layer = 120
	add_child(lay)
	alarm_clip = lay
	var bgr := ColorRect.new()
	bgr.color = Color.BLACK
	bgr.set_anchors_preset(Control.PRESET_FULL_RECT)
	bgr.mouse_filter = Control.MOUSE_FILTER_STOP
	lay.add_child(bgr)
	var cap := Label.new()
	cap.text = "⚠ INCOMING ALERT…"
	cap.add_theme_font_size_override("font_size", Data.ts(22))
	cap.add_theme_color_override("font_color", Color(1.0, 0.35, 0.3))
	cap.set_anchors_preset(Control.PRESET_CENTER)
	lay.add_child(cap)
	if not Packs.is_ready(pk): await Packs.wait(pk, 20.0)
	if not is_instance_valid(lay): return
	if not ResourceLoader.exists(path):
		lay.queue_free()
		alarm_clip = null
		return
	cap.visible = false
	var vp := VideoStreamPlayer.new()
	vp.name = "AlarmVideo"
	vp.stream = load(path)
	vp.expand = true
	vp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var arc := AspectRatioContainer.new()   # (its own shape, black bars on a wider screen)
	arc.ratio = 1264.0 / 720.0
	arc.set_anchors_preset(Control.PRESET_FULL_RECT)
	arc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	arc.add_child(vp)
	lay.add_child(arc)
	var skip := Label.new()
	skip.text = "TAP TO SKIP"
	skip.add_theme_font_size_override("font_size", Data.ts(15))
	skip.add_theme_color_override("font_color", Color(1, 1, 1, 0.75))
	skip.anchor_left = 1.0
	skip.anchor_right = 1.0
	skip.anchor_top = 1.0
	skip.anchor_bottom = 1.0
	skip.offset_left = -190
	skip.offset_top = -46
	lay.add_child(skip)
	Sfx.stop_voice()
	var done := [false]
	vp.finished.connect(func(): done[0] = true)
	bgr.gui_input.connect(func(ev: InputEvent):
		if (ev is InputEventScreenTouch and not ev.pressed) or (ev is InputEventMouseButton and not ev.pressed): done[0] = true)
	alarm_clip_played = f
	vp.play()
	var t := 0.0
	while not done[0] and is_instance_valid(lay) and t < 20.0:
		await get_tree().process_frame
		t += get_process_delta_time()
	if is_instance_valid(lay): lay.queue_free()
	alarm_clip = null

func _start_lockdown(force_faction := "") -> void:
	var f := lockdown_faction() if force_faction == "" else force_faction
	var art0: Dictionary = Data.BREAKOUT_ART.get(f, {})
	if art0.has("anim_pack"): Packs.request(str(art0["anim_pack"]))   # v11.17: the moving fighters
	for r in Data.BREAKOUT_ROOMS:
		if Packs.PACKS.has("room_hostile_%s_%s" % [f, r]): Packs.request("room_hostile_%s_%s" % [f, r])
	if Packs.PACKS.has("chars_" + f): Packs.request("chars_" + f)   # v9.3: the faction's people
	launch_btn.disabled = false   # v13.311 (owner): no longer LOCKED: LAUNCH takes you to the hangar, then out hot
	launch_btn.text = "LAUNCH"   # v13.334 (owner: "that should just say launch still"): it takes you to the hangar first, then out
	status.text = "LOCKDOWN. %s security is coming for you: fight your way to the hangar." % str(Factions.owner_of(base, Data.SYSTEMS[GS.system_id]))
	if escape_3d:   # v12.30 (owner): the 3D escape, not the panorama fight
		escape_requested.emit(f)
		return
	if breakout == null:
		breakout = Breakout.new()
		breakout.name = "Breakout"
		add_child(breakout)
		breakout.cleared.connect(_end_lockdown)
	move_child(breakout, get_child_count() - 1)
	breakout.start(f, Data.BREAKOUT_ROOMS)
	_asst_show(screen)

func _end_lockdown() -> void:
	if alarm_btn != null: alarm_btn.visible = true
	lockdown = false
	launch_btn.disabled = false
	launch_btn.text = "LAUNCH"
	show_screen("equipment")
	status.text = "You fought your way to the hangar. Get in and LAUNCH before more of them come."

## v13.296: the SELL ALL CARGO button shows on the station and hangar screens while the hold has something this base buys.
func _refresh_sell_all(s: String) -> void:
	if sell_all_btn == null: return
	var w: int = GS.sell_all_worth(str(base.get("name", "")), str(base.get("kind", "station")), GS.system_id) if not base.is_empty() else 0
	sell_all_btn.visible = false   # v13.300 (owner: "sell cargo should be in supply"): it lives on the SUPPLIES page now
	sell_all_btn.anchor_left = 0.3 if s == "equipment" else 0.5   # (in the hangar: over the bay, not the shop)
	sell_all_btn.anchor_right = sell_all_btn.anchor_left
	sell_all_btn.text = "SELL ALL CARGO  +%s cr" % _thousands(w)
	move_child(sell_all_btn, get_child_count() - 1)

func _refresh_credits() -> void:
	credits_label.text = "CREDITS  %d cr" % GS.credits

func show_screen(s: String) -> void:
	_keep_scroll = board_sc.scroll_vertical if (s == screen and board_sc != null and is_instance_valid(board_sc)) else -1   # v11.97 (owner): a page rebuilt in place (brief, accept) keeps its place in the list
	close_inspector()
	if device_btn != null: device_btn.visible = Data.HUB_DEVICES and s != "hub" and not full_page(s) and not lockdown
	if back_hub != null: back_hub.visible = s != "hub" and s != "equipment" and not lockdown   # v11.59: always a way back (the hangar has its own ◀ STATION)
	_dragged = false   # (a drag left over from the last page must not swallow the next tap)
	if s == "equipment" and screen != "equipment": holo_on = false   # v4.7: fresh into the hangar, no box until you tap
	screen = s
	# v13.572 (owner: "Eve in the beginning, of your room. That way you can talk to her and she can guide you ... but
	# you can't send her away"): in MY QUARTERS she is in the room with you, always (no call to fetch her, no way to
	# dismiss her); once she is with you she stays for the rest of this dock
	if s == "ship" and Data.EVEE_IN_QUARTERS and not lockdown and not evee_here:
		evee_here = true
		evee_walk = -1.0
	_refresh_credits()
	_refresh_sell_all(s)
	status.offset_right = -(get_viewport_rect().size.x * 0.4 + 10.0) if s == "equipment" and not panels_hidden else -24.0   # v13.297: in the hangar, clear of the shop's buttons
	var sysname: String = Data.SYSTEMS[GS.system_id]["name"]
	header.text = base["name"].to_upper() if s == "hub" else {"equipment": "WEAPONS & EQUIPMENT DEALER", "ships": "SHIP DEALER", "mechs": "MECH DEALER", "repair": "MEDICAL BAY", "supplies": "SUPPLIES", "command": "COMMAND", "bounty": "MISSION BOARD", "missions": "MISSION BOARD", "boarding": "MISSION BOARD", "board": "MISSION BOARD", "ship": "MY QUARTERS", "faction": "FACTION", "surface": "PLANET DESTINATIONS", "lounge": "PILOTS' LOUNGE", "loadout": "LOADOUT", "market": "MARKET"}[s]
	subheader.text = "%s  ·  %s  ·  %s SYSTEM" % [str(Factions.owner_of(base, Data.SYSTEMS[GS.system_id])).to_upper(), "ORBITAL STATION" if kind == "station" else "PLANET SURFACE", sysname.to_upper()]   # v8.2 (owner): faction and station
	for box in [left, content, leftwin]:   # take the old page out at once, so the new buttons keep their own names
		for c in box.get_children():
			box.remove_child(c)
			c.queue_free()
	preview_vp = null
	var hangar := full_page(s)   # v1.9x: the HANGAR uses the whole width (BACK returns to the station menu)
	left.visible = not hangar
	var top := 22.0 if hangar else TOP_Y   # v3.1: no tabs in the hangar, so the name goes back up
	header.position.y = top
	subheader.position.y = top + 44.0
	content.offset_top = 0.0 if hangar else CONTENT_Y   # v5.2 (owner): the hangar picture runs flush to the top and bottom
	content.offset_bottom = 0.0 if hangar else -66.0
	if hangar:
		content.offset_left = 0.0
		content.offset_right = 0.0
	if hangar: header.text = "HANGAR" if s == "equipment" else ""
	header.visible = s != "loadout"   # v12.72: the garage draws its own title
	subheader.visible = s != "loadout"
	credits_label.visible = s != "loadout"
	if s != "loadout":
		_gar_close()
		lo_quarters = false
	# v3.1: HOME is open glass (the station picture shows through); the other pages keep their panel
	# v13.288 (owner: "why is this screen so dark"): the full pages (the hangar, the garage) draw their own panels; the
	# default page panel left over the whole screen dimmed the room behind them by half
	if s == "hub" or full_page(s): content.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	else: content.remove_theme_stylebox_override("panel")
	# v8.2 (owner, hub panel spec): five categories instead of ten tabs; the active one shows its pages in a small
	# row underneath (HANGAR -> SHIPS · MECHS · WEAPONS). A category with one page is that page's button.
	for c in subtabs.get_children():
		subtabs.remove_child(c)
		c.queue_free()
	var cat := nav_cat(s)
	for cg in nav_cats():
		var pages: Array = cg[2]
		var b := Button.new()
		b.text = cg[1]
		b.theme_type_variation = "HubTab"
		b.custom_minimum_size = Vector2(118, TAB_H - 8)
		b.clip_text = true
		b.name = ("Btn_" + str(pages[0][0])) if pages.size() == 1 else ("Cat_" + str(cg[0]))
		if cg[0] == cat:
			b.add_theme_stylebox_override("normal", theme_obj.get_stylebox("pressed", "HubTab"))
			b.add_theme_stylebox_override("hover", theme_obj.get_stylebox("pressed", "HubTab"))
			b.add_theme_color_override("font_color", Color.WHITE)
		b.pressed.connect(_menu.bind(str(pages[0][0])))
		left.add_child(b)
		if cg[0] == cat and pages.size() > 1:
			for pg in pages:
				var sb2 := Button.new()
				sb2.text = pg[1]
				sb2.name = "Btn_" + str(pg[0])
				sb2.flat = false   # v9.9: (a flat button draws no box at all)
				sb2.custom_minimum_size = Vector2(104, 30)
				sb2.add_theme_font_size_override("font_size", Data.ts(15))
				var on: bool = pg[0] == s or (pg[0] == "board" and s in ["missions", "bounty", "boarding"])
				sb2.add_theme_color_override("font_color", Color.WHITE if on else Color(0.62, 0.92, 1.0))
				sb2.add_theme_color_override("font_hover_color", Color.WHITE)
				# v9.9 (owner: "hard to read the top options"): each page name sits in its own see-through dark box
				var ul := StyleBoxFlat.new()
				ul.bg_color = Color(0.01, 0.05, 0.1, 0.72 if on else 0.6)
				ul.border_color = CYAN if on else Color(CYAN, 0.35)
				ul.set_border_width_all(1)
				ul.border_width_bottom = 3 if on else 1
				ul.set_corner_radius_all(4)
				ul.content_margin_left = 12
				ul.content_margin_right = 12
				for st in ["normal", "hover", "pressed", "focus"]: sb2.add_theme_stylebox_override(st, ul)
				sb2.pressed.connect(_menu.bind(str(pg[0])))
				subtabs.add_child(sb2)
	subtabs.visible = subtabs.get_child_count() > 0 and not hangar and not panels_hidden
	if walk_btn != null: walk_btn.visible = (s == "hub" or (s == "equipment" and eq_tab == "hangar")) and not lockdown and not deck_mode and kind == "station" and Data.STATION_WALK   # v13.165: every station (v13.187: and from the bay)
	if supplies_btn != null: supplies_btn.visible = s == "equipment" and eq_tab == "hangar" and not lockdown and not deck_mode and kind == "station"   # v13.187
	for qb in [walk_btn, supplies_btn]:   # (over the bay's panels)
		if qb != null and qb.visible: qb.move_to_front()
	_layout_windows(s)
	header.reset_size()   # v5.3: the boxes fit the words
	subheader.reset_size()
	match s:
		"lounge": _lounge_page()
		"hub": _hub_page()
		"equipment": _equipment_page()
		"ships":
			Packs.request("lancer")
			Packs.request("ranger")
			Packs.request("hauler")
			Packs.request("raven")   # v13.661
			_ships_page()
		"mechs":   # v1.9i: the frames you own come in first (their parts make your mech)
			for fid in GS.owned_mechs:
				var pk := ShipFactory.pack_of(str(Data.MECHS[fid]["model"]))
				if pk != "": Packs.request(pk)
			_mechs_page()
		"repair", "supplies": _repair_page()   # v9.5: in the medical bay, or in the supplies room
		"market": _market_page()   # v13.268
		"board": show_screen(board_tab)
		"boarding":
			board_tab = "boarding"
			_boarding_page()
		"bounty":
			board_tab = "bounty"
			_bounty_page()
		"missions":
			board_tab = "missions"
			_missions_page()
		"ship": _ship_page()
		"faction", "command": _faction_page()   # v9.5: COMMAND (hub) shows the faction page in the command room
		"surface": _surface_page()
		"loadout": _loadout_page()
	if not (s in ["hub", "equipment"]): _wrap_rows(content)   # v4.6: long lines wrap (the page is narrower beside the assistant)
	if Data.HUB_DEVICES and not full_page(s): _place_tablets()   # v13.338: (now the page is built: a wide page opens on the tablet)
	queue_redraw()

## v3.5 (owner): the same frame on every page: the top bar, the left digital window, the room in the middle, the page
## in the right window. HIDE PANELS folds both windows away so you can stand in the room and look round.
const ROOM_SHADER := """
shader_type canvas_item;
uniform sampler2D strip : repeat_enable, filter_linear;
uniform float yaw = 0.0;
uniform float pitch = 0.0;
uniform float vis_w = 0.3;
uniform float zoom = 1.14;
uniform float wash = 0.12;
uniform float band = 0.16;
void fragment() {
	float x = yaw + (UV.x - 0.5) * vis_w;
	float y = 0.5 + (UV.y - 0.5) / zoom + pitch * 0.5 * (1.0 - 1.0 / zoom);
	vec3 c = texture(strip, vec2(x, y)).rgb * (1.0 - wash);
	c *= mix(0.5, 1.0, smoothstep(0.0, band, UV.y));   // the top bar reads over it
	COLOR = vec4(c, 1.0);
}
"""

const ASST_SHADER := """
shader_type canvas_item;
uniform vec4 key : source_color = vec4(0.08, 0.75, 0.1, 1.0);
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float g = c.g - max(c.r, c.b);          // how green it is beyond the other two
	float a = 1.0 - smoothstep(0.12, 0.32, g);
	c.g = min(c.g, max(c.r, c.b) + 0.04);  // no green fringe
	COLOR = vec4(c.rgb, c.a * a);
}
"""

## v3.7: she shows on HOME (when her clips are in) and stands at her spot in the room.
## v4.6 (owner): she stands on every station page (not in the hangar bay, where the shop is), at the right edge.
func _asst_on(s: String) -> bool:
	if lockdown: return false   # v9.2 (owner): Aurora is not with you in a lockdown
	if not evee_here: return false   # v13.340: she comes when you call her
	return (not full_page(s) or panels_hidden) and Packs.is_ready("assistant") and ResourceLoader.exists("res://assets/assistant/idle_a.ogv")

func _asst_w() -> float:   # the room the page leaves for her at the right (her body, not the whole clip)
	var S := get_viewport_rect().size
	return (S.y - Data.ASST_TOP) * (320.0 / 486.0) * 0.55

func _asst_show(s: String) -> void:
	var on := _asst_on(s)
	if not Packs.is_ready("assistant"):
		Packs.request("assistant")
		if not Packs.pack_ready.is_connected(_on_asst_pack): Packs.pack_ready.connect(_on_asst_pack)
	if on and not asst.visible:
		asst.visible = true
		_asst_play("idle_a")
	elif not on:
		asst.visible = false
		asst.stop()

func _on_asst_pack(pk: String) -> void:
	if pk != "assistant" or not visible: return
	if screen != "equipment": _layout_windows(screen)
	else: _asst_show(screen)

func _asst_play(clip: String) -> void:
	asst.set_meta("want", clip)
	if asst_full: clip = {"idle_a": "still_idle", "idle_b": "still_idle", "talk": "still_talk"}.get(clip, clip)   # v8.0: feet on screen = the full-body clip (v8.6 owner: a steady one, feet planted, no stepping)
	if not ResourceLoader.exists("res://assets/assistant/%s.ogv" % clip): clip = str(asst.get_meta("want"))
	asst.stream = load("res://assets/assistant/%s.ogv" % clip)
	asst.set_meta("clip", clip)
	asst.play()

func _asst_next() -> void:
	if not asst.visible: return
	asst_idle += 1
	_asst_play("idle_b" if asst_idle % 3 == 2 else "idle_a")   # (full body: the idle loop again)

var asst_seam := false   # v11.6 (owner): she stands on the moving room's worst seam, close up, to hide it
## v11.60: the RoomPeople / room_seams key for what is on screen (this station's room set: e.g. orion_shipyard4).
func people_key(key: String) -> String:
	if key == "": return key
	return key.get_slice("_", 0) + "_" + room_file(key)

## v11.60 (owner): the seams of this moving room, worst first (shares of the loop).
func seams_by_badness(key: String) -> Array:
	if not ResourceLoader.exists("res://scripts/room_seams.gd"): return []
	var rs: Dictionary = load("res://scripts/room_seams.gd").ROOMS
	var k2 := people_key(key)
	if not rs.has(k2): return []
	var d: Dictionary = rs[k2]
	var idx: Array = range((d["bad"] as Array).size())
	idx.sort_custom(func(a, b): return float(d["bad"][a]) > float(d["bad"][b]))
	return idx.map(func(i): return float(d["seams"][i]))

## v11.60 (owner: "the biggest characters, scaled to the biggest people"): the tallest person standing on this room's
## floor with their feet in the picture: {top, feet} as shares of the panorama's height ({} = none known).
func biggest_person(key: String) -> Dictionary:
	var k2 := people_key(key)
	if not RoomPeople.ROOMS.has(k2): return {}
	var best: Array = []
	for p in RoomPeople.ROOMS[k2]["people"]:
		if int(p[3]) == 1 and float(p[1]) + float(p[2]) > 0.68 and (best.is_empty() or float(p[2]) > float(best[2])): best = p
	if best.is_empty(): return {}
	return {"top": float(best[1]), "feet": float(best[1]) + float(best[2])}

## v11.6: the worst seam of this moving room (share of the loop), or -1 (tools/rooms/v2_animate.py writes room_seams.gd).
func worst_seam(key: String) -> float:
	if not ResourceLoader.exists("res://scripts/room_seams.gd"): return -1.0
	var rs: Dictionary = load("res://scripts/room_seams.gd").ROOMS
	key = key.get_slice("_", 0) + "_" + room_file(key)
	if not rs.has(key) or not ResourceLoader.exists(_room_ogv(key)): return -1.0
	if Data.ROOM_SEAM_PICK.has(key): return float(Data.ROOM_SEAM_PICK[key])   # (picked by eye where the score misses it)
	var d: Dictionary = rs[key]
	var best := 0
	for i in (d["bad"] as Array).size():
		if float(d["bad"][i]) > float(d["bad"][best]): best = i
	return float(d["seams"][best])

func _room_ogv(key: String) -> String:
	var f := key.get_slice("_", 0)
	return "res://assets/rooms/%s/%s.ogv" % [f, key.substr(f.length() + 1)]

const RoomPeople := preload("res://scripts/room_people.gd")   # v8.0: the people on each room's floor (tools/rooms/evee_people.py)
## v13.572: where on the screen she stands when she has no set spot: in your quarters, in the open middle of the room
## (clear of the panels on both sides), where you see her at once and can tap her
func _asst_x() -> float: return Data.EVEE_QUARTERS_X if screen == "ship" and Data.EVEE_IN_QUARTERS else (Data.ASST_HUB_X if screen == "hub" else Data.ASST_SCREEN_X)
var asst_yaw := -1.0   # v5.7: where she stands in the room (set when the room changes)
var asst_full := false   # v8.0: her feet show on screen: the full-body clip
var asst_ref := {}       # v8.0: the person she is matched to (tests)
# Her body in each clip, as fractions of the frame: head top, and how tall her whole body is.
const ASST_THIGH := {"top": 0.029, "body": 1.548, "aspect": 320.0 / 486.0}   # (the frame stops mid-thigh, 63 % down her body)
const ASST_FULL := {"top": 0.021, "body": 0.948, "aspect": 270.0 / 480.0}

## v8.0 (owner): the nearest person standing by Aurora's spot, from RoomPeople: {top, feet} as fractions of the
## panorama's height (feet worked out from the room's perspective when the bottom of the picture cuts them off).
func asst_match(key: String, yaw: float) -> Dictionary:
	key = people_key(key)
	if not RoomPeople.ROOMS.has(key): return {}
	var rd: Dictionary = RoomPeople.ROOMS[key]
	var best: Array = []
	for span in [0.05, 0.12]:
		for p in rd["people"]:
			var dx: float = absf(fposmod(float(p[0]) - yaw + 0.5, 1.0) - 0.5)
			if dx <= span and float(p[1]) + float(p[2]) > 0.68 and (best.is_empty() or float(p[2]) > float(best[2])): best = p   # (v8.6: someone on the main floor, not up on a platform or a balcony)
		if not best.is_empty(): break
	if best.is_empty(): return {}
	var top: float = best[1]
	var feet: float = top + float(best[2])
	if int(best[3]) == 0:   # cut off by the bottom: the perspective fit h = a * feet + b says where the feet are
		var a: float = rd["fit"][0]
		var b: float = rd["fit"][1]
		var est := (top + b) / (1.0 - a) if absf(1.0 - a) > 0.05 else -1.0
		var seen := 1.0 - top
		if est < 1.0 or est - top > seen * 2.2: est = top + seen / 0.7   # (a fit that makes no sense: about 70 % of them shows)
		feet = est
	return {"top": top, "feet": feet, "x": best[0], "h": best[2]}

func _asst_place() -> void:
	_asst_place_body()
	_asst_gem_place()

## v13.581 (owner: "she just has some kind of a blue or red small crystal glow so you know you're on an open mic, like on
## her chest"): a small glowing crystal on her chest: blue while she waits, red and pulsing while the mic to her is open.
var asst_gem: Control
var _gem_t := 0.0
func _asst_gem_place() -> void:
	if not is_instance_valid(asst_gem):
		asst_gem = Control.new()
		asst_gem.name = "AuroraGem"
		asst_gem.mouse_filter = Control.MOUSE_FILTER_IGNORE
		asst_gem.draw.connect(func():
			var red := asst_direct
			var col := Color(1.0, 0.18, 0.2) if red else Color(0.25, 0.75, 1.0)
			var r := asst_gem.size.x * 0.5
			var pulse := 0.75 + 0.25 * sin(_gem_t * (6.0 if red else 2.0))
			for i in 5: asst_gem.draw_circle(Vector2(r, r), r * (1.0 - i * 0.16) * (pulse if i < 3 else 1.0), Color(col.r, col.g, col.b, 0.10 + i * 0.07))
			asst_gem.draw_circle(Vector2(r, r), r * 0.22, Color(1, 1, 1, 0.95) if red else Color(0.8, 0.95, 1.0, 0.9)))
		add_child(asst_gem)
		move_child(asst_gem, asst_hit.get_index())
	asst_gem.visible = asst.visible and asst_hit.visible
	if not asst_gem.visible: return
	var cl: Dictionary = ASST_FULL if asst_full else ASST_THIGH
	var g: float = clampf(asst.size.y * 0.05, 8.0, 44.0) * (1.5 if asst_direct else 1.0)
	asst_gem.size = Vector2(g, g) * 2.0
	asst_gem.position = asst.position + Vector2(asst.size.x * 0.5, (float(cl["top"]) + Data.ASST_GEM_DOWN * float(cl["body"])) * asst.size.y) - Vector2(g, g)
	_gem_t += get_process_delta_time()
	asst_gem.queue_redraw()

func _asst_place_body() -> void:
	if not asst.visible:
		asst_hit.visible = false
		return
	var S := get_viewport_rect().size
	if room_view.visible and room_key != "" and not asst_seam:
		var m0 := room_view.material as ShaderMaterial
		var vw0: float = float(m0.get_shader_parameter("vis_w"))
		if asst_yaw < 0.0: asst_yaw = fposmod(room_yaw + (_asst_x() - 0.5) * vw0, 1.0)
		var mt := asst_match(room_key, asst_yaw)
		var rn := room_key.substr(room_key.find("_") + 1)
		if Data.ASST_ROOM_STAND.has(rn):   # v11.4 (owner: "Aurora is too short in the lounge"): everyone there sits; she stands on the floor in front
			var st: Array = Data.ASST_ROOM_STAND[rn]
			mt = {"top": float(st[0]), "feet": float(st[1]), "x": asst_yaw, "h": float(st[1]) - float(st[0])}
		if not mt.is_empty():
			# v8.0 (owner): her head on the same line as the nearest person's, her feet on the same floor line:
			# full body when her feet are on screen, thigh-up (or just her upper body) when the screen cuts her off
			asst_ref = mt
			var zm := Data.ROOM_ZOOM
			var shift := room_pitch * 0.5 * (1.0 - 1.0 / zm) * zm * S.y
			var yh := S.y * (0.5 + (float(mt["top"]) - 0.5) * zm) - shift
			var yf := S.y * (0.5 + (float(mt["feet"]) - 0.5) * zm) - shift
			var body := yf - yh
			if body < S.y * 0.42 or body > S.y * 1.9:   # v8.6 (owner: proportions off in places): too small or too big = the old thigh-up stance
				asst_ref = {}
				if asst_full:
					asst_full = false
					_asst_play(str(asst.get_meta("want", "idle_a")))
				_asst_place_default(S)
				return
			var full := yf <= S.y + 2.0 or yh + body * 0.63 < S.y
			if full != asst_full:
				asst_full = full
				_asst_play(str(asst.get_meta("want", "idle_a")))
			var cl: Dictionary = ASST_FULL if full else ASST_THIGH
			var fh: float = body / float(cl["body"])
			var fw: float = fh * float(cl["aspect"])
			var d0 := fposmod(asst_yaw - room_yaw + 0.5, 1.0) - 0.5
			var x0 := S.x * 0.5 + d0 / maxf(vw0, 0.01) * S.x
			asst.size = Vector2(fw, fh)
			asst.position = Vector2(x0 - fw * 0.5, yh - float(cl["top"]) * fh)
			asst_hit.visible = x0 > -fw and x0 < S.x + fw
			asst_hit.size = Vector2(fw * 0.38, minf(fh, S.y - asst.position.y) * 0.8)
			asst_hit.position = Vector2(x0 - fw * 0.19, yh)
			return
	asst_ref = {}
	if asst_full:
		asst_full = false
		_asst_play(str(asst.get_meta("want", "idle_a")))
	_asst_place_default(S)

func _asst_place_default(S: Vector2) -> void:
	# v6.1 (owner: full body looked wrong, a giant over the benches): thigh-up, cut by the bottom of the screen like
	# the people in the foreground, her head just under the menu bar
	var pad := 0.5 * (Data.ROOM_ZOOM - 1.0) * S.y   # (the most a look up/down moves her: her cut stays below the edge)
	var h := S.y - Data.ASST_TOP + pad
	var w := h * 320.0 / 486.0
	var x := S.x - w * 0.42   # (no room: she stands at the right)
	var y := S.y - h + pad
	if room_view.visible:   # v5.7 (owner): she stays put in the room: she moves with the picture, not with you
		var m := room_view.material as ShaderMaterial
		var vw: float = float(m.get_shader_parameter("vis_w"))
		if asst_yaw < 0.0: asst_yaw = fposmod(room_yaw + (_asst_x() - 0.5) * vw, 1.0)
		var d := fposmod(asst_yaw - room_yaw + 0.5, 1.0) - 0.5
		x = S.x * 0.5 + d / maxf(vw, 0.01) * S.x
		var zm := Data.ROOM_ZOOM
		y -= room_pitch * 0.5 * (1.0 - 1.0 / zm) * zm * S.y
	asst.size = Vector2(w, h)
	asst.position = Vector2(x - w * 0.5, y)
	asst_hit.visible = asst.visible and x > -w and x < S.x + w
	asst_hit.size = Vector2(w * 0.38, h * 0.8)
	asst_hit.position = Vector2(x - w * 0.19, y + h * 0.12)

## v5.6 (owner): one call screen look for the whole game: the same width, portrait, name strip and line on glass as the
## flight comms. v11.4 (owner): like flight, the people on YOUR side (this station's people, Aurora) come up on the RIGHT,
## anyone else on the LEFT; one person per side; "—" folds it to a small tab, "X" hangs up. With no call on the right a
## small COMMS tab stays there (tap = your contacts). The comms bar (CONTACTS, LOG, MIC, HANDS, TYPE) sits under the call.
func call_w() -> float:
	return clampf(get_viewport_rect().size.x * 0.17, 170.0, 230.0)   # v11.11 (owner): bigger, the ID portrait-style

func call_rect(sd: String) -> Rect2:
	var S := get_viewport_rect().size
	var w := call_w()
	var top := CONTENT_Y + 4.0
	var x := 8.0 if sd == "l" else S.x - 8.0 - w
	if calls[sd].is_empty() or calls[sd].get("min", false):
		if sd == "r" and comms_up(): return Rect2(x, TOP_Y, w, Data.HUB_LAUNCH_SIZE.y)   # v11.10 (owner): the COMMS tab sits up in the top bar, right of LAUNCH
		return Rect2(x, top, w, 52.0)
	# v11.11 (owner): a tall ID portrait (4 wide for 5 tall), shorter on a low screen so the comms bar still fits
	var bar := 150.0
	if asst_chat != null and asst_chat.get_child_count() > 0: bar = (asst_chat.get_child(0) as Control).get_combined_minimum_size().y + 18.0
	var h := minf(30.0 + (w - 12.0) * Data.CALL_PORTRAIT_TALL + 84.0, get_viewport_rect().size.y - top - bar - 70.0)
	return Rect2(x, top, w, maxf(h, w * 0.75 + 110.0))

## v11.12: is there room in the top bar for the COMMS tab right of LAUNCH (the page tabs end before LAUNCH would
## start)? On a narrow screen the tab sits under LAUNCH instead and LAUNCH keeps its corner.
func comms_up() -> bool:
	if left == null: return true
	var S := get_viewport_rect().size
	var tabs_end := S.x * 0.5 + left.get_combined_minimum_size().x * 0.5   # (the tabs sit centred; known before the bar lays out)
	for c in left.get_children():
		if c is Control and (c as Control).visible and (c as Control).get_global_rect().position.y < TOP_Y + Data.HUB_LAUNCH_SIZE.y:
			tabs_end = maxf(tabs_end, (c as Control).get_global_rect().end.x)
	return tabs_end + 12.0 < S.x - (8.0 + call_w() + 10.0) - Data.HUB_LAUNCH_SIZE.x

func _calls_in_panel() -> bool:
	return false   # v11.4 (owner): the calls stand at the screen's sides, never inside the page

## The width the right-hand comms column keeps clear of the page.
func right_reserve() -> float:
	return (8.0 + call_w() + 14.0) if (_call_open("r") or (comms_tab_on() and not comms_up())) else 24.0   # (v11.12b: the COMMS tab under LAUNCH on a narrow screen) v11.10 (owner): with no call open the page goes all the way right

## Where the left tablet / page starts: clear of a call on the left.
func left_reserve() -> float:
	return (8.0 + call_w() + 14.0) if _call_open("l") else 24.0

func _call_open(sd: String) -> bool:
	return not calls[sd].is_empty() and not calls[sd].get("min", false) and not panels_hidden

func open_call(sd: String, who: String, sub: String, line: String, face: String, fold_after := 0.0, extra := {}) -> void:
	calls[sd] = {"from": who, "sub": sub, "line": line, "face": face, "min": false, "fold": fold_after, "id": "assistant" if who == "Aurora" else ""}
	calls[sd].merge(extra, true)
	talk_side = sd
	_log(who.to_upper(), line)
	_place_calls()

func close_call(sd: String) -> void:
	if calls[sd].is_empty(): return
	calls[sd] = {}
	if talk_side == sd: talk_side = "r" if sd == "l" else "l"
	if asst_free and (calls["l"].is_empty() and calls["r"].is_empty()): set_hands_free(false)
	if calls["l"].is_empty() and calls["r"].is_empty(): set_typing(false)
	_place_calls()
	_asst_show(screen)

## v11.4: is the right-hand COMMS tab up (no call on the right)?
func comms_tab_on() -> bool:
	return calls["r"].is_empty() and not panels_hidden and not full_page(screen) and not lockdown

func _place_calls() -> void:
	if not call_ctl.has("l"): return
	for sd in ["l", "r"]:
		var c: Control = call_ctl[sd]
		c.visible = not panels_hidden and (not calls[sd].is_empty() or (sd == "r" and comms_tab_on()))
		if not c.visible: continue
		var r := call_rect(sd)
		c.position = r.position
		c.size = r.size
		c.queue_redraw()
	if _call_open("r") and str(calls["r"].get("id", "")) == "assistant":   # Aurora is on the call: her standing figure steps aside
		asst.visible = false
	# the comms bar under the call you are talking to
	var ts := talk_side if _call_open(talk_side) else ("r" if _call_open("r") else ("l" if _call_open("l") else ""))
	talk_side = ts if ts != "" else talk_side
	asst_chat.visible = ts != ""
	var cmb: Button = asst_chat.find_child("ComeButton", true, false)
	if cmb != null: cmb.visible = Data.EVEE_COMES and not evee_here and str(calls[ts].get("id", "") if ts != "" else "") == "assistant"
	if ts != "":
		var cr := call_rect(ts)
		asst_chat.set_anchors_preset(Control.PRESET_TOP_LEFT)
		asst_chat.position = Vector2(cr.position.x, cr.end.y + 6.0)
		var cv: Control = asst_chat.get_child(0)
		asst_chat.size = Vector2(cr.size.x, cv.get_combined_minimum_size().y + 12.0)   # (fits its buttons at any text size)
	# CONTACTS / LOG on the left (beside a call there), or big in the middle
	comms_panel.visible = comms_view != "" and not panels_hidden
	if comms_panel.visible:
		var S := get_viewport_rect().size
		var top := CONTENT_Y + 4.0
		var bot := S.y - 72.0
		var w := maxf(panel_w(), 260.0)   # v11.11 (owner): the left box switches to your contacts / log
		var x := left_reserve()
		var on_phone: bool = Data.HUB_DEVICES and not (comms_big and comms_view == "log")
		if on_phone:   # v13.339: contacts and the log open on your phone, the work device stays
			var pr := call_rect("r") if _call_open("r") else Rect2(S.x - 8.0 - call_w(), top, call_w(), bot - top)
			x = pr.position.x
			w = pr.size.x
			top = pr.position.y
			bot = pr.end.y
		if comms_big and comms_view == "log":
			w = minf(S.x * 0.56, 860.0)
			x = (S.x - w) * 0.5
		comms_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
		comms_panel.position = Vector2(x, top)
		comms_panel.size = Vector2(w, bot - top)
		(comms_panel.find_child("CommsFull", true, false) as Control).visible = comms_view == "log"
		(comms_panel.find_child("CommsFull", true, false) as Button).text = "SMALL" if comms_big else "FULL"
		move_child(comms_panel, get_child_count() - 1)
		if launch_btn != null: move_child(launch_btn, get_child_count() - 1)
		if screen != "equipment" and not on_phone:   # (only one box on the left at a time)
			content.visible = false
			leftwin.visible = false
	_place_phone()
	_place_tablets()
	if launch_btn != null:   # v11.10: LAUNCH moves left to make room for the COMMS tab beside it
		launch_btn.offset_right = -(8.0 + call_w() + 10.0) if comms_up() else -36.0
		launch_btn.offset_left = launch_btn.offset_right - Data.HUB_LAUNCH_SIZE.x
		if walk_btn != null:
			walk_btn.offset_right = launch_btn.offset_right
			walk_btn.offset_left = launch_btn.offset_left
		credits_label.offset_right = launch_btn.offset_right
		credits_label.offset_left = credits_label.offset_right - 250.0

## v13.339: the phone's frame round the call on the right and its comms bar (gone when the call is folded away).
func _place_phone() -> void:
	if phone_frame == null: return
	phone_frame.visible = Data.HUB_DEVICES and _call_open("r")
	if not phone_frame.visible: return
	var r := call_rect("r")
	if asst_chat.visible and talk_side == "r": r = r.merge(asst_chat.get_rect())
	var m := Data.HUB_PHONE_BEZEL
	phone_frame.set_anchors_preset(Control.PRESET_TOP_LEFT)
	phone_frame.position = r.position - Vector2(m, m)
	phone_frame.size = r.size + Vector2(m, m) * 2.0
	move_child(phone_frame, mini((call_ctl["r"] as Control).get_index(), asst_chat.get_index()))

var _face_cache := {}
func _call_face(path: String) -> Texture2D:
	if path == "" or not ResourceLoader.exists(path): return null
	if not _face_cache.has(path): _face_cache[path] = load(path)
	return _face_cache[path]

func _draw_call(c: Control, sd: String) -> void:
	var d: Dictionary = calls[sd]
	var r := Rect2(Vector2.ZERO, c.size)
	var font := ThemeDB.fallback_font
	if d.is_empty():   # v11.4: the COMMS tab (no call on the right): Aurora's face, tap = your contacts
		_tech_box(c, r, CYAN, 0.85)
		var et := _call_face("res://assets/portraits/evee_normal.png")
		if et != null: c.draw_texture_rect(et, Rect2(4, 4, 44, 44), false)
		c.draw_string(font, Vector2(54, 22), "COMMS", HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 58, 15, Color.WHITE)
		c.draw_string(font, Vector2(54, 40), "TAP: CONTACTS", HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 58, 9, Color(CYAN, 0.9))
		return
	var acc := CYAN if sd == "r" else Color(1.0, 0.36, 0.3)
	var tex := _call_face(str(d["face"]))
	if d.get("min", false):   # the folded tab: face + name, tap to open
		_tech_box(c, r, acc, 0.85)
		if tex != null: c.draw_texture_rect(tex, Rect2(4, 4, 44, 44), false)
		c.draw_string(font, Vector2(54, 22), str(d["from"]).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 58, 12, Color.WHITE)
		c.draw_string(font, Vector2(54, 40), "TAP TO OPEN", HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 58, 9, Color(acc, 0.9))
		return
	_tech_box(c, r, acc, Data.HUB_DARK_GLASS.a)
	var head := Rect2(0, 0, r.size.x, 26)   # name strip, with fold (—) and hang up (X)
	c.draw_rect(head, Color(acc.darkened(0.45), 0.9))
	c.draw_string(font, Vector2(6, 18), str(d["from"]).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 62, 13, Color.WHITE)
	var fb := Rect2(r.size.x - 52, 2, 22, 22)
	c.draw_rect(fb, Color(0.02, 0.06, 0.12, 0.9))
	c.draw_line(Vector2(fb.position.x + 5, fb.get_center().y), Vector2(fb.end.x - 5, fb.get_center().y), Color.WHITE, 2.0)
	var xb := Rect2(r.size.x - 26, 2, 22, 22)
	c.draw_rect(xb, Color(0.75, 0.12, 0.1, 0.95))
	c.draw_line(xb.position + Vector2(6, 6), xb.end - Vector2(6, 6), Color.WHITE, 2.0)
	c.draw_line(Vector2(xb.end.x - 6, xb.position.y + 6), Vector2(xb.position.x + 6, xb.end.y - 6), Color.WHITE, 2.0)
	if talk_side == sd and _call_open("l") and _call_open("r"): c.draw_rect(Rect2(0, 26, r.size.x, 2), Color(GOLD, 0.9))   # (the one you are talking to)
	var pr := Rect2(6, 30, r.size.x - 12, (r.size.x - 12) * Data.CALL_PORTRAIT_TALL)
	pr.size.y = minf(pr.size.y, r.size.y - 30 - 84)
	if tex != null:
		var src := Rect2(Vector2.ZERO, tex.get_size())
		var asp := pr.size.x / pr.size.y
		if asp > 1.0: src = Rect2(0, src.size.y * (1.0 - 1.0 / asp) * 0.3, src.size.x, src.size.y / asp)
		c.draw_texture_rect_region(tex, pr, src)
	for k in int(pr.size.y / 4.0): c.draw_line(Vector2(pr.position.x, pr.position.y + k * 4), Vector2(pr.end.x, pr.position.y + k * 4), Color(0, 0.1, 0.2, 0.12), 1)
	c.draw_rect(pr, Color(acc, 0.7), false, 1.5)
	var tr := Rect2(5, pr.end.y + 5, r.size.x - 10, r.size.y - pr.end.y - 10)   # the line: v11.11 (owner) white words on dark blue glass
	c.draw_rect(tr, Color(0.01, 0.04, 0.1, 0.92))
	c.draw_rect(tr, Color(acc, 0.8), false, 1.5)
	c.draw_string(font, tr.position + Vector2(5, 12), str(d.get("sub", "FRIENDLY")).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, tr.size.x - 10, 10, acc.lightened(0.2))
	c.draw_multiline_string(font, tr.position + Vector2(5, 28), str(d["line"]), HORIZONTAL_ALIGNMENT_LEFT, tr.size.x - 10, 14, maxi(1, int((tr.size.y - 16) / 16.0)), Color.WHITE)

## v5.6 (owner's tech UI references): a see-through digital screen: cut corners, corner brackets and a little tab.
func _tech_box(c: CanvasItem, r: Rect2, acc: Color, fill := 0.6) -> void:
	var k := 10.0
	var pts := PackedVector2Array([r.position + Vector2(k, 0), Vector2(r.end.x - 3, r.position.y), Vector2(r.end.x, r.position.y + 3),
		Vector2(r.end.x, r.end.y - k), Vector2(r.end.x - k, r.end.y), Vector2(r.position.x + 3, r.end.y), Vector2(r.position.x, r.end.y - 3),
		Vector2(r.position.x, r.position.y + k)])
	c.draw_colored_polygon(pts, Color(0.02, 0.07, 0.14, fill))
	var loop := pts.duplicate()
	loop.append(pts[0])
	c.draw_polyline(loop, Color(acc, 0.85), 1.5, true)
	var L := 14.0   # corner brackets just outside
	c.draw_line(r.position + Vector2(-3, k + 4), r.position + Vector2(-3, k + 4 + L), acc, 2.0)
	c.draw_line(r.end + Vector2(3, -k - 4), r.end + Vector2(3, -k - 4 - L), acc, 2.0)
	c.draw_rect(Rect2(r.position.x + r.size.x * 0.55, r.position.y - 3, r.size.x * 0.3, 3), Color(acc, 0.8))   # the tab on top

func _call_input(e: InputEvent, sd: String) -> void:
	var tap := (e is InputEventMouseButton and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT and not (e as InputEventMouseButton).pressed) or (e is InputEventScreenTouch and not (e as InputEventScreenTouch).pressed)
	if not tap: return
	var at: Vector2 = (e as InputEventMouseButton).position if e is InputEventMouseButton else (e as InputEventScreenTouch).position
	var d: Dictionary = calls[sd]
	if d.is_empty():   # the COMMS tab: your contacts
		open_comms("" if comms_view == "contacts" else "contacts")
		return
	var w: float = call_ctl[sd].size.x
	if d.get("min", false):
		d["min"] = false
		talk_side = sd
	elif at.y < 28.0 and at.x > w - 28.0: close_call(sd)   # X = hang up
	elif at.y < 28.0 and at.x > w - 56.0:   # — = fold away
		d["min"] = true
		if asst_free and not _call_open("l" if sd == "r" else "r"): set_hands_free(false)
		_asst_show(screen)
	else: talk_side = sd   # tap a call: talk to that person
	_place_calls()

## v13.76 (owner: "I should be able to call that person, and that person would be in that 360 area"): someone you
## placed from the Crowd Edit roster picks up: a faction pilot (their face, their voice) or one of the crews.
var _tap_from := {}
var placed_calls: Array = []   # (tests)
func call_placed(who: Dictionary) -> void:
	var id := str(who.get("who", ""))
	placed_calls.append(id)
	if panels_hidden: set_panels_hidden(false)   # (the call box shows with the panels)
	if str(who.get("who_kind", "")) == "crew":
		for fk in Data.CREW:
			for c in Data.CREW[fk]:
				if str(c["id"]) != id: continue
				var line := str(c.get("line", "%s here." % str(c["name"])))
				open_call("r", str(c["name"]), "%s · here" % str(c.get("role", "Crew")), line, "res://assets/crew/%s/%s_face.png" % [fk, str(c["file"])], 0.0, {"id": id, "voice_id": id, "female": bool(c.get("female", false))})
				status.text = "%s: %s" % [c["name"], line]
				if Sfx.voice_on(): Sfx.read_aloud(line, "", 1.0, bool(c.get("female", false)))
				return
		return
	for f in Data.ROSTERS:
		for p in Data.ROSTERS[f].get("pilots", []):
			if str(p["id"]) != id: continue
			var pd: Dictionary = (p as Dictionary).duplicate()
			pd["faction"] = f
			if not pd.has("portrait_clean"): pd["portrait_clean"] = "res://assets/enemy_pilots/%s_clean.jpg" % id
			call_person(pd, "right here", "%s here. What do you need, pilot?" % str(p["name"]))
			return

## v11.4 (owner): call someone from CONTACTS or a TALK button: your side on the right, anyone else on the left.
func side_for(faction: String) -> String:
	return "l" if faction != "" and Factions.has(faction) and Factions.hostile(faction) else "r"

func call_person(p: Dictionary, sub: String, line: String) -> void:
	var sd := side_for(str(p.get("faction", "")))
	open_call(sd, str(p["name"]), sub, line, str(p.get("portrait_clean", "")), 0.0,
		{"id": str(p["id"]), "voice_id": str(p.get("voice_id", p["id"])), "voice": float(p.get("voice", 1.0)), "female": str(p.get("sex", "")) == "female"})
	status.text = "%s: %s" % [p["name"], line]
	Sfx.play_character_voice(str(p.get("voice_id", p["id"])), "", line, float(p.get("voice", 1.0)), str(p.get("sex", "")) == "female")

## Call a character you have met (the flight call list): only people in this star system pick up.
func call_character(id: String) -> void:
	var c: Dictionary = Data.CHARACTERS[id]
	var face := "res://assets/portraits/%s_normal.png" % str(c.get("face", ""))
	var line := "%s here. Go ahead, pilot." % str(c["name"])
	open_call(side_for(str(c.get("faction", ""))), str(c["name"]), "in this system", line, face, 0.0, {"id": id, "voice_id": id, "voice": float(c.get("voice", 1.0)), "female": bool(c.get("female", false))})
	status.text = "%s: %s" % [c["name"], line]
	if Sfx.voice_on(): Sfx.read_aloud(line, "", float(c.get("voice", 1.0)), bool(c.get("female", false)))

## v11.4: CONTACTS / LOG on the left ("" closes it).
func open_comms(view: String) -> void:
	comms_view = view
	asst_log_open = view == "log"
	if view != "log": comms_big = false
	var lst: VBoxContainer = comms_panel.find_child("CommsList", true, false)
	for c in lst.get_children():
		lst.remove_child(c)
		c.queue_free()
	var ttl: Label = comms_panel.find_child("CommsTitle", true, false)
	if view == "contacts":
		ttl.text = "CONTACTS"
		_fill_contacts(lst)
	elif view == "log":
		ttl.text = "CHAT LOG"
		var lt := _label(15, Color(0.85, 0.93, 1.0))
		lt.name = "LogText"
		lt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lst.add_child(lt)
		_log_text()
	for bn in ["ContactsButton", "LogButton"]:
		var b: Button = asst_chat.find_child(bn, true, false)
		if (bn == "ContactsButton" and view == "contacts") or (bn == "LogButton" and view == "log"): b.add_theme_color_override("font_color", GOLD)
		else: b.remove_theme_color_override("font_color")
	if view == "" and content != null and screen != "": _layout_windows(screen)   # (the page comes back in the left box)
	else: _place_calls()

func _contact_row(lst: VBoxContainer, id: String, nm: String, sub: String, face: String, ok: bool, f: Callable) -> void:
	var b := Button.new()
	b.name = "Contact_" + id
	b.text = "%s\n%s" % [nm.to_upper(), sub]
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(0, 66)
	b.clip_text = true
	b.disabled = not ok
	b.add_theme_font_size_override("font_size", Data.ts(14))
	b.add_theme_constant_override("icon_max_width", 54)
	var tx := _call_face(face)
	if tx != null: b.icon = tx
	b.expand_icon = true
	b.pressed.connect(func():
		open_comms("")
		f.call())
	lst.add_child(b)

func _fill_contacts(lst: VBoxContainer) -> void:
	_contact_row(lst, "assistant", "Aurora", "Always with you", "res://assets/portraits/evee_normal.png", true, func(): asst_tap())
	for who in Factions.people_at(base, Data.SYSTEMS[GS.system_id]):
		var p: Dictionary = who["pilot"]
		var line := _greeting(who)
		_contact_row(lst, str(p["id"]), str(p["name"]), ("Leader" if who["role"] == "leader" else "Coordinator") + " · at this station", str(p["portrait_clean"]), true, func(): call_person(p, "at this station", line))
	for id in GS.met:
		if id == "assistant" or not Data.CHARACTERS.has(id) or GS.mood.get(id, "neutral") == "enraged": continue
		var c: Dictionary = Data.CHARACTERS[id]
		var here: bool = c.get("system", GS.system_id) == GS.system_id
		var sub := "In this system" if here else "Out of range · %s" % str(Data.SYSTEMS.get(c.get("system", ""), {}).get("name", "far away"))
		var cid: String = id
		_contact_row(lst, cid, str(c["name"]), sub, "res://assets/portraits/%s_normal.png" % str(c.get("face", "")), here, func(): call_character(cid))

func _greeting(who: Dictionary) -> String:
	var p: Dictionary = who["pilot"]
	if who["role"] == "leader": return "%s, %s. Welcome to %s." % [p["name"], str(Data.ROSTERS[p["faction"]].get("title", p["faction"])), base["name"]]
	return "%s here. I have work for you on the Mission Board." % p["name"]

## v11.4 (owner): TYPE brings up the line to type in (and the phone keyboard).
func set_typing(on: bool) -> void:
	typing = on
	var tr: Control = asst_chat.find_child("TypeRow", true, false)
	if tr == null: return
	tr.visible = on
	var tb: Button = asst_chat.find_child("TypeButton", true, false)
	if on:
		tb.add_theme_color_override("font_color", GOLD)
		(asst_chat.find_child("AskLine", true, false) as LineEdit).call_deferred("grab_focus")
	else: tb.remove_theme_color_override("font_color")
	_place_calls()

## Tap her: she says hello (her own voice the first time), and her call comes up on the right.
var asst_guide := 0   # v13.572: which guide line is next
func asst_tap() -> void:
	_asst_play("talk")
	var said: Label = asst_chat.find_child("Said", true, false)
	if not asst_greeted:
		asst_greeted = true
		_asst_voice()
		said.text = "Hi, pilot. It's Aurora. I'm right here with you. Ask me anything."
	else: said.text = "Yes, pilot?"
	if screen == "ship" and Data.EVEE_IN_QUARTERS:   # v13.572: in your quarters a tap gets her guide lines, one after the other
		said.text = str(Data.EVEE_GUIDE[asst_guide % Data.EVEE_GUIDE.size()])
		asst_guide += 1
		_log("AURORA", said.text)
		if Sfx.voice_on(): Sfx.read_aloud(said.text, "", 1.15, true)
	open_call("r", "Aurora", "Your companion · live", said.text, "res://assets/portraits/evee_normal.png", 0.0, {"id": "assistant"})   # v5.6: the same call screen as in flight

## v13.580 (owner: "when I tap on her she doesn't disappear into a little mini comm ... when I click on her it's like you're
## activating her mic button, and then you have an open mic to talk to her, instead of a little tablet on the side, unless
## you're in a ship"): tapping her body in a room opens the mic to her. She stays where she stands; what she hears and
## says shows in one caption line; tap her again to close the mic. The call tablet is still what CALL and CONTACTS open.
var asst_direct := false     # the open mic to her is on (no tablet)
var _mic_state := ""
var asst_caption: Label
func asst_talk() -> void:
	if _call_open("r") and str(calls["r"].get("id", "")) == "assistant": close_call("r")
	asst_direct = not asst_direct
	_asst_caption_make()
	if not asst_direct:
		asst_free = false
		if OS.has_feature("web"): JavaScriptBridge.eval("window.hlStopListen && window.hlStopListen()")
		asst_caption.visible = false
		return
	_asst_play("talk")
	asst_caption.visible = true
	asst_greeted = true   # (no recorded greeting here: the open mic would hear it)
	_mic_state = ""
	if not OS.has_feature("web"):   # (no mic outside the browser game: she gives her guide lines instead)
		_asst_caption(str(Data.EVEE_GUIDE[asst_guide % Data.EVEE_GUIDE.size()]))
		asst_guide += 1
		return
	asst_free = true   # the mic stays open between lines; it pauses while she talks (see _poll_speech)
	JavaScriptBridge.eval("window.hlListen && window.hlListen(true)")
	_asst_caption("Mic open. Ask me anything, pilot.", true)

func _asst_caption_make() -> void:
	if is_instance_valid(asst_caption): return
	asst_caption = Label.new()
	asst_caption.name = "AuroraCaption"
	asst_caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	asst_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	asst_caption.add_theme_font_size_override("font_size", 20)
	asst_caption.add_theme_color_override("font_color", Color(0.85, 0.97, 1.0))
	asst_caption.add_theme_color_override("font_outline_color", Color(0, 0.05, 0.1, 0.95))
	asst_caption.add_theme_constant_override("outline_size", 6)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.02, 0.07, 0.12, 0.78)
	sb.border_color = Color(0.3, 0.8, 1.0, 0.9)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(10)
	asst_caption.add_theme_stylebox_override("normal", sb)
	asst_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	asst_caption.anchor_left = 0.24
	asst_caption.anchor_right = 0.76
	asst_caption.anchor_top = 0.84
	asst_caption.anchor_bottom = 0.84
	asst_caption.grow_vertical = Control.GROW_DIRECTION_BEGIN
	asst_caption.visible = false
	add_child(asst_caption)

func _asst_caption(line: String, listening := false) -> void:
	_asst_caption_make()
	asst_caption.text = ("● " if listening or asst_free else "") + "AURORA:  " + line
	asst_caption.visible = asst_direct

## v12.61: Aurora says something to you in the station (a tip): her call, her line, the log
func evee_say(line: String) -> void:
	_asst_play("talk")
	var said: Label = asst_chat.find_child("Said", true, false)
	if said != null: said.text = line
	open_call("r", "Aurora", "Your companion · tip", line, "res://assets/portraits/evee_normal.png", 0.0, {"id": "assistant"})
	_log("AURORA", line)
	if Sfx.voice_on(): Sfx.read_aloud(line, "", 1.15, true)

func _asst_voice() -> void:
	var ap := AudioStreamPlayer.new()
	ap.stream = load("res://assets/assistant/greet.mp3")
	add_child(ap)
	ap.finished.connect(ap.queue_free)
	ap.play()

## Say something to whoever you are talking to (Aurora, or the person on the call): the brain answers (the rule engine
## for now; Echo Vision's brain plugs in through Brain.responder).
## v13.340 (owner: "on my phone I tap Aurora and call her; I ask her to come, she says 'All right, I'll be there right
## away', hangs up, and walks over"). She is on your phone when you dock; asking her to come brings her into the room.
var evee_here := true
var evee_walk := -1.0   # seconds into her walk over (-1: not walking)
var _come_re: RegEx = null
func wants_report(t: String) -> bool:
	return Diag.wants(t)

func wants_come(t: String) -> bool:
	if _come_re == null:
		_come_re = RegEx.new()
		_come_re.compile("(?i)\\b(come (here|over|to me|see me|meet me|find me|join me)|get (over )?here|where are you|can you come|need you here|meet me)\\b")
	return _come_re.search(t) != null

func evee_come() -> void:
	var line: String = Data.EVEE_COME_LINE if not evee_here else "I'm right here, pilot."
	(asst_chat.find_child("Said", true, false) as Label).text = line
	if not calls["r"].is_empty():
		calls["r"]["line"] = line
		call_ctl["r"].queue_redraw()
	_log("AURORA", line)
	if Sfx.voice_on() or asst_free or _spoke: Sfx.read_aloud(line, "", 1.15, true)
	_spoke = false
	if evee_here: return
	get_tree().create_timer(Data.EVEE_HANGUP_S).timeout.connect(func():
		if str(calls["r"].get("id", "")) == "assistant": close_call("r")
		evee_arrive())

## She walks into the room: from far off (small, near the floor line of the room) up to where she stands, a step in
## her stride; the walk clip when there is one (assets/assistant/walk_fwd.ogv), else her idle clip.
func evee_arrive() -> void:
	if evee_here: return
	evee_here = true
	evee_walk = 0.0
	asst_yaw = -1.0   # (she comes to the middle of what you are looking at)
	_asst_show(screen)
	if asst.visible: _asst_play("walk_fwd" if ResourceLoader.exists("res://assets/assistant/walk_fwd.ogv") else "idle_a")

func _evee_walk_step(dt: float) -> void:
	if evee_walk < 0.0: return
	evee_walk += dt
	if evee_walk >= Data.EVEE_WALK_S:
		evee_walk = -1.0
		asst.modulate.a = 1.0
		if asst.visible and str(asst.get_meta("clip", "")) == "walk_fwd": _asst_play("idle_a")
		return
	if not asst.visible: return
	var k := clampf(evee_walk / Data.EVEE_WALK_S, 0.0, 1.0)
	var e := 1.0 - pow(1.0 - k, 2.0)   # (quick at first, slowing as she reaches you)
	var sc := lerpf(Data.EVEE_WALK_FROM, 1.0, e)
	var S := get_viewport_rect().size
	var r := Rect2(asst.position, asst.size)
	var ax := r.position.x + r.size.x * 0.5
	var ay := minf(r.end.y, S.y) - S.y * Data.EVEE_WALK_RISE * (1.0 - e)   # (far off: her feet higher up the floor)
	var bob := absf(sin(evee_walk * TAU * Data.EVEE_STEP_HZ * 0.5)) * Data.EVEE_STEP_BOB * sc   # (a step in her stride)
	asst.size = r.size * sc
	asst.position = Vector2(ax - asst.size.x * 0.5, ay - (minf(r.end.y, S.y) - r.position.y) * sc - bob)
	asst.modulate.a = clampf(evee_walk / 0.35, 0.0, 1.0)

func asst_ask(t: String) -> void:
	if t.strip_edges() == "": return
	var ed: LineEdit = asst_chat.find_child("AskLine", true, false)
	ed.text = ""
	if not _call_open(talk_side):
		if _call_open("r"): talk_side = "r"
		elif _call_open("l"): talk_side = "l"
		elif not asst_direct: asst_tap()
	var sd := talk_side
	var d: Dictionary = calls[sd] if not (asst_direct and not _call_open(sd)) else {"id": "assistant", "from": "Aurora"}
	var id := str(d.get("id", "assistant"))
	if id == "": id = "assistant"
	_log("YOU", t.strip_edges())
	if asst_direct and id == "assistant": _asst_caption("\"%s\" ..." % t.strip_edges())
	if id == "assistant" and wants_report(t):   # v13.583 (owner): "report a problem": she writes up what the game is doing, to copy
		Diag.show(get_tree().current_scene)
		var rl := "I've written up what I can see. Tap COPY and paste it to Claude."
		(asst_chat.find_child("Said", true, false) as Label).text = rl
		if asst_direct: _asst_caption(rl)
		_log("AURORA", rl)
		return
	if id == "assistant" and wants_come(t):   # v13.340
		ed.text = ""
		evee_come()
		return
	var mg = get_tree().current_scene.get("ui_glow")   # v13.663: you asked about a button: it glows
	if id == "assistant" and mg != null: mg.point(mg.named(t))
	var ctx := {"system": GS.system_id, "hostiles": 0, "kills": GS.kills, "credits": GS.credits, "station": str(base.get("name", ""))}
	Brain.ask(id, t, ctx, func(line: String):
		var clean := line
		if clean.begins_with("["): clean = clean.substr(clean.find("]") + 1)
		clean = clean.strip_edges()
		if clean != "": clean = clean[0].to_upper() + clean.substr(1)
		(asst_chat.find_child("Said", true, false) as Label).text = clean
		if asst_direct and id == "assistant": _asst_caption(clean)
		if not calls[sd].is_empty():
			calls[sd]["line"] = clean
			call_ctl[sd].queue_redraw()
		_log(str(d.get("from", "Aurora")).to_upper(), clean)
		var loud := Sfx.voice_on() or asst_free or _spoke
		if id == "assistant":
			_asst_play("talk")
			if loud: Sfx.read_aloud(clean, "", 1.15, true)   # (talk to her and she talks back)
		elif loud: Sfx.play_character_voice(str(d.get("voice_id", id)), "", clean, float(d.get("voice", 1.0)), bool(d.get("female", false)))
		_spoke = false)

var _spoke := false   # the last question came by voice

## v3.8: the chat log (v11.4: everyone you talk to, with their names; open it with LOG).
func _log(who: String, line: String) -> void:
	if line.strip_edges() == "": return
	asst_log.append([who, line])
	if asst_log.size() > 60: asst_log.pop_front()
	_log_text()

func _log_text() -> void:
	if comms_panel == null: return
	var lt: Label = comms_panel.find_child("LogText", true, false)
	if lt == null: return
	lt.text = "\n".join(asst_log.map(func(e): return "%s: %s" % [e[0], e[1]])) if not asst_log.is_empty() else "Nothing said yet."
	var sc: ScrollContainer = comms_panel.find_child("CommsScroll", true, false)
	sc.set_deferred("scroll_vertical", 100000)

func set_log_open(on: bool) -> void:
	open_comms("log" if on else "")

## v3.8 (owner): the mic. In the browser game the phone's own speech recognition hears you (it asks for the mic once);
## MIC hears one line; HANDS-FREE keeps listening between lines (and stops while she talks so she doesn't hear herself).
func asst_listen() -> void:
	if not OS.has_feature("web"):
		status.text = "The mic works in the browser game on your phone."
		return
	JavaScriptBridge.eval("window.hlListen && window.hlListen(%s)" % ("true" if asst_free else "false"))
	(asst_chat.find_child("Said", true, false) as Label).text = "Listening..."
	status.text = "Listening..."

func set_hands_free(on: bool) -> void:
	asst_free = on
	var hf: Button = asst_chat.find_child("HandsFree", true, false)
	if hf != null:
		hf.text = "● HANDS-FREE" if on else "HANDS-FREE"
		if on: hf.add_theme_color_override("font_color", Color(0.4, 1.0, 0.6))
		else: hf.remove_theme_color_override("font_color")
	if on: asst_listen()
	elif OS.has_feature("web"): JavaScriptBridge.eval("window.hlStopListen && window.hlStopListen()")

## What the mic heard comes here (also used by the tests).
func asst_heard(t: String) -> void:
	if t.strip_edges() == "": return
	_spoke = true
	asst_ask(t)

func _poll_speech(dt: float) -> void:
	if not OS.has_feature("web") or not (asst_chat.visible or asst_direct): return
	_speech_t += dt
	if _speech_t < 0.2: return
	_speech_t = 0.0
	JavaScriptBridge.eval("window.hlSpeech && window.hlSpeech.pause(%s)" % ("true" if Sfx.voice_busy() else "false"))
	if asst_direct:   # v13.581 (owner: "after I click on her I can't talk to her, she's not answering back"): say why the mic can't hear
		var st := str(JavaScriptBridge.eval("window.hlSpeech ? window.hlSpeech.status() : 'none'"))
		if st != _mic_state:
			_mic_state = st
			if st == "none": _asst_caption("I can't hear you here: this browser has no speech recognition. Open the game in Chrome, or use CALL and TYPE.")
			elif st.begins_with("err:not-allowed") or st.begins_with("err:service-not-allowed"): _asst_caption("I can't hear you: the microphone is blocked for this site. Tap the lock by the address bar, allow the microphone, then tap me again.")
			elif st.begins_with("err:audio-capture"): _asst_caption("I can't hear you: no microphone was found.")
			elif st.begins_with("err:network"): _asst_caption("I can't hear you: speech recognition needs the internet and it didn't answer.")
			elif st == "on": _asst_caption("Listening. Go ahead, pilot.", true)
	var got = JavaScriptBridge.eval("window.hlSpeech ? window.hlSpeech.take() : ''")
	if got != null and str(got) != "": asst_heard(str(got))

func _room_faction() -> String:
	if room_override != "": return room_override
	var f := str(Factions.owner_of(base, Data.SYSTEMS[GS.system_id])).to_lower()
	if f.begins_with("liberator"): f = "liberator"
	if f.begins_with("savager"): f = "savagers"
	return f if f in Data.ROOM_FACTIONS else ""

## The room for this page: "" when the faction's rooms are not in yet (the station picture shows instead).
## v11.41: the file name of room `key` ("orion_shipyard") in this station's room set (Data.ROOM_SETS / STATION_ROOM_SET).
func room_file(key: String, sys_id := "") -> String:
	var f := key.get_slice("_", 0)
	var rn := key.substr(f.length() + 1)
	if sys_id == "": sys_id = str(GS.system_id)
	if kind == "planet" and Data.PLANET_HUB_ROOMS.has(sys_id) and rn in Data.PLANET_HUB_ROOMS[sys_id]:   # v11.57: the planet's own room
		var pf := "planet_%s_%s" % [sys_id, rn]
		if ResourceLoader.exists("res://assets/rooms/%s/%s.jpg" % [f, pf]) or Packs.PACKS.has("room_%s_%s" % [f, pf]): return pf   # (v11.72: or in its own pack, still coming)
	var set_id := str(Data.STATION_ROOM_SET.get(sys_id, "1"))   # (a planet room not in yet: the system's main station room)
	var sets: Dictionary = Data.ROOM_SETS.get(f, {})
	return str((sets.get(set_id, {}) as Dictionary).get(rn, rn))

## v12.4 (owner: the GPT panoramas as placeholders): this place's own room for game room `rn`, "" when it has none.
## Rooms live in assets/rooms/loc/<system>_<place>_<room>.jpg (Data.LOC_ROOMS); a place with one room uses it everywhere.
var loc_rooms := not ("--autotest" in OS.get_cmdline_user_args()) or OS.get_environment("HL_LOCROOMS") != ""   # (the old room tests keep the faction rooms)
func loc_room(rn: String) -> String:
	if not loc_rooms or room_override != "" or base.is_empty(): return ""
	var place := str(GS.system_id) + "_" + str(base.get("name", "")).to_lower().replace(" ", "").replace("-", "").replace("'", "")
	place = str(Data.LOC_ROOM_ALIAS.get(place, place))
	if not Data.LOC_ROOMS.has(place): place = loc_fuzzy(place)
	var rs: Array = Data.LOC_ROOMS.get(place, [])
	if rs.is_empty(): return ""
	var r := str(rs[0]) if rs.size() == 1 and str(rs[0]) == "commandnest" else str(Data.LOC_ROOM_OF.get(rn, ""))   # (a half-made place: only the rooms it has)
	return "loc_%s_%s" % [place, r] if r in rs else ""

## v12.17 (owner: "the names don't match"): a visiting station or a small moon may be named with a different type word in
## the checklist than in the game (Savagers Depot / Relay, Vega Minor / Secundus): the room set of the same place with any
## word of the same kind is used.
const LOC_SAME_WORDS := [["embassy", "freeport", "relay", "depot"], ["secundus", "minor", "smoon", "ii"]]
static func loc_fuzzy(place: String) -> String:
	for grp in LOC_SAME_WORDS:
		for w in grp:
			if not place.ends_with(w): continue
			var stem := place.substr(0, place.length() - w.length())
			for w2 in grp:
				if w2 != w and Data.LOC_ROOMS.has(stem + w2): return stem + w2
	return place

func room_for(s: String) -> String:
	# v13.288 (owner: "it should be like the EQUIPMENT page"): the hangar's tabs always show the bay and your ship (the
	# place's own rooms were standing in for WEAPONS / REPAIR & AMMO, with no ship and no weapon pictures)
	if s == "equipment": return ""
	var lrn := str(Data.ROOM_OF.get(s, ""))
	var lr := loc_room(lrn) if lrn != "" else ""
	if lr != "": return lr
	var f := _room_faction()
	if f == "": return ""
	if s == "equipment":   # v3.9 (owner): the hangar's WEAPON tab stood in the weapons room, REPAIR & AMMO in supplies
		var hr := ""   # v13.97 (owner: "why is the bg dark ... like Armored Core"): never: the bay and your ship / mech, always
		return "%s_%s" % [f, hr] if hr != "" else ""
	if not Data.ROOM_OF.has(s): return ""
	var rn: String = Data.ROOM_OF[s]
	# v11.54 (owner): an ally or rival station has 5 rooms (one shared art set); its other pages stand in its main hub
	var role := str(base.get("role", ""))
	if role == "ally" and not (rn in Data.ALLY_ROOMS): rn = "main_hub"
	if role == "rival" and not (rn in Data.RIVAL_ROOMS): rn = "main_hub"
	return "%s_%s" % [f, rn]

## v13.568: the download pack that holds page `s`'s room picture here ("" = none).
func room_pack(s: String) -> String:
	var key := room_for(s)
	if key == "": return ""
	if room_file(key).begins_with("planet_"): return "room_%s_%s" % [key.get_slice("_", 0), room_file(key)]
	return "room_" + key

func _show_room(s: String) -> void:
	var key := room_for(s)
	if key == "":
		room_view.visible = false
		room_key = ""
		crew.room_changed("")
		crowd.room_changed("")
		asst_seam = false
		if room_vid != null: room_vid.stop()
		_room_sounds("")
		return
	var f := key.get_slice("_", 0)
	var rn := key.substr(f.length() + 1)
	var pk := "room_" + key
	var path := "res://assets/rooms/%s/%s.jpg" % [f, room_file(key)]   # v11.41: this station's room set (Data.ROOM_SETS)
	if room_file(key).begins_with("planet_"): pk = "room_%s_%s" % [f, room_file(key)]   # v11.72: a planet's own room comes in its own pack
	var hostile_room := false
	if lockdown_due() and Packs.PACKS.has("room_hostile_" + key):   # v9.3 (owner): their people want you gone: the wrecked, red-lit room
		pk = "room_hostile_" + key
		path = "res://assets/rooms_hostile/%s/%s.jpg" % [f, rn]
		hostile_room = true
	if not (Packs.is_ready(pk) and ResourceLoader.exists(path)):
		Packs.request(pk)
		if not Packs.pack_ready.is_connected(_on_room_pack): Packs.pack_ready.connect(_on_room_pack)
		room_view.visible = false
		return
	var m := room_view.material as ShaderMaterial
	if key != room_key or hostile_room != room_hostile:   # a new room: face its front, and let the last picture go
		room_key = key
		room_hostile = hostile_room
		asst_yaw = -1.0
		var ws := worst_seam(key) if not hostile_room else -1.0
		asst_seam = ws >= 0.0
		if asst_seam: asst_yaw = ws
		if (s == "hub" or (s == "ship" and Data.EVEE_IN_QUARTERS)) and not hostile_room:   # v13.581: on the main hub she starts on the right (Data.ASST_HUB_X). v13.572: in your quarters she stands where you look, not round the corner on a seam
			asst_seam = false
			asst_yaw = -1.0
		room_yaw = Data.ROOM_FRONT
		room_pitch = 0.0
		room_idle = 0.0
		m.set_shader_parameter("strip", load(path))
		_room_video(path.get_basename() + ".ogv" if not hostile_room else "")
	elif room_vid_on and not room_vid.is_playing(): room_vid.play()   # (back in the same room)
	room_view.visible = true
	room_view.modulate = base.get("tint", Color.WHITE) if base.get("role", "") == "ally" else Color.WHITE   # v11.54: ally stations: one art set, told apart by tint
	if kind == "planet" and Data.PLANET_HUB_SKY.has(str(GS.system_id)) and not room_file(key).begins_with("planet_"): room_view.modulate = Data.PLANET_HUB_SKY[str(GS.system_id)]   # v11.57: the lava sky's light
	crew.room_changed(key if not hostile_room else "")
	crowd.full = "%s/%s" % [f, room_file(key)]
	crowd.room_changed(room_file(key) if not hostile_room else "")
	_update_room(0.0)

## v13.528 (owner: walking the station gave a black screen with a sad face: the phone's browser ran out of memory): the
## room's 360 picture and its moving loop let go while you walk the deck (they load again when you come back).
func release_room() -> void:
	if room_vid != null:
		room_vid.stop()
		room_vid.stream = null
	room_vid_on = false
	room_takes = []
	for ap in room_snd: (ap as AudioStreamPlayer).queue_free()
	room_snd = []
	if room_view != null and room_view.material is ShaderMaterial: (room_view.material as ShaderMaterial).set_shader_parameter("strip", null)
	room_key = ""

## v5.9 (owner): an animated room. The still shows at once; the moving loop takes over once its first frame is in.
var room_vid: VideoStreamPlayer
var room_vid_on := false
func _room_video(vpath: String) -> void:
	room_vid_on = false
	if room_vid == null:
		room_vid = VideoStreamPlayer.new()
		room_vid.name = "RoomVideo"
		room_vid.mouse_filter = Control.MOUSE_FILTER_IGNORE
		room_vid.size = Vector2(2, 2)
		room_vid.modulate.a = 0.0   # (decodes, never drawn itself: the room shader draws its frames)
		room_vid.loop = true
		room_vid.volume_db = -80.0
		add_child(room_vid)
		move_child(room_vid, 0)   # (at the back: LAUNCH stays the last child, on top of everything)
		room_vid.finished.connect(_room_vid_next)
	room_vid.stop()
	room_vid.stream = null
	_room_sounds(vpath.get_basename())
	room_takes = []
	room_take = 0
	if not ResourceLoader.exists(vpath): return
	room_takes = [vpath]
	var b := vpath.get_basename() + ".b.ogv"   # v11.35 (owner: "2 varieties: one loop, then it goes to the next")
	if ResourceLoader.exists(b): room_takes.append(b)
	room_vid.loop = room_takes.size() == 1
	room_vid.stream = load(vpath)
	room_vid.play()
	room_vid_on = true

var room_takes: Array = []   # v11.35: the moving room's takes, played one after another
var room_take := 0
func _room_vid_next() -> void:
	if not room_vid_on or room_takes.size() < 2: return
	room_take = (room_take + 1) % room_takes.size()
	room_vid.stream = load(str(room_takes[room_take]))
	room_vid.play()

## v5.9 (owner, Echo Vision style): each third of an animated room has its own sound. Facing it: Data.ROOM_SND_FRONT;
## at a join the two neighbours each Data.ROOM_SND_SEAM; off screen: silent.
var room_snd: Array = []
func _room_sounds(base_path: String) -> void:
	for p in room_snd: (p as AudioStreamPlayer).queue_free()
	room_snd = []
	for i in 3:
		var ap := "%s.a%d.ogg" % [base_path, i + 1]
		if not ResourceLoader.exists(ap): continue
		var st: AudioStream = load(ap)
		if st is AudioStreamOggVorbis: (st as AudioStreamOggVorbis).loop = true
		var pl := AudioStreamPlayer.new()
		pl.stream = st
		pl.volume_db = -80.0
		pl.set_meta("third", i)
		add_child(pl)
		move_child(pl, 0)   # (v11.5: at the back, so LAUNCH stays the last child, on top of everything)
		pl.play()
		room_snd.append(pl)

static func third_level(yaw: float, third: int, vis_w: float) -> float:
	var d: float = absf(fposmod(yaw - (third + 0.5) / 3.0 + 0.5, 1.0) - 0.5)
	var seam := 1.0 / 6.0
	if d <= seam: return lerpf(Data.ROOM_SND_FRONT, Data.ROOM_SND_SEAM, d / seam)
	# v13.142 (owner: "as it turns away it gets lower and lower ... once you pass that 90 degrees point it disappears"):
	# from the join (60 degrees off its middle) down to silent at 90 degrees, whatever the screen shows
	return lerpf(Data.ROOM_SND_SEAM, 0.0, clampf((d - seam) / (Data.ROOM_SND_GONE - seam), 0.0, 1.0))

func _room_sound_levels(dt: float) -> void:
	if room_snd.is_empty(): return
	var vv = (room_view.material as ShaderMaterial).get_shader_parameter("vis_w")
	var vw: float = float(vv) if vv != null else 0.25   # (not set until the room has been drawn once)
	for p in room_snd:
		var pl := p as AudioStreamPlayer
		var want: float = third_level(room_yaw, int(pl.get_meta("third")), vw) if (room_view.visible and visible) else 0.0
		if Sfx.voice_busy(): want *= Data.ROOM_SND_DUCK   # v13.142 (owner): Aurora, the NPCs, comms and briefings speak at full; the room drops to a quarter
		var now := db_to_linear(pl.volume_db)
		pl.volume_db = linear_to_db(maxf(lerpf(now, want, clampf(dt * 8.0, 0.0, 1.0)), 0.0001))

func _on_room_pack(pk: String) -> void:
	if visible and pk.begins_with("room_") and (pk == "room_" + room_for(screen) or pk == "room_hostile_" + room_for(screen) or (room_for(screen) != "" and pk == "room_%s_%s" % [room_for(screen).get_slice("_", 0), room_file(room_for(screen))])):
		if screen == "equipment": show_screen("equipment")   # (the bay picture steps aside for the room)
		else: _show_room(screen)

## Look round: drag (in screen pixels), the right stick, or the phone itself.
func look_by(rel: Vector2) -> void:
	var S := get_viewport_rect().size
	var m := room_view.material as ShaderMaterial
	room_yaw = fposmod(room_yaw - rel.x / maxf(S.x, 1.0) * float(m.get_shader_parameter("vis_w")), 1.0)
	room_pitch = clampf(room_pitch - rel.y / maxf(S.y, 1.0) * 2.5, -1.0, 1.0)
	room_idle = 0.0

func _update_room(dt: float) -> void:
	if not room_view.visible: return
	var m := room_view.material as ShaderMaterial
	_room_sound_levels(dt)
	if room_vid_on and room_vid.is_playing():
		var vt := room_vid.get_video_texture()
		if vt != null and vt.get_width() > 0 and m.get_shader_parameter("strip") != vt: m.set_shader_parameter("strip", vt)
	var tex: Texture2D = m.get_shader_parameter("strip")
	var S := get_viewport_rect().size
	if tex != null and S.y > 0.0:
		m.set_shader_parameter("vis_w", (S.x / S.y) * (float(tex.get_height()) / float(tex.get_width())) / Data.ROOM_ZOOM)
	var sx := Input.get_joy_axis(0, JOY_AXIS_RIGHT_X)
	var sy := Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y)
	if absf(sx) > 0.2 or absf(sy) > 0.2:   # the right stick looks round (the left stick has nothing to walk in a picture)
		room_yaw = fposmod(room_yaw + sx * Data.ROOM_STICK * dt, 1.0)
		room_pitch = clampf(room_pitch + sy * 1.2 * dt, -1.0, 1.0)
		room_idle = 0.0
	var sv: Vector2 = stick_vec["l"] + stick_vec["r"]
	if sv != Vector2.ZERO and not look_motion:
		room_yaw = fposmod(room_yaw + sv.x * Data.ROOM_STICK * dt, 1.0)
		room_pitch = clampf(room_pitch + sv.y * 1.2 * dt, -1.0, 1.0)
		room_idle = 0.0
	if look_motion: _motion_look()
	room_idle += dt
	if room_idle > Data.ROOM_DRIFT_AFTER and not look_motion: room_yaw = fposmod(room_yaw + Data.ROOM_DRIFT * dt, 1.0)
	if edit_freeze:   # v13.161 (owner: "once I put a character on there, the background should lock while I move and adjust them")
		room_yaw = edit_view.x
		room_pitch = edit_view.y
		room_idle = 0.0
	m.set_shader_parameter("yaw", room_yaw)
	m.set_shader_parameter("pitch", room_pitch)
	m.set_shader_parameter("zoom", Data.ROOM_ZOOM)
	m.set_shader_parameter("wash", Data.ROOM_WASH)
	m.set_shader_parameter("band", 116.0 / maxf(S.y, 1.0))

## v3.5 (owner: "like VR"): with LOOK set to MOTION, turning the phone turns the view (the web page reads the phone's
## heading; iPhones ask for permission on the next tap).
func set_look_motion(on: bool) -> void:
	look_motion = on
	stick_vec = {"l": Vector2.ZERO, "r": Vector2.ZERO}
	stick_own = {}
	if look_ui != null: look_ui.queue_redraw()
	_motion0 = -999.0
	if on and OS.has_feature("web"): JavaScriptBridge.eval("window.hlMotionStart && window.hlMotionStart()")

func _motion_look() -> void:
	var heading := -999.0
	if OS.has_feature("web"):
		var a = JavaScriptBridge.eval("(window.hlMotion && window.hlMotion.on && window.hlMotion.a !== null) ? window.hlMotion.a : -999")
		heading = float(a) if a != null else -999.0
	else:
		var g := Input.get_gyroscope()
		if g != Vector3.ZERO:
			_motion_yaw0 -= g.y * get_process_delta_time() / TAU
			room_yaw = fposmod(_motion_yaw0, 1.0)
		return
	if heading < -900.0: return
	if _motion0 < -900.0:
		_motion0 = heading
		_motion_yaw0 = room_yaw
	room_yaw = fposmod(_motion_yaw0 + (heading - _motion0) / 360.0, 1.0)   # (v13.125: a compass heading, clockwise)
	# v13.125 (owner): up / down tilt only looks a little up or down (never flips): the tilt away from level, eased
	var tilt = JavaScriptBridge.eval("(window.hlMotion && typeof window.hlMotion.p === 'number') ? window.hlMotion.p : 0")
	room_pitch = clampf(-float(tilt if tilt != null else 0.0) / Data.ROOM_TILT_DEG, -1.0, 1.0)   # (back tilted up = look up)
	room_idle = 0.0

func set_panels_hidden(h: bool) -> void:
	panels_hidden = h
	_photo_words()
	if screen == "equipment": show_screen("equipment")
	else: _layout_windows(screen)

## v9.9 (owner): FULL SCREEN on the station pages (the flight's SPEED button does the same in space).
func toggle_fullscreen() -> void:
	if OS.has_feature("web"): JavaScriptBridge.eval("window.__hlFsToggle && window.__hlFsToggle()", true)
	else:
		var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)
	get_tree().create_timer(0.5).timeout.connect(_fs_text)

func _fs_text() -> void:
	if fs_btn == null: return
	var on := false
	if OS.has_feature("web"): on = bool(JavaScriptBridge.eval("!!(window.__hlFsIsOn && window.__hlFsIsOn())", true))
	else: on = DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	fs_btn.text = "EXIT FULL SCREEN" if on else "FULL SCREEN"

## v9.9 (owner: "the mission text can't scroll up"): the calls stack at the top of the one panel, so the page
## (its list and its UP tab) starts under them instead of hiding beneath them.
func _call_inset() -> float:
	if not _calls_in_panel(): return 0.0
	var y := 0.0
	for k in ["l", "r"]:
		if not calls[k].is_empty(): y += (52.0 if calls[k].get("min", false) else 176.0) + 6.0
	if y > 0.0 and asst_chat != null and asst_chat.visible and not calls["r"].is_empty():
		y += (330.0 if asst_log_open else 150.0) + 6.0
	return y

func _apply_call_inset() -> void:
	var ins := _call_inset()
	if is_equal_approx(ins, _call_top): return
	_call_top = ins
	if content == null: return
	for c in content.get_children():
		if c is Control and (c as Control).has_meta("top0"):
			var top := float(c.get_meta("top0")) + ins
			var room := content.size.y - (138.0 + 126.0 if c.name == "ScrollUp" else 140.0)   # (keeps UP above DOWN, and the list a usable height)
			if room > 0.0: top = minf(top, maxf(float(c.get_meta("top0")), room))
			(c as Control).offset_top = top
			if c.name == "ScrollUp": (c as Control).offset_bottom = top + 120.0

## Where the windows sit for this page (the hangar and HOME keep their own layouts).
## v5.3 (owner): with the panels hidden, no words at all (a clean picture of the world): the name, credits, status,
## tabs and LAUNCH go too; one small button brings everything back.
func _photo_words() -> void:
	for n in [header, subheader, credits_label, status, launch_btn]: n.visible = not panels_hidden
	if alarm_btn != null:   # v11.18: on every screen, on top, except during the fight itself
		alarm_btn.visible = not lockdown
		move_child(alarm_btn, get_child_count() - 1)
		if launch_btn != null: move_child(launch_btn, get_child_count() - 1)   # (LAUNCH stays the top one)
	if subtabs: subtabs.visible = not panels_hidden and subtabs.get_child_count() > 0 and screen != "equipment"   # v8.4: the small page row goes too
	_place_calls()
	left.visible = not panels_hidden and screen != "equipment"
	show_btn.text = "HIDE PANELS"
	show_btn.visible = not panels_hidden
	if fs_btn: fs_btn.visible = false   # v11.1 (owner): the one FULL SCREEN button lives top-left on every screen (Fs)
	look_ui.visible = panels_hidden   # v5.7 (owner): look mode: two sticks like flight, the bar in the middle
	look_bar.visible = panels_hidden
	var lk: Button = look_bar.get_node("Lock")
	lk.text = "TILT" if look_motion else "LOCK"
	look_ui.queue_redraw()

var edit_freeze := false        # v13.161: Crowd Edit holds the room still (no drag, stick, tilt or drift)
var edit_view := Vector2.ZERO   # (yaw, pitch) it holds

## v5.7 (owner): in look mode both sticks turn the view like the flight's look stick (no walking in a picture). Held
## sideways it keeps turning all the way round; up and down stop at the edges.
var stick_vec := {"l": Vector2.ZERO, "r": Vector2.ZERO}
var stick_own := {}   # touch index -> "l" / "r"
func stick_r() -> float: return clampf(get_viewport_rect().size.y * 0.128, 80.0, 100.0)
func stick_home(sd: String) -> Vector2:
	var S := get_viewport_rect().size
	var r := stick_r()
	return Vector2(36.0 + r if sd == "l" else S.x - 36.0 - r, S.y - r - 28.0)

func _draw_look() -> void:
	if not room_view.visible: return
	if edit_freeze: return   # v13.161: no look sticks while Crowd Edit holds the room still
	if look_motion: return   # v13.72 (owner: "remove the analog sticks when you have it on TILT"): the phone does the looking
	for sd in ["l", "r"]:
		var c := stick_home(sd)
		var r := stick_r()
		var v: Vector2 = stick_vec[sd]
		HudStick.draw_stick(look_ui, c, r, v, stick_own.values().has(sd))   # v11.1 (owner): the same new stick as in flight

func _look_input(e: InputEvent) -> void:
	var idx := -1
	var pos := Vector2.ZERO
	var down := false
	var up := false
	if e is InputEventScreenTouch:
		idx = (e as InputEventScreenTouch).index
		pos = (e as InputEventScreenTouch).position
		down = (e as InputEventScreenTouch).pressed
		up = not down
	elif e is InputEventScreenDrag:
		idx = (e as InputEventScreenDrag).index
		pos = (e as InputEventScreenDrag).position
	elif e is InputEventMouseButton and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		idx = 99
		pos = (e as InputEventMouseButton).position
		down = (e as InputEventMouseButton).pressed
		up = not down
	elif e is InputEventMouseMotion and ((e as InputEventMouseMotion).button_mask & MOUSE_BUTTON_MASK_LEFT):
		idx = 99
		pos = (e as InputEventMouseMotion).position
	else: return
	if down: _tap_from[idx] = [pos, Time.get_ticks_msec()]
	elif up and _tap_from.has(idx):   # v13.76 (owner): a tap on a person you placed calls them
		var t0: Array = _tap_from[idx]
		_tap_from.erase(idx)
		if (t0[0] as Vector2).distance_to(pos) < 14.0 and Time.get_ticks_msec() - int(t0[1]) < 450 and crowd != null:
			var who: Dictionary = crowd.person_at(pos)
			if not who.is_empty(): call_placed(who)
	if down:
		for sd in ["l", "r"]:
			if not look_motion and pos.distance_to(stick_home(sd)) < stick_r() * 1.4: stick_own[idx] = sd
		if not stick_own.has(idx):   # (not on a stick: drag the room as before)
			look_ui.mouse_filter = Control.MOUSE_FILTER_PASS
			return
	if not stick_own.has(idx): return
	var sd2: String = stick_own[idx]
	if up:
		stick_own.erase(idx)
		stick_vec[sd2] = Vector2.ZERO
	else: stick_vec[sd2] = ((pos - stick_home(sd2)) / (stick_r() * 0.6)).limit_length(1.0)
	room_idle = 0.0
	look_ui.queue_redraw()
	look_ui.accept_event()

## v8.5 (owner, hub spec): one floating panel on the right for every page; only the dealers (SHIPS, MECHS) keep the
## left window, because the model you are looking at stands in it. The panel folds to a small tab (panel_min).
var panel_min := false
var panel_tab: Button
func _panel_page(s: String) -> bool: return not (s in ["equipment", "ships", "mechs"])
## v11.2 (owner): width of the one panel: 2 wide for every 3 tall (it fills the height between the top bar and the bottom row).
func panel_w() -> float:
	var S := get_viewport_rect().size
	return clampf((S.y - CONTENT_Y - 66.0) * Data.HUB_PANEL_ASPECT, 240.0, minf(S.x * 0.45, (S.x - right_reserve() - 24.0 - 16.0) * 0.5))   # (v11.4: two always fit side by side)

func _layout_windows(s: String) -> void:
	_show_room(s)
	_asst_show(s)
	var split: bool = not (s in ["hub", "equipment"])
	var one: bool = _panel_page(s)
	content.mouse_filter = Control.MOUSE_FILTER_STOP if not full_page(s) else content.mouse_filter
	var fold: bool = panels_hidden and not full_page(s)
	content.visible = not fold and not (one and panel_min) and s != "hub"   # v11.61 (owner): no text box on the hub: the room, and the call on the right
	leftwin.visible = split and not one and not fold and not Data.HUB_DEVICES   # v13.338: one work device (the model you look at stands in it)
	show_btn.visible = true
	if full_page(s):   # (the hangar uses the whole screen; v12.72: the garage too)
		content.anchor_left = 0.0
		content.anchor_right = 1.0
		content.clip_contents = false
	else:
		content.clip_contents = true   # v11.4 (owner: "nothing outside"): a page never spills out of its tablet
		leftwin.clip_contents = true
	_photo_words()   # (places the calls, and the tablets beside them)
	if leftwin.visible and leftwin.get_child_count() == 0: _left_window(s)
	if (one and s != "hub") or two_tablets(s):
		var g := StyleBoxFlat.new()   # the panel's glass: see-through, so the station shows behind it
		g.bg_color = Data.HUB_GLASS   # v11.11 (owner): darker blue see-through glass (light blue was hard to read)
		g.border_color = Color(0.6, 0.9, 1.0, 0.85)
		g.set_border_width_all(2)
		tech_cut(g, 16)
		content.add_theme_stylebox_override("panel", g)
		if Data.HUB_DEVICES:   # v13.338: a device: dark bezel, round corners, the same on every page
			g.border_color = Data.HUB_DEVICE_BEZEL
			g.set_border_width_all(Data.HUB_DEVICE_BEZEL_W)
			g.set_corner_radius_all(Data.HUB_DEVICE_ROUND)
			g.corner_detail = 6
		if two_tablets(s): leftwin.add_theme_stylebox_override("panel", g)
	else: leftwin.remove_theme_stylebox_override("panel")
	_panel_tab_place(s)

## v11.4 (owner): the MISSION BOARD is a big landscape window (3 wide for 2 tall); the SHIPYARD and MECHS have two
## 2 x 3 tablets, one each side.
func board_page(s: String) -> bool: return s in ["missions", "bounty", "boarding", "board"]
## v13.321 (owner: "the faction interface box should be bigger, just like the mission board"): COMMAND too
func wide_page(s: String) -> bool: return board_page(s) or s in ["command", "faction"]
## v12.72: pages that take the whole screen (the hangar bay; the garage, owner's mock-up)
func full_page(s: String) -> bool: return s in ["equipment", "loadout"]
func two_tablets(s: String) -> bool: return s in ["ships", "mechs"]

## The tablets sit between the calls: the page clear of the comms column on the right, the left tablet clear of a
## call on the left.
func _place_tablets() -> void:
	if content == null or full_page(screen): return
	var S := get_viewport_rect().size
	var rr := right_reserve()
	var pw := panel_w()
	content.offset_bottom = -66.0
	if Data.HUB_DEVICES:   # v13.338: every page the same: the device on the left, phone size or a tablet out to the phone
		var l0 := left_reserve()
		content.anchor_left = 0.0
		content.anchor_right = 0.0
		content.offset_left = l0
		content.offset_right = l0 + device_w()
		content.offset_bottom = -Data.HUB_DEVICE_BOTTOM   # (the message line runs under it, clear of the page)
		if status != null and screen != "equipment":
			status.offset_left = l0
			status.offset_right = -right_reserve()
			status.offset_top = -Data.HUB_DEVICE_BOTTOM + 2.0
			status.offset_bottom = -66.0
		if device_btn != null:
			device_btn.text = "PHONE SIZE" if device_big else "⤢ TABLET"
			device_btn.disabled = not device_big and page_needs_tablet()
		if panel_tab != null:
			panel_tab.anchor_left = 0.0
			panel_tab.anchor_right = 0.0
			panel_tab.offset_left = l0
			panel_tab.offset_right = l0 + 54.0
			panel_tab.text = "▶"
		return
	if wide_page(screen):   # (3 wide for 2 tall; on a tall screen it is shorter rather than narrower)
		pw = clampf((S.y - CONTENT_Y - 66.0) * Data.HUB_BOARD_ASPECT, 240.0, S.x - rr - left_reserve() - 8.0)
		content.offset_bottom = minf(-66.0, CONTENT_Y + pw / Data.HUB_BOARD_ASPECT - S.y)
	if two_tablets(screen):   # (the second tablet at the right)
		content.anchor_left = 1.0
		content.anchor_right = 1.0
		content.offset_right = -rr
		content.offset_left = -rr - pw
	else:   # v11.11 (owner): the page is the box on the LEFT (2 x 3; the mission board grows into a 3 x 2 tablet)
		var lr := left_reserve()
		content.anchor_left = 0.0
		content.anchor_right = 0.0
		content.offset_left = lr
		content.offset_right = lr + pw
	if two_tablets(screen):
		leftwin.anchor_left = 0.0
		leftwin.anchor_right = 0.0
		leftwin.offset_left = left_reserve()
		leftwin.offset_right = left_reserve() + panel_w()
	if panel_tab != null:   # (the folded page: a tab at the left)
		panel_tab.anchor_left = 0.0
		panel_tab.anchor_right = 0.0
		panel_tab.offset_left = left_reserve()
		panel_tab.offset_right = left_reserve() + 54.0
		panel_tab.text = "▶"

## v13.338: the work device's width: a phone (2 wide for 3 tall) or, maximised, a tablet out to your phone on the right.
func device_w() -> float:
	var S := get_viewport_rect().size
	var pw := panel_w()
	if not device_big and not page_needs_tablet(): return pw
	return maxf(pw, S.x - right_reserve() - left_reserve() - 8.0)

## v13.338: a page too wide for the phone (the mission board's tabs, the shipyard's rows) opens on the tablet.
func page_needs_tablet() -> bool:
	if content == null: return false
	if two_tablets(screen): return true   # (the list and the model you are looking at)
	for sc in content.get_children():
		if sc is ScrollContainer and not (sc as Node).is_queued_for_deletion() and (sc as ScrollContainer).get_child_count() > 0:
			var c: Control = (sc as ScrollContainer).get_child(0)
			var need: float = c.get_combined_minimum_size().x - (sc as Control).offset_right + (sc as Control).offset_left + 4.0
			return need > panel_w() * Data.HUB_DEVICE_SPILL
	return false

func set_device_big(on: bool) -> void:
	device_big = on
	_place_tablets()

func _panel_tab_place(s: String) -> void:
	if panel_tab == null:
		panel_tab = Button.new()   # v8.5: the folded panel: a small tab at the right edge
		panel_tab.name = "PanelTab"
		panel_tab.anchor_left = 1.0
		panel_tab.anchor_right = 1.0
		panel_tab.offset_left = -64
		panel_tab.offset_right = -10
		panel_tab.offset_top = CONTENT_Y
		panel_tab.offset_bottom = CONTENT_Y + 54
		panel_tab.text = "◀"
		panel_tab.add_theme_font_size_override("font_size", Data.ts(22))
		panel_tab.pressed.connect(func(): set_panel_min(false))
		add_child(panel_tab)
		if launch_btn != null: move_child(launch_btn, get_child_count() - 1)   # (LAUNCH stays on top of everything)
	panel_tab.visible = _panel_page(s) and panel_min and not panels_hidden
	if call_ctl.has("l"): _place_calls()   # (v8.5: calls follow the panel)

func set_panel_min(on: bool) -> void:
	panel_min = on
	_layout_windows(screen)

## v8.5: the panel's title bar: the page name and the fold button.
func _panel_head(v: VBoxContainer, title: String) -> void:
	var hb := HBoxContainer.new()
	hb.name = "PanelHead"
	var t := Control.new()   # (the page's own caption names it; this just pushes the fold button right)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(t)
	var mn := Button.new()
	mn.name = "PanelMin"
	mn.text = "—"
	mn.custom_minimum_size = Vector2(46, 38)
	mn.pressed.connect(func(): set_panel_min(true))
	hb.add_child(mn)
	v.add_child(hb)

## v3.5: where a page's model goes: the left window when it is open, else the page itself (h).
func _left_slot(h: Control) -> Control:
	var sl: Control = leftwin.find_child("LeftSlot", true, false)
	return sl if sl != null and leftwin.visible else h

func _left_window(s: String) -> void:
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 16
	v.offset_top = 14
	v.offset_right = -14
	v.offset_bottom = -12
	v.add_theme_constant_override("separation", 6)
	leftwin.add_child(v)
	var rn := _label(20, Color.WHITE)
	rn.name = "RoomName"
	rn.text = str(Data.ROOM_OF.get(s, s)).replace("_", " ").to_upper()
	rn.clip_text = true
	v.add_child(rn)
	var at := _label(14, CYAN)
	at.text = "%s  ·  %s" % [str(base.get("name", "")), str(Factions.owner_of(base, Data.SYSTEMS[GS.system_id]))]
	at.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(at)
	var sh := GS.ship()
	var you := _label(14, Color(0.85, 0.92, 1.0))
	you.name = "YouNow"
	you.text = "%s\nHull %d / %d  ·  Shield %d\nMissiles %d / %d  ·  Heavy %d / %d\nMines %d / %d" % [str(sh["name"]).to_upper(), int(GS.hull), int(GS.max_hull()), int(GS.max_shield()),
		GS.missiles, GS.max_missiles(), GS.heavy_missiles, GS.max_heavy(), GS.mines, GS.max_mines()]
	v.add_child(you)
	var slot := VBoxContainer.new()   # a page can put its model here (the ship or mech you are looking at)
	slot.name = "LeftSlot"
	slot.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(slot)
	if room_view.visible or room_for(s) != "":
		var lk := Button.new()
		lk.name = "LookMode"
		lk.text = "LOOK: TURN PHONE" if look_motion else "LOOK: DRAG"
		lk.custom_minimum_size = Vector2(0, 44)
		lk.clip_text = true
		lk.add_theme_font_size_override("font_size", Data.ts(15))
		lk.pressed.connect(func():
			set_look_motion(not look_motion)
			lk.text = "LOOK: TURN PHONE" if look_motion else "LOOK: DRAG"
			status.text = "Turn your phone to look round (tap once more if it asks to allow motion)." if look_motion else "Drag the room, or use the right stick, to look round.")
		v.add_child(lk)

## v3.5: the pilots' lounge: who is here to talk to.
func _lounge_page() -> void:
	var v := _page_box()
	var cap := _label(18, GOLD)
	cap.text = "PILOTS' LOUNGE"
	v.add_child(cap)
	_people_rows(v)
	if Factions.people_at(base, Data.SYSTEMS[GS.system_id]).is_empty():
		var none := _label(16, Color(0.8, 0.88, 1.0))
		none.text = "No pilots here right now."
		v.add_child(none)
	_escort_rows(v)
	_fixer_rows(v)

## v13.321 (owner: "I need someone in the bar I can talk to and pay, so he can fix the reputation, back to neutral; you
## pay more depending on how bad your reputation is"): THE FIXER sits in every lounge. Any faction you're below neutral
## with: one payment puts it back to neutral (its rival moves the other way). Cost: REP_FIXER_PER_POINT for each point
## below, x (1 + points / REP_FIXER_SCALE), so a HUNTED record costs far more than a CAUTIOUS one.
static func fixer_cost(f: String) -> int:
	var d: float = Factions.below_neutral(f)
	var wanted: float = ceilf(GS.heat) if GS.heat > 0.0 and GS.heat_fac == f else 0.0   # v13.356: and their police after you
	return int(round((d * Data.REP_FIXER_PER_POINT * (1.0 + d / Data.REP_FIXER_SCALE) + wanted * Data.REP_FIXER_PER_HEAT) / 10.0)) * 10

func fixer_factions() -> Array:
	var out: Array = []
	for f in Factions.DEFS:
		if Factions.normal(f) and (Factions.below_neutral(f) > 0.5 or (GS.heat > 0.0 and GS.heat_fac == f)): out.append(f)   # (v13.356: or WANTED by their police)
	out.sort_custom(func(a, b): return Factions.below_neutral(a) > Factions.below_neutral(b))
	return out

func fixer_pay(f: String) -> String:
	var cost := fixer_cost(f)
	if GS.credits < cost: return "THE FIXER: \"That's %d cr. Come back when you have it.\"" % cost
	var was: String = Factions.band(f).to_upper()
	GS.credits -= cost
	Factions.set_neutral(f)
	# v13.345 (owner: "I paid the fee and when I launched there were still enemies, I couldn't dock again; when you
	# fix your reputation everything's friendly again"): a lockdown here by them is called off, and main stands their
	# ships down and lifts any docking ban
	if lockdown and str(Factions.owner_of(base, Data.SYSTEMS[GS.system_id])) == str(f): _end_lockdown()
	record_cleared.emit(str(f))
	GS.changed.emit()
	return "THE FIXER: \"Done. %s forgets about you.\" %s -> %s (%d cr)." % [str(Factions.def(f).get("display_name", f)), was, Factions.band(f).to_upper(), cost]

## v13.341 (owner: "the Fixer in the lounge walks up like Aurora does; you pay him, your standing resets, and that
## faction's missions come back"): what he says when you tap him.
func fixer_line() -> String:
	var fs := fixer_factions()
	if fs.is_empty(): return "Your record's clean, pilot. Nothing for me to fix."
	var f: String = fs[0]
	return "%s has you down as %s. %s cr and it's gone, and their work opens up again. PAY is on your device." % [str(Factions.def(f).get("display_name", f)), str(Factions.info(f)["name"]).to_upper(), _thousands(fixer_cost(f))]

## v13.343 (owner: "a little more whole scale; put him where he blends in with good perspective, a place where he's
## isolated"): the clearest bit of floor in view (between your device and your phone), as far from the room's people
## and from Aurora as it gets; the whole room when nothing in view is clear.
func fixer_spot(key: String) -> float:
	if Data.FIXER_SPOT.has(key): return float(Data.FIXER_SPOT[key][0])   # (picked by eye: open floor, nobody near)
	var xs: Array = []
	var k2 := people_key(key)
	if RoomPeople.ROOMS.has(k2):
		for p in RoomPeople.ROOMS[k2]["people"]: xs.append(float(p[0]))
	if evee_here and asst_yaw >= 0.0: xs.append(asst_yaw)
	var clear := func(y: float) -> float:
		var d := 1.0
		for x in xs: d = minf(d, absf(fposmod(float(x) - y + 0.5, 1.0) - 0.5))
		return d
	var vw := 0.3
	if room_view != null and room_view.material is ShaderMaterial: vw = float((room_view.material as ShaderMaterial).get_shader_parameter("vis_w"))
	var best := -1.0
	var bd := -1.0
	for i in 41:   # in view: from just right of the device to just left of the phone
		var sx: float = lerpf(Data.FIXER_VIEW[0], Data.FIXER_VIEW[1], i / 40.0)
		var y := fposmod(room_yaw + (sx - 0.5) * vw, 1.0)
		var d: float = clear.call(y)
		if d > bd:
			bd = d
			best = y
	if bd >= Data.FIXER_CLEAR: return best
	for i in 200:   # nothing clear in view: the clearest floor in the room
		var d2: float = clear.call(i / 200.0)
		if d2 > bd:
			bd = d2
			best = i / 200.0
	return best

## His size: the room's own standing lines (the lounge's, where everyone sits), else its perspective at the floor line,
## a little bigger than the people there (Data.FIXER_SCALE): {top, feet} as shares of the picture's height.
func fixer_scale(key: String) -> Dictionary:
	var rn := key.substr(key.find("_") + 1)
	var top := 0.0
	var feet := Data.FIXER_FEET
	if Data.FIXER_SPOT.has(key):   # (his spot's own lines, measured off the people standing near it)
		top = float(Data.FIXER_SPOT[key][1])
		feet = float(Data.FIXER_SPOT[key][2])
	elif Data.ASST_ROOM_STAND.has(rn):
		top = float(Data.ASST_ROOM_STAND[rn][0])
		feet = float(Data.ASST_ROOM_STAND[rn][1])
	else:
		var ref := biggest_person(key)
		if ref.is_empty(): return {}
		top = float(ref["top"])
		feet = float(ref["feet"])
	return {"top": feet - (feet - top) * Data.FIXER_SCALE, "feet": feet}

## Tapping him opens the lounge page at his offer.
func fixer_page() -> void:
	if panel_min: panel_min = false
	_keep_scroll = -1
	show_screen("lounge")   # (rebuilt: PAY for your record as it is now)
	for i in 2: await get_tree().process_frame
	var cap: Control = content.find_child("FixerCap", true, false)
	if cap != null and board_sc != null and is_instance_valid(board_sc): board_sc.scroll_vertical = int(cap.position.y)   # (his offer at the top)

## v13.526 (owner: "hire a team to go with you ... police escort ... mercenaries ... factions ... if you keep getting
## killed they might even help you for free"): HIRE AN ESCORT. One sortie: they fly with you from launch until you dock.
func escort_faction() -> String:
	var f := str(Factions.owner_of(base, Data.SYSTEMS[GS.system_id]))
	return f if Factions.has(f) and Factions.normal(f) else ""

func escort_price(kind: String) -> int:
	if kind == "faction" and GS.death_streak >= Data.ESCORT_PITY_DEATHS: return 0   # (the pity crew)
	return int(Data.ESCORTS[kind]["price"])

func hire_escort(kind: String) -> String:
	if not GS.escort.is_empty(): return "You already have %s with you." % GS.escort_name()
	var f := escort_faction()
	if kind == "faction" and f == "": return "No guards here to hire."
	var cost := escort_price(kind)
	if GS.credits < cost: return "That's %d cr. Come back when you have it." % cost
	GS.credits -= cost
	GS.escort = {"kind": kind, "faction": f if kind != "merc" else "", "free": cost == 0}
	if kind == "faction" and Factions.rival(f) != "" and Factions.normal(Factions.rival(f)): Factions.adjust(Factions.rival(f), Data.ESCORT_RIVAL_REP)   # (siding with them)
	GS.changed.emit()
	return "%s hired%s. They'll form up on your wing when you launch." % [GS.escort_name(), " (free: they saw you go down %d times)" % GS.death_streak if cost == 0 else (" for %d cr" % cost)]

func _escort_rows(v: VBoxContainer) -> void:
	var cap := _label(18, GOLD)
	cap.name = "EscortCap"
	cap.text = "HIRE AN ESCORT"
	v.add_child(cap)
	var say := _label(16, Color(0.85, 0.9, 1.0))
	say.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var f := escort_faction()
	if not GS.escort.is_empty():
		say.text = "%s waits in the hangar. They fly with you until you dock again." % GS.escort_name()
		v.add_child(say)
		return
	say.text = "Pilots for hire. They fly with you from launch until you dock again."
	if GS.death_streak >= Data.ESCORT_PITY_DEATHS and f != "":
		say.text = "\"Rough run, pilot. %d times down. Our guards will fly with you, no charge.\"" % GS.death_streak
	v.add_child(say)
	for kind in ["police", "merc", "faction"]:
		if kind == "faction" and f == "": continue
		var E: Dictionary = Data.ESCORTS[kind]
		var price := escort_price(kind)
		var nm: String = GS.escort_name({"kind": kind, "faction": f})
		var ln := _label(15, Color(0.78, 0.85, 0.95))
		ln.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ln.text = "%s  ·  %d ships  ·  %s" % [nm, int(E["n"]), str(E["say"])]
		if kind == "faction" and Factions.rival(f) != "": ln.text += " (%s will like you a little less.)" % str(Factions.def(Factions.rival(f)).get("display_name", Factions.rival(f)))
		v.add_child(ln)
		var b := Button.new()
		b.name = "Escort_" + kind
		b.text = ("HIRE  ·  FREE" if price == 0 else "HIRE  ·  %d cr" % price)
		b.custom_minimum_size = Vector2(0, 52)
		b.disabled = GS.credits < price
		b.pressed.connect(func():
			status.text = hire_escort(kind)
			show_screen(screen))
		v.add_child(b)

func _fixer_rows(v: VBoxContainer) -> void:
	var cap := _label(18, GOLD)
	cap.name = "FixerCap"
	cap.text = "THE FIXER"
	v.add_child(cap)
	var say := _label(16, Color(0.85, 0.9, 1.0))
	say.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var fs := fixer_factions()
	say.text = "\"Records can be changed, for a price. The worse it is, the more it costs.\"" if not fs.is_empty() else "\"Your record's clean. Nothing for me to fix.\""
	v.add_child(say)
	for f in fs:
		var fl := _label(16, (Factions.info(f)["color"] as Color).lightened(0.2))
		fl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		fl.text = "%s: %s%s -> CLEAN" % [str(Factions.def(f).get("display_name", f)).to_upper(), str(Factions.info(f)["name"]), ("  ·  WANTED %d" % int(ceilf(GS.heat))) if GS.heat > 0.0 and GS.heat_fac == f else ""]
		v.add_child(fl)
		var b := Button.new()
		b.name = "Fixer_" + str(f)
		b.text = "PAY %d cr" % fixer_cost(f)
		b.custom_minimum_size = Vector2(0, 52)
		b.clip_text = true
		b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		b.add_theme_color_override("font_color", (Factions.info(f)["color"] as Color).lightened(0.2))
		b.disabled = GS.credits < fixer_cost(f)
		b.pressed.connect(func():
			status.text = fixer_pay(f)
			show_screen(screen))
		v.add_child(b)

func _gui_input(e: InputEvent) -> void:
	if not room_view.visible: return
	if e is InputEventScreenDrag:
		look_by((e as InputEventScreenDrag).relative)
		accept_event()
	elif e is InputEventMouseMotion and ((e as InputEventMouseMotion).button_mask & MOUSE_BUTTON_MASK_LEFT):
		look_by((e as InputEventMouseMotion).relative)
		accept_event()

## v8.2 (owner): the hub's five categories and their pages.
func nav_cats() -> Array:
	# v9.5 (owner: "10 rooms ... get to them from proper links"): every room has its own link
	var hubp: Array = [["hub", "STATION"], ["board", "MISSION BOARD"], ["command", "COMMAND"], ["map", "NAV MAP"]]
	if _surface_planet() != "": hubp.insert(3, ["surface", "SURFACE"])
	return [["hub", "HUB", hubp], ["lounge", "LOUNGE", [["lounge", "LOUNGE"]]],
		["hangar", "HANGAR", [["ships", "SHIPYARD"], ["mechs", "MECHS"], ["equipment", "WEAPONS"], ["loadout", "LOADOUT"]]],
		["supplies", "SUPPLIES", [["supplies", "REPAIR & AMMO"], ["market", "MARKET"], ["repair", "MEDICAL BAY"]]], ["pilot", "PILOT", [["ship", "MY QUARTERS"], ["faction", "FACTION"]]]]

## v13.02: the rebuilt interior of the station you are docked at ("" = not rebuilt, or not the system's main station).
## v13.173 (owner, Liberty Hub: "walk the station needs to be the same station as the boarding stations ... get rid of
## this one"): WALK THE STATION always takes you onto the station's own boarding deck (main.walk_station), never the
## graybox plan interior (that one opens from the Station Viewer's WALK INSIDE while the plans are reviewed).
func walk_target() -> String: return ""

func rebuilt_id() -> String:
	if kind != "station" or not Data.SYSTEMS.has(GS.system_id): return ""
	var st: Dictionary = Data.SYSTEMS[GS.system_id].get("station", {})
	if str(base.get("name", "")) != str(st.get("name", "?")): return ""
	var id := StationInterior.for_model(str(st.get("model", "")))
	return id if id != "" and StationInterior.can_open(id) else ""

func nav_cat(s: String) -> String:
	if s in ["missions", "bounty", "boarding"]: s = "board"
	for cg in nav_cats():
		for pg in cg[2]:
			if pg[0] == s: return cg[0]
	return "hub"

func _menu(id: String) -> void:
	if id == "launch": launch_requested.emit()
	elif id == "map": map_requested.emit()
	else: show_screen(id)

## v1.5k: a page that scrolls (the MISSION BOARD's lists can be longer than the panel).
func _scroll_box() -> VBoxContainer:
	var sc := ScrollContainer.new()
	sc.name = "Scroll"
	sc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sc.offset_left = 24
	sc.offset_top = 18
	sc.offset_right = -14
	sc.offset_bottom = -12
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	board_sc = sc   # v11.3 (owner: "remove the up and down arrows, just hand-scroll"): drag the list itself
	sc.set_meta("top0", 18.0)
	_call_top = -1.0   # (v9.9: _process moves it under any calls)
	content.add_child(sc)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.mouse_filter = Control.MOUSE_FILTER_PASS
	v.add_theme_constant_override("separation", 10)
	sc.add_child(v)
	if _keep_scroll > 0: _restore_scroll(sc, _keep_scroll)
	_keep_scroll = -1
	return v

var _keep_scroll := -1
func _restore_scroll(sc: ScrollContainer, y: int) -> void:   # (after the new page has its size)
	for i in 3:
		await get_tree().process_frame
		if not is_instance_valid(sc): return
		sc.scroll_vertical = y

## v11.3 (owner): a board list scrolls by dragging it with a finger (or the mouse). A drag never counts as a tap.
var board_sc: ScrollContainer = null
var _bd_from := Vector2.INF   # where the finger went down on the list (INF = not on it)
var _bd_y0 := 0
var board_dragged := false
func _input(e: InputEvent) -> void:
	if not visible or board_sc == null or not is_instance_valid(board_sc) or not board_sc.is_visible_in_tree(): return
	if e is InputEventScreenTouch:
		var st := e as InputEventScreenTouch
		if st.index != 0: return
		if st.pressed:
			board_dragged = false
			_bd_from = st.position if board_sc.get_global_rect().has_point(st.position) else Vector2.INF
			_bd_y0 = board_sc.scroll_vertical
		else: _bd_from = Vector2.INF
	elif e is InputEventScreenDrag and _bd_from != Vector2.INF and (e as InputEventScreenDrag).index == 0:
		var dy: float = (e as InputEventScreenDrag).position.y - _bd_from.y
		if absf(dy) > Data.BOARD_DRAG_START: board_dragged = true
		if board_dragged: board_sc.scroll_vertical = int(_bd_y0 - dy)

## (tests) move a board list most of a screen at a time.
func scroll_board(sc: ScrollContainer, d: int) -> void:
	var step: float = maxf(160.0, sc.size.y * 0.7)
	var to: float = clampf(sc.scroll_vertical + d * step, 0.0, maxf(0.0, sc.get_v_scroll_bar().max_value - sc.size.y))
	create_tween().tween_property(sc, "scroll_vertical", int(to), 0.25)

## v13.268 (owner: "a nice clean interface that shows the picture and the information, the price, equip, buy and equip,
## and unequip"): one part as a card: its square picture (taken from the model: PartIcons), name, a line of info,
## the price, and one button: EQUIPPED / UNEQUIP, EQUIP, or BUY & EQUIP.
var part_icons: PartIcons
func _icons() -> PartIcons:
	if part_icons == null or not is_instance_valid(part_icons):
		part_icons = PartIcons.new()
		part_icons.name = "PartIcons"
		add_child(part_icons)
	return part_icons

func _part_card(kind: String, id: String, part: String, back: String) -> Control:
	var D: Dictionary = (Data.MECHS if kind == "mech" else Data.SHIPS)[id]
	var card := PanelContainer.new()
	card.name = "Card_%s_%s_%s" % [kind, id, part]
	card.custom_minimum_size = Vector2(156, 0)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.02, 0.06, 0.12, 0.92)
	sb.set_corner_radius_all(10)
	sb.set_border_width_all(2)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 3)
	card.add_child(col)
	var pic := TextureRect.new()
	pic.custom_minimum_size = Vector2(140, 140)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	col.add_child(pic)
	var model := str(D.get("model", ""))
	var pk := ShipFactory.pack_of(model)
	if ShipFactory.has_real_model(model) and (pk == "" or Packs.is_ready(pk)):
		if kind == "mech": _icons().get_icon("mech_%s_%s" % [id, part], PartIcons.mech_part.bind(id, part), pic)
		else: _icons().get_icon("ship_%s_%s" % [id, part], PartIcons.ship_part.bind(id, part), pic)
	elif pk != "": Packs.request(pk)
	var nm := _label(15, Color(1, 1, 1))
	nm.text = "%s %s" % [str(D.get("short", D["name"])), part.to_upper()]
	nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(nm)
	var info := _label(12, CYAN)
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.text = (str(D.get("class", "")) if kind == "ship" else "style only (same stats)")
	col.add_child(info)
	var owned: bool = GS.owns_mech_part(id, part) if kind == "mech" else GS.owns_ship_part(id, part)
	var fitted: String = str(GS.mech_parts.get(part, GS.mech_parts.get("core", ""))) if kind == "mech" else (str(GS.ship_parts.get(part, "")) if str(GS.ship_parts.get(part, "")) != "" else GS.ship_id)
	var base_id: String = str(GS.mech_parts.get("core", "")) if kind == "mech" else GS.ship_id
	var on := fitted == id
	var pr := GS.part_price(kind, id)
	var price := _label(13, GOLD)
	var in_hold: bool = GS.hold_has("%s:%s:%s" % [kind, id, part])
	price.text = ("IN HOLD" if in_hold else "OWNED") if owned else "%d cr" % pr
	col.add_child(price)
	var b := Button.new()
	b.name = "Btn"
	b.custom_minimum_size = Vector2(0, 44)
	if on:
		var fixed: bool = id == base_id or part == "core" or part == "body"
		b.text = "EQUIPPED" if fixed else "UNEQUIP"
		b.disabled = fixed
		if not fixed: b.pressed.connect(func(): status.text = GS.unequip_part(kind, part); show_screen(back))
	elif owned:
		b.text = "EQUIP"
		b.pressed.connect(func(): status.text = GS.fit_mech_part(part, id) if kind == "mech" else GS.fit_ship_part(part, id); show_screen(back))
	else:
		b.text = "BUY & EQUIP"
		b.disabled = GS.credits < pr
		b.pressed.connect(func(): status.text = GS.buy_part(kind, id, part); show_screen(back))
	col.add_child(b)
	sb.border_color = Color(GOLD, 0.9) if on else (Color(CYAN, 0.6) if owned else Color(0.3, 0.35, 0.45, 0.8))
	card.add_theme_stylebox_override("panel", sb)
	return card

## v13.268 (owner: "light trade: planets sell cheap, stations pay more the farther away; contraband only at shady
## places; keep it simple"): BUY goods here (a lot at a time), SELL what's in your hold at this base's price.
## v13.296 (owner: "when I get to any station, a SELL ALL inventory option"): one big button that sells everything
## in the hold this base buys (on HOME, MY SHIP and the market).
func _sell_all_button(v: Control, back: String) -> void:
	var here := GS.system_id
	var bk := str(base.get("kind", "station"))
	var worth: int = GS.sell_all_worth(str(base["name"]), bk, here)
	if worth <= 0: return
	var b := Button.new()
	b.name = "SellAll"
	b.text = "SELL ALL CARGO  +%s cr" % _thousands(worth)
	b.clip_text = true
	b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	b.custom_minimum_size = Vector2(0, 58)
	b.add_theme_font_size_override("font_size", 20)
	b.add_theme_color_override("font_color", GOLD)
	b.pressed.connect(func(): status.text = GS.sell_all(str(base["name"]), bk, here); Sfx.play("pickup", -6.0); show_screen(back))
	v.add_child(b)

func _market_page() -> void:
	var v := _page_box()
	var here := GS.system_id
	var bk := str(base.get("kind", "station"))
	var sh: bool = GS.shady(here)
	var head := _label(16, CYAN)
	head.name = "MarketHead"
	head.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	head.text = "%s  ·  hold %s\n%s" % ["SMUGGLERS' MARKET" if sh else ("PLANET MARKET: goods are cheap here" if bk == "planet" else "STATION MARKET"), GS.hold_text(),
		"Buy low at planets, sell at stations: the farther (more jumps) from where you bought, the more they pay." + (" Contraband changes hands here, no questions." if sh else "")]
	v.add_child(head)
	_trade_panel(v, bk, here)   # v13.309
	_sell_all_button(v, "market")   # v13.296
	var bl := _label(17, GOLD)
	bl.text = "BUY: tap one, slide how many"
	bl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(bl)
	var ids: Array = Data.TRADE_ORDER.duplicate()
	if sh: ids.append_array(Data.CONTRABAND.keys())
	for id in ids:
		var b := Button.new()
		b.name = "Buy_" + str(id)
		var each: int = GS.goods_buy_price(str(id), bk)
		b.text = "%s%s\n%d cr each" % [str(GS.goods_def(str(id))["name"]).to_upper(), "  (CONTRABAND)" if GS.is_contraband(str(id)) else "", each]
		b.custom_minimum_size = Vector2(0, 62)
		b.clip_text = true
		b.disabled = GS.credits < each
		if market_pick == "b:" + str(id): b.add_theme_color_override("font_color", GOLD)
		b.pressed.connect(func(): market_pick = "b:" + str(id); market_qty = -1; show_screen("market"))
		v.add_child(b)
	var sl := _label(17, GOLD)
	sl.text = "SELL FROM YOUR HOLD"
	v.add_child(sl)
	var any := false
	for ci in GS.cargo.size():
		var c: Dictionary = GS.cargo[ci]
		if c.get("kind", "") != "goods": continue
		any = true
		var each2: int = GS.goods_sell_price(str(c["id"]), str(c.get("from", here)), bk, here)
		var sb := Button.new()
		sb.name = "SellGoods_%d" % ci
		var hops: int = GS.jumps(str(c.get("from", here)), here)
		sb.text = ("SELL %s x%d  +%d cr\n%d each · %d jump%s from %s" % [str(c.get("name", "")).to_upper(), int(c["n"]), each2 * int(c["n"]), each2, hops, "" if hops == 1 else "s", Data.SYSTEMS.get(str(c.get("from", here)), {}).get("name", "?")]) if each2 > 0 else "%s x%d\nnobody here buys it" % [str(c.get("name", "")).to_upper(), int(c["n"])]
		sb.custom_minimum_size = Vector2(0, 62)
		sb.clip_text = true
		sb.disabled = each2 <= 0
		sb.add_theme_color_override("font_color", GOLD)
		if market_pick == "s:%d" % ci: sb.add_theme_color_override("font_color", Color(0.55, 1.0, 0.65))
		sb.pressed.connect(func(): market_pick = "s:%d" % ci; market_qty = -1; show_screen("market"))
		v.add_child(sb)
	rows_for_parts(v)   # v13.317: spare parts and salvaged guns (were in MY QUARTERS)
	for ci in GS.cargo.size(): if GS.cargo[ci].get("kind", "") in ["part", "weapon"]: any = true
	var worth: int = GS.ore_worth(str(base["name"]))
	if worth > 0:
		any = true
		var ob := Button.new()
		ob.name = "SellOreMarket"
		ob.text = "SELL VALUABLES  +%d cr\ngold, silver, diamond, orbs" % worth
		ob.custom_minimum_size = Vector2(0, 62)
		ob.clip_text = true
		ob.add_theme_color_override("font_color", GOLD)
		ob.pressed.connect(func(): status.text = GS.sell_ore(str(base["name"])); Sfx.play("pickup", -6.0); show_screen("market"))
		v.add_child(ob)
	if not any:
		var e := _label(15, CYAN)
		e.text = "Nothing to sell. Valuables (gold, silver, diamond, orbs) are mined or looted, not bought."
		e.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(e)

## v13.309 (owner: "when I buy supplies it should be like Freelancer: you buy, then you move the little meter to show
## how much you want"): the goods row you tapped opens this panel at the top of the market: its name and price, a
## slider (with -, + and MAX) for how many, the total, and one BUY / SELL button. "b:<id>" buys, "s:<hold index>" sells.
var market_pick := ""
var market_qty := -1
func _trade_panel(v: Container, bk: String, here: String) -> void:
	if market_pick == "": return
	var selling := market_pick.begins_with("s:")
	var id := ""
	var each := 0
	var most := 0
	var ci := -1
	var title := ""
	var note := ""
	if selling:
		ci = int(market_pick.substr(2))
		if ci < 0 or ci >= GS.cargo.size() or GS.cargo[ci].get("kind", "") != "goods":
			market_pick = ""
			return
		var c: Dictionary = GS.cargo[ci]
		id = str(c["id"])
		each = GS.goods_sell_price(id, str(c.get("from", here)), bk, here)
		most = mini(int(c["n"]), Data.TRADE_MAX_QTY)
		title = "SELL  %s" % str(c.get("name", id)).to_upper()
		note = "You have %d · %d cr each" % [int(c["n"]), each]
		if each <= 0: most = 0
	else:
		id = market_pick.substr(2)
		if GS.goods_def(id).is_empty():
			market_pick = ""
			return
		each = GS.goods_buy_price(id, bk)
		var room: int = GS.goods_room(id, here)
		most = mini(room, GS.credits / maxi(1, each))
		title = "BUY  %s" % str(GS.goods_def(id)["name"]).to_upper()
		note = "%d cr each · hold %s · you can afford %d" % [each, GS.hold_text(), GS.credits / maxi(1, each)]
	var start := (mini(Data.TRADE_BUY_LOT, most) if not selling else most) if market_qty < 0 else clampi(market_qty, 0, most)
	if most > 0: start = maxi(1, start)
	market_qty = start
	var card := PanelContainer.new()
	card.name = "TradePanel"
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.08, 0.15, 0.95)
	sb.border_color = Color(0.55, 1.0, 0.65) if selling else GOLD
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(12)
	card.add_theme_stylebox_override("panel", sb)
	v.add_child(card)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	card.add_child(col)
	var top := HBoxContainer.new()
	col.add_child(top)
	var tl := _label(20, GOLD if not selling else Color(0.55, 1.0, 0.65))
	tl.text = title
	tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	top.add_child(tl)
	var x := Button.new()
	x.name = "TradeClose"
	x.text = "X"
	x.custom_minimum_size = Vector2(48, 44)
	x.pressed.connect(func(): market_pick = ""; show_screen("market"))
	top.add_child(x)
	var nl := _label(15, CYAN)
	nl.text = note
	nl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(nl)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	col.add_child(row)
	var minus := Button.new()
	minus.text = "-"
	minus.custom_minimum_size = Vector2(48, 52)
	row.add_child(minus)
	var sl := HSlider.new()
	sl.name = "TradeSlider"
	sl.min_value = mini(1, most)
	sl.max_value = maxi(1, most)
	sl.step = 1
	sl.value = start
	sl.editable = most > 0
	sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sl.custom_minimum_size = Vector2(60, 52)
	var track := StyleBoxFlat.new()
	track.bg_color = Color(1, 1, 1, 0.15)
	track.set_corner_radius_all(6)
	track.content_margin_top = 6
	track.content_margin_bottom = 6
	sl.add_theme_stylebox_override("slider", track)
	var fill := StyleBoxFlat.new()
	fill.bg_color = GOLD if not selling else Color(0.55, 1.0, 0.65)
	fill.set_corner_radius_all(6)
	fill.content_margin_top = 6
	fill.content_margin_bottom = 6
	sl.add_theme_stylebox_override("grabber_area", fill)
	sl.add_theme_stylebox_override("grabber_area_highlight", fill)
	var knob := _knob(GOLD if not selling else Color(0.55, 1.0, 0.65))
	sl.add_theme_icon_override("grabber", knob)
	sl.add_theme_icon_override("grabber_highlight", knob)
	row.add_child(sl)
	var plus := Button.new()
	plus.text = "+"
	plus.custom_minimum_size = Vector2(48, 52)
	row.add_child(plus)
	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 6)
	col.add_child(row2)
	var mx := Button.new()
	mx.name = "TradeMax"
	mx.text = "MAX"
	mx.custom_minimum_size = Vector2(72, 66)
	row2.add_child(mx)
	var go := Button.new()
	go.name = "TradeGo"
	go.custom_minimum_size = Vector2(0, 66)
	go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	go.clip_text = true
	go.add_theme_font_size_override("font_size", Data.ts(18))
	go.add_theme_color_override("font_color", GOLD if not selling else Color(0.55, 1.0, 0.65))
	row2.add_child(go)
	var show_n := func(n: float) -> void:
		var k := int(n) if most > 0 else 0
		market_qty = k
		if selling: go.text = ("SELL %d\n+%s cr" % [k, _thousands(k * each)]) if most > 0 else "NOBODY\nBUYS IT"
		else: go.text = ("BUY %d\n%s cr" % [k, _thousands(k * each)]) if most > 0 else ("HOLD FULL" if GS.goods_room(id, here) <= 0 else "NOT ENOUGH\nCREDITS")
		go.disabled = k <= 0
	show_n.call(start)
	sl.value_changed.connect(show_n)
	minus.pressed.connect(func(): sl.value = sl.value - 1)
	plus.pressed.connect(func(): sl.value = sl.value + 1)
	mx.pressed.connect(func(): sl.value = sl.max_value)
	go.pressed.connect(func():
		if market_qty <= 0: return
		if selling: status.text = GS.sell_goods(ci, bk, here, market_qty)
		else: status.text = GS.buy_goods(id, bk, here, market_qty)
		Sfx.play("pickup", -6.0)
		market_pick = ""
		show_screen("market"))

## A round slider knob big enough for a thumb.
func _knob(col: Color) -> ImageTexture:
	var r := Data.TRADE_KNOB
	var img := Image.create(r, r, false, Image.FORMAT_RGBA8)
	var c := (r - 1) * 0.5
	for y in r:
		for x in r:
			var d := Vector2(x - c, y - c).length()
			if d <= c - 3.0: img.set_pixel(x, y, Color.WHITE)
			elif d <= c: img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)

## v13.269: a weapon's picture: its painted icon at once, then the photo of its 3D model from the side once it's
## taken (all cards framed the same: mech parts from the front, ship parts from the top, weapons from the side).
func _weapon_pic(id: String, pic: TextureRect) -> void:
	var ip: String = Data.weapon_icon(id, _eq_mech())
	if ip != "" and ResourceLoader.exists(ip): pic.texture = load(ip)
	if not Data.WEAPON_SIDE_PICS: return
	var d: Dictionary = Data.WEAPONS.get(id, Data.MOUNT_PODS.get(id, {}))
	var model := str(d.get("model", ""))
	if model == "" or not ShipFactory.has_real_model(model): return
	if not Packs.is_ready("wing_guns"):
		Packs.request("wing_guns")
		return
	_icons().get_icon("wpn_" + id, PartIcons.weapon.bind(id), pic)

func _part_cards(v: Container, kind: String, parts: Array, ids: Array, back: String) -> void:
	for part in parts:
		var pl := _label(17, GOLD)
		pl.text = str(Data.MECH_PART_NAMES.get(part, part)).to_upper() if kind == "mech" else str(part).to_upper()
		v.add_child(pl)
		var row := HFlowContainer.new()
		row.name = "Cards_" + str(part)
		row.add_theme_constant_override("h_separation", 8)
		row.add_theme_constant_override("v_separation", 8)
		for id in ids: row.add_child(_part_card(kind, str(id), str(part), back))
		v.add_child(row)

func _page_box() -> VBoxContainer:
	# v11.4 (owner: "nothing outside, scroll"): every page in a tablet scrolls by hand when it is longer than the tablet
	var sc := ScrollContainer.new()
	sc.name = "PageScroll"
	sc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sc.offset_left = 20
	sc.offset_top = 14
	sc.offset_right = -14
	sc.offset_bottom = -14
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content.add_child(sc)
	board_sc = sc
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.mouse_filter = Control.MOUSE_FILTER_PASS
	v.add_theme_constant_override("separation", 10)
	sc.add_child(v)
	if _panel_page(screen): _panel_head(v, header.text)   # v8.5: every page in the one panel has its title and fold button
	return v

## v1.5l: the people of this station. v11.60 (owner: "take that big box out ... just a character call: a character image,
## TALK, and that quick message"): one small call card: the station's coordinator (the one with work for you), their
## face, name, quick line and TALK. (Everyone else is in CONTACTS.)
func _people_rows(v: VBoxContainer) -> void:
	var folk: Array = Factions.people_at(base, Data.SYSTEMS[GS.system_id])
	if folk.is_empty(): return
	var who: Dictionary = folk[0]
	for f in folk:
		if f["role"] == "coordinator": who = f
	var p: Dictionary = who["pilot"]
	var card := PanelContainer.new()
	card.name = "Greeter"
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.02, 0.08, 0.15, 0.7)
	sb.border_color = Color(0.35, 0.85, 1.0, 0.7)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 6
	sb.content_margin_right = 6
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	card.add_theme_stylebox_override("panel", sb)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	card.add_child(row)
	var pic := TextureRect.new()
	pic.name = "Person_" + str(p["id"])
	pic.custom_minimum_size = Vector2(52, 52)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	if ResourceLoader.exists(str(p["portrait_clean"])): pic.texture = load(str(p["portrait_clean"]))
	row.add_child(pic)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 2)
	row.add_child(col)
	var line := _greeting(who)
	var nm := _label(14, GOLD)
	nm.text = str(p["name"])
	nm.clip_text = true
	col.add_child(nm)
	var msg := _label(12, Color(1, 1, 1))
	msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	msg.text = line
	col.add_child(msg)
	var tb := Button.new()
	tb.name = "Talk_" + str(p["id"])
	tb.text = "TALK"
	tb.custom_minimum_size = Vector2(0, 32)
	tb.pressed.connect(func(): call_person(p, "at this station", line))   # v11.4: your side's people come up on the right
	col.add_child(tb)
	v.add_child(card)

func _hub_page() -> void:
	# v3.1 (owner's concept art): HOME = the station card on the left, your pilot and ship on the right, the station
	# picture open in the middle, and picture tiles for the main services along the bottom.
	_hub_panel()
	return
	var lc := _home_card(Rect2(0, 0, 360, 0), "StationCard")
	var v := lc.get_child(0).get_child(0) as VBoxContainer
	v.add_child(_caption("STATION  ·  " + str(Factions.owner_of(base, Data.SYSTEMS[GS.system_id])).to_upper()))
	var l := _label(15, Color(1, 1, 1))
	l.name = "Lore"
	l.text = base.get("desc", "")
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(l)
	_people_rows(v)
	_standing_rows(v)
	var rc := _home_card(Rect2(0, 0, 380, 0), "ShipCard")
	rc.anchor_left = 1.0
	rc.anchor_right = 1.0
	rc.offset_left = -380
	rc.offset_right = 0

	var rv := rc.get_child(0).get_child(0) as VBoxContainer
	rv.add_child(_caption("PILOT"))
	var pn := _label(18, Color.WHITE)
	pn.name = "PilotName"
	pn.text = (GS.pilot_name if GS.pilot_name != "" else "Freelancer").to_upper()
	rv.add_child(pn)
	var cr := _label(16, GOLD)
	cr.text = "%s cr" % _thousands(GS.credits)
	rv.add_child(cr)
	var sh := GS.ship()
	rv.add_child(_caption("CURRENT SHIP"))
	var sn := _label(16, Color.WHITE)
	sn.name = "ShipName"
	sn.text = "%s  ·  %s" % [sh["name"], sh["class"]]
	sn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rv.add_child(sn)
	var best := {"speed": 1.0, "hull": 1.0, "shield": 1.0, "guns": 1.0}
	for k in Data.SHIPS:
		for st in best: best[st] = maxf(best[st], float(Data.SHIPS[k][st]))
	for bar in [["SPEED", float(sh["speed"]) / best["speed"]], ["FIREPOWER", float(sh["guns"]) / best["guns"]],
			["SHIELD", GS.max_shield() / best["shield"]], ["HULL", float(GS.hull) / best["hull"]]]:
		rv.add_child(_stat_bar(bar[0], bar[1]))
	var info := _label(13, CYAN)
	info.name = "Loadout"
	info.text = "%s ×%d  ·  Missiles %d/%d  ·  Heavy %d/%d  ·  Mines %d/%d" % [GS.weapon()["name"], sh["guns"], GS.missiles, GS.max_missiles(), GS.heavy_missiles, GS.max_heavy(), GS.mines, GS.max_mines()]
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rv.add_child(info)
	# v8.2 (owner: less is more): no row of picture tiles; the top bar's five categories open every page

## v8.5 (owner, hub spec): HOME is the one panel on the right: the station (who runs it, who is here, your
## standing), then you and your ship. It scrolls; the fold button tucks it away.
func _hub_panel() -> void:
	var g := StyleBoxFlat.new()
	g.bg_color = Data.HUB_GLASS   # v11.11 (owner): darker blue see-through glass (light blue was hard to read)
	g.border_color = Color(0.6, 0.9, 1.0, 0.85)
	g.set_border_width_all(2)
	tech_cut(g, 16)
	content.add_theme_stylebox_override("panel", g)
	var outer := VBoxContainer.new()
	outer.name = "HubPanel"
	outer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	outer.offset_left = 16
	outer.offset_top = 12
	outer.offset_right = -14
	outer.offset_bottom = -12
	content.add_child(outer)
	_panel_head(outer, "STATION")
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	outer.add_child(sc)
	var v := VBoxContainer.new()
	v.name = "StationCard"
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 6)
	sc.add_child(v)
	_fix_button(v)   # v11.25 (owner): repair and restock right from the station page
	if str(base.get("role", "")) == "ally": _rep_buttons(v)   # v11.55 (owner): an ally station mends your standing, for credits
	v.add_child(_caption(str(Factions.owner_of(base, Data.SYSTEMS[GS.system_id])).to_upper() + "  ·  " + str(base["name"]).to_upper()))
	var l := _label(15, Color(1, 1, 1))
	l.name = "Lore"
	l.text = base.get("desc", "")
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(l)
	_people_rows(v)
	_standing_rows(v)
	var rv := VBoxContainer.new()
	rv.name = "ShipCard"
	rv.add_theme_constant_override("separation", 4)
	v.add_child(rv)
	rv.add_child(_caption("PILOT"))
	var pn := _label(18, Color.WHITE)
	pn.name = "PilotName"
	pn.text = (GS.pilot_name if GS.pilot_name != "" else "Freelancer").to_upper()
	rv.add_child(pn)
	var sh := GS.ship()
	rv.add_child(_caption("CURRENT SHIP"))
	var sn := _label(16, Color.WHITE)
	sn.name = "ShipName"
	sn.text = "%s  ·  %s" % [sh["name"], sh["class"]]
	sn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rv.add_child(sn)
	var best := {"speed": 1.0, "hull": 1.0, "shield": 1.0, "guns": 1.0}
	for k in Data.SHIPS:
		for st in best: best[st] = maxf(best[st], float(Data.SHIPS[k][st]))
	for bar in [["SPEED", float(sh["speed"]) / best["speed"]], ["FIREPOWER", float(sh["guns"]) / best["guns"]],
			["SHIELD", GS.max_shield() / best["shield"]], ["HULL", float(GS.hull) / best["hull"]]]:
		rv.add_child(_stat_bar(bar[0], bar[1]))
	var info := _label(13, CYAN)
	info.name = "Loadout"
	info.text = "%s ×%d  ·  Missiles %d/%d  ·  Heavy %d/%d  ·  Mines %d/%d" % [GS.weapon()["name"], sh["guns"], GS.missiles, GS.max_missiles(), GS.heavy_missiles, GS.max_heavy(), GS.mines, GS.max_mines()]
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rv.add_child(info)
	var at := Button.new()   # v11.17 (owner): try the lockdown fight here
	at.name = "AlarmTest"
	at.text = "TEST ALARM (LOCKDOWN)"
	at.custom_minimum_size = Vector2(0, 44)
	at.add_theme_color_override("font_color", Color(1, 0.45, 0.4))
	at.pressed.connect(test_alarm)
	rv.add_child(at)

## v3.1: a dark glass card on the HOME page holding a VBox (child 0).
func _home_card(r: Rect2, nm: String) -> PanelContainer:
	var pc := PanelContainer.new()
	pc.name = nm
	pc.position = r.position
	pc.custom_minimum_size = Vector2(r.size.x, 0)
	pc.offset_right = r.size.x
	pc.add_theme_stylebox_override("panel", _glass())
	var sc := ScrollContainer.new()   # (more lore or people than fit: the card scrolls instead of growing)
	sc.name = "Scroll"
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	pc.add_child(sc)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 4)
	sc.add_child(v)
	content.add_child(pc)
	return pc

func _caption(t: String) -> Label:
	var c := _label(14, CYAN)
	c.text = t
	c.add_theme_constant_override("outline_size", 0)
	return c

func _thousands(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + out

## v3.1: a labelled stat bar (0..1) like the concept art's CURRENT SHIP panel.
func _stat_bar(nm: String, k: float) -> Control:
	var h := HBoxContainer.new()
	h.name = "Stat_" + nm
	var lb := _label(12, Color(0.85, 0.92, 1.0))
	lb.text = nm
	lb.custom_minimum_size = Vector2(130, 0)
	lb.add_theme_constant_override("outline_size", 0)
	h.add_child(lb)
	var bar := Control.new()
	bar.custom_minimum_size = Vector2(0, 18)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var kk := clampf(k, 0.04, 1.0)
	bar.draw.connect(func():
		var y := bar.size.y * 0.5 - 4.0
		bar.draw_rect(Rect2(0, y, bar.size.x, 8), Color(1, 1, 1, 0.1))
		bar.draw_rect(Rect2(0, y, bar.size.x * kk, 8), CYAN)
		bar.draw_rect(Rect2(0, y - 2, bar.size.x * kk, 12), Color(CYAN, 0.18)))
	h.add_child(bar)
	return h

## v3.1: a picture tile for HOME: a slice of the station picture behind, the service's own picture on it, the name
## on a dark strip at the foot with an arrow. Tap = open that page.
func _tile(id: String, title: String, sub: String, pic_path: String, idx: int) -> Button:
	var b := Button.new()
	b.name = "Tile_" + id
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size = Vector2(120, TILE_H)
	for st in ["normal", "hover", "pressed", "focus"]: b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	var pic: Texture2D = load(pic_path) if pic_path != "" and ResourceLoader.exists(pic_path) else null
	var hot := [false]
	b.mouse_entered.connect(func(): hot[0] = true; b.queue_redraw())
	b.mouse_exited.connect(func(): hot[0] = false; b.queue_redraw())
	b.draw.connect(func():
		var R := Rect2(Vector2.ZERO, b.size)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.02, 0.05, 0.1, 0.92)
		sb.set_corner_radius_all(8)
		b.draw_style_box(sb, R)
		var art := R.grow(-3)
		art.size.y -= 50.0
		if bg_tex != null:   # a different slice of the station picture for each tile
			var tw := bg_tex.get_width()
			var th := bg_tex.get_height()
			var rw := minf(tw * 0.3, th * art.size.x / art.size.y)
			var rh := rw * art.size.y / art.size.x
			var src := Rect2((tw - rw) * (0.08 + 0.84 * idx / 5.0), th * 0.35, rw, rh)
			b.draw_texture_rect_region(bg_tex, art, src, Color(0.42, 0.5, 0.6))
		if pic != null:
			var ps := pic.get_size()
			if pic_path.ends_with(".jpg") or id == "board":   # a picture: fill the tile
				var k := maxf(art.size.x / ps.x, art.size.y / ps.y)
				var src2 := Rect2((ps - art.size / k) * 0.5, art.size / k)
				b.draw_texture_rect_region(pic, art, src2, Color(1, 1, 1, 0.95))
			else:   # an icon or portrait: stand it in the middle
				var k2 := minf(art.size.x * 0.8 / ps.x, art.size.y * 0.92 / ps.y)
				var sz := ps * k2
				b.draw_texture_rect(pic, Rect2(art.position + (art.size - sz) * Vector2(0.5, 0.55), sz), false)
		var band := Rect2(R.position + Vector2(0, R.size.y - 52), Vector2(R.size.x, 52))
		b.draw_rect(band, Color(0.02, 0.05, 0.1, 0.95))
		b.draw_line(band.position, band.position + Vector2(band.size.x, 0), Color(CYAN, 0.7), 2.0)
		b.draw_string(font, band.position + Vector2(10, 22), title, HORIZONTAL_ALIGNMENT_LEFT, band.size.x - 34, Data.ts(14), Color.WHITE)
		b.draw_string(font, band.position + Vector2(10, 44), sub, HORIZONTAL_ALIGNMENT_LEFT, band.size.x - 34, Data.TEXT_FLOOR, Color(0.7, 0.8, 0.9))
		b.draw_string(font, band.position + Vector2(band.size.x - 24, 36), ">", HORIZONTAL_ALIGNMENT_LEFT, -1, Data.ts(20), CYAN)
		var edge := StyleBoxFlat.new()
		edge.draw_center = false
		edge.border_color = CYAN if hot[0] else Color(CYAN, 0.45)
		edge.set_border_width_all(2)
		edge.set_corner_radius_all(8)
		b.draw_style_box(edge, R))
	b.pressed.connect(func():
		if id == "galaxy": galaxy_requested.emit()
		else: _menu(id))
	return b

const HANG_TOP := 112.0   # v5.2: the panels start under the name and LAUNCH (the bay picture runs under them)
const HANG_BOT := 58.0    # ... and stop above the status line
const MOD_H := 86.0       # the ability module tiles
func _equipment_page() -> void:
	# v1.9y (owner's hangar layout + bay art): the docking bay fills the screen (the faction's hangar art, a looping clip
	# when there is one), YOUR ship on the pad seen from above with a square on every slot, the menu floating on the
	# left (HANGAR / WEAPON / EQUIPMENT / REPAIR & AMMO), the panel for that section floating on the right.
	bay_yaw = 0.0   # v2.6: each time the page is built it faces you first, then starts turning
	bay_tilt = 0.0
	bay_view_zoom = 1.0
	bay_view_pan = Vector2.ZERO
	bay_hold = Data.BAY_SPIN_WAIT
	if not GS.level_def()["uv"].has(eq_sel) and eq_sel < 100: eq_sel = -1
	if eq_sel >= 100 and eq_sel - 100 >= GS.module_slots(): eq_sel = -1
	if not (eq_tab in ["hangar", "weapon", "module", "ammo"]): eq_tab = "hangar"
	var root := Control.new()
	root.name = "Hangar"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.clip_contents = true
	content.add_child(root)
	var in_room := room_view.visible   # v3.9: on WEAPON / REPAIR & AMMO the room shows instead of the bay
	root.draw.connect(func():
		if not in_room: root.draw_rect(Rect2(Vector2.ZERO, root.size), Color(0.05, 0.06, 0.08)))
	var art := _bay_art()
	art.self_modulate.a = 0.0 if in_room else 1.0
	root.add_child(art)
	_bay_art_node = art
	# the bay (middle): the ship and its slot squares
	var bay := Control.new()
	bay.name = "HangarBay"
	bay.anchor_right = 0.6
	bay.anchor_bottom = 1.0
	bay.offset_left = 206
	bay.offset_right = -8
	bay.offset_top = HANG_TOP
	bay.offset_bottom = -HANG_BOT - MOD_H - 6.0
	root.add_child(bay)
	root.resized.connect(func(): _place_bay_art(art, bay))
	bay.resized.connect(func(): _place_bay_art(art, bay))
	get_tree().process_frame.connect(func(): _place_bay_art(art, bay), CONNECT_ONE_SHOT)
	_bay_node = bay
	var fold := panels_hidden   # v4.6 (owner): HIDE PANELS in the hangar too: the ship / mech with the whole bay
	if fold:   # v5.2: photo mode: the whole bay, no squares, no buttons
		bay.anchor_right = 1.0
		bay.offset_left = 8
		bay.offset_bottom = -HANG_BOT
	# v11.59 (owner): the ship / mech stands only in the HANGAR (and the shipyard); in the weapons room, supplies and the
	# others the room's people and counters show, and the slots are picked from the side panel instead
	var model_here := not in_room
	if model_here: _hangar_bay(bay)
	bay.visible = model_here
	for d in [-1, 1]:   # v4.6 (owner): turn it with buttons as well as by dragging
		var rb := Button.new()
		rb.name = "TurnLeft" if d < 0 else "TurnRight"
		rb.text = "⟲" if d < 0 else "⟳"
		rb.custom_minimum_size = Vector2(54, 54)
		rb.add_theme_font_size_override("font_size", 28)
		rb.anchor_top = 1.0
		rb.anchor_bottom = 1.0
		rb.anchor_left = 0.0 if d < 0 else 1.0
		rb.anchor_right = rb.anchor_left
		rb.offset_left = 120.0 if d < 0 else -174.0
		rb.offset_right = rb.offset_left + 54.0
		rb.offset_top = -60.0
		rb.offset_bottom = -6.0
		rb.visible = not fold and model_here
		var dd: int = d
		rb.pressed.connect(func():
			bay_yaw = fposmod(bay_yaw + dd * PI / 4.0, TAU)
			bay_hold = Data.BAY_SPIN_WAIT)
		bay.add_child(rb)
	var mods := Control.new()   # the module slots along the bottom of the bay
	mods.anchor_right = 0.6
	mods.anchor_top = 1.0
	mods.anchor_bottom = 1.0
	mods.offset_left = 206
	mods.offset_right = -8
	mods.offset_top = -HANG_BOT - MOD_H
	mods.offset_bottom = -HANG_BOT
	root.add_child(mods)
	mods.visible = not fold and model_here
	_module_strip(mods)
	# left: the menu
	var lp := PanelContainer.new()
	lp.name = "HangarMenu"
	lp.add_theme_stylebox_override("panel", _glass())
	lp.anchor_bottom = 1.0
	lp.offset_left = 4
	lp.offset_top = HANG_TOP
	lp.offset_right = 198
	lp.clip_contents = true
	lp.offset_bottom = -HANG_BOT
	lp.visible = not fold
	root.add_child(lp)
	var menu := VBoxContainer.new()
	menu.add_theme_constant_override("separation", 6)
	lp.add_child(menu)
	var back := Button.new()
	back.name = "HangarBack"
	back.text = "◀ STATION"
	back.clip_text = true
	back.add_theme_font_size_override("font_size", Data.ts(15))
	back.custom_minimum_size = Vector2(0, 42)
	back.pressed.connect(func(): show_screen("hub"))
	menu.add_child(back)
	for tb in [["hangar", "HANGAR"], ["weapon", "WEAPONS"], ["module", "EQUIPMENT"]]:   # v13.97 (owner: "no need for ammo" here): REPAIR / RESTOCK live in the SUPPLIES room
		var b := Button.new()
		b.name = "Tab_" + tb[0]
		b.text = tb[1]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(0, 52)
		b.clip_text = true
		b.add_theme_font_size_override("font_size", Data.ts(16))
		if eq_tab == tb[0]:
			b.add_theme_color_override("font_color", GOLD)
			b.add_theme_stylebox_override("normal", _glass(true))
		var tid: String = tb[0]
		b.pressed.connect(func():
			eq_tab = tid
			eq_card = ""
			if tid == "hangar": bay_zoom_on = false
			show_screen("equipment"))
		menu.add_child(b)
	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	menu.add_child(sp)
	if ResourceLoader.exists("res://assets/portraits/evee_normal.png"):   # v5.2 (owner): call Aurora from the hangar
		var ec := Button.new()
		ec.name = "AuroraCall"
		ec.icon = load("res://assets/portraits/evee_normal.png")
		ec.expand_icon = true
		ec.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
		ec.text = "AURORA\nTALK"
		ec.clip_text = true
		ec.custom_minimum_size = Vector2(0, 74)
		ec.add_theme_font_size_override("font_size", Data.ts(13))
		ec.pressed.connect(func(): asst_tap())
		menu.add_child(ec)
	if eq_tab == "hangar":   # v11.59 (owner): SHIP VIEWER: the ship / mech on a magenta or green screen, any angle, zoom
		var sv := Button.new()
		sv.name = "ShipViewer"
		sv.text = "SHIP VIEWER" if not _eq_mech() else "MECH VIEWER"
		sv.clip_text = true
		sv.add_theme_font_size_override("font_size", Data.ts(15))
		sv.custom_minimum_size = Vector2(0, 44)
		sv.pressed.connect(open_ship_viewer)
		menu.add_child(sv)
	var vw := Button.new()
	vw.name = "EqView"
	vw.text = "SHOW SHIP" if _eq_mech() else "SHOW MECH"
	vw.clip_text = true
	vw.add_theme_font_size_override("font_size", Data.ts(15))
	vw.custom_minimum_size = Vector2(0, 44)
	vw.pressed.connect(func():
		eq_view = "ship" if _eq_mech() else "mech"
		show_screen("equipment"))
	menu.add_child(vw)
	# right: the section's panel
	var rp := PanelContainer.new()
	rp.name = "HangarPanel"
	rp.add_theme_stylebox_override("panel", _glass())
	rp.anchor_left = 0.5 if (in_room and eq_tab == "weapon") else 0.6   # v11.61: the weapons room's panel is wider
	rp.anchor_right = 1.0
	rp.anchor_bottom = 1.0
	rp.offset_left = 2
	rp.offset_top = HANG_TOP
	rp.offset_right = -4 if not in_room else -(right_reserve() - 20.0)   # v11.61: clear of a call on the right
	rp.offset_bottom = -HANG_BOT
	rp.visible = not fold
	root.add_child(rp)
	var shop := VBoxContainer.new()
	shop.name = "Shop"
	shop.add_theme_constant_override("separation", 5)
	rp.add_child(shop)
	var dock := VBoxContainer.new()   # HANGAR: dock status, the ship's level and its status
	dock.name = "DockStatus"
	dock.visible = eq_tab == "hangar"
	dock.size_flags_vertical = Control.SIZE_EXPAND_FILL
	dock.add_theme_constant_override("separation", 5)
	shop.add_child(dock)
	_dock_status(dock)
	var sec := VBoxContainer.new()
	sec.visible = eq_tab != "hangar"
	sec.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sec.add_theme_constant_override("separation", 5)
	shop.add_child(sec)
	if room_view.visible and eq_tab == "weapon": _weapons_room(sec)   # v11.61 (owner: "an easier layout"): the weapons room
	else: _shop_panel(sec)

## The see-through navy panels the hangar floats over the bay (lit = the open menu item).
## v5.5 (owner, his blueprint cards): panels are digital screens with cut corners, not plain boxes.
static func tech_cut(sb: StyleBoxFlat, big := 14) -> StyleBoxFlat:
	sb.corner_detail = 1   # (a straight cut instead of a round corner)
	sb.corner_radius_top_left = big
	sb.corner_radius_bottom_right = big
	sb.corner_radius_top_right = maxi(3, big / 4)
	sb.corner_radius_bottom_left = maxi(3, big / 4)
	return sb

func _glass(lit := false) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.08, 0.14, 0.86) if not lit else Color(0.06, 0.2, 0.33, 0.95)
	sb.border_color = Color(0.3, 0.75, 1.0, 0.75)
	sb.set_border_width_all(2)
	tech_cut(sb, 14)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	return sb

## HANGAR panel: DOCK STATUS (the level wireframe, your frame among the three) and SHIP STATUS.
func _dock_status(v: VBoxContainer) -> void:
	var t := _label(16, CYAN)
	t.text = "DOCK STATUS  ·  DOCKED  ·  %s" % str(base.get("name", "")).to_upper()
	t.clip_text = true
	v.add_child(t)
	var row := HBoxContainer.new()
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 6)
	v.add_child(row)
	var bp := TextureRect.new()
	bp.name = "DockBlueprint"
	bp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bp.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bp.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var ap: String = GS.level_def()["mech_icon" if _eq_mech() else "icon"]
	var card := "res://assets/ui/ship_card%d.jpg" % GS.ship_level()   # v5.4 (owner): his level blueprint card for the ship
	if not _eq_mech() and ResourceLoader.exists(card): ap = card
	if ResourceLoader.exists(ap): bp.texture = load(ap)
	row.add_child(bp)
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 4)
	row.add_child(lv)
	_ship_select(lv)
	_spec_bar(v)

## v2.7 (owner): the bay behind everything, a front view: the faction's own (each its own small pack), else a spare.
func _hangar_name() -> String:
	var f := str(Factions.owner_of(base, Data.SYSTEMS[GS.system_id])).to_lower()
	if f.begins_with("liberator"): f = "liberator"
	if f.begins_with("savager"): f = "savagers"
	if f.begins_with("cybermorph"): f = "cybermorph"
	if kind == "planet" and Data.BAYS.has("p_" + f): return "p_" + f   # v2.8 (owner): on a planet, the planet hangar
	if Data.BAYS.has(f) and not (f in Data.BAY_SPARES): return f
	return Data.BAY_SPARES[absi(hash(str(base.get("id", base.get("name", ""))))) % Data.BAY_SPARES.size()]

func _bay_art() -> Control:
	var nm := _hangar_name()
	var tr := TextureRect.new()
	tr.name = "BayArt"
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pk := "hangar_" + nm
	var path := "res://assets/hangars/bay_%s.jpg" % nm
	if Packs.is_ready(pk) and ResourceLoader.exists(path): tr.texture = load(path)
	else:
		Packs.request(pk)
		if not Packs.pack_ready.is_connected(_on_hangar_pack): Packs.pack_ready.connect(_on_hangar_pack)
	return tr

func _on_hangar_pack(pk: String) -> void:
	if visible and screen == "equipment" and pk.begins_with("hangar_"): show_screen("equipment")

## The bay picture covers the page, centred on the bay, its floor along the bottom; the ship or mech stands on its pad.
func _place_bay_art(art: Control, bay: Control) -> void:
	if not is_instance_valid(art) or not is_instance_valid(bay): return
	var root := art.get_parent() as Control
	if root == null: return
	var asp := 1672.0 / 941.0
	if art is TextureRect and (art as TextureRect).texture != null: asp = (art as TextureRect).texture.get_width() / float((art as TextureRect).texture.get_height())
	var cx: float = bay.position.x + bay.size.x * 0.5
	var hm: float = maxf(root.size.y, 2.0 * maxf(cx, root.size.x - cx) / asp)   # v5.2: covers the whole screen, side to side
	art.size = Vector2(hm * asp, hm)
	art.position = Vector2(bay.position.x + bay.size.x * 0.5 - art.size.x * 0.5, root.size.y - hm)
	art.set_meta("base_pos", art.position)   # (v13.97: the zoom moves it; this is where it rests)
	_stand_model(art, bay)
	var mm0: Control = bay.find_child("MountMap", true, false)
	if mm0 != null: mm0.queue_redraw()

## The bay: your ship (or mech) on the pad, a square on every slot.
func _hangar_bay(bay: Control) -> void:
	if _eq_mech() and _mech_bay(bay): return
	if _eq_mech():
		var mm := Control.new()   # (until the mech's packs are in: its cut-out picture with the same slots)
		mm.name = "MountMap"
		mm.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mm.mouse_filter = Control.MOUSE_FILTER_STOP
		bay.add_child(mm)
		mm.draw.connect(func(): _draw_mount_map(mm))
		mm.gui_input.connect(func(e: InputEvent): _bay_tap(e, _mount_points(mm.size), mm))
		return
	var svc := SubViewportContainer.new()
	svc.name = "LoadoutPreview"
	svc.stretch = true
	svc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	svc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bay.add_child(svc)
	preview_vp = SubViewport.new()
	preview_vp.own_world_3d = true
	preview_vp.transparent_bg = true
	svc.add_child(preview_vp)
	var cam := Camera3D.new()
	cam.name = "BayCam"
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 15.0
	preview_vp.add_child(cam)
	cam.look_at_from_position(Data.SHIP_BAY_VIEW.normalized() * 80.0, Vector3.ZERO, Vector3.UP)   # v2.7: front-right, from above
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-45, 150, 0)
	light.light_energy = 1.5
	preview_vp.add_child(light)
	var we := WorldEnvironment.new()
	we.environment = Environment.new()
	we.environment.background_mode = Environment.BG_CLEAR_COLOR
	we.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.environment.ambient_light_color = Color(0.75, 0.78, 0.85)
	we.environment.ambient_light_energy = 1.2
	preview_vp.add_child(we)
	preview_pivot = Node3D.new()
	preview_pivot.name = "Turntable"
	preview_vp.add_child(preview_pivot)
	var m := ShipFactory.build(Data.SHIPS[GS.ship_id]["model"], true)
	preview_pivot.add_child(m)
	preview_key = GS.ship_id
	var bb0: AABB = ShipFactory._aabb(m, Transform3D.IDENTITY)   # (in the turntable's space: includes its scale)
	var span: float = maxf(bb0.size.x, bb0.size.z)
	if span > 0.01:
		m.scale *= 11.5 / span
		m.position = -ShipFactory._aabb(m, Transform3D.IDENTITY).get_center()   # centred on the turntable
	_dress_mounts(m)
	var ov := Control.new()   # the slot squares, placed where each slot sits on the ship
	ov.name = "MountMap"
	ov.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ov.mouse_filter = Control.MOUSE_FILTER_STOP
	bay.add_child(ov)
	ov.draw.connect(func(): _draw_slots(ov, _ship_slot_points(cam, m, ov.size)))
	ov.gui_input.connect(func(e: InputEvent): _bay_tap(e, _ship_slot_points(cam, m, ov.size), ov))
	ov.resized.connect(func(): ov.queue_redraw())

## v2.4 (owner: "mech hangar, use the real GLB mech"): your mech, built from its fitted parts, standing in the bay seen
## from the front, a square on every slot. False while its packs are still coming (the picture stands in meanwhile).
func _mech_bay(bay: Control) -> bool:
	var k: Dictionary = GS.mech_keys()
	var waiting := false
	for pk in ["mechs"] + k.values().map(func(x): return ShipFactory.pack_of(str(x))):
		if pk == "" or Packs.is_ready(pk): continue
		waiting = true
		Packs.request(pk)
	if waiting:
		if not Packs.pack_ready.is_connected(_on_mech_bay_pack): Packs.pack_ready.connect(_on_mech_bay_pack)
		return false
	var svc := SubViewportContainer.new()
	svc.name = "LoadoutPreview"
	svc.stretch = true
	svc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	svc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bay.add_child(svc)
	preview_vp = SubViewport.new()
	preview_vp.own_world_3d = true
	preview_vp.transparent_bg = true
	svc.add_child(preview_vp)
	var m := ShipFactory.build_mech(str(k["core"]), str(k["arms"]), str(k["legs"]), str(k.get("head", "")))
	m.name = "BayMech"
	preview_pivot = Node3D.new()
	preview_pivot.name = "Turntable"
	preview_vp.add_child(preview_pivot)
	preview_pivot.add_child(m)
	preview_key = "mech"
	var bb: AABB = ShipFactory._aabb(m, Transform3D.IDENTITY)
	var hgt: float = maxf(bb.size.y, 0.5)
	var c0: Vector3 = bb.get_center()
	m.position = Vector3(-c0.x, 0.0, -c0.z)   # (centred on the turntable)
	if eq_tab == "weapon": _dress_mech(m)   # v13.297
	var c := Vector3(0.0, c0.y, 0.0)
	var cam := Camera3D.new()
	cam.name = "BayCam"
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = hgt / 0.8   # (_stand_model sizes it to the pad)
	preview_vp.add_child(cam)
	cam.look_at_from_position(Vector3(c.x, c.y, c.z - 80.0), c, Vector3.UP)   # in front of it (its front faces -Z)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-30, 160, 0)
	light.light_energy = 1.4
	preview_vp.add_child(light)
	var we := WorldEnvironment.new()
	we.environment = Environment.new()
	we.environment.background_mode = Environment.BG_CLEAR_COLOR
	we.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.environment.ambient_light_color = Color(0.78, 0.8, 0.88)
	we.environment.ambient_light_energy = 1.1
	preview_vp.add_child(we)
	var ov := Control.new()
	ov.name = "MountMap"
	ov.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ov.mouse_filter = Control.MOUSE_FILTER_STOP
	bay.add_child(ov)
	if Packs.is_ready("assistant") and ResourceLoader.exists("res://assets/assistant/full_idle.ogv"):   # v5.1 (owner): Aurora stands beside your mech, for size
		var pe := VideoStreamPlayer.new()
		pe.name = "PadAurora"
		pe.stream = load("res://assets/assistant/full_idle.ogv")
		pe.loop = true
		pe.autoplay = true
		pe.expand = true
		pe.volume_db = -80.0
		pe.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var pm := ShaderMaterial.new()
		pm.shader = Shader.new()
		pm.shader.code = ASST_SHADER
		pm.set_shader_parameter("key", Data.ASST_KEY)
		pe.material = pm
		bay.add_child(pe)
	ov.draw.connect(func(): _draw_slots(ov, _mech_slot_points(cam, m, ov.size)))
	ov.gui_input.connect(func(e: InputEvent): _bay_tap(e, _mech_slot_points(cam, m, ov.size), ov))
	ov.resized.connect(func(): ov.queue_redraw())
	return true

## v2.6/2.7 (owner): the ship or mech stands on the bay's round pad (its base on the pad's centre), sized to the picture.
func _stand_model(art: Control, bay: Control) -> void:
	if art.has_meta("base_pos"):   # v13.97: measure from where the picture rests (the slot zoom moves and grows it)
		art.position = art.get_meta("base_pos")
		art.scale = Vector2.ONE
	var cam: Camera3D = bay.find_child("BayCam", true, false)
	if cam == null or not is_instance_valid(preview_pivot) or preview_pivot.get_child_count() == 0 or not is_instance_valid(preview_vp): return
	var m := preview_pivot.get_child(0) as Node3D
	var vs := Vector2(preview_vp.size)
	if vs.y <= 1.0 or bay.size.y <= 1.0: return
	var B: Basis = cam.global_transform.basis
	var bb: AABB = ShipFactory._aabb(m, Transform3D.IDENTITY)
	var lo := Vector2(1e9, 1e9)
	var hi := Vector2(-1e9, -1e9)
	var min_y := 1e9
	for i in 8:   # (its corners as it stands facing you, on the turntable)
		var p: Vector3 = bb.get_endpoint(i)   # (_aabb already includes the model's own place and scale)
		var q := Vector2(p.dot(B.x), p.dot(B.y))
		lo = lo.min(q)
		hi = hi.max(q)
		min_y = minf(min_y, p.y)
	var k: float = vs.y / bay.size.y   # viewport pixels per screen pixel
	var mech := m.name == "BayMech"
	var pad_y: float = float(Data.BAYS.get(_hangar_name(), 0.85))
	var feet: float = art.position.y + pad_y * art.size.y - bay.position.y   # (screen px from the bay's top)
	if mech:   # v3.3 (owner's screenshot): never taller than the room above the pad (its head was cut off)
		var tall: float = minf(art.size.y * Data.MECH_ON_PAD, feet * 0.9)
		cam.size = maxf(hi.y - lo.y, 0.1) * vs.y / maxf(tall * k, 20.0)
	else:   # v4.5: front-on, so fit its width AND its height (a long ship seen nose-on is tall, not wide)
		var by_w: float = maxf(hi.x - lo.x, 0.1) * vs.y / maxf(minf(art.size.y * Data.SHIP_ON_PAD, bay.size.x * 0.9) * k, 20.0)
		var by_h: float = maxf(hi.y - lo.y, 0.1) * vs.y / maxf(minf(art.size.y * Data.SHIP_ON_PAD * 0.55, feet * 0.85) * k, 20.0)
		cam.size = maxf(by_w, by_h)
	var ty: float = feet * k   # where its base goes
	var pe: Control = bay.find_child("PadAurora", true, false)
	if pe != null and mech:   # v5.1: she stands on the pad beside it, her head a little under its knee
		var mh: float = (hi.y - lo.y) * vs.y / cam.size / k   # the mech's height on screen
		var mw: float = (hi.x - lo.x) * vs.y / cam.size / k
		var eh: float = mh * Data.EVEE_VS_MECH / 0.94   # (her clip has a little room above her head)
		var ew: float = eh * 270.0 / 480.0
		pe.size = Vector2(ew, eh)
		pe.position = Vector2(bay.size.x * 0.5 + mw * 0.5 - ew * 0.15, feet - eh * 0.985)
	var tx: float = vs.x * 0.5
	var base_pt := Vector3(0.0, min_y, 0.0)
	cam.global_position = base_pt - B.x * ((tx - vs.x * 0.5) * cam.size / vs.y) + B.y * ((ty - vs.y * 0.5) * cam.size / vs.y) + B.z * 80.0
	_bay_zoom(art, bay, cam, m, vs, mech, pe)

## v13.97 (owner: "like Armored Core: camera zoom-ins on the equipment slots, with a preview"): the picked slot's spot
## grows to Data.BAY_SLOT_ZOOM, the bay picture and the model together (both scale about the slot's spot on screen,
## so they stay lined up); it eases in and out. Tap the slot again, pick HANGAR or tap BACK to pull out.
var bay_zoom_on := false
var bay_zoom_k := 1.0
var bay_zoom_at := Vector2.ZERO   # the slot's spot (bay px)
func _bay_zoom(art: Control, bay: Control, cam: Camera3D, m: Node3D, vs: Vector2, mech: bool, pe: Control) -> void:
	var want := 1.0
	var ov: Control = bay.find_child("MountMap", true, false)
	if bay_zoom_on and holo_on and eq_tab != "hangar" and eq_sel > -9 and eq_sel < 100 and ov != null and ov.size.x > 1.0:
		_no_spread = true
		var pts: Dictionary = _mech_slot_points(cam, m, ov.size) if mech else _ship_slot_points(cam, m, ov.size)
		_no_spread = false
		if pts.has(eq_sel):
			want = Data.BAY_SLOT_ZOOM
			bay_zoom_at = pts[eq_sel]
	bay_zoom_k = lerpf(bay_zoom_k, want, clampf(get_process_delta_time() * 6.0, 0.0, 1.0))
	if absf(bay_zoom_k - want) < 0.003: bay_zoom_k = want
	var k := bay_zoom_k
	if pe != null: pe.visible = k < 1.05
	var t: float = clampf((k - 1.0) / maxf(Data.BAY_SLOT_ZOOM - 1.0, 0.01), 0.0, 1.0)   # how far the slot has come to the middle
	var P: Vector2 = bay_zoom_at * (vs / ov.size) if ov != null and ov.size.x > 1.0 else vs * 0.5
	# the model: the slot slides to the bay's middle and grows (x' = C + k (x - C - t (P - C)))
	var B: Basis = cam.global_transform.basis
	var wpp: float = cam.size / vs.y
	cam.global_position += (B.x * (P.x - vs.x * 0.5) - B.y * (P.y - vs.y * 0.5)) * wpp * t
	cam.size /= k
	# the bay picture: the very same move, so the two stay lined up
	var p0: Vector2 = art.get_meta("base_pos", art.position)
	var C: Vector2 = bay.position + bay.size * 0.5
	var Pr: Vector2 = bay.position + bay_zoom_at
	art.pivot_offset = Vector2.ZERO
	art.scale = Vector2.ONE * k
	art.position = k * p0 + C * (1.0 - k) - k * t * (Pr - C)

func _on_mech_bay_pack(pk: String) -> void:
	if visible and screen == "equipment" and _eq_mech() and (pk == "mechs" or pk.begins_with("mf_")): show_screen("equipment")

## The mech's slots on screen: the level's slot layout (the owner's sheet) laid over the model's outline as the camera
## sees it, nudged apart where they crowd.
func _mech_slot_points(cam: Camera3D, m: Node3D, sz: Vector2) -> Dictionary:
	var out := {}
	if not is_instance_valid(cam) or not is_instance_valid(m) or not is_instance_valid(preview_vp): return out
	var bb: AABB = ShipFactory._aabb(m, Transform3D.IDENTITY)
	var vs := Vector2(preview_vp.size)
	if vs.x <= 0.0: return out
	if cos(bay_yaw) < 0.15: return out   # (its back to you: the slots are on its front)
	var uv: Dictionary = GS.level_def()["mech_uv"]
	var sk2: Skeleton3D = Sections._find_skeleton(m)
	for kk in uv:   # (the camera looks along +Z, so screen-left is +X)
		var u: Vector2 = uv[kk]
		var lp := Vector3(lerpf(bb.end.x, bb.position.x, u.x), lerpf(bb.end.y, bb.position.y, u.y), bb.get_center().z)
		if int(kk) > -2 or int(kk) in [-5, -6] or int(kk) == -1:   # v13.301: a gun slot sits where its gun goes (shoulders, arms)
			if mech_gun_pos.has(int(kk)): lp = mech_gun_pos[int(kk)]
			elif int(kk) >= 0 or int(kk) in [-1, -5, -6]:
				var at := _mech_mount_at(int(kk), m, sk2, bb)
				if not at.is_empty(): lp = at["pos"]
		out[kk] = cam.unproject_position(preview_pivot.global_transform * lp) * (sz / vs)
	return _spread(out, 34.0) if _facing() else out

## The three frames (levels): their wireframes, yours lit. A tap on another says which ships are that level.
func _ship_select(col: Control) -> void:
	var fl := _label(13, CYAN)
	fl.text = "MECH LEVEL" if _eq_mech() else "SHIP LEVEL"
	col.add_child(fl)
	for lv in [1, 2, 3]:
		var ld: Dictionary = Data.LEVELS[lv]
		var fb := Button.new()
		fb.name = "Frame_%d" % lv
		fb.custom_minimum_size = Vector2(120, 62)
		fb.size_flags_vertical = Control.SIZE_EXPAND_FILL
		fb.expand_icon = true
		fb.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		fb.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		var ap: String = ld["mech_icon" if _eq_mech() else "icon"]
		if ResourceLoader.exists(ap): fb.icon = load(ap)
		fb.text = "LV %d  %s" % [lv, str(ld["mech_name" if _eq_mech() else "name"]).to_upper()]
		fb.clip_text = true
		fb.add_theme_font_size_override("font_size", Data.ts(10))
		if lv == GS.ship_level():
			fb.add_theme_color_override("font_color", GOLD)
			fb.add_theme_stylebox_override("normal", _glass(true))
		var lvv: int = lv
		fb.pressed.connect(func():
			if lvv == GS.ship_level(): status.text = "You are flying a Level %d frame." % lvv
			else:
				var nms: Array = Data.SHIP_LEVEL.keys().filter(func(k): return int(Data.SHIP_LEVEL[k]) == lvv).map(func(k): return Data.SHIPS[k]["name"])
				status.text = "Level %d: %s. Buy one at the SHIP DEALER." % [lvv, ", ".join(nms)])
		col.add_child(fb)

## v13.288 (owner: "one finger rotates, two fingers move, pinch zooms, on every map and viewer"): the bay's view
var bay_gest := Gestures.new()
var bay_view_zoom := 1.0
var bay_view_pan := Vector2.ZERO
var bay_tilt := 0.0
func _bay_view(rot: Vector2, pan: Vector2, zoom: float) -> void:
	if rot != Vector2.ZERO:   # one finger: turn it round, tip it up or down
		bay_yaw = fmod(bay_yaw + rot.x * 0.012, TAU)
		bay_tilt = clampf(bay_tilt + rot.y * 0.008, -Data.BAY_TILT_MAX, Data.BAY_TILT_MAX)
		bay_hold = Data.BAY_SPIN_WAIT
	bay_view_zoom = clampf(bay_view_zoom * zoom, Data.VIEW_ZOOM_MIN, Data.VIEW_ZOOM_MAX)
	bay_view_pan += pan
	if not is_instance_valid(_bay_node): return
	var lim := _bay_node.size * 0.5 * bay_view_zoom
	bay_view_pan = bay_view_pan.clamp(-lim, lim)
	for nm in ["LoadoutPreview", "MountMap"]:
		var n: Control = _bay_node.get_node_or_null(nm)
		if n == null: continue
		n.pivot_offset = n.size * 0.5
		n.scale = Vector2.ONE * bay_view_zoom
		n.position = bay_view_pan
	if is_instance_valid(preview_pivot): preview_pivot.rotation.x = bay_tilt

func _bay_tap(e: InputEvent, pts: Dictionary, c: Control = null) -> void:
	if bay_gest.feed(e):
		_bay_view(bay_gest.rotate, bay_gest.pan, bay_gest.zoom)
		var ov2: Control = _bay_node.get_node_or_null("MountMap") if is_instance_valid(_bay_node) else null
		if ov2 != null: ov2.queue_redraw()
		return
	if not bay_gest.tap: return
	var at: Vector2 = bay_gest.tap_at
	if c != null and c.has_meta("pts"): pts = c.get_meta("pts")   # v3.5: tap what is drawn (the camera may have moved since)
	var k := _slot_at(at, pts, c)
	if k > -9:
		bay_yaw = 0.0   # face front so its tags show
		holo_on = true
		bay_hold = Data.BAY_SPIN_WAIT
		if k == eq_sel and holo_on and bay_zoom_on:   # v13.97: tap the zoomed slot again: pull back
			bay_zoom_on = false
			show_screen("equipment")
			return
		eq_sel = k
		eq_tab = "ammo" if k in [-2, -3, -4] else "weapon"
		eq_card = ""
		bay_zoom_on = true
		show_screen("equipment")

## The slot under a tap: its square (with a finger's margin) or its name tag.
var _dragged := false
var holo_on := false   # v4.7: the weapon display box shows after you tap a slot
func _slot_at(at: Vector2, pts: Dictionary, c: Control = null) -> int:
	if c != null and holo_on and pts.has(eq_sel):   # the shown name tag is an exact target
		var tags := _slot_layout(c.size, pts, _slot_half(c))
		if tags.has(eq_sel) and (tags[eq_sel] as Rect2).has_point(at): return eq_sel
	var best := -9
	var bd := 30.0
	for k in pts:
		var d: float = at.distance_to(pts[k])
		if d < bd:
			bd = d
			best = k
	return best

## Where each of the ship's slots sits on screen: the same spots the guns are fitted at, seen by the bay camera.
func _ship_slot_points(cam: Camera3D, m: Node3D, sz: Vector2) -> Dictionary:
	var out := {}
	if not is_instance_valid(cam) or not is_instance_valid(m) or not is_instance_valid(preview_vp): return out
	var bb: AABB = ShipFactory._aabb(m, Transform3D.IDENTITY)
	var hw: float = maxf(bb.size.x * 0.5, 0.5)
	var ln: float = maxf(bb.size.z, 1.0)
	var c: Vector3 = bb.get_center()
	var loc := {-2: Vector3(-hw * 0.16, 0, 0.0), -3: Vector3(hw * 0.16, 0, 0.0), -4: Vector3(0, 0, ln * 0.28)}
	var guns: Array = GS.core_slots()
	for k in guns:
		var ox := 0.0
		if guns.size() > 1 and k in [-1, -5]: ox = hw * (0.14 if k == -5 else -0.14)
		loc[k] = Vector3(ox, 0, -ln * (0.05 if k == -6 else 0.34))
	for g in 6:
		if not GS.mount_open(g): continue
		var at: float = Data.MOUNT_TIP_AT if GS.is_tip(g) else (Data.MOUNT_MID_AT if g >= 4 else Data.MOUNT_SHOULDER_AT)
		loc[g] = Vector3(GS.mount_side(g) * hw * at, 0, ln * (0.12 if GS.is_tip(g) else 0.02))
	var vs := Vector2(preview_vp.size)
	var shows: Node = m.get_node_or_null("ShowMounts")
	for k in loc:
		# v4.7 (owner's markup): the square sits ON the weapon itself (its fitted model), else where the slot is on the hull
		var wp: Vector3 = preview_pivot.global_transform * (Vector3(c.x, c.y, c.z) + loc[k])
		var gun: Node3D = shows.get_node_or_null("Show%d" % k) if shows != null else null
		if gun != null: wp = (gun.get_parent() as Node3D).global_transform * ShipFactory._aabb(gun, Transform3D.IDENTITY).get_center()   # (v13.97: _aabb already holds the gun's own place)
		elif k in [-2, -3]: wp = preview_pivot.global_transform * Vector3(c.x + loc[k].x * 2.2, bb.position.y + bb.size.y * 0.25, c.z)   # bays: under the body
		elif k == -4: wp = preview_pivot.global_transform * Vector3(c.x, bb.position.y + bb.size.y * 0.1, c.z)   # mines: under the middle
		var sp: Vector2 = cam.unproject_position(wp)
		out[k] = sp * (sz / vs) if vs.x > 0.0 else sp
	return _spread(out, 30.0) if _facing() else out

## v2.2: on a narrow hull the slots crowd together; nudge them apart (sideways first) so every square can be tapped.
var _no_spread := false   # v13.97: the slot zoom wants the true spot, not the nudged tag
func _spread(pts: Dictionary, gap: float) -> Dictionary:
	if _no_spread: return pts
	var ks: Array = pts.keys()
	for it in 24:
		var moved := false
		for i in ks.size():
			for j in range(i + 1, ks.size()):
				var a: Vector2 = pts[ks[i]]
				var b: Vector2 = pts[ks[j]]
				var d := b - a
				if absf(d.x) >= gap or absf(d.y) >= gap: continue
				moved = true
				var push := (gap - absf(d.x)) * 0.5 + 0.5
				var dir := signf(d.x) if absf(d.x) > 0.5 else (1.0 if (ks[j] as int) % 2 == 0 else -1.0)
				if absf(d.y) > absf(d.x) * 1.5:   # stacked: part them up and down instead
					var py := (gap - absf(d.y)) * 0.5 + 0.5
					pts[ks[i]] = a - Vector2(0, py * signf(d.y))
					pts[ks[j]] = b + Vector2(0, py * signf(d.y))
				else:
					pts[ks[i]] = a - Vector2(push * dir, 0)
					pts[ks[j]] = b + Vector2(push * dir, 0)
		if not moved: break
	return pts

const SLOT_LABEL := {-1: "CORE GUN", -5: "CORE GUN 2", -6: "BELLY GUN", -2: "MISSILES", -3: "SUPER MSL", -4: "MINES",
	0: "LEFT WING", 1: "LEFT TIP", 4: "LEFT MID", 2: "RIGHT WING", 3: "RIGHT TIP", 5: "RIGHT MID"}
func _slot_color(k: int) -> Color:
	var items: Array = GS.mount_items()
	match k:
		-1, -5, -6: return Data.WEAPONS[GS.core_item(k)]["color"]
		-2: return Color(1.0, 0.72, 0.3)
		-3: return Data.HEAVY_LOCK_COLOR
		-4: return Color(1.0, 0.3, 0.25)
	var it: String = str(items[k])
	if Data.WEAPONS.has(it): return Data.WEAPONS[it]["color"]
	if Data.MOUNT_PODS.has(it): return Color(1.0, 0.6, 0.25)
	return Color(0.4, 0.85, 1.0)

## v2.2 (owner's concept): every slot is a square on the ship with a "+" when it is empty (the weapon's picture when it
## holds one), and a line out to its name tag at the side. Tap the square or its tag to pick that slot.
var _icon_cache := {}
func _wicon(id: String) -> Texture2D:
	var path := Data.weapon_icon(id, _eq_mech())
	if path == "" or not ResourceLoader.exists(path): return null
	if not _icon_cache.has(path): _icon_cache[path] = load(path)
	return _icon_cache[path]

func _slot_item(k: int) -> String:
	match k:
		-1, -5, -6: return GS.core_item(k)
		-2: return "light_missile"
		-3: return "heavy_missile"
		-4: return ""
	return str(GS.mount_items()[k])

func _slot_sub(k: int) -> String:
	match k:
		-2: return "%d / %d" % [GS.missiles, GS.max_missiles()]
		-3: return "%d / %d" % [GS.heavy_missiles, GS.max_heavy()]
		-4: return "%d / %d" % [GS.mines, GS.max_mines()]
	var it := _slot_item(k)
	if it == "empty" or it == "": return "EMPTY  +"
	var d: Dictionary = Data.WEAPONS.get(it, Data.MOUNT_PODS.get(it, {}))
	return str(d.get("short", d.get("name", it))).to_upper()

const TAG_W := 92.0
func _facing() -> bool: return cos(bay_yaw) > Data.BAY_TAGS_FACING
const TAG_H := 30.0
## v4.6 (owner): a clean, fixed layout. The guns on the nose and the mines go on TOP (two names, one under), the
## missile bays and the belly gun on the BOTTOM (two, one under), the wing slots in a column of up to three down each
## SIDE. The top strip above the tags is the display box for the picked weapon.
const HOLO_H := 78.0
const TOP_ROWS := [[-1, -5], [-4]]
const BOTTOM_ROWS := [[-2, -3], [-6]]
func _slot_layout(c: Vector2, pts: Dictionary, half: float) -> Dictionary:
	var out := {}
	var mid := c.x * 0.5
	var place_rows := func(rows: Array, y0: float, dy: float) -> void:
		var y := y0
		for row in rows:
			var ks: Array = (row as Array).filter(func(k): return pts.has(k))
			if ks.is_empty(): continue
			if ks.size() == 1: out[ks[0]] = Rect2(mid - TAG_W * 0.5, y, TAG_W, TAG_H)
			else:
				out[ks[0]] = Rect2(mid - TAG_W - 6.0, y, TAG_W, TAG_H)
				out[ks[1]] = Rect2(mid + 6.0, y, TAG_W, TAG_H)
			y += dy
	var top0: float = (HOLO_H + 6.0) if holo_on else 6.0
	place_rows.call(TOP_ROWS, top0, TAG_H + 4.0)
	var brows: Array = BOTTOM_ROWS.filter(func(r): return (r as Array).any(func(k): return pts.has(k)))
	place_rows.call(brows, c.y - 2.0 - brows.size() * (TAG_H + 4.0) + 4.0, TAG_H + 4.0)
	var top_end := top0 + 2.0 * (TAG_H + 4.0)
	var bot_start := c.y - 2.0 - 2.0 * (TAG_H + 4.0)
	# the wing slots (anything not placed yet): a column each side, in the order they sit on the ship, top to bottom
	var cx := 0.0
	for k in pts: cx += (pts[k] as Vector2).x
	cx /= maxf(pts.size(), 1.0)
	for sd in [-1, 1]:
		var ks: Array = pts.keys().filter(func(k): return not out.has(k) and signf((pts[k] as Vector2).x - cx + 0.01) == sd)
		if ks.is_empty(): continue
		ks.sort_custom(func(a2, b2): return (pts[a2] as Vector2).y < (pts[b2] as Vector2).y)
		var x := 4.0 if sd < 0 else c.x - TAG_W - 4.0
		var hgt: float = ks.size() * (TAG_H + 6.0) - 6.0
		var avg := 0.0
		for k in ks: avg += (pts[k] as Vector2).y
		avg /= ks.size()
		var y: float = clampf(avg - hgt * 0.5, top_end, maxf(top_end, bot_start - hgt))
		for k in ks:
			out[k] = Rect2(x, y, TAG_W, TAG_H)
			y += TAG_H + 6.0
	return out

func _slot_half(c: Control) -> float:
	if _eq_mech() and c.get_parent() != null and c.get_parent().find_child("BayMech", true, false) == null: return clampf(_map_rect(c.size).size.y * 0.047, 10.0, 22.0)   # (covers the sheet's own squares)
	return 14.0

func _draw_slots(c: Control, pts: Dictionary) -> void:
	c.set_meta("pts", pts)
	var font := ThemeDB.fallback_font
	var half := _slot_half(c)
	var tags := _slot_layout(c.size, pts, half)
	if screen == "equipment" and panels_hidden: return   # v5.2 (owner): photo mode, the ship / mech alone
	var show_tags := (_facing() or not is_instance_valid(preview_pivot)) and holo_on   # v5.2: words only for the slot you tapped
	if show_tags and holo_on and pts.has(eq_sel): _draw_holo(c, eq_sel)   # v4.7 (owner): only once you tap a weapon
	for k in pts:   # the lines first, under the squares and tags
		if not show_tags: break
		if k != eq_sel: continue
		var p: Vector2 = pts[k]
		var r: Rect2 = tags[k]
		var to := Vector2(r.end.x if r.get_center().x < p.x else r.position.x, r.get_center().y)
		if r.end.y < p.y - half: to = Vector2(r.get_center().x, r.end.y)   # a tag above
		elif r.position.y > p.y + half: to = Vector2(r.get_center().x, r.position.y)   # a tag below
		var lc := GOLD if k == eq_sel else Color(0.45, 0.9, 1.0, 0.4)   # v4.7: light leads, the picked one bright
		var from := p + (to - p).normalized() * half
		c.draw_line(from, to, lc, 2.0 if k == eq_sel else 1.0, true)
		c.draw_circle(to, 2.5, lc)
	for k in pts:
		var p: Vector2 = pts[k]
		var it := _slot_item(k)
		var empty: bool = it == "empty" or (k == -2 and GS.missiles <= 0) or (k == -3 and GS.heavy_missiles <= 0) or (k == -4 and GS.mines <= 0)
		var sq := Rect2(p - Vector2(half, half), Vector2(half, half) * 2.0)
		var sel: bool = k == eq_sel
		if mech_gun_slots.has(k) and _eq_mech() and preview_key == "mech":   # v13.297: the gun itself shows there: only a thin frame
			c.draw_rect(sq, GOLD if sel else Color(0.45, 0.9, 1.0, 0.55), false, 2.5 if sel else 1.0)
			continue
		c.draw_rect(sq.grow(3.0), Color(0.3, 0.85, 1.0, 0.22) if not sel else Color(GOLD, 0.35))   # glow
		c.draw_rect(sq, Color(0.02, 0.07, 0.13, 0.94))
		var tex := _wicon(it) if not empty else null
		if tex != null:
			var ts := Vector2(tex.get_size())
			var f := minf((sq.size.x - 4.0) / ts.x, (sq.size.y - 4.0) / ts.y)
			c.draw_texture_rect(tex, Rect2(sq.get_center() - ts * f * 0.5, ts * f), false)
		elif k == -4 and not empty:
			c.draw_circle(sq.get_center(), half * 0.45, Color(1.0, 0.35, 0.25))
		else:
			var pl := half * 0.5
			var pc := Color(0.85, 0.97, 1.0)
			c.draw_line(sq.get_center() - Vector2(pl, 0), sq.get_center() + Vector2(pl, 0), pc, 2.5)
			c.draw_line(sq.get_center() - Vector2(0, pl), sq.get_center() + Vector2(0, pl), pc, 2.5)
		c.draw_rect(sq, GOLD if sel else Color(0.45, 0.9, 1.0), false, 2.5 if sel else 1.5)
		if not show_tags or k != eq_sel: continue
		var r: Rect2 = tags[k]
		c.draw_rect(r, Color(0.02, 0.07, 0.13, 0.86))
		c.draw_rect(r, GOLD if sel else Color(0.45, 0.9, 1.0, 0.7), false, 1.0)
		c.draw_string(font, r.position + Vector2(0, 12), str(SLOT_LABEL.get(k, "")), HORIZONTAL_ALIGNMENT_CENTER, TAG_W, 10, GOLD if sel else Color(0.85, 0.96, 1.0))
		c.draw_string(font, r.position + Vector2(0, 25), _slot_sub(k), HORIZONTAL_ALIGNMENT_CENTER, TAG_W, 9, Color(0.6, 0.85, 1.0) if not empty else Color(0.55, 0.65, 0.75))

## v4.6 (owner): the picked slot's weapon, big, in a digital display box at the top of the bay.
func _draw_holo(c: Control, k: int) -> void:
	var font := ThemeDB.fallback_font
	var it := _slot_item(k)
	if eq_tab == "weapon" and eq_card != "" and (Data.WEAPONS.has(eq_card) or Data.MOUNT_PODS.has(eq_card)): it = eq_card   # v13.97: the PREVIEW shows the picked part
	var r := Rect2(c.size.x * 0.5 - 150.0, 2.0, 300.0, HOLO_H - 4.0)
	var glow := Color(0.35, 0.9, 1.0)
	c.draw_rect(r, Color(0.01, 0.06, 0.12, 0.88))
	var yy := r.position.y + 3.0
	while yy < r.end.y:   # scan lines
		c.draw_line(Vector2(r.position.x + 2, yy), Vector2(r.end.x - 2, yy), Color(glow, 0.06), 1.0)
		yy += 4.0
	var L := 12.0
	for cn in [r.position, Vector2(r.end.x, r.position.y), Vector2(r.position.x, r.end.y), r.end]:   # corner brackets
		var sx: float = 1.0 if cn.x == r.position.x else -1.0
		var sy: float = 1.0 if cn.y == r.position.y else -1.0
		c.draw_line(cn, cn + Vector2(L * sx, 0), glow, 2.0)
		c.draw_line(cn, cn + Vector2(0, L * sy), glow, 2.0)
	c.draw_rect(r, Color(glow, 0.35), false, 1.0)
	var tex := _wicon(it) if not (it == "" or it == "empty") else null
	var pic := Rect2(r.position + Vector2(10, 8), Vector2(150, r.size.y - 16))
	if tex != null:
		var ts := Vector2(tex.get_size())
		var f := minf(pic.size.x / ts.x, pic.size.y / ts.y)
		c.draw_texture_rect(tex, Rect2(pic.get_center() - ts * f * 0.5, ts * f), false, Color(0.85, 1.0, 1.0, 0.95))
	else: c.draw_string(font, pic.position + Vector2(0, pic.size.y * 0.6), "EMPTY", HORIZONTAL_ALIGNMENT_CENTER, pic.size.x, 18, Color(glow, 0.6))
	var tx := r.position.x + 168.0
	c.draw_string(font, Vector2(tx, r.position.y + 22), str(SLOT_LABEL.get(k, "")), HORIZONTAL_ALIGNMENT_LEFT, 124, 11, GOLD)
	c.draw_string(font, Vector2(tx, r.position.y + 42), _slot_sub(k), HORIZONTAL_ALIGNMENT_LEFT, 124, 13, Color.WHITE)
	var d: Dictionary = Data.WEAPONS.get(it, {})
	if not d.is_empty(): c.draw_string(font, Vector2(tx, r.position.y + 60), "dmg %d  ·  %.1f/s" % [int(round(GS.gun_damage(it))), float(d["rate"])], HORIZONTAL_ALIGNMENT_LEFT, 124, 11, Color(0.65, 0.88, 1.0))

## The bay floor behind the ship: dark deck plates, a grid, hazard stripes and lights.
func _draw_bay_floor(c: Control) -> void:
	var sz := c.size
	c.draw_rect(Rect2(Vector2.ZERO, sz), Color(0.09, 0.1, 0.12))
	var step := 46.0
	var x := fmod(sz.x * 0.5, step) - step
	while x < sz.x:
		c.draw_line(Vector2(x, 0), Vector2(x, sz.y), Color(0.16, 0.18, 0.21), 1.0)
		x += step
	var y := 0.0
	while y < sz.y:
		c.draw_line(Vector2(0, y), Vector2(sz.x, y), Color(0.16, 0.18, 0.21), 1.0)
		y += step
	for sd in [0.12, 0.88]:   # the landing lane's hazard edges
		var lx: float = sz.x * sd
		var k := 0.0
		while k < sz.y:
			c.draw_line(Vector2(lx - 5, k), Vector2(lx + 5, k + 10), Color(0.95, 0.72, 0.15, 0.7), 4.0)
			k += 18.0
	for i in 6:
		c.draw_rect(Rect2(sz.x * 0.04, sz.y * (0.1 + i * 0.16), 6, 22), Color(0.35, 0.8, 1.0, 0.75))
		c.draw_rect(Rect2(sz.x * 0.96 - 6, sz.y * (0.1 + i * 0.16), 6, 22), Color(0.35, 0.8, 1.0, 0.75))
	c.draw_arc(sz * 0.5, minf(sz.x, sz.y) * 0.46, 0.0, TAU, 64, Color(0.95, 0.72, 0.15, 0.35), 2.0)

## The ability module slots under the bay (2 / 4 / 6 by level).
func _module_strip(mid: Control) -> void:
	var mrow := HBoxContainer.new()
	mrow.name = "ModuleSlots"
	mrow.add_theme_constant_override("separation", 4)
	mid.add_child(mrow)
	var ml := _label(12, CYAN)
	ml.text = "MODULES"
	mrow.add_child(ml)
	var mods: Array = GS.module_items()
	for i in mods.size():
		var mb := Button.new()   # v5.2 (owner): bigger tech tiles, the module's picture and name
		mb.name = "ModSlot_%d" % i
		mb.custom_minimum_size = Vector2(72, MOD_H - 4.0)
		mb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mb.expand_icon = true
		mb.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		mb.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		mb.add_theme_font_size_override("font_size", Data.ts(10))
		mb.add_theme_stylebox_override("normal", _glass(eq_sel == 100 + i))
		if mods[i] != "" and ResourceLoader.exists(str(Data.MODULES[mods[i]]["icon"])):
			mb.icon = load(str(Data.MODULES[mods[i]]["icon"]))
			mb.text = str(Data.MODULES[mods[i]]["name"]).to_upper()
		else:
			mb.text = "+"
			mb.add_theme_font_size_override("font_size", Data.ts(24))
		mb.clip_text = true
		if eq_sel == 100 + i: mb.add_theme_color_override("font_color", GOLD)
		mb.pressed.connect(func():
			eq_sel = 100 + i
			eq_tab = "module"
			show_screen("equipment"))
		mrow.add_child(mb)
	if not Packs.is_ready("wing_guns"):
		Packs.request("wing_guns")
		if not Packs.pack_ready.is_connected(_on_eq_pack): Packs.pack_ready.connect(_on_eq_pack)

## The shop: filters, the card grid, and BUY / INSTALL (UPGRADE for an owned Nexus blaster) for the picked card.
## v11.61 (owner: "the weapons room needs a better, easier layout"): three plain steps, top to bottom.
##   1 · YOUR GUN SLOTS: one button per gun slot (what is on it now); tap one.
##   2 · WEAPONS: one row per weapon (picture, name, what it does, price / OWNED), filtered ALL · BLASTER · CANNON · MISSILE.
##   3 · ONE big button that says what it will do: BUY & EQUIP · 700 cr  /  EQUIP ON LEFT WING  /  EQUIPPED; REMOVE and
##       the Mk upgrade sit beside it. The result line is right under it (no message over the buttons).
var shop_result := ""
const GUN_SLOTS := [-1, -5, -6, 0, 1, 4, 2, 3, 5]   # core guns, then the wing mounts (missiles and mines are in REPAIR & AMMO)
func _weapons_room(v: VBoxContainer) -> void:
	status.text = ""
	var slots: Array = GUN_SLOTS.filter(func(k): return (GS.level_def()["uv"] as Dictionary).has(k))
	if not (eq_sel in slots) and not slots.is_empty(): eq_sel = slots[0]
	var h1 := _label(15, GOLD)
	h1.text = "1 · PICK A GUN SLOT"
	v.add_child(h1)
	var sg := GridContainer.new()
	sg.name = "SlotPicker"
	sg.columns = 3
	sg.add_theme_constant_override("h_separation", 4)
	sg.add_theme_constant_override("v_separation", 4)
	v.add_child(sg)
	for k in slots:
		var b := Button.new()
		b.name = "Slot_%d" % int(k)
		b.text = "%s\n%s" % [_slot_name(int(k)), _slot_now(int(k))]
		b.clip_text = true
		b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		b.custom_minimum_size = Vector2(0, 44)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", Data.ts(11))
		if eq_sel == int(k):
			b.add_theme_color_override("font_color", GOLD)
			b.add_theme_stylebox_override("normal", _glass(true))
		var kk: int = int(k)
		b.pressed.connect(func():
			eq_sel = kk
			shop_result = ""
			show_screen("equipment"))
		sg.add_child(b)
	var h2 := _label(15, GOLD)
	h2.text = "2 · PICK A WEAPON"
	v.add_child(h2)
	var frow := HBoxContainer.new()
	frow.name = "ShopFilters"
	frow.add_theme_constant_override("separation", 3)
	v.add_child(frow)
	for f in [["all", "ALL"], ["blaster", "BLASTER"], ["gun", "CANNON"], ["pod", "MISSILE"]]:
		var fb := Button.new()
		fb.name = "Filter_" + f[0]
		fb.text = f[1]
		fb.custom_minimum_size = Vector2(0, 32)
		fb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fb.clip_text = true
		fb.add_theme_font_size_override("font_size", Data.ts(12))
		if eq_filter == f[0]:
			fb.add_theme_color_override("font_color", GOLD)
			fb.add_theme_stylebox_override("normal", _glass(true))
		var fid: String = f[0]
		fb.pressed.connect(func():
			eq_filter = fid
			show_screen("equipment"))
		frow.add_child(fb)
	var list := _eq_scroll(v, "EqBuy", true)
	list.add_theme_constant_override("separation", 4)
	var wing: bool = eq_sel >= 0 and eq_sel < 100
	var cards: Array = []
	for id in Data.NEXUS_BLASTERS: cards.append([id, "blaster"])
	for id in Data.WEAPON_ORDER:
		if not (id in Data.NEXUS_BLASTERS): cards.append([id, "gun"])
	if wing:
		for pid in Data.MOUNT_PODS: cards.append([pid, "pod"])   # (missile pods fit the wing slots only)
	for cd in cards:
		if eq_filter != "all" and eq_filter != cd[1]: continue
		list.add_child(_weapon_row(str(cd[0]), str(cd[1])))
	# 3 · the one button
	var kind := _card_kind(eq_card)
	var owned := _card_owned(eq_card, kind)
	var now_id: String = GS.core_item(eq_sel) if eq_sel in [-1, -5, -6] else (str(GS.mount_items()[eq_sel]) if wing else "")
	var act := HBoxContainer.new()
	act.name = "ShopActions"
	act.add_theme_constant_override("separation", 6)
	v.add_child(act)
	var main_b := Button.new()
	main_b.name = "ShopMain"
	main_b.custom_minimum_size = Vector2(0, 54)
	main_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main_b.size_flags_stretch_ratio = 2.2
	main_b.clip_text = true
	main_b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	main_b.add_theme_font_size_override("font_size", Data.ts(14))
	if eq_card == "":
		main_b.text = "PICK A WEAPON"
		main_b.disabled = true
	elif not owned:
		main_b.text = "BUY & EQUIP  ·  %d cr" % _card_price(eq_card, kind)
		main_b.disabled = GS.credits < _card_price(eq_card, kind)
		main_b.add_theme_color_override("font_color", Color(0.55, 1.0, 0.65))
	elif now_id == eq_card:
		main_b.text = "EQUIPPED ON %s" % _slot_name(eq_sel)
		main_b.disabled = true
	else:
		main_b.text = "EQUIP ON %s" % _slot_name(eq_sel)
		main_b.add_theme_color_override("font_color", CYAN)
	main_b.pressed.connect(func():
		var mid := eq_card
		shop_result = buy_and_equip(eq_card, kind) if not _card_owned(eq_card, kind) else _card_install(eq_card, kind)
		if _card_fitted(mid): _lock_in_sound(mid)
		show_screen("equipment"))
	act.add_child(main_b)
	if owned and eq_card in Data.NEXUS_BLASTERS:
		var u := Button.new()
		u.name = "Up_" + eq_card
		u.custom_minimum_size = Vector2(0, 54)
		u.add_theme_font_size_override("font_size", Data.ts(13))
		u.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		u.clip_text = true
		var lid: String = eq_card
		if GS.gun_level(lid) >= Data.BLASTER_LEVELS:
			u.text = "MAX MK"
			u.disabled = true
		else:
			u.text = "MK %s  %d cr" % [GS.roman(GS.gun_level(lid) + 1), GS.upgrade_cost(lid)]
			u.disabled = GS.credits < GS.upgrade_cost(lid)
		u.pressed.connect(func(): shop_result = GS.upgrade_gun(lid); show_screen("equipment"))
		act.add_child(u)
	if wing and now_id != "empty" and now_id != "":
		var rem := Button.new()
		rem.name = "ShopRemove"
		rem.text = "REMOVE"
		rem.custom_minimum_size = Vector2(0, 54)
		rem.add_theme_font_size_override("font_size", Data.ts(13))
		rem.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rem.clip_text = true
		rem.pressed.connect(func():
			shop_result = GS.fit_mount(eq_sel, "empty")
			show_screen("equipment"))
		act.add_child(rem)
	var res := _label(13, Color(0.8, 0.95, 1.0))
	res.name = "ShopResult"
	res.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	res.text = shop_result
	v.add_child(res)

## One weapon as a row: picture, name (Mk if owned), what it does, price or OWNED (and ON if it is on the picked slot).
## One weapon as a row (v13.308, owner: "the thumbnails need to be bigger, that section a lot better"): a lit
## accent edge in the weapon's colour, a big side-view picture in a dark frame, its name, what kind it is and what it
## does, and the price or OWNED. The picked one has a gold frame.
func _weapon_row(id: String, kind: String) -> Control:
	var d: Dictionary = Data.MOUNT_PODS[id] if kind == "pod" else Data.WEAPONS[id]
	var owned := _card_owned(id, kind)
	var accent: Color = d.get("color", Color(1.0, 0.65, 0.3)) as Color
	var b := Button.new()
	b.name = "Card_" + id
	b.custom_minimum_size = Vector2(0, Data.SHOP_ROW_H)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.clip_contents = true
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.08, 0.14, 0.92) if eq_card != id else Color(0.08, 0.13, 0.2, 0.96)
	sb.border_color = GOLD if eq_card == id else Color(accent, 0.75)
	sb.set_border_width_all(3 if eq_card == id else 1)
	sb.border_width_left = 6
	sb.set_corner_radius_all(8)
	for stn in ["normal", "hover", "pressed", "focus"]: b.add_theme_stylebox_override(stn, sb)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 10
	row.offset_right = -12
	row.offset_top = 6
	row.offset_bottom = -6
	row.add_theme_constant_override("separation", 12)
	b.add_child(row)
	var frame := PanelContainer.new()
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.custom_minimum_size = Vector2(Data.SHOP_PIC_W, 0)
	var fs := StyleBoxFlat.new()
	fs.bg_color = Color(0.0, 0.02, 0.05, 0.85)
	fs.border_color = Color(accent, 0.35)
	fs.set_border_width_all(1)
	fs.set_corner_radius_all(6)
	frame.add_theme_stylebox_override("panel", fs)
	row.add_child(frame)
	var pic := TextureRect.new()
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED   # (the square side view cropped to the wide frame: the gun fills it)
	pic.name = "Pic"
	pic.clip_contents = true
	_weapon_pic(id, pic)
	frame.add_child(pic)
	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 2)
	row.add_child(col)
	var nm: String = str(d.get("short", d["name"]))
	if kind in ["blaster", "gun"] and owned: nm += " Mk %s" % GS.roman(GS.gun_level(id))
	var tag: String = {"blaster": "BLASTER", "gun": "CANNON", "pod": "MISSILE"}.get(kind, "")
	if kind == "gun" and bool(d.get("heavy", false)): tag = "HEAVY CANNON"
	var line2 := ""
	match kind:
		"blaster":
			var sh := int(round(float(d["shield"]) * 100.0))
			line2 = "%d%% shield · %d%% hull" % [sh, 100 - sh]
		"gun": line2 = "dmg %d · %.1f shots/s · range %d" % [int(round(GS.gun_damage(id))), float(d["rate"]), int(d.get("range", 0))]
		"pod": line2 = "+%d missiles · +%d locks" % [int(d["ammo"]), int(d["locks"])]
	for ln in [[nm.to_upper(), 16, GOLD if owned else Color(1, 1, 1)], [tag, 11, accent.lightened(0.3)], [line2, 13, Color(0.72, 0.88, 1.0)]]:
		var l := Label.new()
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.text = ln[0]
		l.clip_text = true
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		l.add_theme_font_size_override("font_size", Data.ts(int(ln[1])))
		l.add_theme_color_override("font_color", ln[2])
		col.add_child(l)
	var pr := Label.new()
	pr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pr.text = "OWNED" if owned else "%s cr" % _thousands(int(d["price"]))
	pr.add_theme_font_size_override("font_size", Data.ts(15))
	pr.add_theme_color_override("font_color", GOLD if owned else Color(1.0, 0.82, 0.4))
	row.add_child(pr)
	b.pressed.connect(func():
		eq_card = id
		shop_result = ""
		Sfx.play("comm_open", -10.0, 1.3)   # v13.291: trying it on (a hologram on the slot)
		show_screen("equipment"))
	return b

## v13.308: the picked weapon, big, over the list: its picture across a wide dark frame, its name, kind and price.
func _weapon_detail(id: String) -> Control:
	var d: Dictionary = Data.WEAPONS.get(id, Data.MOUNT_PODS.get(id, {}))
	var accent: Color = d.get("color", Color(1.0, 0.65, 0.3)) as Color
	var card := PanelContainer.new()
	card.name = "ShopDetail"
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.0, 0.03, 0.07, 0.9)
	sb.border_color = Color(accent, 0.8)
	sb.set_border_width_all(1)
	sb.border_width_bottom = 3
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(8)
	card.add_theme_stylebox_override("panel", sb)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	card.add_child(h)
	var pic := TextureRect.new()
	pic.name = "DetailPic"
	pic.custom_minimum_size = Vector2(Data.SHOP_DETAIL_PIC.x, Data.SHOP_DETAIL_PIC.y)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	pic.clip_contents = true
	_weapon_pic(id, pic)
	h.add_child(pic)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_child(v)
	var n := _label(19, Color.WHITE)
	n.text = str(d.get("name", id)).to_upper()
	n.clip_text = true
	v.add_child(n)
	var info := _label(13, Color(0.72, 0.88, 1.0))
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if Data.WEAPONS.has(id): info.text = "Damage %d  ·  %.1f shots/s  ·  range %d" % [int(round(GS.gun_damage(id))), float(d.get("rate", 0.0)), int(d.get("range", 0))]
	else: info.text = "+%d missiles  ·  +%d locks" % [int(d.get("ammo", 0)), int(d.get("locks", 0))]
	v.add_child(info)
	var pr := _label(16, GOLD)
	pr.text = "OWNED" if _card_owned(id, _card_kind(id)) else "%s cr" % _thousands(int(d.get("price", 0)))
	v.add_child(pr)
	return card

func _shop_panel(shop: VBoxContainer) -> void:
	var st := _label(16, GOLD)
	st.name = "ShopTitle"
	st.text = {"weapon": "WEAPON SHOP", "module": "EQUIPMENT  ·  ABILITY MODULES", "ammo": "REPAIR & AMMO", "hangar": ""}[eq_tab]
	shop.add_child(st)
	var tgt := _label(12, CYAN)
	tgt.name = "ShopTarget"
	tgt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tgt.text = "SLOT: %s  ·  %s" % [_slot_name(eq_sel), _slot_now(eq_sel)]
	shop.add_child(tgt)
	if room_view.visible and eq_tab == "weapon": _slot_picker(shop)   # v11.59: no ship in the room: pick the slot here
	var va := _eq_scroll(shop, "EqAmmo", eq_tab == "ammo")   # (built every time; shown on its tab)
	_ammo_panel(va)
	if true:
		var frow := HBoxContainer.new()
		frow.name = "ShopFilters"
		frow.visible = eq_tab == "weapon"
		frow.add_theme_constant_override("separation", 3)
		shop.add_child(frow)
		for f in [["all", "ALL"], ["blaster", "BLASTER"], ["gun", "CANNON"], ["pod", "MISSILE"]]:
			var b := Button.new()
			b.name = "Filter_" + f[0]
			b.text = f[1]
			b.custom_minimum_size = Vector2(0, 34)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.clip_text = true
			b.add_theme_font_size_override("font_size", Data.ts(12))
			if eq_filter == f[0]: b.add_theme_color_override("font_color", GOLD)
			var fid: String = f[0]
			b.pressed.connect(func():
				eq_filter = fid
				show_screen("equipment"))
			frow.add_child(b)
	if eq_tab == "weapon" and (Data.WEAPONS.has(eq_card) or Data.MOUNT_PODS.has(eq_card)): shop.add_child(_weapon_detail(eq_card))   # v13.308
	var vb := _eq_scroll(shop, "EqBuy", eq_tab in ["weapon", "module"])
	var grid := GridContainer.new()
	grid.name = "ShopGrid"
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 5)
	grid.add_theme_constant_override("v_separation", 5)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_child(grid)
	var cards: Array = []
	for id in Data.NEXUS_BLASTERS: cards.append([id, "blaster"])
	for id in Data.WEAPON_ORDER:
		if not (id in Data.NEXUS_BLASTERS): cards.append([id, "gun"])
	for pid in Data.MOUNT_PODS: cards.append([pid, "pod"])
	for mid2 in Data.MODULE_ORDER: cards.append([mid2, "module"])
	if eq_tab == "weapon": grid.columns = 1   # v13.297 (owner: "thumbnails; scroll up and down all the weapons"): one row each, picture first
	for cd in cards:
		var c: Control = _weapon_row(cd[0], cd[1]) if eq_tab == "weapon" and cd[1] != "module" else _card(cd[0], cd[1])
		c.visible = (cd[1] == "module") if eq_tab == "module" else (cd[1] != "module" and (eq_filter == "all" or eq_filter == cd[1]))
		grid.add_child(c)
	# v13.97 (owner: Armored Core): NOW vs PICKED, green where the pick is better, red where worse
	if eq_tab == "weapon" and Data.WEAPONS.has(eq_card) and eq_sel > -9 and eq_sel < 100:
		var cur_id: String = GS.core_item(eq_sel) if eq_sel < 0 else str(GS.mount_items()[eq_sel]) if eq_sel < (GS.mount_items() as Array).size() else ""
		var cw: Dictionary = Data.WEAPONS.get(cur_id, {})
		var nw: Dictionary = Data.WEAPONS[eq_card]
		var cmp := GridContainer.new()   # v13.297: compact (NOW -> PICKED in one cell each) so the list gets the room
		cmp.name = "ShopCompare"
		cmp.columns = 4
		cmp.add_theme_constant_override("h_separation", 10)
		cmp.add_theme_constant_override("v_separation", 0)
		shop.add_child(cmp)
		var stats := [["DAMAGE", "damage"], ["RATE", "rate"], ["RANGE", "range"], ["DPS", "dps"]]
		for sx in stats:
			var hl := _label(11, Color(0.75, 0.85, 1.0))
			hl.text = sx[0]
			hl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			cmp.add_child(hl)
		for sx in stats:
			var a0: float = float(cw.get("damage", 0.0)) * float(cw.get("rate", 0.0)) if sx[1] == "dps" else float(cw.get(sx[1], 0.0))
			var b0: float = float(nw.get("damage", 0.0)) * float(nw.get("rate", 0.0)) if sx[1] == "dps" else float(nw.get(sx[1], 0.0))
			var col := Color(0.55, 1.0, 0.6) if b0 > a0 + 0.01 else (Color(1.0, 0.45, 0.4) if b0 < a0 - 0.01 else Color(0.85, 0.9, 1.0))
			var cl := _label(13, col)
			var dlt := b0 - a0
			cl.text = "%s > %s  %s" % [("%.0f" % a0) if cw.size() > 0 else "-", "%.0f" % b0, ("+%.0f" % dlt) if dlt > 0.01 else (("%.0f" % dlt) if dlt < -0.01 else "same")]   # v13.308: plain text (the font has no arrows: they showed as boxes)
			cmp.add_child(cl)
	# BUY / INSTALL
	var act := HBoxContainer.new()
	act.name = "ShopActions"
	act.visible = eq_tab != "ammo"
	act.add_theme_constant_override("separation", 6)
	shop.add_child(act)
	var kind := _card_kind(eq_card)
	var owned := _card_owned(eq_card, kind)
	var buy := Button.new()
	buy.name = "ShopBuy"
	buy.text = "BUY" if eq_card == "" or not owned else "OWNED"
	buy.custom_minimum_size = Vector2(0, 50)
	buy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	buy.disabled = eq_card == "" or owned or GS.credits < _card_price(eq_card, kind)
	buy.add_theme_color_override("font_color", Color(1.0, 0.78, 0.3))
	for ab in [buy]: ab.clip_text = true
	buy.pressed.connect(func():
		status.text = _card_buy(eq_card, kind)
		show_screen("equipment"))
	act.add_child(buy)
	if owned and eq_card in Data.NEXUS_BLASTERS:
		var u := Button.new()
		u.name = "Up_" + eq_card
		u.custom_minimum_size = Vector2(0, 50)
		u.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		u.clip_text = true
		var lid: String = eq_card
		if GS.gun_level(lid) >= Data.BLASTER_LEVELS: u.text = "MAX MK %s" % GS.roman(Data.BLASTER_LEVELS); u.disabled = true
		else: u.text = "MK %s  %d cr" % [GS.roman(GS.gun_level(lid) + 1), GS.upgrade_cost(lid)]; u.disabled = GS.credits < GS.upgrade_cost(lid)
		u.pressed.connect(func(): status.text = GS.upgrade_gun(lid); show_screen("equipment"))
		act.add_child(u)
	if eq_card != "" and not owned and kind != "":   # v11.59 (owner): buy and fit it in one go
		var be := Button.new()
		be.name = "ShopBuyEquip"
		be.text = "BUY+FIT"
		be.custom_minimum_size = Vector2(0, 50)
		be.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		be.clip_text = true
		be.disabled = GS.credits < _card_price(eq_card, kind)
		be.add_theme_color_override("font_color", Color(0.55, 1.0, 0.65))
		be.pressed.connect(func():
			var bid := eq_card
			status.text = buy_and_equip(eq_card, kind)
			if _card_fitted(bid): _lock_in_sound(bid)
			show_screen("equipment"))
		act.add_child(be)
	var inst := Button.new()
	inst.name = "ShopInstall"
	inst.text = "INSTALL"
	inst.custom_minimum_size = Vector2(0, 50)
	inst.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inst.disabled = eq_card == "" or not owned
	inst.add_theme_color_override("font_color", CYAN)
	inst.clip_text = true
	inst.pressed.connect(func():
		var iid := eq_card
		status.text = _card_install(eq_card, kind)
		if _card_fitted(iid): _lock_in_sound(iid)
		show_screen("equipment"))
	act.add_child(inst)
	var rem := Button.new()
	rem.name = "ShopRemove"
	rem.text = "REMOVE"
	rem.custom_minimum_size = Vector2(0, 50)
	rem.clip_text = true
	rem.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rem.disabled = not ((eq_sel >= 0 and eq_sel < 100 and str(GS.mount_items()[eq_sel]) != "empty") or (eq_sel >= 100 and GS.module_items()[eq_sel - 100] != ""))
	rem.pressed.connect(func():
		status.text = GS.fit_module(eq_sel - 100, "") if eq_sel >= 100 else GS.fit_mount(eq_sel, "empty")
		show_screen("equipment"))
	act.add_child(rem)

## v13.291: a weapon you're only trying on shows as a see-through cyan hologram.
static var _holo_mat: StandardMaterial3D
func _hologram(n: Node) -> void:
	if _holo_mat == null:
		_holo_mat = StandardMaterial3D.new()
		_holo_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_holo_mat.albedo_color = Color(0.35, 0.9, 1.0, 0.45)
		_holo_mat.emission_enabled = true
		_holo_mat.emission = Color(0.3, 0.85, 1.0)
		_holo_mat.emission_energy_multiplier = 1.6
		_holo_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_holo_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	for mi in n.find_children("*", "MeshInstance3D", true, false): (mi as MeshInstance3D).material_override = _holo_mat
	if n is MeshInstance3D: (n as MeshInstance3D).material_override = _holo_mat

## Is this weapon on the picked slot now?
func _card_fitted(id: String) -> bool:
	if eq_sel < 0 and eq_sel > -9 and not (eq_sel in [-2, -3, -4]): return GS.core_item(eq_sel) == id
	if eq_sel >= 0 and eq_sel < GS.mount_items().size(): return str(GS.mount_items()[eq_sel]) == id
	return false

## v13.291 (owner: "when you buy and equip it locks it in, and you hear a sound"): a lock-in clank, then the gun itself.
var equip_sounds := 0   # (tests)
func _lock_in_sound(id: String) -> void:
	equip_sounds += 1
	Sfx.play("transform", -3.0, 1.5)
	var fire := "laser"
	if id.begins_with("nx_") and Sfx.streams.has("blaster_" + id.substr(3)): fire = "blaster_" + id.substr(3)
	elif Data.MOUNT_PODS.has(id): fire = "missile"
	get_tree().create_timer(0.25).timeout.connect(func(): Sfx.play(fire, -4.0))

## v11.59: buy the picked card and put it straight on the picked slot (or the first slot it fits).
func buy_and_equip(id: String, kind: String) -> String:
	if _card_owned(id, kind): return _card_install(id, kind)
	# v11.61: buying a gun used to put it on every gun slot; BUY & EQUIP puts it on the picked slot only
	var keep := {"weapon_id": GS.weapon_id, "mounts": (GS.mounts as Array).duplicate(true), "core_gun": GS.core_gun, "core_gun2": GS.core_gun2, "core_gun3": GS.core_gun3}
	var a := _card_buy(id, kind)
	if not _card_owned(id, kind): return a
	if kind in ["blaster", "gun"]:
		GS.weapon_id = keep["weapon_id"]
		GS.mounts = keep["mounts"]
		GS.core_gun = keep["core_gun"]
		GS.core_gun2 = keep["core_gun2"]
		GS.core_gun3 = keep["core_gun3"]
	var b := _card_install(id, kind)
	return "Bought %s.  %s" % [str((Data.MOUNT_PODS[id] if kind == "pod" else Data.WEAPONS[id])["name"]), b]

## v11.59 (owner: "buy weapons, select, equip and combine-equip right away, from a side panel"): the ship's slots as
## buttons (no ship in the weapons room): tap one, then a card, then INSTALL or BUY & EQUIP.
func _slot_picker(v: VBoxContainer) -> void:
	var cap := _label(12, CYAN)
	cap.text = "YOUR SLOTS  ·  tap one, then a weapon"
	v.add_child(cap)
	var grid := GridContainer.new()
	grid.name = "SlotPicker"
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 4)
	v.add_child(grid)
	var keys: Array = (GS.level_def()["uv"] as Dictionary).keys()
	keys.sort()
	for k in keys:
		var b := Button.new()
		b.name = "Slot_%d" % int(k)
		b.text = "%s\n%s" % [_slot_name(int(k)), _slot_now(int(k))]
		b.clip_text = true
		b.custom_minimum_size = Vector2(0, 46)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", Data.ts(11))
		if eq_sel == int(k): b.add_theme_color_override("font_color", GOLD)
		var kk: int = int(k)
		b.pressed.connect(func():
			eq_sel = kk
			show_screen("equipment"))
		grid.add_child(b)

## v11.59 (owner): SHIP VIEWER from the hangar: your ship (or mech) alone on a solid magenta / green screen; drag to
## turn any way, pinch / scroll to zoom; CLOSE goes back to the hangar.
func open_ship_viewer() -> StationViewer:
	var sv := open_station_viewer()
	await get_tree().process_frame
	var m: Node3D
	if _eq_mech():
		var k: Dictionary = GS.mech_keys()
		m = ShipFactory.build_mech(str(k["core"]), str(k["arms"]), str(k["legs"]), str(k.get("head", "")))
	else: m = ShipFactory.build(Data.SHIPS[GS.ship_id]["model"], true)
	sv.key_screens([StationViewer.KEY_MAGENTA, StationViewer.KEY_GREEN], ["MAGENTA", "GREEN SCREEN"])
	sv.show_model(m, str(Data.SHIPS[GS.ship_id]["name"]).to_upper() if not _eq_mech() else "YOUR MECH")
	return sv

func _slot_name(k: int) -> String:
	if k >= 100: return "MODULE %d" % (k - 99)
	return str(SLOT_LABEL.get(k, "?"))
func _slot_now(k: int) -> String:
	if k >= 100:
		var m: String = GS.module_items()[k - 100]
		return Data.MODULES[m]["name"] if m != "" else "empty"
	match k:
		-2: return "%d / %d light missiles" % [GS.missiles, GS.max_missiles()]
		-3: return "%d / %d super missiles" % [GS.heavy_missiles, GS.max_heavy()]
		-4: return "%d / %d mines" % [GS.mines, GS.max_mines()]
		-1, -5, -6: return _item_name(GS.core_item(k))
	return _item_name(str(GS.mount_items()[k]))

var eq_card := ""      # v1.9y: the shop card picked (BUY / INSTALL act on it)
## v1.9y: one card in the shop grid: colour or icon, name, price and type. Tap = pick it; BUY / INSTALL below.
func _card(id: String, kind: String) -> Control:
	var d: Dictionary = Data.MODULES[id] if kind == "module" else (Data.MOUNT_PODS[id] if kind == "pod" else Data.WEAPONS[id])
	var owned := _card_owned(id, kind)
	var b := Button.new()
	b.name = "Card_" + id
	b.custom_minimum_size = Vector2(100, 84)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.clip_text = true
	b.add_theme_font_size_override("font_size", Data.ts(12))
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.expand_icon = true
	b.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var tag: String = {"blaster": "BLASTER", "gun": "CANNON", "pod": "MISSILE", "module": "MODULE"}[kind]
	if kind == "gun" and d.get("heavy", false): tag = "HEAVY"
	var line2 := ""
	match kind:
		"blaster":
			var sh := int(round(float(d["shield"]) * 100.0))
			line2 = "%d%% shield / %d%% hull" % [sh, 100 - sh]
		"gun": line2 = "dmg %d  ·  %.1f/s" % [int(round(GS.gun_damage(id))), float(d["rate"])]
		"pod": line2 = "+%d missiles · +%d locks" % [int(d["ammo"]), int(d["locks"])]
		"module": line2 = str(d["desc"])
	var nm: String = str(d.get("short", d["name"])) if kind != "module" else str(d["name"])
	if kind in ["blaster", "gun"] and owned: nm += " Mk %s" % GS.roman(GS.gun_level(id))
	# v2.2 (owner's concept): the weapon's picture on top, then name, what it does, price and type
	b.text = ""
	b.custom_minimum_size = Vector2(100, 154 if kind != "module" else 100)
	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	col.offset_left = 10
	col.offset_right = -6
	col.offset_top = 4
	col.offset_bottom = -4
	col.add_theme_constant_override("separation", 0)
	b.add_child(col)
	var pic := TextureRect.new()
	pic.name = "Pic"
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.custom_minimum_size = Vector2(0, 84 if kind != "module" else 40)
	if kind == "module":
		var ipath: String = str(d["icon"])
		if ipath != "" and ResourceLoader.exists(ipath): pic.texture = load(ipath)
	else: _weapon_pic(id, pic)
	col.add_child(pic)
	for ln in [[nm.to_upper(), 12, Color(1, 1, 1) if not owned else GOLD], [line2, 10, Color(0.7, 0.88, 1.0)],
			["%s  ·  %s" % ["OWNED" if owned else "%d cr" % int(d["price"]), tag], 10, GOLD if owned else Color(1.0, 0.82, 0.4)]]:
		var l := Label.new()
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.text = ln[0]
		l.clip_text = true
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		l.add_theme_font_size_override("font_size", Data.ts(ln[1]))
		l.add_theme_color_override("font_color", ln[2])
		col.add_child(l)
	var accent: Color = (d.get("color", Color(1.0, 0.65, 0.3)) as Color) if kind != "module" else CYAN
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.09, 0.15, 0.92)
	sb.border_color = GOLD if id == eq_card else Color(accent, 0.7)
	sb.set_border_width_all(3 if id == eq_card else 1)
	sb.border_width_left = 6
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 12
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	for stn in ["normal", "hover", "pressed", "focus"]: b.add_theme_stylebox_override(stn, sb)
	b.add_theme_color_override("font_color", Color(1, 1, 1) if not owned else GOLD)
	b.pressed.connect(func():
		eq_card = id
		show_screen("equipment"))
	return b

func _card_kind(id: String) -> String:
	if id == "": return ""
	if Data.MODULES.has(id): return "module"
	if Data.MOUNT_PODS.has(id): return "pod"
	return "blaster" if id in Data.NEXUS_BLASTERS else "gun"
func _card_owned(id: String, kind: String) -> bool:
	if id == "": return false
	return (id in GS.owned_modules) if kind == "module" else (id in GS.owned_weapons)
func _card_price(id: String, kind: String) -> int:
	if id == "": return 0
	return int((Data.MODULES[id] if kind == "module" else (Data.MOUNT_PODS[id] if kind == "pod" else Data.WEAPONS[id]))["price"])
func _card_buy(id: String, kind: String) -> String:
	match kind:
		"module": return GS.buy_module(id)
		"pod": return GS.buy_pod(id)
		"": return "Pick something in the shop first."
	return GS.buy_weapon(id)   # (a bought gun goes on every gun slot it fits, as before; INSTALL puts it on one slot)
## Put the picked card in the picked slot.
func _card_install(id: String, kind: String) -> String:
	if id == "": return "Pick something in the shop first."
	if not _card_owned(id, kind): return "Buy it first."
	match kind:
		"module":
			var slot: int = eq_sel - 100 if eq_sel >= 100 else GS.module_items().find("")
			if slot < 0: return "Tap a module slot first (all are full)."
			return GS.fit_module(slot, id)
		"pod":
			if eq_sel >= 0 and eq_sel < 100: return GS.fit_mount(eq_sel, id)
			return "Missile pods go on a wing slot: tap one on the ship."
	if eq_sel in [-1, -5, -6]: return GS.fit_core(id, eq_sel)
	if eq_sel >= 0 and eq_sel < 100: return GS.fit_mount(eq_sel, id)
	return "Guns go on a gun or wing slot: tap one on the ship."

func _ammo_panel(va: VBoxContainer) -> void:
	# v1.4n: one tap each, right at the top
	var quick := HBoxContainer.new()
	quick.add_theme_constant_override("separation", 14)
	var rcost := GS.restock_cost()
	var rs := Button.new()
	rs.name = "RestockAll"
	rs.custom_minimum_size = Vector2(0, 64)
	rs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rs.text = "RESTOCK ALL  ·  %d cr" % rcost if rcost > 0 else "RESTOCK ALL  ·  FULL"
	rs.disabled = rcost <= 0
	rs.pressed.connect(func(): status.text = GS.restock_all(); show_screen("equipment"))
	quick.add_child(rs)
	var rp := Button.new()
	rp.name = "RepairNow"
	rp.custom_minimum_size = Vector2(0, 64)
	rp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rp.text = "REPAIR  ·  FREE" if GS.needs_repair() else "REPAIR  ·  HULL OK"
	rp.disabled = not GS.needs_repair()
	rp.pressed.connect(func(): status.text = GS.repair_all(); show_screen("equipment"))
	quick.add_child(rp)
	va.add_child(quick)
	var qcap := _label(15, Color(0.8, 0.88, 0.95))
	qcap.text = "Missiles %d/%d  ·  Heavy %d/%d  ·  Mines %d/%d  ·  Hull %d/%d" % [GS.missiles, GS.max_missiles(), GS.heavy_missiles, GS.max_heavy(), GS.mines, GS.max_mines(), int(GS.hull), int(GS.max_hull())]
	va.add_child(qcap)
	var sep := HSeparator.new()
	va.add_child(sep)
	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 14)
	var ml := _label(18, Color(1, 1, 1))
	ml.text = "Light missiles   ·   %d/%d loaded   ·   %d cr each   ·   30%% of target hull" % [GS.missiles, GS.max_missiles(), Data.MISSILE_PRICE]
	ml.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row2.add_child(ml)
	for n in [1, 99]:
		var b2 := Button.new()
		b2.text = "+1" if n == 1 else "FILL"
		b2.name = "Missile_" + str(n)
		b2.custom_minimum_size = Vector2(110, 54)
		b2.disabled = GS.missiles >= GS.max_missiles()
		b2.pressed.connect(func(): status.text = GS.buy_missiles(n); show_screen("equipment"))
		row2.add_child(b2)
	va.add_child(row2)
	for rid in Data.RACK_ORDER:   # Job M: missile racks for the LIGHT slot
		var rk: Dictionary = Data.MISSILE_RACKS[rid]
		var rr := HBoxContainer.new()
		rr.add_theme_constant_override("separation", 14)
		var rl := _label(18, Color(1, 1, 1))
		rl.text = "%s   ·   %d locks   ·   %d%% damage each" % [rk["name"], int(rk["locks"]), int(float(rk["damage"]) * 100.0)]
		rl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rr.add_child(rl)
		var rb := Button.new()
		rb.name = "Rack_" + rid
		rb.custom_minimum_size = Vector2(234, 54)
		if rid == GS.rack: rb.text = "FITTED"; rb.disabled = true
		elif rid in GS.owned_racks: rb.text = "FIT"
		else: rb.text = "BUY  %d cr" % int(rk["price"]); rb.disabled = GS.credits < int(rk["price"])
		rb.pressed.connect(func(): status.text = GS.buy_rack(rid); show_screen("equipment"))
		rr.add_child(rb)
		va.add_child(rr)
	var rowh := HBoxContainer.new()
	rowh.add_theme_constant_override("separation", 14)
	var hl := _label(18, Color(1, 1, 1))
	hl.text = "Heavy missiles   ·   %d/%d loaded   ·   %d cr each   ·   one lock, %d%% of target hull" % [GS.heavy_missiles, GS.max_heavy(), Data.HEAVY_MISSILE_PRICE, int(Data.HEAVY_MISSILE_HULL_FRAC * 100.0)]
	hl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rowh.add_child(hl)
	for n in [1, 99]:
		var bh := Button.new()
		bh.text = "+1" if n == 1 else "FILL"
		bh.name = "Heavy_" + str(n)
		bh.custom_minimum_size = Vector2(110, 54)
		bh.disabled = GS.heavy_missiles >= GS.max_heavy()
		bh.pressed.connect(func(): status.text = GS.buy_heavy(n); show_screen("equipment"))
		rowh.add_child(bh)
	va.add_child(rowh)
	var row3 := HBoxContainer.new()
	row3.add_theme_constant_override("separation", 14)
	var nl := _label(18, Color(1, 1, 1))
	nl.text = "Proximity mines   ·   %d/%d loaded   ·   %d cr each   ·   as strong as a super missile" % [GS.mines, GS.max_mines(), Data.MINE_PRICE]
	nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row3.add_child(nl)
	var bk := Button.new()   # v1.5x: two kinds of mine; this switches which one you drop
	bk.name = "MineKind"
	bk.text = "MAGNETIC" if GS.mine_kind == "magnetic" else "BLAST"
	bk.tooltip_text = "Blast: a big explosion. Magnetic: the same blast, and it pulls the ships it hits in and holds them stuck for a few seconds. Tap to switch."
	bk.custom_minimum_size = Vector2(150, 54)
	bk.pressed.connect(func():
		GS.mine_kind = "blast" if GS.mine_kind == "magnetic" else "magnetic"
		status.text = "Mines: %s." % ("magnetic (pull in and hold)" if GS.mine_kind == "magnetic" else "blast")
		show_screen("equipment"))
	row3.add_child(bk)
	for n in [1, 99]:
		var b3 := Button.new()
		b3.text = "+1" if n == 1 else "FILL"
		b3.name = "Mine_" + str(n)
		b3.custom_minimum_size = Vector2(110, 54)
		b3.disabled = GS.mines >= GS.max_mines()
		b3.pressed.connect(func(): status.text = GS.buy_mines(n); show_screen("equipment"))
		row3.add_child(b3)
	va.add_child(row3)
	_wrap_rows(va)

var eq_filter := "all"   # v1.9x: the weapon shop's filter

## v1.9y: SHIP SPECS along the bottom (the concept's strip): the level silhouette, bars, and the big numbers.
func _spec_bar(parent: Control) -> void:
	var row := HBoxContainer.new()
	row.name = "FrameSpec"
	row.add_theme_constant_override("separation", 10)
	parent.add_child(row)
	var ic := TextureRect.new()
	ic.custom_minimum_size = Vector2(56, 56)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var ap: String = GS.level_def()["mech_icon" if _eq_mech() else "icon"]
	if ResourceLoader.exists(ap): ic.texture = load(ap)
	row.add_child(ic)
	var bars := VBoxContainer.new()
	bars.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bars.add_theme_constant_override("separation", 1)
	row.add_child(bars)
	var t0 := _label(12, CYAN)
	t0.text = "SHIP SPECS  (LV %d %s)" % [GS.ship_level(), str(GS.level_def()["name"]).to_upper()]
	bars.add_child(t0)
	var sp: Dictionary = GS.ship()
	var g2 := GridContainer.new()
	g2.columns = 2
	g2.add_theme_constant_override("h_separation", 14)
	bars.add_child(g2)
	for it in [["HULL", GS.max_hull(), 500.0], ["SHIELD", GS.max_shield(), 260.0], ["SPEED", float(sp["speed"]), 60.0], ["MANEUVER", float(sp["turn"]) * (1.0 + GS.mod("turn")) * 50.0, 100.0]]:
		var h := HBoxContainer.new()
		h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var l := _label(11, Color(0.8, 0.9, 1.0))
		l.text = "%s %d" % [it[0], int(it[1])]
		l.custom_minimum_size = Vector2(92, 0)
		h.add_child(l)
		var pb := ProgressBar.new()
		pb.show_percentage = false
		pb.max_value = float(it[2])
		pb.value = minf(float(it[1]), float(it[2]))
		pb.custom_minimum_size = Vector2(60, 10)
		pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var fsb := StyleBoxFlat.new()
		fsb.bg_color = CYAN
		pb.add_theme_stylebox_override("fill", fsb)
		h.add_child(pb)
		g2.add_child(h)
	var fire := 0.0
	for k in GS.core_slots(): fire += GS.gun_damage(GS.core_item(k)) * float(Data.WEAPONS[GS.core_item(k)]["rate"])
	for it in GS.mount_items():
		if Data.WEAPONS.has(it): fire += GS.gun_damage(it) * float(Data.WEAPONS[it]["rate"])
	for nb in [["FIREPOWER", "%d/s" % int(fire)], ["DEFENSE", "%d" % int(GS.max_hull() + GS.max_shield())], ["MISSILES", "%d+%d" % [GS.max_missiles(), GS.max_heavy()]], ["MINES", "%d" % GS.max_mines()]]:
		var cbox := VBoxContainer.new()
		cbox.add_theme_constant_override("separation", 0)
		var a1 := _label(10, Color(0.7, 0.85, 1.0))
		a1.text = nb[0]
		cbox.add_child(a1)
		var a2 := _label(17, GOLD)
		a2.text = nb[1]
		cbox.add_child(a2)
		row.add_child(cbox)
	var nums := _label(1, GOLD)   # (kept for the checks: the same numbers in one line)
	nums.name = "SpecNumbers"
	nums.visible = false
	nums.text = "FIREPOWER %d/s" % int(fire)
	row.add_child(nums)

## v1.9u: one gun in the shop: colour chip, name and Mk, what it does, BUY / EQUIP, and UPGRADE for the Nexus blasters.
func _gun_row(id: String, nexus: bool) -> Control:
	var w: Dictionary = Data.WEAPONS[id]
	var row := HBoxContainer.new()
	row.name = "Gun_" + id
	row.add_theme_constant_override("separation", 10)
	var chip := ColorRect.new()
	chip.color = w["color"]
	chip.custom_minimum_size = Vector2(14, 40)
	row.add_child(chip)
	var owned: bool = id in GS.owned_weapons
	var l := _label(17, Color(1, 1, 1) if id != GS.weapon_id else GOLD)
	var mk: String = ("  Mk %s" % GS.roman(GS.gun_level(id))) if owned else ""
	if nexus:
		var sh := int(round(float(w["shield"]) * 100.0))
		l.text = "%s%s   ·   %d%% shield / %d%% hull   ·   dmg %d" % [w["name"], mk, sh, 100 - sh, int(round(GS.gun_damage(id)))]
	else:
		l.text = "%s%s   ·   dmg %d   ·   %.1f/s   ·   range %dm" % [w["name"], mk, int(round(GS.gun_damage(id))), w["rate"], w["range"]]
		if w.get("heavy", false): l.text += "   ·   HEAVY (shoulders)"
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	var b := Button.new()
	b.custom_minimum_size = Vector2(170, 54)
	b.name = "Buy_" + id
	if id == GS.weapon_id: b.text = "EQUIPPED"; b.disabled = true
	elif owned: b.text = "EQUIP"
	else: b.text = "BUY  %d cr" % w["price"]; b.disabled = GS.credits < int(w["price"])
	b.pressed.connect(func(): status.text = GS.buy_weapon(id); show_screen("equipment"))
	row.add_child(b)
	if nexus and owned:
		var u := Button.new()
		u.name = "Up_" + id
		u.custom_minimum_size = Vector2(170, 54)
		if GS.gun_level(id) >= Data.BLASTER_LEVELS: u.text = "MAX MK %s" % GS.roman(Data.BLASTER_LEVELS); u.disabled = true
		else: u.text = "MK %s  %d cr" % [GS.roman(GS.gun_level(id) + 1), GS.upgrade_cost(id)]; u.disabled = GS.credits < GS.upgrade_cost(id)
		u.pressed.connect(func(): status.text = GS.upgrade_gun(id); show_screen("equipment"))
		row.add_child(u)
	return row

func _item_name(it: String) -> String:
	if it == "empty" or it == "": return "empty"
	var d: Dictionary = Data.WEAPONS.get(it, Data.MOUNT_PODS.get(it, {}))
	var mk: String = ("  Mk %s" % GS.roman(GS.gun_level(it))) if Data.WEAPONS.has(it) and str(Data.WEAPONS[it]["name"]).find(" Mk ") < 0 else ""
	return str(d.get("name", it)) + mk

## v1.9u (owner): YOUR SHIP on a turntable (turn it by dragging; it never flips over), what it carries on each mount,
## and a small outline of it with a dot per mount: tap a dot to fit that mount.
var eq_sel := -1          # the mount being fitted: -1 = the core, 0-3 = the wing mounts
var eq_yaw := 0.0
func _loadout_panel(split: Control) -> void:
	var col := VBoxContainer.new()
	col.name = "LoadoutPanel"
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 6)
	split.add_child(col)
	var items: Array = GS.mount_items()
	var core_n: int = GS.core_slots().size() + 3   # front guns + the three bays
	var wing_used := 0
	for i in 6:
		if GS.mount_open(i) and items[i] != "empty": wing_used += 1
	var t1 := _label(16, GOLD)
	t1.name = "LoadoutShip"
	var lv: Dictionary = GS.level_def()
	t1.text = "%s  ·  LEVEL %d %s\nCORE %d  ·  %s %d/%d  ·  MODULES %d" % [str(GS.ship()["name"]).to_upper(), GS.ship_level(), str(lv["mech_name"] if _eq_mech() else lv["name"]).to_upper(),
		core_n, "ARMS" if _eq_mech() else "WINGS", wing_used, GS.wing_slots(), GS.module_slots()]
	col.add_child(t1)
	var mm := Control.new()
	mm.name = "MountMap"
	mm.custom_minimum_size = Vector2(220, 220)
	mm.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mm.mouse_filter = Control.MOUSE_FILTER_STOP
	col.add_child(mm)
	mm.draw.connect(func(): _draw_mount_map(mm))
	mm.gui_input.connect(func(e: InputEvent):
		var tap := (e is InputEventScreenTouch and not (e as InputEventScreenTouch).pressed) or (e is InputEventMouseButton and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT and not (e as InputEventMouseButton).pressed)
		if not tap: return
		var at: Vector2 = (e as InputEventMouseButton).position if e is InputEventMouseButton else (e as InputEventScreenTouch).position
		var best := -9
		var bd := 28.0
		var pts := _mount_points(mm.size)
		for k in pts:
			var d: float = at.distance_to(pts[k])
			if d < bd:
				bd = d
				best = k
		if best > -9:
			eq_sel = best
			show_screen("equipment"))
	# the ability module slots (2 / 4 / 6 by level): tap one to fit a module
	var mrow := HBoxContainer.new()
	mrow.name = "ModuleSlots"
	mrow.add_theme_constant_override("separation", 6)
	col.add_child(mrow)
	var mods: Array = GS.module_items()
	for i in mods.size():
		var mb := Button.new()
		mb.name = "ModSlot_%d" % i
		mb.custom_minimum_size = Vector2(44, 46)
		mb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mb.expand_icon = true
		mb.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		if mods[i] != "" and ResourceLoader.exists(str(Data.MODULES[mods[i]]["icon"])): mb.icon = load(str(Data.MODULES[mods[i]]["icon"]))
		else: mb.text = "+"
		mb.tooltip_text = Data.MODULES[mods[i]]["name"] if mods[i] != "" else "Empty module slot"
		if eq_sel == 100 + i: mb.add_theme_color_override("font_color", GOLD)
		mb.pressed.connect(func():
			eq_sel = 100 + i
			show_screen("equipment"))
		mrow.add_child(mb)
	if not Packs.is_ready("wing_guns"):
		Packs.request("wing_guns")
		if not Packs.pack_ready.is_connected(_on_eq_pack): Packs.pack_ready.connect(_on_eq_pack)

## The equip turntable (top of the slot panel): your ship turning on a lit ring, wearing what it carries. Drag turns it
## (yaw only: it never flips over).
func _turntable(parent: Control) -> void:
	var svc := SubViewportContainer.new()
	svc.name = "LoadoutPreview"
	svc.stretch = true
	svc.custom_minimum_size = Vector2(200, 130)
	parent.add_child(svc)
	preview_vp = SubViewport.new()
	preview_vp.own_world_3d = true
	preview_vp.transparent_bg = true
	svc.add_child(preview_vp)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 5.0, 12.0)
	cam.fov = 44
	preview_vp.add_child(cam)
	cam.look_at(Vector3(0, -1.4, 0), Vector3.UP)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-45, 25, 0)
	preview_vp.add_child(light)
	var we := WorldEnvironment.new()
	we.environment = Environment.new()
	we.environment.background_mode = Environment.BG_CLEAR_COLOR
	we.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.environment.ambient_light_color = Color(0.55, 0.6, 0.7)
	preview_vp.add_child(we)
	var plat := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 6.6
	tm.outer_radius = 7.0
	tm.rings = 48
	tm.ring_segments = 6
	plat.mesh = tm
	plat.material_override = ShipFactory.mat(Color(0.35, 0.85, 1.0), true)
	plat.position = Vector3(0, -2.6, 0)
	preview_vp.add_child(plat)
	preview_pivot = Node3D.new()
	preview_pivot.name = "Turntable"
	preview_vp.add_child(preview_pivot)
	var m := ShipFactory.build(Data.SHIPS[GS.ship_id]["model"], true)
	preview_pivot.add_child(m)
	preview_key = GS.ship_id
	var bb0: AABB = ShipFactory._aabb(m, Transform3D.IDENTITY)   # (in the turntable's space: includes its scale)
	var span: float = maxf(bb0.size.x, bb0.size.z)
	if span > 0.01:
		m.scale *= 11.5 / span
		m.position = -ShipFactory._aabb(m, Transform3D.IDENTITY).get_center()   # centred on the turntable + Vector3(0, -1.2, 0)
	_dress_mounts(m)
	svc.gui_input.connect(func(e: InputEvent):
		if e is InputEventScreenDrag: eq_yaw += (e as InputEventScreenDrag).relative.x * 0.012
		elif e is InputEventMouseMotion and ((e as InputEventMouseMotion).button_mask & MOUSE_BUTTON_MASK_LEFT): eq_yaw += (e as InputEventMouseMotion).relative.x * 0.012)

func _eq_scroll(outer: Control, nm: String, show: bool) -> VBoxContainer:
	var sc := ScrollContainer.new()
	sc.name = nm
	sc.visible = show
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	outer.add_child(sc)
	var vv := VBoxContainer.new()
	vv.add_theme_constant_override("separation", 10)
	vv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(vv)
	return vv

var eq_tab := "weapon"   # v1.9y: the open HANGAR tab: "weapon" | "module" | "ammo"
var eq_view := ""         # v1.9x: "ship" | "mech" blueprint ("" = the form you are flying)
func _eq_mech() -> bool: return eq_view == "mech" or (eq_view == "" and GS.form == "mech")

func _on_eq_pack(pk: String) -> void:
	if pk == "wing_guns" and visible and is_instance_valid(preview_pivot) and preview_pivot.get_child_count() > 0:
		var pm: Node3D = preview_pivot.get_child(0)
		if pm.name == "BayMech": _dress_mech(pm)
		else: _dress_mounts(pm)

## The guns and pods on the showroom ship, placed as in flight (shoulders on top, tips hung under, the core gun under the nose).
## What each slot shows in the showroom: [[slot, item], ...] and the slot that is only being tried on (-99 = none).
func _show_slots() -> Array:
	var items: Array = GS.mount_items()
	var slots: Array = []
	for k in GS.core_slots(): slots.append([k, GS.core_item(k)])
	for g in items.size(): slots.append([g, items[g]])
	var trying := -99   # v13.291: the slot showing a weapon you're only trying (not bought / fitted yet): a hologram
	if eq_tab == "weapon" and eq_card != "" and (Data.WEAPONS.has(eq_card) or Data.MOUNT_PODS.has(eq_card)):   # v13.97: PREVIEW: the picked part on the slot
		var hit := false
		for pr0 in slots:
			if int(pr0[0]) == eq_sel:
				if str(pr0[1]) != eq_card: trying = eq_sel
				pr0[1] = eq_card
				hit = true
		if not hit: trying = eq_sel
		if not hit and eq_sel > -9 and eq_sel < 100 and not (eq_sel in [-2, -3, -4]): slots.append([eq_sel, eq_card])
	return [slots, trying]

## v13.297 (owner: "fix the mech preview in the hangar: make it show the weapons"): each fitted gun and pod on the
## showroom mech, at its slot (the same spots as the slot squares), angled forward, down and out so you see it from
## the front. A weapon you're only trying on is the cyan hologram, as on the ship.
var mech_gun_slots := {}   # (slots with a 3D gun on the showroom mech: their squares are just an outline)
var mech_gun_pos := {}     # v13.301: where each slot's gun sits (turntable space): the slot squares go there
func _dress_mech(m: Node3D) -> void:
	mech_gun_slots = {}
	mech_gun_pos = {}
	var old := preview_pivot.get_node_or_null("MechGuns")
	if old != null: old.free()
	if not Packs.is_ready("wing_guns"):
		Packs.request("wing_guns")
		return
	var holder := Node3D.new()
	holder.name = "MechGuns"
	preview_pivot.add_child(holder)
	var bb: AABB = ShipFactory._aabb(m, Transform3D.IDENTITY)
	var hgt: float = maxf(bb.size.y, 0.5)
	var sk: Skeleton3D = Sections._find_skeleton(m)
	var sl := _show_slots()
	for pr in sl[0]:
		var g: int = pr[0]
		var it: String = pr[1]
		var info: Dictionary = Data.WEAPONS.get(it, Data.MOUNT_PODS.get(it, {}))
		var key: String = str(info.get("model", ""))
		if key == "" or not ShipFactory.has_real_model(key): continue
		var at := _mech_mount_at(g, m, sk, bb)
		if at.is_empty(): continue
		var gun := ShipFactory.build(key)
		gun.name = "MechGun%d" % g
		var share: float = Data.MECH_POD_SHARE if Data.MOUNT_PODS.has(it) else Data.MECH_GUN_SHARE
		var gb: AABB = ShipFactory._aabb(gun, Transform3D.IDENTITY)   # (sized by its own length)
		var glen: float = maxf(maxf(gb.size.x, gb.size.y), maxf(gb.size.z, 0.01))
		var k: float = hgt * share / glen
		var pos: Vector3 = at["pos"]
		var out: Vector3 = at["out"]   # the way out from the body: the gun's side rests on the mech there
		pos += out * (gb.size.y if out == Vector3.UP else gb.size.x) * k * 0.5   # (its own half width / height out, so it sits on the armour, not in it)
		gun.transform = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * k), pos - (Basis.IDENTITY.scaled(Vector3.ONE * k) * gb.get_center()))   # pointing forward like the mech
		holder.add_child(gun)
		mech_gun_slots[g] = true
		mech_gun_pos[g] = pos
		if g == int(sl[1]): _hologram(gun)
		var gl := OmniLight3D.new()
		gl.name = "PickGlow" if g == eq_sel else "GunGlow%d" % g
		gl.light_color = Color(0.4, 0.9, 1.0) if g == eq_sel else Color(1.0, 0.85, 0.6)
		gl.light_energy = 2.5 if g == eq_sel else 1.2
		gl.omni_range = hgt * 0.25
		gl.position = pos + Vector3(0, 0, -hgt * 0.1)
		holder.add_child(gl)

## v13.301 (owner: "the weapon should equip on his shoulders on the top, either on the side or the top of his shoulder,
## or on his arms"): where each slot's weapon sits on the mech, from its own bones (turntable space):
##   front guns (-1, -5, -6): on top of the shoulders (right, left) and the third on top between them, over the back;
##   shoulder slots (0, 2): on the outer side of the shoulder; elbow slots (4, 5): the outer side of the upper arm;
##   lower slots (1, 3): the outer side of the forearm.
## Returns {pos, out} ({} when the mech has no such bone).
func _mech_mount_at(g: int, m: Node3D, sk: Skeleton3D, bb: AABB) -> Dictionary:
	var hgt: float = maxf(bb.size.y, 0.5)
	var bone := func(nm: String) -> Vector3:
		if sk == null: return Vector3.INF
		var bi := sk.find_bone(nm)
		if bi < 0: return Vector3.INF
		return preview_pivot.global_transform.affine_inverse() * (sk.global_transform * sk.get_bone_global_pose(bi).origin)
	var side: float = GS.mount_side(g) if g >= 0 else (1.0 if g == -1 else (-1.0 if g == -5 else 0.0))
	var lr := "Left" if side < 0.0 else "Right"
	var outv := Vector3(side, 0.0, 0.0)   # (the mech faces -Z: its right is +X)
	var front := bb.position.z + bb.size.z * 0.35
	if g < 0:   # on top of the shoulders
		var a: Vector3 = bone.call("LeftShoulder")
		var b: Vector3 = bone.call("RightShoulder")
		if a == Vector3.INF or b == Vector3.INF: return {}
		if side == 0.0:   # the third: on top, between the shoulders, over the back
			return {"pos": Vector3(0.0, (a.y + b.y) * 0.5 + hgt * Data.MECH_TOP_LIFT * 1.6, maxf(a.z, b.z) + hgt * Data.MECH_BACK), "out": Vector3.UP}
		var at: Vector3 = b if side > 0.0 else a
		return {"pos": Vector3(at.x * Data.MECH_TOP_OUT, at.y + hgt * Data.MECH_TOP_LIFT, at.z - hgt * 0.03), "out": Vector3.UP}
	var p: Vector3
	match g:
		0, 2: p = bone.call(lr + "UpperArm")
		4, 5:
			var u0: Vector3 = bone.call(lr + "UpperArm")
			var u1: Vector3 = bone.call(lr + "LowerArm")
			p = (u0 + u1) * 0.5 if u0 != Vector3.INF and u1 != Vector3.INF else Vector3.INF
		_:
			var l0: Vector3 = bone.call(lr + "LowerArm")
			var l1: Vector3 = bone.call(lr + "Hand")
			p = (l0 * 0.4 + l1 * 0.6) if l0 != Vector3.INF and l1 != Vector3.INF else Vector3.INF
	if p == Vector3.INF: return {}
	# out from the arm bone onto its outer armour
	return {"pos": Vector3(p.x + side * hgt * (Data.MECH_ARM_OUT if g in [0, 2] else Data.MECH_ARM_OUT * 0.8), p.y, minf(p.z, front)), "out": outv}

func _dress_mounts(model: Node3D) -> void:
	var old := model.get_node_or_null("ShowMounts")
	if old != null: old.free()
	if not Packs.is_ready("wing_guns"): return
	var holder := Node3D.new()
	holder.name = "ShowMounts"
	model.add_child(holder)
	var bb: AABB = ShipFactory._aabb(model, Transform3D.IDENTITY)
	var sc: float = maxf(model.scale.x, 0.001)
	var hw: float = maxf(bb.size.x * 0.5 * model.scale.x, 1.0)
	var ln: float = maxf(bb.size.z * model.scale.z, 2.0)
	var sl := _show_slots()
	var slots: Array = sl[0]
	var trying: int = sl[1]
	for pr in slots:
		var g: int = pr[0]
		var it: String = pr[1]
		var info: Dictionary = Data.WEAPONS.get(it, Data.MOUNT_PODS.get(it, {}))
		var key: String = str(info.get("model", ""))
		if key == "" or not ShipFactory.has_real_model(key): continue
		var gun := ShipFactory.build(key)
		gun.name = "Show%d" % g
		var share: float = float(info.get("share", Data.WING_POD_SHARE if Data.MOUNT_PODS.has(it) else Data.WING_GUN_SHARE))
		gun.scale = Vector3.ONE * (ln * share / Data.WING_GUN_LEN) / sc * Data.BAY_GUN_K   # v13.290: bigger in the showroom, so you can see what's fitted
		if g < 0:
			var ox := 0.0
			if GS.core_slots().size() > 1 and g in [-1, -5]: ox = hw * (0.14 if g == -5 else -0.14)
			gun.position = Vector3(ox, -Data.MOUNT_DROP * (2.4 if g == -6 else 1.4), -ln * (0.05 if g == -6 else 0.3)) / sc
			gun.rotation_degrees.z = 180.0
		else:
			var side := GS.mount_side(g)
			var tip: bool = GS.is_tip(g)
			var at: float = Data.MOUNT_TIP_AT if tip else (Data.MOUNT_MID_AT if g >= 4 else Data.MOUNT_SHOULDER_AT)
			gun.position = Vector3(side * hw * at, -Data.MOUNT_DROP if tip else Data.MOUNT_DROP, 0.0) / sc
			if tip: gun.rotation_degrees.z = 180.0
		var smn := ShipFactory.mount_node(model, g)   # v8.8: the model's own mount, when it has one
		if smn != null and model.is_inside_tree(): gun.position = model.global_transform.affine_inverse() * smn.global_position
		holder.add_child(gun)
		if g == trying: _hologram(gun)   # v13.291 (owner: "preview it; only buying and equipping locks it in")
		if eq_tab == "weapon":   # v13.290 (owner: "I don't see the weapons equipped"): each fitted gun lit, the picked slot's brightest
			var gl := OmniLight3D.new()
			gl.name = "PickGlow" if g == eq_sel else "GunGlow%d" % g
			gl.light_color = Color(0.4, 0.9, 1.0) if g == eq_sel else Color(1.0, 0.85, 0.6)
			gl.light_energy = 3.0 if g == eq_sel else 1.4
			gl.omni_range = maxf(ln * share * 1.2, 2.0) / sc
			gl.position = gun.position + Vector3(0, 1.0 / sc, 0)
			holder.add_child(gl)

## v1.9w (owner's three-level sheet): the ship's level blueprint with a dot on each of its slots.
## Ids: -1 front gun, -5 second front gun, -6 belly gun, -2 light bay, -3 super bay, -4 mine bay, 0-5 wing slots.
const SLOT_TAG := {-1: "GUN", -5: "GUN 2", -6: "GUN 3", -2: "MSL", -3: "SUPER", -4: "MINES"}
var _lvl_tex := {}
func _level_tex() -> Texture2D:
	var path: String = GS.level_def()["mech_art" if _eq_mech() else "art"]
	if not _lvl_tex.has(path) and ResourceLoader.exists(path): _lvl_tex[path] = load(path)
	return _lvl_tex.get(path)
func _map_rect(sz: Vector2) -> Rect2:
	var tx := _level_tex()
	var asp: float = (tx.get_width() / float(tx.get_height())) if tx != null else 0.8
	var hgt := sz.y * 0.9
	var wdt := hgt * asp
	if wdt > sz.x * 0.64:   # (room for the tags either side)
		wdt = sz.x * 0.64
		hgt = wdt / asp
	return Rect2((sz.x - wdt) * 0.5, (sz.y - hgt) * 0.55, wdt, hgt)

func _mount_points(sz: Vector2) -> Dictionary:
	var r := _map_rect(sz)
	var out := {}
	var uv: Dictionary = GS.level_def()["mech_uv" if _eq_mech() else "uv"]
	for k in uv: out[k] = r.position + r.size * (uv[k] as Vector2)
	return out

func _draw_mount_map(mm: Control) -> void:
	var tx := _level_tex()
	if tx != null: mm.draw_texture_rect(tx, _map_rect(mm.size), false)
	_draw_slots(mm, _mount_points(mm.size))

## v1.9e: long shop lines wrap instead of pushing the page (and its buttons) off the right of the screen.
func _wrap_rows(root: Node) -> void:
	for l in root.find_children("*", "Label", true, false):
		var lb := l as Label
		if lb.get_parent() is VBoxContainer and lb.text.length() > 40:   # captions straight in the list wrap too
			lb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if lb.size_flags_horizontal & Control.SIZE_EXPAND:
			lb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			lb.custom_minimum_size.x = maxf(lb.custom_minimum_size.x, 160.0)

func _ships_page() -> void:
	var h := HBoxContainer.new()
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	h.offset_left = 18
	h.offset_top = 14
	h.offset_right = -18
	h.offset_bottom = -14
	h.add_theme_constant_override("separation", 16)
	content.add_child(h)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 10)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var scroll := ScrollContainer.new()      # five ships no longer fit on one screen: drag the list
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	h.add_child(scroll)
	scroll.add_child(list)
	for id in Data.SHIP_ORDER:
		var s: Dictionary = Data.SHIPS[id]
		var card := VBoxContainer.new()
		# v13.293 (owner: "thumbnails next to the purchase, and a preview when you select the name"): the ship's
		# picture beside its name; tap either and it shows in the showroom on the left
		var head := Button.new()
		head.name = "Pick_" + id
		head.flat = true
		head.toggle_mode = false
		head.custom_minimum_size = Vector2(0, 92)
		head.mouse_filter = Control.MOUSE_FILTER_STOP
		var hb := HBoxContainer.new()
		hb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_theme_constant_override("separation", 12)
		head.add_child(hb)
		var pic := TextureRect.new()
		pic.name = "Thumb"
		pic.custom_minimum_size = Vector2(88, 88)
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(pic)
		if ShipFactory.has_real_model(str(s["model"])): _icons().get_icon("ship_" + id, PartIcons.ship.bind(id), pic)
		var words := VBoxContainer.new()
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		words.mouse_filter = Control.MOUSE_FILTER_IGNORE
		words.alignment = BoxContainer.ALIGNMENT_CENTER
		hb.add_child(words)
		var l := _label(19, GOLD if id == GS.ship_id else (Color(0.6, 0.95, 1.0) if id == _ship_pick() else Color(1, 1, 1)))
		l.text = "%s  —  %s%s" % [s["name"].to_upper(), s["class"], "   (CURRENT)" if id == GS.ship_id else ""]
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART   # v11.4: the tablet is narrow
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		words.add_child(l)
		var st := _label(15, CYAN)
		st.text = "Hull %d · Shield %d · Speed %d · Turn %.2f · Guns %d · Missiles %d · Mines %d" % [s["hull"], s["shield"], s["speed"], s["turn"], s["guns"], s["missiles"], s["mines"]]
		st.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART   # v4.6: wraps beside the assistant
		st.mouse_filter = Control.MOUSE_FILTER_IGNORE
		words.add_child(st)
		var sel := StyleBoxFlat.new()
		sel.bg_color = Color(0.2, 0.55, 0.8, 0.22) if id == _ship_pick() else Color(0, 0, 0, 0)
		sel.border_color = Color(0.5, 0.9, 1.0, 0.8) if id == _ship_pick() else Color(0, 0, 0, 0)
		sel.set_border_width_all(2)
		sel.set_corner_radius_all(6)
		for stn in ["normal", "hover", "pressed", "focus"]: head.add_theme_stylebox_override(stn, sel)
		head.pressed.connect(func():
			_set_preview(id)
			Sfx.play("comm_open", -10.0, 1.3)
			show_screen("ships"))
		card.add_child(head)
		var row := HBoxContainer.new()
		var b := Button.new()
		b.name = "Ship_" + id
		b.custom_minimum_size = Vector2(0, 50)   # v11.4: the two buttons share the tablet's width
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.clip_text = true
		if id == GS.ship_id: b.text = "FLYING"; b.disabled = true
		elif id in GS.owned_ships: b.text = "SWITCH"
		else: b.text = "BUY  %d cr" % s["price"]; b.disabled = GS.credits < int(s["price"])
		b.pressed.connect(func(): status.text = GS.buy_ship(id); show_screen("ships"))
		row.add_child(b)
		var pv := Button.new()
		pv.text = "VIEW"
		pv.custom_minimum_size = Vector2(96, 50)
		pv.pressed.connect(func(): _set_preview(id); open_inspector(id))
		row.add_child(pv)
		card.add_child(row)
		list.add_child(card)
	_fleet_dealer_cards(list)   # v12.97: extra entries only (the ships above are unchanged)
	_ship_parts_cards(list)   # v13.317
	# 3D showroom
	var svc := SubViewportContainer.new()
	svc.stretch = true
	svc.custom_minimum_size = Vector2(200, 160)
	svc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	if Data.HUB_DEVICES:   # v13.347 (owner: "the list is too big for the ship's small space: half and half"): the model takes half the device
		svc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		svc.size_flags_stretch_ratio = 1.0
	_left_slot(h).add_child(svc)   # v3.5: the model in the left window, the list on the right
	preview_vp = SubViewport.new()
	preview_vp.own_world_3d = true
	preview_vp.transparent_bg = true
	svc.add_child(preview_vp)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 6, 17)
	cam.fov = 45
	preview_vp.add_child(cam)
	cam.look_at(Vector3.ZERO, Vector3.UP)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-40, 30, 0)
	preview_vp.add_child(light)
	var we := WorldEnvironment.new()
	we.environment = Environment.new()
	we.environment.background_mode = Environment.BG_CLEAR_COLOR
	we.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.environment.ambient_light_color = Color(0.5, 0.55, 0.65)
	preview_vp.add_child(we)
	preview_pivot = Node3D.new()
	preview_vp.add_child(preview_pivot)
	_set_preview(ships_pick if Data.SHIPS.has(ships_pick) else GS.ship_id)
	svc.gui_input.connect(func(e: InputEvent):
		if (e is InputEventScreenTouch and not e.pressed) or (e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and not e.pressed):
			open_inspector(preview_key))
	var hint := _label(14, CYAN)
	var pk := _ship_pick()
	hint.text = "TAP THE SHIP TO INSPECT" if pk == GS.ship_id else "%s  ·  %s  ·  TAP TO INSPECT" % [str(Data.SHIPS[pk]["name"]).to_upper(), "OWNED" if pk in GS.owned_ships else "%d cr" % int(Data.SHIPS[pk]["price"])]
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	hint.offset_top = -26
	svc.add_child(hint)

## v13.317: KEEP / SELL for each spare part or salvaged gun in the hold (in the market; was in MY QUARTERS).
func rows_for_parts(v: Container) -> void:
	for ci in GS.cargo.size():   # v13.266 (owner: "keep it or sell it"): a SELL button for each spare part in the hold
		var it: Dictionary = GS.cargo[ci]
		if not (it.get("kind", "") in ["part", "weapon"]): continue
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		v.add_child(row)
		if it["kind"] == "weapon" and not (str(it["id"]) in GS.owned_weapons):   # v13.267: a salvaged gun: KEEP or SELL
			var kb := Button.new()
			kb.name = "KeepWeapon_%d" % ci
			kb.text = "KEEP\n%s" % str(it.get("name", "weapon")).to_upper()
			kb.custom_minimum_size = Vector2(0, 62)
			kb.clip_text = true
			kb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			kb.add_theme_color_override("font_color", CYAN)
			kb.pressed.connect(func(): status.text = GS.keep_weapon(ci); Sfx.play("pickup", -6.0); show_screen("market"))
			row.add_child(kb)
		var pb := Button.new()
		pb.name = ("SellPart_%d" if it["kind"] == "part" else "SellWeapon_%d") % ci
		pb.text = "SELL +%d cr\n%s" % [GS.cargo_sell_price(it), str(it.get("name", "part")).to_upper()]
		pb.custom_minimum_size = Vector2(0, 62)
		pb.clip_text = true
		pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pb.add_theme_color_override("font_color", GOLD)
		pb.pressed.connect(func(): status.text = GS.sell_cargo(ci); Sfx.play("pickup", -6.0); show_screen("market"))
		row.add_child(pb)

## v13.317: the ship parts (moved here from MY QUARTERS: "that should be done in the hangar").
func _ship_parts_cards(v: Container) -> void:
	if not Data.PART_SWAPPING: return   # v13.570: shelved
	var sh := GS.ship()
	if Data.SHIP_PARTS and Data.PART_CARDS:   # v13.268: the parts as picture cards (yours, and the base ships' to buy)
		var cap0 := _label(16, CYAN)
		cap0.text = "SHIP PARTS  ·  the look is yours, the stats stay the %s's" % str(sh["name"])
		cap0.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(cap0)
		var ids: Array = []
		for sid in Data.PART_SHIPS + GS.owned_ships:
			if Data.SHIPS.has(str(sid)) and not ids.has(str(sid)) and ShipFactory.has_real_model(str(Data.SHIPS[str(sid)]["model"])): ids.append(str(sid))
		_part_cards(v, "ship", ShipParts.PARTS, ids, "ships")
	elif Data.SHIP_PARTS and GS.owned_ships.size() > 1:   # v13.266 (owner): your cockpit, body, wings and tail, from any ship you own
		var cap := _label(16, CYAN)
		cap.text = "SHIP PARTS  ·  the look is yours, the stats stay the %s's" % str(sh["name"])
		cap.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(cap)
		for part in ShipParts.PARTS:
			var row := HFlowContainer.new()
			row.name = "ShipPart_" + part
			row.add_theme_constant_override("h_separation", 8)
			row.add_theme_constant_override("v_separation", 6)
			var pl := _label(17, GOLD)
			pl.text = "%s:" % part.to_upper()
			pl.custom_minimum_size = Vector2(0, 48)
			row.add_child(pl)
			for sid in GS.owned_ships:
				if not Data.SHIPS.has(str(sid)) or not ShipFactory.has_real_model(str(Data.SHIPS[str(sid)]["model"])): continue
				var cur := str(GS.ship_parts.get(part, ""))
				var on: bool = (cur == "" and str(sid) == GS.ship_id) or cur == str(sid)
				var b := Button.new()
				b.name = "FitShip_%s_%s" % [part, sid]
				b.custom_minimum_size = Vector2(130, 48)
				b.clip_text = true
				b.text = ("[%s]" % Data.SHIPS[str(sid)]["name"]) if on else str(Data.SHIPS[str(sid)]["name"])
				b.disabled = on
				var sid2 := str(sid)
				b.pressed.connect(func(): status.text = GS.fit_ship_part(part, sid2); show_screen("ships"))
				row.add_child(b)
			v.add_child(row)

## v1.9i (owner): MECH DEALER. A mech is ARMS + CORE (upper body) + LEGS. Buy a frame to own its three parts, then
## fit each part from any frame you own (the arms are always a matched pair).
func _mechs_page() -> void:
	var h := HBoxContainer.new()
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	h.offset_left = 18
	h.offset_top = 14
	h.offset_right = -18
	h.offset_bottom = -14
	h.add_theme_constant_override("separation", 16)
	content.add_child(h)
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	h.add_child(scroll)
	var list := VBoxContainer.new()
	list.name = "MechList"
	list.add_theme_constant_override("separation", 10)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	var cap := _label(17, CYAN)
	cap.text = "YOUR MECH  ·  Armour %d%%  ·  Gun power x%.2f  ·  Pace x%.2f" % [int(round(GS.mech_armor() * 100.0)), GS.mech_arm(), GS.mech_speed()]
	cap.name = "MechStats"
	list.add_child(cap)
	if not Data.PART_SWAPPING: pass   # v13.570: shelved: whole frames only (the list below)
	elif Data.PART_CARDS:   # v13.268: every frame's parts as picture cards
		_part_cards(list, "mech", ["head", "arms", "core", "legs"] if Data.MECH_HEADS else ["arms", "core", "legs"], Data.MECH_ORDER.filter(func(f): return ShipFactory.has_real_model(str(Data.MECHS[f]["model"]))), "mechs")
	else:
		for part in (["head", "arms", "core", "legs"] if Data.MECH_HEADS else ["arms", "core", "legs"]):   # v13.266: the head too
			var row := HFlowContainer.new()
			row.name = "Part_" + part
			row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_theme_constant_override("h_separation", 8)
			row.add_theme_constant_override("v_separation", 6)
			var pl := _label(17, GOLD)
			pl.text = "%s:" % str(Data.MECH_PART_NAMES[part]).to_upper()
			pl.custom_minimum_size = Vector2(0, 50)
			row.add_child(pl)
			for fid in Data.MECH_ORDER:
				if not (fid in GS.owned_mechs): continue
				var b := Button.new()
				b.name = "Fit_%s_%s" % [part, fid]
				b.custom_minimum_size = Vector2(150, 50)
				b.clip_text = true
				var nm := str(Data.MECHS[fid].get("short", Data.MECHS[fid]["name"]))
				var fitted := str(GS.mech_parts.get(part, GS.mech_parts.get("core", "")))
				b.text = ("[%s]" % nm) if fitted == fid else nm
				b.disabled = fitted == fid
				b.pressed.connect(func(): status.text = GS.fit_mech_part(part, fid); show_screen("mechs"))
				row.add_child(b)
			list.add_child(row)
	var cap2 := _label(16, CYAN)
	cap2.text = "FRAMES  ·  a frame gives you its arms, core and legs. Every frame has the same stats: the look is yours, builds come from weapons and abilities."   # v12.84
	if not Data.PART_SWAPPING: cap2.text = "MECHS  ·  pick the mech you want to wear. Every mech has the same stats: the look is yours, builds come from weapons and abilities."
	cap2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	list.add_child(cap2)
	for fid in Data.MECH_ORDER:
		var f: Dictionary = Data.MECHS[fid]
		var r := VBoxContainer.new()   # v11.4: the words over the button (the tablet is narrow)
		r.add_theme_constant_override("separation", 4)
		var l := _label(17, Color(1, 1, 1))
		l.text = "%s   ·   style only (same stats)" % f["name"]   # v12.84 (owner: identical base stats, the look is pure style)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		r.add_child(l)
		var b := Button.new()
		b.name = "Mech_" + fid
		b.custom_minimum_size = Vector2(0, 52)
		var worn: bool = GS.mech_parts.values().all(func(x): return x == fid) if Data.PART_SWAPPING else GS.mech_frame() == fid
		if worn: b.text = "WORN"; b.disabled = true
		elif fid in GS.owned_mechs: b.text = "WEAR ALL" if Data.PART_SWAPPING else "WEAR"
		elif not Data.mech_sold_here(fid, GS.system_id):   # v13.575: sold by the dealers of certain systems only
			b.text = "SOLD IN  %s" % Data.mech_sold_names(fid)
			b.disabled = true
		else: b.text = "BUY  %d cr" % int(f["price"]); b.disabled = GS.credits < int(f["price"])
		b.pressed.connect(func():
			status.text = GS.buy_mech(fid)
			var pk := ShipFactory.pack_of(str(f["model"]))
			if pk != "": Packs.request(pk)
			show_screen("mechs"))
		r.add_child(b)
		list.add_child(r)
	# the mech you have fitted, turning in the showroom
	var svc := SubViewportContainer.new()
	svc.stretch = true
	svc.custom_minimum_size = Vector2(200, 160)
	svc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	if Data.HUB_DEVICES:   # v13.347 (owner: "the list is too big for the ship's small space: half and half"): the model takes half the device
		svc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		svc.size_flags_stretch_ratio = 1.0
	_left_slot(h).add_child(svc)   # v3.5: the mech in the left window
	preview_vp = SubViewport.new()
	preview_vp.own_world_3d = true
	preview_vp.transparent_bg = true
	svc.add_child(preview_vp)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 0.5, 24)
	cam.fov = 40
	preview_vp.add_child(cam)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-35, 25, 0)
	preview_vp.add_child(light)
	var we := WorldEnvironment.new()
	we.environment = Environment.new()
	we.environment.background_mode = Environment.BG_CLEAR_COLOR
	we.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.environment.ambient_light_color = Color(0.55, 0.58, 0.68)
	preview_vp.add_child(we)
	preview_pivot = Node3D.new()
	preview_pivot.rotation_degrees.y = 180.0   # (face the camera)
	preview_vp.add_child(preview_pivot)
	_mech_preview()
	if not Packs.pack_ready.is_connected(_on_mech_pack_hub): Packs.pack_ready.connect(_on_mech_pack_hub)

## The fitted mech in the showroom (the Black-Gold frame stands in while a part's pack is still coming).
func _mech_preview() -> void:
	if preview_pivot == null or not is_instance_valid(preview_pivot): return
	for c in preview_pivot.get_children(): c.queue_free()
	var k: Dictionary = GS.mech_keys()
	var ready := true
	for p in k.values():
		var pk := ShipFactory.pack_of(str(p))
		if pk != "" and not Packs.is_ready(pk): ready = false
	var m: Node3D = ShipFactory.build_mech(str(k["core"]), str(k["arms"]), str(k["legs"]), str(k.get("head", ""))) if ready else ShipFactory.build("mech_player")
	m.name = "MechPreview"
	preview_pivot.add_child(m)
	preview_key = "mech"

func _on_mech_pack_hub(pk: String) -> void:
	if pk.begins_with("mf_") and is_instance_valid(preview_pivot) and preview_key == "mech": _mech_preview()

var ships_pick := ""   # v13.293: the ship picked in the SHIPYARD list (shown in the showroom)
func _ship_pick() -> String: return ships_pick if Data.SHIPS.has(ships_pick) else GS.ship_id
func _set_preview(id: String) -> void:
	if screen == "ships": ships_pick = id
	if preview_pivot == null or not is_instance_valid(preview_pivot):
		preview_key = id
		return
	for c in preview_pivot.get_children(): c.queue_free()
	var m := ShipFactory.build(Data.SHIPS[id]["model"], id == GS.ship_id)
	preview_pivot.add_child(m)
	preview_key = id
	if m.get_meta("placeholder", false):
		status.text = "%s shown as a temporary original stand-in model until final art is supplied." % Data.SHIPS[id]["name"]

## Full-screen ship inspector: the ship up close in 3D (drag to turn, pinch or wheel to zoom) and everything about it,
## like checking a ship out in Freelancer before you buy.
func open_inspector(id: String) -> void:
	close_inspector()
	insp_id = id
	insp_yaw = 0.7
	insp_pitch = 0.25
	insp_dist = 24.0
	inspect = Control.new()
	inspect.name = "Inspector"
	inspect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	inspect.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(inspect)
	var bg := ColorRect.new()
	bg.color = Color(0.01, 0.04, 0.08, 1.0)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	inspect.add_child(bg)
	var svc := SubViewportContainer.new()
	svc.stretch = true
	svc.anchor_right = 0.62
	svc.anchor_bottom = 1.0
	svc.offset_left = 20
	svc.offset_top = 20
	svc.offset_bottom = -20
	inspect.add_child(svc)
	var vp := SubViewport.new()
	vp.own_world_3d = true
	svc.add_child(vp)
	var we := WorldEnvironment.new()
	we.environment = Environment.new()
	we.environment.background_mode = Environment.BG_COLOR
	we.environment.background_color = Color(0.03, 0.07, 0.13)
	we.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.environment.ambient_light_color = Color(0.5, 0.56, 0.68)
	vp.add_child(we)
	for r in [Vector3(-40, 30, 0), Vector3(-15, 200, 0)]:
		var l := DirectionalLight3D.new()
		l.rotation_degrees = r
		l.light_energy = 1.0 if r.y < 100 else 0.6
		vp.add_child(l)
	insp_cam = Camera3D.new()
	insp_cam.fov = 40
	vp.add_child(insp_cam)
	insp_pivot = Node3D.new()
	vp.add_child(insp_pivot)
	insp_pivot.add_child(ShipFactory.build(Data.SHIPS[id]["model"], id == GS.ship_id))
	var grid := MeshInstance3D.new()   # a floor ring so the turn and scale read
	var tm := TorusMesh.new()
	tm.inner_radius = 7.6
	tm.outer_radius = 7.8
	grid.mesh = tm
	grid.position.y = -2.5
	var gm := StandardMaterial3D.new()
	gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gm.albedo_color = Color(0.4, 0.86, 1.0, 0.8)
	grid.material_override = gm
	vp.add_child(grid)
	svc.gui_input.connect(_insp_input)
	insp_stats = RichTextLabel.new()
	insp_stats.bbcode_enabled = true
	insp_stats.anchor_left = 0.64
	insp_stats.anchor_right = 1.0
	insp_stats.anchor_bottom = 1.0
	insp_stats.offset_top = 24
	insp_stats.offset_right = -24
	insp_stats.offset_bottom = -100
	insp_stats.add_theme_font_size_override("normal_font_size", Data.ts(17))
	insp_stats.add_theme_font_size_override("bold_font_size", Data.ts(26))
	insp_stats.text = ship_sheet(id)
	inspect.add_child(insp_stats)
	var close := Button.new()
	close.name = "InspectClose"
	close.text = "CLOSE"
	close.anchor_left = 0.64
	close.anchor_right = 1.0
	close.anchor_top = 1.0
	close.anchor_bottom = 1.0
	close.offset_top = -84
	close.offset_bottom = -24
	close.offset_right = -24
	close.pressed.connect(close_inspector)
	inspect.add_child(close)
	_insp_camera()

func close_inspector() -> void:
	if is_instance_valid(inspect): inspect.queue_free()
	inspect = null
	_touches.clear()

## v11.27: the Station Viewer (scripts/station_viewer.gd) over the whole station page.
func open_station_viewer() -> StationViewer:
	var old := get_node_or_null("StationViewer")
	if old: old.queue_free()
	var sv := StationViewer.new()
	add_child(sv)
	return sv

## v13.140: the Station Viewer opened on a faction fleet ship's model (the list goes on through the other fleet ships).
func open_fleet_viewer(id: String) -> StationViewer:
	var sv := open_station_viewer()
	await get_tree().process_frame
	sv.show_key(StationViewer.FLEET_PREFIX + id)
	return sv

## Everything about a ship, as shown in the inspector.
static func ship_sheet(id: String) -> String:
	var s: Dictionary = Data.SHIPS[id]
	var w: Dictionary = GS.weapon()
	var dps: float = float(s["guns"]) * float(w["damage"]) * float(w["rate"])
	var own := "FLYING" if id == GS.ship_id else ("OWNED" if id in GS.owned_ships else "%d cr" % s["price"])
	var lines := [
		"[b]%s[/b]" % (s["name"] as String).to_upper(),
		"[color=#66dbff]%s  ·  %s[/color]" % [s["class"], own],
		"%s" % s["desc"], "",
		"[color=#ffd166]DEFENCE[/color]",
		"Hull  %d   ·   Shield  %d" % [s["hull"], s["shield"]],
		"Wings  %d each (break off separately)" % int(float(s["hull"]) * Data.SECTION_SHARE), "",
		"[color=#ffd166]ENGINES[/color]",
		"Cruise  %d m/s   ·   Top  %d m/s" % [int(float(s["speed"]) * Data.CRUISE), int(s["speed"])],
		"Thrust  %d m/s   ·   Warp  %d m/s" % [int(float(s["speed"]) * Data.THRUST_MULT), int(float(s["speed"]) * Data.WARP_MULT)],
		"Turn rate  %.2f" % s["turn"], "",
		"[color=#ffd166]WEAPONS[/color]",
		"Gun hardpoints  %d   (%s)" % [s["guns"], w["name"]],
		"Gun damage  %d per second" % int(dps),
		"Light missiles  %d   ·   Heavy  %d   ·   Mines  %d" % [s["missiles"], s["heavy"], s["mines"]],
		"Weapon slots  3", "",
		"[color=#9fb3c8]Drag the ship to turn it · pinch or scroll to zoom[/color]"]
	return "\n".join(lines)

func _insp_input(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		if e.pressed: _touches[e.index] = e.position
		else: _touches.erase(e.index)
		if _touches.size() == 2: _pinch0 = (_touches.values()[0] as Vector2).distance_to(_touches.values()[1])
	elif e is InputEventScreenDrag:
		_touches[e.index] = e.position
		if _touches.size() >= 2:
			var d := (_touches.values()[0] as Vector2).distance_to(_touches.values()[1])
			if _pinch0 > 1.0: zoom_inspector(_pinch0 / d)
			_pinch0 = d
		else: turn_inspector(e.relative)
	elif e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_LEFT:
		turn_inspector(e.relative)
	elif e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP: zoom_inspector(0.9)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN: zoom_inspector(1.1)
	elif e is InputEventMagnifyGesture:
		zoom_inspector(1.0 / e.factor)

func turn_inspector(rel: Vector2) -> void:
	insp_yaw -= rel.x * 0.01
	insp_pitch = clampf(insp_pitch + rel.y * 0.008, -0.6, 1.2)
	_insp_camera()

func zoom_inspector(k: float) -> void:
	insp_dist = clampf(insp_dist * k, 12.0, 45.0)
	_insp_camera()

func _insp_camera() -> void:
	if not is_instance_valid(insp_cam): return
	insp_cam.position = Vector3(sin(insp_yaw) * cos(insp_pitch), sin(insp_pitch), cos(insp_yaw) * cos(insp_pitch)) * insp_dist
	insp_cam.look_at(Vector3.ZERO, Vector3.UP)

## v1.4q: the bounty board. One row per named target (weakest first): face, where they hide, the reward.
## v1.5k: the tab bar of the MISSION BOARD (MISSIONS | BOUNTIES) and the line saying what is being tracked.
func _board_head(v: VBoxContainer, tab: String) -> void:
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 10)
	for tb in [["missions", "MISSIONS"], ["bounty", "BOUNTIES"], ["boarding", "BOARDING"]]:   # v13.02: + BOARDING
		var b := Button.new()
		b.name = "Tab_" + tb[0]
		b.text = tb[1]
		b.custom_minimum_size = Vector2(160, 50)   # v9.5: both fit beside the UP / DOWN tabs
		b.toggle_mode = true
		b.button_pressed = tb[0] == tab
		if tb[0] == tab: b.add_theme_color_override("font_color", GOLD)
		b.pressed.connect(func(): show_screen(tb[0]))
		bar.add_child(b)
	v.add_child(bar)
	var tr := _label(17, GOLD)
	tr.name = "Tracking"
	tr.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tr.text = Missions.tracking_line(GS.system_id)
	v.add_child(tr)

## A row's highlight: a gold frame when it is the job being tracked.
func _row_frame(row: Control, on: bool) -> PanelContainer:
	var pc := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.35, 0.27, 0.05, 0.55) if on else Color(0, 0, 0, 0.0)
	sb.border_color = GOLD if on else Color(1, 1, 1, 0.08)
	sb.set_border_width_all(3 if on else 1)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	pc.add_theme_stylebox_override("panel", sb)
	pc.mouse_filter = Control.MOUSE_FILTER_PASS   # v1.7v: a drag on a row scrolls the list
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	if row is HBoxContainer and row.get_child_count() == 3:   # v9.5 (owner, mission board): picture | words over the buttons,
		var t := row.get_child(1) as Control                   # so the words get the panel's width (one word a line before)
		var bt := row.get_child(2) as Control
		var right := VBoxContainer.new()
		right.name = "Text"
		right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		right.add_theme_constant_override("separation", 8)
		right.mouse_filter = Control.MOUSE_FILTER_PASS
		row.remove_child(t)
		row.remove_child(bt)
		right.add_child(t)
		right.add_child(bt)
		bt.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		row.add_child(right)
	pc.add_child(row)
	return pc

func _bounty_page() -> void:
	var v := _scroll_box()
	_board_head(v, "bounty")
	var l := _label(17, Color(1, 1, 1))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.text = "Tap a target to hear it. ACCEPT takes the hunt (a gold waypoint leads you there). Every bounty is a capture: destroy the ship, TRACTOR the pilot into your hold and bring them back here to be paid."   # v1.8x (owner); v1.9o: tap = hear, ACCEPT / DECLINE
	v.add_child(l)
	if _board_locked(v): return
	_standing_rows(v)
	var posted: Array = Data.bounties_for(Factions.owner_of(base, Data.SYSTEMS[GS.system_id]))   # v1.5l: this station's enemies
	posted.sort_custom(func(a, b): return [str(a["faction"]) != "Savagers", str(a["faction"]), int(a["slot"])] < [str(b["faction"]) != "Savagers", str(b["faction"]), int(b["slot"])])
	for p in posted:
		var id: String = p["id"]
		var row := HBoxContainer.new()
		row.name = "Row_" + id
		row.add_theme_constant_override("separation", 14)
		var pic := TextureRect.new()
		pic.custom_minimum_size = Vector2(Data.BOUNTY_FACE_PX, Data.BOUNTY_FACE_PX)
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		var path: String = p["portrait_clean"]
		if ResourceLoader.exists(path): pic.texture = load(path)
		else:
			var ph := GradientTexture2D.new()
			ph.gradient = Gradient.new()
			ph.gradient.colors = PackedColorArray([Color(0.35, 0.1, 0.08), Color(0.12, 0.05, 0.05)])
			pic.texture = ph
		pic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(tier_frame(pic, Data.tier_of_pay(Data.bounty_reward(id))))   # v1.9m: framed in the difficulty colour
		var t := _label(Data.BOARD_FONT, CYAN)   # v1.9k (owner): bigger, easier to read
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		t.text = "%02d  %s  ·  %s  ·  %s\nHunt: here in %s   ·   Flies a %s\nReward %d cr  ·  wanted %s" % [int(p["rank"]), str(p["name"]).to_upper(), p["type"], p["faction"],
			Data.SYSTEMS[GS.system_id]["name"], Data.ENEMIES[p["fighter_primary"]]["name"], Data.bounty_reward(id), "ALIVE" if int(p["rank"]) >= Data.BOUNTY_ALIVE_RANK else "dead"]
		row.add_child(t)
		var mine: bool = GS.bounty.get("id", "") == id
		var shut := ""
		if GS.bounty_jail.has(id):   # v1.8k: locked up for now; breaks out later
			var down: bool = not bool(GS.cast_state(str(p.get("character_id", id))).get("alive", true))
			shut = ("KILLED\nreplaced in %d min" if down else "IN CUSTODY\nout in %d min") % GS.jail_minutes(id)   # (masked soldiers: another takes the post)
		elif id in GS.bounties_done: shut = "PAID"
		var key := "b:" + id
		var hear_b := func(): read_bounty(p)
		_tap_to_hear([row.get_child(0), t], key, hear_b)
		row.add_child(_board_buttons("Bounty_" + id, key, mine, shut,
			func():
				var said := Missions.toggle_bounty(id)
				if GS.bounty.get("id", "") == id: board_job = {}   # v13.10: one job at a time
				status.text = ("Bounty accepted: %s." % str(p["name"])) if GS.bounty.get("id", "") == id else said   # v11.97 (owner): just say it was accepted
				_note_giver()
				if GS.bounty.get("id", "") == id and board_pick != key: read_bounty(p)   # v1.7v: read out when taken (unless just heard)
				board_pick = ""
				show_screen("bounty"),
			func():
				status.text = Missions.disengage()
				board_pick = ""
				show_screen("bounty"), hear_b))
		v.add_child(_row_frame(row, mine or board_pick == key))

## v1.9k: the job just taken remembers this dock's name, so the way back and the messages name the right place.
func _note_giver() -> void:
	if not GS.mission.is_empty() and str(GS.mission.get("giver", "")) == str(base.get("id", "")): GS.mission["giver_name"] = str(base.get("name", ""))

## v1.9k (owner: the other jobs need a picture too): the job's picture (assets/missions/<kind>.png) or, until it is
## delivered, a tile with the job's kind written on it, the same size as a bounty face.
static func mission_icon_key(o: Dictionary) -> String:
	var k := str(o.get("kind", ""))
	if k == "threats": return "elite" if o.get("hard", false) else "patrol"
	if k == "disturbance": return "invasion"   # v11.26: (its own picture later)
	return k
func _mission_icon(o: Dictionary) -> Control:
	var key := mission_icon_key(o)
	var path := Data.MISSION_ICON_DIR + key + ".png"
	if ResourceLoader.exists(path):
		var pic := TextureRect.new()
		pic.name = "Icon_" + key
		pic.custom_minimum_size = Vector2(Data.BOUNTY_FACE_PX, Data.BOUNTY_FACE_PX)
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pic.size_flags_vertical = Control.SIZE_SHRINK_CENTER   # (square, not stretched to the row's height)
		pic.texture = load(path)
		return pic
	var tile := PanelContainer.new()
	tile.name = "Icon_" + key
	tile.custom_minimum_size = Vector2(Data.BOUNTY_FACE_PX, Data.BOUNTY_FACE_PX)
	tile.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.12, 0.2)
	sb.border_color = CYAN
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	tile.add_theme_stylebox_override("panel", sb)
	var lab := _label(15, GOLD)
	lab.text = {"patrol": "PATROL", "elite": "ELITE", "escort": "ESCORT", "convoy": "CARGO\nRUN", "ground": "GROUND\nSTRIKE", "land_escort": "GROUND\nESCORT", "outlaws": "OUTLAWS", "invasion": "FLEET\nINVASION", "intercept": "INTER-\nCEPT", "air_sweep": "BOUNTY\nSWEEP", "facility": "FACILITY\nRAID", "planet_invasion": "PLANET\nINVASION"}.get(key, key.to_upper())
	lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lab.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tile.add_child(lab)
	return tile

## v1.9m (owner): a picture in a frame of its difficulty tier's colour (Data.TIER_COLORS), with a thin light edge
## round the outside so even the BLACK tier shows on the dark board.
func tier_frame(inner: Control, tier: int) -> Control:
	var col: Color = Data.TIER_COLORS[clampi(tier, 1, Data.TIER_COLORS.size()) - 1]
	var outer := PanelContainer.new()
	outer.name = "Tier_%d" % tier
	outer.set_meta("tier", tier)
	outer.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var so := StyleBoxFlat.new()
	so.bg_color = col
	so.border_color = Color(0.85, 0.88, 0.95, 0.9)
	so.set_border_width_all(1)
	so.set_corner_radius_all(8)
	so.set_content_margin_all(4)
	outer.add_theme_stylebox_override("panel", so)
	inner.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	outer.add_child(inner)
	outer.tooltip_text = "Difficulty: %s" % Data.TIER_NAMES[clampi(tier, 1, Data.TIER_NAMES.size()) - 1]
	return outer

## v1.9o (owner: "make it simple, not everybody wants to read"): tap a job or a bounty (its picture or its words) and
## it is read out in the phone voice; the row lights up and its buttons are ACCEPT / DECLINE. The job you have shows
## CONTINUE (launch and fly it) / DISENGAGE (drop it, even with a prisoner aboard: they are let go).
var board_pick := ""   # the row that was just tapped (heard)
func _tap_to_hear(parts: Array, key: String, hear: Callable) -> void:
	for c in parts:
		var ctl := c as Control
		ctl.mouse_filter = Control.MOUSE_FILTER_PASS
		ctl.gui_input.connect(func(ev: InputEvent):
			var tap: bool = (ev is InputEventScreenTouch and not ev.pressed)   # v11.3: on the lift, and only if the finger didn't drag the list
			if not tap or board_dragged: return
			pick_row(key, hear))

## (tests call this too) the tap on a row: hear it and show ACCEPT / DECLINE.
func pick_row(key: String, hear: Callable) -> void:
	board_pick = key
	hear.call()
	show_screen(screen)

func _board_buttons(main_name: String, key: String, mine: bool, shut: String, on_accept: Callable, on_drop: Callable, hear: Callable = Callable()) -> Control:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var b := Button.new()
	b.name = main_name
	b.custom_minimum_size = Vector2(230, 56)
	col.add_child(b)
	if shut != "":
		b.text = shut
		b.disabled = true
		return col
	if mine:
		var ok := _label(20, Color(0.55, 1.0, 0.6))   # v11.97 (owner): it just says you accepted it
		ok.name = "Accepted_" + main_name
		ok.text = "✓ ACCEPTED"
		ok.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(ok)
		col.move_child(ok, 0)
		b.text = "DISENGAGE"
		b.add_theme_color_override("font_color", Color(1.0, 0.55, 0.5))
		b.pressed.connect(on_drop)
		var c := Button.new()
		c.name = "Continue_" + main_name
		c.text = "CONTINUE"
		c.custom_minimum_size = Vector2(230, 56)
		c.add_theme_color_override("font_color", GOLD)
		c.pressed.connect(func(): launch_requested.emit())
		col.add_child(c)
		col.move_child(c, 0)
		return col
	b.text = "ACCEPT"
	b.add_theme_color_override("font_color", Color(0.55, 1.0, 0.6))
	if not GS.mission.is_empty() or not GS.bounty.is_empty() or not board_job.is_empty():   # v12.60 (owner: "accept the mission and you disengage your current one")
		b.text = "ACCEPT\n(drops current job)"
		b.custom_minimum_size = Vector2(230, 66)
	b.pressed.connect(func(): if not board_dragged: on_accept.call())
	if board_pick != key and hear.is_valid():   # v11.3 (owner): first MISSION BRIEF (read out); then ACCEPT / DECLINE
		b.visible = false
		var mb := Button.new()
		mb.name = "Brief_" + main_name
		mb.text = "MISSION BRIEF"
		mb.custom_minimum_size = Vector2(230, 56)
		mb.add_theme_color_override("font_color", Color(0.6, 0.9, 1.0))
		mb.pressed.connect(func(): if not board_dragged: pick_row(key, hear))
		col.add_child(mb)
		col.move_child(mb, 0)
	if board_pick == key:
		var d := Button.new()
		d.name = "Decline_" + main_name
		d.text = "DECLINE"
		d.custom_minimum_size = Vector2(230, 56)
		d.pressed.connect(func():
			board_pick = ""
			Sfx.stop_voice()
			show_screen(screen))
		col.add_child(d)
	return col

## v1.9o (owner: "they don't want your business"): a base whose people are hostile to you gives you no work.
func _board_locked(v: VBoxContainer) -> bool:
	var own: String = Factions.owner_of(base, Data.SYSTEMS[GS.system_id])
	if own == "" or not Factions.has(own) or not Factions.hostile(own): return false
	var lk := _label(Data.BOARD_FONT, Color(1.0, 0.5, 0.45))
	lk.name = "BoardLocked"
	lk.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lk.text = "LOCKED. %s don't want your business: your standing with them is %s. Raise it (work for their friends, stop hitting their ships), or pay the Fixer in a pilots' lounge, and come back." % [own, Factions.band(own).to_upper()]
	v.add_child(lk)
	return true

## A job read out (title, brief, reward) in the coordinator's phone voice.
func read_job(o: Dictionary) -> void:
	var said := "%s. %s Reward %d credits." % [str(o["title"]), str(o["brief"]), int(o["pay"])]
	last_read = said
	_say_board(said)

func _say_board(line: String) -> void:
	var co: Dictionary = Factions.coordinator(Factions.owner_of(base, Data.SYSTEMS[GS.system_id]))
	Sfx.read_aloud(line, str(co.get("voice_id", co.get("id", ""))) if not co.is_empty() else "", float(co.get("voice", 1.0)), str(co.get("sex", "")) == "female")

## v1.7v: the coordinator reads a selected bounty out (same voice as the jobs).
var last_read := ""   # (tests) the last line read out from the board
func read_bounty(p: Dictionary) -> void:
	var co: Dictionary = Factions.coordinator(Factions.owner_of(base, Data.SYSTEMS[GS.system_id]))
	var line := "Bounty: %s, %s. %s. Reward %d credits, wanted %s. They're in this system: follow the waypoint." % [str(p["name"]), str(p["type"]), str(p["faction"]),
		Data.bounty_reward(str(p["id"])), "alive" if int(p["rank"]) >= Data.BOUNTY_ALIVE_RANK else "dead"]
	last_read = line
	_say_board(line)

## v1.5f / v1.5k: the MISSIONS tab: the station's jobs; tap one to take and track it, tap it again to drop it, tap
## another to switch.
## v11.13 (owner): "Difficulty ★★★☆☆ (YELLOW)": five stars over the ten colour tiers.
func difficulty_text(pay: int) -> String:
	var tier := Data.tier_of_pay(pay)
	var stars := clampi(int(ceil(float(tier) / 2.0)), 1, 5)
	return "Difficulty %s%s %s" % ["★".repeat(stars), "☆".repeat(5 - stars), Data.TIER_NAMES[tier - 1]]

## v13.02 (owner): the BOARDING list: the rival faction's big ships you can board from this station (BoardingJobs).
## One boarding job at a time; taking one drops the mission or bounty you had.
var board_job: Dictionary = {}   # the boarding job you hold ({} = none); main spawns the ship and runs it
func _boarding_page() -> void:
	var v := _scroll_box()
	_board_head(v, "boarding")
	var own := str(Factions.owner_of(base, Data.SYSTEMS[GS.system_id]))
	var l := _label(17, Color(1, 1, 1))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var jobs: Array = BoardingJobs.offers(GS.system_id, own) if str(base.get("kind", "station")) == "station" else []
	var rv := Factions.rival(own)
	l.text = ("Boarding work for %s against %s ships, and against the CYBERMORPHS, everybody's enemy (at the bottom: machine ships, boarded in your mech). ACCEPT and the ship turns up well away from the station, some hidden in a nebula. Shoot it down to 50%% power: its shield fails and you can board. Fighters and bombers can't be boarded." % [own, rv]) if not jobs.is_empty() \
		else ("No boarding work here: boarding jobs are given at space stations against the owner's rival fleet." if rv == "" or str(base.get("kind", "station")) != "station" else "No boarding work here yet: no %s ship has a deck plan with missions built." % rv)
	v.add_child(l)
	if not board_job.is_empty():
		var cur := _label(17, GOLD)
		cur.name = "BoardingNow"
		cur.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		cur.text = "YOUR BOARDING JOB: %s (%s system)" % [str(board_job["title"]), str(Data.SYSTEMS[str(board_job["sys"])]["name"])]
		v.add_child(cur)
	if _board_locked(v): return
	for o in jobs:
		var row := HBoxContainer.new()
		row.name = "Board_" + str(o["key"])
		row.add_theme_constant_override("separation", 14)
		var mine: bool = not board_job.is_empty() and str(board_job.get("key", "")) == str(o["key"]) and str(board_job["kind"]) == str(o["kind"]) and str(board_job["sys"]) == str(o["sys"])
		var e: Dictionary = FleetCatalog.get_entry(str(o["id"]))
		var pic := TextureRect.new()
		pic.custom_minimum_size = Vector2(96, 96)
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		if ResourceLoader.exists(str(e.get("token", ""))): pic.texture = load(str(e["token"]))
		if bool(o.get("random", false)):   # (nobody knows which ship it is)
			var qm := _label(64, CYAN)
			qm.text = "?"
			qm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			qm.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			qm.set_anchors_preset(Control.PRESET_FULL_RECT)
			pic.add_child(qm)
		row.add_child(tier_frame(pic, Data.tier_of_pay(int(o["pay"]))))
		var t := _label(Data.BOARD_FONT, CYAN)
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		t.text = "%s\n%s\nReward %d cr  ·  %s" % [str(o["title"]), str(o["brief"]), int(o["pay"]), difficulty_text(int(o["pay"]))]
		row.add_child(t)
		# v13.10 (owner: "set it up the same way, so it follows the same rules"): like the other jobs: MISSION BRIEF (read
		# out by the coordinator), then ACCEPT / DECLINE; the job you hold shows CONTINUE / DISENGAGE.
		var key := "bj:" + str(o["key"])
		var hear := func(): read_job(o)
		_tap_to_hear([row.get_child(0), t], key, hear)
		row.add_child(_board_buttons("Take_" + row.name, key, mine, "" if bool(o["ready"]) else "NOT BUILT YET",
			func():
				var had := ""
				if not GS.mission.is_empty() or not GS.bounty.is_empty(): had = " " + Missions.disengage()
				board_job = (o as Dictionary).duplicate(true)
				board_job["pt"] = randi() % 3
				if bool(o.get("random", false)): BoardingJobs.deal_random(board_job)   # a new ship each time the job is taken, outside and inside
				var mk := FleetCatalog.model_key(str(board_job.get("id", "")))
				# v13.569 (owner: "it needs to be loading while far away ... a fully scaled ship waiting for me"): the ship
				# you will SEE comes down first, alone at the front of the line; its rooms follow in order behind it
				# (they all started at once, so the outside model shared the line with ~80 MB of rooms and arrived late)
				Packs.request(ShipFactory.pack_of(mk) if ShipFactory.pack_of(mk) != "" else "faction_fleet")   # v13.236 (owner): start loading the target ship as the job is taken (v13.535: only its faction's pack)
				Packs.queue(Boarding.interior_packs(str(board_job.get("id", ""))))   # v13.535 (owner: "it loaded forever"): its rooms too, while you fly there
				if ShipFactory.has_real_model(mk): ResourceLoader.load_threaded_request(str(ShipFactory.entry(mk)[0]))
				status.text = "Boarding job accepted: %s.%s" % [str(o["title"]), had]
				_note_giver()
				if board_pick != key: read_job(o)
				board_pick = ""
				show_screen("boarding"),
			func():
				board_job = {}
				status.text = "Boarding job dropped."
				board_pick = ""
				show_screen("boarding"), hear))
		v.add_child(_row_frame(row, mine or board_pick == key))

func _missions_page() -> void:
	var v := _scroll_box()
	_board_head(v, "missions")
	var l := _label(17, Color(1, 1, 1))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var co: Dictionary = Factions.coordinator(Factions.owner_of(base, Data.SYSTEMS[GS.system_id]))
	l.text = "Work for %s%s. Tap a job to hear it; ACCEPT takes it (a gold waypoint leads you through it). DISENGAGE drops the job you have." % [base["name"], (", from %s" % co["name"]) if not co.is_empty() else ""]
	v.add_child(l)
	if _board_locked(v): return
	var jobs: Array = Missions.offers(GS.system_id, base["id"], Factions.owner_of(base, Data.SYSTEMS[GS.system_id]), "planet" if str(base.get("kind", "station")) == "planet" else "station")   # v1.9b
	jobs.sort_custom(func(a, b): return int(a["pay"]) < int(b["pay"]))   # v11.13 (owner): easiest first, each one harder than the one before
	for o in jobs:
		var row := HBoxContainer.new()
		row.name = "Job_" + str(o["kind"]) + ("_hard" if o.get("hard", false) else "")
		row.add_theme_constant_override("separation", 14)
		var mine: bool = Missions.is_current(o)
		row.add_child(tier_frame(_mission_icon(o), Data.tier_of_pay(int(o["pay"]))))   # v1.9k (owner): every job has a picture; v1.9m: in its difficulty colour
		var t := _label(Data.BOARD_FONT, CYAN)
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		t.text = "%s\n%s\nReward %d cr  ·  %s" % [str(o["title"]).to_upper(), o["brief"], int(o["pay"]), difficulty_text(int(o["pay"]))]   # v11.13 (owner): difficulty and reward
		row.add_child(t)
		var key := "j:" + row.name
		var hear := func(): read_job(o)
		_tap_to_hear([row.get_child(0), t], key, hear)
		row.add_child(_board_buttons("Take_" + row.name, key, mine, "",
			func():
				var had := str(GS.mission.get("title", "")) if not GS.mission.is_empty() else ""
				var said_j := Missions.toggle(o) if not Missions.is_current(o) else status.text
				if Missions.is_current(o): board_job = {}   # v13.10: one job at a time
				status.text = (("Mission accepted: %s." % str(o["title"])) + ((" Disengaged: %s." % had) if had != "" else "")) if Missions.is_current(o) else said_j   # v11.97 (owner): just say it was accepted (v12.60: and what was dropped)
				_note_giver()
				if Missions.is_current(o) and board_pick != key: read_job(o)   # v1.7p: read out when taken (unless just heard)
				board_pick = ""
				show_screen("missions"),
			func():
				status.text = Missions.disengage()
				board_pick = ""
				show_screen("missions"), hear))
		v.add_child(_row_frame(row, mine or board_pick == key))

## v1.5f: YOUR SHIP: weapons and the hold (and the job you carry, which can be dropped here).
## v12.61 (owner: "in the pilot's quarters you can set home point"): where you're towed to when you're shot down.
## Every dock you use sets it on its own; SET HOME POINT here pins it to this dock (docking elsewhere won't move it).
func _home_row(v: Control) -> void:
	var here := str(base.get("id", ""))
	var hl := _label(18, Color(0.45, 1.0, 0.6))
	hl.name = "HomePoint"
	hl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var hn := home_name()
	hl.text = "HOME POINT: %s%s" % [hn if hn != "" else "none", "  (pinned)" if GS.home_pinned else "  (moves to every dock you use)"]
	v.add_child(hl)
	var hb := Button.new()
	hb.name = "SetHome"
	hb.custom_minimum_size = Vector2(0, 56)
	var pinned_here: bool = GS.home_pinned and str(GS.respawn.get("id", "")) == here
	hb.text = "HOME POINT SET HERE  ·  UNPIN" if pinned_here else "SET HOME POINT HERE"
	hb.add_theme_color_override("font_color", Color(0.45, 1.0, 0.6))
	hb.pressed.connect(func():
		if pinned_here:
			GS.home_pinned = false
			status.text = "Home point unpinned: it moves to every dock you use again."
		else:
			status.text = set_home_here()
		show_screen("ship"))
	v.add_child(hb)

func home_name() -> String:
	var r: Dictionary = GS.respawn
	if r.is_empty(): return ""
	if bool(r.get("surface", false)):
		for l in Surface.PLANETS.get(str(r.get("planet", "")), {}).get("locations", []): if str(l.get("id", "")) == str(r["id"]): return "%s (%s)" % [l["name"], Surface.PLANETS[str(r["planet"])]["name"]]
	var sy: Dictionary = Data.SYSTEMS.get(str(r.get("sys", "")), {})
	return str(sy.get("station", {}).get("name", r.get("id", ""))) if not sy.is_empty() else str(r.get("id", ""))

func set_home_here() -> String:
	var m = get_tree().current_scene
	if m != null and m.has_method("record_home"): m.record_home(base, true)
	GS.learn_tip("home")
	GS.save_game()
	return "Home point set: %s. If you're shot down, the tug brings you back here." % base.get("name", "this dock")

# ---------------------------------------------------------------- v12.67: the LOADOUT bench (scripts/loadout.gd)
## (owner's spec) Drag a weapon onto a mount on the live 3D model (or tap the weapon, then the mount); a fit that
## doesn't work is refused and says why. The armor parts swap with < >. Weight, energy and what they do show live.
var lo_frame := "ship"
var lo_quarters := false    # v13.09 (owner): the Pilot Gear Store opened from MY QUARTERS (pilot only, BACK = quarters)
var lo_creator := false     # v12.90 (owner): the PILOT CREATOR (a new pilot: who you are and your clothes, then START FLYING)
var lo_set := 0
var lo_pick := ""        # the weapon picked by a tap (then tap a mount)
var lo_note := ""        # the last change, said on the page
var lo_targets := {}     # mount -> its button over the model (tests)
var lo_view: SubViewport = null
## v12.72 (owner's mock-ups: "HOMELANCER MECH GARAGE" / "SHIP GARAGE"): the whole screen is the faction's hangar with
## your mech / ship / pilot on its platform (live 3D: drag to turn, wheel or ZOOM to zoom). Left: the categories
## (head, core, arms, legs, weapons, back pack, paint...). Lower left: the STATUS panel. Right: the selection list
## (icon, name, price) and the picked item's bars (damage, range, fire rate, energy) with BUY / EQUIP. Picking a mount
## zooms the camera to it; equipping clicks the weapon on with a blue flash, then the camera pulls back. Bottom bar:
## ROTATE · ZOOM · COMPARE · BACK · EQUIP (and FRONT / SIDE / REAR / DETAIL views for the ship).
var lo_slot := ""            # the mount picked (weapons)
var lo_nodes_view := {}      # the preview's weapon nodes by mount (tests)
var lo_cat := "weapons"      # the category on the left
var lo_sel := ""             # the item highlighted in the right list
var lo_compare := true       # COMPARE: the slot's current item shows as a grey bar behind
var gar := {}                # the garage's live nodes
var gar_cam := {"yaw": PI + 0.55, "pitch": 0.16, "dist": 24.0, "focus": Vector3.ZERO}
var gar_goal := {}           # where the camera is heading (eased to)
var gar_spin := true         # ROTATE: the camera circles slowly
var gar_drag := false
var gar_back_t := 0.0        # s until the camera pulls back after a weapon is fitted

const GAR_BLUE := Color(0.22, 0.62, 1.0)
const GAR_HI := Color(0.55, 0.85, 1.0)
const GAR_GOLD := Color(1.0, 0.8, 0.32)

func _gar_cats() -> Array:
	match lo_frame:
		"mech": return [["head", "Head"], ["core", "Core"], ["arms", "Arms"], ["legs", "Legs"], ["weapons", "Weapons"], ["paint", "Paint / Decals"]]   # v14.1 (owner: "get rid of the 2nd weapon set"): no Back Pack / Weapon Set 2
		"ship": return [["weapons", "Weapons"], ["hull", "Hull"], ["wings", "Wings"], ["engines", "Engines"], ["paint", "Paint / Decals"]]
	# v12.74 (owner's PILOT GEAR STORE mock-up)
	# v12.75 (owner's "DYNAMIC PILOT EQUIPMENT CAMERA SYSTEM"): the seven equipment categories (+ who you are)
	# v13.08 (owner: "body, lower body, gloves, helmet, shoes, boots ... the camera automatically does a zoom to that section"): + Gloves, Boots
	return [["body", "Pilot"], ["helmet", "Helmet"], ["upper", "Upper Uniform"], ["gloves", "Gloves"], ["lower", "Lower Uniform"], ["boots", "Boots"], ["weapons", "Primary Weapon"], ["sidearm", "Secondary Weapon"], ["booster", "Booster Pack"], ["tactical", "Tactical Gear"]]

func _gar_bg() -> String:
	var fac := str(Factions.owner_of(base, Data.SYSTEMS[GS.system_id])).to_lower()
	for k in ["unity", "savagers", "covenant"]:   # (v12.73, owner: not the Imperium mech bay: it has a mech painted in it)
		if fac == k: return "res://assets/garage/hangar_%s.jpg" % k
	return "res://assets/garage/hangar_unity.jpg"

## the garage's buttons: dark glass, a blue edge; lit blue when on
func _gar_style(b: Button, big := false) -> void:
	for st in ["normal", "hover", "pressed", "disabled", "focus"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = {"normal": Color(0.02, 0.07, 0.14, 0.86), "hover": Color(0.05, 0.16, 0.32, 0.92), "pressed": Color(0.08, 0.34, 0.72, 0.95), "disabled": Color(0.03, 0.06, 0.1, 0.7), "focus": Color(0, 0, 0, 0)}[st]
		sb.border_color = Color(GAR_HI, 0.95) if st in ["pressed", "hover"] else Color(GAR_BLUE, 0.6 if st != "disabled" else 0.25)
		sb.set_border_width_all(2 if big or st == "pressed" else 1)
		sb.set_corner_radius_all(4)
		sb.content_margin_left = 12
		sb.content_margin_right = 12
		if st == "focus": sb.draw_center = false
		b.add_theme_stylebox_override(st, sb)
	if b.toggle_mode and b.button_pressed: b.add_theme_stylebox_override("normal", b.get_theme_stylebox("pressed"))
	b.add_theme_color_override("font_color", Color(0.9, 0.96, 1.0))
	b.add_theme_color_override("font_disabled_color", Color(0.55, 0.62, 0.7))

func _gar_panel(r: Rect2, nm: String) -> Panel:
	var p := Panel.new()
	p.name = nm
	p.position = r.position
	p.size = r.size
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.01, 0.05, 0.11, 0.84)
	sb.border_color = Color(GAR_BLUE, 0.75)
	sb.set_border_width_all(2)
	tech_cut(sb, 14)
	p.add_theme_stylebox_override("panel", sb)
	return p

func _loadout_page() -> void:
	var S: Vector2 = get_viewport_rect().size
	_gar_close()
	if not visibility_changed.is_connected(_gar_vis): visibility_changed.connect(_gar_vis)
	var layer := CanvasLayer.new()   # (over the whole station screen: its own title, credits and BACK)
	layer.name = "GarageLayer"
	layer.layer = 110
	add_child(layer)
	var root := Control.new()
	root.name = "Garage"
	root.position = Vector2.ZERO
	root.size = S
	layer.add_child(root)
	gar = {"root": root, "S": S}
	var lo := Loadout.current(lo_frame)
	lo_set = clampi(lo_set, 0, (lo["sets"] as Array).size() - 1)
	var cats: Array = _gar_cats().map(func(c): return c[0])
	if not (lo_cat in cats): lo_cat = "weapons"
	var slots: Array = (Loadout.MOUNTS[lo_frame] as Dictionary).keys().filter(func(m): return not Loadout.MOUNTS[lo_frame][m].get("stow", false))
	if not (lo_slot in slots): lo_slot = str(slots[0])
	# the hangar picture, edge to edge
	var bg := TextureRect.new()
	bg.name = "GarBg"
	bg.texture = load(_gar_bg())
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bg)
	var shade := TextureRect.new()   # darker at the top and the bottom, so the panels read
	var gt := GradientTexture2D.new()
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(0, 1)
	var gr := Gradient.new()
	gr.offsets = PackedFloat32Array([0.0, 0.22, 0.7, 1.0])
	gr.colors = PackedColorArray([Color(0, 0.02, 0.06, 0.75), Color(0, 0.02, 0.06, 0.15), Color(0, 0.02, 0.06, 0.1), Color(0, 0.02, 0.06, 0.7)])
	gt.gradient = gr
	shade.texture = gt
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(shade)
	# the live model on the platform
	var svc := SubViewportContainer.new()
	svc.name = "LoStage"
	svc.stretch = true
	svc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	svc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(svc)
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_2X
	svc.add_child(vp)
	lo_view = vp
	var pivot := Node3D.new()
	pivot.name = "LoPivot"
	vp.add_child(pivot)
	var model := _lo_model()
	model.name = "LoModel"
	pivot.add_child(model)
	var bb0: AABB = ShipFactory._aabb(model, Transform3D.IDENTITY)
	var span: float = maxf(bb0.size.x, maxf(bb0.size.y, bb0.size.z))
	if span > 0.01: pivot.scale = Vector3.ONE * (12.0 / span)
	var k: float = pivot.scale.x
	pivot.position = -bb0.get_center() * k
	if lo_frame == "ship": pivot.position.y = -4.4 - bb0.position.y * k   # (a ship rests low on the pad)
	else: pivot.position.y = -6.0 - bb0.position.y * k                   # (feet on the pad)
	lo_nodes_view = Loadout.dress(model, _lo_view_set(lo))
	var cam := Camera3D.new()
	cam.name = "GarCam"
	cam.fov = 40.0
	vp.add_child(cam)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, 35, 0)
	sun.light_energy = 1.5
	vp.add_child(sun)
	var rim := DirectionalLight3D.new()   # the hangar's blue light from behind
	rim.rotation_degrees = Vector3(-20, 200, 0)
	rim.light_color = Color(0.45, 0.7, 1.0)
	rim.light_energy = 1.1
	vp.add_child(rim)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.55, 0.65, 0.85)
	env.environment.ambient_light_energy = 0.75
	vp.add_child(env)
	gar["cam"] = cam
	gar["model"] = model
	gar["pivot"] = pivot
	# drag to turn, wheel / pinch to zoom (the open middle of the screen)
	var orbit := Control.new()
	orbit.name = "GarOrbit"
	orbit.position = Vector2(300, 110)
	orbit.size = Vector2(maxf(100.0, S.x - 300 - 470), maxf(100.0, S.y - 110 - 250))
	orbit.mouse_filter = Control.MOUSE_FILTER_STOP
	orbit.gui_input.connect(_gar_input)
	root.add_child(orbit)
	# the title
	var title := Control.new()
	title.name = "GarTitle"
	title.position = Vector2(24, 14)
	title.size = Vector2(440, 70)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.draw.connect(func(): _gar_draw_title(title))
	root.add_child(title)
	# MECH / SHIP / PILOT
	var tabs := HBoxContainer.new()
	tabs.position = Vector2(30, 92)
	tabs.add_theme_constant_override("separation", 6)
	root.add_child(tabs)
	for fr in ([] if lo_creator or lo_quarters else (["mech", "ship", "pilot"] if Data.PILOT_OUTFITS else ["mech", "ship"])):   # (v13.67: no PILOT tab while PILOT_OUTFITS is off)   # (v12.90: the creator is the pilot only)
		var fb := Button.new()
		fb.name = "LoFrame_" + fr
		fb.text = fr.to_upper()
		fb.toggle_mode = true
		fb.button_pressed = fr == lo_frame
		fb.custom_minimum_size = Vector2(80, 38)
		fb.add_theme_font_size_override("font_size", Data.ts(15))
		fb.pressed.connect(func(): lo_frame = fr; lo_pick = ""; lo_slot = ""; lo_sel = ""; lo_cat = "weapons"; gar_cam = {}; show_screen("loadout"))
		_gar_style(fb)
		tabs.add_child(fb)
	# the categories
	var cl := _gar_panel(Rect2(24, 140, 252, 46.0 * _gar_cats().size() + 16.0), "LoCats")
	root.add_child(cl)
	var cy := 8.0
	for c in _gar_cats():
		var cb := Button.new()
		cb.name = "LoCat_" + str(c[0])
		cb.flat = true
		cb.position = Vector2(6, cy)
		cb.size = Vector2(240, 42)
		cb.mouse_filter = Control.MOUSE_FILTER_STOP
		var ck := str(c[0])
		var on: bool = ck == lo_cat
		cb.draw.connect(func(): _gar_draw_cat(cb, ck, str(c[1]), on))
		cb.pressed.connect(func(): _gar_pick_cat(ck))
		cl.add_child(cb)
		cy += 46.0
	# the status panel
	var st := _gar_panel(Rect2(296, S.y - 236, 300, 166), "LoStatus")
	root.add_child(st)
	gar["status"] = st
	_gar_status()
	# the selection panel
	var rp := _gar_panel(Rect2(S.x - 456, 96, 432, S.y - 96 - 72), "LoRight")
	root.add_child(rp)
	gar["right"] = rp
	_gar_right()
	# the note (what the last change did) and the bottom bar
	var nl := _label(14, GOLD)
	nl.name = "LoNote"
	nl.position = Vector2(300, 92)
	nl.size = Vector2(S.x - 300 - 480, 44)
	nl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nl.text = lo_note
	root.add_child(nl)
	gar["note"] = nl
	var hb := HBoxContainer.new()
	hb.name = "GarHints"
	hb.add_theme_constant_override("separation", 6)
	root.add_child(hb)
	var hints: Array = [["rotate", "⟳ ROTATE"], ["zoom", "⊕ ZOOM"], ["compare", "⇆ COMPARE"], ["back", "✕ BACK"], ["equip", "△ EQUIP"]]
	if lo_frame == "ship": hints = [["front", "FRONT"], ["side", "SIDE"], ["rear", "REAR"], ["detail", "DETAIL"]] + hints
	if lo_frame == "pilot": hints = [["main", "MAIN VIEW"], ["front", "FRONT"], ["side", "SIDE"], ["rear", "REAR"]] + hints
	if lo_creator: hints = hints.filter(func(h): return h[0] != "back") + [["start", "▶ START FLYING"]]   # v12.90
	for h in hints:
		var b := Button.new()
		b.name = "GarHint_" + str(h[0])
		b.text = str(h[1])
		b.add_theme_font_size_override("font_size", Data.ts(13))
		b.custom_minimum_size = Vector2(0, 34)
		var hk := str(h[0])
		if hk == "rotate": b.toggle_mode = true; b.button_pressed = gar_spin
		if hk == "compare": b.toggle_mode = true; b.button_pressed = lo_compare
		b.pressed.connect(func(): _gar_hint(hk))
		_gar_style(b)
		if hk == "start":   # v12.90: the creator's way out, gold
			b.custom_minimum_size = Vector2(190, 34)
			b.add_theme_color_override("font_color", GAR_GOLD)
		hb.add_child(b)
	hb.reset_size()
	hb.position = Vector2(S.x - 24 - hb.size.x, S.y - 58)
	if gar_cam.is_empty() or not gar_cam.has("dist"):
		gar_goal = {}
		_gar_view("main", true)
	_gar_preview_suit()
	_gar_tick(0.0)

## v13.09: the Pilot Gear Store from MY QUARTERS: your pilot on the pad, helmet / uniform / gloves / boots with the camera zoom.
func open_quarters_gear() -> void:
	lo_creator = false
	lo_frame = "pilot"
	lo_cat = "helmet"
	lo_pick = ""
	lo_slot = ""
	lo_sel = ""
	gar_cam = {}
	lo_note = ""
	lo_quarters = true
	show_screen("loadout")
	_gar_cat_camera()

## v12.90: open the PILOT CREATOR: the Pilot Gear Store on its own (no MECH / SHIP tabs, no BACK), starting on who you are.
func start_creator() -> void:
	lo_creator = true
	lo_frame = "pilot"
	lo_cat = "body"
	lo_sel = ""
	lo_slot = ""
	gar_cam = {}
	lo_note = "Welcome, %s. Pick who you are, then your helmet, uniform, booster and gear. START FLYING when you're ready." % (GS.pilot_name if GS.pilot_name != "" else "pilot")
	show_screen("loadout")

func _gar_vis() -> void:   # (a CanvasLayer doesn't hide with the hub: it goes when the hub does)
	var l := get_node_or_null("GarageLayer") as CanvasLayer
	if l != null: l.visible = visible and screen == "loadout"

func _gar_close() -> void:
	gar = {}
	var old := get_node_or_null("GarageLayer")
	if old != null:
		remove_child(old)
		old.queue_free()

func _gar_draw_title(c: Control) -> void:
	var f: Font = get_theme_default_font() if get_theme_default_font() != null else ThemeDB.fallback_font
	var a := Vector2(30, 6)   # the mark: a sharp triangle over a broken one (original)
	c.draw_colored_polygon(PackedVector2Array([a + Vector2(0, 0), a + Vector2(30, 52), a + Vector2(-30, 52)]), Color(GAR_BLUE, 0.95))
	c.draw_colored_polygon(PackedVector2Array([a + Vector2(0, 16), a + Vector2(17, 46), a + Vector2(-17, 46)]), Color(0.02, 0.06, 0.12))
	c.draw_colored_polygon(PackedVector2Array([a + Vector2(-30, 52), a + Vector2(-6, 40), a + Vector2(6, 40), a + Vector2(30, 52)]), Color(GAR_HI, 0.9))
	c.draw_string(f, Vector2(74, 34), "HOMELANCER", HORIZONTAL_ALIGNMENT_LEFT, -1, 32, Color(0.95, 0.98, 1.0))
	var sub: String = {"mech": "MECH GARAGE", "ship": "SHIP GARAGE", "pilot": "PILOT GEAR STORE"}[lo_frame]
	if lo_quarters: sub = "PILOT'S QUARTERS  ·  GEAR STORE"   # v13.09
	if lo_creator: sub = "PILOT CREATOR  ·  %s" % (GS.pilot_name.to_upper() if GS.pilot_name != "" else "NEW PILOT")   # v12.90
	c.draw_string(f, Vector2(76, 60), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color(0.75, 0.88, 1.0))

func _gar_draw_cat(b: Control, key: String, txt: String, on: bool) -> void:
	var r := Rect2(Vector2.ZERO, b.size)
	if on:
		b.draw_rect(r, Color(0.08, 0.32, 0.7, 0.85))
		b.draw_rect(r, Color(GAR_HI, 0.95), false, 2.0)
	b.draw_line(Vector2(8, r.size.y), Vector2(r.size.x - 8, r.size.y), Color(1, 1, 1, 0.08), 1.0)
	_gar_cat_icon(b, Vector2(26, r.size.y * 0.5), key, Color(0.85, 0.93, 1.0) if not on else Color.WHITE)
	var f: Font = get_theme_default_font() if get_theme_default_font() != null else ThemeDB.fallback_font
	b.draw_string(f, Vector2(58, r.size.y * 0.5 + 7), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color.WHITE if on else Color(0.85, 0.92, 1.0))

## the category icons (drawn: helmet, chest, arm, legs, gun, pack, brush, hull, wing, engine, suit)
func _gar_cat_icon(c: Control, m: Vector2, key: String, col: Color) -> void:
	match key:
		"head", "suit", "body", "helmet":
			c.draw_circle(m + Vector2(0, -2), 10, col)
			c.draw_rect(Rect2(m + Vector2(-7, -4), Vector2(14, 4)), Color(0.05, 0.1, 0.2))
			c.draw_rect(Rect2(m + Vector2(-6, 7), Vector2(12, 5)), col)
		"core", "hull", "tactical", "upper":
			c.draw_colored_polygon(PackedVector2Array([m + Vector2(-12, -9), m + Vector2(12, -9), m + Vector2(9, 8), m + Vector2(0, 12), m + Vector2(-9, 8)]), col)
			c.draw_circle(m, 3.5, Color(0.2, 0.6, 1.0))
		"arms":
			c.draw_rect(Rect2(m + Vector2(-12, -10), Vector2(9, 9)), col)
			c.draw_rect(Rect2(m + Vector2(-6, -3), Vector2(7, 14)), col)
			c.draw_rect(Rect2(m + Vector2(3, 4), Vector2(9, 7)), col)
		"legs", "lower":
			for sx in [-1.0, 1.0]:
				c.draw_rect(Rect2(m + Vector2(sx * 6 - 4, -11), Vector2(8, 11)), col)
				c.draw_rect(Rect2(m + Vector2(sx * 6 - 5, 1), Vector2(10, 10)), col)
		"weapons", "backpack", "sidearm", "booster":
			if key == "booster":
				c.draw_rect(Rect2(m + Vector2(-9, -11), Vector2(18, 18)), col)
				for sx in [-5.0, 5.0]: c.draw_circle(m + Vector2(sx, 10), 3.5, Color(0.3, 0.7, 1.0))
				return
			var ln := 28.0 if key != "sidearm" else 18.0
			c.draw_rect(Rect2(m + Vector2(-ln * 0.5, -5), Vector2(ln, 6)), col)
			c.draw_rect(Rect2(m + Vector2(-8, 1), Vector2(6, 9)), col)
			if key == "backpack": c.draw_rect(Rect2(m + Vector2(-10, -12), Vector2(20, 5)), col)
		"wings":
			c.draw_colored_polygon(PackedVector2Array([m + Vector2(-14, 8), m + Vector2(0, -10), m + Vector2(14, 8), m + Vector2(0, 3)]), col)
		"engines":
			c.draw_circle(m, 10, col)
			c.draw_circle(m, 5, Color(0.25, 0.65, 1.0))
		_:
			c.draw_circle(m, 10, col)
			c.draw_circle(m + Vector2(4, -3), 3, Color(0.05, 0.1, 0.2))

func _gar_pick_cat(key: String) -> void:
	lo_sel = ""
	if key == "backpack":   # (the second weapon set: stowed on the back / in the hull until you SWAP)
		lo_set = 1
		lo_cat = "backpack"
	elif key == "weapons":
		lo_set = 0
		lo_cat = "weapons"
		if lo_frame == "pilot": lo_slot = "R_Hand"
	elif key == "sidearm":
		lo_set = 0
		lo_cat = "sidearm"
		lo_slot = "Sidearm"
	else: lo_cat = key
	show_screen("loadout")
	_gar_cat_camera()

## v12.75 (owner's spec: "the camera must automatically reposition to show the selected equipment clearly"): per
## category it eases to the part: the head, the chest and shoulders, the legs, the gun hand, the hip, round to the back
## for the booster, the belt for tactical gear. Drag still turns it; FRONT / SIDE / REAR look at the same part.
const GAR_CAT_CAM := {"helmet": [4.6, 0.06], "upper": [7.5, 0.1], "gloves": [3.6, 0.04], "lower": [9.0, 0.02], "boots": [4.4, -0.12], "weapons": [7.0, 0.08], "sidearm": [5.5, 0.0], "booster": [7.5, 0.18], "tactical": [6.5, 0.05]}
func _gar_cat_camera() -> void:
	if lo_frame != "pilot" or gar.is_empty() or not is_instance_valid(gar.get("model")): return
	if not GAR_CAT_CAM.has(lo_cat):
		_gar_view("main", false)
		return
	var model: Node3D = gar["model"]
	var fp: Vector3
	var side := "front"
	if lo_cat in ["weapons", "sidearm"] and lo_nodes_view.has(lo_slot) and is_instance_valid(lo_nodes_view[lo_slot]):
		fp = (lo_nodes_view[lo_slot] as Node3D).global_position
	else:
		var f: Array = PilotGear.focus(model, lo_cat)
		fp = f[0]
		side = f[1]
	var cc: Array = GAR_CAT_CAM[lo_cat]
	gar_spin = false
	gar_back_t = 0.0
	var yaw := PI + (0.45 if lo_cat in ["weapons", "sidearm"] else 0.3)
	if side == "back": yaw = 0.35
	_gar_goal_set({"focus": fp, "dist": float(cc[0]), "pitch": float(cc[1]), "yaw": yaw})

func _gar_weapons_mode() -> bool: return lo_cat in ["weapons", "backpack", "sidearm"]

## the STATUS panel (numbers from the loadout's totals)
func _gar_status() -> void:
	var st: Panel = gar.get("status")
	if st == null or not is_instance_valid(st): return
	for c in st.get_children():
		st.remove_child(c)
		c.queue_free()
	var lo := Loadout.current(lo_frame)
	var t := Loadout.totals(lo)
	var dps := 0.0
	for m in Loadout.active_set(lo):
		var w := Loadout.weapon(str(Loadout.active_set(lo)[m]))
		dps += float(w.get("damage", 0.0)) * float(w.get("rate", 0.0))
	var rows: Array = []
	if lo_frame == "pilot":   # v12.74: ARMOR · SHIELD · STAMINA · MOBILITY
		var shd := 0.0
		for sl in Loadout.SLOTS["pilot"]: shd += float(Loadout.part("pilot", sl, str(lo["parts"].get(sl, ""))).get("shield", 0.0))
		rows = [["ARMOR", float(t["armor"]) * 30.0, 1800.0], ["SHIELD", shd * 40.0, 1800.0], ["STAMINA", float(t["gen"]) * 22.0, 1500.0], ["MOBILITY", float(t["boost"]) * 1000.0, 1600.0]]
	elif lo_frame == "ship":
		var sh: Dictionary = GS.ship()
		rows = [["HULL", float(sh.get("hull", 100)) + float(t["armor"]) * 4.0, 1200.0], ["SHIELD", float(sh.get("shield", 60)), 600.0],
			["MAX SPEED", float(sh.get("speed", 45.0)) * float(t["speed"]) * 10.0, 900.0], ["MANEUVER", float(sh.get("turn", 1.5)) * 50.0, 100.0], ["ATK", dps * 10.0, 3000.0]]
	else:
		rows = [["ATK", dps * 10.0, 3000.0], ["DEF", float(t["armor"]) * 10.0, 2500.0], ["EN", float(t["gen"]) * 6.0, 1500.0], ["MOBILITY", float(t["speed"]) * 320.0, 400.0]]
	var hd := _label(15, Color.WHITE)
	hd.text = {"mech": "MECH STATUS", "ship": "SHIP STATUS", "pilot": "PILOT STATUS"}[lo_frame]
	hd.position = Vector2(14, 6)
	st.add_child(hd)
	var y := 32.0
	for r in rows:
		var bar := Control.new()
		bar.position = Vector2(14, y)
		bar.size = Vector2(272, 20)
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var rr: Array = r
		bar.draw.connect(func(): _gar_bar(bar, str(rr[0]), float(rr[1]), float(rr[2]), -1.0, "%d" % int(rr[1])))
		st.add_child(bar)
		y += 21.0
	var tl := _label(12, Color(0.8, 0.9, 1.0) if not bool(t["blocked"]) else Color(1.0, 0.45, 0.4))
	tl.name = "LoTotals"
	tl.position = Vector2(14, y + 2)
	tl.text = "WEIGHT %.0f / %.0f%s · ENERGY %.0f / %.0f%s" % [t["weight"], t["cap"], " SLOW" if float(t["over_w"]) > 0.0 else "", t["energy"], t["gen"], " BLOCKED" if bool(t["blocked"]) else ""]
	st.add_child(tl)

## one stat bar: label, value bar (blue), and the slot's current value behind it (grey) when comparing
func _gar_bar(c: Control, lbl: String, v: float, mx: float, before: float, txt: String) -> void:
	var f: Font = get_theme_default_font() if get_theme_default_font() != null else ThemeDB.fallback_font
	var w := c.size.x
	c.draw_string(f, Vector2(0, 15), lbl, HORIZONTAL_ALIGNMENT_LEFT, w * 0.34, 14, Color(0.88, 0.94, 1.0))
	var r := Rect2(w * 0.36, 6, w * 0.44, 8)
	c.draw_rect(r, Color(1, 1, 1, 0.08))
	if before >= 0.0 and lo_compare: c.draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(before / mx, 0.0, 1.0), r.size.y)), Color(0.65, 0.68, 0.72, 0.8))
	var col := GAR_BLUE
	if before >= 0.0 and lo_compare: col = Color(0.35, 0.95, 0.55) if v >= before else Color(1.0, 0.5, 0.35)
	c.draw_rect(Rect2(r.position + Vector2(0, 2 if before >= 0.0 and lo_compare else 0), Vector2(r.size.x * clampf(v / mx, 0.0, 1.0), r.size.y - (2 if before >= 0.0 and lo_compare else 0))), col)
	c.draw_string(f, Vector2(w * 0.82, 15), txt, HORIZONTAL_ALIGNMENT_RIGHT, w * 0.18, 14, Color.WHITE)

## the right panel: weapons (mounts, list, details, BUY / EQUIP) or parts (list, details, EQUIP)
func _gar_right() -> void:
	var rp: Panel = gar.get("right")
	if rp == null or not is_instance_valid(rp): return
	for c in rp.get_children():   # (removed now, freed after: a button may be the one being pressed)
		rp.remove_child(c)
		c.queue_free()
	lo_targets.clear()
	var lo := Loadout.current(lo_frame)
	var W: float = rp.size.x
	var hd := _label(20, Color.WHITE)
	hd.position = Vector2(16, 8)
	rp.add_child(hd)
	var cr := _label(16, GAR_GOLD)   # the credits
	cr.name = "LoCredits"
	cr.text = "◎ %s Credits" % _gar_num(GS.credits)
	cr.position = Vector2(W - 200, 12)
	cr.size = Vector2(186, 24)
	cr.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	rp.add_child(cr)
	if lo_cat == "paint":
		hd.text = "Paint / Decals"
		var pl := _label(15, Color(0.85, 0.92, 1.0))
		pl.position = Vector2(16, 50)
		pl.size = Vector2(W - 32, 80)
		pl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		pl.text = "Paint schemes and decals are coming. Your faction's colours for now."
		rp.add_child(pl)
		return
	if lo_cat in ["gloves", "boots"]:   # v13.08: a camera stop; no separate glove / boot pieces in the store yet
		hd.text = "Gloves" if lo_cat == "gloves" else "Boots"
		var gl := _label(15, Color(0.85, 0.92, 1.0))
		gl.name = "LoGearNote"
		gl.position = Vector2(16, 50)
		gl.size = Vector2(W - 32, 120)
		gl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		gl.text = ("Your gloves come with the body suit and the Upper Uniform for now." if lo_cat == "gloves" else "Your boots come with the body suit and the Lower Uniform for now.") + " Separate pieces join this list when their art is in."
		rp.add_child(gl)
		return
	if _gar_weapons_mode(): _gar_right_weapons(rp, lo, hd)
	elif lo_cat == "body": _gar_right_body(rp, hd)
	else: _gar_right_parts(rp, lo, hd)

func _gar_num(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "," + s.right(3) + out
		s = s.left(s.length() - 3)
	return ("-" if n < 0 else "") + s + out

func _gar_owned(wid: String) -> bool: return GS.god_mode or wid in GS.owned_weapons or str(AssetRegistry.ITEMS.get(wid, {}).get("kind", "")) == "weapon"

func _gar_right_weapons(rp: Panel, lo: Dictionary, hd: Label) -> void:
	var W: float = rp.size.x
	var H: float = rp.size.y
	hd.text = "Weapon Selection" + ("  ·  SET 2 (stowed)" if lo_set == 1 else "")
	var set_d: Dictionary = lo["sets"][lo_set]
	# the mounts: tap one (the camera goes to it)
	var mf := HFlowContainer.new()
	mf.position = Vector2(14, 44)
	mf.size = Vector2(W - 28, 40)
	mf.add_theme_constant_override("h_separation", 5)
	mf.add_theme_constant_override("v_separation", 5)
	rp.add_child(mf)
	for m in Loadout.MOUNTS[lo_frame]:
		var md: Dictionary = Loadout.MOUNTS[lo_frame][m]
		if md.get("stow", false): continue
		var tb := Button.new()
		tb.name = "LoMount_" + m
		tb.text = str(md["label"]).replace(" (top)", "").replace(" (belly)", "").to_upper() + (" ⤓" if lo_frame == "ship" and m in Loadout.HANG_MOUNTS else "")
		tb.toggle_mode = true
		tb.button_pressed = m == lo_slot
		tb.add_theme_font_size_override("font_size", Data.ts(11))
		tb.custom_minimum_size = Vector2(0, 28)
		tb.modulate = Color(1.0, 0.92, 0.6) if set_d.has(m) else Color(0.85, 0.92, 1.0)
		tb.tooltip_text = "%s: %s" % [md["label"], Loadout.weapon(str(set_d[m])).get("name", "") if set_d.has(m) else "empty"]
		tb.set_drag_forwarding(Callable(), func(_at, data): return data is Dictionary and data.has("lo_weapon"), func(_at, data): _lo_drop(m, str(data["lo_weapon"])))
		tb.pressed.connect(func(): _lo_tap_mount(m))
		_gar_style(tb)
		mf.add_child(tb)
		lo_targets[m] = tb
	# the list
	var ids: Array = []
	for wid in Loadout.all_weapons():
		var w := Loadout.weapon(str(wid))
		if w.is_empty() or not (lo_frame in (w["users"] as Array)): continue
		if not _gar_owned(str(wid)) and int(_gar_price(str(wid))) <= 0: continue
		ids.append(str(wid))
	ids.sort_custom(func(a, b): return [not _gar_owned(a), _gar_price(a)] < [not _gar_owned(b), _gar_price(b)])
	var cur := str(set_d.get(lo_slot, ""))
	if lo_sel == "" or not (lo_sel in ids): lo_sel = cur if cur in ids else (str(ids[0]) if not ids.is_empty() else "")
	var sc := ScrollContainer.new()
	sc.position = Vector2(12, 122)
	sc.size = Vector2(W - 24, maxf(120.0, H - 122 - 230))
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rp.add_child(sc)
	var list := VBoxContainer.new()
	list.name = "LoWeapons"
	list.custom_minimum_size = Vector2(W - 36, 0)
	list.add_theme_constant_override("separation", 3)
	sc.add_child(list)
	for wid2 in ids:
		var w2 := Loadout.weapon(wid2)
		var err := Loadout.fit_error(lo, lo_set, lo_slot, wid2)
		var row := Button.new()
		row.name = "LoWeapon_" + wid2
		row.custom_minimum_size = Vector2(W - 36, 40)
		row.flat = true
		row.tooltip_text = err if err != "" else "Fit on the %s" % Loadout.MOUNTS[lo_frame][lo_slot]["label"]
		var sel: bool = wid2 == lo_sel
		var on_slot: bool = wid2 == cur
		var owned := _gar_owned(wid2)
		row.draw.connect(func(): _gar_draw_row(row, w2, sel, on_slot, owned, err))
		row.set_drag_forwarding(func(_at):
			var pv := Label.new()
			pv.text = str(w2["short"])
			row.set_drag_preview(pv)
			return {"lo_weapon": wid2}, Callable(), Callable())
		row.pressed.connect(func(): _lo_select(wid2))
		list.add_child(row)
	# the picked weapon's details
	var dy: float = H - 222
	var w3 := Loadout.weapon(lo_sel)
	if w3.is_empty(): return
	_gar_item_preview(rp, Rect2(W - 98, dy - 6, 84, 74), "weapon", lo_sel)   # v12.75: the gun on its own
	var dn := _label(18, Color.WHITE)
	dn.name = "LoDetailName"
	dn.text = str(w3["name"])
	dn.position = Vector2(16, dy)
	dn.size = Vector2(W - 120, 26)
	dn.clip_text = true
	rp.add_child(dn)
	var users: Array = (w3["users"] as Array).map(func(u): return Loadout.USER_NAME[u])
	var dsub := _label(12, Color(0.7, 0.85, 1.0))
	dsub.text = "%s · %s · %s · %s" % [w3["wclass"], str(w3["class"]).capitalize(), "/".join(users), "∞ ammo" if int(w3["ammo"]) < 0 else "%d rds" % int(w3["ammo"])]
	dsub.position = Vector2(16, dy + 26)
	rp.add_child(dsub)
	var now := Loadout.weapon(cur) if cur != "" else {}
	var stats := [["Damage", "damage", 80.0, "%d"], ["Range", "range", 1500.0, "%d"], ["Fire Rate", "rate", 10.0, "%.1f"], ["Energy Use", "energy", 40.0, "%d"]]
	var yy := dy + 72
	for sdef in stats:
		var bar := Control.new()
		bar.position = Vector2(16, yy)
		bar.size = Vector2(W - 32, 20)
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sd: Array = sdef
		var v := float(w3.get(sd[1], 0.0))
		var bv: float = float(now.get(sd[1], 0.0)) if not now.is_empty() and cur != lo_sel else -1.0
		var vs: String = (str(sd[3]) % v) if str(sd[3]) == "%.1f" else (str(sd[3]) % int(v))
		bar.draw.connect(func(): _gar_bar(bar, str(sd[0]), v, float(sd[2]), bv, vs))
		rp.add_child(bar)
		yy += 22.0
	var err2 := Loadout.fit_error(lo, lo_set, lo_slot, lo_sel)
	var act := Button.new()
	act.position = Vector2(W * 0.5 - 110, H - 52)
	act.size = Vector2(220, 42)
	act.add_theme_font_size_override("font_size", Data.ts(17))
	_gar_style(act, true)
	if not _gar_owned(lo_sel):
		act.name = "LoBuy"
		act.text = "🛒  BUY  %s" % _gar_num(_gar_price(lo_sel))
		act.disabled = GS.credits < _gar_price(lo_sel)
		act.pressed.connect(func(): _gar_buy(lo_sel))
	elif lo_sel == cur:
		act.name = "LoEquipped"
		act.text = "EQUIPPED"
		act.disabled = true
	else:
		act.name = "LoEquip"
		act.text = "EQUIP"
		act.disabled = err2 != ""
		act.pressed.connect(func(): _lo_drop(lo_slot, lo_sel))
	rp.add_child(act)
	if err2 != "" and _gar_owned(lo_sel) and lo_sel != cur:
		var el := _label(11, Color(1.0, 0.55, 0.45))
		el.text = err2
		el.position = Vector2(16, H - 72)
		el.size = Vector2(W - 32, 18)
		el.clip_text = true
		rp.add_child(el)

func _gar_draw_row(b: Control, w: Dictionary, sel: bool, on_slot: bool, owned: bool, err: String) -> void:
	var r := Rect2(Vector2.ZERO, b.size)
	var f: Font = get_theme_default_font() if get_theme_default_font() != null else ThemeDB.fallback_font
	if sel:
		b.draw_rect(r, Color(0.06, 0.3, 0.68, 0.9))
		b.draw_rect(r, Color(GAR_HI, 1.0), false, 2.0)
	else: b.draw_rect(r, Color(1, 1, 1, 0.04))
	var a := 1.0 if err == "" or not owned else 0.5
	_lo_icon(b, Rect2(6, 4, 52, 32), str(w["icon"]), Color(w.get("color", Color(1, 0.6, 0.3)), a))
	b.draw_string(f, Vector2(68, 26), str(w["name"]), HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 68 - 104, 16, Color(1, 1, 1, a))
	var tag := "EQUIPPED" if on_slot else ("OWNED" if owned else _gar_num(_gar_price(str(w["id"]))))
	b.draw_string(f, Vector2(r.size.x - 100, 26), tag, HORIZONTAL_ALIGNMENT_RIGHT, 92, 16, Color(GAR_GOLD, a) if not (on_slot or owned) else Color(0.6, 0.95, 0.7, a))

func _gar_price(wid: String) -> int:
	var src: Dictionary = Data.WEAPONS.get(wid, Data.MOUNT_PODS.get(wid, {}))
	if not src.is_empty(): return int(src.get("price", 0))
	var w := Loadout.weapon(wid)
	return int(round((4000.0 + float(w.get("damage", 10.0)) * float(w.get("rate", 1.0)) * 120.0) / 500.0) * 500.0)

func _gar_buy(wid: String) -> void:
	var p := _gar_price(wid)
	if GS.credits < p:
		lo_note = "Not enough credits (%s needed)." % _gar_num(p)
		Sfx.play("ui_error", -6.0)   # v13.522
	else:
		GS.credits -= p
		GS.owned_weapons.append(wid)
		GS.save_game()
		Sfx.play("pickup", -8.0)
		lo_note = "Bought the %s. EQUIP puts it on the %s." % [Loadout.weapon(wid)["name"], Loadout.MOUNTS[lo_frame][lo_slot]["label"]]
		_refresh_credits()
	_gar_refresh()

func _gar_right_parts(rp: Panel, lo: Dictionary, hd: Label) -> void:
	var W: float = rp.size.x
	var H: float = rp.size.y
	var slot := lo_cat
	hd.text = "Item Selection" if lo_frame == "pilot" else "%s Parts" % slot.capitalize()
	var ids: Array = Loadout.parts_for(lo_frame, slot)
	var cur := str(lo["parts"].get(slot, ""))
	if lo_sel == "" or not (lo_sel in ids): lo_sel = cur
	var sc := ScrollContainer.new()
	sc.position = Vector2(12, 50)
	sc.size = Vector2(W - 24, maxf(110.0, H - 50 - 272))
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rp.add_child(sc)
	var list := VBoxContainer.new()
	list.custom_minimum_size = Vector2(W - 36, 0)
	list.add_theme_constant_override("separation", 3)
	sc.add_child(list)
	for pid in ids:
		var pd := Loadout.part(lo_frame, slot, str(pid))
		var row := Button.new()
		row.name = "LoPart_%s_%s" % [slot, pid]
		row.custom_minimum_size = Vector2(W - 36, 40)
		row.flat = true
		var sel: bool = str(pid) == lo_sel
		var on: bool = str(pid) == cur
		var pk := str(pid)
		row.draw.connect(func():
			var r := Rect2(Vector2.ZERO, row.size)
			var f: Font = get_theme_default_font() if get_theme_default_font() != null else ThemeDB.fallback_font
			if sel:
				row.draw_rect(r, Color(0.06, 0.3, 0.68, 0.9))
				row.draw_rect(r, Color(GAR_HI, 1.0), false, 2.0)
			else: row.draw_rect(r, Color(1, 1, 1, 0.04))
			_gar_cat_icon(row, Vector2(30, 20), slot, Color(0.85, 0.93, 1.0))
			row.draw_string(f, Vector2(64, 26), str(pd.get("name", pk)), HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 64 - 104, 16, Color.WHITE)
			var own: bool = _gear_owned(slot, pk)
			var tag := "EQUIPPED" if on else ("OWNED" if own and int(pd.get("price", 0)) > 0 else ("ARMOR %.0f" % float(pd.get("armor", 0.0)) if own else _gar_num(int(pd.get("price", 0)))))
			row.draw_string(f, Vector2(r.size.x - 100, 26), tag, HORIZONTAL_ALIGNMENT_RIGHT, 92, 15, Color(0.6, 0.95, 0.7) if on or (own and int(pd.get("price", 0)) > 0) else GAR_GOLD))
		row.pressed.connect(func(): lo_sel = pk; _gar_refresh(); _gar_preview_suit())
		list.add_child(row)
	var pd2 := Loadout.part(lo_frame, slot, lo_sel)
	var now := Loadout.part(lo_frame, slot, cur)
	var dy: float = H - 262
	_gar_item_preview(rp, Rect2(14, dy, 84, 84), slot, lo_sel)   # v12.75 (owner's spec): the item's own 3D preview
	var dn := _label(17, Color.WHITE)
	dn.name = "LoDetailName"
	dn.text = str(pd2.get("name", lo_sel))
	dn.position = Vector2(106, dy)
	dn.size = Vector2(W - 120, 24)
	dn.clip_text = true
	rp.add_child(dn)
	var pr: int = int(pd2.get("price", 0))
	var fit := str(pd2.get("fit", "any"))
	var dd := _label(12, Color(0.78, 0.88, 1.0))
	dd.name = "LoDetailDesc"
	dd.position = Vector2(106, dy + 24)
	dd.size = Vector2(W - 120, 58)
	dd.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dd.text = "%s%s\n%s" % [str(pd2.get("desc", "")), "" if fit == "any" else ("  (cut for women)" if fit == "female" else "  (cut for men)"), ("Price %s cr" % _gar_num(pr)) if pr > 0 else "Standard issue"]
	rp.add_child(dd)
	var yy := dy + 90
	var bars: Array = [["Armor", "armor", 140.0], ["Weight", "weight", 80.0], ["Energy", "energy", 40.0], ["Generator" if pd2.has("gen") else "Carries", "gen" if pd2.has("gen") else "cap", 400.0]]
	if lo_frame == "pilot":
		bars = [["Armor", "armor", 40.0], ["Shield", "shield", 20.0], ["Weight", "weight", 16.0], ["Heat Resist", "heat", 35.0]]
		if slot == "booster": bars = [["Armor", "armor", 10.0], ["Weight", "weight", 8.0], ["Energy", "energy", 12.0], ["Boost", "boost", 1.6]]
		elif slot == "tactical": bars = [["Armor", "armor", 10.0], ["Shield", "shield", 25.0], ["Weight", "weight", 8.0], ["Energy", "energy", 10.0]]
	for sdef in bars:
		var bar := Control.new()
		bar.position = Vector2(16, yy)
		bar.size = Vector2(W - 32, 19)
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sd: Array = sdef
		var v := float(pd2.get(sd[1], 0.0))
		var bv: float = float(now.get(sd[1], 0.0)) if lo_sel != cur else -1.0
		bar.draw.connect(func(): _gar_bar(bar, str(sd[0]), v, float(sd[2]), bv, ("%.2f" % v) if str(sd[1]) == "boost" else "%d" % int(v)))
		rp.add_child(bar)
		yy += 20.0
	# BUY puts it in your inventory; EQUIP puts it on (buying never equips by itself)
	var owned := _gear_owned(slot, lo_sel)
	var fit_err := ""
	if lo_frame == "pilot" and fit != "any" and fit != Loadout.pilot_sex(): fit_err = "Cut for %s: switch pilot under PILOT." % ("women" if fit == "female" else "men")
	var buy := Button.new()
	buy.name = "LoBuy"
	buy.position = Vector2(14, H - 52)
	buy.size = Vector2(W * 0.5 - 20, 42)
	buy.add_theme_font_size_override("font_size", Data.ts(16))
	_gar_style(buy, true)
	buy.text = ("🛒  BUY  %s" % _gar_num(pr)) if not owned else "OWNED"
	buy.disabled = owned or GS.credits < pr
	var bid := lo_sel
	buy.pressed.connect(func():
		if GS.credits < pr: return
		GS.credits -= pr
		GS.owned_gear.append(bid)
		GS.save_game()
		Sfx.play("pickup", -8.0)
		lo_note = "Bought the %s: it's in your locker. EQUIP to wear it." % str(pd2.get("name", bid))
		_refresh_credits()
		_gar_refresh()
		_gar_preview_suit())
	rp.add_child(buy)
	var act := Button.new()
	act.name = "LoEquip"
	act.position = Vector2(W * 0.5 + 6, H - 52)
	act.size = Vector2(W * 0.5 - 20, 42)
	act.add_theme_font_size_override("font_size", Data.ts(16))
	_gar_style(act, true)
	act.text = "EQUIPPED" if lo_sel == cur else "✓  EQUIP"
	act.disabled = lo_sel == cur or not owned or fit_err != ""
	act.tooltip_text = fit_err if fit_err != "" else ("Buy it first." if not owned else "")
	act.pressed.connect(func():
		var lo2 := Loadout.current(lo_frame)
		var before := Loadout.totals(lo2)
		var perr := Loadout.set_part(lo2, slot, lo_sel)
		lo_note = perr if perr != "" else _lo_change(before, Loadout.totals(lo2), str(Loadout.part(lo_frame, slot, lo_sel).get("name", lo_sel)))
		GS.save_game()
		if perr == "" and lo_frame == "mech" and slot in ["core", "arms", "legs"]: show_screen("loadout")   # (a new frame part: a new model)
		else:
			_gar_refresh()
			_gar_preview_suit())
	rp.add_child(act)
	if fit_err != "" or (not owned and GS.credits < pr):
		var el := _label(11, Color(1.0, 0.55, 0.45))
		el.text = fit_err if fit_err != "" else "Not enough credits."
		el.position = Vector2(16, H - 70)
		el.size = Vector2(W - 32, 16)
		el.clip_text = true
		rp.add_child(el)

## v12.75 (owner's spec: "every item must have a 3D item preview"): the item on its own, turning
func _gar_item_preview(rp: Control, r: Rect2, slot: String, id: String) -> void:
	var box := Panel.new()
	box.name = "LoItemPreview"
	box.position = r.position
	box.size = r.size
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.1, 0.2, 0.9)
	sb.border_color = Color(GAR_BLUE, 0.6)
	sb.set_border_width_all(1)
	box.add_theme_stylebox_override("panel", sb)
	rp.add_child(box)
	var svc := SubViewportContainer.new()
	svc.stretch = true
	svc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	svc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(svc)
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = true
	svc.add_child(vp)
	var spin := Node3D.new()
	vp.add_child(spin)
	var item := Node3D.new()
	spin.add_child(item)
	if lo_frame == "pilot" and slot in PilotGear.SLOTS:
		var spots := {"eyes": Vector3(0, 0.32, 0), "chest": Vector3.ZERO, "chest_front": Vector3(0, 0, -0.05), "back": Vector3(0, 0, 0.25), "waist": Vector3(0, -0.3, -0.02),
			"shoulder_l": Vector3(-0.22, 0.12, 0), "shoulder_r": Vector3(0.22, 0.12, 0), "thigh_l": Vector3(-0.1, -0.55, 0), "thigh_r": Vector3(0.1, -0.55, 0),
			"knee_l": Vector3(-0.1, -0.78, 0), "knee_r": Vector3(0.1, -0.78, 0), "shin_l": Vector3(-0.1, -0.98, 0), "shin_r": Vector3(0.1, -0.98, 0),
			"hip_l": Vector3(-0.16, -0.32, 0), "hip_r": Vector3(0.16, -0.32, 0)}
		for pc in PilotGear.pieces(slot, Loadout.part("pilot", slot, id)):
			var n: Node3D = pc[1]
			n.position += spots.get(str(pc[0]), Vector3.ZERO)
			item.add_child(n)
	elif Loadout.weapon(id).size() > 0:
		item.add_child(Loadout.weapon_mesh(id, 1.0, "mech"))
	var bb: AABB = ShipFactory._aabb(item, Transform3D.IDENTITY)
	if bb.size == Vector3.ZERO:   # (nothing to show: "no helmet", the plain suit)
		var nl := _label(11, Color(0.7, 0.8, 0.9))
		nl.text = "—"
		nl.position = Vector2(r.size.x * 0.5 - 4, r.size.y * 0.5 - 10)
		box.add_child(nl)
		return
	item.position = -bb.get_center()
	var span := maxf(bb.size.x, maxf(bb.size.y, bb.size.z))
	var cam := Camera3D.new()
	cam.fov = 35.0
	vp.add_child(cam)
	cam.look_at_from_position(Vector3(0.6, 0.35, -1.0).normalized() * span * 2.0, Vector3.ZERO, Vector3.UP)
	var l := DirectionalLight3D.new()
	l.rotation_degrees = Vector3(-40, 150, 0)
	l.light_energy = 1.4
	vp.add_child(l)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.6, 0.7, 0.85)
	vp.add_child(env)
	var tw := spin.create_tween().set_loops()
	tw.tween_property(spin, "rotation:y", TAU, 6.0).from(0.0)

## v12.74: is a piece of pilot gear yours? (the free ones always are)
func _gear_owned(slot: String, pid: String) -> bool:
	if lo_frame != "pilot": return true
	return GS.god_mode or int(Loadout.part("pilot", slot, pid).get("price", 0)) <= 0 or pid in GS.owned_gear

## v12.75 (owner: "when selecting a new helmet, update the 3D model immediately"): the item picked in the list is
## shown on the pilot at once (a preview: EQUIP keeps it, anything else puts back what he wears)
func _gar_preview_suit() -> void:
	if lo_frame != "pilot" or gar.is_empty() or not is_instance_valid(gar.get("model")): return
	var v := _lo_view_set(Loadout.current("pilot"))
	if lo_cat in PilotGear.SLOTS and lo_sel != "": v["parts"][lo_cat] = lo_sel
	PilotGear.apply(gar["model"], v)

## v12.74: who you are: Hovick or Judy
func _gar_right_body(rp: Panel, hd: Label) -> void:
	var W: float = rp.size.x
	hd.text = "Pilot"
	var y := 48.0
	for sec in [["HEAD  ·  who you are", "head"], ["BODY SUIT  ·  what you wear", "body"]]:   # v12.76 (owner: "head change")
		var sl := _label(13, Color(0.7, 0.85, 1.0))
		sl.text = str(sec[0])
		sl.position = Vector2(16, y)
		rp.add_child(sl)
		y += 24.0
		for k in Loadout.PILOT_BODIES:
			var b: Dictionary = Loadout.PILOT_BODIES[k]
			var is_head: bool = sec[1] == "head"
			var glb := str(b["head"] if is_head else b["body"])
			if not is_head and glb == "": continue
			if not is_head and str(b["sex"]) != str(Loadout.PILOT_BODIES.get(GS.pilot_body, {}).get("sex", "male")): continue   # (owner: suits of your own build only)
			var on: bool = (GS.pilot_body == k) if is_head else (Loadout.pilot_suit() == k)
			var row := Button.new()
			row.name = ("LoBody_" if is_head else "LoSuit_") + str(k)
			row.position = Vector2(12, y)
			row.size = Vector2(W - 24, 40)
			row.text = ("%s%s" % [b["name"], "   ✓" if on else ""]) if is_head else ("%s  (%s's)%s" % [b["suit"], b["name"], "   ✓" if on else ""])
			row.toggle_mode = true
			row.button_pressed = on
			row.add_theme_font_size_override("font_size", Data.ts(16))
			_gar_style(row)
			if not ResourceLoader.exists(glb):
				row.disabled = true
				# v13.08: the pilot models come in their own download; until it is in say so (it is not "coming")
				row.text = ("%s   ·   loading 3D model…" % b["name"]) if (not Packs.is_ready(PilotRig.PACK) and str(glb).begins_with("res://assets/pilot/")) else ("%s   ·   3D model coming" % b["name"])
			var kk := str(k)
			row.pressed.connect(func():
				if is_head: GS.pilot_body = kk
				else: GS.pilot_suit = kk
				var lo := Loadout.current("pilot")
				for slx in PilotGear.SLOTS:   # (armour cut for the other body comes off)
					var fit := str(Loadout.part("pilot", slx, str(lo["parts"].get(slx, ""))).get("fit", "any"))
					if fit != "any" and fit != Loadout.pilot_sex(): lo["parts"][slx] = Loadout.default_loadout("pilot")["parts"][slx]
				GS.save_game()
				lo_note = "%s in the %s." % [Loadout.PILOT_BODIES[GS.pilot_body]["name"], Loadout.PILOT_BODIES[Loadout.pilot_suit()]["suit"]]
				show_screen("loadout")
				if is_head: _gar_goal_set({"focus": Vector3(0, 4.2, 0), "dist": 7.0, "pitch": 0.06, "yaw": PI + 0.35}))
			rp.add_child(row)
			y += 46.0
		y += 8.0
	var nt := _label(12, Color(0.75, 0.88, 1.0))
	nt.position = Vector2(16, y)
	nt.size = Vector2(W - 32, 90)
	nt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nt.text = "Suits of your own build. The armour suits from your sheets come in as headless bodies and join this list. Armour pieces fit by the suit's cut."
	rp.add_child(nt)

## after a change: the model re-dressed, the panels redrawn (the 3D view and the camera keep going)
func _gar_refresh() -> void:
	if gar.is_empty() or not is_instance_valid(gar.get("model")):
		show_screen("loadout")
		return
	lo_nodes_view = Loadout.dress(gar["model"], _lo_view_set(Loadout.current(lo_frame)))
	_gar_status()
	_gar_right()
	if is_instance_valid(gar.get("note")): (gar["note"] as Label).text = lo_note

func _gar_hint(k: String) -> void:
	match k:
		"rotate": gar_spin = not gar_spin
		"zoom":
			var d := float(gar_goal.get("dist", gar_cam.get("dist", 24.0)))
			_gar_goal_set({"dist": 15.0 if d > 20.0 else (10.0 if d > 12.0 else 24.0)})
		"compare":
			lo_compare = not lo_compare
			_gar_refresh()
		"back": show_screen("ship" if lo_quarters else "hub")   # v13.09: back to MY QUARTERS when you came from there
		"start":   # v12.90: the PILOT CREATOR is done: out you fly
			lo_creator = false
			lo_note = ""
			gar_cam = {}
			_gar_close()
			creator_finished.emit()
		"equip":
			if lo_sel != "" and _gar_weapons_mode() and _gar_owned(lo_sel): _lo_drop(lo_slot, lo_sel)
		"front", "side", "rear", "detail", "main":
			if lo_frame == "pilot" and k != "main" and GAR_CAT_CAM.has(lo_cat):   # (the part in view, from another side)
				gar_spin = false
				_gar_goal_set({"yaw": {"front": PI, "side": PI * 0.5, "rear": 0.0, "detail": PI + 0.6}[k]})
			else:
				if k == "main": lo_cat = lo_cat if lo_frame != "pilot" else lo_cat
				_gar_view(k, false)

## camera views: main (three-quarter), front, side, rear, detail (close on the engines)
func _gar_view(k: String, now: bool) -> void:
	var g := {"main": {"yaw": PI + 0.55, "pitch": 0.16, "dist": 24.0, "focus": Vector3.ZERO}, "front": {"yaw": PI, "pitch": 0.1, "dist": 22.0, "focus": Vector3.ZERO},
		"side": {"yaw": PI * 0.5, "pitch": 0.08, "dist": 22.0, "focus": Vector3.ZERO}, "rear": {"yaw": 0.0, "pitch": 0.12, "dist": 22.0, "focus": Vector3.ZERO},
		"detail": {"yaw": 0.45, "pitch": 0.2, "dist": 10.0, "focus": Vector3(1.5, -2.0, 4.0)}}
	var v: Dictionary = g.get(k, g["main"])
	if now: gar_cam = v.duplicate()
	else:
		gar_spin = false
		_gar_goal_set(v)

func _gar_goal_set(v: Dictionary) -> void:
	for key in v: gar_goal[key] = v[key]

## the camera zooms to a mount (picked or just fitted)
func _gar_focus_mount(m: String) -> void:
	if gar.is_empty() or not is_instance_valid(gar.get("model")): return
	var rig: Dictionary = Loadout.rig(gar["model"], lo_frame)
	if not rig.has(m): return
	var p: Vector3 = (rig[m] as Node3D).global_position
	var side := 1.0 if p.x >= 0.0 else -1.0
	gar_spin = false
	_gar_goal_set({"focus": p * 0.6, "dist": 16.0 if lo_frame != "pilot" else 15.0, "yaw": (PI - side * 0.9) if lo_frame != "ship" else side * PI * 0.5, "pitch": 0.25 if p.y > 0.0 else -0.12})

func _gar_input(e: InputEvent) -> void:
	if e is InputEventMouseButton:
		var mb := e as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed: _gar_goal_set({"dist": maxf(7.0, float(gar_goal.get("dist", gar_cam.get("dist", 24.0))) * 0.88)})
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed: _gar_goal_set({"dist": minf(34.0, float(gar_goal.get("dist", gar_cam.get("dist", 24.0))) / 0.88)})
		elif mb.button_index == MOUSE_BUTTON_LEFT: gar_drag = mb.pressed
	elif e is InputEventScreenTouch: gar_drag = (e as InputEventScreenTouch).pressed
	elif e is InputEventMagnifyGesture: _gar_goal_set({"dist": clampf(float(gar_cam.get("dist", 24.0)) / (e as InputEventMagnifyGesture).factor, 7.0, 34.0)})
	elif (e is InputEventMouseMotion and gar_drag) or e is InputEventScreenDrag:
		var rel: Vector2 = e.relative
		gar_spin = false
		gar_goal.erase("yaw")
		gar_goal.erase("pitch")
		gar_cam["yaw"] = float(gar_cam.get("yaw", 0.0)) - rel.x * 0.008
		gar_cam["pitch"] = clampf(float(gar_cam.get("pitch", 0.1)) + rel.y * 0.005, -0.25, 0.9)

func _gar_tick(dt: float) -> void:
	if gar.is_empty() or not is_instance_valid(gar.get("cam")): return
	if gar_back_t > 0.0:
		gar_back_t -= dt
		if gar_back_t <= 0.0: _gar_goal_set({"focus": Vector3.ZERO, "dist": 24.0, "pitch": 0.16})   # pull back to the whole machine
	if lo_frame == "pilot": _gar_idle(dt)   # v12.90 (owner: "I wanna do animation with it"): the pilot breathes and shifts weight
	if gar_spin and not gar_drag and not lo_creator: gar_cam["yaw"] = float(gar_cam.get("yaw", 0.0)) + dt * 0.12   # (the creator holds still: you face them)
	var a := clampf(dt * 3.5, 0.0, 1.0)
	for key in gar_goal.keys():
		if key == "focus": gar_cam["focus"] = (gar_cam.get("focus", Vector3.ZERO) as Vector3).lerp(gar_goal["focus"], a)
		else: gar_cam[key] = lerpf(float(gar_cam.get(key, 0.0)), float(gar_goal[key]), a)
	var fo: Vector3 = gar_cam.get("focus", Vector3.ZERO)
	var y := float(gar_cam.get("yaw", 0.0))
	var p := float(gar_cam.get("pitch", 0.1))
	var d := float(gar_cam.get("dist", 24.0))
	var cam: Camera3D = gar["cam"]
	cam.position = fo + Vector3(sin(y) * cos(p), sin(p), cos(y) * cos(p)) * d
	cam.look_at(fo, Vector3.UP)
	cam.h_offset = d / 24.0 * 2.0 * (1.0 - clampf((24.0 - d) / 12.0, 0.0, 1.0))   # (the machine sits between the side panels)

## v12.90: the pilot's idle on the platform: breathing in the chest, a slow weight shift, the head looking about.
## On the rig's own bones when it has them (Spine01 / Spine02 / Head), else the whole body bobs.
var _idle_t := 0.0
func _gar_idle(dt: float) -> void:
	var m: Node3D = gar.get("model")
	if m == null or not is_instance_valid(m): return
	_idle_t += dt
	var t := _idle_t
	var sks := m.find_children("*", "Skeleton3D", true, false)
	if sks.is_empty():
		m.position.y = sin(t * 1.6) * 0.012
		m.rotation.z = sin(t * 0.45) * 0.012
		return
	for sk: Skeleton3D in sks:
		for bn in [["Spine01", Vector3(sin(t * 1.6) * 0.02, sin(t * 0.45) * 0.02, sin(t * 0.45 + 1.0) * 0.015)],
				["Spine02", Vector3(sin(t * 1.6 + 0.4) * 0.025, 0.0, 0.0)],
				["Head", Vector3(sin(t * 0.7) * 0.03, sin(t * 0.33) * 0.12, 0.0)]]:   # (the arms keep their pose: they hold the rifle)
			var b := sk.find_bone(str(bn[0]))
			if b < 0: continue
			var e: Vector3 = bn[1]
			var base: Dictionary = sk.get_meta("idle_base", {})
			if not base.has(b):   # (its pose as it came, kept once: the idle moves round that)
				base[b] = sk.get_bone_pose_rotation(b)
				sk.set_meta("idle_base", base)
			sk.set_bone_pose_rotation(b, (base[b] as Quaternion) * Quaternion.from_euler(e))

## a weapon clicks on: it grows from its mount with a blue flash
func _gar_attach_fx(m: String) -> void:
	var g: Node3D = lo_nodes_view.get(m)
	if g == null or not is_instance_valid(g): return
	var full := g.scale
	g.scale = full * 0.05
	var tw := g.create_tween()
	tw.tween_property(g, "scale", full, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var l := OmniLight3D.new()
	l.light_color = Color(0.35, 0.7, 1.0)
	l.light_energy = 8.0
	l.omni_range = 6.0
	(g.get_parent() as Node3D).add_child(l)
	var tl := l.create_tween()
	tl.tween_property(l, "light_energy", 0.0, 0.9)
	tl.tween_callback(l.queue_free)

## v12.68: the model on the garage turntable: your mech, your ship, or you (the pilot) on foot
func _lo_model() -> Node3D:
	if lo_frame == "mech": return ShipFactory.build_mech(str(GS.mech_keys()["core"]), str(GS.mech_keys()["arms"]), str(GS.mech_keys()["legs"]), str(GS.mech_keys().get("head", "")))
	if lo_frame == "pilot":
		if PilotRig.ready():
			var pr := PilotRig.new()
			var gl: Array = Loadout.pilot_glbs()   # v12.76: the head on the body suit
			var pm := pr.build(1.8, 0.0, str(gl[0]), str(gl[1]), Loadout.pilot_head_yaw())
			pm.set_meta("pilot_rig", pr)   # (v12.70: the bench poses his arms and puts the gun in his hand)
			return pm
		var st := Node3D.new()   # (until the pilot pack is in: a suited stand-in)
		var cap := MeshInstance3D.new()
		var cm := CapsuleMesh.new()
		cm.radius = 0.3
		cm.height = 1.8
		cap.mesh = cm
		cap.position.y = 0.9
		cap.material_override = ShipFactory.mat(Color(0.85, 0.88, 0.92), false, 0.7)
		st.add_child(cap)
		return st
	return ShipFactory.build(str(Data.SHIPS[GS.ship_id]["model"]), true)

## v12.68: a weapon picked on the right: it goes on the selected slot now (the preview changes with it)
func _lo_select(wid: String) -> String:
	if lo_slot == "": return "No slot."
	lo_sel = wid
	if not _gar_owned(wid):   # v12.72: one you don't own: its details and BUY
		_gar_refresh()
		return "Not owned."
	return _lo_drop(lo_slot, wid)

## v12.68: a weapon's card: its icon, name, weight class, users, and bars (grey = the slot's weapon now, bright = this)
func _lo_card(c: Control, w: Dictionary, now: Dictionary, err: String) -> void:
	var f: Font = ThemeDB.fallback_font
	var col: Color = w.get("color", Color(1.0, 0.6, 0.3))
	_lo_icon(c, Rect2(6, 8, 46, 46), str(w["icon"]), col)
	c.draw_string(f, Vector2(60, 20), "%s" % w["short"], HORIZONTAL_ALIGNMENT_LEFT, 112, 14, Color(1, 1, 1))
	var users: Array = (w["users"] as Array).map(func(u): return Loadout.USER_NAME[u])
	c.draw_string(f, Vector2(60, 36), "%s · %s · %s" % [w["wclass"], str(w["class"]), "/".join(users)], HORIZONTAL_ALIGNMENT_LEFT, 112, 10, Color(0.75, 0.85, 0.95))
	if err != "": c.draw_string(f, Vector2(60, 66), err, HORIZONTAL_ALIGNMENT_LEFT, 236, 9, Color(1.0, 0.5, 0.4))
	var stats := [["DMG", "damage", 60.0], ["RATE", "rate", 8.0], ["WT", "weight", 36.0], ["EN", "energy", 40.0], ["HEAT", "heat", 20.0]]
	var x0 := 200.0
	for i in stats.size():
		var y := 8.0 + i * 12.0
		var mx: float = stats[i][2]
		var a: float = clampf(float(now.get(stats[i][1], 0.0)) / mx, 0.0, 1.0) if not now.is_empty() else 0.0
		var b: float = clampf(float(w.get(stats[i][1], 0.0)) / mx, 0.0, 1.0)
		c.draw_string(f, Vector2(x0 - 34, y + 9), stats[i][0], HORIZONTAL_ALIGNMENT_RIGHT, 32, 9, Color(0.7, 0.8, 0.9))
		c.draw_rect(Rect2(x0, y + 1, 84, 4), Color(1, 1, 1, 0.08))
		c.draw_rect(Rect2(x0, y + 1, 84 * a, 4), Color(0.6, 0.62, 0.66, 0.9))   # before
		var better: bool = (b >= a) if stats[i][1] in ["damage", "rate"] else (b <= a)
		c.draw_rect(Rect2(x0, y + 6, 84 * b, 4), Color(0.45, 1.0, 0.6) if better else Color(1.0, 0.55, 0.35))   # after
	var ammo := "∞" if int(w["ammo"]) < 0 else "%d rds" % int(w["ammo"])
	c.draw_string(f, Vector2(60, 50), ammo, HORIZONTAL_ALIGNMENT_LEFT, 84, 10, Color(0.8, 0.85, 0.9))

## v12.68: the little weapon icons (drawn, one shape per kind)
func _lo_icon(c: Control, r: Rect2, icon: String, col: Color) -> void:
	c.draw_rect(r, Color(0.02, 0.08, 0.14, 0.9))
	c.draw_rect(r, Color(col, 0.7), false, 1.5)
	var m := r.get_center()
	var s := r.size.x * 0.38
	match icon:
		"bolt": c.draw_colored_polygon(PackedVector2Array([m + Vector2(-s * 0.2, -s), m + Vector2(s * 0.5, -s * 0.1), m + Vector2(0, -s * 0.05), m + Vector2(s * 0.2, s), m + Vector2(-s * 0.5, s * 0.1), m + Vector2(0, s * 0.05)]), col)
		"rifle":
			c.draw_rect(Rect2(m + Vector2(-s, -s * 0.15), Vector2(s * 2.0, s * 0.3)), col)
			c.draw_rect(Rect2(m + Vector2(-s * 0.6, s * 0.15), Vector2(s * 0.3, s * 0.6)), col)
		"cannon":
			c.draw_circle(m + Vector2(-s * 0.3, 0), s * 0.55, col)
			c.draw_rect(Rect2(m + Vector2(0, -s * 0.25), Vector2(s, s * 0.5)), col)
		"rail":
			for k in 2: c.draw_rect(Rect2(m + Vector2(-s, -s * 0.4 + k * s * 0.6), Vector2(s * 2.0, s * 0.2)), col)
			c.draw_rect(Rect2(m + Vector2(-s * 0.2, -s * 0.15), Vector2(s * 1.2, s * 0.3)), Color(1, 1, 1, 0.8))
		"heavy":
			c.draw_rect(Rect2(m - Vector2(s, s * 0.6), Vector2(s * 2.0, s * 1.2)), col)
			c.draw_rect(Rect2(m + Vector2(s * 0.2, -s * 0.2), Vector2(s * 0.8, s * 0.4)), Color(0.05, 0.05, 0.08))
		"missile":
			for k in 4: c.draw_circle(m + Vector2((k % 2 - 0.5) * s, (k / 2 - 0.5) * s), s * 0.36, col)
		_: c.draw_circle(m, s * 0.6, col)

## the preview shows the set being edited on the mounts
func _lo_view_set(lo: Dictionary) -> Dictionary:
	var v := lo.duplicate(true)
	v["active"] = lo_set
	return v

func _lo_place(tb: Control, cam: Camera3D, mp: Node3D, stage: Control) -> void:
	if not is_instance_valid(tb) or not is_instance_valid(cam) or not cam.is_inside_tree(): return
	var k := stage.size / Vector2(cam.get_viewport().size)
	var sp := cam.unproject_position(mp.global_position) * k
	var mid := cam.unproject_position(Vector3.ZERO) * k
	var out := (sp - mid)
	out = out.normalized() * 70.0 if out.length() > 1.0 else Vector2(0, -70)
	tb.position = (sp + out - tb.size * 0.5).clamp(Vector2.ZERO, stage.size - tb.size)
	var ln: Line2D = stage.get_node_or_null("Lead_" + str(tb.name))   # a line from the label to its mount
	if ln == null:
		ln = Line2D.new()
		ln.name = "Lead_" + str(tb.name)
		ln.width = 1.5
		ln.default_color = Color(1.0, 0.85, 0.4, 0.8)
		stage.add_child(ln)
		stage.move_child(ln, 1)
	ln.points = PackedVector2Array([sp, tb.position + tb.size * 0.5])

## a weapon dropped (or tapped) onto a mount
func _lo_drop(mount: String, wid: String) -> String:
	var lo := Loadout.current(lo_frame)
	var before := Loadout.totals(lo)
	if not _gar_owned(wid):
		lo_sel = wid
		lo_note = "Buy the %s first (%s)." % [Loadout.weapon(wid).get("name", wid), _gar_num(_gar_price(wid))]
		_gar_refresh()
		return lo_note
	var err := Loadout.fit(lo, lo_set, mount, wid)
	if err != "":
		lo_note = "Can't fit: " + err
		Sfx.play("button", -6.0, 0.6)
		status.text = lo_note
		_gar_refresh()
		if lo_targets.has(mount) and is_instance_valid(lo_targets[mount]): (lo_targets[mount] as Control).modulate = Color(1.0, 0.35, 0.3)
		return err
	lo_pick = ""
	lo_slot = mount
	lo_sel = wid
	lo_note = _lo_change(before, Loadout.totals(lo), "%s on the %s" % [Loadout.weapon(wid)["short"], Loadout.MOUNTS[lo_frame][mount]["label"]])
	GS.save_game()
	Sfx.play("pickup", -8.0)
	_gar_refresh()   # (v12.72: in place: the camera goes to the mount, the gun clicks on, then it pulls back)
	_gar_focus_mount(mount)
	_gar_attach_fx(mount)
	gar_back_t = 1.6
	return ""

func _lo_tap_mount(mount: String) -> void:
	if lo_pick != "":
		_lo_drop(mount, lo_pick)
		return
	lo_slot = mount   # v12.72: a tap picks the mount: the camera zooms to it, the list shows what fits it
	lo_sel = ""
	_gar_refresh()
	_gar_focus_mount(mount)
	gar_back_t = 0.0

func _lo_change(a: Dictionary, b: Dictionary, what: String) -> String:
	return "%s.  Weight %.0f → %.0f · Energy %.0f → %.0f · Speed %d%% → %d%% · Armor %.0f → %.0f" % [what, a["weight"], b["weight"], a["energy"], b["energy"], int(float(a["speed"]) * 100.0), int(float(b["speed"]) * 100.0), a["armor"], b["armor"]]

func _ship_page() -> void:
	var v := _page_box()
	var sh := GS.ship()
	# v13.317 (owner: "the pilot's room shouldn't have an area to customise your ship; that's done in the hangar. The
	# pilot's room is for saving your home point, checking your status, talking to your contacts, and pilot gear"):
	# home point, contacts and where you stand first; your ship's status, hold and job below. Ship parts are in
	# HANGAR > SHIPYARD, selling is in SUPPLIES.
	_home_row(v)
	var cb := Button.new()
	cb.name = "QuartersContacts"
	cb.text = "CONTACTS"
	cb.custom_minimum_size = Vector2(0, 58)
	cb.add_theme_color_override("font_color", CYAN)
	cb.pressed.connect(func(): open_comms("contacts"))
	v.add_child(cb)
	_standing_rows(v)
	# v13.09 (owner: "this should activate while you're in the pilot's room"): your pilot and his gear, from your quarters
	var gs_btn := Button.new()
	gs_btn.name = "QuartersGear"
	gs_btn.text = "MY PILOT  ·  GEAR & UNIFORMS"
	gs_btn.custom_minimum_size = Vector2(0, 60)
	gs_btn.add_theme_color_override("font_color", GOLD)
	gs_btn.pressed.connect(open_quarters_gear)
	if Data.PILOT_OUTFITS: v.add_child(gs_btn)   # v13.67 (owner): off for now
	else: gs_btn.free()
	var w := _label(18, CYAN)
	w.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	w.name = "Weapons"
	var slots: Array = []
	for it in GS.slots: slots.append("%s %s %d/%d" % [Data.SLOT_ITEMS[it]["label"], Data.SLOT_ITEMS[it]["sub"], GS.slot_ammo(it), {"light_missile": GS.max_missiles(), "heavy_missile": GS.max_heavy(), "mine": GS.max_mines(), "nuke": GS.max_nukes()}[it]])
	w.text = "YOUR SHIP: %s  ·  %s\nGuns: %s ×%d   ·   Hull %d/%d   ·   Shield %d\nRacks: %s" % [str(sh["name"]).to_upper(), sh["class"], GS.weapon()["name"], sh["guns"], int(GS.hull), int(sh["hull"]), int(sh["shield"]), "   ·   ".join(slots)]
	v.add_child(w)
	var c := _label(18, CYAN)
	c.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	c.name = "Cargo"
	var lines: Array = []
	for item in GS.cargo:
		if item.get("kind", "") == "ore":   # v1.8l: mined gold / diamond, with what this base pays
			var op: int = GS.ore_price(str(item["id"]), str(base["name"]))
			lines.append("%s x%d (%d cr each here = %d cr)" % [Data.ORE_NAME.get(item["id"], "Ore"), int(item["n"]), op, op * int(item["n"])])
		elif item.get("kind", "") == "goods": lines.append("%s x%d (%s, from %s)" % [item.get("name", "?"), int(item["n"]), item.get("note", ""), Data.SYSTEMS.get(str(item.get("from", "")), {}).get("name", "?")])
		else: lines.append("%s (%s)" % [item.get("name", item.get("kind", "?")), item.get("note", item.get("kind", ""))])
	c.text = "CARGO HOLD  %s\n%s" % [GS.hold_text(), "\n".join(lines) if not lines.is_empty() else "Empty."]
	v.add_child(c)

	if not GS.mission.is_empty():
		var m := _label(18, GOLD)
		m.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		m.text = "CURRENT JOB: %s\n%s" % [str(GS.mission["title"]).to_upper(), GS.mission["brief"]]
		v.add_child(m)
		var b := Button.new()
		b.name = "DropJob"
		b.text = "DROP THIS JOB"
		b.custom_minimum_size = Vector2(230, 56)
		b.pressed.connect(func(): Missions.abandon(); status.text = "Job dropped."; show_screen("ship"))
		v.add_child(b)

## v1.4r: where you stand with the major factions, in their reputation colour (purple .. red, gray = permanent enemy).
## This system's owner and its rival come first.
func _standing_rows(v: VBoxContainer) -> void:
	var here: String = str(Data.SYSTEMS[GS.system_id].get("faction", ""))
	var order: Array = []
	for f in [here, Factions.rival(here), "Savagers", "Liberator"]:
		if Factions.has(f) and not (f in order): order.append(f)
	var flow := HFlowContainer.new()
	flow.name = "Standing"
	flow.add_theme_constant_override("h_separation", 22)
	for f in order.slice(0, 4):
		var i: Dictionary = Factions.info(f)
		var l := _label(15 if screen == "hub" else 17, i["color"])
		l.name = "Standing_" + f
		l.text = "%s: %s" % [Factions.def(f)["display_name"].to_upper(), i["name"]]
		l.tooltip_text = i["note"]
		flow.add_child(l)
	v.add_child(flow)

## v1.4s: who runs this place and where you stand with them.
func _faction_page() -> void:
	var v := _page_box()
	var f: String = Factions.owner_of(base, Data.SYSTEMS[GS.system_id])
	var d: Dictionary = Factions.def(f)
	var title := _label(26, d.get("primary_color", Color(1, 1, 1)))
	title.name = "FactionName"
	title.text = str(d.get("display_name", f if f != "" else "Independent")).to_upper()
	v.add_child(title)
	var sv := Button.new()   # v11.27 (owner): look any station over on a key-colour screen, for reference pictures
	sv.name = "StationViewerButton"
	sv.text = "STATION VIEWER"
	sv.focus_mode = Control.FOCUS_NONE
	sv.add_theme_font_size_override("font_size", Data.ts(17))
	sv.custom_minimum_size = Vector2(260, 48)
	sv.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	sv.pressed.connect(open_station_viewer)
	v.add_child(sv)
	var l := _label(19, Color(1, 1, 1))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if d.is_empty():
		l.text = "No major faction holds this place."
	else:
		var i: Dictionary = Factions.info(f)
		var rv: String = Factions.rival(f)
		l.text = "This station is run by the %s.\nYour standing: %s. %s\n%s" % [d["display_name"], i["name"], i["note"],
			("Their rival: the %s. What you do for one side counts against the other." % Factions.def(rv)["display_name"]) if rv != "" else "A permanent enemy: no diplomacy."]
	v.add_child(l)
	_standing_rows(v)
	# v1.4w: the faction's six people (names, ranks and faces from the owner's roster)
	var cast: Array = Data.ROSTERS.get(f, {}).get("pilots", [])
	if not cast.is_empty():
		var strip := HBoxContainer.new()
		strip.name = "Cast"
		strip.add_theme_constant_override("separation", 10)
		for p0 in cast:
			var p: Dictionary = Data.roster_pilot(p0["id"])
			var col := VBoxContainer.new()
			col.name = "Cast_" + str(p["id"])
			col.custom_minimum_size = Vector2(Data.FACTION_FACE_PX + 44, 0)
			var pic := TextureRect.new()
			pic.custom_minimum_size = Vector2(Data.FACTION_FACE_PX, Data.FACTION_FACE_PX)
			pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			Packs.request("enemies")
			if ResourceLoader.exists(p["portrait_clean"]): pic.texture = load(p["portrait_clean"])
			col.add_child(pic)
			var nm := _label(13, Color(1, 1, 1))
			nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			nm.text = "%02d %s" % [int(p["slot"]), p["name"]]
			col.add_child(nm)
			strip.add_child(col)
		v.add_child(strip)

## v11.25 (owner: "the button where you just fix your ship and restock right away"): one tap, both.
## v11.55 (owner: "ALLY stations offer Repair Reputation for credits, scaled cost"): one button per faction you can mend
## here (this ally's own faction and the system's home faction) while your standing with it is below green.
func rep_repair_factions() -> Array:
	var out: Array = []
	for f in [str(base.get("faction", "")), str(Data.SYSTEMS[GS.system_id].get("faction", ""))]:
		if f != "" and Factions.normal(f) and not (f in out) and Factions.standing(f) < Data.REP_REPAIR_UNTIL: out.append(f)
	return out

## What one REPAIR REPUTATION step costs with faction f: the worse your standing, the dearer.
static func rep_repair_cost(f: String) -> int:
	var low: float = maxf(0.0, Data.REP_REPAIR_UNTIL - Factions.standing(f))
	return int(round(Data.REP_REPAIR_BASE * (1.0 + low / Data.REP_REPAIR_SCALE)))

## Pay and raise your standing with f by REP_REPAIR_STEP (never past green). Returns the message ("" = not done).
func repair_rep(f: String) -> String:
	var cost := rep_repair_cost(f)
	if GS.credits < cost: return "Not enough credits: %d cr needed." % cost
	GS.credits -= cost
	var to: float = minf(Data.REP_REPAIR_STEP, Data.REP_REPAIR_UNTIL - Factions.standing(f))
	Factions.adjust(f, maxf(to, 0.0))
	GS.changed.emit()
	return "Reputation repaired with %s: now %s (%d cr)." % [f, Factions.band(f).to_upper(), cost]

func _rep_buttons(v: Control) -> void:
	for f in rep_repair_factions():
		var rb := Button.new()
		rb.name = "RepairRep_" + str(f)
		rb.text = "REPAIR REPUTATION · %s  %d cr" % [str(f).to_upper(), rep_repair_cost(f)]
		rb.custom_minimum_size = Vector2(0, 52)
		rb.clip_text = true
		rb.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		rb.add_theme_color_override("font_color", Color(0.75, 0.85, 1.0))
		rb.disabled = GS.credits < rep_repair_cost(f)
		rb.pressed.connect(func():
			status.text = repair_rep(f)
			show_screen(screen))
		v.add_child(rb)

func _fix_button(v: Control) -> void:
	var rc := GS.restock_cost()
	var need: bool = GS.needs_repair() or rc > 0
	var fb := Button.new()
	fb.name = "FixAndRestock"
	fb.text = ("FIX & RESTOCK  %d cr" % rc) if need else "FIX & RESTOCK · FULL"
	fb.custom_minimum_size = Vector2(0, 56)
	fb.clip_text = true   # (never wider than its tablet)
	fb.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	fb.disabled = not need
	var own: String = Factions.owner_of(base, Data.SYSTEMS[GS.system_id])
	if own != "" and Factions.has(own) and Factions.hostile(own):   # v11.55 (owner): low standing locks this faction's services
		fb.text = "SERVICES LOCKED · %s" % Factions.band(own).to_upper()
		fb.disabled = true
	fb.add_theme_color_override("font_color", Color(0.55, 1.0, 0.65))
	fb.pressed.connect(func():
		var a := GS.repair_all() if GS.needs_repair() else ""
		var b := GS.restock_all() if GS.restock_cost() > 0 else ""
		status.text = (a + "  " + b).strip_edges()
		show_screen(screen))
	v.add_child(fb)

func _repair_page() -> void:
	var v := _page_box()
	_fix_button(v)   # v11.25: first, so it is never scrolled out of sight
	if screen == "supplies": _sell_all_button(v, "supplies")   # v13.300 (owner: "sell cargo should be in supply"): near the top
	if str(base.get("role", "")) == "ally": _rep_buttons(v)   # v11.61: Repair Reputation lives here now (the hub box is gone)
	if _board_locked(v): return   # v11.55 (owner): low standing locks the services too
	var l := _label(20, Color(1, 1, 1))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.text = "Hull %d/%d  ·  Shield %d/%d  ·  Repair kits %d/%d  ·  Shield charges %d/%d  ·  Energy cells %d/%d  ·  Missiles %d/%d  ·  Mines %d/%d\n\nDocking crews repair every ship that lands here, free of charge for Unity-registered pilots." % [int(GS.hull), int(GS.max_hull()), int(GS.shield), int(GS.max_shield()), GS.repairs, Data.MAX_REPAIRS, GS.shield_charges, Data.MAX_SHIELD_CHARGES, GS.energy_cells, Data.MAX_ENERGY_CELLS, GS.missiles, GS.max_missiles(), GS.mines, GS.max_mines()]
	v.add_child(l)
	var b := Button.new()
	b.text = "REPAIR NOW  ·  FREE"
	b.name = "RepairAll"
	b.custom_minimum_size = Vector2(0, 60)
	b.disabled = not GS.needs_repair()
	b.pressed.connect(func(): status.text = GS.repair_all(); show_screen(screen))
	v.add_child(b)
	var b2 := Button.new()   # v1.4n: ammo is billed, same button as at Equipment
	var rc := GS.restock_cost()
	b2.text = "RESTOCK ALL  ·  %d cr" % rc if rc > 0 else "RESTOCK ALL  ·  FULL"
	b2.name = "RestockAll"
	b2.custom_minimum_size = Vector2(0, 60)
	b2.disabled = rc <= 0
	b2.pressed.connect(func(): status.text = GS.restock_all(); show_screen(screen))
	v.add_child(b2)
	_atlas_button(v)

## v12.61 (owner: "purchase the atlas and it fills your map of that planet, from the dock, like a shop"): the planet
## this dock is on (or the system's world, from a station): its ATLAS charts every sector on the planet map.
func atlas_planet() -> String:
	var p := Missions.planet_of(GS.system_id, str(base.get("id", "")))
	return p if Surface.PLANETS.has(p) and not Surface.is_sun(p) else ""

func _atlas_button(v: Control) -> void:
	var ap := atlas_planet()
	if ap == "": return
	var ab := Button.new()
	ab.name = "BuyAtlas"
	ab.custom_minimum_size = Vector2(0, 60)
	ab.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART   # v13.300: its long words wrap (they stretched the whole SUPPLIES page off the tablet)
	var pn := str(Surface.PLANETS[ap]["name"])
	if ap in GS.atlases:
		ab.text = "%s ATLAS  ·  OWNED (the whole planet is on your map)" % pn.to_upper()
		ab.disabled = true
	else:
		ab.text = "BUY THE %s ATLAS  ·  %d cr  (charts the planet map)" % [pn.to_upper(), Data.ATLAS_PRICE]
		ab.disabled = GS.credits < Data.ATLAS_PRICE
		ab.add_theme_color_override("font_color", GOLD)
		ab.pressed.connect(func():
			status.text = buy_atlas(ap)
			show_screen(screen))
	v.add_child(ab)

func buy_atlas(ap: String) -> String:
	if ap in GS.atlases: return "You already have it."
	if GS.credits < Data.ATLAS_PRICE: return "Not enough credits for the atlas (%d cr)." % Data.ATLAS_PRICE
	GS.credits -= Data.ATLAS_PRICE
	GS.atlases.append(ap)
	GS.learn_tip("atlas")
	GS.save_game()
	_refresh_credits()
	Sfx.play("pickup", -6.0)
	return "Atlas of %s bought: every sector is on your planet map now." % Surface.PLANETS[ap]["name"]

func _process(dt: float) -> void:
	if not visible: return
	t += dt
	Music.duck(Sfx.voice_busy())   # v11.97 (owner): music down to nothing while someone talks to you
	_update_room(dt)
	if screen == "loadout": _gar_tick(dt)   # v12.72: the garage camera
	_asst_place()
	_evee_walk_step(dt)
	crew.tick(dt)
	crowd.tick(dt)
	_apply_call_inset()
	for sd in ["l", "r"]:   # v5.6: a greeting folds itself away after a while (like an incoming call in flight)
		var cd: Dictionary = calls[sd]
		if cd.is_empty() or cd.get("min", false) or float(cd.get("fold", 0.0)) <= 0.0: continue
		cd["fold"] = float(cd["fold"]) - dt
		if float(cd["fold"]) <= 0.0:
			cd["min"] = true
			_place_calls()
	_poll_speech(dt)
	if preview_pivot and is_instance_valid(preview_pivot) and screen != "equipment": preview_pivot.rotation.y = t * 0.4 + eq_yaw
	elif preview_pivot and is_instance_valid(preview_pivot) and screen == "equipment":   # v2.6 (owner): it turns on the platform
		if bay_zoom_on and eq_tab != "hangar" and bay_hold <= 0.0: bay_yaw = lerp_angle(bay_yaw, Data.BAY_WEAPON_YAW if eq_tab == "weapon" and not _eq_mech() else 0.0, clampf(dt * 5.0, 0.0, 1.0))   # v13.97: zoomed: face it (v13.290: weapons: a three-quarter view, so the guns show side on)
		elif bay_hold > 0.0: bay_hold -= dt
		else: bay_yaw = fmod(bay_yaw + dt * Data.BAY_SPIN, TAU)
		preview_pivot.rotation.y = bay_yaw
		if is_instance_valid(_bay_art_node) and is_instance_valid(_bay_node): _stand_model(_bay_art_node, _bay_node)   # (keeps it on the pad as the page settles)
		var ov: Control = content.find_child("MountMap", true, false) if is_instance_valid(content) else null
		if ov != null: ov.queue_redraw()
	queue_redraw()

# ---------------------------------------------------------------- scenic background
func _draw() -> void:
	var S := get_viewport_rect().size
	if bg_tex != null:
		# the faction's (or this station's own) interface picture: fixed, filling the screen, never moving
		var src := Rect2(Vector2.ZERO, bg_tex.get_size())
		var k := maxf(S.x / src.size.x, S.y / src.size.y)
		draw_texture_rect_region(bg_tex, Rect2((S.x - src.size.x * k) * 0.5, (S.y - src.size.y * k) * 0.5, src.size.x * k, src.size.y * k), src)
		draw_rect(Rect2(Vector2.ZERO, S), Color(0.01, 0.02, 0.04, Data.HUB_BG_WASH))
		draw_rect(Rect2(0, 0, S.x, 116), Color(0, 0, 0, Data.HUB_HEADER_BAND))
	else:   # v5.8 (owner): no old placeholder pictures: plain black until the room picture is in
		draw_rect(Rect2(Vector2.ZERO, S), Color.BLACK)
	# darken behind UI (v3.1: a band under the tabs and name, and a fade at the foot for the status line)
	draw_rect(Rect2(Vector2.ZERO, Vector2(S.x, CONTENT_Y - 4.0)), Color(0, 0, 0, 0.42))
	draw_line(Vector2(0, CONTENT_Y - 4.0), Vector2(S.x, CONTENT_Y - 4.0), Color(CYAN, 0.25), 1.0)
	for i in 8:
		draw_rect(Rect2(0, S.y - 70.0 + i * 9.0, S.x, 9.0), Color(0, 0, 0, 0.05 + i * 0.05))

## Which planet this base belongs to, if that planet has a surface (orbital port or a town on it).
func _surface_planet() -> String:
	var id: String = base.get("id", "")
	if Surface.has_surface(id): return id
	for pid in Surface.PLANETS:
		for l in Surface.PLANETS[pid]["locations"]:
			if l["id"] == id: return pid
	return ""

## Fast travel: every landing site on the planet; pick one to fly straight there.
func _surface_page() -> void:
	var pid := _surface_planet()
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 18
	v.offset_top = 14
	v.offset_right = -18
	v.add_theme_constant_override("separation", 8)
	content.add_child(v)
	var intro := _label(16, CYAN)
	var g := Surface.grid(pid)
	intro.text = "%s · %d×%d surface sectors, wrapping around the globe. Choose where to set down:" % [Surface.PLANETS[pid]["name"], g, g]
	v.add_child(intro)
	for l in Surface.PLANETS[pid]["locations"]:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		var lab := _label(17, Color(1, 1, 1))
		lab.text = "%s  ·  %s\n%s" % [l["name"], l["role"], Surface.tile_name(pid, int(l["tile"])).capitalize()]
		lab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(lab)
		var b := Button.new()
		b.name = "Go_" + l["id"]
		b.text = "HERE" if l["id"] == base.get("id", "") else "TRAVEL"
		b.disabled = l["id"] == base.get("id", "")
		b.custom_minimum_size = Vector2(150, 54)
		b.pressed.connect(func(): descend_requested.emit(pid, l["id"]))
		row.add_child(b)
		v.add_child(row)


## v12.97 (owner brief: dealer hooks, ADDITIONAL entries): the station faction's fleet (FleetCatalog), below the ships
## for sale. Not for sale; stats are the PLACEHOLDER table. A ship whose deck plan is built has a DECK PLAN button.
func _fleet_dealer_cards(list: VBoxContainer) -> void:
	var fac := str((Data.SYSTEMS.get(GS.system_id, {}) as Dictionary).get("faction", ""))
	for rid in Data.ROOM_WALK:   # v13.486 (owner: "put it in the game so I can walk it"): the built 3D test rooms, at every dealer
		var rb := Button.new()
		rb.name = "WalkRoom_" + str(rid)
		rb.text = "WALK ROOM: " + str((Data.ROOM_WALK[rid] as Dictionary)["title"]).to_upper()
		rb.custom_minimum_size = Vector2(0, 54)
		var rr := str(rid)
		rb.pressed.connect(func(): room_walk_requested.emit(rr))
		list.add_child(rb)
	var ents := FleetCatalog.dealer_entries(fac)
	if ents.is_empty(): return
	var hd := _label(18, GOLD)
	hd.text = "%s FLEET  ·  not for sale (stats are placeholders)" % fac.to_upper()
	hd.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	list.add_child(hd)
	for e in ents:
		var card := HBoxContainer.new()
		card.name = "Fleet_" + str(e["id"])
		var tr := TextureRect.new()
		tr.texture = load(str(e["token"])) if ResourceLoader.exists(str(e["token"])) else null
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.custom_minimum_size = Vector2(54, 54)
		card.add_child(tr)
		var l := _label(15, Color(1, 1, 1))
		l.text = "%s — %s" % [str(e["name"]).to_upper(), str(e["role"])]
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_child(l)
		if FleetCatalog.has_model(str(e["id"])):   # v13.140: the ship's 3D model in the Station Viewer (◀ ▶ through the rest)
			var vb := Button.new()
			vb.name = "View3D_" + str(e["id"])
			vb.text = "VIEW 3D"
			vb.custom_minimum_size = Vector2(110, 46)
			var vid := str(e["id"])
			vb.pressed.connect(func(): open_fleet_viewer(vid))
			card.add_child(vb)
		if ShipInterior.can_open(str(e["id"])):
			var b := Button.new()
			b.name = "Deck_" + str(e["id"])
			b.text = "DECK PLAN"
			b.custom_minimum_size = Vector2(120, 46)
			var sid := str(e["id"])
			b.pressed.connect(func(): interior_requested.emit(sid))
			card.add_child(b)
		list.add_child(card)
