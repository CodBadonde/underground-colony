extends Sprite2D
## Fog over undiscovered ground (Conor 2026-12-20). One pixel per cell, stretched to tile size;
## linear filtering gives the soft edge as Delvers reveal the area around them.

const T := 256.0

var sim: SimWorld
var _img: Image
var _tex: ImageTexture


func setup(p_sim: SimWorld) -> void:
	sim = p_sim
	centered = false
	scale = Vector2(T, T)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	z_index = 20
	_img = Image.create(sim.width, sim.height, false, Image.FORMAT_RGBA8)
	_refresh()
	_tex = ImageTexture.create_from_image(_img)
	texture = _tex
	sim.revealed_changed.connect(func():
		_refresh()
		_tex.update(_img))


func _refresh() -> void:
	var fog := Color(0.03, 0.025, 0.02, 1.0)
	for y in sim.height:
		for x in sim.width:
			_img.set_pixel(x, y, Color(0, 0, 0, 0) if sim.revealed[y * sim.width + x] == 1 else fog)
