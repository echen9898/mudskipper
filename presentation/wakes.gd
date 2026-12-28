extends Node2D
## Wakes under gliding boats (context section 33, decided; night run item
## 23): foam specks snapped to the art's 2 px grid, laid on the overlay
## (above the water, under land and boats). Strength follows the blocks the
## move covers: 1 (a beat) bow spray only; 2 to 3 a short V; 4 or more
## (spinnaker) a long V with a centre trail. Specks drift apart and fade over
## about 2 s, so the trail lingers after the glide.
##
## Each frame call track(j, at, blocks) per boat with its drawn position.

const LIFE := 2.0
var _last := {}  # boat -> last position
var _bits: Array = []  # [pos, vel, age, life]
var _rng := RandomNumberGenerator.new()


func track(j: int, at: Vector2, blocks: int) -> void:
	var prev: Vector2 = _last.get(j, at)
	_last[j] = at
	var step := at - prev
	if step.length() < 0.3:
		return
	var dir := step.normalized()
	var side := dir.orthogonal()
	var stern := at - dir * 8.0
	if blocks <= 1:  # beating: spray at the bow, no trail
		if _rng.randf() < 0.5:
			_bits.append([at + dir * 10.0 + side * _rng.randf_range(-4, 4), (side * _rng.randf_range(-12, 12) - dir * 6.0), 0.0, 0.5])
		return
	var spread := 10.0 if blocks <= 3 else 16.0
	var life := LIFE * (0.6 if blocks <= 3 else 1.0)
	for s: float in [-1.0, 1.0]:
		_bits.append([stern + side * s * 3.0, side * s * spread - dir * 4.0, 0.0, life])
	if blocks >= 4:
		_bits.append([stern, -dir * 3.0, 0.0, life])


## Forgets every trail: the view swung (section 39, J), so the old
## positions are in another frame.
func clear() -> void:
	_last.clear()
	_bits.clear()


func _process(delta: float) -> void:
	for b: Array in _bits:
		b[0] += b[1] * delta
		b[1] *= 0.96
		b[2] += delta
	_bits = _bits.filter(func(b: Array) -> bool: return b[2] < b[3])
	queue_redraw()


func _draw() -> void:
	for b: Array in _bits:
		var a: float = 0.7 * (1.0 - b[2] / b[3])
		var p: Vector2 = (b[0] / 2.0).round() * 2.0  # the art's pixel grid
		draw_rect(Rect2(p, Vector2(2, 2)), Color(1, 1, 1, a))
