extends "res://tests/test_case.gd"
## Movement rules and the course check, on small hand-made boards.

const Board := preload("res://core/board.gd")
const Rules := preload("res://core/rules.gd")
const Course := preload("res://core/course.gd")
const N := 0
const NE := 1
const E := 2
const SE := 3
const S := 4
const W := 6
const NW := 7


## A board from text rows: '#' land, 'M' a mark, anything else water.
func _board(rows: Array[String]) -> RefCounted:
	var b := Board.new(rows[0].length(), rows.size())
	var mask := PackedByteArray()
	for y in rows.size():
		for x in rows[y].length():
			mask.append(1 if rows[y][x] == "#" else 0)
			if rows[y][x] == "M":
				b.marks.append(Vector2i(x, y))
	b.set_land(mask)
	return b


func test_blocks_by_point_of_sail() -> void:
	# wind from the north: cannot sail N; beat NE, beam reach E, broad reach SE, run S
	var got: Array[int] = []
	for h in [N, NE, E, SE, S, 5, W, NW]:
		got.append(Rules.blocks_for(h, N))
	check(got == [0, 1, 2, 3, 3, 3, 2, 1], "blocks for wind from N: %s" % [got])
	check(Rules.blocks_for(SE, NW) == 3 and Rules.blocks_for(NW, NW) == 0, "wind from NW: run SE is 3, NW is upwind")


func test_move_blocked_by_land_and_squeeze() -> void:
	var b := _board(["....", ".#..", "....", "#..."])
	check(Rules.path(b, Vector2i(0, 1), E, N).is_empty(), "land on the first block: the heading is illegal")
	check(Rules.path(b, Vector2i(2, 0), S, N).size() == 3, "a run south of 3 blocks is clear")
	var sq := _board(["#.", ".#"])
	check(Rules.path(sq, Vector2i(0, 1), NE, N).is_empty(), "a diagonal step may not squeeze between two land blocks")


func test_partial_move_stops_short() -> void:
	# wind from N: a run south is 3 blocks, a broad reach SE 3
	var b := _board(["....", "....", "#...", "....", "..#.", "...."])
	var run := Rules.path(b, Vector2i(2, 1), S, N)
	check(run == ([Vector2i(2, 2), Vector2i(2, 3)] as Array[Vector2i]), "a run into land stops on the block before it: %s" % [run])
	var boat := Rules.walk(b, Vector2i(3, 0), S, 3, [Vector2i(3, 2)] as Array[Vector2i])
	check(boat == ([Vector2i(3, 1)] as Array[Vector2i]), "a boat in the way stops the move before it: %s" % [boat])
	var edge := Rules.path(b, Vector2i(3, 4), SE, N)
	check(edge.is_empty(), "the board edge on the first step: illegal")
	var down := Rules.path(b, Vector2i(1, 3), S, N)
	check(down == ([Vector2i(1, 4), Vector2i(1, 5)] as Array[Vector2i]), "the board edge stops the move short: %s" % [down])
	var sq := _board(["....", "....", ".#..", "#..."])
	var cut := Rules.path(sq, Vector2i(2, 0), 5, N)  # SW broad reach: squeezes between (1,2) and (0,3)
	check(cut == ([Vector2i(1, 1), Vector2i(0, 2)] as Array[Vector2i]), "a corner squeeze stops the move before it: %s" % [cut])


func test_land_corners_follow_blocks() -> void:
	var b := _board(["...", ".#.", "..."])
	check(b.corner(3, 3) == 1, "a land block's centre corner is land")
	check(b.corner(2, 3) == 0 and b.corner(2, 2) == 0, "edge and corner points next to water stay water")


func test_round_mark_to_port() -> void:
	# start line across row 6's top; the mark's gate is a ray pointing north
	var rows: Array[String] = [
		"........",
		"........",
		"...M....",
		"........",
		"........",
		"........",
		"........",
		"........",
	]
	var b := _board(rows)
	var a := Vector2(0.6, 5.5)
	var z := Vector2(6.6, 5.5)
	b.gates.assign([PackedVector2Array([a, z]), PackedVector2Array([Vector2(3.25, 2), Vector2(3.25, -1000)]), PackedVector2Array([z, a])])
	for x in range(1, 7):
		b.start_blocks.append(Vector2i(x, 6))
	check(Course.fewest_turns(b, E) > 0, "open water: the course can be sailed")
	# wall off the west side of the mark from the top edge down to the start
	# line, so the only way round is eastward over the top, which is starboard
	rows[0] = "###....."
	rows[1] = "###....."
	rows[2] = "###M...."
	rows[3] = "###....."
	var blocked := _board(rows)
	blocked.gates = b.gates
	blocked.start_blocks = b.start_blocks
	check(Course.fewest_turns(blocked, E) == -1, "the mark can only be passed on starboard, so the course is impossible")
