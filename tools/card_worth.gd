extends SceneTree
## What each Sailors' Luck card is worth, in turns (context section 35).
##
## Paired games: the deck is off for everyone, then each game is played once
## as is and once per card with one seat handed that card at round --round
## (default 3; held cards go to the hand and the bot plays them as it likes).
## Same seeds, so the two games are the same until the card. Worth = rounds
## the seat finished sooner (and places gained), averaged over games, seats
## taking turns. Unfinished boats count as finishing at the round cap.
##
## Usage: godot --headless --path . -s tools/card_worth.gd -- [--games=200]
##	[--players=4] [--round=3] [--setup=standard and the usual swaps]
##	[--cards=a,b (default: every card in the setup's deck)]

const Setup := preload("res://core/setup.gd")
const Game := preload("res://core/game.gd")
const Bots := preload("res://core/bots.gd")


func _initialize() -> void:
	var games := 200
	var n_players := 4
	var give_round := 3
	var cards: PackedStringArray = []
	var setup: RefCounted = Setup.from_args(OS.get_cmdline_user_args())
	if setup.error != "":
		printerr(setup.error)
		quit(1)
		return
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--games="):
			games = int(arg.trim_prefix("--games="))
		elif arg.begins_with("--players="):
			n_players = int(arg.trim_prefix("--players="))
		elif arg.begins_with("--round="):
			give_round = int(arg.trim_prefix("--round="))
		elif arg.begins_with("--cards="):
			cards = arg.trim_prefix("--cards=").split(",")
	if cards.is_empty():
		cards = PackedStringArray(setup.rules.deck.keys())
	var deck: Dictionary = setup.rules.deck
	setup.rules.deck = {}
	var board: RefCounted = setup.board()
	var bot: RefCounted = Bots.make(board, setup.rules, 1)
	print("%s, %d games, card handed over at round %d" % [setup.describe(), games, give_round])
	var base: Array = []  # per game: [finish round, place] of the receiving seat
	for g_idx in games:
		base.append(_play(board, setup.rules, bot, n_players, g_idx, "", give_round))
	var copies := 0
	var weighted := 0.0
	print("card              rounds sooner (sd)   places gained")
	for card in cards:
		var d_rounds: Array[float] = []
		var d_place := 0.0
		for g_idx in games:
			var r: Array = _play(board, setup.rules, bot, n_players, g_idx, card, give_round)
			d_rounds.append(float(base[g_idx][0] - r[0]))
			d_place += base[g_idx][1] - r[1]
		var mean: float = d_rounds.reduce(func(a: float, x: float) -> float: return a + x, 0.0) / games
		var sd := sqrt(d_rounds.reduce(func(a: float, x: float) -> float: return a + (x - mean) * (x - mean), 0.0) / maxf(games - 1, 1))
		print("%-17s %+6.2f (%4.2f)        %+5.2f" % [card, mean, sd, d_place / games])
		copies += deck.get(card, 0)
		weighted += mean * deck.get(card, 0)
	if copies > 0:
		print("deck average (by copies): %+.2f rounds per card drawn" % (weighted / copies))
	quit()


## Plays game g_idx; at the start of round give_round the receiving seat (g_idx
## mod players) gets `card` ("" = nothing). Returns [finish round, place].
func _play(board: RefCounted, rules: RefCounted, bot: RefCounted, n: int, g_idx: int, card: String, give_round: int) -> Array:
	rules.seed_value = g_idx + 1
	var g := Game.new(board, rules, n)
	bot.rng.seed = g_idx + 1
	var seat := g_idx % n
	var given := card == ""
	while not g.is_over():
		if not given and g.round_no >= give_round and g.current == seat:
			g.give(seat, card)
			given = true
		var err: String = g.play(bot.choose(g))
		if err != "":
			err = g.play(bot.fallback(g))
			assert(err == "", "fallback turn refused: " + err)
	var p: RefCounted = g.players[seat]
	return [p.finish_round if p.place > 0 else rules.max_rounds, p.place if p.place > 0 else n]
