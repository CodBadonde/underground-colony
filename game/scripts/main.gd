extends Node2D
## First playtest: wires the simulation to the views, camera and HUD.

const T := 256.0
const MAX_STEP := 0.1   # simulation sub-step in game seconds

var sim := SimWorld.new()
var rules: Dictionary
var speed := 1.0
var terrain: TileMapLayer
var world_view: Node2D
var camera: Camera2D
var hud: CanvasLayer


func _ready() -> void:
	rules = _json("res://data/game_rules.json")
	sim.setup(rules, _json("res://data/buildings.json"))
	sim.generate(int(rules.world.seed))

	terrain = TileMapLayer.new()
	terrain.set_script(load("res://scripts/view/terrain_view.gd"))
	add_child(terrain)
	terrain.setup(sim, rules, _json("res://data/tileset_layout.json"))

	world_view = Node2D.new()
	world_view.set_script(load("res://scripts/view/world_view.gd"))
	add_child(world_view)
	world_view.setup(sim)

	camera = Camera2D.new()
	camera.set_script(load("res://scripts/view/camera_controller.gd"))
	add_child(camera)
	var start: Dictionary = sim.delvers[0]
	camera.setup(Vector2(sim.width, sim.height) * T, (Vector2(start.cell) + Vector2(0.5, -1.0)) * T)
	camera.tapped.connect(_on_tap)

	hud = CanvasLayer.new()
	hud.set_script(load("res://scripts/ui/hud.gd"))
	add_child(hud)
	hud.setup(sim, rules)
	hud.speed_changed.connect(func(s): speed = s)
	hud.focus_requested.connect(func(p): camera.focus(p))


func _process(delta: float) -> void:
	var left := minf(delta, 0.25) * speed
	while left > 0.0:
		var step := minf(left, MAX_STEP)
		sim.tick(step)
		left -= step


func _on_tap(world_pos: Vector2) -> void:
	var c := Vector2i(floori(world_pos.x / T), floori(world_pos.y / T))
	if not sim.in_bounds(c):
		return
	var why := ""
	match hud.mode:
		"dig":
			if not sim.cancel_dig(c):
				why = sim.queue_dig(c)
		"build":
			why = sim.queue_build(hud.build_item, c)
		"cancel":
			if not sim.cancel_at(c):
				why = sim.queue_deconstruct(c)
		_:
			return
	if why != "":
		hud.toast(why)


func _json(path: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(path))
