extends "res://tests/test_case.gd"
## Version 0 rules engine on small hand-made boards.

const Board := preload("res://core/board.gd")
const Game := preload("res://core/game.gd")
const GameConfig := preload("res://core/game_config.gd")
const Voyage := preload("res://core/voyage.gd")
const Setup := preload("res://core/setup.gd")
const N := 0
const NE := 1
const E := 2
const SE := 3
const S := 4
const W := 6
const NW := 7


## A board from text rows: '#' land, 'D' destination, 'A' anchor, 'C' a
## campsite, 'S' a start block, anything else water. Start blocks are listed
## in reading order, so player k starts on the k-th 'S' when all are used.
func _board(rows: Array[String]) -> RefCounted:
	var b := Board.new(rows[0].length(), rows.size())
	var mask := PackedByteArray()
	var sites: Array[Vector2i] = []
	var dest: Array[Vector2i] = []
	for y in rows.size():
		for x in rows[y].length():
			var c := rows[y][x]
			mask.append(1 if c == "#" else 0)
			var at := Vector2i(x, y)
			match c:
				"D": dest.append(at)
				"A": b.anchors.append(at)
				"C": sites.append(at)
				"S": b.start_blocks.append(at)
	b.set_land(mask)
	b.legs.append(dest)
	for s in sites:
		b.campsites.append(Voyage.make_site(b, s))
	return b


## A game with one card type in the deck, so draws are known.
func _game(rows: Array[String], players: int, card: String = "cocoa") -> RefCounted:
	var cfg := GameConfig.new()
	cfg.deck = {card: 5}
	return Game.new(_board(rows), cfg, players)


func _turn(heading: int, wind_cards: int = 0) -> RefCounted:
	var t := Game.Turn.new()
	t.heading = heading
	t.wind_cards = wind_cards
	return t


func test_energy_by_point_of_sail_and_tired_penalty() -> void:
	var g := _game(["..........", "S........."], 1)
	g.wind = N
	check(g.play(_turn(NE)) == "", "a beat is legal")
	check(g.players[0].energy == 8, "a beat costs 2 energy: %d" % g.players[0].energy)
	g.players[0].energy = 0
	var x: int = g.players[0].pos.x
	check(g.play(_turn(E)) == "", "a beam reach is legal when tired")
	check(g.players[0].pos.x == x + 1, "out of energy, a beam reach moves 1 block, not 2")
	check(g.players[0].stats.tired_moves == 1, "the tired move is counted")


func test_adrift_drifts_downwind_and_gains_energy() -> void:
	var g := _game(["S.........", "..........", "..#......."], 1)
	g.cfg.drift_energy = 2
	g.wind = N
	g.players[0].energy = 0
	check(g.play(_turn(E)) == "", "an adrift turn is legal whatever the heading")
	check(g.players[0].pos == Vector2i(0, 1) and g.players[0].energy == 2, "drifts 1 block downwind and gains 2: %s" % g.players[0].pos)
	check(g.players[0].stats.drifts == 1 and g.players[0].stats.tired_moves == 0, "counted as a drift")
	g.players[0].pos = Vector2i(2, 1)
	g.players[0].energy = 0
	check(g.play(_turn(E, 0)) == "" and g.players[0].pos == Vector2i(2, 1), "land downwind: the boat stays put")
	g.players[0].energy = 0
	check(g.play(_turn(E, 2)) == "" and g.players[0].pos == Vector2i(1, 1), "a wind card steers the drift: wind E drifts W")


func test_weather_track_shifts_the_wind() -> void:
	var cfg := GameConfig.new()
	cfg.shift_track = 2
	cfg.shift_bag = [-1]
	var g := Game.new(_board(["S.........", ".........."]), cfg, 1)
	check(g.next_shift == -1, "the coming shift is known from the start")
	var w0: int = g.wind
	for k in 2:  # two rounds advance the track by at least 2
		g.players[0].pos = Vector2i(0, 0)
		check(g.play(_turn(E)) == "", "a run east is legal")
	check(g.wind == posmod(w0 - 1, 8) and g.track == 0, "the wind backs 45 degrees when the track fills: %d" % g.wind)


func test_spinnaker_runs_five_and_drops_on_a_reach() -> void:
	var g := _game(["S.........", "..........", ".........."], 1)
	g.wind = W
	var t := _turn(E)
	t.spinnaker = true
	check(g.play(t) == "", "raise a spinnaker on a run")
	check(g.players[0].pos == Vector2i(5, 0) and g.players[0].spinnakers == 2, "a spinnaker run is 5 blocks and uses one up: %s" % g.players[0].pos)
	check(g.play(_turn(S)) == "" and not g.players[0].spinnaker_up, "a beam reach drops the spinnaker")
	var bad := _turn(N)
	bad.spinnaker = true
	check(g.play(bad) != "", "no spinnaker on a beam reach")


func test_blanketing_loses_the_turn() -> void:
	# wind from N: P2 directly north of P1 blankets it
	var g := _game([".S....", ".S....", "......"], 2)
	g.wind = N
	g.current = 1
	check(g.must_pass() and g.blanketed(1), "P2 sits under P1's wind shadow")
	var before: Vector2i = g.players[1].pos
	check(g.play(_turn(E)) == "", "a blanketed turn is played as a pass")
	check(g.players[1].pos == before and g.players[1].stats.blanketed == 1, "the blanketed boat did not move")


func test_refused_turn_leaves_game_unchanged() -> void:
	var g := _game(["S.....", "......"], 1)
	g.wind = N
	var t := _turn(N, 0)
	check(g.play(t) != "", "straight upwind is refused")
	t = _turn(S, 3)  # wind to SE, a legal beat south, then no campsite
	t.camp = true
	check(g.play(t) != "", "camping off a campsite is refused")
	check(g.wind == N and g.players[0].wind_cards == 12 and g.current == 0 and g.events.is_empty(), "the refused turn changed nothing")


func test_camp_refill_by_exposure() -> void:
	# campsite with land to its north: wind from N blows off the land
	var rows: Array[String] = ["######", "..C...", "S.....", "......"]
	var g := _game(rows, 1)
	g.wind = N
	g.players[0].energy = 1
	g.players[0].pos = Vector2i(1, 2)
	var t := _turn(NE)
	t.camp = true
	check(g.play(t) == "", "beat onto the campsite and camp")
	check(g.must_pass(), "the night is a lost turn")
	g.play(Game.Turn.new())
	check(g.players[0].energy == 10 and g.players[0].site == -1, "a weather shore refills to full: %d" % g.players[0].energy)
	var lee := _game(rows, 1)
	lee.wind = S  # blowing straight onto the land
	lee.players[0].energy = 5
	lee.players[0].pos = Vector2i(0, 1)
	t = _turn(E)
	t.camp = true
	check(lee.play(t) == "", "camp on a lee shore")
	check(lee.players[0].refill == 5, "a lee shore refills half: %d" % lee.players[0].refill)


func test_raft_up_pays_the_host() -> void:
	var rows: Array[String] = ["######", "..C...", ".SS...", "......"]
	var g := _game(rows, 2)
	g.wind = N
	var t := _turn(NE)
	t.camp = true
	check(g.play(t) == "", "P1 camps")
	check(g.play(_turn(N, 1)) != "", "P2 can't sail onto a camped boat without camping")
	t = _turn(N, 1)  # wind to NE, so N is a 1-block beat onto the campsite
	t.camp = true
	check(g.play(t) == "", "P2 rafts up")
	check(g.players[1].wind_cards == 12 - 1 - 2 and g.players[0].wind_cards == 14, "2 wind cards go to the host")


func test_campsite_once_per_leg() -> void:
	# T is the turnaround; the campsite C sits on the way out and back
	var g := _game(["######", "..C.T.", "S.....", "......"], 1)
	g.board.legs.push_front([Vector2i(4, 1)] as Array[Vector2i])
	g.board.legs[1].assign([Vector2i(0, 3)])
	g.wind = N
	g.players[0].pos = Vector2i(1, 2)
	var t := _turn(NE)
	t.camp = true
	check(g.play(t) == "", "camp on the way out")
	g.play(Game.Turn.new())  # the night
	g.players[0].pos = Vector2i(1, 2)
	check(g.play(t) != "", "the same site is closed for the rest of the leg")
	g.players[0].pos = Vector2i(3, 1)
	g.play(_turn(E))
	check(g.players[0].leg == 1 and g.players[0].used_sites.is_empty(), "rounding the turnaround opens the sites again")
	g.players[0].pos = Vector2i(1, 2)
	check(g.play(t) == "", "the site can be used again on the next leg")


func test_move_stops_before_a_camped_boat() -> void:
	var g := _game(["######", "S.C...", "S.....", "......"], 2)
	g.wind = N
	g.players[0].pos = Vector2i(2, 1)
	g.players[0].site = 0  # P1 camped on the site
	g.players[1].pos = Vector2i(0, 1)
	check(g.move_path(1, E, N, false) == ([Vector2i(1, 1)] as Array[Vector2i]), "a beam reach stops before the camped boat")
	check(g.move_path(1, E, N, false, true) == ([Vector2i(1, 1), Vector2i(2, 1)] as Array[Vector2i]), "a reach ending on it may raft")
	g.players[1].pos = Vector2i(1, 1)
	check(g.move_path(1, E, N, false, true).is_empty(), "no stopping short on it to raft: the reach would sail on past")


func test_ripped_sail_and_damp_bag_cost_nights() -> void:
	var rows: Array[String] = ["######", "..C...", "S.....", "......"]
	var g := _game(rows, 1)
	g.wind = N
	g.players[0].pos = Vector2i(1, 2)
	g.players[0].ripped = true
	g.players[0].damp = true
	var t := _turn(NE)
	t.camp = true
	t.damp_night = true
	check(g.play(t) == "", "camp with a ripped sail and a damp bag")
	check(g.players[0].nights == 3, "1 night + 1 to sew the sail + 1 to dry the bag: %d" % g.players[0].nights)
	for k in 3:
		g.play(Game.Turn.new())
	check(not g.players[0].ripped and g.players[0].site == -1, "the sail is mended on breaking camp")


func test_anchor_draws_now_and_held_cards() -> void:
	var g := _game(["S.A.....", "........"], 1, "lobster_pot")
	g.wind = N
	g.play(_turn(E))
	check(g.players[0].skip == 2, "a lobster pot drawn on the anchor costs two turns")
	g.play(Game.Turn.new())
	g.play(Game.Turn.new())
	check(g.players[0].skip == 0 and not g.must_pass(), "free after two turns")
	var h := _game(["S.A.....", "........"], 1, "oars")
	h.wind = N
	h.play(_turn(E))
	check(h.players[0].hand == (["oars"] as Array[String]), "Out the oars is held")
	var row := Game.Turn.new()
	row.cards.assign([{"card": "oars", "heading": N}])
	check(h.play(row) != "", "can't row off the board")
	row.cards.assign([{"card": "oars", "heading": S}])
	h.players[0].pos = Vector2i(2, 0)
	check(h.play(row) == "" and h.players[0].pos == Vector2i(2, 1), "row 1 block")
	check(h.players[0].hand.is_empty() and h.players[0].energy == 7, "rowing costs 2 (beam reach 1 + row 2)")


func test_fog_moves_opponents_and_noreaster() -> void:
	var g := _game(["S.....", "......", "S.....", "......"], 2)
	g.wind = N
	g.players[0].hand.append("fog")
	var t := _turn(E)
	t.cards.assign([{"card": "fog", "moves": {1: E}}])
	check(g.play(t) == "", "fog settles")
	check(g.players[1].pos == Vector2i(2, 2), "P2 sailed 2 east in the fog: %s" % g.players[1].pos)
	g.players[1].hand.append("noreaster")
	t = _turn(E)
	t.cards.assign([{"card": "noreaster"}])
	check(g.play(t) == "", "nor'easter")
	check(g.wind == NE and g.players[0].energy == 8, "wind swings NE and the other boat loses 1 energy: %d" % g.players[0].energy)


func test_destination_finishes_and_game_ends() -> void:
	var g := _game(["S..D", "...."], 1)
	g.wind = N
	check(g.play(_turn(E)) == "", "reach east")
	check(g.players[0].place == 0, "2 blocks short")
	g.players[0].pos = Vector2i(1, 0)
	g.play(_turn(E))
	check(g.players[0].place == 1 and g.is_over(), "reaching the destination finishes the game")


func test_route_legs_in_order() -> void:
	var g := _game(["S.T.....", "........"], 1)
	g.board.legs.push_front([Vector2i(2, 0)] as Array[Vector2i])  # T: reach before the destination
	g.board.legs[1].assign([Vector2i(0, 1)])  # finish back beside the start
	g.wind = N
	check(g.play(_turn(E)) == "", "reach east through the turnaround")
	check(g.players[0].leg == 1 and g.players[0].place == 0, "passing the turnaround moves on a leg: leg %d" % g.players[0].leg)
	g.players[0].pos = Vector2i(2, 1)
	g.play(_turn(6))
	check(g.players[0].place == 1, "the home area finishes once the turnaround is behind")
	var h := _game(["S.T.....", "........"], 1)
	h.board.legs.push_front([Vector2i(2, 0)] as Array[Vector2i])
	h.board.legs[1].assign([Vector2i(1, 1)])
	h.wind = N
	h.players[0].pos = Vector2i(3, 1)
	h.play(_turn(6))
	check(h.players[0].place == 0, "the home area doesn't finish before the turnaround")


func test_out_and_back_voyage() -> void:
	var b: RefCounted = Setup.named("standard", {"voyage": "out_and_back"}).board()
	check(b.legs.size() == 2, "out and back has 2 legs: %d" % b.legs.size())
	var turns: Array[int] = []
	for w in 8:
		turns.append(Voyage.fewest_turns(b, w))
	check(not turns.has(-1) and turns.min() > 20, "out and back is long and sailable in every wind: %s" % [turns])


func test_voyage_on_standard_board() -> void:
	var b: RefCounted = Setup.named("standard").board()
	check(b.marks.is_empty() and b.legs.size() == 1 and not b.legs[0].is_empty(), "marks replaced by a destination")
	check(b.campsites.size() >= 6 and b.anchors.size() >= 4, "%d campsites, %d anchors" % [b.campsites.size(), b.anchors.size()])
	var turns: Array[int] = []
	for w in 8:
		turns.append(Voyage.fewest_turns(b, w))
	check(not turns.has(-1), "the voyage can be sailed in every wind: %s" % [turns])


func test_bot_game_finishes() -> void:
	var b: RefCounted = Setup.named("standard").board()
	var cfg := GameConfig.new()
	var g := Game.new(b, cfg, 4)
	var bot := preload("res://core/bot.gd").new(b, cfg, 1)
	while not g.is_over():
		if g.play(bot.choose(g)) != "":
			check(g.play(bot.fallback(g)) == "", "the bot's fallback turn is legal")
	check(g.finished == 4, "four bots finish within the round cap (round %d)" % g.round_no)


func test_human_turn_drops_choices_that_dont_apply() -> void:
	var Play := load("res://presentation/play.gd")
	var g := _game(["######", "..C...", "S.....", "......"], 1)
	g.wind = N
	g.players[0].pos = Vector2i(1, 2)
	var tp: Array = Play.human_turn(g, NE, 0, true, true)
	check(not tp[0].spinnaker and tp[0].camp and tp[1][-1] == Vector2i(2, 1), "a beat onto the campsite: no spinnaker, camps")
	check(g.play(tp[0]) == "", "and the engine takes it")
	g = _game(["######", "..C...", "S.....", "......"], 1)
	g.wind = N
	g.players[0].pos = Vector2i(1, 2)
	tp = Play.human_turn(g, E, 0, true, true)
	check(not tp[0].spinnaker and not tp[0].camp, "a beam reach off the campsite: neither")
	tp = Play.human_turn(g, S, 0, true, false)
	check(tp[0].spinnaker and tp[0].heading == S, "a run raises the spinnaker")
	tp = Play.human_turn(g, E, 2, false, false)
	check(tp[0].wind_cards == 2 and tp[1].is_empty(), "two wind cards turn the wind to E: east is dead upwind")


func test_can_move_counts_winds_the_cards_reach() -> void:
	var Play := load("res://presentation/play.gd")
	# boxed in: open only to the north, which is dead upwind in a north wind
	var g := _game(["#.#", "#S#", "###"], 1)
	g.wind = N
	check(g.legal_headings(0, N).is_empty(), "no heading in the north wind")
	check(Play.can_move(g), "a wind card opens north")
	g.players[0].wind_cards = 0
	check(not Play.can_move(g), "with no cards the turn is lost")
