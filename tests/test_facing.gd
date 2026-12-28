extends "res://tests/test_case.gd"
## The camera's four facings (context section 39, J): the board-to-screen
## transform, its inverse, and the mouse aiming through it.

const Facing := preload("res://presentation/facing.gd")
const Play := preload("res://presentation/play.gd")
const Rules := preload("res://core/rules.gd")
const BLOCK := Vector2(32, 18)
const SIZE := Vector2i(7, 4)  # a board wider than tall, so E and W swap the sides


func test_block_to_screen_round_trip() -> void:
	for f in 4:
		var vs := Facing.view_size(f, SIZE)
		var seen := {}
		for y in SIZE.y:
			for x in SIZE.x:
				var b := Vector2(x, y)
				var v := Facing.to_view(b, f, SIZE)
				check(v.x >= 0 and v.y >= 0 and v.x < vs.x and v.y < vs.y, "facing %d: block %s lands at %s, outside the %s view" % [f, b, v, vs])
				seen[v] = true
				var at := (v + Vector2(0.5, 0.5)) * BLOCK  # world px, as BoardView.px
				var back := Facing.to_board(at / BLOCK - Vector2(0.5, 0.5), f, SIZE)  # as BoardView.board_at
				check(back.is_equal_approx(b), "facing %d: block %s comes back as %s" % [f, b, back])
		check(seen.size() == SIZE.x * SIZE.y, "facing %d: two blocks share a view block" % f)
	check(Facing.to_view(Vector2(2, 1), 0, SIZE) == Vector2(2, 1), "facing N is the board as it is")
	check(Facing.view_size(1, SIZE) == Vector2i(4, 7), "facing E swaps width and height")


func test_directions_turn_with_the_blocks() -> void:
	for f in 4:
		for d in 8:
			var step := Vector2(Rules.DIRS[d])
			var p := Vector2(3, 2)
			var moved := Facing.to_view(p + step, f, SIZE) - Facing.to_view(p, f, SIZE)
			check(moved.is_equal_approx(Facing.dir_to_view(step, f)), "facing %d: step %d turns to %s, the blocks to %s" % [f, d, Facing.dir_to_view(step, f), moved])
			check(Vector2(Rules.DIRS[Facing.dir_index_to_view(d, f)]) == moved, "facing %d: compass step %d is screen step %d" % [f, d, Facing.dir_index_to_view(d, f)])
			check(Facing.dir_index_to_board(Facing.dir_index_to_view(d, f), f) == d, "facing %d: step %d round trip" % [f, d])
			check(Facing.dir_to_board(Facing.dir_to_view(step, f), f).is_equal_approx(step), "facing %d: offset round trip" % f)
	# facing E: east is up the screen, north to the left
	check(Facing.dir_to_view(Vector2(1, 0), 1) == Vector2(0, -1), "facing E: east points up")
	check(Facing.dir_to_view(Vector2(0, -1), 1) == Vector2(-1, 0), "facing E: north points left")


func test_mouse_aims_the_board_heading_in_every_facing() -> void:
	for f in 4:
		for d in 8:
			# the mouse two blocks out along the heading as the screen shows it
			var screen := Facing.dir_to_view(Vector2(Rules.DIRS[d]), f) * 2.0
			check(Play.board_heading(screen, f) == d, "facing %d: aiming along heading %d picks %d" % [f, d, Play.board_heading(screen, f)])
	check(Play.board_heading(Vector2(0, -2), 1) == 2, "facing E: mouse straight up aims east")
	check(Play.board_heading(Vector2(0.1, 0.1), 2) == -1, "on the boat: no heading")
