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
	check(w._can_work_from(Vector2i(9, 5), j), "can dig the floor tile diagonally next to you")
	check(not w._can_work_from(Vector2i(8, 5), j), "cannot dig two tiles away (3 x 4 reach, G-056)")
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
	d.state = "using"
	d.use = "toilet"
	d.hidden = true
	d.busy_time = 30.0
	w.shift_time = float(w.rules.shift.length) - float(w.rules.shift.rest) - 1.0
	for i in 40:
		w.tick(0.1)
	check(w.resting and d.state == "using", "rest starts while on the toilet")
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


func test_reach_whole_body() -> void:
	var w := make_world()
	w.queue_dig(Vector2i(11, 3))  # one above the head, one to the right
	var j: Dictionary = w.jobs.values()[0]
	check(w._can_work_from(Vector2i(10, 5), j), "reach one tile above the head (G-057)")
	check(not w._can_work_from(Vector2i(10, 6 - 0), j), "not two above the head")


func test_stairs_jump_up() -> void:
	## #12: in a 2-high tunnel, jump up into a 2-high space dug one up and to the side.
	var w := make_world()
	for x in range(2, 18):
		w.materials[w.idx(Vector2i(x, 4))] = 0
	for x in range(11, 18):
		w.materials[w.idx(Vector2i(x, 5))] = 1  # step up at x = 11: tunnel floor now row 4
		w.materials[w.idx(Vector2i(x, 3))] = 0
	w._nav_dirty = true
	var s := w.bfs(Vector2i(3, 5))
	check(s.dist.has(Vector2i(11, 4)), "jumps up a step into a dug 2-high space with a roof overhead")


func test_gap_jump_over_ladder() -> void:
	## #13: a one-tile gap can be jumped even with a ladder in it.
	var w := make_world()
	w.materials[w.idx(Vector2i(8, 6))] = 0
	w.materials[w.idx(Vector2i(8, 7))] = 0
	w.materials[w.idx(Vector2i(8, 8))] = 0
	w.ladders[w.idx(Vector2i(8, 7))] = 1
	w._nav_dirty = true
	var s := w.bfs(Vector2i(3, 5))
	check(s.dist.has(Vector2i(12, 5)), "jumps a gap that has a ladder in it")


func test_xp_and_levels() -> void:
	check(is_equal_approx(Skills.xp_to_next(1), 33.8), "XP formula 25 + 8L + 0.8L^2")
	check(is_equal_approx(Skills.work_speed(50), 2.47), "speed 247% at level 50")
	var w := make_world()
	var sk := Skills.make(w.arch, "miner")
	check(sk.mining.level == 10 and sk.mining.apt == "E", "miner starts Mining 10 / Exceptional")
	var gained := Skills.add_xp(sk, "mining", Skills.xp_to_next(10) / 1.5, w.arch)
	check(gained == 1 and sk.mining.level == 11, "exceptional aptitude gives 1.5x XP")


func test_eating_rations() -> void:
	var w := make_world()
	w.add_delver_of("cook", Vector2i(5, 5))
	var d: Dictionary = w.delvers[0]
	d.needs.hunger = 10.0
	var before := w.ledger.get_amount("ration")
	for i in 20:
		w.tick(0.1)
	check(w.ledger.get_amount("ration") == before - 1.0, "a hungry Delver eats one ration")
	check(d.needs.hunger > 50.0, "hunger refilled")


func test_hand_crank_needs_operator() -> void:
	var w := make_world()
	var id := w.add_building("hand_crank_generator", Vector2i(10, 5), true)
	for i in 30:
		w.tick(0.1)
	check(w.ledger.get_amount("power") == 0.0, "no power without a Delver on the crank")
	w.add_delver_of("mechanic", Vector2i(6, 5))
	for i in 200:
		w.tick(0.1)
	check(w.ledger.get_amount("power") > 0.0, "a Delver works the crank and power rises")
	check(w.buildings[id].running, "crank shows as running")


func test_pump_needs_spring_and_tank_capacity() -> void:
	var w := make_world()
	w.ledger.amounts.copper = 50.0
	check(w.can_place_building("water_pump", Vector2i(10, 5)) != "", "pump must go over a spring")
	w.springs = [Vector2i(11, 5)]
	check(w.can_place_building("water_pump", Vector2i(10, 5)) == "", "pump fits over a spring")
	var cap: float = w.ledger.capacity.water
	w.add_building("water_tank", Vector2i(3, 5), true)
	check(w.ledger.capacity.water == cap + 1000.0, "water tank adds capacity")


func test_grow_bed_cycle() -> void:
	var w := make_world()
	w.ledger.amounts.water = 100.0
	var id := w.add_building("planter", Vector2i(10, 5), true)
	w.add_delver_of("farmer", Vector2i(7, 5))
	for i in 1500:
		w.tick(0.1)
	check(w.ledger.get_amount("raw_mushroom") >= 4.0, "planted, grown and harvested mushrooms")
	check(w.ledger.get_amount("water") < 100.0, "growing used water")


func test_switch_off_stops_machine() -> void:
	var w := make_world()
	w.ledger.amounts.algae = 10.0
	var id := w.add_building("oxygen_generator", Vector2i(10, 5), true)
	w.set_building_on(id, false)
	var o2 := w.ledger.get_amount("oxygen")
	for i in 20:
		w.tick(0.5)
	check(w.ledger.get_amount("oxygen") == o2 and w.ledger.get_amount("algae") == 10.0, "switched-off machine does nothing")


func test_recruits_every_fifth_shift() -> void:
	var w := make_world()
	w.add_delver_of("miner", Vector2i(5, 5))
	var offers := [0]  # lambdas capture locals by value, so use an array
	w.shift_ended.connect(func(s): offers[0] += s.recruits.size())
	w.shift_number = 5
	w.shift_time = float(w.rules.shift.length) - float(w.rules.shift.rest) - 0.05
	w.tick(0.1)
	check(offers[0] == 3, "3 recruits offered at the end of Shift 5")
	w.add_building("elevator", Vector2i(3, 5), true)
	w.accept_recruit(0)
	check(w.delvers.size() == 2, "chosen recruit joins")


func test_save_round_trip() -> void:
	var w := make_world()
	w.add_delver_of("miner", Vector2i(5, 5))
	w.queue_dig(Vector2i(7, 3))
	w.add_building("bed", Vector2i(10, 5), true)
	w.ledger.amounts.coal = 12.0
	var text := var_to_str(w.to_save())
	var w2 := make_world()
	check(w2.from_save(str_to_var(text)), "save loads")
	check(w2.ledger.get_amount("coal") == 12.0, "ledger restored")
	check(w2.delvers.size() == 1 and w2.delvers[0].skills.mining.level == 10, "Delver and skills restored")
	check(w2.building_at_cell(Vector2i(11, 5)) != -1 and w2.jobs.size() == 1, "buildings and jobs restored")


func test_research_unlocks_buildings() -> void:
	var w := make_world()
	w.ledger.amounts.copper = 50.0
	w.ledger.amounts.stone = 200.0
	check(w.locked_by("oxygen_tank") == "storage", "oxygen tank starts locked")
	check(w.queue_build("oxygen_tank", Vector2i(12, 5)).begins_with("Research"), "locked building can't be queued")
	check(w.tech_state("electrolysis") == "locked", "water splitting needs storage first")
	check(w.set_active_research("electrolysis") != "", "can't pick a locked research")
	var id := w.add_building("research_bench", Vector2i(10, 5), true)
	w.add_delver_of("medic", Vector2i(6, 5))
	for i in 50:
		w.tick(0.1)
	check(w.buildings[id].status == "Choose a research", "bench idles until a research is chosen")
	check(w.set_active_research("storage") == "", "pick storage tanks")
	for i in 3000:
		w.tick(0.1)
	check("storage" in w.research_done, "research completes from bench work")
	check(w.locked_by("oxygen_tank") == "" and w.tech_state("electrolysis") == "available", "tanks unlocked, next tech available")
	check(w.queue_build("oxygen_tank", Vector2i(13, 5)) == "", "unlocked building can be queued")


func test_smelting_furnace() -> void:
	var w := make_world()
	w.ledger.amounts.iron_ore = 10.0
	w.ledger.amounts.coal = 10.0
	w.add_building("smelting_furnace", Vector2i(10, 5), true)
	for i in 300:
		w.tick(0.1)
	check(w.ledger.get_amount("iron") > 0.5, "furnace makes iron bars")
	check(w.ledger.get_amount("iron_ore") < 10.0 and w.ledger.get_amount("coal") < 10.0, "uses ore and coal")


func test_start_offers_one_of_three() -> void:
	var w := SimWorld.new()
	w.setup(load_json("res://data/game_rules.json"), load_json("res://data/buildings.json"))
	w.generate(12345)
	check(w.delvers.is_empty() and w.recruit_offer.size() == 3, "new colony starts with a choice of 3 Delvers")
	w.accept_recruit(1)
	check(w.delvers.size() == 1 and w.recruit_offer.is_empty(), "one Delver joins")
	var s := w.to_save()
	s.erase("research_done")
	s.version = 1
	var w2 := SimWorld.new()
	w2.setup(load_json("res://data/game_rules.json"), load_json("res://data/buildings.json"))
	w2.generate(12345)
	check(w2.from_save(s) and w2.research_done.is_empty(), "version 1 saves still load")


func test_ladder_shaft_down() -> void:
	var w := make_world()
	w.add_delver_of("miner", Vector2i(6, 5))
	for y in range(6, 10):
		check(w.queue_build("ladder", Vector2i(9, y)) == "", "ladder %d queued into the ground" % y)
	for i in 3000:
		w.tick(0.1)
	var all := true
	for y in range(6, 10):
		all = all and w.has_ladder(Vector2i(9, y)) and not w.is_solid(Vector2i(9, y))
	check(all, "a ladder shaft is dug and built 4 tiles down")


func test_assign_machine_and_work_toggles() -> void:
	var w := make_world()
	var id := w.add_building("hand_crank_generator", Vector2i(12, 5), true)
	w.add_delver_of("miner", Vector2i(5, 5))
	w.add_delver_of("mechanic", Vector2i(4, 5))
	var miner: Dictionary = w.delvers[0]
	var mech: Dictionary = w.delvers[1]
	w.set_work_allowed(mech, "operate", false)
	w.assign_building(id, miner.id)
	for i in 200:
		w.tick(0.1)
	var jid := w._auto_job(id, "operate")
	check(jid != -1 and w.jobs[jid].workers == [miner.id], "only the assigned Delver works the machine")
	w.assign_building(id, -1)
	w.set_work_allowed(miner, "operate", false)
	for i in 200:
		w.tick(0.1)
	jid = w._auto_job(id, "operate")
	check(jid != -1 and w.jobs[jid].workers.is_empty(), "nobody operates when both have machines switched off")
	w.set_work_allowed(mech, "operate", true)
	for i in 200:
		w.tick(0.1)
	check(w.jobs[w._auto_job(id, "operate")].workers == [mech.id], "switching work back on lets them operate")


func test_fog_reveals_near_delvers() -> void:
	var w := make_world()
	check(not w.is_revealed(Vector2i(15, 5)), "far cells start in fog")
	w.add_delver_of("explorer", Vector2i(4, 5))
	w.tick(0.1)
	check(w.is_revealed(Vector2i(6, 5)) and not w.is_revealed(Vector2i(15, 5)), "cells near a Delver are revealed")
	var s := w.to_save()
	s.erase("revealed")
	var w2 := make_world()
	check(w2.from_save(s) and w2.is_revealed(Vector2i(15, 5)), "older saves load fully revealed")


func test_operators_stand_in_front() -> void:
	var w := make_world()
	w.ledger.amounts.raw_mushroom = 20.0
	var id := w.add_building("grill", Vector2i(10, 5), true)
	w.ladders[w.idx(Vector2i(12, 5))] = 1
	w.add_delver_of("cook", Vector2i(13, 5))
	for i in 200:
		w.tick(0.1)
	var d: Dictionary = w.delvers[0]
	check(d.state == "working" and (d.cell.x == 10 or d.cell.x == 11) and d.cell.y == 5, "the cook stands in front of the grill")


func test_storage_limit_pauses_digging() -> void:
	var w := make_world()
	w.ledger.amounts.dirt = w.ledger.capacity.dirt
	check(w.full_stores().has("dirt"), "dirt store reported full")
	w.queue_dig(Vector2i(8, 6))
	w.tick(0.1)
	check(w._job_blocked(w.jobs.values()[0]), "dig of mud waits while dirt storage is full")
	var cap: float = w.ledger.capacity.dirt
	w.add_building("storage_crate", Vector2i(12, 5), true)
	check(w.ledger.capacity.dirt == cap + 200.0 and not w._job_blocked(w.jobs.values()[0]), "a crate adds room and digging resumes")


func test_workshop_and_upgrade() -> void:
	var w := make_world()
	w.ledger.amounts.iron = 20.0
	w.ledger.amounts.parts = 0.0
	w.ledger.amounts.water = 100.0
	var ws := w.add_building("workshop", Vector2i(3, 5), true)
	w.add_delver_of("mechanic", Vector2i(6, 5))
	for i in 600:
		w.tick(0.1)
	check(w.ledger.get_amount("parts") > 0.3, "workshop turns iron into parts")
	w.springs = [Vector2i(14, 5)]
	var pump := w.add_building("water_pump", Vector2i(13, 5), true)
	check(w.can_upgrade(w.buildings[pump]).begins_with("Research"), "upgrades need research")
	w.research_done.append("upgrades")
	w.ledger.amounts.parts = 5.0
	check(w.queue_upgrade(pump) == "", "upgrade queued")
	for i in 600:
		w.tick(0.1)
	check(int(w.buildings[pump].get("level", 1)) == 2 and w.building_name(w.buildings[pump]) == "Hand water pump II", "pump upgraded in place")
	check(is_equal_approx(w.level_mult(w.buildings[pump]), 1.5), "level II makes 50% more")


func test_goals_and_tech_effects() -> void:
	var w := make_world()
	check(w.current_goals(3) == [0, 1, 2], "first three goals offered")
	w.add_building("bed", Vector2i(10, 5), true)
	w.tick(1.1)
	check(2 in w.goals_done and w.current_goals(3) == [0, 1, 3], "building a bed ticks its goal")
	check(w.tech_mult("dig_speed") == 1.0, "no dig bonus before research")
	w.research_done.append("iron_tools")
	check(w.tech_mult("dig_speed") == 1.5, "iron tools dig 50% faster")
