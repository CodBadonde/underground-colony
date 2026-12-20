extends Node2D
## Wires the simulation to the views, camera and HUD, and saves the colony (G-054).

const T := 256.0
const MAX_STEP := 0.1   # simulation sub-step in game seconds
const SAVE_PATH := "user://colony.save"

var sim := SimWorld.new()
var rules: Dictionary
var speed := 1.0
var terrain: TileMapLayer
var world_view: Node2D
var camera: Camera2D
var hud: CanvasLayer
var _starting_new := false


func _ready() -> void:
	rules = _json("res://data/game_rules.json")
	sim.setup(rules, _json("res://data/buildings.json"))
	sim.generate(int(rules.world.seed))
	var loaded := load_game()

	# Conor's dug-out background, tiled behind the terrain (shows wherever ground is dug away).
	var bg := Sprite2D.new()
	bg.texture = load("res://art/backgrounds/dug_out.png")
	bg.centered = false
	bg.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	bg.region_enabled = true
	bg.region_rect = Rect2(Vector2.ZERO, Vector2(sim.width, sim.height) * T)
	bg.modulate = Color(0.85, 0.85, 0.85)
	add_child(bg)

	# Each biome tints the dug-out background a little (G-069).
	var tint := Node2D.new()
	tint.draw.connect(func():
		var cols := [Color(0.3, 0.6, 0.25, 0.14), Color(0.1, 0.1, 0.12, 0.25), Color(0.6, 0.25, 0.15, 0.16), Color(0.3, 0.25, 0.7, 0.2)]
		for y in sim.height:
			for x in sim.width:
				tint.draw_rect(Rect2(x * T, y * T, T, T), cols[sim.biome_at(Vector2i(x, y))]))
	add_child(tint)

	terrain = TileMapLayer.new()
	terrain.set_script(load("res://scripts/view/terrain_view.gd"))
	add_child(terrain)
	terrain.setup(sim, rules, _json("res://data/tileset_layout.json"))

	world_view = Node2D.new()
	world_view.set_script(load("res://scripts/view/world_view.gd"))
	add_child(world_view)
	world_view.setup(sim)

	var fog := Sprite2D.new()
	fog.set_script(load("res://scripts/view/fog_view.gd"))
	add_child(fog)
	fog.setup(sim)

	camera = Camera2D.new()
	camera.set_script(load("res://scripts/view/camera_controller.gd"))
	add_child(camera)
	var start: Vector2i = sim.delvers[0].cell if not sim.delvers.is_empty() else sim.elevator_door()
	camera.setup(Vector2(sim.width, sim.height) * T, (Vector2(start) + Vector2(2.5, -1.0)) * T)
	camera.tapped.connect(_on_tap)

	hud = CanvasLayer.new()
	hud.set_script(load("res://scripts/ui/hud.gd"))
	add_child(hud)
	hud.setup(sim, rules)
	hud.speed_changed.connect(func(s): speed = s)
	hud.focus_requested.connect(func(p): camera.focus(p))
	hud.selection_changed.connect(func(id): world_view.selected_building = id)
	hud.ghost_changed.connect(func(g): world_view.ghost = g)
	hud.save_requested.connect(_save_from_menu)
	hud.new_game_requested.connect(new_game)
	if loaded:
		hud.toast("Welcome back. Shift %d" % sim.shift_number)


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
			hud.preview_build(c)  # silhouette first; the tick button places it
			return
		"cancel":
			if not sim.cancel_at(c):
				why = sim.queue_deconstruct(c)
		_:
			hud.world_tap(world_pos)
			return
	if why != "":
		hud.toast(why)


# ---------------------------------------------------------------- saving (G-054)

func _notification(what: int) -> void:
	# Leaving the app saves (one slot for now; three later).
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST \
			or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if is_node_ready() and not _starting_new:
			save_game()


func save_game() -> bool:
	## Written to a temporary file first, then swapped in, keeping the last good save as .bak.
	var tmp := SAVE_PATH + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(var_to_str(sim.to_save()))
	f.close()
	var dir := DirAccess.open("user://")
	var fname := SAVE_PATH.get_file()
	if dir.file_exists(fname):
		if dir.file_exists(fname + ".bak"):
			dir.remove(fname + ".bak")
		dir.rename(fname, fname + ".bak")
	return dir.rename(fname + ".tmp", fname) == OK


func load_game() -> bool:
	for path in [SAVE_PATH, SAVE_PATH + ".bak"]:
		if not FileAccess.file_exists(path):
			continue
		var data = str_to_var(FileAccess.get_file_as_string(path))
		if data is Dictionary and sim.from_save(data):
			return true
	return false


func _save_from_menu() -> void:
	var ok := save_game()
	if hud.screens:
		hud.screens.save_note = ("Saved at %s" % Time.get_time_string_from_system().left(5)) if ok else "Could not save"


func new_game() -> void:
	_starting_new = true
	var dir := DirAccess.open("user://")
	for n in ["colony.save", "colony.save.bak", "colony.save.tmp"]:
		if dir.file_exists(n):
			dir.remove(n)
	get_tree().reload_current_scene()


func _json(path: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(path))
