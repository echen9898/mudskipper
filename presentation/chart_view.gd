extends Node2D
## The chart view (context/context.md section 28): a top-down nautical chart
## of a board, drawn to fit the screen. Blue water shaded by depth with
## contour lines, chart-yellow land, the grid on sailable water only, the
## course, the wind on a compass rose, and boats if given. Used by the map
## test and by play (Tab).
##
## Set `board`, then the optional fields, then queue_redraw().

const Rules := preload("res://core/rules.gd")
const Route := preload("res://core/route.gd")

const MARGIN := 24.0  # px of paper round the board
## water by art cells from the nearest land, shore to open sea: pale and
## clear in the shallows, deeper blue offshore
const WATER: Array[Color] = [Color("cfe9f0"), Color("b6dcea"), Color("9ccce3"), Color("86bddb"), Color("74afd2"), Color("66a3ca")]
const PAPER := Color("efe6cf")
const LAND := Color("f1d98c")
const HIGH := Color("e2c06a")
const INK := Color("3b4a5a")
const COAST := Color("5a4630")
const GRID := Color(1, 1, 1, 0.22)
const COURSE := Color("b0306a")
const DONE := Color(0.5, 0.5, 0.5, 0.8)  # a mark the boat to move has rounded
## marching-squares corners in a unit cell, screen y down: bit 0 near-left,
## 1 near-right, 2 far-right, 3 far-left (the same walk as art/terrain/slab)
const UNIT: Array[Vector2] = [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]

const ROUTE_META := "route_line"  # a board's Route.line, if worked out already

var board: RefCounted:
	set(b):
		board = b
		_depth = _water_depth()
		# presentation/launch.gd works the line out with the board, off the
		# main thread (about 0.5 s)
		_route = b.get_meta(ROUTE_META) if b.has_meta(ROUTE_META) else Route.line(b)
var wind := -1  # a Rules.DIRS index the wind blows from, -1 to hide the rose
var look := Rect2()  # blocks the close view shows, outlined if not empty
## boats to draw: each [block position (Vector2), colour (Color)]
var boats: Array = []
var leg := 0  # the leg the boat to move is on: marks of earlier legs are grey
var started := false  # every boat has crossed the start (BoardView.started)
var _route := PackedVector2Array()  # the reference route, in blocks (core/route.gd)
var _depth := PackedByteArray()  # per art cell, capped distance to land


## Pixels per block that fit the board on the screen.
func scale_px() -> float:
	var room := get_viewport_rect().size - Vector2(2, 2) * MARGIN
	return floorf(minf(room.x / board.width, room.y / board.height) * 2.0) / 2.0


func origin() -> Vector2:
	return ((get_viewport_rect().size - Vector2(board.width, board.height) * scale_px()) / 2).floor()


## Chart pixel of a block position (block centres at whole numbers).
func to_px(p: Vector2) -> Vector2:
	return origin() + (p + Vector2(0.5, 0.5)) * scale_px()


## Block position of a chart pixel.
func to_block(px: Vector2) -> Vector2:
	return (px - origin()) / scale_px() - Vector2(0.5, 0.5)


func _draw() -> void:
	if board == null:
		return
	var o := origin()
	var s := scale_px()
	var cell := s / 2
	var w: int = 2 * board.width
	draw_rect(Rect2(Vector2.ZERO, get_viewport_rect().size), PAPER)
	for j in 2 * board.height:
		for i in w:
			draw_rect(Rect2(o + Vector2(i, j) * cell, Vector2(cell, cell)), WATER[_depth[j * w + i]])
	# depth contours: a thin line where the depth band changes
	for j in 2 * board.height:
		for i in w:
			var d := _depth[j * w + i]
			if d == 0 or d % 2 == 1:
				continue
			var at := o + Vector2(i, j) * cell
			if i + 1 < w and _depth[j * w + i + 1] == d - 1:
				draw_line(at + Vector2(cell, 0), at + Vector2(cell, cell), Color(INK, 0.25))
			if i > 0 and _depth[j * w + i - 1] == d - 1:
				draw_line(at, at + Vector2(0, cell), Color(INK, 0.25))
			if j + 1 < 2 * board.height and _depth[(j + 1) * w + i] == d - 1:
				draw_line(at + Vector2(0, cell), at + Vector2(cell, cell), Color(INK, 0.25))
			if j > 0 and _depth[(j - 1) * w + i] == d - 1:
				draw_line(at, at + Vector2(cell, 0), Color(INK, 0.25))
	# the grid on sailable water only, so shore padding shows as its absence
	for by in board.height:
		for bx in board.width:
			var b := Vector2i(bx, by)
			var at := o + Vector2(b) * s
			if _sail(b) or _sail(b + Vector2i(0, -1)):
				draw_line(at, at + Vector2(s, 0), GRID)
			if _sail(b) or _sail(b + Vector2i(-1, 0)):
				draw_line(at, at + Vector2(0, s), GRID)
			if by == board.height - 1 and _sail(b):
				draw_line(at + Vector2(0, s), at + Vector2(s, s), GRID)
			if bx == board.width - 1 and _sail(b):
				draw_line(at + Vector2(s, 0), at + Vector2(s, s), GRID)
	# land: marching-squares polygons per art cell, coastline inked on the cuts
	for j in 2 * board.height:
		for i in w:
			var at := o + Vector2(i, j) * cell
			for level: int in [1, 3]:
				var c := _case(i, j, level)
				if c == 0:
					continue
				var poly := _shape(c)
				for k in poly.size():
					poly[k] = at + poly[k] * cell
				draw_colored_polygon(poly, LAND if level == 1 else HIGH)
				if level == 1:
					for k in poly.size():
						var p := poly[k]
						var q := poly[(k + 1) % poly.size()]
						if not _on_cell_edge(p - at, q - at, cell):
							draw_line(p, q, COAST, 1.5)
	draw_rect(Rect2(o, Vector2(board.width, board.height) * s), INK, false, 1.5)
	_draw_course(s)
	for site in board.campsites:  # a small tent
		var p := to_px(Vector2(site.pos))
		draw_colored_polygon(PackedVector2Array([p + Vector2(-4, 3), p + Vector2(4, 3), p + Vector2(0, -4)]), Color("2f7a4a"))
	for boat: Array in boats:
		var p := to_px(boat[0])
		draw_circle(p, s * 0.45, Color.WHITE)
		draw_circle(p, s * 0.35, boat[1])
	if look.size != Vector2.ZERO:
		draw_rect(Rect2(to_px(look.position), look.size * s), Color(INK, 0.6), false)
	if wind >= 0:
		_draw_rose(o + Vector2(board.width * s, 0) + Vector2(-34, 34))


func _sail(b: Vector2i) -> bool:
	return board.in_bounds(b) and not board.is_land(b) and board.closed[b.y * board.width + b.x] == 0


## The voyage course: the reference route as a dashed curve, each mark with
## its letter and its gate ray out to the edge (grey once the boat to move
## has rounded it), and the start and finish line. A board with no voyage
## (the map test) shows its map course instead.
func _draw_course(s: float) -> void:
	if board.start_blocks.is_empty():
		return
	if board.legs.is_empty():
		_draw_map_course(s)
		return
	var curve := PackedVector2Array()
	for p in _route:
		curve.append(to_px(p))
	_dashed_curve(curve, Color(COURSE, 0.75), 6.0)
	var letter := 0
	var edge := Rect2(Vector2(-0.5, -0.5), Vector2(board.width, board.height))
	for l in board.legs.size():
		var m: Vector2i = board.gate_mark(l)
		if m.x < 0:
			continue
		var c := COURSE if l >= leg else DONE
		var g: PackedVector2Array = board.leg_gates[l]
		var u := (g[1] - g[0]).normalized()
		# out to where the ray leaves the board
		var t := INF
		for ax in 2:
			if u[ax] > 0.0:
				t = minf(t, (edge.end[ax] - g[0][ax]) / u[ax])
			elif u[ax] < 0.0:
				t = minf(t, (edge.position[ax] - g[0][ax]) / u[ax])
		_dashed(to_px(g[0]), to_px(g[0] + u * t), Color(c, 0.5), 3.0)
		if board.first_gate(l):
			continue  # each ray greys as it is crossed; the mark once both are
		draw_circle(to_px(Vector2(m)), 5, c)  # a quarter bigger, as the close view's buoys (section 39, C3)
		draw_string(ThemeDB.fallback_font, to_px(Vector2(m)) + Vector2(7, -7), char(65 + letter), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, c)
		letter += 1
	_draw_line_squares(s)


## The start and finish squares as in the close view (context section 31):
## solid green with START or FINISH, approach blocks outlined.
func _draw_line_squares(s: float) -> void:
	var sq: Array[Vector2i] = board.line_squares()
	var shown: Array = []  # [block, label]
	if sq[0] == sq[1]:
		if sq[0].x >= 0:
			shown.append([sq[0], "FINISH" if started else "START"])
	else:
		if sq[0].x >= 0 and not started:
			shown.append([sq[0], "START"])
		if sq[1].x >= 0:
			shown.append([sq[1], "FINISH"])
	var green := Color("3ec45a")
	var font := ThemeDB.fallback_font
	for e: Array in shown:
		var q: Vector2i = e[0]
		for b: Vector2i in board.approaches(q):
			draw_rect(Rect2(to_px(Vector2(b)) - Vector2(s, s) * 0.4, Vector2(s, s) * 0.8), green, false, 1.0)
		var c := to_px(Vector2(q))
		draw_rect(Rect2(c - Vector2(s, s) * 0.45, Vector2(s, s) * 0.9), green)
		var w := font.get_string_size(e[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		var at := c + Vector2(-w / 2.0, -s * 0.6 - 2.0)
		draw_string_outline(font, at, e[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, 3, PAPER)
		draw_string(font, at, e[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, INK)


## Dashes along a polyline, dash and gap `dash` px each, carried round bends.
func _dashed_curve(pts: PackedVector2Array, color: Color, dash: float) -> void:
	var run := 0.0  # px into the current dash-and-gap cycle
	for k in range(1, pts.size()):
		var a := pts[k - 1]
		var b := pts[k]
		var span := a.distance_to(b)
		var at := 0.0
		while at < span:
			var on := run < dash
			var step := minf((dash if on else 2.0 * dash) - run, span - at)
			if on:
				draw_line(a.lerp(b, at / span), a.lerp(b, (at + step) / span), color, 2.0)
			at += step
			run = fmod(run + step, 2.0 * dash)


# ponytail: the old map course (straight dashes between marks), kept for the
# map test, which lays no voyage
func _draw_map_course(s: float) -> void:
	var pts := PackedVector2Array([to_px(Vector2(board.start_blocks[0]))])
	for m: Vector2i in board.marks:
		pts.append(to_px(Vector2(m)))
	pts.append(pts[0])
	for k in pts.size() - 1:
		_dashed(pts[k], pts[k + 1], Color(COURSE, 0.7), 5.0)
	for k in board.marks.size():
		var g: PackedVector2Array = board.gates[k + 1]
		var m := to_px(Vector2(board.marks[k]))
		draw_line(m, m + (g[1] - g[0]).normalized() * s * 2, COURSE, 2.0)
		draw_circle(m, 4, COURSE)
		draw_string(ThemeDB.fallback_font, m + Vector2(6, -6), "ABC"[k], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, COURSE)
	if not board.gates.is_empty():
		var g: PackedVector2Array = board.gates[0]
		draw_line(to_px(g[0]), to_px(g[1]), COURSE, 2.0)


## A compass rose with the wind arrow flying from where the wind blows from.
func _draw_rose(at: Vector2) -> void:
	draw_circle(at, 26, Color(PAPER, 0.92))
	draw_arc(at, 26, 0, TAU, 48, INK, 1.5)
	draw_arc(at, 22, 0, TAU, 48, Color(INK, 0.5))
	for k in 8:
		var u := Vector2(Rules.DIRS[k]).normalized()
		draw_line(at + u * (22 if k % 2 == 0 else 24), at + u * 26, INK)
	draw_string(ThemeDB.fallback_font, at + Vector2(-4, -29), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, INK)
	var to := -Vector2(Rules.DIRS[wind]).normalized()  # the wind blows away from its source
	draw_line(at - to * 18, at + to * 12, COURSE, 2.5)
	draw_colored_polygon(PackedVector2Array([at + to * 19, at + to * 9 + to.orthogonal() * 6, at + to * 9 - to.orthogonal() * 6]), COURSE)
	draw_string(ThemeDB.fallback_font, at + Vector2(-24, 42), "wind " + Rules.NAMES[wind], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, INK)


func _dashed(a: Vector2, b: Vector2, color: Color, dash: float) -> void:
	var n := int(a.distance_to(b) / dash)
	for k in range(0, n, 2):
		draw_line(a.lerp(b, float(k) / n), a.lerp(b, float(k + 1) / n), color, 1.5)


## Marching-squares code of art cell (i, j) for corners at or above level.
func _case(i: int, j: int, level: int) -> int:
	var b := board
	return int(b.corner(i, j + 1) >= level) | int(b.corner(i + 1, j + 1) >= level) << 1 | int(b.corner(i + 1, j) >= level) << 2 | int(b.corner(i, j) >= level) << 3


## Per art cell, its distance in cells to the nearest cell with any land,
## capped at the deepest water colour.
func _water_depth() -> PackedByteArray:
	var w: int = 2 * board.width
	var h: int = 2 * board.height
	var depth := PackedByteArray()
	depth.resize(w * h)
	depth.fill(WATER.size() - 1)
	var frontier: Array[Vector2i] = []
	for j in h:
		for i in w:
			if _case(i, j, 1) != 0:
				depth[j * w + i] = 0
				frontier.append(Vector2i(i, j))
	var d := 0
	while not frontier.is_empty() and d < WATER.size() - 2:
		d += 1
		var next: Array[Vector2i] = []
		for p in frontier:
			for dy in [-1, 0, 1]:
				for dx in [-1, 0, 1]:
					var q := p + Vector2i(dx, dy)
					if q.x >= 0 and q.y >= 0 and q.x < w and q.y < h and depth[q.y * w + q.x] > d:
						depth[q.y * w + q.x] = d
						next.append(q)
		frontier = next
	return depth


## The land outline in a unit cell for a marching-squares code, walking round
## the cell; mixed edges are cut at their midpoints.
static func _shape(c: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	for k in 4:
		var a := UNIT[k]
		var b := UNIT[(k + 1) % 4]
		var ina := c >> k & 1
		if ina:
			out.append(a)
		if ina != c >> ((k + 1) % 4) & 1:
			out.append((a + b) / 2)
	return out


static func _on_cell_edge(p: Vector2, q: Vector2, size: float) -> bool:
	for v in [0.0, size]:
		if (absf(p.x - v) < 0.01 and absf(q.x - v) < 0.01) or (absf(p.y - v) < 0.01 and absf(q.y - v) < 0.01):
			return true
	return false
