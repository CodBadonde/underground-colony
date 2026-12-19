extends CanvasLayer
## Heads-up display for the first playtest: resources, oxygen meter with trend,
## Shift clock, tool buttons (dig / build / cancel / inventory), build menu, speed, alerts.

signal mode_changed(mode: String, build_item: String)
signal speed_changed(speed: float)
signal focus_requested(world_pos: Vector2)

const BTN := 88
const TREND_INTERVAL := 5.0   # oxygen trend refresh, real seconds (Conor's request)
const LABEL_INTERVAL := 0.5

var sim: SimWorld
var rules: Dictionary
var mode := ""                 # "", "dig", "build", "cancel"
var build_item := ""
var _res_labels := {}
var _o2_bar := ProgressBar.new()
var _o2_label := Label.new()
var _shift_label := Label.new()
var _toast := Label.new()
var _toast_time := 0.0
var _hint := Label.new()
var _mode_buttons := {}
var _speed_buttons := {}
var _build_menu := PanelContainer.new()
var _inventory := PanelContainer.new()
var _inventory_list := VBoxContainer.new()
var _alert := Button.new()
var _o2_last := -1.0
var _o2_last_time := 0.0
var _o2_rate := 0.0
var _trend_timer := 0.0
var _label_timer := 0.0


func setup(p_sim: SimWorld, p_rules: Dictionary) -> void:
	sim = p_sim
	rules = p_rules
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_build_top_bar(root)
	_build_tools(root)
	_build_speed(root)
	_build_build_menu(root)
	_build_inventory(root)
	_toast.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast.position = Vector2(-300, 90)
	_toast.size = Vector2(600, 40)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.add_theme_font_size_override("font_size", 26)
	_toast.add_theme_color_override("font_outline_color", Color.BLACK)
	_toast.add_theme_constant_override("outline_size", 8)
	root.add_child(_toast)
	_hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_hint.position = Vector2(-300, -60)
	_hint.size = Vector2(600, 40)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.add_theme_font_size_override("font_size", 22)
	_hint.add_theme_color_override("font_outline_color", Color.BLACK)
	_hint.add_theme_constant_override("outline_size", 6)
	root.add_child(_hint)
	_refresh_labels()
	_update_trend()


func _panel_style() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.07, 0.06, 0.82)
	sb.set_corner_radius_all(12)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	return sb


func _icon(path: String, size: int) -> TextureRect:
	var t := TextureRect.new()
	t.texture = load(path)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.custom_minimum_size = Vector2(size, size)
	return t


func _build_top_bar(root: Control) -> void:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _panel_style())
	panel.position = Vector2(10, 10)
	root.add_child(panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	panel.add_child(row)
	for r in ["dirt", "stone", "water", "copper", "algae"]:
		row.add_child(_icon("res://art/resources/res_%s.png" % r, 40))
		var l := Label.new()
		l.add_theme_font_size_override("font_size", 22)
		l.custom_minimum_size = Vector2(48, 0)
		row.add_child(l)
		_res_labels[r] = l
	row.add_child(VSeparator.new())
	row.add_child(_icon("res://art/resources/res_oxygen.png", 40))
	_o2_bar.custom_minimum_size = Vector2(150, 22)
	_o2_bar.show_percentage = false
	_o2_bar.max_value = float(rules.capacity.oxygen)
	_o2_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.2, 0.2, 0.22)
	bg.set_corner_radius_all(6)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.45, 0.75, 0.95)
	fill.set_corner_radius_all(6)
	_o2_bar.add_theme_stylebox_override("background", bg)
	_o2_bar.add_theme_stylebox_override("fill", fill)
	row.add_child(_o2_bar)
	_o2_label.add_theme_font_size_override("font_size", 22)
	_o2_label.custom_minimum_size = Vector2(190, 0)
	row.add_child(_o2_label)
	row.add_child(VSeparator.new())
	_shift_label.add_theme_font_size_override("font_size", 22)
	row.add_child(_shift_label)
	_alert.icon = load("res://art/alerts/alert_cant_reach.png")
	_alert.expand_icon = true
	_alert.custom_minimum_size = Vector2(210, 56)
	_alert.add_theme_font_size_override("font_size", 20)
	_alert.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_alert.position = Vector2(-220, 84)
	_alert.visible = false
	_alert.pressed.connect(_on_alert)
	root.add_child(_alert)


func _tool_button(path: String) -> TextureButton:
	var b := TextureButton.new()
	b.texture_normal = load(path)
	b.ignore_texture_size = true
	b.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	b.custom_minimum_size = Vector2(BTN, BTN)
	return b


func _build_tools(root: Control) -> void:
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	box.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	box.position = Vector2(-(BTN + 10) * 4 - 10, -BTN - 14)
	root.add_child(box)
	for m in ["dig", "build", "cancel"]:
		var b := _tool_button("res://art/buttons/btn_%s.png" % m)
		b.pressed.connect(_on_mode_pressed.bind(m))
		box.add_child(b)
		_mode_buttons[m] = b
	var inv := _tool_button("res://art/buttons/btn_inventory.png")
	inv.pressed.connect(func(): _inventory.visible = not _inventory.visible; _build_menu.visible = false; _refresh_labels())
	box.add_child(inv)


func _build_speed(root: Control) -> void:
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	box.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	box.position = Vector2(14, -78)
	root.add_child(box)
	for pair in [["pause", 0.0], ["speed_1x", 1.0], ["speed_2x", 2.0], ["speed_4x", 4.0]]:
		var b := _tool_button("res://art/buttons/btn_%s.png" % pair[0])
		b.custom_minimum_size = Vector2(64, 64)
		b.pressed.connect(_on_speed.bind(pair[1]))
		box.add_child(b)
		_speed_buttons[pair[1]] = b
	_highlight_speed(1.0)


func _build_build_menu(root: Control) -> void:
	_build_menu.add_theme_stylebox_override("panel", _panel_style())
	_build_menu.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_build_menu.position = Vector2(-520, -BTN - 14 - 330)
	_build_menu.visible = false
	root.add_child(_build_menu)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 6)
	_build_menu.add_child(list)
	var items := [["ladder", "Ladder", "res://art/buildings/ladder.png", rules.ladder.cost],
		["floor", "Floor tile", "res://art/buildings/floor_built.png", rules.built_floor.cost]]
	for key in sim.building_defs:
		var def: Dictionary = sim.building_defs[key]
		if def.get("buildable", false):
			var art: String = def.art.keys()[0]
			if key == "toilet":
				art = "vacant"
			items.append([key, def.name, "res://art/buildings/%s_%s.png" % [key, art], def.cost])
	for it in items:
		var b := Button.new()
		b.custom_minimum_size = Vector2(480, 56)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.icon = load(it[2])
		b.expand_icon = true
		b.add_theme_font_size_override("font_size", 22)
		b.add_theme_constant_override("icon_max_width", 48)
		var size_txt := ""
		if sim.building_defs.has(it[0]):
			var fp: Array = sim.building_defs[it[0]].footprint
			size_txt = "  [%d×%d]" % [fp[0], fp[1]]
		b.text = "  %s%s   —   %s" % [it[1], size_txt, _cost_text(it[3])]
		b.pressed.connect(_on_build_item.bind(it[0], it[1]))
		list.add_child(b)


func _cost_text(cost: Dictionary) -> String:
	var parts: Array = []
	for r in cost:
		parts.append("%d %s" % [int(cost[r]), "dirt/stone" if r == "basic" else r])
	return ", ".join(parts)


func _build_inventory(root: Control) -> void:
	_inventory.add_theme_stylebox_override("panel", _panel_style())
	_inventory.set_anchors_preset(Control.PRESET_CENTER)
	_inventory.position = Vector2(-180, -200)
	_inventory.custom_minimum_size = Vector2(360, 0)
	_inventory.visible = false
	root.add_child(_inventory)
	_inventory_list.add_theme_constant_override("separation", 6)
	_inventory.add_child(_inventory_list)


func _refresh_inventory() -> void:
	for c in _inventory_list.get_children():
		c.queue_free()
	var title := Label.new()
	title.text = "Colony inventory"
	title.add_theme_font_size_override("font_size", 26)
	_inventory_list.add_child(title)
	for r in rules.resources:
		var row := HBoxContainer.new()
		row.add_child(_icon("res://art/resources/res_%s.png" % r, 44))
		var l := Label.new()
		var cap: float = sim.ledger.capacity.get(r, INF)
		var amt := sim.ledger.get_amount(r)
		l.text = "  %s: %d%s" % [r.capitalize(), int(amt), (" / %d" % int(cap)) if cap != INF else ""]
		l.add_theme_font_size_override("font_size", 24)
		row.add_child(l)
		_inventory_list.add_child(row)
	var close := Button.new()
	close.text = "Close"
	close.add_theme_font_size_override("font_size", 22)
	close.pressed.connect(func(): _inventory.visible = false)
	_inventory_list.add_child(close)


func _on_mode_pressed(m: String) -> void:
	_inventory.visible = false
	if m == "build":
		_build_menu.visible = not _build_menu.visible
		if not _build_menu.visible and mode == "build":
			_set_mode("", "")
		return
	_build_menu.visible = false
	_set_mode("" if mode == m else m, "")


func _on_build_item(key: String, label: String) -> void:
	_build_menu.visible = false
	_set_mode("build", key)
	_hint_text("Building: %s — tap where it goes (bottom-left tile)" % label if sim.building_defs.has(key) else "Building: %s — tap a tile" % label)


func _set_mode(m: String, item: String) -> void:
	mode = m
	build_item = item
	for k in _mode_buttons:
		_mode_buttons[k].modulate = Color(1.3, 1.2, 0.6) if k == m else Color.WHITE
	match m:
		"dig": _hint_text("Dig mode: tap tiles to add them to the dig queue")
		"cancel": _hint_text("Cancel mode: tap a queued job to cancel it, or a ladder/building to remove it")
		"": _hint_text("")
	mode_changed.emit(m, item)


func _hint_text(t: String) -> void:
	_hint.text = t


func _on_speed(s: float) -> void:
	_highlight_speed(s)
	speed_changed.emit(s)


func _highlight_speed(s: float) -> void:
	for k in _speed_buttons:
		_speed_buttons[k].modulate = Color(1.3, 1.2, 0.6) if k == s else Color(1, 1, 1, 0.75)


func toast(t: String) -> void:
	_toast.text = t
	_toast_time = 2.5


func _on_alert() -> void:
	var list := sim.unreachable_jobs()
	if list.is_empty():
		return
	var c: Vector2i = list[0].cell
	focus_requested.emit(Vector2(c.x + 0.5, c.y + 0.5) * 256.0)


func _process(dt: float) -> void:
	_trend_timer += dt
	_label_timer += dt
	if _toast_time > 0.0:
		_toast_time -= dt
		_toast.modulate.a = clampf(_toast_time, 0.0, 1.0)
	if _trend_timer >= TREND_INTERVAL:
		_update_trend()
	if _label_timer >= LABEL_INTERVAL:
		_refresh_labels()


func _update_trend() -> void:
	## Oxygen trend is sampled every 5 seconds to keep the phone's work low.
	var o2 := sim.ledger.get_amount("oxygen")
	var now: float = sim.game_time
	if _o2_last >= 0.0 and now - _o2_last_time > 0.001:
		_o2_rate = (o2 - _o2_last) / (now - _o2_last_time)  # per game second, same at any speed
	_o2_last = o2
	_o2_last_time = now
	_trend_timer = 0.0
	var arrow := "–"
	var col := Color(0.85, 0.85, 0.85)
	if _o2_rate > 0.01:
		arrow = "▲"
		col = Color(0.45, 0.95, 0.5)
	elif _o2_rate < -0.01:
		arrow = "▼"
		col = Color(1.0, 0.45, 0.4)
	_o2_label.text = "%d  %s %+.1f/s" % [int(o2), arrow, _o2_rate]
	_o2_label.add_theme_color_override("font_color", col)
	_o2_bar.value = o2


func _refresh_labels() -> void:
	_label_timer = 0.0
	for r in _res_labels:
		_res_labels[r].text = str(int(sim.ledger.get_amount(r)))
	_o2_bar.value = sim.ledger.get_amount("oxygen")
	var length := float(rules.shift.length)
	var rest := float(rules.shift.rest)
	var t := sim.shift_time
	var left := (length - rest - t) if not sim.resting else (length - t)
	_shift_label.text = "Shift %d · %s %d:%02d" % [sim.shift_number, "Rest" if sim.resting else "Work", int(left) / 60, int(left) % 60]
	var bad := sim.unreachable_jobs().size()
	_alert.visible = bad > 0
	_alert.text = " Can't reach: %d" % bad
	if _inventory.visible:
		_refresh_inventory()
