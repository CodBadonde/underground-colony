extends Node2D
## One Delver on screen. Single-image sprites (G-028): movement feel comes from code
## (bounce, lean, squash); any work shows the shared smoke cloud.

const T := 256.0
const SINK := 51.0

var d: Dictionary
var sim: SimWorld
var sprite := Sprite2D.new()
var smoke := AnimatedSprite2D.new()
var tex := {}
var _t := randf() * 10.0
var _sfx := AudioStreamPlayer2D.new()
var _sfx_timer := 0.0
static var _clinks: Array = []
static var _knocks: Array = []
const SMOKE_JOBS := ["dig", "build", "deconstruct", "upgrade", "plant", "harvest", "operate"]
var _spread := 0.0
var bubble := Sprite2D.new()      # need icon over the head (Conor 2026-12-20)
var _bubble_need := ""
static var _need_tex := {}  # sideways nudge so Delvers sharing a tile don't hide each other


func setup(p_d: Dictionary, p_sim: SimWorld) -> void:
	d = p_d
	sim = p_sim
	for facing in ["towards", "away", "east", "west"]:
		tex[facing] = load("res://art/characters/%s_%s.png" % [d.kind, facing])
	sprite.centered = true
	add_child(sprite)
	var frames := SpriteFrames.new()
	frames.set_animation_speed("default", 8.0)
	for i in range(1, 6):
		frames.add_frame("default", load("res://art/smoke/smoke_%d.png" % i))
	smoke.sprite_frames = frames
	smoke.scale = Vector2(1.6, 1.6)
	smoke.position = Vector2(0, -150)
	smoke.visible = false
	add_child(smoke)
	if _clinks.is_empty():
		for i in range(1, 4):
			_clinks.append(load("res://audio/sfx/pick_clink_%d.wav" % i))
		for i in range(1, 3):
			_knocks.append(load("res://audio/sfx/hammer_knock_%d.wav" % i))
	_sfx.max_distance = 3000.0
	_sfx.volume_db = -8.0
	add_child(_sfx)
	if _need_tex.is_empty():
		for n in ["health", "toilet", "hunger", "hygiene", "energy"]:
			_need_tex[n] = load("res://art/needs/need_%s.png" % n)
	bubble.visible = false
	add_child(bubble)
	z_index = 5


func _process(dt: float) -> void:
	_t += dt
	visible = not d.hidden
	if not visible:
		return
	_update_bubble()
	var feet: Vector2 = Vector2(d.pos.x * T + T / 2.0, (d.pos.y + 1.0) * T + SINK)
	var tx: Texture2D = tex[d.facing] if tex.has(d.facing) else tex.towards
	var h := float(tx.get_height())
	sprite.texture = tx
	sprite.rotation = 0.0
	sprite.scale = Vector2.ONE
	var offset := Vector2(0, -h / 2.0)
	sprite.modulate = Color.WHITE
	if d.state == "sleeping":
		_draw_sleeping(feet)
		smoke.visible = false
		return
	if d.state == "collapsed":
		# Lying flat where they fell, tinted red until health recovers (G-049).
		smoke.visible = false
		sprite.texture = tex.towards
		sprite.rotation = PI / 2.0
		sprite.modulate = Color(1.0, 0.6, 0.6)
		position = feet
		sprite.position = Vector2(0, -float(tex.towards.get_width()) / 2.0)
		return
	if d.moving:
		var bounce := absf(sin(_t * 12.0))
		offset.y -= bounce * 16.0
		sprite.scale = Vector2(1.0 + 0.04 * (1.0 - bounce), 1.0 - 0.05 * (1.0 - bounce))
		if d.facing == "east":
			sprite.rotation = 0.07
		elif d.facing == "west":
			sprite.rotation = -0.07
		if d.jump:
			offset.y -= sin(d.move_t * PI) * 110.0
	elif d.state == "eating":
		sprite.texture = tex.towards
		offset.y -= absf(sin(_t * 6.0)) * 6.0  # chewing bob
	else:
		sprite.scale = Vector2(1.0, 1.0 + 0.012 * sin(_t * 2.5))  # idle breathing
	var working: bool = d.state == "working" and _job_kind() in SMOKE_JOBS
	_tick_sound(dt, working)
	smoke.visible = working
	if working and not smoke.is_playing():
		smoke.play()
	elif not working:
		smoke.stop()
	var want := 0.0 if d.moving else _share_offset()
	var at := _machine_x()
	if not is_nan(at):
		want = at - feet.x  # stand right in front of the machine being used (Conor 2026-12-20)
		sprite.texture = tex.away  # facing the machine
	_spread = lerpf(_spread, want, minf(1.0, dt * 6.0))
	position = feet + Vector2(_spread, 0)
	sprite.position = offset


func _update_bubble() -> void:
	## Shows the most pressing need (in Conor's priority order) once it reaches "soon".
	var need := ""
	if d.state != "sleeping":
		for n in sim.rules.needs.order:
			if d.needs[n] < float(sim.rules.needs[n].soon):
				need = n
				break
	if need != _bubble_need:
		_bubble_need = need
		bubble.visible = need != ""
		if need != "":
			bubble.texture = _need_tex[need]
			var s := 170.0 / float(bubble.texture.get_width())
			bubble.scale = Vector2(s, s)
		queue_redraw()
	if bubble.visible:
		bubble.position = Vector2(0, -520 - 8.0 * sin(_t * 3.0))
		queue_redraw()


func _draw() -> void:
	if bubble.visible:
		var p := bubble.position
		var urgent: bool = d.needs[_bubble_need] < float(sim.rules.needs[_bubble_need].urgent)
		draw_circle(p, 105, Color(0.95, 0.92, 0.85, 0.92) if not urgent else Color(1.0, 0.55, 0.5, 0.95))
		draw_circle(p + Vector2(-30, 105), 20, Color(0.95, 0.92, 0.85, 0.92))
		draw_circle(p + Vector2(-48, 140), 11, Color(0.95, 0.92, 0.85, 0.92))


func _machine_x() -> float:
	## Centre x of the machine this Delver is operating or using, or NAN.
	var bid := -1
	if d.state == "working" and _job_kind() == "operate":
		bid = sim.jobs[d.job].get("building", -1)
	elif d.state == "using":
		bid = d.target_building
	if bid == -1 or not sim.buildings.has(bid):
		return NAN
	var b: Dictionary = sim.buildings[bid]
	if absi(b.y - d.cell.y) > 0:
		return NAN  # only when standing on the machine's own floor
	return (b.x + b.w / 2.0) * T


func _job_kind() -> String:
	return String(sim.jobs[d.job].kind) if sim.jobs.has(d.job) else ""


func _share_offset() -> float:
	var same: Array = []
	for o in sim.delvers:
		if not o.moving and not o.hidden and o.state != "sleeping" and o.cell == d.cell:
			same.append(o)
	if same.size() < 2:
		return 0.0
	return (same.find(d) - (same.size() - 1) / 2.0) * 80.0


func _draw_sleeping(feet: Vector2) -> void:
	## Lying on the side, facing away (G-036). On a bed if they reached one.
	sprite.texture = tex.away
	sprite.rotation = -PI / 2.0
	var w := float(tex.away.get_width())
	if d.in_bed != -1 and sim.buildings.has(d.in_bed):
		var b: Dictionary = sim.buildings[d.in_bed]
		var def := sim.building_def("bed")
		var bed_tex: Texture2D = load("res://art/buildings/bed_idle.png")
		var bottom: float = (b.y + 1) * T + SINK
		var top: float = bottom - bed_tex.get_height()
		var cx: float = (b.x + b.w / 2.0) * T
		position = Vector2(cx, top + bed_tex.get_height() * float(def.get("sleep_offset", 0.4)))
		sprite.position = Vector2(0, -w / 2.0)
	else:
		position = feet
		sprite.position = Vector2(0, -w / 2.0)
	sprite.scale = Vector2(0.95, 0.95)


func _tick_sound(dt: float, working: bool) -> void:
	## Placeholder sounds (tools/make_sfx.py): pick clinks while digging, knocks while building.
	if not working or not sim.jobs.has(d.job):
		_sfx_timer = randf() * 0.3
		return
	_sfx_timer -= dt
	if _sfx_timer > 0.0:
		return
	var kind := _job_kind()
	if not kind in ["dig", "build", "deconstruct", "upgrade"]:
		return
	var digging: bool = kind == "dig"
	var pool: Array = _clinks if digging else _knocks
	_sfx.stream = pool[randi() % pool.size()]
	_sfx.pitch_scale = randf_range(0.92, 1.08)
	_sfx.play()
	_sfx_timer = randf_range(0.55, 0.75) if digging else randf_range(0.45, 0.6)
