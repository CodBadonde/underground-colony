class_name SimWorld
extends RefCounted
## The whole colony simulation.
## Pure simulation (D-012): no nodes, no textures. Views read this state and listen to signals.
## Grid: x right, y down. Cell (x, y). Material 0 = empty.
## Rates in data files are per game minute (G-047); converted with /60 here.

signal cell_changed(cell: Vector2i)
signal building_added(id: int)
signal building_changed(id: int)
signal building_removed(id: int)
signal job_added(id: int)
signal job_removed(id: int)
signal shift_phase_changed(resting: bool)
signal shift_ended(summary: Dictionary)
signal delver_added(index: int)
signal event(text: String)
signal research_changed
signal revealed_changed

const EMPTY := 0
const FLOOR := 10          # built floor tile
const MOVE_UP := Vector2i(0, -1)
const AUTO_JOBS := ["operate", "plant", "harvest"]   # created by the colony, not the player
const SAVE_VERSION := 2

var rules: Dictionary
var building_defs: Dictionary
var arch: Dictionary               # archetypes.json
var width: int
var height: int
var materials: PackedByteArray     # material id per cell
var ladders: PackedByteArray       # 1 = built ladder
var building_at: PackedInt32Array  # building id per cell, -1 = none
var revealed: PackedByteArray      # 1 = seen; fog covers the rest (Conor 2026-12-20)
var springs: Array = []            # Vector2i cells with a permanent water spring
var mat_by_id: Dictionary = {}     # id -> material key
var ledger := Ledger.new()

var buildings: Dictionary = {}     # id -> building dictionary
var jobs: Dictionary = {}          # id -> job dictionary
var delvers: Array = []            # Array of Dictionary
var _next_id := 1

var game_time := 0.0
var shift_number := 1
var shift_time := 0.0
var resting := false
var recruit_offer: Array = []      # profiles offered at the end of every 5th Shift (G-063)
var events: Array = []             # this Shift's notable events, for the Shift Summary
var _shift_start_amounts: Dictionary = {}
var research: Dictionary = {}           # research.json
var research_done: Array = []           # finished tech ids
var research_points: Dictionary = {}    # tech id -> points so far
var active_research := ""               # what research benches are working on
var stats: Dictionary = {}              # counters for goals: dug, harvests, researched, iron_made
var goals_done: Array = []              # indexes into rules.goals, ticked off once (stay done)
var pools: Array = []                   # Vector2i cells of standing water (pumpable like springs)

var _nav_dirty := true
var _standable := PackedByteArray()
var _reach_timer := 0.0
var _slow_timer := 0.0


# ---------------------------------------------------------------- setup

func setup(p_rules: Dictionary, p_buildings: Dictionary, p_arch: Dictionary = {}) -> void:
	rules = p_rules
	building_defs = p_buildings.duplicate()
	building_defs.erase("_note")
	arch = p_arch
	if arch.is_empty():
		arch = JSON.parse_string(FileAccess.get_file_as_string("res://data/archetypes.json"))
	research = JSON.parse_string(FileAccess.get_file_as_string("res://data/research.json"))
	width = int(rules.world.width)
	height = int(rules.world.height)
	materials.resize(width * height)
	ladders.resize(width * height)
	building_at.resize(width * height)
	building_at.fill(-1)
	revealed.resize(width * height)
	for key in rules.materials:
		mat_by_id[int(rules.materials[key].id)] = key
	ledger.setup(rules.resources, rules.start_inventory, rules.capacity, rules.basic_resources)
	_shift_start_amounts = ledger.amounts.duplicate()


func per_sec(per_min) -> float:
	return float(per_min) / 60.0


func idx(c: Vector2i) -> int:
	return c.y * width + c.x


func in_bounds(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < width and c.y < height


func is_border(c: Vector2i) -> bool:
	return c.x == 0 or c.y == 0 or c.x == width - 1 or c.y == height - 1


func material(c: Vector2i) -> int:
	return materials[idx(c)] if in_bounds(c) else 255


func is_solid(c: Vector2i) -> bool:
	## Out of bounds counts as solid.
	return not in_bounds(c) or materials[idx(c)] != EMPTY


func has_ladder(c: Vector2i) -> bool:
	return in_bounds(c) and ladders[idx(c)] == 1


func set_material(c: Vector2i, m: int) -> void:
	materials[idx(c)] = m
	_nav_dirty = true
	cell_changed.emit(c)


func material_name(c: Vector2i) -> String:
	var m := material(c)
	if m == FLOOR:
		return "Built floor"
	return rules.materials[mat_by_id[m]].get("name", mat_by_id[m]) if mat_by_id.has(m) else ""


# ---------------------------------------------------------------- world generation

const BIOMES := [
	# [name, top row (before wobble), ore bodies: [material, threshold, stretch]] (Conor 2026-12-20:
	# a richer world, inspired by Oxygen Not Included's zones; Conor's tile sets only).
	["Mossy shallows", 0, [["algae", 0.26, 1.0], ["copper", 0.32, 1.6], ["sand", 0.34, 0.6]]],
	["Coal seams", 15, [["coal", 0.22, 2.6], ["fossil", 0.36, 1.2], ["copper", 0.42, 1.6]]],
	["Iron depths", 23, [["iron", 0.24, 2.2], ["silver", 0.40, 1.4], ["sand", 0.42, 0.8]]],
	["Crystal deep", 31, [["rare_mineral", 0.36, 1.0], ["silver", 0.32, 1.6], ["iron", 0.42, 2.0]]],
]


func biome_at(c: Vector2i) -> int:
	## Biome index for a cell: depth bands with a gentle wavy border.
	var wob := int(round(2.0 * sin(c.x * 0.21 + 1.3) + 1.2 * sin(c.x * 0.53)))
	var i := 0
	for k in BIOMES.size():
		if c.y >= int(BIOMES[k][1]) + wob:
			i = k
	return i


func generate(seed_value: int) -> void:
	## Seeded world (G-017, G-038; richer world G-069): four depth biomes with their own ores,
	## seams stretched sideways, winding tunnels, chambers with water pools, short shafts, and a
	## starting room with the elevator. Same seed, same world.
	seed(seed_value)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var mats: Dictionary = {}
	for key in rules.materials:
		mats[key] = int(rules.materials[key].id)
	var noises: Array = []
	for k in BIOMES.size():
		var row: Array = []
		for i in BIOMES[k][2].size():
			var n := FastNoiseLite.new()
			n.seed = seed_value + 31 * k + 7 * (i + 1)
			n.frequency = 0.11
			row.append(n)
		noises.append(row)
	for y in height:
		for x in width:
			var c := Vector2i(x, y)
			var k := biome_at(c)
			var m: int = mats.mud
			var bodies: Array = BIOMES[k][2]
			for i in bodies.size():
				var st: float = bodies[i][2]
				if noises[k][i].get_noise_2d(x / st, y * st) > float(bodies[i][1]):
					m = mats[bodies[i][0]]
			materials[idx(c)] = m
	pools = []
	var rx := width / 2 - 9
	var ry := 8
	var keep_out := Rect2i(rx - 4, ry - 3, 26, 11)  # the start area stays solid around the room
	var carve := func(c: Vector2i) -> void:
		if in_bounds(c) and not is_border(c) and not keep_out.has_point(c):
			materials[idx(c)] = EMPTY
	# Chambers: wide ellipses, some with a pool of water on the floor.
	var chambers: Array = []
	for i in 7:
		var cc := Vector2i(rng.randi_range(4, width - 5), rng.randi_range(14, height - 4))
		var ax := rng.randi_range(3, 5)
		var ay := rng.randi_range(1, 2)
		for y in range(cc.y - ay, cc.y + ay + 1):
			for x in range(cc.x - ax, cc.x + ax + 1):
				var dx := float(x - cc.x) / ax
				var dy := float(y - cc.y) / ay
				if dx * dx + dy * dy <= 1.0:
					carve.call(Vector2i(x, y))
		chambers.append([cc, ax, ay])
	# Winding tunnels, two tiles high so Delvers fit.
	for i in 5:
		var p := Vector2(rng.randi_range(3, width - 4), rng.randi_range(14, height - 4))
		var dir := 1.0 if rng.randf() < 0.5 else -1.0
		var drift := 0.0
		for step in rng.randi_range(14, 30):
			carve.call(Vector2i(p))
			carve.call(Vector2i(p) + MOVE_UP)
			drift = clampf(drift + rng.randf_range(-0.3, 0.3), -0.6, 0.6)
			p += Vector2(dir, drift)
			p.y = clampf(p.y, 3, height - 3)
			if p.x < 2 or p.x > width - 3:
				dir = -dir
	# Short shafts, two wide.
	for i in 3:
		var sx := rng.randi_range(4, width - 6)
		var sy := rng.randi_range(14, height - 10)
		for y in range(sy, sy + rng.randi_range(4, 7)):
			carve.call(Vector2i(sx, y))
			carve.call(Vector2i(sx + 1, y))
	# Pools: the floor row of the larger chambers fills with water (pumpable like a spring).
	for ch in chambers:
		var cc: Vector2i = ch[0]
		if rng.randf() < 0.35:
			continue  # not every chamber holds water
		for x in range(cc.x - int(ch[1]), cc.x + int(ch[1]) + 1):
			for y in range(cc.y, cc.y + int(ch[2]) + 1):
				var c := Vector2i(x, y)
				if in_bounds(c) and materials[idx(c)] == EMPTY and in_bounds(c + Vector2i.DOWN) \
						and materials[idx(c + Vector2i.DOWN)] != EMPTY and rng.randf() < 0.8:
					pools.append(c)
					break
	# Starting room: 18 wide x 5 high, copper floor below it.
	for y in range(ry, ry + 5):
		for x in range(rx, rx + 18):
			materials[idx(Vector2i(x, y))] = EMPTY
	for x in range(rx - 1, rx + 19):
		materials[idx(Vector2i(x, ry + 5))] = mats.copper
	# Guaranteed nearby resources so the first loop is possible: algae (right wall),
	# copper (left wall), coal under the floor.
	for y in range(ry + 1, ry + 5):
		materials[idx(Vector2i(rx + 18, y))] = mats.algae
		materials[idx(Vector2i(rx + 19, y))] = mats.algae
		materials[idx(Vector2i(rx - 1, y))] = mats.copper
	for x in range(rx + 4, rx + 9):
		for y in range(ry + 6, ry + 8):
			materials[idx(Vector2i(x, y))] = mats.coal
	var floor_y := ry + 4
	# Springs: one in the start room, one in every larger cave floor further out.
	springs = [Vector2i(rx + 14, floor_y)]
	for y in range(16, height - 2):
		for x in range(2, width - 2, 9):
			var c := Vector2i(x, y)
			if materials[idx(c)] == EMPTY and materials[idx(c + MOVE_UP)] == EMPTY and not c in pools \
					and materials[idx(c + Vector2i.DOWN)] != EMPTY and springs.size() < 6:
				springs.append(c)
	_nav_dirty = true
	# A small iron vein a few tiles under the room, so smelting can be tried early (stage 2).
	for x in range(rx + 11, rx + 15):
		for y in range(ry + 9, ry + 11):
			materials[idx(Vector2i(x, y))] = mats.iron
	for y in range(ry - 2, ry + 8):
		for x in range(rx - 3, rx + 21):
			if in_bounds(Vector2i(x, y)):
				revealed[idx(Vector2i(x, y))] = 1
	add_building("elevator", Vector2i(rx + 1, floor_y), true)
	if rules.get("start", {}).get("choose_first", false):
		# Conor 2026-12-20: one Delver, picked from three at the start.
		recruit_offer = _offer(int(rules.start.get("offer", 3)))
	else:
		add_delver_of("miner", Vector2i(rx + 5, floor_y), "Miner")
		add_delver_of("builder", Vector2i(rx + 6, floor_y), "Builder")


func _offer(n: int) -> Array:
	var kinds: Array = arch.archetypes.keys()
	kinds.shuffle()
	var out: Array = []
	for k in kinds.slice(0, n):
		out.append(new_profile(k))
	return out


func elevator_door() -> Vector2i:
	for b in buildings.values():
		if b.type == "elevator":
			return Vector2i(b.x + 1, b.y)
	return Vector2i(width / 2, 12)


func spring_at(c: Vector2i) -> bool:
	if c in pools:
		return true
	return springs.has(c)


# ---------------------------------------------------------------- navigation

func standable(c: Vector2i) -> bool:
	## A Delver stands in cell c with its head in the cell above (G-041: two tiles of headroom),
	## on floor (solid or ladder top) or on a ladder.
	if is_solid(c) or is_solid(c + MOVE_UP):
		return false
	return is_solid(c + Vector2i.DOWN) or has_ladder(c) or has_ladder(c + Vector2i.DOWN)


func _rebuild_nav() -> void:
	_standable.resize(width * height)
	for y in height:
		for x in width:
			_standable[y * width + x] = 1 if standable(Vector2i(x, y)) else 0
	_nav_dirty = false


func _st(c: Vector2i) -> bool:
	return in_bounds(c) and _standable[idx(c)] == 1


func neighbours(c: Vector2i) -> Array:
	## Moves: walk left/right, jump up or hop down one tile, jump a one-tile gap (ladder in it
	## or not), climb ladders. No falling (G-023, G-030, G-041, #12, #13).
	var out: Array = []
	for dx in [-1, 1]:
		var side := c + Vector2i(dx, 0)
		if _st(side):
			out.append(side)
			continue
		if _st(side + MOVE_UP):
			out.append(side + MOVE_UP)  # jump up one tile into a 2-high space (stairs)
			continue
		if not is_solid(side) and not is_solid(side + MOVE_UP):
			var down := side + Vector2i.DOWN
			if _st(down) and not has_ladder(side):
				out.append(down)  # hop down one tile (the reverse of the jump up)
				continue
			var far := c + Vector2i(dx * 2, 0)
			if _st(far):
				out.append(far)  # jump a one-tile gap
	if has_ladder(c) and _st(c + MOVE_UP):
		out.append(c + MOVE_UP)
	if has_ladder(c + Vector2i.DOWN) and _st(c + Vector2i.DOWN):
		out.append(c + Vector2i.DOWN)
	return out


func bfs(from: Vector2i) -> Dictionary:
	## Distance (in moves) and parent for every reachable cell. Grid is small, so this is cheap.
	if _nav_dirty:
		_rebuild_nav()
	var dist := {from: 0}
	var parent := {}
	var queue: Array = [from]
	var head := 0
	while head < queue.size():
		var c: Vector2i = queue[head]
		head += 1
		for n in neighbours(c):
			if not dist.has(n):
				dist[n] = dist[c] + 1
				parent[n] = c
				queue.append(n)
	return {"dist": dist, "parent": parent}


func path_to(search: Dictionary, target: Vector2i) -> Array:
	var path: Array = []
	var c := target
	while search.parent.has(c):
		path.push_front(c)
		c = search.parent[c]
	return path


# ---------------------------------------------------------------- delvers

func new_profile(kind: String, dname: String = "", jitter: int = 1) -> Dictionary:
	## A Delver's identity and skills, used for the starting crew and recruits.
	if dname == "":
		var names: Array = arch.get("names", ["Delver"])
		dname = names[randi() % names.size()]
	return {"name": dname, "kind": kind, "skills": Skills.make(arch, kind, jitter)}


func add_delver_of(kind: String, cell: Vector2i, dname: String = "") -> void:
	add_delver_profile(new_profile(kind, dname, 0), cell)


func add_delver(dname: String, kind: String, cell: Vector2i) -> void:
	add_delver_of(kind, cell, dname)


func add_delver_profile(p: Dictionary, cell: Vector2i) -> void:
	var needs := {}
	for n in rules.needs.order:
		needs[n] = randf_range(80.0, 100.0)
	needs.health = 100.0
	delvers.append({
		"id": _new_id(), "name": p.name, "kind": p.kind, "skills": p.skills,
		"cell": cell, "pos": Vector2(cell), "path": [], "from": Vector2(cell),
		"state": "idle", "job": -1, "resume_job": -1, "facing": "towards", "moving": false, "jump": false,
		"move_t": 0.0, "target_building": -1, "use": "", "busy_time": 0.0, "think": 0.0,
		"hidden": false, "in_bed": -1, "needs": needs, "warn": "", "check": 0.0,
		"work": {"dig": true, "build": true, "operate": true, "farm": true},
	})
	delver_added.emit(delvers.size() - 1)


func delver_at(c: Vector2i) -> bool:
	for d in delvers:
		if d.cell == c and not d.hidden:
			return true
	return false


func delver_by_id(id: int) -> Dictionary:
	for d in delvers:
		if d.id == id:
			return d
	return {}


func archetype_name(kind: String) -> String:
	return arch.archetypes[kind].name if arch.has("archetypes") and arch.archetypes.has(kind) else kind.capitalize()


func status_text(d: Dictionary) -> String:
	match d.state:
		"idle": return "Idle" if d.warn == "" else d.warn
		"to_job", "working":
			if not jobs.has(d.job):
				return "Working"
			var j: Dictionary = jobs[d.job]
			if j.kind == "operate":
				return "Working the %s" % building_def(j.what).name.to_lower()
			return {"dig": "Digging", "build": "Building", "deconstruct": "Taking down",
				"plant": "Planting", "harvest": "Harvesting"}.get(j.kind, "Working")
		"to_use", "using": return {"toilet": "On the toilet", "wash": "Washing", "recover": "Recovering in bed"}.get(d.use, "Busy")
		"eating": return "Eating"
		"to_bed", "sleeping": return "Sleeping" if resting else "Resting"
		"collapsed": return "Collapsed"
	return d.state.capitalize()


func _new_id() -> int:
	_next_id += 1
	return _next_id


# ---------------------------------------------------------------- buildings

func building_def(type: String) -> Dictionary:
	return building_defs[type]


func can_place_building(type: String, bl: Vector2i) -> String:
	## bl = bottom-left cell. Returns "" if OK, else a reason (G-026).
	## Natural ground inside the footprint is fine: it is dug out before building (G-042).
	var def := building_def(type)
	var fp: Array = def.footprint
	for dy in int(fp[1]):
		for dx in int(fp[0]):
			var c := bl + Vector2i(dx, -dy)
			if not in_bounds(c) or is_border(c):
				return "Can't build there"
			if not _free_to_build(c):
				return "Space is taken"
	for dx in int(fp[0]):
		var below := bl + Vector2i(dx, 1)
		if not in_bounds(below) or not is_solid(below) or _dig_job_on(below) != -1:
			return "Needs floor under every tile"
	if def.get("needs_spring", false):
		var on_spring := false
		for dx in int(fp[0]):
			on_spring = on_spring or spring_at(bl + Vector2i(dx, 0))
		if not on_spring:
			return "Must be built over a water spring"
	return ""


func _free_to_build(c: Vector2i) -> bool:
	## Free = no built floor, ladder, building or other build job here. Natural ground is fine.
	if not in_bounds(c) or is_border(c) or material(c) == FLOOR or has_ladder(c):
		return false
	if building_at[idx(c)] != -1:
		return false
	for id in jobs:
		var j: Dictionary = jobs[id]
		if j.kind != "dig" and _job_cells(j).has(c):
			return false
	return true


func add_building(type: String, bl: Vector2i, built: bool) -> int:
	var fp: Array = building_def(type).footprint
	var id := _new_id()
	buildings[id] = {"id": id, "type": type, "x": bl.x, "y": bl.y, "w": int(fp[0]), "h": int(fp[1]),
		"built": built, "occupant": -1, "sleeper": -1, "on": true, "running": false, "status": "",
		"crop": "empty", "growth": 0.0, "assigned": -1}
	for dy in int(fp[1]):
		for dx in int(fp[0]):
			building_at[idx(bl + Vector2i(dx, -dy))] = id
	if built:
		_recompute_capacity()
	building_added.emit(id)
	return id


func remove_building(id: int) -> void:
	var b: Dictionary = buildings[id]
	for jid in jobs.keys():
		if jobs.has(jid) and jobs[jid].get("building", -1) == id and jobs[jid].kind in AUTO_JOBS:
			_remove_job(jid)
	for dy in b.h:
		for dx in b.w:
			building_at[idx(Vector2i(b.x + dx, b.y - dy))] = -1
	buildings.erase(id)
	_recompute_capacity()
	building_removed.emit(id)


func building_cells(b: Dictionary) -> Array:
	var out: Array = []
	for dy in b.h:
		for dx in b.w:
			out.append(Vector2i(b.x + dx, b.y - dy))
	return out


func building_at_cell(c: Vector2i) -> int:
	return building_at[idx(c)] if in_bounds(c) else -1


func set_building_on(id: int, on: bool) -> void:
	## Manual on/off switch (G-053).
	if not buildings.has(id):
		return
	buildings[id].on = on
	_update_auto_jobs()
	building_changed.emit(id)


func _recompute_capacity() -> void:
	var extra := {}
	for b in buildings.values():
		if b.built:
			var cap: Dictionary = building_def(b.type).get("capacity", {})
			for r in cap:
				extra[r] = extra.get(r, 0.0) + float(cap[r])
	ledger.set_extra_capacity(extra)


# ---------------------------------------------------------------- jobs

func queue_dig(c: Vector2i) -> String:
	if not in_bounds(c) or not is_solid(c):
		return "Nothing to dig"
	if is_border(c):
		return "Edge of the world"
	if _dig_job_on(c) != -1:
		return "Already queued"
	_add_job({"kind": "dig", "cell": c, "time": _dig_time(c), "paid": {}})
	return ""


func check_build(kind: String, c: Vector2i) -> String:
	## Why kind can't be built at c ("" = it can). Used by the placement preview and queue_build.
	if not in_bounds(c) or is_border(c):
		return "Can't build there"
	var cost: Dictionary
	if kind == "ladder" or kind == "floor":
		if not _free_to_build(c):
			return "Space is taken"
		cost = (rules.ladder if kind == "ladder" else rules.built_floor).cost
	else:
		var tech := locked_by(kind)
		if tech != "":
			return "Research %s first" % research.techs[tech].name
		var why := can_place_building(kind, c)
		if why != "":
			return why
		cost = building_def(kind).cost
	if not ledger.can_afford(cost):
		return "Not enough materials"
	return ""


func queue_build(kind: String, c: Vector2i) -> String:
	## kind: "ladder", "floor", or a building type. c = target cell (bottom-left for buildings).
	var why := check_build(kind, c)
	if why != "":
		return why
	var cost: Dictionary
	var t: float
	var cells: Array = [c]
	if kind == "ladder" or kind == "floor":
		var r: Dictionary = rules.ladder if kind == "ladder" else rules.built_floor
		cost = r.cost
		t = float(r.build_time)
	else:
		cells = _footprint(kind, c)
		cost = building_def(kind).cost
		t = float(building_def(kind).build_time)
	var paid := ledger.pay(cost)  # reserved now so nothing is double-spent (G-008)
	for cell in cells:
		if is_solid(cell) and _dig_job_on(cell) == -1:
			queue_dig(cell)  # natural ground in the way is dug out first (G-042)
	var job := {"kind": "build", "what": kind, "cell": c, "time": t, "paid": paid, "building": -1}
	if kind != "ladder" and kind != "floor":
		job.building = add_building(kind, c, false)
	_add_job(job)
	return ""


func queue_deconstruct(c: Vector2i) -> String:
	if not in_bounds(c):
		return ""
	var b_id := building_at[idx(c)]
	if b_id != -1 and buildings[b_id].type != "elevator" and buildings[b_id].built:
		var b: Dictionary = buildings[b_id]
		for j in jobs.values():
			if j.kind == "deconstruct" and j.get("building", -1) == b_id:
				return "Already queued"
		_add_job({"kind": "deconstruct", "what": b.type, "cell": Vector2i(b.x, b.y), "time": 2.0,
			"paid": {}, "building": b_id})
		return ""
	if has_ladder(c) and _job_on(c) == -1:
		_add_job({"kind": "deconstruct", "what": "ladder", "cell": c, "time": 1.0, "paid": {}})
		return ""
	return "Nothing to remove"


func cancel_at(c: Vector2i) -> bool:
	## Cancels every player job touching this cell and refunds what it reserved.
	var any := false
	for id in jobs.keys():
		if not jobs.has(id):
			continue
		var j: Dictionary = jobs[id]
		if j.kind in AUTO_JOBS:
			continue
		if _job_cells(j).has(c):
			ledger.add_all(j.paid)
			if j.kind == "build" and j.building != -1:
				remove_building(j.building)
			_remove_job(id)
			any = true
	return any


func cancel_dig(c: Vector2i) -> bool:
	## Dig tool toggle: un-marks only the dig on this cell.
	var id := _dig_job_on(c)
	if id == -1:
		return false
	_remove_job(id)
	return true


func job_at(c: Vector2i) -> int:
	## The player job shown on this cell (for the job pop-up).
	for id in jobs:
		if not jobs[id].kind in AUTO_JOBS and _job_cells(jobs[id]).has(c):
			return id
	return -1


func set_job_priority(id: int, p: int) -> void:
	if jobs.has(id):
		jobs[id].priority = clampi(p, 1, 5)
		job_added.emit(id)  # views redraw


func _footprint(type: String, bl: Vector2i) -> Array:
	var fp: Array = building_def(type).footprint
	var out: Array = []
	for dy in int(fp[1]):
		for dx in int(fp[0]):
			out.append(bl + Vector2i(dx, -dy))
	return out


func _job_cells(j: Dictionary) -> Array:
	if j.kind != "dig" and building_defs.has(j.get("what", "")):
		return _footprint(j.what, j.cell)
	return [j.cell]


func _job_on(c: Vector2i) -> int:
	for id in jobs:
		if _job_cells(jobs[id]).has(c):
			return id
	return -1


func _dig_job_on(c: Vector2i) -> int:
	for id in jobs:
		if jobs[id].kind == "dig" and jobs[id].cell == c:
			return id
	return -1


func _build_waiting(j: Dictionary) -> bool:
	## A build waits until the ground in its space has been dug out.
	if j.kind != "build":
		return false
	for c in _job_cells(j):
		if is_solid(c):
			return true
	return false


func _dig_time(c: Vector2i) -> float:
	var m := material(c)
	if m == FLOOR:
		return float(rules.built_floor.dig_time)
	return float(rules.materials[mat_by_id[m]].dig_time)


func _add_job(j: Dictionary) -> void:
	j.id = _new_id()
	j.workers = []
	j.claimed = []
	j.blocked = false
	j.unreachable = false
	j.progress = 0.0
	if not j.has("priority"):
		j.priority = 3
	jobs[j.id] = j
	job_added.emit(j.id)


func _remove_job(id: int) -> void:
	for d in delvers:
		if d.job == id:
			_release(d)
		if d.resume_job == id:
			d.resume_job = -1
	jobs.erase(id)
	job_removed.emit(id)


func _job_blocked(j: Dictionary) -> bool:
	## Safety (G-033, G-034): don't remove a floor someone stands on; don't fill a cell someone is in.
	if j.kind == "dig":
		return (delver_at(j.cell + MOVE_UP) and not has_ladder(j.cell + MOVE_UP)) or _dig_storage_full(j.cell)
	if j.kind == "build" and j.what == "floor":
		return delver_at(j.cell) or delver_at(j.cell + Vector2i.DOWN)  # feet or head in the cell
	return false


func _max_workers(j: Dictionary) -> int:
	return 1 if j.kind in AUTO_JOBS else int(rules.delver.max_workers)


func _can_work_from(stand: Vector2i, j: Dictionary) -> bool:
	## Reach (G-056, G-057): one tile around the whole body - 3 wide, from one below the feet
	## to one above the head.
	if j.kind in AUTO_JOBS and buildings.has(j.get("building", -1)):
		# Machines and grow beds are worked standing in front of them, on their own floor
		# (Conor 2026-12-20: never from a ladder or the side).
		var b: Dictionary = buildings[j.building]
		return stand.y == b.y and stand.x >= b.x and stand.x < b.x + b.w
	var rx := int(rules.delver.reach_x)
	var up := int(rules.delver.reach_up)
	var down := int(rules.delver.reach_down)
	for t in _job_cells(j):
		var dx: int = t.x - stand.x
		var dy: int = t.y - stand.y
		if absi(dx) <= rx and dy >= -up and dy <= down:
			if j.kind == "dig" and stand == t + MOVE_UP and not has_ladder(stand):
				continue  # never dig the tile you stand on (unless a ladder holds you: shafts)
			if j.kind == "build" and j.what == "floor" and (stand == t or stand == t + Vector2i.DOWN):
				continue  # never build a floor where your feet or head are
			return true
	return false


func unreachable_jobs() -> Array:
	return jobs.values().filter(func(j): return j.get("unreachable", false))


func _job_skill(j: Dictionary) -> String:
	match j.kind:
		"dig": return "mining"
		"build", "deconstruct", "upgrade": return "construction"
		"plant", "harvest": return "farming"
		"operate": return building_def(j.what).get("skill", "machinery")
	return ""


func _complete_job(j: Dictionary) -> void:
	var c: Vector2i = j.cell
	var xp_key: String = j.kind
	match j.kind:
		"dig":
			var m := material(c)
			if m == FLOOR:
				ledger.add_all(rules.built_floor.yields)
			elif mat_by_id.has(m):
				ledger.add_all(rules.materials[mat_by_id[m]].yields)
			set_material(c, EMPTY)
			_count("dug")
		"build":
			if j.what == "ladder":
				ladders[idx(c)] = 1
				_nav_dirty = true
				cell_changed.emit(c)
			elif j.what == "floor":
				set_material(c, FLOOR)
			else:
				buildings[j.building].built = true
				_recompute_capacity()
				_log("Built: %s" % building_def(j.what).name)
				building_changed.emit(j.building)
		"deconstruct":
			if j.what == "ladder":
				ladders[idx(c)] = 0
				_nav_dirty = true
				cell_changed.emit(c)
				for r in rules.ladder.cost:
					ledger.add("dirt" if r == "basic" else r, float(rules.ladder.cost[r]))
			else:
				var cost: Dictionary = building_def(j.what).cost
				for r in cost:
					ledger.add("dirt" if r == "basic" else r, float(cost[r]))
				remove_building(j.building)
		"upgrade":
			if buildings.has(j.building):
				buildings[j.building].level = int(buildings[j.building].get("level", 1)) + 1
				_log("Upgraded: %s" % building_name(buildings[j.building]))
				building_changed.emit(j.building)
		"plant":
			if buildings.has(j.building):
				buildings[j.building].crop = "growing"
				buildings[j.building].growth = 0.0
				building_changed.emit(j.building)
		"harvest":
			if buildings.has(j.building):
				var b: Dictionary = buildings[j.building]
				var y: Dictionary = building_def(b.type).crop.yield
				for r in y:
					ledger.add(r, float(y[r]) * tech_mult("crop_yield"), true)
				_count("harvests")
				b.crop = "empty"
				b.growth = 0.0
				building_changed.emit(j.building)
	_give_xp(j, float(arch.get("activity_xp", {}).get(xp_key, 0)))
	_remove_job(j.id)
	_rescue_stuck()


func _give_xp(j: Dictionary, amount: float) -> void:
	if amount <= 0.0 or arch.is_empty():
		return
	var skill := _job_skill(j)
	for wid in j.workers:
		var d := delver_by_id(wid)
		if d.is_empty():
			continue
		if Skills.add_xp(d.skills, skill, amount, arch) > 0:
			_log("%s reached %s %d" % [d.name, arch.skill_names[skill], d.skills[skill].level])


func _rescue_stuck() -> void:
	## Fallback (G-033/G-034): anyone not on a standable cell moves instantly to the nearest one.
	_rebuild_nav()
	for d in delvers:
		if d.hidden or _st(d.cell):
			continue
		var best := Vector2i(-1, -1)
		var best_d := 1 << 30
		for y in height:
			for x in width:
				var c := Vector2i(x, y)
				if _st(c):
					var dd: int = absi(c.x - d.cell.x) + absi(c.y - d.cell.y)
					if dd < best_d:
						best_d = dd
						best = c
		if best.x >= 0:
			_release(d)
			d.cell = best
			d.pos = Vector2(best)
			d.path = []
			d.moving = false


func _log(text: String) -> void:
	events.append(text)
	event.emit(text)


# ---------------------------------------------------------------- machines (G-053, G-059, G-060)

func _machine_wants_run(b: Dictionary) -> bool:
	## Runs only with its inputs present and room for its outputs (design: production pauses when full).
	if not b.built or not b.on:
		return false
	var def := building_def(b.type)
	if def.get("produces", {}).has("research"):
		if active_research == "":
			b.status = "Choose a research"
			return false
		return true
	for r in def.get("consumes", {}):
		if ledger.get_amount(r) < 0.01:
			b.status = "Needs %s" % resource_name(r).to_lower()
			return false
	var room := false
	for r in def.get("produces", {}):
		var cap: float = ledger.capacity.get(r, INF)
		var limit := 0.9 if r == "power" else 0.999  # generators idle near full, restart below 90%
		if b.running and r == "power":
			limit = 0.999
		if ledger.get_amount(r) < cap * limit:
			room = true
	if not room and def.has("produces"):
		b.status = "Storage full"
		return false
	return true


func _update_auto_jobs() -> void:
	## Keeps one operate job on each machine that needs an operator and wants to run, and the
	## plant/harvest jobs on grow beds.
	for b in buildings.values():
		if not b.built:
			continue
		var def := building_def(b.type)
		if def.get("operator", false):
			var want := _machine_wants_run(b) and not resting
			var jid := _auto_job(b.id, "operate")
			if want and jid == -1:
				_add_job({"kind": "operate", "what": b.type, "cell": Vector2i(b.x, b.y), "time": INF,
					"paid": {}, "building": b.id, "priority": 3})
			elif not want and jid != -1:
				_remove_job(jid)
		if def.has("crop") and b.on:
			if b.crop == "empty" and _auto_job(b.id, "plant") == -1:
				_add_job({"kind": "plant", "what": b.type, "cell": Vector2i(b.x, b.y), "time": 3.0,
					"paid": {}, "building": b.id})
			elif b.crop == "ready" and _auto_job(b.id, "harvest") == -1:
				_add_job({"kind": "harvest", "what": b.type, "cell": Vector2i(b.x, b.y), "time": 3.0,
					"paid": {}, "building": b.id})


func _auto_job(bid: int, kind: String) -> int:
	for id in jobs:
		if jobs[id].kind == kind and jobs[id].get("building", -1) == bid:
			return id
	return -1


func _tick_buildings(dt: float) -> void:
	# Generators first, then consumers by power priority, so a power shortage stops the
	# lowest-priority machines first (G-053).
	var order: Array = buildings.values().filter(func(b): return b.built)
	order.sort_custom(func(a, b):
		var pa := 10 if building_def(a.type).get("produces", {}).has("power") else int(building_def(a.type).get("power_priority", 3))
		var pb := 10 if building_def(b.type).get("produces", {}).has("power") else int(building_def(b.type).get("power_priority", 3))
		return pa > pb)
	for b in order:
		var def := building_def(b.type)
		var was: bool = b.running
		if def.has("crop"):
			_tick_crop(b, def, dt)
			continue
		if not def.has("produces"):
			continue
		b.status = ""
		var run := _machine_wants_run(b)
		var speed := level_mult(b)
		if run and def.get("operator", false):
			var jid := _auto_job(b.id, "operate")
			if jid == -1 or jobs[jid].workers.is_empty():
				run = false
				b.status = "Waiting for a Delver"
			else:
				var d := delver_by_id(jobs[jid].workers[0])
				speed *= Skills.work_speed(d.skills[def.get("skill", "machinery")].level) if d.has("skills") else 1.0
				_give_xp(jobs[jid], per_sec(arch.get("activity_xp", {}).get("operate_per_min", 0)) * dt)
		if run:
			for r in def.get("consumes", {}):
				if ledger.get_amount(r) < per_sec(def.consumes[r]) * dt * speed:
					run = false
					b.status = "Needs %s" % resource_name(r).to_lower()
		if run:
			for r in def.get("consumes", {}):
				ledger.consume(r, per_sec(def.consumes[r]) * dt * speed)
			for r in def.produces:
				if r == "research":
					_add_research(per_sec(def.produces[r]) * dt * speed)
				else:
					ledger.add(r, per_sec(def.produces[r]) * dt * speed, true)
					if r == "iron":
						_count("iron_made", per_sec(def.produces[r]) * dt * speed)
			b.status = "Running"
		elif not b.on:
			b.status = "Switched off"
		b.running = run
		if was != run:
			building_changed.emit(b.id)


func _tick_crop(b: Dictionary, def: Dictionary, dt: float) -> void:
	var crop: Dictionary = def.crop
	if not b.on:
		b.status = "Switched off"
		return
	match b.crop:
		"empty": b.status = "Waiting to be planted"
		"ready": b.status = "Ready to harvest"
		"growing":
			var water := per_sec(crop.water) * dt
			if ledger.get_amount("water") < water:
				b.status = "Needs water"
				return
			ledger.consume("water", water)
			var before: float = b.growth
			b.growth = minf(1.0, b.growth + dt / float(crop.grow_time))
			b.status = "Growing %d%%" % int(b.growth * 100)
			if b.growth >= 1.0:
				b.crop = "ready"
			if b.crop == "ready" or (before < 0.5) != (b.growth < 0.5):
				building_changed.emit(b.id)


func crop_stage(b: Dictionary) -> String:
	if b.crop == "ready":
		return "ready"
	if b.crop == "growing":
		return "planted" if b.growth < 0.5 else "growing"
	return ""


func resource_name(r: String) -> String:
	return rules.get("resource_names", {}).get(r, r.capitalize())


# ---------------------------------------------------------------- upgrades, effects, goals (Conor 2026-12-20)

func tech_mult(effect: String) -> float:
	var m := 1.0
	for id in research_done:
		m *= float(research.techs[id].get("effects", {}).get(effect, 1.0))
	return m


func level_mult(b: Dictionary) -> float:
	return pow(float(rules.get("upgrade_mult", 1.5)), int(b.get("level", 1)) - 1)


func building_name(b: Dictionary) -> String:
	var def := building_def(b.type)
	if int(b.get("level", 1)) >= 2 and def.has("upgrade"):
		return def.upgrade.name
	return def.name


func can_upgrade(b: Dictionary) -> String:
	## Why this building can't be upgraded now ("" = it can). In-place upgrades (O-017, Conor yes).
	var def := building_def(b.type)
	if not def.has("upgrade") or not b.built:
		return "Can't be upgraded"
	if int(b.get("level", 1)) >= 2:
		return "Already upgraded"
	if not "upgrades" in research_done:
		return "Research Machine upgrades first"
	for j in jobs.values():
		if j.kind == "upgrade" and j.get("building", -1) == b.id:
			return "Upgrade already queued"
	if not ledger.can_afford(def.upgrade.cost):
		return "Not enough materials"
	return ""


func queue_upgrade(bid: int) -> String:
	if not buildings.has(bid):
		return "Nothing to upgrade"
	var b: Dictionary = buildings[bid]
	var why := can_upgrade(b)
	if why != "":
		return why
	var def := building_def(b.type)
	_add_job({"kind": "upgrade", "what": b.type, "cell": Vector2i(b.x, b.y), "time": float(def.upgrade.build_time),
		"paid": ledger.pay(def.upgrade.cost), "building": bid})
	return ""


func _dig_storage_full(c: Vector2i) -> bool:
	## A dig waits while every material it would give is already at its storage limit.
	var m := material(c)
	var y: Dictionary = rules.built_floor.yields if m == FLOOR else rules.materials.get(mat_by_id.get(m, ""), {}).get("yields", {})
	if y.is_empty():
		return false
	for r in y:
		if ledger.space(r) >= 1.0:
			return false
	return true


func full_stores() -> Array:
	## Raw materials at their storage limit (for the HUD warning).
	var out: Array = []
	for r in ["dirt", "stone", "copper", "coal", "algae", "iron_ore", "iron", "parts", "silver_ore", "lime", "sand", "rare_mineral"]:
		if ledger.capacity.has(r) and ledger.space(r) < 1.0:
			out.append(r)
	return out


func _count(stat: String, n: float = 1.0) -> void:
	stats[stat] = float(stats.get(stat, 0.0)) + n


func goal_met(g: Dictionary) -> bool:
	if g.has("built"):
		return has_built(g.built)
	return float(stats.get(g.stat, 0.0)) >= float(g.count)


func current_goals(n: int = 3) -> Array:
	## The next few goals not yet done (indexes into rules.goals).
	var out: Array = []
	var goals: Array = rules.get("goals", [])
	for i in goals.size():
		if not i in goals_done:
			out.append(i)
			if out.size() >= n:
				break
	return out


func _update_goals() -> void:
	var goals: Array = rules.get("goals", [])
	for i in goals.size():
		if not i in goals_done and goal_met(goals[i]):
			goals_done.append(i)
			_log("Goal done: %s" % goals[i].text)


# ---------------------------------------------------------------- fog (Conor 2026-12-20)

const REVEAL_RADIUS := 4


func reveal_around(c: Vector2i, r: int = REVEAL_RADIUS) -> bool:
	var any := false
	for y in range(c.y - r, c.y + r + 1):
		for x in range(c.x - r, c.x + r + 1):
			var p := Vector2i(x, y)
			if in_bounds(p) and (p - c).length_squared() <= r * r + 1 and revealed[idx(p)] == 0:
				revealed[idx(p)] = 1
				any = true
	return any


func is_revealed(c: Vector2i) -> bool:
	return in_bounds(c) and revealed[idx(c)] == 1


func _tick_reveal() -> void:
	var any := false
	for d in delvers:
		if d.get("seen_from", Vector2i(-99, -99)) != d.cell:
			d.seen_from = d.cell
			any = reveal_around(d.cell) or any
	if any:
		revealed_changed.emit()


# ---------------------------------------------------------------- research (stage 2)

func locked_by(type: String) -> String:
	## The tech that still locks this building, or "" if it can be built.
	for id in research.get("techs", {}):
		if not id in research_done and type in research.techs[id].unlocks:
			return id
	return ""


func tech_state(id: String) -> String:
	## "done", "active", "available" or "locked" (a required tech isn't done yet).
	if id in research_done:
		return "done"
	if id == active_research:
		return "active"
	for req in research.techs[id].requires:
		if not req in research_done:
			return "locked"
	return "available"


func set_active_research(id: String) -> String:
	if id != "" and tech_state(id) in ["done", "locked"]:
		return "Can't research that yet"
	active_research = id
	_update_auto_jobs()
	research_changed.emit()
	return ""


func has_built(type: String) -> bool:
	for b in buildings.values():
		if b.built and b.type == type:
			return true
	return false


func _add_research(points: float) -> void:
	if active_research == "":
		return
	var id := active_research
	research_points[id] = float(research_points.get(id, 0.0)) + points
	if research_points[id] >= float(research.techs[id].cost):
		research_done.append(id)
		active_research = ""
		_count("researched")
		_log("Research complete: %s" % research.techs[id].name)
		_update_auto_jobs()
		research_changed.emit()


# ---------------------------------------------------------------- tick

func tick(dt: float) -> void:
	game_time += dt
	_reach_timer -= dt
	if _reach_timer <= 0.0:
		_reach_timer = 1.0
		_update_goals()
		_update_auto_jobs()
		update_reachability()
	_tick_shift(dt)
	_tick_reveal()
	_tick_buildings(dt)
	ledger.consume("oxygen", per_sec(rules.delver.oxygen_use) * delvers.size() * dt)
	ledger.tick_rates(dt)
	for d in delvers:
		_tick_needs(d, dt)
		_tick_delver(d, dt)
	for id in jobs.keys():
		if jobs.has(id):
			var j: Dictionary = jobs[id]
			if j.kind == "operate":
				continue
			j.blocked = _job_blocked(j) or _build_waiting(j)
			if j.blocked or j.workers.is_empty():
				continue
			var skill := _job_skill(j)
			for wid in j.workers:
				var d := delver_by_id(wid)
				j.progress += dt * Skills.work_speed(d.skills[skill].level) * _o2_factor() \
					* (tech_mult("dig_speed") if j.kind == "dig" else 1.0)
			if j.progress >= j.time:
				_complete_job(j)


func _o2_factor() -> float:
	return 0.5 if ledger.get_amount("oxygen") <= 0.0 else 1.0


func _tick_shift(dt: float) -> void:
	shift_time += dt
	var length := float(rules.shift.length)
	var rest := float(rules.shift.rest)
	if not resting and shift_time >= length - rest:
		resting = true
		for d in delvers:
			if d.state in ["idle", "to_job", "working", "to_bed"]:
				_release(d)
				_go_to_bed(d)
		_update_auto_jobs()
		shift_phase_changed.emit(true)
		shift_ended.emit(_make_summary())
	elif shift_time >= length:
		shift_time = 0.0
		shift_number += 1
		resting = false
		events = []
		_shift_start_amounts = ledger.amounts.duplicate()
		for d in delvers:
			_wake(d)
		shift_phase_changed.emit(false)


func _make_summary() -> Dictionary:
	## Shift Summary (design §4): resource changes, Delver condition, events, recruits.
	var changes := {}
	for r in ledger.amounts:
		var diff: float = ledger.get_amount(r) - float(_shift_start_amounts.get(r, 0.0))
		if absf(diff) >= 0.5:
			changes[r] = diff
	recruit_offer = []
	var every := int(rules.shift.get("recruit_every", 5))
	if every > 0 and shift_number % every == 0 and arch.has("archetypes"):
		recruit_offer = _offer(3)
	return {"shift": shift_number, "changes": changes, "events": events.duplicate(),
		"recruits": recruit_offer}


func accept_recruit(i: int) -> void:
	## The chosen recruit walks out of the elevator (G-063).
	if i >= 0 and i < recruit_offer.size():
		var p: Dictionary = recruit_offer[i]
		add_delver_profile(p, elevator_door())
		_log("%s the %s joined the colony" % [p.name, archetype_name(p.kind)])
		if resting:
			_go_to_bed(delvers[-1])
	recruit_offer = []


# ---------------------------------------------------------------- needs (G-049, G-050)

func _tick_needs(d: Dictionary, dt: float) -> void:
	var N: Dictionary = rules.needs
	var asleep: bool = d.state == "sleeping" or d.state == "collapsed"
	if not asleep:
		for n in ["hunger", "toilet", "hygiene", "energy"]:
			d.needs[n] = maxf(0.0, d.needs[n] - per_sec(N[n].drain) * dt)  # frozen during sleep
	else:
		var regen: float = N.energy.bed_regen if d.in_bed != -1 else N.energy.floor_regen
		d.needs.energy = minf(100.0, d.needs.energy + per_sec(regen) * dt)
	var h: Dictionary = N.health
	var no_o2 := ledger.get_amount("oxygen") <= 0.0
	if no_o2:
		d.needs.health -= per_sec(h.no_oxygen_loss) * dt
	if d.needs.hunger <= 0.0:
		d.needs.health -= per_sec(h.starving_loss) * dt
	if not no_o2 and d.needs.hunger > 0.0:
		var gain: float = h.bed_regen if d.in_bed != -1 else h.regen
		d.needs.health = minf(100.0, d.needs.health + per_sec(gain) * dt)
	d.needs.health = maxf(0.0, d.needs.health)
	if d.needs.health <= 0.0 and d.state != "collapsed" and not d.hidden:
		_release(d)
		d.moving = false
		d.path = []
		d.state = "collapsed"
		_log("%s collapsed" % d.name)
	elif d.state == "collapsed" and d.needs.health >= 30.0:
		d.state = "idle"


func _need_due(d: Dictionary, level: String) -> String:
	## First need (in priority order) below the threshold that can be dealt with now.
	d.warn = ""
	for n in rules.needs.order:
		if d.needs[n] >= float(rules.needs[n][level]):
			continue
		match n:
			"health":
				return n
			"toilet":
				if _free_facility("toilet") != -1:
					return n
				d.warn = "No toilet"
				if d.needs.toilet <= 0.0:  # an accident: relief, but filthy (G-050 warning)
					d.needs.toilet = 100.0
					d.needs.hygiene = maxf(0.0, d.needs.hygiene - 40.0)
			"hunger":
				if _food_available() != "":
					return n
				d.warn = "No food"
			"hygiene":
				if _free_facility("wash") != -1 and ledger.get_amount("water") >= float(rules.delver.wash_water):
					return n
				d.warn = "Can't wash"
			"energy":
				return n
	return ""


func _food_available() -> String:
	for f in ["meal", "ration", "raw_mushroom"]:
		if ledger.get_amount(f) >= 1.0:
			return f
	return ""


func _free_facility(use: String) -> int:
	for b in buildings.values():
		if b.built and b.on and building_def(b.type).get("use", "") == use and b.occupant == -1:
			return b.id
	return -1


func _meet_need(d: Dictionary, n: String) -> bool:
	match n:
		"health":
			return _go_to_bed(d, "recover")
		"energy":
			return _go_to_bed(d, "recover")
		"hunger":
			var f := _food_available()
			if f == "":
				return false
			ledger.consume(f, 1.0)
			d.needs.hunger = minf(100.0, d.needs.hunger + float(rules.food[f]))
			d.state = "eating"
			d.busy_time = float(rules.delver.eat_time)
			return true
		"toilet":
			return _go_use(d, "toilet")
		"hygiene":
			return _go_use(d, "wash")
	return false


# ---------------------------------------------------------------- delver behaviour

func _tick_delver(d: Dictionary, dt: float) -> void:
	if d.moving:
		_step_move(d, dt)
		return
	if d.state in ["to_job", "working"]:
		d.check -= dt
		if d.check <= 0.0:
			d.check = 1.0
			var urgent := _need_due(d, "urgent")
			if urgent != "":
				d.resume_job = d.job  # dropped for an urgent need; picked up again afterwards
				_release(d)
				if not _meet_need(d, urgent):
					d.state = "idle"
				return
	match d.state:
		"idle":
			d.facing = "towards"
			if resting:
				_go_to_bed(d)  # missed the start of rest (e.g. was on the toilet): rest now (G-044)
				return
			d.think -= dt
			if d.think > 0.0:
				return
			d.think = 0.5
			var due := _need_due(d, "soon")
			if due != "" and _meet_need(d, due):
				return
			if d.resume_job != -1 and jobs.has(d.resume_job) and _try_job(d, d.resume_job):
				d.resume_job = -1
				return
			d.resume_job = -1
			_find_work(d)
		"to_job":
			if not jobs.has(d.job):
				_release(d)
			elif _can_work_from(d.cell, jobs[d.job]):
				d.state = "working"
				jobs[d.job].workers.append(d.id)
			else:
				_release(d)
		"working":
			if not jobs.has(d.job):
				_release(d)
			else:
				d.facing = _work_facing(d, jobs[d.job])
				if jobs[d.job].kind == "operate" and not assigned_to(d, jobs[d.job]):
					# Machine shifts: after a while an operator looks for other waiting work, so a
					# single Delver isn't stuck on one machine forever.
					d.shift_t = float(d.get("shift_t", 0.0)) + dt
					if d.shift_t > OPERATE_SHIFT and _other_work_waiting(d):
						d.shift_t = 0.0
						d.left_job = d.job
						_release(d)
						d.state = "idle"
						d.think = 0.0
		"to_use":
			var b: Dictionary = buildings.get(d.target_building, {})
			if b.is_empty() or b.occupant != -1:
				d.state = "idle"
				d.target_building = -1
			else:
				b.occupant = d.id
				d.state = "using"
				d.facing = "away"
				d.hidden = d.use == "toilet"
				d.busy_time = float(rules.delver.toilet_time if d.use == "toilet" else rules.delver.wash_time)
				building_changed.emit(b.id)
		"using":
			d.busy_time -= dt
			if d.busy_time <= 0.0:
				var b: Dictionary = buildings.get(d.target_building, {})
				if not b.is_empty():
					b.occupant = -1
					building_changed.emit(b.id)
				if d.use == "toilet":
					d.needs.toilet = 100.0
				elif d.use == "wash":
					ledger.consume("water", float(rules.delver.wash_water))
					d.needs.hygiene = 100.0
				d.hidden = false
				d.target_building = -1
				d.use = ""
				d.state = "idle"
		"eating":
			d.busy_time -= dt
			if d.busy_time <= 0.0:
				d.state = "idle"
		"to_bed":
			var b: Dictionary = buildings.get(d.target_building, {})
			if b.is_empty() or (b.sleeper != -1 and b.sleeper != d.id):
				_sleep_here(d)
			else:
				b.sleeper = d.id
				d.in_bed = b.id
				d.state = "sleeping"
		"sleeping":
			# Outside the rest period, a Delver resting to recover gets up once recovered.
			if not resting and d.needs.energy >= 60.0 and d.needs.health >= 70.0:
				_wake(d)


const WORK_TYPES := {"dig": "dig", "build": "build", "deconstruct": "build", "upgrade": "build", "operate": "operate",
	"plant": "farm", "harvest": "farm"}


func may_do(d: Dictionary, j: Dictionary) -> bool:
	## Assignment (Conor 2026-12-20): a machine assigned to a Delver is only worked by them, and
	## each Delver can be switched off from kinds of work. An assignment beats the switch.
	var bid: int = j.get("building", -1)
	if bid != -1 and buildings.has(bid):
		var who: int = buildings[bid].get("assigned", -1)
		if who != -1:
			return who == d.id
	return d.get("work", {}).get(WORK_TYPES.get(j.kind, j.kind), true)


func assigned_to(d: Dictionary, j: Dictionary) -> bool:
	var bid: int = j.get("building", -1)
	return bid != -1 and buildings.has(bid) and buildings[bid].get("assigned", -1) == d.id


func set_work_allowed(d: Dictionary, kind: String, allowed: bool) -> void:
	if not d.has("work"):
		d.work = {}
	d.work[kind] = allowed
	if not allowed and jobs.has(d.job) and not may_do(d, jobs[d.job]):
		_release(d)
		d.state = "idle"


func assign_building(bid: int, delver_id: int) -> void:
	if not buildings.has(bid):
		return
	buildings[bid].assigned = delver_id
	for d in delvers:
		if jobs.has(d.job) and jobs[d.job].get("building", -1) == bid and not may_do(d, jobs[d.job]):
			_release(d)
			d.state = "idle"
	building_changed.emit(bid)


func _try_job(d: Dictionary, id: int) -> bool:
	var j: Dictionary = jobs[id]
	if j.claimed.size() >= _max_workers(j) or _build_waiting(j) or not may_do(d, j):
		return false
	var search := bfs(d.cell)
	var s := _best_stand(search, j)
	if s.x < 0:
		return false
	_claim(d, id, path_to(search, s))
	return true


func _claim(d: Dictionary, id: int, path: Array) -> void:
	d.job = id
	jobs[id].claimed.append(d.id)
	d.state = "to_job"
	_walk(d, path)


func _step_move(d: Dictionary, dt: float) -> void:
	var speed := float(rules.delver.walk_speed)
	var target: Vector2i = d.path[0]
	var seg_len := maxf(1.0, Vector2(target).distance_to(d.from))
	d.move_t += dt * speed / seg_len
	if d.move_t >= 1.0:
		d.cell = target
		d.pos = Vector2(target)
		d.from = Vector2(target)
		d.path.pop_front()
		d.move_t = 0.0
		d.jump = false
		if d.path.is_empty():
			d.moving = false
			return
		_start_segment(d)
	else:
		d.pos = d.from.lerp(Vector2(target), d.move_t)


func _start_segment(d: Dictionary) -> void:
	var nxt: Vector2i = d.path[0]
	var dx: int = nxt.x - d.cell.x
	d.jump = absi(dx) == 2 or (dx != 0 and nxt.y != d.cell.y)
	if dx > 0:
		d.facing = "east"
	elif dx < 0:
		d.facing = "west"
	else:
		d.facing = "away"  # climbing a ladder


func _work_facing(d: Dictionary, j: Dictionary) -> String:
	## Face the wall being dug or the ladder/floor being built; face away only at machines
	## or when the work is straight above (G-043).
	if j.kind != "dig" and building_defs.has(j.get("what", "")):
		return "away"
	var dx: int = j.cell.x - d.cell.x
	if dx > 0:
		return "east"
	if dx < 0:
		return "west"
	return "away"


func _walk(d: Dictionary, path: Array) -> void:
	d.from = Vector2(d.cell)
	d.path = path
	d.move_t = 0.0
	d.moving = not path.is_empty()
	if d.moving:
		_start_segment(d)


const OPERATE_SHIFT := 30.0


func _other_work_waiting(d: Dictionary) -> bool:
	for id in jobs:
		var j: Dictionary = jobs[id]
		if id != d.job and not j.kind in AUTO_JOBS and j.claimed.is_empty() and not j.get("unreachable", false) \
				and not _build_waiting(j) and may_do(d, j):
			return true
	return false


func _find_work(d: Dictionary) -> void:
	## Highest priority first, then nearest; a Delver prefers work matching their skills (G-051).
	if jobs.is_empty():
		return
	var search := bfs(d.cell)
	var best_job := -1
	var best_cell := Vector2i.ZERO
	var best_score := INF
	for id in jobs:
		var j: Dictionary = jobs[id]
		if _build_waiting(j) or j.claimed.size() >= _max_workers(j) or not may_do(d, j) or id == d.get("left_job", -1):
			continue
		var s := _best_stand(search, j)
		if s.x < 0:
			continue
		var lvl: int = d.skills[_job_skill(j)].level if d.has("skills") and d.skills.has(_job_skill(j)) else 1
		var score: float = -int(j.priority) * 1000.0 + float(search.dist[s]) - lvl * 0.6
		if assigned_to(d, j):
			score -= 10000.0  # their own machine comes first
		if score < best_score:
			best_score = score
			best_job = id
			best_cell = s
	d.left_job = -1
	if best_job == -1:
		return
	_claim(d, best_job, path_to(search, best_cell))


func _best_stand(search: Dictionary, j: Dictionary) -> Vector2i:
	## Closest cell in this search from which the job can be worked, or (-1, -1).
	var best := Vector2i(-1, -1)
	var best_dist := 1 << 30
	for t in _job_cells(j):
		for oy in range(-2, 3):
			for ox in range(-1, 2):
				var s: Vector2i = t + Vector2i(ox, oy)
				if search.dist.has(s) and _can_work_from(s, j) and search.dist[s] < best_dist:
					best_dist = search.dist[s]
					best = s
	return best


func update_reachability() -> void:
	## G-045: judged on the planned map (queued digs count as dug, queued ladders as built),
	## from every Delver, so a job waiting on earlier work is not flagged.
	var real_m := materials
	var real_l := ladders
	var plan_m := materials.duplicate()
	var plan_l := ladders.duplicate()
	for j in jobs.values():
		if j.kind == "dig":
			plan_m[idx(j.cell)] = EMPTY
		elif j.kind == "build" and j.what == "ladder":
			plan_l[idx(j.cell)] = 1
			plan_m[idx(j.cell)] = EMPTY
	materials = plan_m
	ladders = plan_l
	_rebuild_nav()
	var searches: Array = []
	for d in delvers:
		searches.append(bfs(d.cell))
	for j in jobs.values():
		var ok := false
		for search in searches:
			if _best_stand(search, j).x >= 0:
				ok = true
				break
		j.unreachable = not ok
	materials = real_m
	ladders = real_l
	_nav_dirty = true


func _go_use(d: Dictionary, use: String) -> bool:
	var search := bfs(d.cell)
	for b in buildings.values():
		if b.built and b.on and building_def(b.type).get("use", "") == use and b.occupant == -1:
			for spot in building_cells(b):
				if spot.y == b.y and (search.dist.has(spot) or d.cell == spot):
					d.target_building = b.id
					d.use = use
					d.state = "to_use"
					_walk(d, path_to(search, spot))
					return true
	return false


func _go_to_bed(d: Dictionary, reason: String = "rest") -> bool:
	## G-036: nearest free reachable bed, otherwise sleep where you stand.
	if d.hidden or d.state == "collapsed":
		return false
	d.use = reason
	var search := bfs(d.cell)
	var best := -1
	var best_dist := 1 << 30
	for b in buildings.values():
		if b.type == "bed" and b.built and b.sleeper == -1 and not _bed_claimed(b.id):
			var spot := Vector2i(b.x, b.y)
			var dist: int = 0 if spot == d.cell else search.dist.get(spot, -1)
			if dist >= 0 and dist < best_dist:
				best_dist = dist
				best = b.id
	if best == -1:
		_sleep_here(d)
		return true
	d.target_building = best
	d.state = "to_bed"
	_walk(d, path_to(search, Vector2i(buildings[best].x, buildings[best].y)))
	return true


func _bed_claimed(id: int) -> bool:
	for d in delvers:
		if d.target_building == id and d.state == "to_bed":
			return true
	return false


func _sleep_here(d: Dictionary) -> void:
	d.state = "sleeping"
	d.in_bed = -1
	d.target_building = -1


func _wake(d: Dictionary) -> void:
	if d.state == "sleeping" or d.state == "to_bed":
		if d.in_bed != -1 and buildings.has(d.in_bed):
			buildings[d.in_bed].sleeper = -1
		d.in_bed = -1
		d.target_building = -1
		d.state = "idle"
		d.use = ""
		d.moving = false
		d.path = []


func _release(d: Dictionary) -> void:
	if d.job != -1 and jobs.has(d.job):
		jobs[d.job].workers.erase(d.id)
		jobs[d.job].claimed.erase(d.id)
	d.job = -1
	if d.state in ["to_job", "working"]:
		d.state = "idle"


# ---------------------------------------------------------------- save / load (G-054)

func to_save() -> Dictionary:
	var ds: Array = []
	for d in delvers:
		var c: Dictionary = d.duplicate(true)
		c.path = []
		c.moving = false
		c.pos = Vector2(c.cell)
		c.from = Vector2(c.cell)
		c.job = -1
		if c.state in ["to_job", "working", "to_use", "to_bed"]:
			c.state = "idle"
		if c.state == "using":
			c.state = "idle"
			c.hidden = false
		ds.append(c)
	var bs: Dictionary = buildings.duplicate(true)
	for b in bs.values():
		b.occupant = -1
		b.sleeper = -1
	var js: Dictionary = {}
	for id in jobs:
		if not jobs[id].kind in AUTO_JOBS:
			var j: Dictionary = jobs[id].duplicate(true)
			j.workers = []
			j.claimed = []
			js[id] = j
	return {"version": SAVE_VERSION, "saved_utc": Time.get_datetime_string_from_system(true),
		"seed": int(rules.world.seed), "width": width, "height": height,
		"materials": materials, "ladders": ladders, "springs": springs, "revealed": revealed,
		"buildings": bs, "jobs": js, "delvers": ds, "amounts": ledger.amounts.duplicate(),
		"next_id": _next_id, "game_time": game_time, "shift_number": shift_number,
		"shift_time": shift_time, "resting": resting, "events": events,
		"shift_start_amounts": _shift_start_amounts, "recruit_offer": recruit_offer,
		"research_done": research_done, "research_points": research_points, "active_research": active_research,
		"stats": stats, "goals_done": goals_done, "pools": pools}


func from_save(s: Dictionary) -> bool:
	var version := int(s.get("version", 0))
	if version < 1 or version > SAVE_VERSION or int(s.width) != width or int(s.height) != height:
		return false
	# v1 -> v2: research added (missing keys default to nothing researched).
	materials = s.materials
	ladders = s.ladders
	if s.has("revealed"):
		revealed = s.revealed
	else:
		revealed.fill(1)  # saves from before the fog: everything already seen
	springs = s.springs
	buildings = s.buildings
	jobs = s.jobs
	delvers = s.delvers
	for d in delvers:
		if d.state == "sleeping":
			d.in_bed = -1
	_next_id = int(s.next_id)
	game_time = float(s.game_time)
	shift_number = int(s.shift_number)
	shift_time = float(s.shift_time)
	resting = bool(s.resting)
	events = s.get("events", [])
	_shift_start_amounts = s.get("shift_start_amounts", {})
	recruit_offer = s.get("recruit_offer", [])
	research_done = s.get("research_done", [])
	research_points = s.get("research_points", {})
	active_research = s.get("active_research", "")
	stats = s.get("stats", {})
	goals_done = s.get("goals_done", [])
	pools = s.get("pools", [])
	building_at.fill(-1)
	for b in buildings.values():
		for c in building_cells(b):
			building_at[idx(c)] = b.id
	_recompute_capacity()
	for r in s.amounts:
		ledger.amounts[r] = float(s.amounts[r])
	_nav_dirty = true
	return true
