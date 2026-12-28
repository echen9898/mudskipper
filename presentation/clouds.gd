extends Node2D
## A few soft clouds drifting over the map with the wind (context section 36,
## item 18): puffs of overlapping translucent circles, each with a faint
## shadow on the sea below and ahead of it, wrapping round the map. Seeded,
## so a map always gets the same sky. Call setup() once, set_wind() as the
## wind changes.

const COUNT := 6
const SPEED := 9.0  # px per second at zoom 1
const BLOCK := Vector2(32, 18)  # as BoardView.BLOCK (no preload needed)
## the 8 compass steps, as Rules.DIRS (y down): N, NE, E, SE, S, SW, W, NW
const DIRS: Array[Vector2] = [Vector2(0, -1), Vector2(1, -1), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1), Vector2(-1, 1), Vector2(-1, 0), Vector2(-1, -1)]

var _area := Rect2()
var _clouds: Array = []  # [position, puffs: Array of [offset, radius]]
var _vel := Vector2.ZERO
var _goal := Vector2.ZERO


## Clouds over a map of `size` px (with a margin to drift in from), seeded.
func setup(size: Vector2, seed_value: int) -> void:
	_area = Rect2(-Vector2(200, 160), size + Vector2(400, 320))
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	z_index = 50
	for k in COUNT:
		var puffs: Array = []
		var n := rng.randi_range(5, 9)
		var w := rng.randf_range(60, 120)
		for j in n:
			puffs.append([Vector2(rng.randf_range(-w, w) * 0.5, rng.randf_range(-12, 8)), rng.randf_range(14, 30)])
		_clouds.append([_area.position + Vector2(rng.randf() * _area.size.x, rng.randf() * _area.size.y), puffs])


## The wind, from source w (0 = N): clouds turn to drift away from it.
func set_wind(w: int) -> void:
	_goal = -(DIRS[w % 8] * BLOCK).normalized() * SPEED


func _process(delta: float) -> void:
	_vel = _vel.lerp(_goal, minf(1.0, delta * 0.5))
	for c: Array in _clouds:
		c[0] += _vel * delta
		c[0].x = _area.position.x + fposmod(c[0].x - _area.position.x, _area.size.x)
		c[0].y = _area.position.y + fposmod(c[0].y - _area.position.y, _area.size.y)
	queue_redraw()


func _draw() -> void:
	for c: Array in _clouds:  # shadows first, offset down and to the side
		for p: Array in c[1]:
			draw_circle(c[0] + p[0] + Vector2(40, 70), p[1], Color(0.05, 0.1, 0.2, 0.07))
	for c: Array in _clouds:
		for p: Array in c[1]:
			draw_circle(c[0] + p[0] + Vector2(0, 4), p[1], Color(0.8, 0.85, 0.92, 0.22))
		for p: Array in c[1]:
			draw_circle(c[0] + p[0], p[1] * 0.9, Color(1, 1, 1, 0.26))
