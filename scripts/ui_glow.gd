class_name UiGlow
extends CanvasLayer
## v13.663 (owner: "if I ask her a question about my interface, she can highlight it, make it glow yellow or something, like an
## outer glow ... telling you what to push"): Aurora points at a button. It works on the flight console (hud.buttons) and on
## any page made of real buttons (the hub, the boards, the hangar). The glow is drawn over everything and takes no taps.

var main: Node
var id := ""
var t := 0.0
var left := 0.0
var shown := Rect2()   # (tests) where it was drawn last
var _c: Control

func _ready() -> void:
	layer = 119   # over every page, under the FULL SCREEN button
	_c = Control.new()
	_c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_c.draw.connect(_draw_glow)
	add_child(_c)
	_c.visible = false

static func slug(s: String) -> String:
	var out := ""
	for ch in s.strip_edges().to_lower():
		out += ch if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9") else "_"
	while out.contains("__"): out = out.replace("__", "_")
	return out.trim_prefix("_").trim_suffix("_")

func _flying() -> bool: return str(main.state) == "flight" and main.hud.visible and is_instance_valid(main.space)

## the real buttons on this page: slug -> Button
func _page() -> Dictionary:
	var out := {}
	var view := _c.get_viewport_rect()
	for n in main.hub.find_children("*", "Button", true, false):
		var b := n as Button
		if b.text.strip_edges().length() < 2 or b.text.length() > 28 or b.text.contains("\n") or not b.is_visible_in_tree(): continue
		if not view.encloses(b.get_global_rect().grow(-4.0)): continue   # (scrolled away)
		var k := slug(b.text)
		if k != "" and not out.has(k): out[k] = b
		if out.size() >= 40: break
	return out

## what she can point at now: id -> the name on it
func names() -> Dictionary:
	var out := {}
	if _flying():
		for k in Data.UI_TIPS: out[k] = str(Data.UI_TIPS[k][0])
		return out
	if not main.hub.visible: return out
	var P := _page()
	for k in P: out[k] = (P[k] as Button).text.strip_edges().to_upper()
	return out

func rect_of(k: String) -> Rect2:
	if _flying():
		var B: Dictionary = main.hud.buttons
		if B.has(k): return B[k]
		if not Data.UI_TIPS.has(k): return Rect2()
		if B.has("dock_up"): return B["dock_up"]   # (the console is pushed down: the tab that brings it back)
		var g: Dictionary = main.hud.dash_geo()
		if g.has(k):   # (that side is folded away: its tab)
			var tab := "dock_l" if (g["blk_l"] as Rect2).grow(4.0).encloses(g[k]) else "dock_r"
			if B.has(tab): return B[tab]
		return Rect2()
	var P := _page()
	return (P[k] as Button).get_global_rect() if P.has(k) else Rect2()

func point(k: String) -> bool:
	if rect_of(k).size == Vector2.ZERO: return false
	id = k
	left = Data.UI_GLOW_S
	t = 0.0
	_c.visible = true
	return true

## the button a sentence names ("what does the cloak button do"): the longest name in it, "" if none
func named(txt: String) -> String:
	var q := " " + slug(txt).replace("_", " ") + " "
	var best := ""
	var n := 0
	var N := names()
	for k in N:
		var w := slug(str(N[k])).replace("_", " ")
		if w.length() > n and w.length() > 2 and q.contains(" " + w + " "):
			best = k
			n = w.length()
	return best

func _process(dt: float) -> void:
	if left <= 0.0: return
	left -= dt
	t += dt
	shown = rect_of(id)
	_c.visible = left > 0.0 and shown.size != Vector2.ZERO
	_c.queue_redraw()

func _draw_glow() -> void:
	var k := 0.55 + 0.45 * sin(t * 5.0)
	for i in 6:   # the outer glow: wider and fainter
		var g := 3.0 + i * (3.0 + 1.5 * k)
		var sb := StyleBoxFlat.new()
		sb.draw_center = false
		sb.set_border_width_all(4)
		sb.set_corner_radius_all(int(10.0 + g))
		sb.border_color = Color(1.0, 0.86, 0.15, (0.95 - i * 0.16) * (0.5 + 0.5 * k))
		_c.draw_style_box(sb, shown.grow(g))
