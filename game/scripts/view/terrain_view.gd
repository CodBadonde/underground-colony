extends TileMapLayer
## Draws the terrain grid with the 47-blob sheets (G-037: every solid tile joins every other).

const T := 256
const FLOOR_SOURCE := 100

var sim: SimWorld
var _layout: Dictionary   # mask string -> Vector2i atlas coords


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


func _paint(c: Vector2i) -> void:
	var m := sim.material(c)
	if m == SimWorld.EMPTY:
		erase_cell(c)
		return
	if m == SimWorld.FLOOR:
		set_cell(c, FLOOR_SOURCE, Vector2i.ZERO)
		return
	var n := sim.is_solid(c + Vector2i(0, -1))
	var e := sim.is_solid(c + Vector2i(1, 0))
	var s := sim.is_solid(c + Vector2i(0, 1))
	var w := sim.is_solid(c + Vector2i(-1, 0))
	var ne := n and e and sim.is_solid(c + Vector2i(1, -1))
	var se := s and e and sim.is_solid(c + Vector2i(1, 1))
	var sw := s and w and sim.is_solid(c + Vector2i(-1, 1))
	var nw := n and w and sim.is_solid(c + Vector2i(-1, -1))
	var key := ""
	for b in [n, ne, e, se, s, sw, w, nw]:
		key += "1" if b else "0"
	set_cell(c, m, _layout.get(key, Vector2i(6, 5)))
