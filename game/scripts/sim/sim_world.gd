class_name SimWorld
extends RefCounted
## The whole colony simulation for the first playtest.
## Pure simulation (D-012): no nodes, no textures. Views read this state and listen to signals.
## Grid: x right, y down. Cell (x, y). Material 0 = empty.

signal cell_changed(cell: Vector2i)
signal building_added(id: int)
signal building_changed(id: int)
signal building_removed(id: int)
signal job_added(id: int)
signal job_removed(id: int)
signal shift_phase_changed(resting: bool)

const EMPTY := 0
const FLOOR := 10          # built floor tile
const MOVE_UP := Vector2i(0, -1)

var rules: Dictionary
var building_defs: Dictionary
var width: int
var height: int
var materials: PackedByteArray     # material id per cell
var ladders: PackedByteArray       # 1 = built ladder
var building_at: PackedInt32Array  # building id per cell, -1 = none
var mat_by_id: Dictionary = {}     # id -> material key
var ledger := Ledger.new()

var buildings: Dictionary = {}     # id -> {id, type, x, y (bottom-left), w, h, built, occupant}
var jobs: Dictionary = {}          # id -> job dictionary
var delvers: Array = []            # Array of Dictionary
var _next_id := 1

var game_time := 0.0
var shift_number := 1
var shift_time := 0.0
var resting := false

var _nav_dirty := true
var _reach_timer := 0.0
var _standable := PackedByteArray()


# ---------------------------------------------------------------- setup

func setup(p_rules: Dictionary, p_buildings: Dictionary) -> void:
	rules = p_rules
	building_defs = p_buildings
	width = int(rules.world.width)
	height = int(rules.world.height)
	materials.resize(width * height)
	ladders.resize(width * height)
	building_at.resize(width * height)
	building_at.fill(-1)
	for key in rules.materials:
		mat_by_id[int(rules.materials[key].id)] = key
	ledger.setup(rules.resources, rules.start_inventory, rules.capacity, rules.basic_resources)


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


# ---------------------------------------------------------------- world generation

func generate(seed_value: int) -> void:
	## Seeded test world (G-017, G-038): mud everywhere, clustered copper and algae bodies,
	## a few small cavities, and a starting room with the elevator.
	var mud := int(rules.materials.mud.id)
	var copper := int(rules.materials.copper.id)
	var algae := int(rules.materials.algae.id)
	var n1 := FastNoiseLite.new()
	n1.seed = seed_value
	n1.frequency = 0.09
	var n2 := FastNoiseLite.new()
	n2.seed = seed_value + 7
	n2.frequency = 0.08
	var n3 := FastNoiseLite.new()
	n3.seed = seed_value + 13
	n3.frequency = 0.12
	for y in height:
		for x in width:
			var m := mud
			if n1.get_noise_2d(x, y) > 0.28:
				m = copper
			elif n2.get_noise_2d(x, y) > 0.38:
				m = algae
			if not is_border(Vector2i(x, y)) and n3.get_noise_2d(x, y) > 0.55 and y > 14:
				m = EMPTY
			materials[idx(Vector2i(x, y))] = m
	# Starting room: 16 wide x 5 high, floor below it.
	var rx := width / 2 - 8
	var ry := 8
	for y in range(ry, ry + 5):
		for x in range(rx, rx + 16):
			materials[idx(Vector2i(x, y))] = EMPTY
	for x in range(rx - 1, rx + 17):
		materials[idx(Vector2i(x, ry + 5))] = copper
	# Guaranteed nearby algae (right wall) and copper (left wall) so the first loop is possible.
	for y in range(ry + 1, ry + 5):
		materials[idx(Vector2i(rx + 16, y))] = algae
		materials[idx(Vector2i(rx + 17, y))] = algae
		materials[idx(Vector2i(rx - 1, y))] = copper
	_nav_dirty = true
	var floor_y := ry + 4
	add_building("elevator", Vector2i(rx + 1, floor_y), true)
	add_delver("Miner", "miner", Vector2i(rx + 5, floor_y))
	add_delver("Builder", "builder", Vector2i(rx + 6, floor_y))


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
	## Moves: walk left/right, jump a one-tile gap, jump up or hop down one tile, climb ladders.
	## No falling (G-023, G-030, G-041).
	var out: Array = []
	for dx in [-1, 1]:
		var side := c + Vector2i(dx, 0)
		if _st(side):
			out.append(side)
			continue
		if _st(side + MOVE_UP) and not is_solid(c + MOVE_UP * 2):
			out.append(side + MOVE_UP)  # jump up one tile (needs room above our head)
			continue
		if not is_solid(side) and not is_solid(side + MOVE_UP):
			var down := side + Vector2i.DOWN
			if _st(down):
				out.append(down)  # hop down one tile (the reverse of the jump up)
				continue
			var far := c + Vector2i(dx * 2, 0)
			if _st(far) and not has_ladder(side):
				out.append(far)  # jump a one-tile gap
	if has_ladder(c) and _st(c + MOVE_UP):
		out.append(c + MOVE_UP)
	if has_ladder(c + Vector2i.DOWN):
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

func add_delver(dname: String, kind: String, cell: Vector2i) -> void:
	delvers.append({
		"id": _new_id(), "name": dname, "kind": kind,
		"cell": cell, "pos": Vector2(cell), "path": [], "from": Vector2(cell),
		"state": "idle", "job": -1, "facing": "towards", "moving": false, "jump": false,
		"move_t": 0.0, "toilet_need": randf_range(30.0, 90.0), "target_building": -1,
		"busy_time": 0.0, "think": 0.0, "hidden": false, "in_bed": -1,
	})


func delver_at(c: Vector2i) -> bool:
	for d in delvers:
		if d.cell == c and not d.hidden:
			return true
	return false


func _new_id() -> int:
	_next_id += 1
	return _next_id


# ---------------------------------------------------------------- buildings

func building_def(type: String) -> Dictionary:
	return building_defs[type]


func can_place_building(type: String, bl: Vector2i) -> String:
	## bl = bottom-left cell. Returns "" if OK, else a reason (G-026).
	## Natural ground inside the footprint is fine: it is dug out before building (G-042).
	var fp: Array = building_def(type).footprint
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


func add_building(type: String, bl: Vector2i, built: bool) -> int:
	var fp: Array = building_def(type).footprint
	var id := _new_id()
	buildings[id] = {"id": id, "type": type, "x": bl.x, "y": bl.y, "w": int(fp[0]), "h": int(fp[1]),
		"built": built, "occupant": -1, "sleeper": -1}
	for dy in int(fp[1]):
		for dx in int(fp[0]):
			building_at[idx(bl + Vector2i(dx, -dy))] = id
	building_added.emit(id)
	return id


func remove_building(id: int) -> void:
	var b: Dictionary = buildings[id]
	for dy in b.h:
		for dx in b.w:
			building_at[idx(Vector2i(b.x + dx, b.y - dy))] = -1
	buildings.erase(id)
	building_removed.emit(id)


func building_cells(b: Dictionary) -> Array:
	var out: Array = []
	for dy in b.h:
		for dx in b.w:
			out.append(Vector2i(b.x + dx, b.y - dy))
	return out


# ---------------------------------------------------------------- jobs

func queue_dig(c: Vector2i) -> String:
	if not in_bounds(c) or not is_solid(c):
		return "Nothing to dig"
	if is_border(c):
		return "Edge of the world"
	if _dig_job_on(c) != -1:
		return "Already queued"
	var t := _dig_time(c)
	_add_job({"kind": "dig", "cell": c, "time": t, "progress": 0.0, "paid": {}})
	return ""


func queue_build(kind: String, c: Vector2i) -> String:
	## kind: "ladder", "floor", or a building type. c = target cell (bottom-left for buildings).
	if not in_bounds(c) or is_border(c):
		return "Can't build there"
	var cost: Dictionary
	var t: float
	var cells: Array = [c]
	if kind == "ladder" or kind == "floor":
		if not _free_to_build(c):
			return "Space is taken"
		var r: Dictionary = rules.ladder if kind == "ladder" else rules.built_floor
		cost = r.cost
		t = float(r.build_time)
	else:
		var why := can_place_building(kind, c)
		if why != "":
			return why
		cells = _footprint(kind, c)
		cost = building_def(kind).cost
		t = float(building_def(kind).build_time)
	if not ledger.can_afford(cost):
		return "Not enough materials"
	var paid := ledger.pay(cost)  # reserved now so nothing is double-spent (G-008)
	for cell in cells:
		if is_solid(cell) and _dig_job_on(cell) == -1:
			queue_dig(cell)  # natural ground in the way is dug out first (G-042)
	var job := {"kind": "build", "what": kind, "cell": c, "time": t, "progress": 0.0, "paid": paid, "building": -1}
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
		if _job_on(Vector2i(b.x, b.y)) != -1:
			return "Already queued"
		_add_job({"kind": "deconstruct", "what": b.type, "cell": Vector2i(b.x, b.y), "time": 2.0,
			"progress": 0.0, "paid": {}, "building": b_id})
		return ""
	if has_ladder(c) and _job_on(c) == -1:
		_add_job({"kind": "deconstruct", "what": "ladder", "cell": c, "time": 1.0, "progress": 0.0, "paid": {}})
		return ""
	return "Nothing to remove"


func cancel_at(c: Vector2i) -> bool:
	## Cancels every queued job touching this cell and refunds what it reserved.
	var any := false
	for id in jobs.keys():
		var j: Dictionary = jobs[id]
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


func _footprint(type: String, bl: Vector2i) -> Array:
	var fp: Array = building_def(type).footprint
	var out: Array = []
	for dy in int(fp[1]):
		for dx in int(fp[0]):
			out.append(bl + Vector2i(dx, -dy))
	return out


func _job_cells(j: Dictionary) -> Array:
	if j.kind != "dig" and j.what in building_defs:
		return _footprint(j.what, j.cell)
	return [j.cell]


func _job_on(c: Vector2i) -> int:
	for id in jobs:
		if _job_cells(jobs[id]).has(c):
			return id
	return -1


func _dig_time(c: Vector2i) -> float:
	var m := material(c)
	if m == FLOOR:
		return float(rules.built_floor.dig_time)
	return float(rules.materials[mat_by_id[m]].dig_time)


func _add_job(j: Dictionary) -> void:
	j.id = _new_id()
	j.workers = []
	j.blocked = false
	jobs[j.id] = j
	job_added.emit(j.id)


func _remove_job(id: int) -> void:
	for d in delvers:
		if d.job == id:
			_release(d)
	jobs.erase(id)
	job_removed.emit(id)


func _job_blocked(j: Dictionary) -> bool:
	## Safety (G-033, G-034): don't remove a floor someone stands on; don't fill a cell someone is in.
	if j.kind == "dig":
		return delver_at(j.cell + MOVE_UP)
	if j.kind == "build" and j.what == "floor":
		return delver_at(j.cell) or delver_at(j.cell + Vector2i.DOWN)  # feet or head in the cell
	return false


func _can_work_from(stand: Vector2i, j: Dictionary) -> bool:
	var reach := int(rules.delver.reach)
	for t in _job_cells(j):
		if absi(stand.x - t.x) <= reach and absi(stand.y - t.y) <= reach:
			if j.kind == "dig" and stand == t + MOVE_UP:
				continue  # never dig the tile you stand on
			if j.kind == "build" and j.what == "floor" and (stand == t or stand == t + Vector2i.DOWN):
				continue  # never build a floor where your feet or head are
			return true
	return false


func unreachable_jobs() -> Array:
	return jobs.values().filter(func(j): return j.get("unreachable", false))


func _complete_job(j: Dictionary) -> void:
	var c: Vector2i = j.cell
	match j.kind:
		"dig":
			var m := material(c)
			if m == FLOOR:
				ledger.add_all(rules.built_floor.yields)
			elif mat_by_id.has(m):
				ledger.add_all(rules.materials[mat_by_id[m]].yields)
			set_material(c, EMPTY)
		"build":
			if j.what == "ladder":
				ladders[idx(c)] = 1
				_nav_dirty = true
				cell_changed.emit(c)
			elif j.what == "floor":
				set_material(c, FLOOR)
			else:
				buildings[j.building].built = true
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
	_remove_job(j.id)
	_rescue_stuck()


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


# ---------------------------------------------------------------- tick

func tick(dt: float) -> void:
	game_time += dt
	_reach_timer -= dt
	if _reach_timer <= 0.0:
		_reach_timer = 1.0
		update_reachability()
	_tick_shift(dt)
	_tick_buildings(dt)
	ledger.consume("oxygen", float(rules.delver.oxygen_use) * delvers.size() * dt)
	for d in delvers:
		_tick_delver(d, dt)
	for id in jobs.keys():
		if jobs.has(id):
			var j: Dictionary = jobs[id]
			j.blocked = _job_blocked(j) or _build_waiting(j)
			if j.blocked or j.workers.is_empty():
				continue
			j.progress += dt * j.workers.size()  # several Delvers on one job = faster (G-025)
			if j.progress >= j.time:
				_complete_job(j)


func _tick_shift(dt: float) -> void:
	shift_time += dt
	var length := float(rules.shift.length)
	var rest := float(rules.shift.rest)
	if not resting and shift_time >= length - rest:
		resting = true
		for d in delvers:
			_release(d)
			_go_to_bed(d)
		shift_phase_changed.emit(true)
	elif shift_time >= length:
		shift_time = 0.0
		shift_number += 1
		resting = false
		for d in delvers:
			_wake(d)
		shift_phase_changed.emit(false)


func _tick_buildings(dt: float) -> void:
	for b in buildings.values():
		if not b.built:
			continue
		var def: Dictionary = building_def(b.type)
		if def.has("produces"):
			var ok := true
			for r in def.get("consumes", {}):
				if ledger.get_amount(r) < float(def.consumes[r]) * dt:
					ok = false
			b.active = ok
			if ok:
				for r in def.get("consumes", {}):
					ledger.consume(r, float(def.consumes[r]) * dt)
				for r in def.produces:
					ledger.add(r, float(def.produces[r]) * dt)


func _tick_delver(d: Dictionary, dt: float) -> void:
	if d.moving:
		_step_move(d, dt)
		return
	match d.state:
		"idle":
			d.facing = "towards"
			if resting:
				_go_to_bed(d)  # missed the start of rest (e.g. was on the toilet): rest now
				return
			d.toilet_need -= dt
			d.think -= dt
			if d.think > 0.0:
				return
			d.think = 0.5
			if d.toilet_need <= 0.0 and _go_to_toilet(d):
				return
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
		"to_toilet":
			var b: Dictionary = buildings.get(d.target_building, {})
			if b.is_empty() or b.occupant != -1:
				_release(d)
			else:
				b.occupant = d.id
				d.hidden = true
				d.busy_time = float(rules.delver.toilet_time)
				d.state = "on_toilet"
				building_changed.emit(b.id)
		"on_toilet":
			d.busy_time -= dt
			if d.busy_time <= 0.0:
				var b: Dictionary = buildings.get(d.target_building, {})
				if not b.is_empty():
					b.occupant = -1
					building_changed.emit(b.id)
				d.hidden = false
				d.toilet_need = float(rules.delver.toilet_interval) * randf_range(0.8, 1.2)
				d.target_building = -1
				d.state = "idle"
		"to_bed":
			var b: Dictionary = buildings.get(d.target_building, {})
			if b.is_empty() or (b.sleeper != -1 and b.sleeper != d.id):
				_sleep_here(d)
			else:
				b.sleeper = d.id
				d.in_bed = b.id
				d.state = "sleeping"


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
	## or when the work is straight above.
	if j.kind != "dig" and j.what in building_defs:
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


func _find_work(d: Dictionary) -> void:
	if jobs.is_empty():
		return
	var search := bfs(d.cell)
	var best_job := -1
	var best_cell := Vector2i.ZERO
	var best_dist := 1 << 30
	for id in jobs:
		var j: Dictionary = jobs[id]
		if _build_waiting(j):
			continue
		var s := _best_stand(search, j)
		if s.x >= 0 and search.dist[s] < best_dist:
			best_dist = search.dist[s]
			best_job = id
			best_cell = s
	if best_job == -1:
		return
	d.job = best_job
	d.state = "to_job"
	_walk(d, path_to(search, best_cell))


func _best_stand(search: Dictionary, j: Dictionary) -> Vector2i:
	## Closest cell in this search from which the job can be worked, or (-1, -1).
	var reach := int(rules.delver.reach)
	var best := Vector2i(-1, -1)
	var best_dist := 1 << 30
	for t in _job_cells(j):
		for oy in range(-reach, reach + 1):
			for ox in range(-reach, reach + 1):
				var s: Vector2i = t + Vector2i(ox, oy)
				if search.dist.has(s) and _can_work_from(s, j) and search.dist[s] < best_dist:
					best_dist = search.dist[s]
					best = s
	return best


func update_reachability() -> void:
	## G-032 alert, checked against the *planned* map: queued digs count as dug and queued
	## ladders as built, so a job that will be reachable once earlier work is done is not flagged.
	## Checked from every Delver, busy or not, so the flags never go stale.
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


func _go_to_toilet(d: Dictionary) -> bool:
	var search := bfs(d.cell)
	for b in buildings.values():
		if b.type == "toilet" and b.built and b.occupant == -1:
			var spot := Vector2i(b.x, b.y)
			if search.dist.has(spot) or d.cell == spot:
				d.target_building = b.id
				d.state = "to_toilet"
				_walk(d, path_to(search, spot))
				return true
	return false


func _go_to_bed(d: Dictionary) -> void:
	## G-036: nearest free reachable bed, otherwise sleep where you stand.
	if d.hidden:
		return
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
		return
	d.target_building = best
	d.state = "to_bed"
	_walk(d, path_to(search, Vector2i(buildings[best].x, buildings[best].y)))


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
		d.moving = false
		d.path = []


func _release(d: Dictionary) -> void:
	if d.job != -1 and jobs.has(d.job):
		jobs[d.job].workers.erase(d.id)
	d.job = -1
	if d.state in ["to_job", "working"]:
		d.state = "idle"
