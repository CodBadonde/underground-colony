class_name UiKit
extends RefCounted
## Small helpers for building the HUD and screens in code (big, phone-friendly controls, G-055).

const DARK := Color(0.16, 0.12, 0.09)        # text on Conor's parchment panel frame
const LIGHT := Color(0.96, 0.93, 0.86)       # text on the dark quick panels
const GOOD := Color(0.4, 0.9, 0.45)
const BAD := Color(1.0, 0.45, 0.4)
const FRAME := "res://art/ui/panel_frame.png"


static func theme(font_size: int, text: Color) -> Theme:
	var t := Theme.new()
	t.default_font_size = font_size
	t.set_color("font_color", "Label", text)
	return t


static func dark_panel(alpha := 0.86) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.07, 0.06, alpha)
	sb.set_corner_radius_all(12)
	sb.border_color = Color(0.55, 0.45, 0.3, 0.7)
	sb.set_border_width_all(2)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	return sb


static func tint_panel(c: Color, radius := 8) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = c
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 2
	sb.content_margin_bottom = 2
	return sb


static func label(text: String, size := 0, color := Color(0, 0, 0, 0)) -> Label:
	var l := Label.new()
	l.text = text
	if size > 0:
		l.add_theme_font_size_override("font_size", size)
	if color.a > 0.0:
		l.add_theme_color_override("font_color", color)
	return l


static func icon(path: String, size: float) -> Control:
	## A square icon, or an empty spacer of the same size if the art doesn't exist yet.
	if not ResourceLoader.exists(path):
		var c := Control.new()
		c.custom_minimum_size = Vector2(size, size)
		return c
	var t := TextureRect.new()
	t.texture = load(path)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.custom_minimum_size = Vector2(size, size)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


static func res_icon(r: String, size: float) -> Control:
	return icon("res://art/resources/res_%s.png" % r, size)


static func bar(max_value: float, fill: Color, size: Vector2) -> ProgressBar:
	var b := ProgressBar.new()
	b.max_value = max_value
	b.show_percentage = false
	b.custom_minimum_size = size
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.15, 0.14, 0.14, 0.9)
	bg.set_corner_radius_all(6)
	var fg := StyleBoxFlat.new()
	fg.bg_color = fill
	fg.set_corner_radius_all(6)
	b.add_theme_stylebox_override("background", bg)
	b.add_theme_stylebox_override("fill", fg)
	return b


static func set_bar_color(b: ProgressBar, c: Color) -> void:
	var fg: StyleBoxFlat = b.get_theme_stylebox("fill")
	if fg.bg_color != c:
		fg = fg.duplicate()
		fg.bg_color = c
		b.add_theme_stylebox_override("fill", fg)


static func button(text: String, size := Vector2(0, 64), font := 24) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = size
	b.add_theme_font_size_override("font_size", font)
	return b


static func rate_text(per_min: float) -> String:
	## "▲ 12/min", "▼ 3.5/min" or "–" (G-047: rates are per game minute).
	if absf(per_min) < 0.05:
		return "–"
	var n := absf(per_min)
	var s := ("%d" % roundi(n)) if n >= 10.0 else ("%.1f" % n)
	return ("▲ " if per_min > 0 else "▼ ") + s + "/min"


static func rate_color(per_min: float) -> Color:
	if absf(per_min) < 0.05:
		return Color(0.8, 0.8, 0.8)
	return GOOD if per_min > 0 else BAD


static func need_color(v: float) -> Color:
	if v >= 50.0:
		return Color(0.35, 0.8, 0.4)
	if v >= 25.0:
		return Color(0.95, 0.75, 0.25)
	return Color(0.95, 0.3, 0.25)


static func clear(n: Node) -> void:
	for c in n.get_children():
		n.remove_child(c)
		c.queue_free()


static func framed_screen(title: String) -> Array:
	## A full-screen screen on Conor's panel frame (dims the game behind it).
	## Returns [root Control, title Label, content VBoxContainer, bottom HBoxContainer].
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	root.theme = theme(24, DARK)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	var frame := TextureRect.new()
	frame.texture = load(FRAME)
	frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	frame.stretch_mode = TextureRect.STRETCH_SCALE
	frame.set_anchors_preset(Control.PRESET_CENTER)
	var fs := Vector2(1150, 700)
	frame.size = fs
	frame.position = -fs / 2.0
	root.add_child(frame)
	var t := label(title, 30, LIGHT)
	t.add_theme_color_override("font_outline_color", Color(0.1, 0.08, 0.05))
	t.add_theme_constant_override("outline_size", 8)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	t.position = Vector2(fs.x * 0.33, fs.y * 0.012)
	t.size = Vector2(fs.x * 0.34, fs.y * 0.105)
	frame.add_child(t)
	var content := VBoxContainer.new()
	content.position = Vector2(fs.x * 0.095, fs.y * 0.165)
	content.size = Vector2(fs.x * 0.81, fs.y * 0.62)
	content.add_theme_constant_override("separation", 8)
	frame.add_child(content)
	var bottom := HBoxContainer.new()
	bottom.alignment = BoxContainer.ALIGNMENT_CENTER
	bottom.add_theme_constant_override("separation", 20)
	bottom.position = Vector2(fs.x * 0.095, fs.y * 0.79)
	bottom.size = Vector2(fs.x * 0.81, fs.y * 0.075)
	frame.add_child(bottom)
	return [root, t, content, bottom]
