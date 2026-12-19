extends SceneTree
## Minimal headless test runner (no add-ons needed).
## Run: godot --headless --path game --script res://tests/run_tests.gd
## Exit code 0 = all passed.

var failures := 0
var passed := 0


func _init() -> void:
	for m in get_method_list():
		var n: String = m.name
		if n.begins_with("test_"):
			call(n)
	print("Tests: %d passed, %d failed" % [passed, failures])
	quit(1 if failures > 0 else 0)


func check(cond: bool, label: String) -> void:
	if cond:
		passed += 1
	else:
		failures += 1
		printerr("FAIL: " + label)


func load_json(path: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(path))


func make_world() -> SimWorld:
	## A small hand-made world: solid everywhere, an open corridor on row 5 (floor on row 6).
	var w := SimWorld.new()
	var rules := load_json("res://data/game_rules.json")
	rules.world.width = 20
	rules.world.height = 12
	w.setup(rules, load_json("res://data/buildings.json"))
	w.materials.fill(1)
	for x in range(2, 18):
		w.materials[w.idx(Vector2i(x, 5))] = 0
		w.materials[w.idx(Vector2i(x, 4))] = 0
	w._nav_dirty = true
	return w


func test_ledger_basic_payment() -> void:
	var l := Ledger.new()
	l.setup(["dirt", "stone", "copper"], {"dirt": 4, "stone": 10}, {}, ["dirt", "stone"])
	check(l.can_afford({"basic": 12}), "can afford 12 basic from 4 dirt + 10 stone")
	var paid := l.pay({"basic": 12})
	check(is_equal_approx(l.get_amount("dirt"), 0.0) and is_equal_approx(l.get_amount("stone"), 2.0), "dirt used before stone")
	check(is_equal_approx(paid.dirt, 4.0) and is_equal_approx(paid.stone, 8.0), "pay returns what was taken")
	check(not l.can_afford({"copper": 1}), "cannot afford missing copper")


func test_ledger_capacity_clamp() -> void:
	var l := Ledger.new()
	l.setup(["oxygen"], {"oxygen": 990}, {"oxygen": 1000}, [])
	l.add("oxygen", 50)
	check(is_equal_approx(l.get_amount("oxygen"), 1000.0), "oxygen clamps at capacity")
	check(is_equal_approx(l.consume("oxygen", 2000), 1000.0) and l.get_amount("oxygen") == 0.0, "never below zero")


func test_walk_and_gap_jump() -> void:
	var w := make_world()
	w.materials[w.idx(Vector2i(8, 6))] = 0  # one-tile gap in the floor
	w._nav_dirty = true
	var s := w.bfs(Vector2i(3, 5))
	check(s.dist.has(Vector2i(12, 5)), "can cross a one-tile gap")
	check(not s.dist.has(Vector2i(8, 5)), "does not stand over the gap")
	w.materials[w.idx(Vector2i(9, 6))] = 0  # gap now two tiles wide but only one deep
	w._nav_dirty = true
	s = w.bfs(Vector2i(3, 5))
	check(s.dist.has(Vector2i(12, 5)), "hop down into a one-deep dip and jump back out")
	for x in [8, 9]:
		w.materials[w.idx(Vector2i(x, 7))] = 0  # now two deep
	w._nav_dirty = true
	s = w.bfs(Vector2i(3, 5))
	check(not s.dist.has(Vector2i(12, 5)), "cannot cross a two-wide, two-deep gap")


func test_ladder_climb() -> void:
	var w := make_world()
	for y in [1, 2, 3]:
		w.materials[w.idx(Vector2i(10, y))] = 0
	var s := w.bfs(Vector2i(3, 5))
	check(not s.dist.has(Vector2i(10, 2)), "no climbing without a ladder")
	for y in [3, 4, 5]:
		w.ladders[w.idx(Vector2i(10, y))] = 1
	w._nav_dirty = true
	s = w.bfs(Vector2i(3, 5))
	check(s.dist.has(Vector2i(10, 2)), "ladder reaches the top (head in the cell above)")
	check(not s.dist.has(Vector2i(10, 1)), "no standing where the head would be in rock")


func test_dig_safety_and_reach() -> void:
	var w := make_world()
	check(w.queue_dig(Vector2i(10, 6)) == "", "dig queued")
	var j: Dictionary = w.jobs.values()[0]
	check(not w._can_work_from(Vector2i(10, 5), j), "never dig the tile you stand on")
	check(w._can_work_from(Vector2i(8, 5), j), "can dig from two tiles away")
	check(not w._can_work_from(Vector2i(7, 5), j), "cannot dig from three tiles away")
	check(w.queue_dig(Vector2i(0, 6)) != "", "world edge cannot be dug")


func test_dig_job_completes_and_pays() -> void:
	var w := make_world()
	w.add_delver("T", "miner", Vector2i(5, 5))
	var dirt_before := w.ledger.get_amount("dirt")
	w.queue_dig(Vector2i(7, 3))
	for i in 200:
		w.tick(0.1)
	check(not w.is_solid(Vector2i(7, 3)), "tile was dug")
	check(w.ledger.get_amount("dirt") > dirt_before, "dig yields go to the ledger")


func test_building_needs_floor() -> void:
	var w := make_world()
	check(w.can_place_building("bed", Vector2i(5, 5)) == "", "bed fits on floor")
	w.materials[w.idx(Vector2i(6, 6))] = 0
	check(w.can_place_building("bed", Vector2i(5, 5)) != "", "bed needs floor under every column")
	check(w.can_place_building("toilet", Vector2i(5, 5)) != "", "toilet (3 high) does not fit a 2-high corridor")


func test_build_reserves_and_cancel_refunds() -> void:
	var w := make_world()
	var before := w.ledger.get_amount("dirt") + w.ledger.get_amount("stone")
	check(w.queue_build("bed", Vector2i(10, 5)) == "", "bed queued")
	var after := w.ledger.get_amount("dirt") + w.ledger.get_amount("stone")
	check(is_equal_approx(before - after, 20.0), "cost reserved when queued")
	check(w.cancel_at(Vector2i(11, 5)), "cancel by tapping any footprint tile")
	check(is_equal_approx(w.ledger.get_amount("dirt") + w.ledger.get_amount("stone"), before), "cancel refunds")
	check(w.buildings.is_empty(), "ghost building removed")


func test_oxygen_generator() -> void:
	var w := make_world()
	w.ledger.amounts.algae = 10.0
	var id := w.add_building("oxygen_generator", Vector2i(10, 5), true)
	check(id > 0, "generator added")
	var o2 := w.ledger.get_amount("oxygen")
	for i in 10:
		w.tick(1.0)
	check(w.ledger.get_amount("oxygen") > o2, "oxygen rises with algae and no Delvers")
	check(w.ledger.get_amount("algae") < 10.0, "algae consumed")


func test_headroom_and_jump_up() -> void:
	var w := make_world()
	w.materials[w.idx(Vector2i(10, 4))] = 1  # roof drops to one tile high at x=10
	w._nav_dirty = true
	var s := w.bfs(Vector2i(3, 5))
	check(not s.dist.has(Vector2i(10, 5)), "cannot walk through a one-tile-high gap")
	check(not s.dist.has(Vector2i(12, 5)), "so the far side is cut off")
	w.materials[w.idx(Vector2i(10, 4))] = 0
	for y in [3, 2]:
		w.materials[w.idx(Vector2i(11, y))] = 0
		w.materials[w.idx(Vector2i(12, y))] = 0
	w.materials[w.idx(Vector2i(11, 5))] = 1  # one-tile step up at x=11
	w.materials[w.idx(Vector2i(11, 4))] = 0
	w.materials[w.idx(Vector2i(10, 3))] = 0  # room above the head for the jump
	w._nav_dirty = true
	s = w.bfs(Vector2i(3, 5))
	check(s.dist.has(Vector2i(11, 4)), "can jump up one tile")


func test_rest_after_toilet() -> void:
	var w := make_world()
	w.add_delver("T", "miner", Vector2i(5, 5))
	var d: Dictionary = w.delvers[0]
	d.state = "on_toilet"
	d.hidden = true
	d.busy_time = 30.0
	w.shift_time = float(w.rules.shift.length) - float(w.rules.shift.rest) - 1.0
	for i in 40:
		w.tick(0.1)
	check(w.resting and d.state == "on_toilet", "rest starts while on the toilet")
	for i in 300:
		w.tick(0.1)
	check(d.state == "sleeping" or d.state == "to_bed", "goes to rest after the toilet")


func test_build_over_ground() -> void:
	var w := make_world()
	check(w.queue_build("ladder", Vector2i(10, 3)) == "", "ladder can be placed in rock")
	check(w._dig_job_on(Vector2i(10, 3)) != -1, "rock in the way is queued for digging")
	check(w.queue_build("ladder", Vector2i(10, 3)) != "", "space is now taken")
	w.add_delver("T", "miner", Vector2i(8, 5))
	for i in 200:
		w.tick(0.1)
	check(not w.is_solid(Vector2i(10, 3)) and w.has_ladder(Vector2i(10, 3)), "dug out, then ladder built")
	check(w.can_place_building("bed", Vector2i(5, 2)) == "", "bed can be placed in rock with ground below")


func test_reachability_uses_plan() -> void:
	var w := make_world()
	w.add_delver("T", "miner", Vector2i(4, 5))
	for y in [5, 4, 3, 2]:
		w.queue_build("ladder", Vector2i(14, y))
	w.queue_dig(Vector2i(14, 0 + 1))
	w.update_reachability()
	var dig: Dictionary = w.jobs[w._dig_job_on(Vector2i(14, 1))]
	check(not dig.unreachable, "dig at the top of planned ladders is not flagged")
	w.queue_dig(Vector2i(4, 0 + 1))
	w.update_reachability()
	check(w.jobs[w._dig_job_on(Vector2i(4, 1))].unreachable, "dig out of reach with no plan is flagged")


func test_face_the_wall() -> void:
	var w := make_world()
	w.add_delver("T", "miner", Vector2i(8, 5))
	var d: Dictionary = w.delvers[0]
	w.queue_dig(Vector2i(10, 3))
	for i in 20:
		w.tick(0.1)
	check(d.state == "working" and d.facing == "east", "faces east when digging a wall to the east")
