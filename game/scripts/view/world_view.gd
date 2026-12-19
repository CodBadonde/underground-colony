extends Node2D
## Draws ladders, queued jobs, buildings and Delvers on top of the terrain.
## Everything that stands on a floor is shifted down by SINK so it sits on the visible
## surface of the tile below (the tile art's exposed edge is inset ~20%).

const T := 256.0
const SINK := 51.0
const DelverView := preload("res://scripts/view/delver_view.gd")

var sim: SimWorld
var ladder_tex: Texture2D = preload("res://art/buildings/ladder.png")
var dig_icon: Texture2D = preload("res://art/buttons/btn_dig.png")
var _building_nodes: Dictionary = {}   # id -> Sprite2D
var _delver_nodes: Dictionary = {}     # id -> DelverView
var _ghosts := Node2D.new()            # ghost previews for ladders/floors being built
var _ladder_layer := Node2D.new()


func setup(p_sim: SimWorld) -> void:
	sim = p_sim
	_ladder_layer.draw.connect(_draw_ladders)
	add_child(_ladder_layer)
	add_child(_ghosts)
	for id in sim.buildings:
		_on_building_added(id)
	for d in sim.delvers:
		var v := DelverView.new()
		v.setup(d, sim)
		_delver_nodes[d.id] = v
		add_child(v)
	sim.building_added.connect(_on_building_added)
	sim.building_changed.connect(_on_building_changed)
	sim.building_removed.connect(_on_building_removed)
	sim.cell_changed.connect(func(_c): _ladder_layer.queue_redraw())
	sim.job_added.connect(func(_id): queue_redraw())
	sim.job_removed.connect(func(_id): queue_redraw())


func _process(_dt: float) -> void:
	queue_redraw()  # job markers pulse; cheap (a handful of rects)


func _draw_ladders() -> void:
	for y in sim.height:
		for x in sim.width:
			if sim.ladders[y * sim.width + x] == 1:
				var w := ladder_tex.get_width()
				_ladder_layer.draw_texture_rect(ladder_tex, Rect2(x * T + (T - w) / 2.0, y * T + SINK, w, T), false)


func _draw() -> void:
	var pulse := 0.55 + 0.2 * sin(Time.get_ticks_msec() / 250.0)
	for j in sim.jobs.values():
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
			draw_texture_rect(preload("res://art/buildings/floor_built.png"), Rect2(j.cell.x * T, j.cell.y * T, T, T), false, Color(1, 1, 1, 0.45))
		elif j.kind == "deconstruct":
			draw_rect(Rect2(j.cell.x * T, j.cell.y * T, T, T), Color(1, 0.3, 0.2, 0.3 * pulse))
		if bad:
			draw_rect(Rect2(j.cell.x * T, j.cell.y * T, T, T), Color(1, 0.2, 0.2, 0.9), false, 10.0)


func _on_building_added(id: int) -> void:
	var b: Dictionary = sim.buildings[id]
	var s := Sprite2D.new()
	s.centered = false
	_building_nodes[id] = s
	add_child(s)
	move_child(s, 0)
	_on_building_changed(id)


func _on_building_changed(id: int) -> void:
	var b: Dictionary = sim.buildings[id]
	var s: Sprite2D = _building_nodes[id]
	var def := sim.building_def(b.type)
	var state: String = def.art.keys()[0]
	if b.type == "toilet":
		state = "occupied" if b.occupant != -1 else "vacant"
	s.texture = load("res://art/buildings/%s_%s.png" % [b.type, state])
	var tw := float(s.texture.get_width())
	var th := float(s.texture.get_height())
	var bottom: float = (b.y + 1) * T + SINK
	var x: float = (b.x + b.w / 2.0) * T - tw / 2.0
	if def.get("align", "") == "right":
		x = (b.x + b.w) * T - tw
	s.position = Vector2(x, bottom - th)
	s.modulate = Color(1, 1, 1, 1) if b.built else Color(0.7, 0.85, 1.0, 0.45)


func _on_building_removed(id: int) -> void:
	if _building_nodes.has(id):
		_building_nodes[id].queue_free()
		_building_nodes.erase(id)


func building_sprite(id: int) -> Sprite2D:
	return _building_nodes.get(id)
