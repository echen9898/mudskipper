extends RefCounted
## The voyage course (context/context.md, "Course and camping", section 15):
## a start, a route of areas to reach in order (the last one finishes), and
## marked campsites and Sailors' Luck anchors between. Laid
## over a generated board without touching its land, so baked maps stay valid.

const Board := preload("res://core/board.gd")
const Rules := preload("res://core/rules.gd")
const Route := preload("res://core/route.gd")


## Replaces the board's mark course with the voyage course. The same board and
## config always give the same legs, campsites and anchors.
##
## Args:
##	board: A generated board; its land is left as it is.
##	cfg: A VoyageConfig.
##	map_start: The map's start line centre, as a fraction of the map
##		(MapConfig.start).
static func setup(board: RefCounted, cfg: RefCounted, map_start: Vector2) -> void:
	board.marks.clear()
	board.gates.clear()
	board.legs.clear()
	board.leg_gates.clear()
	board.campsites.clear()
	board.anchors.clear()
	var size := Vector2(board.width - 1, board.height - 1)
	var start: Vector2 = map_start if cfg.start.x < 0.0 else cfg.start
	var clear: Array[Vector2] = [Vector2((start * size).round())]
	_gates(board, cfg, size, clear)
	for point: Vector2 in cfg.route:
		var at := Vector2((point * size).round())
		clear.append(at)
		var area: Array[Vector2i] = []
		for y in board.height:
			for x in board.width:
				var b := Vector2i(x, y)
				if board.is_open(b) and Vector2(b).distance_to(at) <= cfg.radius:
					area.append(b)
		board.legs.append(area)
		board.leg_gates.append(PackedVector2Array())
	_lines(board, cfg, Vector2i(clear[0]), Vector2i(clear[1]), Vector2i(clear[-1]), Vector2i(clear[-2]))
	var rng := RandomNumberGenerator.new()
	rng.seed = cfg.seed_value
	var shore: Array[Vector2i] = []
	var open_sea: Array[Vector2i] = []
	for y in board.height:
		for x in board.width:
			var b := Vector2i(x, y)
			var near_course := false
			for c in clear:
				near_course = near_course or Vector2(b).distance_to(c) < cfg.keep_clear
			if not board.is_open(b) or near_course:
				continue
			var side := 0
			var near := 0
			for d in 8:
				var q: Vector2i = b + Rules.DIRS[d]
				if board.in_bounds(q) and board.is_land(q):
					near += 1
					side += 1 if d % 2 == 0 else 0
			if side > 0 and (board.coves.is_empty() or board.coves.has(b)):  # padded maps camp in coves only
				shore.append(b)
			elif near == 0:
				open_sea.append(b)
	var sites: Array[Vector2i] = _spread(shore, cfg.campsites, cfg.campsite_spacing, [], rng)
	if cfg.site_reach > 0:
		_cover(board, cfg, shore, sites)
	for b in sites:
		board.campsites.append(make_site(board, b))
	board.anchors.assign(_spread(open_sea, cfg.anchors, cfg.anchor_spacing, sites, rng))


## The marks' buoys and gate legs (VoyageConfig.marks), appended to `clear`.
## Each mark is rounded by crossing two rays from it, both with the mark to
## port (context section 32): first the line from the next point continued
## back past the mark, then the line from the previous point continued on
## past it. A boat sailing round crosses them in that order; at a hairpin
## they coincide. Previous and next are the start, the other marks and the
## first route point after them, in straight lines.
static func _gates(board: RefCounted, cfg: RefCounted, size: Vector2, clear: Array[Vector2]) -> void:
	var pts: Array[Vector2] = [clear[0]]
	for m: Vector2 in cfg.marks:
		pts.append((m * size).round())
	pts.append((cfg.route[0] * size).round() if not cfg.route.is_empty() else clear[0])
	for k in range(1, pts.size() - 1):
		var at := pts[k]
		clear.append(at)
		board.marks.append(Vector2i(at))
		# ends off whole and half positions: see Rules.crosses()
		var o := at + Vector2(0.25, 0.125)
		for away: Vector2 in [(at - pts[k + 1]).normalized(), (at - pts[k - 1]).normalized()]:
			board.legs.append([] as Array[Vector2i])
			board.leg_gates.append(PackedVector2Array([o, o + away * 1000.0]))


## The start square, its grid and the finish square (VoyageConfig), from the
## start, the first course point, the finish and the point before it. The
## start line runs across the way the shortest route leaves the start, and
## the finish line across the way it arrives (context section 28), falling
## back to the straight line between the points.
static func _lines(board: RefCounted, cfg: RefCounted, start: Vector2i, first: Vector2i, finish: Vector2i, before: Vector2i) -> void:
	if cfg.finish_square:
		board.legs[-1].assign([finish])
	if cfg.start_square:
		board.legs.push_front([start] as Array[Vector2i])
		board.leg_gates.push_front(PackedVector2Array())
	var ahead := _axis(first - start)
	var arrive := _axis(finish - before)
	var route: Array[Vector2i] = []
	if cfg.start_square:
		route = Route.shortest(board, start, 1)
	if route.size() > 1:
		ahead = _axis(route[mini(4, route.size() - 1)] - route[0])
		arrive = _axis(route[-1] - route[maxi(0, route.size() - 5)])
	if cfg.start_square and finish == start:
		arrive = ahead  # one square, one line: flanking it both ways would box it in
	if cfg.finish_square and cfg.line_marks:
		_flank(board, finish, arrive)
	if not cfg.start_square:
		return
	if cfg.line_marks:
		_flank(board, start, ahead)
	board.start_blocks.clear()
	if not board.beach.is_empty():
		board.start_blocks.assign(board.beach)  # the map's start beach (section 33)
		return
	var across := Vector2i(absi(ahead.y), absi(ahead.x))  # west to east, or north to south
	for k in cfg.grid_slots:
		var b: Vector2i = start - ahead * cfg.grid_back + across * (2 * k - cfg.grid_slots + 1)
		if board.is_open(b):
			board.start_blocks.append(b)


## The compass axis (N, E, S or W, as a unit step) nearest to v.
static func _axis(v: Vector2i) -> Vector2i:
	return Vector2i(signi(v.x), 0) if absi(v.x) > absi(v.y) else Vector2i(0, signi(v.y))


## Closes the blocks either side of square q across the direction `ahead`.
static func _flank(board: RefCounted, q: Vector2i, ahead: Vector2i) -> void:
	for side: Vector2i in [Vector2i(ahead.y, ahead.x), -Vector2i(ahead.y, ahead.x)]:
		if board.in_bounds(q + side) and not board.marks.has(q + side):
			board.marks.append(q + side)


## Night rule coverage: the share (0..1) of the course corridor that has at
## least cfg.site_choice campsites within cfg.site_reach blocks of water.
## 1.0 with no corridor (no course) or no check (site_reach 0).
static func coverage(board: RefCounted, cfg: RefCounted) -> float:
	if cfg.site_reach <= 0:
		return 1.0
	var sites: Array[Vector2i] = []
	for c: RefCounted in board.campsites:
		sites.append(c.pos)
	var lane := _corridor(board, cfg.corridor)
	if lane.is_empty():
		return 1.0
	var count := {}
	for st in sites:
		for b: Vector2i in _within(board, st, cfg.site_reach):
			count[b] = count.get(b, 0) + 1
	var ok := 0
	for b in lane:
		if count.get(b, 0) >= cfg.site_choice:
			ok += 1
	return float(ok) / lane.size()


## Adds shore sites to `sites` (in place), most needed first, until
## cfg.site_cover of the corridor has cfg.site_choice sites in reach or no
## candidate helps. Each new site keeps cfg.cover_spacing from the others.
static func _cover(board: RefCounted, cfg: RefCounted, shore: Array[Vector2i], sites: Array[Vector2i]) -> void:
	var lane := _corridor(board, cfg.corridor)
	if lane.is_empty():
		return
	var in_lane := {}
	for b in lane:
		in_lane[b] = true
	var count := {}
	for st in sites:
		for b: Vector2i in _within(board, st, cfg.site_reach):
			count[b] = count.get(b, 0) + 1
	var reach := {}  # candidate -> corridor blocks it reaches
	for c in shore:
		var r: Array[Vector2i] = []
		for b: Vector2i in _within(board, c, cfg.site_reach):
			if in_lane.has(b):
				r.append(b)
		if not r.is_empty():
			reach[c] = r
	while true:
		var ok := 0
		for b in lane:
			if count.get(b, 0) >= cfg.site_choice:
				ok += 1
		if float(ok) / lane.size() >= cfg.site_cover:
			return
		var best := Vector2i(-1, -1)
		var gain := 0
		for c: Vector2i in reach:  # dictionary order is insertion order: deterministic
			var far := true
			for o in sites:
				far = far and Vector2(c).distance_to(o) >= cfg.cover_spacing
			if not far:
				continue
			var g := 0
			for b: Vector2i in reach[c]:
				g += 1 if count.get(b, 0) < cfg.site_choice else 0
			if g > gain:
				gain = g
				best = c
		if gain == 0:
			return
		sites.append(best)
		for b: Vector2i in _within(board, best, cfg.site_reach):
			count[b] = count.get(b, 0) + 1


## Open blocks within r (Chebyshev) of the shortest route round the course.
static func _corridor(board: RefCounted, r: int) -> Array[Vector2i]:
	if board.start_blocks.is_empty() or board.legs.is_empty():
		return []
	var path := Route.shortest(board, board.start_blocks[0], 0)
	var seen := {}
	var out: Array[Vector2i] = []
	for p in path:
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var b: Vector2i = p + Vector2i(dx, dy)
				if not seen.has(b) and board.in_bounds(b) and board.is_open(b):
					seen[b] = true
					out.append(b)
	return out


## Open blocks within n steps (8 directions, through open water) of block b,
## b included.
static func _within(board: RefCounted, b: Vector2i, n: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = [b]
	var seen := {b: true}
	var frontier: Array[Vector2i] = [b]
	for k in n:
		var next: Array[Vector2i] = []
		for q in frontier:
			for d in Rules.DIRS:
				var e: Vector2i = q + d
				if not seen.has(e) and board.in_bounds(e) and board.is_open(e):
					seen[e] = true
					out.append(e)
					next.append(e)
		frontier = next
	return out


## A campsite at water block b, facing the land round it.
static func make_site(board: RefCounted, b: Vector2i) -> RefCounted:
	var s := Board.Campsite.new()
	s.pos = b
	var v := Vector2.ZERO
	for d in 8:
		var q: Vector2i = b + Rules.DIRS[d]
		if board.in_bounds(q) and board.is_land(q):
			v += Vector2(Rules.DIRS[d]).normalized()
	s.land_dir = posmod(roundi(atan2(v.x, -v.y) / (PI / 4.0)), 8)
	return s


## Up to n of the candidates in random order, each at least `spacing` from the
## others picked and 3 blocks from every block in `avoid`.
static func _spread(cands: Array[Vector2i], n: int, spacing: float, avoid: Array[Vector2i], rng: RandomNumberGenerator) -> Array[Vector2i]:
	var pool := cands.duplicate()
	for k in range(pool.size() - 1, 0, -1):
		var j := rng.randi_range(0, k)
		var t: Vector2i = pool[k]
		pool[k] = pool[j]
		pool[j] = t
	var out: Array[Vector2i] = []
	for b: Vector2i in pool:
		if out.size() == n:
			break
		var ok := true
		for o in out:
			ok = ok and Vector2(b).distance_to(o) >= spacing
		for o in avoid:
			ok = ok and Vector2(b).distance_to(o) >= 3.0
		if ok:
			out.append(b)
	return out


## Fewest turns from the start blocks to the finish, through every leg, under
## a fixed wind, with no boats, cards, spinnakers or energy limits. -1 if
## impossible.
static func fewest_turns(board: RefCounted, wind: int) -> int:
	var seen := {}
	var frontier: Array[Vector3i] = []  # (x, y, leg)
	for b: Vector2i in board.start_blocks:
		frontier.append(Vector3i(b.x, b.y, 0))
		seen[frontier[-1]] = true
	var turns := 0
	while not frontier.is_empty():
		turns += 1
		var next: Array[Vector3i] = []
		for s in frontier:
			for heading in 8:
				var steps := Rules.path(board, Vector2i(s.x, s.y), heading, wind)
				if steps.is_empty():
					continue
				var leg: int = board.leg_after(s.z, Vector2i(s.x, s.y), steps)
				if leg == board.legs.size():
					return turns
				var e := Vector3i(steps[-1].x, steps[-1].y, leg)
				if not seen.has(e):
					seen[e] = true
					next.append(e)
		frontier = next
	return -1
