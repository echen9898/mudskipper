extends Node2D
## The border round the close view (context section 28, session 16), and the
## camera rules it sets: the view stays inside it and covers the screen.
##
## The sea darkens out to deep blue in steps (Eric's pick of three trial
## looks, session 16). Draw it above the map, in world pixels (block p's
## centre at (p + 0.5) * block, so the board spans 0 to size * block).

const GAP := 18.0  # px of open sea between the board's edge and the border
const BAND := 36.0  # px the border is wide, inside the camera bounds
const DEEP := Color("0d1f2c")

var board_px := Vector2.ZERO  # the board's size in world pixels


## The camera bounds: the board grown by the gap and the border.
static func bounds(board_size_px: Vector2) -> Rect2:
	return Rect2(Vector2.ZERO, board_size_px).grow(GAP + BAND)


## Where the camera's view may go (context section 39, B5): bounds, plus
## room past the top and bottom edges as wide as the screen-space HUD there
## (hud_top, hud_bottom, in screen px; world px = screen px / zoom), so the
## HUD can sit off the map rather than over it.
static func view_area(board_size_px: Vector2, zoom: float, hud_top: float, hud_bottom: float) -> Rect2:
	var area := bounds(board_size_px)
	return area.grow_individual(0.0, hud_top / zoom, 0.0, hud_bottom / zoom)


## The smallest zoom at which bounds still cover a view of view_px pixels.
static func min_zoom(view_px: Vector2, area: Rect2) -> float:
	return maxf(view_px.x / area.size.x, view_px.y / area.size.y)


## The view centre nearest to centre that keeps a view of view_world pixels
## (in world units) inside area; centred on an axis where it cannot fit.
static func clamp_centre(centre: Vector2, view_world: Vector2, area: Rect2) -> Vector2:
	var half := view_world / 2
	var c := centre
	for ax in 2:
		var lo := area.position[ax] + half[ax]
		var hi := area.end[ax] - half[ax]
		c[ax] = (lo + hi) / 2 if lo > hi else clampf(c[ax], lo, hi)
	return c


func _ready() -> void:
	z_index = 100  # over the land and boats that reach into the margin


func _draw() -> void:
	var outer := bounds(board_px)
	var inner := outer.grow(-BAND)
	# beyond the bounds, so camera hops that pull back see the same ground
	var far := outer.grow(4000)
	_ring(far, outer, DEEP)
	var steps := 6
	for k in steps:
		var a := float(k + 1) / (steps + 1)
		_ring(inner.grow(BAND * (k + 1) / steps), inner.grow(BAND * k / steps), Color(DEEP, a))


## Fills the ring between rect a and the smaller rect b inside it.
func _ring(a: Rect2, b: Rect2, colour: Color) -> void:
	draw_rect(Rect2(a.position, Vector2(a.size.x, b.position.y - a.position.y)), colour)
	draw_rect(Rect2(Vector2(a.position.x, b.end.y), Vector2(a.size.x, a.end.y - b.end.y)), colour)
	draw_rect(Rect2(Vector2(a.position.x, b.position.y), Vector2(b.position.x - a.position.x, b.size.y)), colour)
	draw_rect(Rect2(Vector2(b.end.x, b.position.y), Vector2(a.end.x - b.end.x, b.size.y)), colour)

