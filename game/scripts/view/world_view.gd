extends Node2D
## Draws springs, ladders, queued jobs, buildings (with animation, crops and OFF markers) and
## Delvers on top of the terrain. Everything that stands on a floor is shifted down by SINK so
## it sits on the visible surface of the tile below (the tile art's exposed edge is inset ~20%).

const T := 256.0
const SINK := 51.0
const FPS := 6.0
const DelverView := preload("res://scripts/view/delver_view.gd")

var sim: SimWorld
var ladder_tex: Texture2D = preload("res://art/buildings/ladder.png")
var dig_icon: Texture2D = preload("res://art/buttons/btn_dig.png")
var spring_tex: Texture2D = preload("res://art/buildings/water_spring.png")
var off_tex: Texture2D = preload("res://art/alerts/warn_off.png")
var floor_tex: Texture2D = preload("res://art/buildings/floor_built.png")
var _crop_tex := {}
var _building_nodes: Dictionary = {}   # id -> Sprite2D (with crop / OFF children)
var _frames: Dictionary = {}           # id -> Array of Texture2D while animating
var _delver_nodes: Dictionary = {}     # id -> DelverView
var _ladder_layer := Node2D.new()
var _font: Font = ThemeDB.fallback_font
var selected_building := -1
var ghost: Dictionary = {}             # build preview: {item, cell, ok}


func setup(p_sim: SimWorld) -> void:
	sim = p_sim
	for s in ["planted", "growing", "ready"]:
		_crop_tex[s] = load("res://art/buildings/mushroom_%s.png" % s)
	_ladder_layer.draw.connect(_draw_ladders)
	add_child(_ladder_layer)
	for id in sim.buildings:
		_on_building_added(id)
	for i in sim.delvers.size():
		_on_delver_added(i)
	sim.building_added.connect(_on_building_added)
	sim.building_changed.connect(_on_building_changed)
	sim.building_removed.connect(_on_building_removed)
	sim.delver_added.connect(_on_delver_added)
	sim.cell_changed.connect(func(_c): _ladder_layer.queue_redraw())


func _on_delver_added(i: int) -> void:
	var d: Dictionary = sim.delvers[i]
	var v := DelverView.new()
	v.setup(d, sim)
	_delver_nodes[d.id] = v
	add_child(v)


func delver_view(id: int) -> Node2D:
	return _delver_nodes.get(id)


var _crate_timer := 0.0
var _crates_full := false


func _stores_half_full() -> bool:
	for r in ["dirt", "stone"]:
		if sim.ledger.get_amount(r) > sim.ledger.capacity.get(r, INF) * 0.5:
			return true
	return false


func _process(dt: float) -> void:
	_crate_timer += dt
	if _crate_timer > 2.0:
		_crate_timer = 0.0
		var full := _stores_half_full()
		if full != _crates_full:
			_crates_full = full
			for id in sim.buildings:
				if sim.buildings[id].type == "storage_crate":
					_on_building_changed(id)
	queue_redraw()  # job markers pulse; cheap (a handful of rects)
	var f := int(Time.get_ticks_msec() / 1000.0 * FPS)
	for id in _frames:
		var fr: Array = _frames[id]
		_building_nodes[id].texture = fr[f % fr.size()]


func _draw_ladders() -> void:
	for y in sim.height:
		for x in sim.width:
			if sim.ladders[y * sim.width + x] == 1:
				var w := ladder_tex.get_width()
				_ladder_layer.draw_texture_rect(ladder_tex, Rect2(x * T + (T - w) / 2.0, y * T + SINK, w, T), false)


func _draw() -> void:
	for c in sim.pools:
		# Standing water: a shallow pool on the cave floor (pumpable like a spring).
		var top: float = (c.y + 0.55) * T + SINK
		var r := Rect2(c.x * T, top, T, (c.y + 1) * T + SINK - top)
		draw_rect(r, Color(0.2, 0.45, 0.75, 0.55))
		var wave: float = 6.0 * sin(Time.get_ticks_msec() / 600.0 + c.x)
		draw_line(Vector2(c.x * T, top + wave * 0.3), Vector2((c.x + 1) * T, top - wave * 0.3), Color(0.7, 0.88, 1.0, 0.8), 6.0)
	for c in sim.springs:
		var sw := float(spring_tex.get_width())
		var sh := float(spring_tex.get_height())
		draw_texture(spring_tex, Vector2((c.x + 0.5) * T - sw / 2.0, (c.y + 1) * T + SINK - sh))
	var pulse := 0.55 + 0.2 * sin(Time.get_ticks_msec() / 250.0)
	for j in sim.jobs.values():
		if j.kind in SimWorld.AUTO_JOBS:
			continue
		var bad: bool = j.get("unreachable", false)
		var col := Color(1, 0.3, 0.25, 0.35) if bad else Color(1, 0.85, 0.3, 0.25 * pulse + 0.1)
		if j.kind == "dig":
			var r := Rect2(j.cell.x * T, j.cell.y * T, T, T)
			draw_rect(r, col)
			draw_rect(r.grow(-6), Color(1, 0.85, 0.3, pulse), false, 8.0)
			draw_texture_rect(dig_icon, Rect2(r.position + Vector2(T, T) * 0.3, Vector2(T, T) * 0.4), false, Color(1, 1, 1, pulse))
		elif j.kind == "build" and j.what == "ladder":
			var w := ladder_tex.get_width()
			draw_texture_rect(ladder_tex, Rect2(j.cell.x * T + (T - w) / 2.0, j.cell.y * T + SINK, w, T), false, Color(1, 1, 1, 0.45))
		elif j.kind == "build" and j.what == "floor":
			draw_texture_rect(floor_tex, Rect2(j.cell.x * T, j.cell.y * T, T, T), false, Color(1, 1, 1, 0.45))
		elif j.kind == "upgrade":
			var b: Dictionary = sim.buildings.get(j.building, {})
			if not b.is_empty():
				draw_rect(Rect2(b.x * T, (b.y - b.h + 1) * T + SINK, b.w * T, b.h * T), Color(0.4, 0.8, 1.0, 0.25 * pulse + 0.1))
		elif j.kind == "deconstruct":
			draw_rect(Rect2(j.cell.x * T, j.cell.y * T, T, T), Color(1, 0.3, 0.2, 0.3 * pulse))
		if bad:
			draw_rect(Rect2(j.cell.x * T, j.cell.y * T, T, T), Color(1, 0.2, 0.2, 0.9), false, 10.0)
		if int(j.priority) != 3:
			# Priority badge (G-051): a number in a circle on the job's tile.
			var p := Vector2(j.cell.x * T + T - 44, j.cell.y * T + 44)
			draw_circle(p, 34, Color(0.1, 0.1, 0.1, 0.85))
			draw_string(_font, p + Vector2(-13, 15), str(j.priority), HORIZONTAL_ALIGNMENT_LEFT, -1, 44, Color(1, 0.9, 0.4))
	for b in sim.buildings.values():
		if b.built and b.crop == "growing":
			# Growth bar over the grow bed (Conor 2026-12-20).
			var r := Rect2(b.x * T + 30, (b.y - 1) * T + SINK + 40, b.w * T - 60, 26)
			draw_rect(r, Color(0.1, 0.1, 0.1, 0.8))
			draw_rect(Rect2(r.position + Vector2(3, 3), Vector2((r.size.x - 6) * b.growth, r.size.y - 6)), Color(0.45, 0.85, 0.35))
	_draw_ghost()
	if selected_building != -1 and sim.buildings.has(selected_building):
		var b: Dictionary = sim.buildings[selected_building]
		draw_rect(Rect2(b.x * T, (b.y - b.h + 1) * T + SINK, b.w * T, b.h * T), Color(1, 0.9, 0.4, 0.9), false, 8.0)


func _draw_ghost() -> void:
	## Silhouette of what is about to be built: green if it fits, red if not.
	if ghost.is_empty():
		return
	var c: Vector2i = ghost.cell
	var col := Color(0.4, 1.0, 0.45, 0.6) if ghost.ok else Color(1.0, 0.35, 0.3, 0.6)
	var item: String = ghost.item
	if item == "ladder":
		var w := ladder_tex.get_width()
		draw_texture_rect(ladder_tex, Rect2(c.x * T + (T - w) / 2.0, c.y * T + SINK, w, T), false, col)
	elif item == "floor":
		draw_texture_rect(floor_tex, Rect2(c.x * T, c.y * T, T, T), false, col)
	else:
		var def := sim.building_def(item)
		var tex: Texture2D = load("res://art/buildings/%s_%s.png" % [item, "vacant" if item == "toilet" else def.art.keys()[0]])
		var fp: Array = def.footprint
		var foot := Rect2(c.x * T, (c.y - int(fp[1]) + 1) * T + SINK, int(fp[0]) * T, int(fp[1]) * T)
		draw_rect(foot, Color(col, 0.18))
		draw_rect(foot, col, false, 6.0)
		var tw := float(tex.get_width())
		var th := float(tex.get_height())
		draw_texture(tex, Vector2((c.x + int(fp[0]) / 2.0) * T - tw / 2.0, (c.y + 1) * T + SINK - th), col)


func _on_building_added(id: int) -> void:
	var s := Sprite2D.new()
	s.centered = false
	_building_nodes[id] = s
	add_child(s)
	move_child(s, 1)
	var crop := Node2D.new()
	crop.name = "Crop"
	s.add_child(crop)
	var off := Sprite2D.new()
	off.name = "Off"
	off.texture = off_tex
	off.scale = Vector2(0.6, 0.6)
	s.add_child(off)
	_on_building_changed(id)


func _art_state(b: Dictionary, def: Dictionary) -> String:
	if b.type == "toilet":
		return "occupied" if b.occupant != -1 else "vacant"
	if b.type == "storage_crate":
		return "full" if _stores_half_full() else "empty"
	return def.art.keys()[0]


func _on_building_changed(id: int) -> void:
	if not sim.buildings.has(id):
		return
	var b: Dictionary = sim.buildings[id]
	var s: Sprite2D = _building_nodes[id]
	var def := sim.building_def(b.type)
	s.texture = load("res://art/buildings/%s_%s.png" % [b.type, _art_state(b, def)])
	_frames.erase(id)
	if b.built and b.running and def.art.has("running"):
		var fr: Array = []
		for i in range(1, def.art.running.size() + 1):
			fr.append(load("res://art/buildings/%s_running_%d.png" % [b.type, i]))
		_frames[id] = fr
	var tw := float(s.texture.get_width())
	var th := float(s.texture.get_height())
	var bottom: float = (b.y + 1) * T + SINK
	var x: float = (b.x + b.w / 2.0) * T - tw / 2.0
	s.position = Vector2(x, bottom - th)
	if not b.built:
		s.modulate = Color(0.7, 0.85, 1.0, 0.45)
	elif b.on:
		s.modulate = Color.WHITE
	else:
		s.modulate = Color(0.6, 0.6, 0.6)
	_update_sound(s, b, def, tw, th)
	var off: Sprite2D = s.get_node("Off")
	off.visible = b.built and not b.on
	off.position = Vector2(tw / 2.0, th * 0.35)
	_update_crop(s, b, tw, th)


func _update_sound(s: Sprite2D, b: Dictionary, def: Dictionary, tw: float, th: float) -> void:
	## Placeholder machine sounds while running (Conor 2026-12-20), looped.
	if not def.has("sound"):
		return
	var p: AudioStreamPlayer2D = s.get_node_or_null("Sound")
	if p == null:
		p = AudioStreamPlayer2D.new()
		p.name = "Sound"
		p.stream = load("res://audio/sfx/%s.wav" % def.sound)
		p.max_distance = 2600.0
		p.volume_db = -14.0
		var id: int = b.id
		p.finished.connect(func():
			if sim.buildings.has(id) and sim.buildings[id].running:
				p.play())
		s.add_child(p)
	p.position = Vector2(tw / 2.0, th / 2.0)
	var want: bool = b.built and b.running
	if want and not p.playing:
		p.play()
	elif not want and p.playing:
		p.stop()


func _update_crop(s: Sprite2D, b: Dictionary, tw: float, th: float) -> void:
	var crop: Node2D = s.get_node("Crop")
	for c in crop.get_children():
		c.queue_free()
	var stage := sim.crop_stage(b) if b.built else ""
	if stage == "":
		return
	# Small when planted, medium mid-way, full size when ready (Conor 2026-12-20).
	var scale: float = {"planted": 0.4, "growing": 0.7, "ready": 1.0}[stage]
	var n := 3
	for i in n:
		var m := Sprite2D.new()
		m.texture = _crop_tex[stage]
		m.centered = false
		m.scale = Vector2(scale, scale)
		var mw := float(m.texture.get_width()) * scale
		var mh := float(m.texture.get_height()) * scale
		m.position = Vector2(tw * (i + 0.5) / n - mw / 2.0, th * 0.25 - mh)
		crop.add_child(m)


func _on_building_removed(id: int) -> void:
	_frames.erase(id)
	if _building_nodes.has(id):
		_building_nodes[id].queue_free()
		_building_nodes.erase(id)
	if selected_building == id:
		selected_building = -1


func building_sprite(id: int) -> Sprite2D:
	return _building_nodes.get(id)
