extends RefCounted
## The reference route round a voyage course (context/context.md sections 28,
## 29): the shortest path on the 8-direction grid through open water that
## completes every leg in order (rounding each mark's gate the right way),
## and a smooth rounded curve along it for the chart. Geometry only: no wind.

const Rules := preload("res://core/rules.gd")

const STRAIGHT := 10  # step costs: a diagonal is about 1.4 straight steps
const DIAGONAL := 14


## Shortest path in blocks from `from` on leg `leg` until the course is
## finished, `from` first. Empty if the course can't be finished.
static func shortest(board: RefCounted, from: Vector2i, leg: int) -> Array[Vector2i]:
	var n: int = board.legs.size()
	var w: int = board.width
	var nb: int = w * board.height
	var dist := PackedInt32Array()
	dist.resize(nb * (n + 1))
	dist.fill(-1)
	var came := PackedInt32Array()  # state -> the state it was reached from
	came.resize(nb * (n + 1))
	var s0 := leg * nb + from.y * w + from.x
	dist[s0] = 0
	came[s0] = -1
	# ponytail: a bucket queue on integer costs, so no heap is needed
	var buckets := {0: [s0]}
	var cost := 0
	var left := 1
	var goal := -1
	while left > 0 and goal < 0:
		for s: int in buckets.get(cost, []):
			left -= 1
			if dist[s] != cost:
				continue  # reached cheaper since
			var l := s / nb
			if l == n:
				goal = s
				break
			var p := Vector2i(s % nb % w, s % nb / w)
			for h in 8:
				var step := Rules.walk(board, p, h, 1)
				if step.is_empty():
					continue
				var q := step[0]
				var t: int = board.leg_after(l, p, step) * nb + q.y * w + q.x
				var c := cost + (DIAGONAL if h % 2 == 1 else STRAIGHT)
				if dist[t] < 0 or c < dist[t]:
					dist[t] = c
					came[t] = s
					buckets.get_or_add(c, []).append(t)
					left += 1
		buckets.erase(cost)
		cost += 1
	var out: Array[Vector2i] = []
	var s := goal
	while s >= 0:
		out.push_front(Vector2i(s % nb % w, s % nb / w))
		s = came[s]
	return out


## The whole course's route from the start square (or the first start block,
## with no start square), as a smooth curve in block positions. Empty if the
## board has no voyage course.
static func line(board: RefCounted) -> PackedVector2Array:
	if board.legs.is_empty() or board.start_blocks.is_empty():
		return PackedVector2Array()
	var square: bool = board.legs[0].size() == 1 and board.leg_gates.size() > 0 and board.leg_gates[0].is_empty()
	var from: Vector2i = board.legs[0][0] if square else board.start_blocks[0]
	var leg := 1 if square else 0
	return smooth(board, shortest(board, from, leg), leg)


## A grid path pulled taut through open water and rounded off: corners
## become curves of a block or more, never over land, and each mark is
## rounded on a loop round its buoy, the mark to port, as a boat would sail it.
##
## Args:
##	board: The board the path was found on.
##	path: Blocks, as shortest() gives them.
##	leg: The leg the path starts on.
static func smooth(board: RefCounted, path: Array[Vector2i], leg: int) -> PackedVector2Array:
	if path.size() < 2:
		return PackedVector2Array()
	var keep: Array[int] = [0]  # indices of the steps that complete a leg
	var rounds: Array[Vector2i] = []  # the mark rounded at each gate step, in order
	for k in range(1, path.size()):
		var after: int = board.leg_after(leg, path[k - 1], [path[k]] as Array[Vector2i])
		if after != leg:
			keep.append_array([k - 1, k])
			var m: Vector2i = board.gate_mark(leg)
			if m.x >= 0 and (rounds.is_empty() or rounds[-1] != m):
				rounds.append(m)  # a mark's two gates, one loop
			leg = after
	keep.append(path.size() - 1)
	var taut := PackedVector2Array([Vector2(path[0])])
	for j in range(1, keep.size()):
		var a := keep[j - 1]
		var b := keep[j]
		while a < b:
			var far := a + 1
			for c in range(b, a + 1, -1):
				if _clear(board, Vector2(path[a]), Vector2(path[c])):
					far = c
					break
			taut.append(Vector2(path[far]))
			a = far
	for m in rounds:
		taut = _loop(taut, Vector2(m))
	# rounder where there is room: resample the taut line every `gap`
	# blocks, then cut corners (Chaikin), which keeps within about a gap of it
	for gap: float in [4.0, 3.0, 2.0, 1.0, 0.5]:
		var curve := _chaikin(_resample(taut, gap), 4)
		if _off_land(board, curve):
			return curve
	return taut


## The polyline with its corner points near mark m (within NEAR) replaced
## by an arc of radius LOOP round m, the mark to port, leaving the line
## before and after on tangents.
static func _loop(pts: PackedVector2Array, m: Vector2) -> PackedVector2Array:
	const NEAR := 2.0
	const LOOP := 1.2
	var first := -1
	var last := -1
	for k in pts.size():
		if pts[k].distance_to(m) < NEAR:
			last = k
			if first < 0:
				first = k
	if first <= 0 or last >= pts.size() - 1:
		return pts
	var p := pts[first - 1]
	var q := pts[last + 1]
	# y runs down the screen, so the mark on the left means the angle round
	# it falls; tangents from p and q touch the circle on that side
	var a0 := (p - m).angle() - acos(LOOP / p.distance_to(m))
	var a1 := (q - m).angle() + acos(LOOP / q.distance_to(m))
	while a1 >= a0:
		a1 -= TAU
	while a0 - a1 > TAU:
		a1 += TAU
	var arc := PackedVector2Array()
	var n := maxi(2, ceili((a0 - a1) / deg_to_rad(15.0)))
	for j in n + 1:
		arc.append(m + Vector2.from_angle(lerpf(a0, a1, float(j) / n)) * LOOP)
	return pts.slice(0, first) + arc + pts.slice(last + 1)


## True if the straight line a -> b stays in open water.
static func _clear(board: RefCounted, a: Vector2, b: Vector2) -> bool:
	var n := ceili(a.distance_to(b) / 0.2)
	for k in n + 1:
		if not board.is_open(Vector2i(a.lerp(b, float(k) / n).round())):
			return false
	return true


## True if no point of the curve lies on land or off the board.
static func _off_land(board: RefCounted, curve: PackedVector2Array) -> bool:
	for k in range(1, curve.size()):
		var n := ceili(curve[k - 1].distance_to(curve[k]) / 0.2)
		for j in n + 1:
			var b := Vector2i(curve[k - 1].lerp(curve[k], float(j) / maxi(n, 1)).round())
			if not board.in_bounds(b) or board.is_land(b) or board.marks.has(b):
				return false
	return true


## Points along the polyline about `gap` apart, keeping its corners.
static func _resample(pts: PackedVector2Array, gap: float) -> PackedVector2Array:
	var out := PackedVector2Array([pts[0]])
	for k in range(1, pts.size()):
		var n := maxi(1, roundi(pts[k - 1].distance_to(pts[k]) / gap))
		for j in range(1, n + 1):
			out.append(pts[k - 1].lerp(pts[k], float(j) / n))
	return out


## Chaikin corner cutting, `rounds` times, ends kept: tends to a smooth
## curve inside the polyline's corners.
static func _chaikin(pts: PackedVector2Array, rounds: int) -> PackedVector2Array:
	for r in rounds:
		var out := PackedVector2Array([pts[0]])
		for k in pts.size() - 1:
			out.append(pts[k].lerp(pts[k + 1], 0.25))
			out.append(pts[k].lerp(pts[k + 1], 0.75))
		out.append(pts[-1])
		pts = out
	return pts
