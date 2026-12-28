extends Node2D
## Maine lighthouses on headlands (context section 36, item 20), code-drawn
## in 5 styles: white cone, black-and-white bands, square tower with a
## keeper's house, red brick, squat granite. One or two per map, on the land
## blocks most surrounded by sea, far apart; seeded by the map, so a map
## always has the same ones. The lamp glows at dusk and night (set_dark).

const BLOCK := Vector2(32, 18)  # as BoardView.BLOCK
const INK := Color("1d1a26")
var _spots: Array = []  # [px, style]
var _lamps: Array[PointLight2D] = []


func setup(board: RefCounted, seed_value: int) -> void:
	z_index = 40
	var cands: Array = []
	for y in board.height:
		for x in board.width:
			var b := Vector2i(x, y)
			if not board.is_land(b):
				continue
			var sea := 0
			for dy in range(-2, 3):
				for dx in range(-2, 3):
					var q := b + Vector2i(dx, dy)
					sea += 1 if board.in_bounds(q) and not board.is_land(q) else 0
			if sea >= 15:
				cands.append([sea, b])
	cands.sort_custom(func(a: Array, c: Array) -> bool: return a[0] > c[0] or (a[0] == c[0] and (a[1].y < c[1].y or (a[1].y == c[1].y and a[1].x < c[1].x))))
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for c: Array in cands:
		if _spots.size() == 2:
			break
		var px := (Vector2(c[1]) + Vector2(0.5, 0.6)) * BLOCK
		var far := true
		for s: Array in _spots:
			far = far and px.distance_to(s[0]) > 600.0
		if far:
			_spots.append([px, rng.randi_range(0, 4)])
	for s: Array in _spots:
		var l := PointLight2D.new()
		l.texture = preload("res://presentation/night_lights.gd")._glow()
		l.position = s[0] + Vector2(0, -34)
		l.color = Color(1.0, 0.9, 0.6)
		l.texture_scale = 0.7
		l.energy = 0.0
		add_child(l)
		_lamps.append(l)


## How dark it is, 0 to 1: the lamps light up.
func set_dark(amount: float) -> void:
	for l in _lamps:
		l.energy = 0.8 * amount


func _draw() -> void:
	for s: Array in _spots:
		_tower(s[0], s[1])


## One lighthouse standing at `at` (its base), in style 0..4.
func _tower(at: Vector2, style: int) -> void:
	var h: float = [30.0, 34.0, 26.0, 30.0, 20.0][style]
	var wb: float = [7.0, 7.0, 6.0, 7.0, 9.0][style]  # half width at the base
	var wt: float = [4.0, 4.5, 6.0, 4.5, 7.0][style]  # half width at the top
	var body: Color = [Color("f3efe6"), Color("f3efe6"), Color("f3efe6"), Color("b5533e"), Color("9a9a94")][style]
	draw_set_transform(at + Vector2(0, 2), 0, Vector2(1, 0.4))
	draw_circle(Vector2.ZERO, wb + 4, Color(0, 0, 0, 0.25))
	draw_set_transform(Vector2.ZERO)
	if style == 2:  # keeper's house beside the tower
		draw_rect(Rect2(at + Vector2(4, -10), Vector2(14, 10)), Color("f3efe6"))
		draw_colored_polygon(PackedVector2Array([at + Vector2(3, -10), at + Vector2(11, -17), at + Vector2(19, -10)]), Color("b5533e"))
		draw_rect(Rect2(at + Vector2(9, -6), Vector2(3, 6)), INK)
	var shape := PackedVector2Array([at + Vector2(-wb, 0), at + Vector2(wb, 0), at + Vector2(wt, -h), at + Vector2(-wt, -h)])
	draw_colored_polygon(shape, body)
	if style == 1:  # black bands
		for k in 2:
			var y0: float = -h * (0.25 + 0.4 * k)
			var y1: float = y0 - h * 0.18
			var w0: float = lerpf(wb, wt, -y0 / h)
			var w1: float = lerpf(wb, wt, -y1 / h)
			draw_colored_polygon(PackedVector2Array([at + Vector2(-w0, y0), at + Vector2(w0, y0), at + Vector2(w1, y1), at + Vector2(-w1, y1)]), INK)
	draw_colored_polygon(PackedVector2Array([at + Vector2(0, 0), at + Vector2(wb, 0), at + Vector2(wt, -h), at + Vector2(0, -h)]), Color(0, 0, 0, 0.15))  # shaded side
	draw_polyline(shape + PackedVector2Array([shape[0]]), INK, 1.0)
	draw_rect(Rect2(at + Vector2(-wt - 2, -h - 2), Vector2(2 * wt + 4, 2)), INK)  # gallery
	draw_rect(Rect2(at + Vector2(-wt + 1, -h - 8), Vector2(2 * wt - 2, 6)), Color("f2d45a"))  # lantern room
	draw_rect(Rect2(at + Vector2(-wt + 1, -h - 8), Vector2(2 * wt - 2, 6)), INK, false, 1.0)
	draw_colored_polygon(PackedVector2Array([at + Vector2(-wt, -h - 8), at + Vector2(wt, -h - 8), at + Vector2(0, -h - 13)]), Color("c0463a") if style != 4 else INK)
	draw_rect(Rect2(at + Vector2(-1.5, -6), Vector2(3, 6)), INK)  # door
