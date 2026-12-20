extends TileMapLayer
## Draws the terrain grid with the 47-blob sheets (G-037: every solid tile joins every other).

const T := 256
const FLOOR_SOURCE := 100

var sim: SimWorld
var _layout: Dictionary   # mask string -> Vector2i atlas coords
var overlay := TileMapLayer.new()
var mud_id := 1


func setup(p_sim: SimWorld, rules: Dictionary, layout: Dictionary) -> void:
	sim = p_sim
	for m in layout.masks:
		_layout[m] = Vector2i(int(layout.masks[m][0]), int(layout.masks[m][1]))
	var ts := TileSet.new()
	ts.tile_size = Vector2i(T, T)
	for key in rules.materials:
		var src := TileSetAtlasSource.new()
		src.texture = load("res://art/tiles/%s.png" % key)
		src.texture_region_size = Vector2i(T, T)
		for coords in _layout.values():
			src.create_tile(coords)
		ts.add_source(src, int(rules.materials[key].id))
	var floor_src := TileSetAtlasSource.new()
	floor_src.texture = load("res://art/buildings/floor_built.png")
	floor_src.texture_region_size = Vector2i(T, T)
	floor_src.create_tile(Vector2i.ZERO)
	ts.add_source(floor_src, FLOOR_SOURCE)
	tile_set = ts
	mud_id = int(rules.materials.mud.id)
	overlay.tile_set = ts
	add_child(overlay)
	for y in sim.height:
		for x in sim.width:
			_paint(Vector2i(x, y))
	sim.cell_changed.connect(_on_cell_changed)


func _on_cell_changed(c: Vector2i) -> void:
	for oy in range(-1, 2):
		for ox in range(-1, 2):
			var n := c + Vector2i(ox, oy)
			if sim.in_bounds(n):
				_paint(n)


func _mask(c: Vector2i, same: Callable) -> Vector2i:
	var n: bool = same.call(c + Vector2i(0, -1))
	var e: bool = same.call(c + Vector2i(1, 0))
	var s: bool = same.call(c + Vector2i(0, 1))
	var w: bool = same.call(c + Vector2i(-1, 0))
	var ne: bool = n and e and same.call(c + Vector2i(1, -1))
	var se: bool = s and e and same.call(c + Vector2i(1, 1))
	var sw: bool = s and w and same.call(c + Vector2i(-1, 1))
	var nw: bool = n and w and same.call(c + Vector2i(-1, -1))
	var key := ""
	for b in [n, ne, e, se, s, sw, w, nw]:
		key += "1" if b else "0"
	return _layout.get(key, Vector2i(6, 5))


func _paint(c: Vector2i) -> void:
	## Two layers (Conor 2026-12-20: soften hard edges between materials): this base layer draws
	## every solid cell as mud joined to all solid neighbours; the overlay draws each other
	## material shaped only by its own kind, so its rounded rim sits on the mud between them.
	var m := sim.material(c)
	overlay.erase_cell(c)
	if m == SimWorld.EMPTY:
		erase_cell(c)
		return
	if m == SimWorld.FLOOR:
		set_cell(c, FLOOR_SOURCE, Vector2i.ZERO)
		return
	set_cell(c, mud_id, _mask(c, sim.is_solid))
	if m != mud_id:
		overlay.set_cell(c, m, _mask(c, func(o: Vector2i) -> bool: return sim.material(o) == m))
