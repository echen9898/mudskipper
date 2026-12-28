extends RefCounted
## The wind rose, one drawing for every view (context section 39, C4: the
## chart and the close view used to differ): a parchment compass rose with a
## double ring, ticks, an 8-point star and a red fleur at north (section 36,
## item 9), the wind as a bold blue arrow across it flying from where the
## wind blows from, and the wind's name on a tag below.
##
## Call WindRose.draw(canvas_item, centre, wind) from a draw callback.

const Rules := preload("res://core/rules.gd")

const SCALE := 1.25  # a quarter bigger than the night run's rose (Eric, section 38)
const RADIUS := 30.0 * SCALE  # the outer shadow disc, screen px
const TOP := 39.0 * SCALE  # from the centre up to the tip of the fleur
const BOTTOM := 30.0 * SCALE + 16.0  # from the centre down to the foot of the name tag
const INK := Color("1d1a26")
const PAPER := Color("efe3c2")
const RED := Color("c0463a")
const ARROW := Color("2f6fb0")


## Draws the rose centred at `at` on ci for wind w (a Rules.DIRS index, the
## direction the wind blows from). Leaves ci's draw transform reset.
## facing: the camera's facing (presentation/facing.gd, 0 = north up): the
## rose turns with it, so its fleur points to the board's north on screen.
static func draw(ci: CanvasItem, at: Vector2, w: int, facing := 0) -> void:
	var to := -Vector2(Rules.DIRS[w]).normalized()  # the wind blows away from its source
	ci.draw_set_transform(at, -facing * PI / 2.0, Vector2.ONE * SCALE)
	ci.draw_circle(Vector2.ZERO, 30, Color(0, 0, 0, 0.35))
	ci.draw_circle(Vector2.ZERO, 27, PAPER)
	ci.draw_arc(Vector2.ZERO, 26, 0, TAU, 40, INK, 1.5)
	ci.draw_arc(Vector2.ZERO, 22, 0, TAU, 40, INK, 1.0)
	for k in 32:
		var d := Vector2.from_angle(k * TAU / 32.0)
		ci.draw_line(d * (22 if k % 4 else 19), d * 26, INK, 1.0)
	for k in 8:
		var d := Vector2.from_angle(-PI / 2 + k * TAU / 8.0)
		var long := 18.0 if k % 2 == 0 else 11.0
		var side := d.orthogonal() * (4.0 if k % 2 == 0 else 3.0)
		var tip := d * long
		ci.draw_colored_polygon(PackedVector2Array([Vector2.ZERO, tip, side]), INK if k % 2 == 0 else Color(INK, 0.55))
		ci.draw_colored_polygon(PackedVector2Array([Vector2.ZERO, tip, -side]), PAPER.darkened(0.25))
	# north: a small red fleur (three petals) beyond the ring
	var n := Vector2(0, -33)
	ci.draw_colored_polygon(PackedVector2Array([n + Vector2(0, -6), n + Vector2(2, 0), n + Vector2(-2, 0)]), RED)
	ci.draw_circle(n + Vector2(-3, -1), 2, RED)
	ci.draw_circle(n + Vector2(3, -1), 2, RED)
	ci.draw_rect(Rect2(n + Vector2(-3, 1), Vector2(6, 1.5)), RED)
	# the wind: a bold arrow across the rose, blowing from its source
	ci.draw_line(-to * 20, to * 12, Color.WHITE, 5.0)
	ci.draw_line(-to * 20, to * 12, ARROW, 3.0)
	var head := PackedVector2Array([to * 22, to * 10 + to.orthogonal() * 8, to * 10 - to.orthogonal() * 8])
	ci.draw_colored_polygon(head, ARROW)
	ci.draw_polyline(head + PackedVector2Array([head[0]]), Color.WHITE, 1.5)
	ci.draw_circle(Vector2.ZERO, 2.5, RED)
	# the name tag, unscaled so the text stays crisp
	ci.draw_set_transform(at)
	var font := ThemeDB.fallback_font
	var text := "wind " + Rules.NAMES[w]
	var size := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11)
	var tag := Rect2(Vector2(-size.x / 2.0 - 4, RADIUS + 1), Vector2(size.x + 8, 15))
	ci.draw_rect(tag.grow(1), INK)
	ci.draw_rect(tag, PAPER)
	ci.draw_string(font, Vector2(-size.x / 2.0, RADIUS + 12), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, INK)
	ci.draw_set_transform(Vector2.ZERO)
