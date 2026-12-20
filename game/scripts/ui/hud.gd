extends CanvasLayer
## Heads-up display: colony bars with per-minute rates (G-047), Shift clock, warnings,
## Delver list, tools, build menu, speed, tap pop-ups (G-061) and full-screen screens.
## Quick pop-ups keep the game running; full-screen screens pause it (G-048).

signal speed_changed(speed: float)
signal focus_requested(world_pos: Vector2)
signal selection_changed(building_id: int)
signal save_requested
signal new_game_requested
signal ghost_changed(ghost: Dictionary)

const T := 256.0
const BTN := 92
const LABEL_INTERVAL := 0.5
const InfoPanel := preload("res://scripts/ui/info_panel.gd")
const Screens := preload("res://scripts/ui/screens.gd")
const CATEGORIES := ["Basics", "Living", "Oxygen", "Power", "Water", "Food", "Research"]
const BAR_RES := {"oxygen": Color(0.45, 0.75, 0.95), "power": Color(0.98, 0.8, 0.3), "water": Color(0.35, 0.6, 0.95)}
const TOP_RES := ["dirt", "stone", "copper", "coal", "algae"]
const FOODS := ["meal", "ration", "raw_mushroom"]

var sim: SimWorld
var rules: Dictionary
var mode := ""                 # "", "dig", "build", "cancel"
var build_item := ""
var chosen_speed := 1.0
var info: PanelContainer
var screens: Control
var _root := Control.new()
var _bars := {}                # res -> [ProgressBar, Label]
var _res_labels := {}
var _food_label: Label
var _shift_label := Label.new()
var _warn_box := VBoxContainer.new()
var _delver_box := VBoxContainer.new()
var _toast := Label.new()
var _toast_time := 0.0
var _hint := Label.new()
var _mode_buttons := {}
var _speed_buttons := {}
var _build_menu := PanelContainer.new()
var _build_grid := GridContainer.new()
var _tab_buttons := {}
var _category := "Basics"
var _label_timer := 0.0
var _warn_sig := ""
var _delver_sig := ""
var _research_btn: Button
var _ghost: Dictionary = {}
var _confirm := HBoxContainer.new()
var _goals := PanelContainer.new()
var _goals_box := VBoxContainer.new()
var _goals_open := true
var _goals_sig := ""


func setup(p_sim: SimWorld, p_rules: Dictionary) -> void:
	sim = p_sim
	rules = p_rules
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = UiKit.theme(22, UiKit.LIGHT)
	add_child(_root)
	_build_top_bar()
	_build_right_top()
	_build_delver_list()
	_build_goals()
	_build_tools()
	_build_speed()
	_build_build_menu()
	_build_confirm()
	info = InfoPanel.new()
	info.setup(sim, rules)
	info.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	info.position = Vector2(-InfoPanel.W - 12, 150)
	info.closed.connect(func(): selection_changed.emit(-1))
	info.research_requested.connect(open_research)
	info.remove_requested.connect(func(c):
		var why := sim.queue_deconstruct(c)
		if why != "":
			toast(why))
	_root.add_child(info)
	_toast.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast.position = Vector2(-350, 150)
	_toast.size = Vector2(700, 40)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.add_theme_font_size_override("font_size", 26)
	_toast.add_theme_color_override("font_outline_color", Color.BLACK)
	_toast.add_theme_constant_override("outline_size", 8)
	_root.add_child(_toast)
	_hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_hint.position = Vector2(-330, -250)
	_hint.size = Vector2(660, 40)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.add_theme_font_size_override("font_size", 22)
	_hint.add_theme_color_override("font_outline_color", Color.BLACK)
	_hint.add_theme_constant_override("outline_size", 6)
	_root.add_child(_hint)
	screens = Screens.new()
	screens.setup(sim, rules)
	screens.opened.connect(func(): _apply_speed())
	screens.closed.connect(_on_screen_closed)
	screens.save_pressed.connect(func(): save_requested.emit())
	screens.new_game_pressed.connect(func(): new_game_requested.emit())
	_root.add_child(screens)
	sim.shift_ended.connect(func(s): screens.show_summary(s))
	sim.research_changed.connect(func(): _warn_sig = "")
	if sim.delvers.is_empty() and not sim.recruit_offer.is_empty():
		screens.show_start()  # pick the first Delver (Conor 2026-12-20)
	sim.event.connect(_on_event)
	_refresh()


# ---------------------------------------------------------------- layout

func _build_top_bar() -> void:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiKit.dark_panel(0.8))
	panel.position = Vector2(10, 8)
	_root.add_child(panel)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 4)
	panel.add_child(rows)
	var row1 := HBoxContainer.new()
	row1.add_theme_constant_override("separation", 8)
	rows.add_child(row1)
	for r in BAR_RES:
		row1.add_child(UiKit.res_icon(r, 38))
		var b := UiKit.bar(1.0, BAR_RES[r], Vector2(80, 20))
		row1.add_child(b)
		var l := UiKit.label("", 20)
		l.custom_minimum_size = Vector2(118, 0)
		row1.add_child(l)
		_bars[r] = [b, l]
	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 6)
	rows.add_child(row2)
	for r in TOP_RES:
		row2.add_child(UiKit.res_icon(r, 34))
		var l := UiKit.label("", 21)
		l.custom_minimum_size = Vector2(52, 0)
		row2.add_child(l)
		_res_labels[r] = l
	row2.add_child(UiKit.res_icon("meal", 34))
	_food_label = UiKit.label("", 21)
	row2.add_child(_food_label)


func _build_right_top() -> void:
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	box.position = Vector2(-330, 8)
	box.custom_minimum_size = Vector2(320, 0)
	box.add_theme_constant_override("separation", 6)
	_root.add_child(box)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override("separation", 8)
	box.add_child(row)
	var clock := PanelContainer.new()
	clock.add_theme_stylebox_override("panel", UiKit.dark_panel(0.8))
	_shift_label.add_theme_font_size_override("font_size", 22)
	clock.add_child(_shift_label)
	row.add_child(clock)
	_research_btn = UiKit.button(" Research", Vector2(0, 60), 22)
	_research_btn.icon = load("res://art/buildings/research_bench_idle.png")
	_research_btn.expand_icon = true
	_research_btn.add_theme_constant_override("icon_max_width", 52)
	_research_btn.visible = false
	_research_btn.pressed.connect(open_research)
	row.add_child(_research_btn)
	var menu := UiKit.button("☰", Vector2(70, 60), 30)
	menu.pressed.connect(func():
		info.close()
		screens.show_menu())
	row.add_child(menu)
	_warn_box.alignment = BoxContainer.ALIGNMENT_BEGIN
	_warn_box.add_theme_constant_override("separation", 4)
	box.add_child(_warn_box)


func _build_delver_list() -> void:
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(10, 112)
	scroll.size = Vector2(84, 440)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_root.add_child(scroll)
	_delver_box.add_theme_constant_override("separation", 6)
	scroll.add_child(_delver_box)


func _build_goals() -> void:
	## First goals for a new colony (Conor 2026-12-20). Tap the title to fold it away.
	_goals.add_theme_stylebox_override("panel", UiKit.dark_panel(0.75))
	_goals.position = Vector2(102, 112)
	_root.add_child(_goals)
	_goals_box.add_theme_constant_override("separation", 2)
	_goals.add_child(_goals_box)


func _refresh_goals() -> void:
	var cur := sim.current_goals(3)
	var sig := "%s:%s:%d" % [_goals_open, str(cur), sim.goals_done.size()]
	if sig == _goals_sig:
		return
	_goals_sig = sig
	_goals.visible = not cur.is_empty()
	UiKit.clear(_goals_box)
	var head := Button.new()
	head.flat = true
	head.text = "Goals %d/%d  %s" % [sim.goals_done.size(), sim.rules.goals.size(), "▾" if _goals_open else "▸"]
	head.add_theme_font_size_override("font_size", 20)
	head.alignment = HORIZONTAL_ALIGNMENT_LEFT
	head.pressed.connect(func():
		_goals_open = not _goals_open
		_refresh_goals())
	_goals_box.add_child(head)
	if _goals_open:
		for i in cur:
			_goals_box.add_child(UiKit.label("☐ " + sim.rules.goals[i].text, 19))
	_goals.reset_size()


func _tool_button(path: String, size := BTN) -> TextureButton:
	var b := TextureButton.new()
	b.texture_normal = load(path)
	b.ignore_texture_size = true
	b.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	b.custom_minimum_size = Vector2(size, size)
	return b


func _build_tools() -> void:
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	box.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	box.position = Vector2(-(BTN + 10) * 4 - 10, -BTN - 14)
	_root.add_child(box)
	for m in ["dig", "build", "cancel"]:
		var b := _tool_button("res://art/buttons/btn_%s.png" % m)
		b.pressed.connect(_on_mode_pressed.bind(m))
		box.add_child(b)
		_mode_buttons[m] = b
	var inv := _tool_button("res://art/buttons/btn_inventory.png")
	inv.pressed.connect(func():
		_build_menu.visible = false
		if info.visible and info.kind == "inventory":
			info.close()
		else:
			info.open("inventory"))
	box.add_child(inv)


func _build_speed() -> void:
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	box.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	box.position = Vector2(14, -82)
	_root.add_child(box)
	for pair in [["pause", 0.0], ["speed_1x", 1.0], ["speed_2x", 2.0], ["speed_4x", 4.0]]:
		var b := _tool_button("res://art/buttons/btn_%s.png" % pair[0], 68)
		b.pressed.connect(set_speed.bind(pair[1]))
		box.add_child(b)
		_speed_buttons[pair[1]] = b
	_highlight_speed()


func _build_build_menu() -> void:
	_build_menu.add_theme_stylebox_override("panel", UiKit.dark_panel(0.9))
	_build_menu.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_build_menu.position = Vector2(-760, -BTN - 14 - 270)
	_build_menu.visible = false
	_root.add_child(_build_menu)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	_build_menu.add_child(v)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	v.add_child(tabs)
	for c in CATEGORIES:
		var b := UiKit.button(c, Vector2(98, 56), 19)
		b.pressed.connect(_show_category.bind(c))
		tabs.add_child(b)
		_tab_buttons[c] = b
	_build_grid.columns = 4
	_build_grid.add_theme_constant_override("h_separation", 8)
	_build_grid.add_theme_constant_override("v_separation", 8)
	v.add_child(_build_grid)
	_show_category(_category)


func _fit_build_menu() -> void:
	## Keep the whole build menu on screen whatever the phone's width (Conor 2026-12-20).
	_build_menu.reset_size()
	var vp := _root.get_viewport_rect().size
	_build_menu.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_build_menu.position = Vector2(maxf(10.0, vp.x - _build_menu.size.x - 10.0), vp.y - BTN - 24 - _build_menu.size.y)


func _build_confirm() -> void:
	## Tick / cross to place the previewed building (Conor 2026-12-20).
	_confirm.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_confirm.position = Vector2(-120, -BTN - 120)
	_confirm.add_theme_constant_override("separation", 40)
	_confirm.visible = false
	_root.add_child(_confirm)
	for pair in [["✓", Color(0.2, 0.6, 0.25, 0.95), true], ["✕", Color(0.7, 0.2, 0.15, 0.95), false]]:
		var b := UiKit.button(pair[0], Vector2(100, 100), 52)
		var sb := UiKit.tint_panel(pair[1], 50)
		b.add_theme_stylebox_override("normal", sb)
		b.add_theme_stylebox_override("hover", sb)
		b.add_theme_stylebox_override("pressed", sb)
		b.add_theme_stylebox_override("disabled", sb)
		b.pressed.connect(_on_confirm.bind(pair[2]))
		_confirm.add_child(b)


func preview_build(c: Vector2i) -> void:
	var why := sim.check_build(build_item, c)
	_ghost = {"item": build_item, "cell": c, "ok": why == ""}
	ghost_changed.emit(_ghost)
	_confirm.visible = true
	_confirm.get_child(0).disabled = why != ""
	_confirm.get_child(0).modulate = Color.WHITE if why == "" else Color(1, 1, 1, 0.35)
	_hint.text = "Tap ✓ to build here, or tap somewhere else" if why == "" else why


func _on_confirm(place: bool) -> void:
	if place and not _ghost.is_empty():
		var why := sim.queue_build(_ghost.item, _ghost.cell)
		if why != "":
			toast(why)
			return
	_clear_ghost()
	_hint.text = "Tap where to build" if mode == "build" else ""


func _clear_ghost() -> void:
	_ghost = {}
	_confirm.visible = false
	ghost_changed.emit(_ghost)


func _build_items(category: String) -> Array:
	var items: Array = []
	if category == "Basics":
		items.append(["ladder", "Ladder", "res://art/buildings/ladder.png", rules.ladder.cost])
		items.append(["floor", "Floor tile", "res://art/buildings/floor_built.png", rules.built_floor.cost])
	for key in sim.building_defs:
		var def: Dictionary = sim.building_defs[key]
		if def.get("buildable", false) and def.get("category", "") == category:
			var art: String = "vacant" if key == "toilet" else ("full" if key == "storage_crate" else def.art.keys()[0])
			items.append([key, def.name, "res://art/buildings/%s_%s.png" % [key, art], def.cost])
	return items


func _show_category(c: String) -> void:
	_category = c
	if _build_menu.visible:
		_fit_build_menu.call_deferred()
	for k in _tab_buttons:
		_tab_buttons[k].modulate = Color(1.35, 1.2, 0.6) if k == c else Color.WHITE
	UiKit.clear(_build_grid)
	for it in _build_items(c):
		var b := Button.new()
		b.custom_minimum_size = Vector2(158, 168)
		b.icon = load(it[2])
		b.expand_icon = true
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		b.add_theme_constant_override("icon_max_width", 92)
		b.add_theme_font_size_override("font_size", 18)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var size_txt := ""
		if sim.building_defs.has(it[0]):
			var fp: Array = sim.building_defs[it[0]].footprint
			size_txt = " %d×%d" % [fp[0], fp[1]]
		var tech := sim.locked_by(it[0]) if sim.building_defs.has(it[0]) else ""
		b.text = "%s%s\n%s" % [it[1], size_txt, _cost_text(it[3])]
		if tech != "":
			# Locked until researched: shown so the player knows what research is for.
			b.text = "%s\nResearch: %s" % [it[1], sim.research.techs[tech].name]
			b.modulate = Color(0.55, 0.55, 0.6, 0.85)
			b.pressed.connect(func(): toast("Research %s first (research bench)" % sim.research.techs[tech].name))
		else:
			if not sim.ledger.can_afford(it[3]):
				b.modulate = Color(1, 0.7, 0.7, 0.8)
			b.pressed.connect(_on_build_item.bind(it[0], it[1]))
		_build_grid.add_child(b)


func _cost_text(cost: Dictionary) -> String:
	var parts: Array = []
	for r in cost:
		parts.append("%d %s" % [int(cost[r]), "dirt/stone" if r == "basic" else sim.resource_name(r).to_lower()])
	return ", ".join(parts)


# ---------------------------------------------------------------- input from the world

func world_tap(world_pos: Vector2) -> void:
	## Tap with no tool selected: a Delver opens the stats screen, a building or a queued job
	## opens its quick pop-up, anything else closes the pop-up.
	_build_menu.visible = false
	var p := world_pos / T
	for d in sim.delvers:
		if d.hidden:
			continue
		if absf(p.x - (d.pos.x + 0.5)) < 0.45 and p.y > d.pos.y - 0.55 and p.y < d.pos.y + 1.25:
			open_delver(d.id)
			return
	var c := Vector2i(floori(p.x), floori(p.y))
	var jid := sim.job_at(c)
	if jid != -1 and not sim.jobs[jid].kind in ["build", "upgrade"]:
		_open_info("job", jid)
		return
	var bid := sim.building_at_cell(c)
	if bid != -1 and sim.building_def(sim.buildings[bid].type).get("buildable", false):
		if not sim.buildings[bid].built and jid != -1:
			_open_info("job", jid)
		else:
			_open_info("building", bid)
		return
	if jid != -1:
		_open_info("job", jid)
		return
	info.close()


func _open_info(kind: String, id: int) -> void:
	info.open(kind, id)
	selection_changed.emit(id if kind == "building" else -1)


func open_research() -> void:
	info.close()
	_build_menu.visible = false
	screens.show_research()


func open_delver(id: int) -> void:
	info.close()
	_build_menu.visible = false
	screens.show_delver(id)


# ---------------------------------------------------------------- tools and speed

func _on_mode_pressed(m: String) -> void:
	info.close()
	if m == "build":
		_build_menu.visible = not _build_menu.visible
		if _build_menu.visible:
			_show_category(_category)
			_fit_build_menu.call_deferred()
		elif mode == "build":
			_set_mode("", "")
		return
	_build_menu.visible = false
	_set_mode("" if mode == m else m, "")


func _on_build_item(key: String, label: String) -> void:
	_build_menu.visible = false
	_set_mode("build", key)
	_hint.text = ("Building: %s. Tap where it goes, then ✓" % label)


func _set_mode(m: String, item: String) -> void:
	mode = m
	build_item = item
	_clear_ghost()
	for k in _mode_buttons:
		_mode_buttons[k].modulate = Color(1.3, 1.2, 0.6) if k == m else Color.WHITE
	match m:
		"dig": _hint.text = "Dig: tap tiles to mark them for digging"
		"cancel": _hint.text = "Cancel: tap a job to cancel it, or a ladder or building to remove it"
		"": _hint.text = ""


func set_speed(s: float) -> void:
	chosen_speed = s
	_highlight_speed()
	_apply_speed()


func _apply_speed() -> void:
	speed_changed.emit(0.0 if screens.is_open() else chosen_speed)


func _on_screen_closed(which: String) -> void:
	if which == "summary" or which == "start":
		chosen_speed = 1.0  # back at normal speed after the summary (G-048)
		_highlight_speed()
		save_requested.emit()  # keeps the recruit choice
	_apply_speed()


func _highlight_speed() -> void:
	for k in _speed_buttons:
		_speed_buttons[k].modulate = Color(1.3, 1.2, 0.6) if k == chosen_speed else Color(1, 1, 1, 0.75)


func toast(t: String) -> void:
	_toast.text = t
	_toast_time = 2.8


func _on_event(t: String) -> void:
	if t.contains("joined") or t.contains("collapsed") or t.contains("reached") or t.begins_with("Goal") \
			or t.begins_with("Research complete") or t.begins_with("Upgraded"):
		toast(t)


# ---------------------------------------------------------------- refresh

func _process(dt: float) -> void:
	_label_timer += dt
	if _toast_time > 0.0:
		_toast_time -= dt
		_toast.modulate.a = clampf(_toast_time, 0.0, 1.0)
	if _label_timer >= LABEL_INTERVAL:
		_refresh()


func _refresh() -> void:
	_label_timer = 0.0
	var L := sim.ledger
	for r in _bars:
		var b: ProgressBar = _bars[r][0]
		var l: Label = _bars[r][1]
		var cap: float = L.capacity.get(r, 1.0)
		var amt := L.get_amount(r)
		b.max_value = maxf(cap, 1.0)
		b.value = amt
		var net := L.net_per_min(r)
		var txt := "%d %s" % [int(amt), UiKit.rate_text(net)]
		var left := L.minutes_left(r)
		if left < 30.0:
			txt += " (%dm)" % maxi(1, int(left))
		l.text = txt
		l.add_theme_color_override("font_color", UiKit.rate_color(net))
	for r in _res_labels:
		_res_labels[r].text = str(int(L.get_amount(r)))
	var food := 0.0
	for f in FOODS:
		food += L.get_amount(f)
	_food_label.text = str(int(food))
	var length := float(rules.shift.length)
	var rest := float(rules.shift.rest)
	var t := sim.shift_time
	var left_s := (length - rest - t) if not sim.resting else (length - t)
	_shift_label.text = "Shift %d · %s %d:%02d" % [sim.shift_number, "Rest" if sim.resting else "Work", int(left_s) / 60, int(left_s) % 60]
	_research_btn.visible = sim.has_built("research_bench")
	_refresh_warnings()
	_refresh_delvers()
	_refresh_goals()


func _warnings() -> Array:
	## [icon, text, action] for each problem the player should know about.
	var out: Array = []
	var L := sim.ledger
	var o2 := L.get_amount("oxygen")
	if o2 < L.capacity.get("oxygen", 1000.0) * 0.15 or L.minutes_left("oxygen") < 3.0:
		out.append(["warn_oxygen", "Oxygen low", "inventory"])
	var food := 0.0
	for f in FOODS:
		food += L.get_amount(f)
	if food < sim.delvers.size() * 2.0:
		out.append(["warn_food", "Food running low", "inventory"])
	var thirsty := false
	var power_short := false
	var off: Array = []
	for b in sim.buildings.values():
		if not b.built:
			continue
		if not b.on:
			off.append(b.id)
		var s: String = b.status
		if s.contains("water") and s.begins_with("Needs"):
			thirsty = true
		if s == "Needs power":
			power_short = true
	if thirsty:
		out.append(["warn_water", "Machines need water", "inventory"])
	if power_short:
		out.append(["warn_power", "Not enough power", "inventory"])
	if not off.is_empty():
		out.append(["warn_off", "%d switched off" % off.size(), "off:%d" % off[0]])
	if sim.active_research == "" and sim.has_built("research_bench") and sim.research_done.size() < sim.research.techs.size():
		out.append(["warn_off", "Choose a research", "research"])
	var full := sim.full_stores()
	if not full.is_empty():
		out.append(["warn_off", "Storage full: %s" % sim.resource_name(full[0]).to_lower(), "inventory"])
	var bad := sim.unreachable_jobs().size()
	if bad > 0:
		out.append(["alert_cant_reach", "Can't reach: %d" % bad, "reach"])
	return out


func _refresh_warnings() -> void:
	var list := _warnings()
	var sig := str(list)
	if sig == _warn_sig:
		return
	_warn_sig = sig
	UiKit.clear(_warn_box)
	for w in list:
		var b := UiKit.button(" " + w[1], Vector2(250, 54), 20)
		b.icon = load("res://art/alerts/%s.png" % w[0])
		b.expand_icon = true
		b.add_theme_constant_override("icon_max_width", 42)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.size_flags_horizontal = Control.SIZE_SHRINK_END
		b.pressed.connect(_on_warning.bind(w[2]))
		_warn_box.add_child(b)


func _on_warning(action: String) -> void:
	if action == "inventory":
		info.open("inventory")
	elif action == "research":
		open_research()
	elif action == "reach":
		var list := sim.unreachable_jobs()
		if not list.is_empty():
			var c: Vector2i = list[0].cell
			focus_requested.emit(Vector2(c.x + 0.5, c.y + 0.5) * T)
	elif action.begins_with("off:"):
		var id := int(action.substr(4))
		if sim.buildings.has(id):
			var b: Dictionary = sim.buildings[id]
			focus_requested.emit(Vector2(b.x + b.w / 2.0, b.y + 0.5) * T)
			_open_info("building", id)


func _refresh_delvers() -> void:
	## Portrait list down the left edge; a red tint means a need is low or they collapsed.
	var sig := ""
	for d in sim.delvers:
		sig += "%d:%s:%s;" % [d.id, d.state == "collapsed", _worst_need(d) < 25.0]
	if sig == _delver_sig:
		return
	_delver_sig = sig
	UiKit.clear(_delver_box)
	for d in sim.delvers:
		var b := Button.new()
		b.custom_minimum_size = Vector2(76, 76)
		b.icon = load("res://art/characters/%s_towards.png" % d.kind)
		b.expand_icon = true
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.tooltip_text = d.name
		if d.state == "collapsed" or _worst_need(d) < 25.0:
			var sb := UiKit.tint_panel(Color(0.7, 0.15, 0.1, 0.85))
			b.add_theme_stylebox_override("normal", sb)
		var id: int = d.id
		b.pressed.connect(func():
			focus_requested.emit((d.pos + Vector2(0.5, 0.0)) * T)
			open_delver(id))
		_delver_box.add_child(b)


func _worst_need(d: Dictionary) -> float:
	var w := 100.0
	for n in d.needs:
		w = minf(w, d.needs[n])
	return w
