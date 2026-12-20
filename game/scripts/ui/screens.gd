extends Control
## Full-screen screens on Conor's panel frame: Delver stats (G-062), Shift Summary with
## recruits (G-063) and the game menu. Full-screen screens pause the game (G-048).

signal opened
signal closed(which: String)
signal save_pressed
signal new_game_pressed

var sim: SimWorld
var rules: Dictionary
var which := ""
var _root: Control
var _delver_id := -1
var _timer := 0.0
var _summary: Dictionary = {}
var _confirm_new := false
var save_note := ""


func setup(p_sim: SimWorld, p_rules: Dictionary) -> void:
	sim = p_sim
	rules = p_rules
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func is_open() -> bool:
	return which != ""


func close() -> void:
	if _root:
		_root.queue_free()
		_root = null
	var was := which
	which = ""
	if was != "":
		closed.emit(was)


func _open(w: String, title: String) -> Array:
	var first := which == ""
	if _root:
		_root.queue_free()
	which = w
	var parts := UiKit.framed_screen(title)
	_root = parts[0]
	add_child(_root)
	if first:
		opened.emit()
	return parts


func _process(dt: float) -> void:
	if which != "delver":
		return
	_timer += dt
	if _timer >= 1.0:
		_timer = 0.0
		show_delver(_delver_id)  # needs keep moving while paused only if unpaused; cheap anyway


# ---------------------------------------------------------------- Delver stats (G-062)

func show_delver(id: int) -> void:
	var d := sim.delver_by_id(id)
	if d.is_empty():
		close()
		return
	_delver_id = id
	var parts := _open("delver", d.name)
	var content: VBoxContainer = parts[2]
	var bottom: HBoxContainer = parts[3]
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 26)
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(cols)
	# Left: portrait, archetype, what they're doing, needs.
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(330, 0)
	left.add_theme_constant_override("separation", 4)
	cols.add_child(left)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	top.add_child(UiKit.icon("res://art/characters/%s_towards.png" % d.kind, 70))
	var who := VBoxContainer.new()
	who.add_child(UiKit.label(sim.archetype_name(d.kind), 28))
	var st := UiKit.label(sim.status_text(d), 22)
	st.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	st.custom_minimum_size = Vector2(200, 0)
	who.add_child(st)
	top.add_child(who)
	left.add_child(top)
	left.add_child(UiKit.label("Needs", 22))
	for n in rules.needs.order:
		var v: float = d.needs[n]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		row.add_child(UiKit.icon("res://art/needs/need_%s.png" % n, 32))
		var nl := UiKit.label(rules.needs[n].name, 22)
		nl.custom_minimum_size = Vector2(100, 0)
		row.add_child(nl)
		var b := UiKit.bar(100.0, UiKit.need_color(v), Vector2(150, 22))
		b.value = v
		row.add_child(b)
		row.add_child(UiKit.label("%d" % roundi(v), 20))
		left.add_child(row)
	# Work switches (Conor 2026-12-20): which kinds of job this Delver takes.
	left.add_child(UiKit.label("Jobs they do (tap to switch)", 21))
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 3)
	grid.add_theme_constant_override("v_separation", 4)
	for pair in [["dig", "Dig"], ["build", "Build"], ["operate", "Machines"], ["farm", "Farm"]]:
		var on: bool = d.get("work", {}).get(pair[0], true)
		var b := UiKit.button(("✓ " if on else "✕ ") + pair[1], Vector2(0, 46), 17)
		b.modulate = Color.WHITE if on else Color(1, 0.6, 0.55)
		b.pressed.connect(func():
			sim.set_work_allowed(d, pair[0], not on)
			show_delver(id))
		grid.add_child(b)
	left.add_child(grid)
	# Right: one row per skill, coloured by aptitude, with a text label (G-055 accessibility).
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 3)
	cols.add_child(right)
	var head := HBoxContainer.new()
	head.add_child(_cell("Skill", 170, 20))
	head.add_child(_cell("Level", 70, 20))
	head.add_child(_cell("Progress", 160, 20))
	head.add_child(_cell("Learns", 150, 20))
	right.add_child(head)
	for sk in sim.arch.skills:
		right.add_child(skill_row(sk, d.skills[sk]))
	var prev := UiKit.button("◀", Vector2(90, 60), 28)
	prev.pressed.connect(_cycle.bind(-1))
	bottom.add_child(prev)
	var close_b := UiKit.button("Close", Vector2(200, 60), 26)
	close_b.pressed.connect(close)
	bottom.add_child(close_b)
	var next := UiKit.button("▶", Vector2(90, 60), 28)
	next.pressed.connect(_cycle.bind(1))
	bottom.add_child(next)


func _cell(text: String, w: float, size := 22) -> Label:
	var l := UiKit.label(text, size)
	l.custom_minimum_size = Vector2(w, 0)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return l


func skill_row(sk: String, s: Dictionary, compact := false) -> PanelContainer:
	var apt: Dictionary = sim.arch.aptitudes[s.apt]
	var c: Array = apt.color
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UiKit.tint_panel(Color(c[0], c[1], c[2], 0.55)))
	var row := HBoxContainer.new()
	p.add_child(row)
	var fs := 19 if compact else 22
	row.add_child(_cell(sim.arch.skill_names[sk], 122 if compact else 160, fs))
	row.add_child(_cell(str(s.level), 34 if compact else 60, fs))
	if not compact:
		var b := UiKit.bar(1.0, Color(0.95, 0.85, 0.4), Vector2(150, 16))
		b.value = clampf(float(s.xp) / Skills.xp_to_next(int(s.level)), 0.0, 1.0)
		row.add_child(b)
		row.add_child(_cell("", 10))
	row.add_child(_cell(_apt_label(s.apt), 92 if compact else 150, fs - 2))
	return p


func _apt_label(code: String) -> String:
	return {"E": "Very fast", "T": "Fast", "A": "Normal", "U": "Slow", "P": "Very slow"}.get(code, code)


func _cycle(dir: int) -> void:
	var i := 0
	for k in sim.delvers.size():
		if sim.delvers[k].id == _delver_id:
			i = k
	var d: Dictionary = sim.delvers[posmod(i + dir, sim.delvers.size())]
	show_delver(d.id)


# ---------------------------------------------------------------- Shift Summary (design §4, G-063)

func show_summary(s: Dictionary) -> void:
	_summary = s
	var parts := _open("summary", "Shift %d complete" % int(s.shift))
	var content: VBoxContainer = parts[2]
	var bottom: HBoxContainer = parts[3]
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 30)
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var recruiting: bool = not s.recruits.is_empty()
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(400, 0)
	left.add_theme_constant_override("separation", 2)
	var flow := HFlowContainer.new()  # compact one-line version above the recruit cards
	flow.add_theme_constant_override("h_separation", 16)
	if recruiting:
		content.add_child(flow)
		flow.add_child(UiKit.label("This Shift:", 22))
	else:
		cols.add_child(left)
		left.add_child(UiKit.label("Colony stores this Shift", 24))
	content.add_child(cols)
	var shown := 0
	for r in rules.resources:
		if not s.changes.has(r) or r == "power":
			continue
		var v: float = s.changes[r]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		row.add_child(UiKit.res_icon(r, 28))
		row.add_child(UiKit.label("%s  %+d" % [sim.resource_name(r), roundi(v)], 20, Color(0.1, 0.45, 0.15) if v > 0 else Color(0.6, 0.12, 0.08)))
		(flow if recruiting else left).add_child(row)
		shown += 1
		if shown >= (5 if recruiting else 9):
			break
	if shown == 0 and not recruiting:
		left.add_child(UiKit.label("No change", 20))
	var mid := VBoxContainer.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.add_theme_constant_override("separation", 2)
	cols.add_child(mid)
	if s.recruits.is_empty():
		mid.add_child(UiKit.label("The crew", 24))
		for d in sim.delvers:
			var low := ""
			for n in rules.needs.order:
				if d.needs[n] < 30.0:
					low = "%s low" % rules.needs[n].name.to_lower()
					break
			var who: String = d.name if d.name == sim.archetype_name(d.kind) else "%s (%s)" % [d.name, sim.archetype_name(d.kind)]
			mid.add_child(UiKit.label("%s: %s" % [who, "fine" if low == "" else low], 20))
		mid.add_child(UiKit.label("What happened", 24))
		var evs: Array = s.events.slice(maxi(0, s.events.size() - 6))
		if evs.is_empty():
			mid.add_child(UiKit.label("A quiet Shift.", 20))
		for e in evs:
			var l := UiKit.label("• " + e, 20)
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l.custom_minimum_size = Vector2(420, 0)
			mid.add_child(l)
		var c := UiKit.button("Continue", Vector2(240, 60), 26)
		c.pressed.connect(close)
		bottom.add_child(c)
	else:
		mid.add_child(UiKit.label("A new Delver is at the elevator. Choose one to join the colony:", 24))
		var cards := HBoxContainer.new()
		cards.add_theme_constant_override("separation", 10)
		mid.add_child(cards)
		for i in s.recruits.size():
			cards.add_child(_recruit_card(s.recruits[i], i))
		var no := UiKit.button("No thanks", Vector2(220, 60), 24)
		no.pressed.connect(func():
			sim.accept_recruit(-1)
			close())
		bottom.add_child(no)


func _recruit_card(p: Dictionary, i: int) -> PanelContainer:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UiKit.tint_panel(Color(1, 1, 1, 0.25), 10))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	card.add_child(v)
	var top := HBoxContainer.new()
	top.add_child(UiKit.icon("res://art/characters/%s_towards.png" % p.kind, 90))
	var nm := VBoxContainer.new()
	nm.add_child(UiKit.label(p.name, 22))
	nm.add_child(UiKit.label(sim.archetype_name(p.kind), 18))
	top.add_child(nm)
	v.add_child(top)
	# Their three best skills, coloured by how fast they learn them.
	var ks: Array = sim.arch.skills.duplicate()
	ks.sort_custom(func(a, b): return p.skills[a].level > p.skills[b].level)
	for sk in ks.slice(0, 4):
		v.add_child(skill_row(sk, p.skills[sk], true))
	var pick := UiKit.button("Choose", Vector2(0, 54), 22)
	pick.pressed.connect(func():
		sim.accept_recruit(i)
		close())
	v.add_child(pick)
	return card


# ---------------------------------------------------------------- menu

func show_menu() -> void:
	_confirm_new = false
	var parts := _open("menu", "Menu")
	var content: VBoxContainer = parts[2]
	var bottom: HBoxContainer = parts[3]
	content.alignment = BoxContainer.ALIGNMENT_CENTER
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_theme_constant_override("separation", 16)
	content.add_child(box)
	var save := UiKit.button("Save game", Vector2(380, 76), 28)
	save.pressed.connect(func():
		save_pressed.emit()
		show_menu())
	box.add_child(save)
	var note := UiKit.label(save_note, 20)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(note)
	var new_b := UiKit.button("Start a new colony", Vector2(380, 76), 28)
	new_b.pressed.connect(func():
		if _confirm_new:
			new_game_pressed.emit()
		else:
			_confirm_new = true
			new_b.text = "Tap again to erase the save"
			new_b.add_theme_color_override("font_color", Color(1, 0.5, 0.45)))
	box.add_child(new_b)
	var ver := UiKit.label("Underground Colony %s · Shift %d" % [ProjectSettings.get_setting("application/config/version", ""), sim.shift_number], 18)
	ver.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(ver)
	var c := UiKit.button("Back to the colony", Vector2(300, 60), 26)
	c.pressed.connect(close)
	bottom.add_child(c)


# ---------------------------------------------------------------- first Delver (Conor 2026-12-20)

func show_start() -> void:
	var parts := _open("start", "A new colony")
	var content: VBoxContainer = parts[2]
	var intro := UiKit.label("The elevator has brought one Delver down. Choose who starts the colony:", 24)
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	intro.custom_minimum_size = Vector2(900, 0)
	content.add_child(intro)
	var cards := HBoxContainer.new()
	cards.add_theme_constant_override("separation", 10)
	content.add_child(cards)
	for i in sim.recruit_offer.size():
		cards.add_child(_recruit_card(sim.recruit_offer[i], i))


# ---------------------------------------------------------------- research (stage 2)

func show_research() -> void:
	var parts := _open("research", "Research")
	var content: VBoxContainer = parts[2]
	var bottom: HBoxContainer = parts[3]
	var intro := UiKit.label("Pick what to study. A Delver at a research bench earns points (faster with Research skill).", 21)
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	intro.custom_minimum_size = Vector2(900, 0)
	content.add_child(intro)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(920, 380)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 6)
	scroll.add_child(list)
	for id in sim.research.order:
		list.add_child(_tech_row(id))
	var c := UiKit.button("Close", Vector2(220, 60), 26)
	c.pressed.connect(close)
	bottom.add_child(c)


func _tech_row(id: String) -> PanelContainer:
	var t: Dictionary = sim.research.techs[id]
	var state := sim.tech_state(id)
	var tint: Color = {"done": Color(0.3, 0.75, 0.35, 0.45), "active": Color(0.95, 0.8, 0.3, 0.5),
		"available": Color(1, 1, 1, 0.3), "locked": Color(0.3, 0.3, 0.3, 0.3)}[state]
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UiKit.tint_panel(tint, 10))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	p.add_child(row)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 0)
	row.add_child(left)
	left.add_child(UiKit.label("%s  (%d points)" % [t.name, int(t.cost)], 24))
	var info := UiKit.label(t.info, 19)
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.custom_minimum_size = Vector2(600, 0)
	left.add_child(info)
	var icons := HBoxContainer.new()
	icons.add_theme_constant_override("separation", 6)
	icons.add_child(UiKit.label("Unlocks:" if not t.unlocks.is_empty() else "", 18))
	for key in t.unlocks:
		var def := sim.building_def(key)
		icons.add_child(UiKit.icon("res://art/buildings/%s_%s.png" % [key, def.art.keys()[0]], 40))
		icons.add_child(UiKit.label(def.name + "  ", 18))
	left.add_child(icons)
	var right := VBoxContainer.new()
	right.custom_minimum_size = Vector2(200, 0)
	right.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(right)
	match state:
		"done":
			right.add_child(UiKit.label("Done", 24))
		"active":
			var b := UiKit.bar(float(t.cost), Color(0.95, 0.75, 0.25), Vector2(180, 20))
			b.value = float(sim.research_points.get(id, 0.0))
			right.add_child(b)
			right.add_child(UiKit.label("Studying %d / %d" % [int(b.value), int(t.cost)], 19))
		"available":
			var go := UiKit.button("Study this", Vector2(180, 58), 22)
			go.pressed.connect(func():
				sim.set_active_research(id)
				show_research())
			right.add_child(go)
			if sim.research_points.get(id, 0.0) > 0.0:
				right.add_child(UiKit.label("%d / %d so far" % [int(sim.research_points[id]), int(t.cost)], 18))
		"locked":
			var names: Array = []
			for r in t.requires:
				names.append(sim.research.techs[r].name)
			var l := UiKit.label("Needs " + ", ".join(names), 19)
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l.custom_minimum_size = Vector2(180, 0)
			right.add_child(l)
	return p
