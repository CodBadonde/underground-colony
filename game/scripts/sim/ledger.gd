class_name Ledger
extends RefCounted
## Central colony inventory (G-007). One authoritative amount per resource.
## Pure simulation: no nodes, no rendering.

var amounts: Dictionary = {}     # resource -> float
var capacity: Dictionary = {}    # resource -> float (missing = unlimited)
var basic: Array = []            # resources that count as "basic" (dirt/stone), G-035


func setup(resources: Array, start: Dictionary, caps: Dictionary, basic_resources: Array) -> void:
	for r in resources:
		amounts[r] = float(start.get(r, 0.0))
	for r in caps:
		capacity[r] = float(caps[r])
	basic = basic_resources.duplicate()


func get_amount(res: String) -> float:
	return amounts.get(res, 0.0)


func add(res: String, qty: float) -> float:
	## Adds up to capacity. Returns the amount actually added.
	var cur: float = amounts.get(res, 0.0)
	var cap: float = capacity.get(res, INF)
	var new_amt: float = clampf(cur + qty, 0.0, cap)
	amounts[res] = new_amt
	return new_amt - cur


func add_all(d: Dictionary) -> void:
	for r in d:
		add(r, float(d[r]))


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


func consume(res: String, qty: float) -> float:
	## Takes up to qty, never below zero. Returns the amount taken.
	var cur := get_amount(res)
	var use := minf(cur, qty)
	amounts[res] = cur - use
	return use
