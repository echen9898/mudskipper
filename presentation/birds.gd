extends Node2D
## Now and then a loose flock of small birds crossing the view (context
## section 39 F): dark flapping V silhouettes, faint but noticeable, three to
## seven to a flock, flapping in bursts and gliding between. Flocks start just
## outside whatever part of the map is on screen, so they are seen wherever
## the camera is; the timing, headings and flock shapes are seeded. The clouds
## add one of these as a child (clouds.gd), so it draws over them.

const COLOUR := Color(0.12, 0.14, 0.2, 0.6)
const WAIT := Vector2(18, 40)  # seconds between flocks
const SPEED := Vector2(28, 40)  # px per second at zoom 1
const SPAN := Vector2(3.0, 4.5)  # half a wingspan, px
const FLAP := 10.0  # wingbeat, radians per second
const MARGIN := 40.0  # px outside the view where a flock starts and ends

var _rng := RandomNumberGenerator.new()
var _wait := 1.5  # the first flock soon (once the camera has settled), already in view
var _first := true
var _flocks: Array = []  # [position, velocity, seconds left, birds: Array of [offset, span, phase]]
var _t := 0.0


## Seed the flocks.
func setup(seed_value: int) -> void:
	_rng.seed = seed_value


## The part of the map on screen, in this node's space.
func _view() -> Rect2:
	var to_screen := get_viewport().get_canvas_transform() * get_global_transform()
	return to_screen.affine_inverse() * get_viewport_rect()


## A new flock crossing `view`: from just outside one side to past the
## other, or (the first one) starting part of the way across.
func _spawn(view: Rect2, inside: bool) -> void:
	var dir := Vector2.from_angle(_rng.randf() * TAU)
	var reach := view.size.length() * 0.5 + MARGIN
	var side := dir.orthogonal() * _rng.randf_range(-0.3, 0.3) * view.size.length() * (0.5 if inside else 1.0)
	var start := view.get_center() + side - dir * (reach * (0.3 if inside else 1.0))
	var speed := _rng.randf_range(SPEED.x, SPEED.y)
	var birds: Array = []
	for i in _rng.randi_range(3, 7):  # a loose V: each one back and out from the leader
		var rank := (i + 1) / 2
		var out := (rank if i % 2 == 1 else -rank) * 7.0
		var off := -dir * rank * 9.0 + dir.orthogonal() * out + Vector2(_rng.randf_range(-3, 3), _rng.randf_range(-3, 3))
		birds.append([off, _rng.randf_range(SPAN.x, SPAN.y), _rng.randf() * TAU])
	_flocks.append([start, dir * speed, (reach * 2.0 + 40.0) / speed, birds])


func _process(delta: float) -> void:
	_t += delta
	_wait -= delta
	if _wait <= 0.0:
		_spawn(_view(), _first)
		_first = false
		_wait = _rng.randf_range(WAIT.x, WAIT.y)
	for f: Array in _flocks:
		f[0] += f[1] * delta
		f[2] -= delta
	_flocks = _flocks.filter(func(f: Array) -> bool: return f[2] > 0.0)
	queue_redraw()


func _draw() -> void:
	for f: Array in _flocks:
		for b: Array in f[3]:
			var phase: float = _t * FLAP + b[2]
			# bursts of flapping, then a glide with the wings a little raised
			var flapping := fposmod(_t * 0.5 + b[2], 2.0) < 1.2
			var lift: float = (sin(phase) if flapping else 0.35) * b[1] * 0.7
			var at: Vector2 = (f[0] + b[0] + Vector2(0, sin(_t * 1.3 + b[2]))).round()
			var s: float = b[1]
			draw_polyline(PackedVector2Array([at + Vector2(-s, -lift), at + Vector2(-s * 0.45, -lift * 0.3 - 1.0), at, at + Vector2(s * 0.45, -lift * 0.3 - 1.0), at + Vector2(s, -lift)]), COLOUR, 1.0)
