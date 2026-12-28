extends "res://tests/test_case.gd"
## The night rule (context section 35, rules v4): day and night rounds, reefed
## moves, night camps earning points traded at leaving or dawn, the first
## player rotating each day.

const Game := preload("res://core/game.gd")
const GameConfig := preload("res://core/game_config.gd")
const TestGame := preload("res://tests/test_game.gd")
const N := 0
const NE := 1
const E := 2


func _cfg() -> RefCounted:
	var cfg := GameConfig.new()
	cfg.deck = {}
	cfg.energy_cost.assign([0, 0, 0, 0, 0])
	cfg.wind_cards = 3
	cfg.spinnakers = 1
	cfg.day_rounds = 2
	cfg.night_rounds = 3
	cfg.camp_max = 2
	cfg.wind_cards_max = 5
	cfg.dusk = 1
	return cfg


func _turn(heading: int) -> RefCounted:
	var t := Game.Turn.new()
	t.heading = heading
	return t


## Plays turns sailing east (or passing when the turn is lost) until round r.
func _sail_to_round(g: RefCounted, r: int) -> void:
	while g.round_no < r:
		check(g.play(_turn(E)) == "", "sailing east in round %d" % g.round_no)


func test_day_and_night_rounds() -> void:
	var g := Game.new(TestGame.new()._board(["S" + ".".repeat(39)]), _cfg(), 1)
	var nights: Array[bool] = []
	for r in range(1, 8):
		nights.append(g.is_night(r))
	check(nights == [false, false, true, true, true, false, false], "2 day rounds, 3 night rounds: %s" % [nights])
	check(g.rounds_to_dark() == 2, "2 rounds to dark at the start: %d" % g.rounds_to_dark())


func test_reefed_at_night_one_block_then_a_rest() -> void:
	var g := Game.new(TestGame.new()._board(["S" + ".".repeat(39), "." + ".".repeat(39)]), _cfg(), 1)
	g.wind = N
	_sail_to_round(g, 3)
	check(g.is_night(), "round 3 is night")
	var x0: int = g.players[0].pos.x
	var t := _turn(E)
	t.spinnaker = true
	check(g.play(t) != "", "no spinnaker at night")
	check(g.play(_turn(E)) == "", "a reefed move")
	check(g.players[0].pos.x == x0 + 1, "reefed: 1 block, not 2: %d" % (g.players[0].pos.x - x0))
	check(g.must_pass(), "the next night turn is a rest")
	check(g.play(_turn(E)) == "", "rest")
	check(g.players[0].pos.x == x0 + 1, "no move while resting")
	check(not g.must_pass(), "then it may move again")


func test_night_camp_earns_points_traded_at_dawn() -> void:
	var rows: Array[String] = ["######", "..C...", "S.....", "......"]
	var g := Game.new(TestGame.new()._board(rows), _cfg(), 1)
	g.wind = N
	g.players[0].pos = Vector2i(1, 2)
	g.players[0].wind_cards = 2
	var t := _turn(NE)
	t.camp = true
	check(g.play(t) != "", "no camping in daylight before dusk")
	g.round_no = 2  # dusk: the last day round
	check(g.play(t) == "", "camp at dusk, waiting for dark")
	check(g.players[0].site >= 0 and g.round_no == 3, "camped, night falls")
	check(not g.must_pass(), "at night a camper may stay or leave")
	check(g.play(Game.Turn.new()) == "", "stay")
	check(g.players[0].points == 1, "dusk earns nothing, night round 3 earns 1: %d" % g.players[0].points)
	check(g.play(Game.Turn.new()) == "", "stay")
	check(g.play(Game.Turn.new()) == "", "stay")
	check(g.players[0].stats.camps == 1, "one camp")
	check(g.round_no == 6 and not g.is_night(), "day breaks")
	check(g.players[0].site == -1, "the camp breaks at dawn")
	check(g.players[0].wind_cards == 4 and g.players[0].points == 0, "2 points traded for 2 wind cards: %d" % g.players[0].wind_cards)
	check(g.players[0].stats.nights_at_sea == 0, "a night at camp is not a night at sea")


func test_leave_camp_early_trading_for_a_spinnaker() -> void:
	var rows: Array[String] = ["######", "..C...", "S.....", "......"]
	var g := Game.new(TestGame.new()._board(rows), _cfg(), 1)
	g.wind = N
	g.players[0].pos = Vector2i(1, 2)
	g.round_no = 3
	var t := _turn(NE)
	t.camp = true
	t.restock = "spinnaker"
	check(g.play(t) == "", "camp at night")
	check(g.play(Game.Turn.new()) == "", "stay")
	check(g.players[0].points == 2, "2 points after two night rounds: %d" % g.players[0].points)
	var leave := _turn(E)
	leave.leave = true
	leave.restock = "spinnaker"
	check(g.play(leave) == "", "leave early")
	check(g.players[0].spinnakers == 2 and g.players[0].wind_cards == 3, "2 points for a spinnaker: %d spinnakers, %d cards" % [g.players[0].spinnakers, g.players[0].wind_cards])
	check(g.players[0].pos == Vector2i(3, 1), "then a reefed move of 1: %s" % g.players[0].pos)


func test_damp_camp_earns_nothing_and_cards_stop_at_the_limit() -> void:
	var rows: Array[String] = ["######", "..C...", "S.....", "......"]
	var g := Game.new(TestGame.new()._board(rows), _cfg(), 1)
	g.wind = N
	g.players[0].pos = Vector2i(1, 2)
	g.players[0].damp = true
	g.round_no = 3
	var t := _turn(NE)
	t.camp = true
	check(g.play(t) == "", "camp at night in a damp bag")
	_sail_to_round(g, 6)
	check(g.players[0].wind_cards == 3, "a damp camp trades nothing: %d" % g.players[0].wind_cards)
	var h := Game.new(TestGame.new()._board(rows), _cfg(), 1)
	h.wind = N
	h.players[0].pos = Vector2i(1, 2)
	h.players[0].wind_cards = 4
	h.round_no = 3
	check(h.play(t) == "", "camp at night with 4 cards")
	_sail_to_round(h, 6)
	check(h.players[0].wind_cards == 5, "cards stop at wind_cards_max: %d" % h.players[0].wind_cards)


func test_full_moon_sails_full_speed_at_night() -> void:
	var g := Game.new(TestGame.new()._board(["S" + ".".repeat(39), "." + ".".repeat(39)]), _cfg(), 1)
	g.wind = N
	g.round_no = 3
	g.give(0, "full_moon")
	var t := _turn(E)
	t.cards.append({"card": "full_moon"})
	check(g.play(t) == "", "play the full moon")
	check(g.players[0].pos.x == 2 and not g.must_pass(), "full speed and no rest: %s" % g.players[0].pos)


func test_first_player_rotates_each_day() -> void:
	var cfg := _cfg()
	cfg.rotate_first = true
	var g := Game.new(TestGame.new()._board(["S.S.S" + ".".repeat(35), "." + ".".repeat(39)]), cfg, 3)
	g.wind = N
	var order: Array[int] = []
	while g.round_no < 7:
		if g.round_no == 6:
			order.append(g.current)
		g.play(_turn(E) if not g.must_pass() else Game.Turn.new())
	check(order == [1, 2, 0], "on day 2, P2 moves first: %s" % [order])


## Play: a person's camp is offered only at dusk or at night (an illegal camp
## would be refused, and play would fall back to a bot move).
func test_play_offers_camp_only_at_dusk_or_night() -> void:
	var Play: GDScript = load("res://presentation/play.gd")
	var rows: Array[String] = ["######", "..C...", "S.....", "......"]
	var g := Game.new(TestGame.new()._board(rows), _cfg(), 1)
	g.wind = N
	g.players[0].pos = Vector2i(1, 2)
	check(not Play.human_turn(g, NE, 0, false, true)[0].camp, "no camp in full daylight")
	g.round_no = 2
	check(Play.human_turn(g, NE, 0, false, true)[0].camp, "camp at dusk")
	check(g.play(Play.human_turn(g, NE, 0, false, true)[0]) == "", "and the engine takes it")


## Save and load (pause menu): a game saved mid-race and loaded into a new
## game from the same setup carries on identically.
func test_save_and_load_carry_on_the_same() -> void:
	var rows: Array[String] = ["S" + ".".repeat(39), "." + ".".repeat(39)]
	var a := Game.new(TestGame.new()._board(rows), _cfg(), 1)
	a.wind = N
	for k in 4:
		a.play(_turn(E) if not a.must_pass() else Game.Turn.new())
	var saved := var_to_str(a.save_state())
	var b := Game.new(TestGame.new()._board(rows), _cfg(), 1)
	b.load_state(str_to_var(saved))
	for k in 4:
		var t: RefCounted = _turn(E) if not a.must_pass() else Game.Turn.new()
		a.play(t)
		b.play(t)
	check(a.players[0].pos == b.players[0].pos and a.round_no == b.round_no and a.wind == b.wind, "loaded game plays on the same: %s/%s r%d/%d" % [a.players[0].pos, b.players[0].pos, a.round_no, b.round_no])
