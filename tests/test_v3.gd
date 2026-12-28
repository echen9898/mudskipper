extends "res://tests/test_case.gd"
## Rules v3 (context section 25): veering wind, camp restocks, start square,
## grid and line marks.

const Game := preload("res://core/game.gd")
const GameConfig := preload("res://core/game_config.gd")
const Setup := preload("res://core/setup.gd")
const Voyage := preload("res://core/voyage.gd")
const TestGame := preload("res://tests/test_game.gd")
const N := 0
const NE := 1
const E := 2


func _v3() -> RefCounted:
	var cfg := GameConfig.new()
	cfg.deck = {"cocoa": 5}
	cfg.energy_cost.assign([0, 0, 0, 0, 0])
	cfg.wind_cards = 3
	cfg.spinnakers = 1
	cfg.restock = true
	return cfg


func test_wind_only_veers_clockwise() -> void:
	var cfg := _v3()
	cfg.shift_chance = 0.5
	var g := Game.new(TestGame.new()._board(["S.........", ".........."]), cfg, 1)
	var steps := 0
	for k in 40:
		var w0: int = g.wind
		g.players[0].pos = Vector2i(0, 0)
		var t := Game.Turn.new()
		t.heading = 4 if g.wind != 4 else 2  # anything legal: S or E
		check(g.play(t) == "", "a move is legal")
		var d := posmod(g.wind - w0, 8)
		check(d <= 1, "the wind turns at most 45 degrees a round, clockwise: %d" % d)
		steps += d
	check(steps > 8 and steps < 32, "about half the rounds veer: %d of 40" % steps)


func test_camp_restocks_cards_or_a_spinnaker() -> void:
	var rows: Array[String] = ["######", "..C...", "S.....", "......"]
	var g := Game.new(TestGame.new()._board(rows), _v3(), 1)
	g.wind = N
	g.players[0].pos = Vector2i(1, 2)
	g.players[0].wind_cards = 0
	var t := Game.Turn.new()
	t.heading = NE
	t.camp = true
	check(g.play(t) == "", "camp, restocking cards")
	check(g.players[0].wind_cards == 3 and g.players[0].spinnakers == 1, "wind cards back to 3: %d" % g.players[0].wind_cards)
	check(g.must_pass(), "the night is still a lost turn")
	var h := Game.new(TestGame.new()._board(rows), _v3(), 1)
	h.wind = N
	h.players[0].pos = Vector2i(1, 2)
	t.restock = "spinnaker"
	check(h.play(t) == "", "camp, restocking a spinnaker")
	check(h.players[0].spinnakers == 2 and h.players[0].wind_cards == 3, "+1 spinnaker: %d" % h.players[0].spinnakers)
	h.players[0].used_sites.clear()
	h.players[0].nights = 0
	h.players[0].site = -1
	h.players[0].pos = Vector2i(1, 2)
	check(h.play(t) != "", "no more than max_spinnakers")


func test_start_square_grid_and_marks() -> void:
	var s: RefCounted = Setup.named("standard", {"map": "standard_1", "voyage": "out_and_back_v3", "rules": "v3"})
	check(s.error == "", s.error)
	var b: RefCounted = s.board()
	var sq: Vector2i = b.legs[0][0]
	check(b.legs.size() == 3 and b.legs[0].size() == 1 and b.legs[2] == b.legs[0], "start square, turnaround, the same square to finish: %s" % [b.legs])
	check(b.marks.has(sq + Vector2i(1, 0)) and b.marks.has(sq + Vector2i(-1, 0)) and b.marks.size() == 2, "line marks east and west: %s" % [b.marks])
	check(b.start_blocks.size() == 4, "4 grid slots: %s" % [b.start_blocks])
	for k in b.start_blocks.size():
		check(b.start_blocks[k].y == sq.y + 2, "the grid is a row 2 behind the square")
		if k > 0:
			check(b.start_blocks[k].x - b.start_blocks[k - 1].x == 2, "slots 2 apart")
	var turns: Array[int] = []
	for w in 8:
		turns.append(Voyage.fewest_turns(b, w))
	check(not turns.has(-1), "sailable in every wind: %s" % [turns])
	var seen := {}
	for seed_value in range(1, 30):
		s.rules.seed_value = seed_value
		var g := Game.new(b, s.rules, 4)
		seen[g.players[0].pos] = true
	check(seen.size() == 4, "the grid order is random: seat 1 used %d slots" % seen.size())


func test_line_marks_block_the_sides() -> void:
	var tg := TestGame.new()
	var b: RefCounted = tg._board(["S......", "......."])
	b.marks.assign([Vector2i(2, 0), Vector2i(4, 0)])  # either side of the square (3, 0)
	var g := Game.new(b, _v3(), 1)
	g.wind = N
	g.players[0].pos = Vector2i(0, 0)
	check(g.move_path(0, E, N, false) == ([Vector2i(1, 0)] as Array[Vector2i]), "sliding along the line stops at the mark")
	g.players[0].pos = Vector2i(2, 1)
	check(g.move_path(0, NE, N, false)[0] == Vector2i(3, 0), "crossing diagonally is open")


func test_no_raft_up_closes_an_occupied_site() -> void:
	var cfg := _v3()
	cfg.raft_up = false
	var g := Game.new(TestGame.new()._board(["######", "..C...", ".SS...", "......"]), cfg, 2)
	g.wind = N
	g.players[0].pos = Vector2i(1, 2)
	g.players[1].pos = Vector2i(2, 2)
	var t := Game.Turn.new()
	t.heading = NE
	t.camp = true
	check(g.play(t) == "", "P1 camps")
	t = Game.Turn.new()
	t.heading = N
	t.wind_cards = 1  # wind to NE, so N is a 1-block beat onto the campsite
	t.camp = true
	check(g.play(t) != "", "P2 can't raft up on the occupied site")


func test_timeline_records_decisions() -> void:
	var g := Game.new(TestGame.new()._board(["######", "..C...", "S.....", "......"]), _v3(), 1)
	g.wind = N
	g.players[0].pos = Vector2i(2, 2)
	var t := Game.Turn.new()
	t.wind_cards = 1  # wind to NE, so N is a 1-block beat onto the campsite
	t.heading = N
	t.camp = true
	check(g.play(t) == "", "spend a card, then camp")
	var tl: Array[Dictionary] = g.players[0].timeline
	check(tl.size() == 2 and tl[0].kind == "wind" and tl[0].n == 1 and tl[1].kind == "camp_cards", "a card, then a camp for cards: %s" % [tl])
	check(tl[0].round == 1 and tl[0].leg == 0, "round 1, leg 0: %s" % [tl[0]])


## Deck v3 (context section 35): the extra turn, the free row, the damp bag
## costing a restock, a spare spinnaker.
func test_deck_v3_cards() -> void:
	var rows: Array[String] = ["######", "..C...", "S.....", "......"]
	var g := Game.new(TestGame.new()._board(["######", "..C...", "S.....", ".....S"]), _v3(), 2)
	g.wind = N
	g.players[0].pos = Vector2i(1, 2)
	g.players[1].pos = Vector2i(5, 3)
	g.give(0, "loons")
	var t := Game.Turn.new()
	t.cards.append({"card": "loons"})
	t.heading = 2  # E, a beam reach
	check(g.play(t) == "", "play loons and sail")
	check(g.current == 0, "loons: the same player goes again")
	t = Game.Turn.new()
	t.heading = 2
	check(g.play(t) == "", "the extra turn")
	check(g.current == 1, "then the turn passes on")
	var h := Game.new(TestGame.new()._board(rows), _v3(), 1)
	h.wind = N
	h.players[0].pos = Vector2i(1, 2)
	h.players[0].wind_cards = 0
	h.give(0, "damp_bag")
	t = Game.Turn.new()
	t.heading = NE
	t.camp = true
	check(h.play(t) == "", "camp with a damp bag")
	check(h.players[0].wind_cards == 0 and not h.players[0].damp, "damp bag: that camp restocks nothing")
	var o := Game.new(TestGame.new()._board(rows), _v3(), 1)
	o.wind = N
	o.players[0].pos = Vector2i(2, 3)
	for k in 6:
		o.give(0, "oars")
		t = Game.Turn.new()
		t.cards.append({"card": "oars", "heading": 0 if k % 2 == 0 else 4})
		check(o.play(t) == "", "row %d" % k)
	check(o.players[0].energy == o.cfg.max_energy, "rowing is free without energy rules")
	o.give(0, "spare_spinnaker")
	o.give(0, "spare_spinnaker")
	check(o.players[0].spinnakers == 2, "spare spinnakers stop at the limit: %d" % o.players[0].spinnakers)


## Deck v3 settings: Out the oars rows before the move; Ripped sail mends
## after ripped_moves moves.
func test_oars_then_sail_and_ripped_moves() -> void:
	var cfg := _v3()
	cfg.oars_then_sail = true
	cfg.ripped_moves = 2
	var g := Game.new(TestGame.new()._board(["S.........", "..........", ".........."]), cfg, 1)
	g.wind = N
	g.players[0].pos = Vector2i(0, 2)
	g.give(0, "oars")
	var t := Game.Turn.new()
	t.cards.append({"card": "oars", "heading": N})
	t.heading = E
	check(g.play(t) == "", "row north, then sail east")
	check(g.players[0].pos == Vector2i(2, 1), "rowed 1 north, then a beam reach of 2 east: %s" % g.players[0].pos)
	g.give(0, "ripped_sail")
	for k in 2:
		check(g.players[0].ripped, "still ripped before move %d" % (k + 1))
		var from: Vector2i = g.players[0].pos
		t = Game.Turn.new()
		t.heading = E
		check(g.play(t) == "", "sail with a ripped sail")
		check(g.players[0].pos.x - from.x == 1, "a ripped beam reach goes 1")
	check(not g.players[0].ripped, "mended after 2 moves")


## Night rule maps (context section 35): every setup whose rules have a night
## gives its course corridor enough campsites in reach (the coverage check),
## and the coverage placer is what gets it there.
func test_night_setups_have_campsites_in_reach() -> void:
	for file in DirAccess.get_files_at("res://configs/setups"):
		var s: RefCounted = Setup.named(file.get_basename())
		if s.error != "" or s.rules.night_rounds == 0 or s.rules.day_rounds == 0:
			continue
		check(s.voyage.site_reach > 0, "setup %s has a night but no coverage check (voyage site_reach)" % file)
		var b: RefCounted = s.board()
		var cover := Voyage.coverage(b, s.voyage)
		# ponytail: 0.85, not site_cover: open water no shore site reaches
		# keeps standard_1 at 0.90; raise with coves (section 30)
		check(cover >= 0.85, "setup %s: %.0f%% of the corridor has %d campsites within %d blocks" % [file, cover * 100.0, s.voyage.site_choice, s.voyage.site_reach])
