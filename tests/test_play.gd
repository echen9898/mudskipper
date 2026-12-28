extends "res://tests/test_case.gd"
## The play scene's mouse aiming and camera, and the runway lights
## (context section 18).

const Play := preload("res://presentation/play.gd")
const BoardView := preload("res://presentation/board_view.gd")
const PackLoader := preload("res://presentation/pack_loader.gd")
const N := 0
const NE := 1
const E := 2
const W := 6


func test_aim_picks_closest_heading() -> void:
	# block units: (1, -1) is the NE block diagonal, though 32 x 18 px on screen
	check(Play.pick_heading(Vector2(2, -2)) == NE, "the block diagonal aims NE")
	check(Play.pick_heading(Vector2(2, -0.3)) == E, "a little above east aims E")
	check(Play.pick_heading(Vector2(0.2, -3)) == N, "nearly straight up aims N")
	check(Play.pick_heading(Vector2(-3, 0.5)) == W, "a little below west aims W")
	check(Play.pick_heading(Vector2(0.1, 0)) == -1, "on the boat no heading is picked")


func test_hop_ends_and_pulls_back() -> void:
	var a := Vector2(0, 0)
	var b := Vector2(2000, 0)
	var start: Array = Play.hop_frame(a, b, 1.0, 1.0, 0.4, 0.0)
	var end: Array = Play.hop_frame(a, b, 1.0, 1.0, 0.4, 1.0)
	var mid: Array = Play.hop_frame(a, b, 1.0, 1.0, 0.4, 0.5)
	check(start[0] == a and is_equal_approx(start[1], 1.0), "starts where it was")
	check(end[0] == b and is_equal_approx(end[1], 1.0), "ends on the boat at the player's zoom")
	check(is_equal_approx(mid[1], 0.4), "pulls back to the fit zoom half way: %s" % mid[1])
	var pan: Array = Play.hop_frame(a, b, 1.0, 1.0, 99.0, 0.5)
	check(is_equal_approx(pan[1], 1.0), "a pan keeps the zoom")


func test_runway_pulse_runs_out_from_the_boat() -> void:
	var s := BoardView.PULSE_STEP
	check(BoardView.pulse_at(s, 0) > 0.9, "tile 0 glows first")
	check(BoardView.pulse_at(s, 2) == 0.0, "tile 2 is still dark then")
	check(BoardView.pulse_at(3 * s, 2) > 0.9, "the glow reaches tile 2 two steps later")
	check(BoardView.pulse_at(5 * s, 2) == 0.0, "and has passed it after")


## The states and headings of a turn's frames, e.g. "sail 22.5".
static func _states(frames: Array) -> Array:
	return frames.map(func(f: Array) -> String: return "%s %s" % [f[0], f[1].heading])


func test_turn_swings_the_shorter_way() -> void:
	# heading N to NW, wind from N: two hull steps anticlockwise, trims following
	var r: Array = BoardView.turn_frames(0.0, 0.0, false, 315.0, -45.0, false)
	check(_states(r[0]) == ["sail 337.5", "sail 315.0"], "through 337.5: %s" % [_states(r[0])])
	check(r[0][0][1].wind == -22.5 and r[1] == [315.0, -45.0, false], "the angle follows the hull: %s" % [r])


func test_tack_has_no_boom_frames_and_gybe_does() -> void:
	# NE to NW through head to wind (wind N): a tack
	var tack: Array = BoardView.turn_frames(45.0, 45.0, false, 315.0, -45.0, false)
	check(tack[0].all(func(f: Array) -> bool: return f[0] == "sail"), "a tack only uses sail frames")
	# SE to SW through the run (wind N): a gybe, boom starboard to port
	var gybe: Array = BoardView.turn_frames(135.0, 135.0, false, 225.0, -135.0, false)
	var booms: Array = gybe[0].filter(func(f: Array) -> bool: return f[0] == "gybe").map(func(f: Array) -> float: return f[1].boom)
	check(booms == [60.0, 25.0, -25.0, -60.0], "the boom crosses from starboard to port: %s" % [booms])
	check(gybe[1] == [225.0, -135.0, false], "ends on port tack: %s" % [gybe[1]])


func test_wind_shift_eases_the_trim_and_spinnaker_goes_up_last() -> void:
	# heading S, wind N to NE: the hull stays, the trim steps 180 -> 135, then
	# the spinnaker goes up through its fill frames
	var r: Array = BoardView.turn_frames(180.0, 180.0, false, 180.0, 135.0, true)
	var winds: Array = r[0].map(func(f: Array) -> float: return f[1].wind)
	check(winds == [157.5, 135.0, 135.0, 135.0, 135.0], "trim, then hoist: %s" % [winds])
	check(r[0][-1][0] == "spin" and r[0][-1][1].fill == 0.75 and r[1][2], "hoist ends at 0.75, pose up: %s" % [r])
	var same: Array = BoardView.turn_frames(180.0, 180.0, false, 180.0, -180.0, false)
	check(same[0].is_empty(), "a run on either tack is already met")


func test_luff_loop_frames() -> void:
	check(BoardView.luff_frame(0.0) == 1 and BoardView.luff_frame(0.13) == 2 and BoardView.luff_frame(0.2) == 3, "frames 1, 2, 3 by their times")
	check(BoardView.luff_frame(0.29 + 0.01) == 1, "the loop wraps")
	check(BoardView.pose_frame([180.0, 180.0, true], 2)[0] == "spinluff", "a blanketed spinnaker flaps")


func test_coming_to_rest_lowers_then_turns_and_every_rest_frame_exists() -> void:
	# context section 31: sails drop in one in-between frame, then the bare
	# hull turns the shorter way (350 -> 45 through north) to face the shore
	var f: Array = BoardView.stow_frames(337.5, 45.0, true)
	check(f[0][0] == "moored" and f[0][1].hoist == 0.5 and f[0][1].heading == 337.5, "the sails drop first: %s" % [f[0]])
	var hs: Array = f.slice(1).map(func(x: Array) -> float: return x[1].heading)
	check(hs == [0.0, 22.5, 45.0] and f.slice(1).all(func(x: Array) -> bool: return x[1].hoist == 0.0), "then turns sails down: %s" % [hs])
	check(BoardView.stow_frames(90.0, 90.0, false).is_empty(), "nothing to play when already resting that way")
	var pack := PackLoader.new()
	check(pack.load_pack().is_empty(), "the pack loads")
	for k in 16:
		for hoist in [0.0, 0.5, 1.0]:
			check(pack.frame("boat/mudskipper", "moored", {"heading": k * 22.5, "hoist": hoist}, "classic") != null, "moored %s %s" % [k * 22.5, hoist])
		check(pack.frame("boat/mudskipper", "camp", {"heading": k * 22.5, "tent": 1.0}, "mudskipper") != null, "camp %s" % [k * 22.5])


func test_finished_boats_take_beach_slots_in_order() -> void:
	var v := BoardView.new()
	v._board = preload("res://core/board.gd").new(10, 10)
	v._board.beach.assign([Vector2i(1, 0), Vector2i(3, 0), Vector2i(5, 0)])
	# boat 0 still on its start slot (1, 0); 1 finished second, 2 first, 3 racing
	var ps := [{"pos": Vector2i(1, 0), "leg": 0, "place": 0}, {"pos": Vector2i(7, 7), "leg": 5, "place": 2}, {"pos": Vector2i(7, 7), "leg": 5, "place": 1}, {"pos": Vector2i(4, 4), "leg": 2, "place": 0}]
	check(v.beach_slot(ps, 2) == Vector2i(3, 0), "the first finisher takes the first free slot: %s" % v.beach_slot(ps, 2))
	check(v.beach_slot(ps, 1) == Vector2i(5, 0), "the second the next: %s" % v.beach_slot(ps, 1))
	check(v.beach_slot(ps, 3) == BoardView.NO_BLOCK, "a racing boat has none")
	var f: Array = v.finish_glide(ps, 2, Vector2i(6, 6), 0.75)
	check(f[0] == Vector2(7, 7) and f[1] == Vector2(3, 0) and is_equal_approx(f[2], 0.5), "second half of the finishing turn: square to slot: %s" % [f])
	v.free()


func test_clock_counts_to_dark_and_dawn() -> void:
	var Night := preload("res://tests/test_night.gd")
	var Game := preload("res://core/game.gd")
	var g: RefCounted = Game.new(preload("res://tests/test_game.gd").new()._board(["S" + ".".repeat(39)]), Night.new()._cfg(), 1)
	var seen: Array = []
	for r in range(1, 7):  # 2 day rounds (the last is dusk), 3 night rounds
		g.round_no = r
		seen.append(Play.clock(g))
	check(seen == [["day", 2], ["dusk", 1], ["night", 3], ["night", 2], ["night", 1], ["day", 2]], "day, dusk, night, day: %s" % [seen])
	g.cfg.day_rounds = 0
	g.cfg.night_rounds = 0
	check(Play.clock(g) == ["", 0], "no night rule: no clock")


func test_boards_are_built_once_per_run() -> void:
	var Launch := preload("res://presentation/launch.gd")
	var Setup := preload("res://core/setup.gd")
	var a: RefCounted = Launch.board_for(Setup.named("standard"))
	var b: RefCounted = Launch.board_for(Setup.named("standard"))
	check(a != null and a == b, "the second call reuses the first board")
	check(a.has_meta(preload("res://presentation/chart_view.gd").ROUTE_META), "with its chart route worked out")
	Launch.prefetch([Setup.named("standard")])  # cached: starts no thread
	Launch.join_all()


func test_empty_coves_get_their_baked_rocks() -> void:
	var Launch := preload("res://presentation/launch.gd")
	var Setup := preload("res://core/setup.gd")
	var BakedMap := preload("res://presentation/baked_map.gd")
	var board: RefCounted = Launch.board_for(Setup.named("standard"))
	var empty := BoardView.empty_coves(board)
	var used := 0
	for s: RefCounted in board.campsites:
		used += 1 if board.coves.has(s.pos) else 0
	check(not empty.is_empty() and empty.size() == board.coves.size() - used, "every cove that isn't a campsite, and only those: %d of %d" % [empty.size(), board.coves.size()])
	var baked := BakedMap.new()
	check(baked.load_map(BakedMap.dir_for("circuit_1"), board, BoardView.BLOCK) == "", "the standard map's bake loads")
	var piles := 0
	for b: Vector2i in board.coves:
		var s: Sprite2D = baked.cove_rocks(b)
		piles += 1 if s != null else 0
		if s != null:
			s.free()
	check(piles == board.coves.size(), "the bake has a rock pile for every cove: %d of %d" % [piles, board.coves.size()])
	check(baked.cove_rocks(Vector2i(0, 0)) == null, "and none off the coves")
	baked.free()


func test_continue_picks_the_newest_save_slot() -> void:
	var Launch := preload("res://presentation/launch.gd")
	var dir := "user://test_saves/"
	for i in Launch.SLOTS:
		DirAccess.remove_absolute(Launch.slot_file(i, dir))
		DirAccess.remove_absolute(Launch.shot_file(i, dir))
	check(Launch.newest_slot(dir) == -1, "no saves: no slot")
	var shot := Image.create(640, 400, false, Image.FORMAT_RGB8)
	for slot: int in [1, 3, 0]:  # written in this order, a moment apart
		Launch.write_slot(slot, {"args": PackedStringArray(["--setup=standard"]), "state": {"round_no": slot + 10}}, shot, dir)
		OS.delay_msec(5)
	check(Launch.newest_slot(dir) == 0, "the slot written last: %d" % Launch.newest_slot(dir))
	var d := Launch.read_slot(3, dir)
	check(d.state.round_no == 13 and d.args == PackedStringArray(["--setup=standard"]), "a slot reads back: %s" % [d])
	check(Launch.read_slot(2, dir).is_empty(), "an unwritten slot is empty")
	check(Launch.slot_shot(1, dir) != null and Launch.slot_shot(1, dir).get_width() == Launch.SHOT_WIDTH, "its screenshot is kept, scaled down")
	Launch.write_slot(3, {"args": PackedStringArray(), "state": {}}, null, dir)
	check(Launch.newest_slot(dir) == 3, "overwriting a slot makes it the newest")
	check(Launch.slot_shot(3, dir) == null, "an overwrite without a picture drops the old one")
	Launch.write_slot(Launch.AUTOSAVE, {"args": PackedStringArray(), "state": {}, "facing": 2}, null, dir)
	check(Launch.newest_slot(dir) == Launch.AUTOSAVE, "Continue picks the autosave when it is newest")
	check(int(Launch.read_slot(Launch.AUTOSAVE, dir).facing) == 2, "a save keeps the camera facing")
	for i in Launch.SLOTS + 1:
		DirAccess.remove_absolute(Launch.slot_file(i, dir))
		DirAccess.remove_absolute(Launch.shot_file(i, dir))
