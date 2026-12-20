extends Camera2D
## Touch camera: one finger drags, two fingers pinch-zoom, a short tap is an action.
## Mouse (desktop testing): drag to pan, wheel to zoom, click to tap.
## Zoomed fully out shows about 10 tiles vertically (D-003).

signal tapped(world_pos: Vector2)

const T := 256.0
const TILES_HIGH_MIN_ZOOM := 20.0   # Conor 2026-12-20 (was 10, D-003)
const MAX_ZOOM_IN := 2.5
const TAP_SLOP := 18.0

var world_size := Vector2.ZERO
var _touches := {}          # index -> position
var _press_pos := {}        # index -> where the finger went down
var _dragged := false
var _pinch_start_dist := 0.0
var _pinch_start_zoom := 1.0


func setup(p_world_size: Vector2, start: Vector2) -> void:
	world_size = p_world_size
	position = start
	zoom = Vector2.ONE * _min_zoom()
	get_viewport().size_changed.connect(_clamp)
	_clamp()


func _min_zoom() -> float:
	return get_viewport_rect().size.y / (TILES_HIGH_MIN_ZOOM * T)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			_touches[event.index] = event.position
			_press_pos[event.index] = event.position
			if _touches.size() == 1:
				_dragged = false
			elif _touches.size() == 2:
				_dragged = true
				_pinch_start_dist = _pinch_distance()
				_pinch_start_zoom = zoom.x
		else:
			if _touches.size() == 1 and not _dragged:
				tapped.emit(get_canvas_transform().affine_inverse() * event.position)
			_touches.erase(event.index)
			_press_pos.erase(event.index)
	elif event is InputEventScreenDrag:
		var prev: Vector2 = _touches.get(event.index, event.position)
		_touches[event.index] = event.position
		if _touches.size() == 1:
			if not _dragged and event.position.distance_to(_press_pos.get(event.index, event.position)) < TAP_SLOP:
				return
			_dragged = true
			position -= (event.position - prev) / zoom.x
			_clamp()
		elif _touches.size() == 2 and _pinch_start_dist > 0.0:
			_set_zoom(_pinch_start_zoom * _pinch_distance() / _pinch_start_dist)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_set_zoom(zoom.x * 1.1)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_set_zoom(zoom.x / 1.1)


func _pinch_distance() -> float:
	var pts := _touches.values()
	return (pts[0] as Vector2).distance_to(pts[1])


func _set_zoom(z: float) -> void:
	z = clampf(z, _min_zoom(), _min_zoom() * MAX_ZOOM_IN)
	zoom = Vector2(z, z)
	_clamp()


func _clamp() -> void:
	if zoom.x < _min_zoom():
		zoom = Vector2.ONE * _min_zoom()
	var half := get_viewport_rect().size / zoom.x / 2.0
	position.x = clampf(position.x, half.x, maxf(half.x, world_size.x - half.x))
	position.y = clampf(position.y, half.y, maxf(half.y, world_size.y - half.y))


func focus(world_pos: Vector2) -> void:
	position = world_pos
	_clamp()
