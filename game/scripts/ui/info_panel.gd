extends PanelContainer
## Quick details pop-up (G-061): a building, a queued job, or the colony inventory.
## Quick pop-ups never pause the game (G-048); they refresh twice a second while open.

signal closed
signal remove_requested(cell: Vector2i)
signal research_requested

const W := 470.0

var sim: SimWorld
var rules: Dictionary
var kind := ""          # "building", "job", "inventory"
var target := -1
var _box := VBoxContainer.new()
var _timer := 0.0


func setup(p_sim: SimWorld, p_rules: Dictionary) -> void:
	sim = p_sim
	rules = p_rules
	add_theme_stylebox_override("panel", UiKit.dark_panel())
	theme = UiKit.theme(22, UiKit.LIGHT)
	custom_minimum_size = Vector2(W, 0)
	_box.add_theme_constant_override("separation", 6)
	add_child(_box)
	visible = false


func open(p_kind: String, p_target := -1) -> void:
	kind = p_kind
	target = p_target
	visible = true
	refresh()


func close() -> void:
	if visible:
		visible = false
		kind = ""
		target = -1
		closed.emit()


func _process(dt: float) -> void:
	if not visible:
		return
	_timer += dt
	if _timer >= 0.5:
		refresh()


func refresh() -> void:
	_timer = 0.0
	UiKit.clear(_box)
	match kind:
		"building":
			if not sim.buildings.has(target):
				close()
				return
			_fill_building(sim.buildings[target])
		"job":
			if not sim.jobs.has(target):
				close()
				return
			_fill_job(sim.jobs[target])
		"inventory":
			_fill_inventory()
	# Shrink to fit the new content.
	size = Vector2(W, 0)
	reset_size()


func _header(title: String, icon_path := "") -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	if icon_path != "":
		row.add_child(UiKit.icon(icon_path, 56))
	var t := UiKit.label(title, 28)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(t)
	var x := UiKit.button("✕", Vector2(60, 56), 26)
	x.pressed.connect(close)
	row.add_child(x)
	_box.add_child(row)


func _res_row(r: String, per_min: float, prefix: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.add_child(UiKit.res_icon(r, 34))
	row.add_child(UiKit.label("%s %s %s/min" % [prefix, _num(per_min), sim.resource_name(r).to_lower()]))
	return row


func _num(v: float) -> String:
	return ("%d" % roundi(v)) if absf(v - roundf(v)) < 0.05 else ("%.1f" % v)


func _fill_building(b: Dictionary) -> void:
	var def := sim.building_def(b.type)
	var art := "res://art/buildings/%s_%s.png" % [b.type, def.art.keys()[0]]
	if b.type == "toilet":
		art = "res://art/buildings/toilet_vacant.png"
	_header(sim.building_name(b), art)
	var status: String = b.status
	if not b.built:
		status = "Waiting to be built"
	elif status == "":
		status = "Ready" if b.on else "Switched off"
	if b.type == "toilet" or def.has("use"):
		status = "In use" if b.occupant != -1 else ("Free" if b.on else "Switched off")
	var st := UiKit.label(status, 24, UiKit.GOOD if status in ["Running", "Ready", "Free", "In use"] or status.begins_with("Growing") else Color(1, 0.8, 0.4))
	_box.add_child(st)
	var info := UiKit.label(String(def.get("info", "")), 20, Color(0.85, 0.82, 0.75))
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.custom_minimum_size = Vector2(W - 30, 0)
	_box.add_child(info)
	var speed := sim.level_mult(b)
	if def.get("operator", false):
		var jid := -1
		for id in sim.jobs:
			if sim.jobs[id].kind == "operate" and sim.jobs[id].get("building", -1) == b.id:
				jid = id
		var who := "No one working it"
		if jid != -1 and not sim.jobs[jid].workers.is_empty():
			var d := sim.delver_by_id(sim.jobs[jid].workers[0])
			var sk: String = def.get("skill", "machinery")
			speed *= Skills.work_speed(d.skills[sk].level)
			who = "Worked by %s (%s %d, %d%% speed)" % [d.name, sim.arch.skill_names[sk], d.skills[sk].level, roundi(speed * 100)]
		_box.add_child(UiKit.label(who, 20))
	if b.built and (def.get("operator", false) or def.has("crop")):
		# Assign one Delver to this machine (Conor 2026-12-20); tap to cycle through the crew.
		var who_id: int = b.get("assigned", -1)
		var who_d := sim.delver_by_id(who_id)
		var ab := UiKit.button("Assigned to: " + (who_d.name if not who_d.is_empty() else "anyone") + "  ▸", Vector2(W - 30, 56), 21)
		ab.pressed.connect(func():
			var ids: Array = [-1]
			for d in sim.delvers:
				ids.append(d.id)
			sim.assign_building(b.id, ids[(ids.find(who_id) + 1) % ids.size()])
			refresh())
		_box.add_child(ab)
	if def.has("consumes"):
		_box.add_child(UiKit.label("Uses" + (" (while running)" if not b.running else ""), 22, Color(1, 0.75, 0.6)))
		for r in def.consumes:
			_box.add_child(_res_row(r, float(def.consumes[r]) * speed, "−"))
	if def.get("produces", {}).has("research"):
		var a := sim.active_research
		_box.add_child(UiKit.label("Researching: " + (("%s (%d / %d)" % [sim.research.techs[a].name, int(sim.research_points.get(a, 0.0)), int(sim.research.techs[a].cost)]) if a != "" else "nothing"), 20))
	if def.has("produces"):
		_box.add_child(UiKit.label("Makes" + (" (while running)" if not b.running else ""), 22, Color(0.6, 1, 0.65)))
		for r in def.produces:
			_box.add_child(_res_row(r, float(def.produces[r]) * speed, "+"))
	if def.has("crop"):
		var crop: Dictionary = def.crop
		_box.add_child(_res_row("water", float(crop.water), "− while growing:"))
		for r in crop["yield"]:
			_box.add_child(UiKit.label("Harvest: %d %s every %d min" % [int(crop["yield"][r]), sim.resource_name(r).to_lower(), roundi(float(crop.grow_time) / 60.0)], 20))
		if b.crop == "growing":
			var bar := UiKit.bar(1.0, Color(0.45, 0.8, 0.35), Vector2(W - 40, 22))
			bar.value = b.growth
			_box.add_child(bar)
	if def.has("capacity"):
		for r in def.capacity:
			_box.add_child(UiKit.label("Stores +%d %s" % [int(def.capacity[r]), sim.resource_name(r).to_lower()], 22))
		var r0: String = def.capacity.keys()[0]
		_box.add_child(UiKit.label("Colony: %d / %d" % [int(sim.ledger.get_amount(r0)), int(sim.ledger.capacity.get(r0, 0))], 20))
	if def.has("produces") and def.produces.has("power") or def.get("consumes", {}).has("power"):
		_box.add_child(UiKit.label("Power stored: %d / %d" % [int(sim.ledger.get_amount("power")), int(sim.ledger.capacity.get("power", 0))], 20))
	if def.has("upgrade") and b.built:
		_upgrade_row(b, def)
	if b.built and b.type != "elevator":
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		if def.get("produces", {}).has("research"):
			var rb := UiKit.button("Research", Vector2(130, 64), 22)
			rb.pressed.connect(func(): research_requested.emit())
			row.add_child(rb)
		if _switchable(def):
			var sw := UiKit.button(" Turn off" if b.on else " Turn on", Vector2(170, 64), 22)
			sw.icon = load("res://art/buttons/btn_switch.png")
			sw.expand_icon = true
			sw.add_theme_constant_override("icon_max_width", 40)
			sw.pressed.connect(func():
				sim.set_building_on(b.id, not b.on)
				refresh())
			row.add_child(sw)
		var rm := UiKit.button("Remove", Vector2(120, 64), 22)
		rm.pressed.connect(func():
			remove_requested.emit(Vector2i(b.x, b.y))
			close())
		row.add_child(rm)
		_box.add_child(row)


func _upgrade_row(b: Dictionary, def: Dictionary) -> void:
	## In-place upgrade (O-017, Conor 2026-12-20): level II makes 50% more.
	if int(b.get("level", 1)) >= 2:
		_box.add_child(UiKit.label("Level II (+50%)", 20, Color(0.6, 0.85, 1.0)))
		return
	for j in sim.jobs.values():
		if j.kind == "upgrade" and j.get("building", -1) == b.id:
			var c := UiKit.button("Upgrading… tap to cancel", Vector2(W - 30, 54), 20)
			c.pressed.connect(func():
				sim.cancel_at(Vector2i(b.x, b.y))
				refresh())
			_box.add_child(c)
			return
	var why := sim.can_upgrade(b)
	var cost: Array = []
	for r in def.upgrade.cost:
		cost.append("%d %s" % [int(def.upgrade.cost[r]), sim.resource_name(r).to_lower()])
	var up := UiKit.button("Upgrade to %s\n%s" % [def.upgrade.name, ", ".join(cost)], Vector2(W - 30, 70), 18)
	up.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	up.disabled = why != ""
	up.pressed.connect(func():
		var w := sim.queue_upgrade(b.id)
		if w == "":
			refresh())
	_box.add_child(up)
	if why != "":
		_box.add_child(UiKit.label(why, 18, Color(1, 0.75, 0.5)))


func _switchable(def: Dictionary) -> bool:
	return def.has("produces") or def.has("consumes") or def.has("crop") or def.has("use")


func _fill_job(j: Dictionary) -> void:
	var what := ""
	match j.kind:
		"dig": what = "Dig: " + sim.material_name(j.cell)
		"build": what = "Build: " + (sim.building_def(j.what).name if sim.building_defs.has(j.what) else String(j.what).capitalize())
		"upgrade": what = "Upgrade: " + sim.building_def(j.what).name
		"deconstruct": what = "Remove: " + (sim.building_def(j.what).name if sim.building_defs.has(j.what) else String(j.what).capitalize())
	_header(what, "res://art/buttons/btn_%s.png" % ("dig" if j.kind == "dig" else ("cancel" if j.kind == "deconstruct" else "build")))
	var status := "Waiting for a Delver"
	if j.get("unreachable", false):
		status = "No Delver can reach this"
	elif j.get("blocked", false):
		status = "Waiting (something is in the way)"
	elif not j.workers.is_empty():
		var names: Array = []
		for wid in j.workers:
			names.append(sim.delver_by_id(wid).name)
		status = "Being worked by " + ", ".join(names)
	elif not j.claimed.is_empty():
		status = "A Delver is on the way"
	_box.add_child(UiKit.label(status, 22))
	if j.time != INF and j.time > 0.0:
		var bar := UiKit.bar(1.0, Color(0.95, 0.8, 0.3), Vector2(W - 40, 20))
		bar.value = clampf(j.progress / j.time, 0.0, 1.0)
		_box.add_child(bar)
	_box.add_child(UiKit.label("Priority (5 = do first)", 22, Color(0.85, 0.82, 0.75)))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var minus := UiKit.button("−", Vector2(80, 70), 34)
	var val := UiKit.label(str(j.priority), 36, Color(1, 0.9, 0.4))
	val.custom_minimum_size = Vector2(60, 0)
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var plus := UiKit.button("+", Vector2(80, 70), 34)
	minus.pressed.connect(func():
		sim.set_job_priority(target, int(j.priority) - 1)
		refresh())
	plus.pressed.connect(func():
		sim.set_job_priority(target, int(j.priority) + 1)
		refresh())
	row.add_child(minus)
	row.add_child(val)
	row.add_child(plus)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)
	var cancel := UiKit.button("Cancel job", Vector2(170, 70), 24)
	cancel.pressed.connect(func():
		sim.cancel_at(j.cell)
		close())
	row.add_child(cancel)
	_box.add_child(row)


func _fill_inventory() -> void:
	_header("Colony inventory", "res://art/buttons/btn_inventory.png")
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 4)
	for r in rules.resources:
		var amt := sim.ledger.get_amount(r)
		var cap: float = sim.ledger.capacity.get(r, INF)
		var rate := sim.ledger.net_per_min(r)
		if amt < 0.5 and absf(rate) < 0.05 and cap == INF:
			continue  # not found yet
		var name_row := HBoxContainer.new()
		name_row.add_theme_constant_override("separation", 6)
		name_row.add_child(UiKit.res_icon(r, 32))
		name_row.add_child(UiKit.label(sim.resource_name(r), 20))
		grid.add_child(name_row)
		grid.add_child(UiKit.label(("%d / %d" % [int(amt), int(cap)]) if cap != INF else str(int(amt)), 20))
		grid.add_child(UiKit.label(UiKit.rate_text(rate), 20, UiKit.rate_color(rate)))
	_box.add_child(grid)
