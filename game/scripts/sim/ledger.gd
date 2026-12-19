class_name Ledger
extends RefCounted
## Central colony inventory (G-007). One authoritative amount per resource.
## Pure simulation: no nodes, no rendering.

var amounts: Dictionary = {}     # resource -> float
var capacity: Dictionary = {}    # resource -> float (missing = unlimited)
var basic: Array = []            # resources that count as "basic" (dirt/stone), G-035
var base_capacity: Dictionary = {}
# Rates (G-047, design §5): production and consumption per game minute, sampled every few seconds.
var made_per_min: Dictionary = {}
var used_per_min: Dictionary = {}
var _made: Dictionary = {}
var _used: Dictionary = {}
var _window := 0.0


func setup(resources: Array, start: Dictionary, caps: Dictionary, basic_resources: Array) -> void:
	for r in resources:
		amounts[r] = float(start.get(r, 0.0))
	for r in caps:
		capacity[r] = float(caps[r])
	base_capacity = capacity.duplicate()
	basic = basic_resources.duplicate()


func set_extra_capacity(extra: Dictionary) -> void:
	## Capacity = base + storage buildings. Amounts above a lowered capacity are cut.
	capacity = base_capacity.duplicate()
	for r in extra:
		capacity[r] = capacity.get(r, 0.0) + float(extra[r])
	for r in capacity:
		amounts[r] = minf(get_amount(r), capacity[r])


func space(res: String) -> float:
	return capacity.get(res, INF) - get_amount(res)


func net_per_min(res: String) -> float:
	return made_per_min.get(res, 0.0) - used_per_min.get(res, 0.0)


func minutes_left(res: String) -> float:
	## Estimated game minutes until empty at the current net rate, or INF if not falling.
	var net := net_per_min(res)
	return get_amount(res) / -net if net < -0.001 else INF


func tick_rates(dt: float, every := 5.0) -> void:
	_window += dt
	if _window < every:
		return
	for r in amounts:
		var made: float = _made.get(r, 0.0) / _window * 60.0
		var used: float = _used.get(r, 0.0) / _window * 60.0
		made_per_min[r] = lerpf(made_per_min.get(r, made), made, 0.6)
		used_per_min[r] = lerpf(used_per_min.get(r, used), used, 0.6)
	_made.clear()
	_used.clear()
	_window = 0.0


func get_amount(res: String) -> float:
	return amounts.get(res, 0.0)


func add(res: String, qty: float, track := false) -> float:
	## Adds up to capacity. Returns the amount actually added. track = count it in the rates.
	var cur: float = amounts.get(res, 0.0)
	var cap: float = capacity.get(res, INF)
	var new_amt: float = clampf(cur + qty, 0.0, cap)
	amounts[res] = new_amt
	if track:
		_made[res] = _made.get(res, 0.0) + (new_amt - cur)
	return new_amt - cur


func add_all(d: Dictionary, track := false) -> void:
	for r in d:
		add(r, float(d[r]), track)


func can_afford(cost: Dictionary) -> bool:
	var basic_total := 0.0
	for r in basic:
		basic_total += get_amount(r)
	for r in cost:
		if r == "basic":
			if basic_total < float(cost[r]):
				return false
		elif get_amount(r) < float(cost[r]):
			return false
	return true


func pay(cost: Dictionary) -> Dictionary:
	## Deducts a cost. "basic" is paid from dirt first, then stone.
	## Returns exactly what was taken, so it can be refunded.
	var taken := {}
	if not can_afford(cost):
		return {}
	for r in cost:
		if r == "basic":
			var left := float(cost[r])
			for b in basic:
				var use := minf(left, get_amount(b))
				if use > 0.0:
					amounts[b] = get_amount(b) - use
					taken[b] = taken.get(b, 0.0) + use
					left -= use
		else:
			amounts[r] = get_amount(r) - float(cost[r])
			taken[r] = taken.get(r, 0.0) + float(cost[r])
	return taken


func consume(res: String, qty: float, track := true) -> float:
	## Takes up to qty, never below zero. Returns the amount taken.
	var cur := get_amount(res)
	var use := minf(cur, qty)
	amounts[res] = cur - use
	if track:
		_used[res] = _used.get(res, 0.0) + use
	return use
