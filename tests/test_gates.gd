extends "res://tests/test_case.gd"
## Gate legs (context sections 29, 32): a mark rounded by crossing its two
## rays in turn, the mark to port; the circuit course, its start line and its route line.

const Game := preload("res://core/game.gd")
const Setup := preload("res://core/setup.gd")
const Solver := preload("res://core/solver.gd")
const Voyage := preload("res://core/voyage.gd")
const Route := preload("res://core/route.gd")
const Rules := preload("res://core/rules.gd")
const TestGame := preload("res://tests/test_game.gd")
const E := 2
const W := 6


## Open water with a mark at (5, 2), its gate a ray north, then a finish at
## (0, 5).
func _gated() -> RefCounted:
	var b: RefCounted = TestGame.new()._board(["S.........", "..........", "..........", "..........", "..........", "D........."])
	b.marks.append(Vector2i(5, 2))
	b.legs.push_front([] as Array[Vector2i])
	b.leg_gates.assign([PackedVector2Array([Vector2(5.25, 2), Vector2(5.25, -998)]), PackedVector2Array()])
	return b


func test_gate_crossed_once_the_right_way() -> void:
	var b := _gated()
	check(b.leg_after(0, Vector2i(6, 1), [Vector2i(5, 1), Vector2i(4, 1)] as Array[Vector2i]) == 1, "west, north of the mark (mark to port): rounded")
	check(b.leg_after(0, Vector2i(4, 1), [Vector2i(5, 1), Vector2i(6, 1)] as Array[Vector2i]) == 0, "east across the ray (mark to starboard): not rounded")
	check(b.leg_after(0, Vector2i(6, 3), [Vector2i(5, 3), Vector2i(4, 3)] as Array[Vector2i]) == 0, "west, inside (south of) the mark: not rounded")
	check(b.gate_mark(0) == Vector2i(5, 2) and b.gate_mark(1) == Vector2i(-1, -1), "gate leg knows its mark: %s" % b.gate_mark(0))


## A 90 degree left turn at a mark at (5, 4) (context section 32): from the
## south, on to the west. First gate a ray east (away from the next point),
## second a ray north (away from the previous one).
func test_two_rays_round_a_turning_mark() -> void:
	var b: RefCounted = TestGame.new()._board(["S.........", "..........", "..........", "..........", "..........", "..........", "..........", "..........", "D........."])
	b.marks.append(Vector2i(5, 4))
	var o := Vector2(5.25, 4.125)
	b.legs.assign([[] as Array[Vector2i], [] as Array[Vector2i], [Vector2i(0, 8)] as Array[Vector2i]])
	b.leg_gates.assign([PackedVector2Array([o, o + Vector2(1000, 0)]), PackedVector2Array([o, o + Vector2(0, -1000)]), PackedVector2Array()])
	var up: Array[Vector2i] = [Vector2i(7, 4), Vector2i(7, 3), Vector2i(7, 2)]
	check(b.leg_after(0, Vector2i(7, 5), up) == 1, "north, east of the mark: halfway round, not rounded")
	check(b.leg_after(1, Vector2i(7, 2), [Vector2i(6, 2), Vector2i(5, 2), Vector2i(4, 2)] as Array[Vector2i]) == 2, "then west over the top: rounded")
	check(b.leg_after(0, Vector2i(7, 2), [Vector2i(6, 2), Vector2i(5, 2), Vector2i(4, 2)] as Array[Vector2i]) == 0, "over the top without coming up the east side first: not rounded")
	check(b.first_gate(0) and not b.first_gate(1) and b.shown_leg(3) == 2, "one mark, shown as one leg")


func test_circuit_gates_point_away_from_the_neighbours() -> void:
	var b: RefCounted = Setup.named("standard", {"voyage": "circuit_1", "rules": "v3"}).board()
	var sq := Vector2(b.legs[0][0])
	var m: Array[Vector2] = [sq, Vector2(b.marks[0]), Vector2(b.marks[1]), Vector2(b.marks[2]), sq]
	for k in 3:
		var first: PackedVector2Array = b.leg_gates[1 + 2 * k]
		var second: PackedVector2Array = b.leg_gates[2 + 2 * k]
		check((first[1] - first[0]).normalized().dot((m[k + 1] - m[k + 2]).normalized()) > 0.999, "mark %d: first ray away from the next point" % k)
		check((second[1] - second[0]).normalized().dot((m[k + 1] - m[k]).normalized()) > 0.999, "mark %d: second ray away from the previous point" % k)


func test_rounding_is_never_undone() -> void:
	var g := Game.new(_gated(), Setup.named("standard", {"map": "standard_1", "voyage": "out_and_back_v3", "rules": "v3"}).rules, 1)
	g.wind = 0  # from the north: east and west are reaches
	g.players[0].pos = Vector2i(6, 1)
	var t := Game.Turn.new()
	t.heading = W
	check(g.play(t) == "", "a reach west is legal")
	check(g.players[0].leg == 1, "crossing the ray rounds the mark: leg %d" % g.players[0].leg)
	g.current = 0
	g.wind = 0
	t.heading = E
	g.play(t)
	check(g.players[0].leg == 1, "sailing back across the ray doesn't undo it: leg %d" % g.players[0].leg)


func test_circuit_start_line_faces_the_route() -> void:
	var b: RefCounted = Setup.named("standard", {"voyage": "circuit_1", "rules": "v3"}).board()
	var sq: Vector2i = b.legs[0][0]
	check(b.legs.size() == 8 and b.legs[7] == b.legs[0] and b.shown_leg(8) == 5, "start square, A, B, C (two gates each), home: %d legs" % b.legs.size())
	check(b.marks.has(sq + Vector2i(0, 1)) and b.marks.has(sq + Vector2i(0, -1)), "a vertical line: ends north and south of the square")
	check(b.start_blocks == b.beach and b.beach.size() == 5, "the grid is the 5 beach slots: %s" % [b.start_blocks])
	for k in b.beach.size():
		var s: Vector2i = b.beach[k]
		check(s.x == sq.x + 6 and s.y == sq.y - 4 + 2 * k, "slots 2 apart in a line behind the square (east): %s" % s)
		for w in 8:
			var moves := 0
			for hd in 8:
				moves += 1 if not Rules.path(b, s, hd, w).is_empty() else 0
			check(moves > 0, "slot %s can sail off in wind %d" % [s, w])
		check(not b.is_open(s) and b.can_leave(s), "a slot can be left, never entered: %s" % s)
		check(b.is_land(s + b.beach_land) and b.shore[2 * (s.y * 2 * b.width + s.x + 1)] == 1, "sand behind slot %s" % s)
	var both: Array[Vector2i] = b.line_squares()
	check(both[0] == sq and both[1] == sq, "one square is start and finish: %s" % [b.line_squares()])
	var ways: Array[Vector2i] = b.approaches(sq)
	check(ways.size() == 6, "entered from the 3 blocks either side of the line: %s" % [ways])
	for w in ways:
		check(w.x != sq.x, "no approach through a line end: %s" % w)


func test_route_line_rounds_marks_and_stays_off_land() -> void:
	var b: RefCounted = Setup.named("standard", {"voyage": "circuit_1", "rules": "v3"}).board()
	var line := Route.line(b)
	check(line.size() > 10 and line[0] == Vector2(b.legs[0][0]) and line[-1] == Vector2(b.legs[0][0]), "the route leaves and returns to the start square")
	var leg := 1
	for k in range(1, line.size()):
		var q := Vector2i(line[k].round())
		check(b.in_bounds(q) and not b.is_land(q), "route point %s is off land" % line[k])
		while leg < 7 and Rules.crosses(b.leg_gates[leg], line[k - 1], line[k]):
			leg += 1
	check(leg == 7, "the curve itself crosses each gate the right way, in order: %d of 6" % (leg - 1))


func test_solver_matches_fixed_wind_turns_on_gates() -> void:
	var s: RefCounted = Setup.named("standard", {"voyage": "circuit_1", "rules": "v3"})
	s.rules.wind_cards = 0
	s.rules.spinnakers = 0
	s.rules.max_spinnakers = 0
	s.rules.shift_chance = 0.0
	var b: RefCounted = s.board()
	var bot := Solver.new(b, s.rules, 1)
	for w: int in [0, 3, 6]:
		var best := INF
		for st: Vector2i in b.start_blocks:
			best = minf(best, bot.value_at(bot._v[0], st, w, 0, 0, false))
		check(is_equal_approx(best, float(Voyage.fewest_turns(b, w))), "wind %d: solver %.2f, breadth-first %d" % [w, best, Voyage.fewest_turns(b, w)])

