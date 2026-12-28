extends SceneTree
## Plays bot-only games under the version 0 rules and prints a balance report,
## for tuning game_config.gd and the voyage layout by reading text.
##
## Usage: godot --headless --path . -s tools/rollout.gd -- [--games=50]
##	[--players=4] [--setup=standard] [--map= --voyage= --rules= (swap one
##	part of the setup; core/setup.gd)] [--log (print the first game's events)]
##	[--spite=X (bots also turn the wind against rivals; bot.gd)]
##	[--trace=K (print the end of game K, e.g. one that hit the round cap)]
##	[--bot=fields|solver (default: the solver, bot 1, if the rules fit it;
##	context section 24)] [--bots=solver,fields,... (one per seat, for head
##	to head; overrides --bot)] [--out=path.json (metrics file; default
##	runs/<setup>_<time>.json, context section 25 step 3)]
##
## Game K is played with rules seed K and bot seed K, so the replay viewer can
## show it again: presentation/replay.tscn -- --game=K (same setup arguments).

const Setup := preload("res://core/setup.gd")
const Voyage := preload("res://core/voyage.gd")
const Game := preload("res://core/game.gd")
const Bot := preload("res://core/bot.gd")
const Solver := preload("res://core/solver.gd")
const Bots := preload("res://core/bots.gd")
const Rules := preload("res://core/rules.gd")


func _initialize() -> void:
	var games := 50
	var n_players := 4
	var show_log := false
	var spite := 0.0  # bot weight on hurting rivals with the wind (bot.gd)
	var trace := 0  # game seed whose last 30 events to print
	var bot_kind := ""
	var seat_kinds: PackedStringArray = []
	var out_path := ""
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
		elif arg.begins_with("--trace="):
			trace = int(arg.trim_prefix("--trace="))
		elif arg.begins_with("--spite="):
			spite = float(arg.trim_prefix("--spite="))
		elif arg.begins_with("--bots="):
			seat_kinds = arg.trim_prefix("--bots=").split(",")
		elif arg.begins_with("--bot="):
			bot_kind = arg.trim_prefix("--bot=")
		elif arg.begins_with("--out="):
			out_path = arg.trim_prefix("--out=")
		elif arg == "--log":
			show_log = true
	var board: RefCounted = setup.board()
	print(setup.describe())
	var fixed: Array[int] = []
	for w in 8:
		fixed.append(Voyage.fewest_turns(board, w))
	print("map seed %d: %d campsites, %d anchors, fewest turns by fixed wind N..NW %s" % [board.get_meta("seed"), board.campsites.size(), board.anchors.size(), fixed])
	if bot_kind == "":
		bot_kind = Bots.kind(setup.rules)
	if seat_kinds.is_empty():
		for k in n_players:
			seat_kinds.append(bot_kind)
	assert(seat_kinds.size() == n_players, "--bots needs one bot per seat")
	# one bot of each kind serves its seats: it reads the current player
	var kinds := {}
	for kind in seat_kinds:
		if not kinds.has(kind):
			kinds[kind] = Bots.make(board, setup.rules, 1) if kind == Bots.kind(setup.rules) else (Solver.new(board, setup.rules, 1) if kind == "solver" else Bot.new(board, setup.rules, 1))
			kinds[kind].spite = spite
			print("bot: %s%s" % [kind, " (solved in %.1f s)" % (kinds[kind].solve_ms / 1000.0) if kind != "fields" else ""])
	var seat_bots: Array[RefCounted] = []
	for kind in seat_kinds:
		seat_bots.append(kinds[kind])
	var first: Array[int] = []
	var last: Array[int] = []
	var unfinished := 0
	var capped: Array[int] = []  # game seeds that hit the round cap
	var refused := 0
	var wins := {}
	var kind_places := {}  # bot kind -> sum of finishing places (unfinished count as last)
	var totals := {}
	var cards := {}
	var rows: Array[Dictionary] = []  # one per game, for the metrics file
	for g_idx in games:
		setup.rules.seed_value = g_idx + 1  # Game reads it once, in _init
		var g := Game.new(board, setup.rules, n_players)
		var slots: Array[int] = []  # grid slot per seat, 0 = leftmost start block
		for p: RefCounted in g.players:
			slots.append(board.start_blocks.find(p.pos))
		for kind: String in kinds:
			kinds[kind].rng.seed = g_idx + 1
		var first_round := -1
		var r := 0  # round of the turn just played; play() may move round_no on
		while not g.is_over():
			r = g.round_no
			var bot: RefCounted = seat_bots[g.current]
			var err: String = g.play(bot.choose(g))
			if err != "":
				refused += 1
				if show_log and g_idx == 0:
					print("  refused: ", err)
				err = g.play(bot.fallback(g))
				assert(err == "", "fallback turn refused: " + err)
			if first_round < 0 and g.finished > 0:
				first_round = r
		if first_round > 0:
			first.append(first_round)
		if g.finished == n_players:
			last.append(r)
		else:
			unfinished += 1
			capped.append(g_idx + 1)
		for k in n_players:
			var p: RefCounted = g.players[k]
			if p.place == 1:
				wins[k + 1] = wins.get(k + 1, 0) + 1
			kind_places[seat_kinds[k]] = kind_places.get(seat_kinds[k], 0) + (p.place if p.place > 0 else n_players)
			for s: String in p.stats:
				totals[s] = totals.get(s, 0) + p.stats[s]
		for c: String in g.card_counts:
			cards[c] = cards.get(c, 0) + g.card_counts[c]
		var boats_row: Array[Dictionary] = []
		for k in n_players:
			var p: RefCounted = g.players[k]
			boats_row.append({"seat": k + 1, "slot": slots[k], "bot": seat_kinds[k], "place": p.place, "finish_round": p.finish_round, "stats": p.stats.duplicate(), "timeline": p.timeline.duplicate(true)})
		rows.append({"seed": g_idx + 1, "first_finish": first_round, "last_finish": r if g.finished == n_players else -1, "boats": boats_row})
		if show_log and g_idx == 0:
			print("\n".join(g.events))
		if g_idx + 1 == trace:
			print("\n".join(g.events.slice(-30)))
	var boats := games * n_players
	print("%d games, %d players" % [games, n_players])
	var summary := _summary(rows, n_players)
	print("rounds to the first finish: %s" % _spread(first))
	print("rounds to the last finish:  %s  (%d games hit the %d-round cap: %s)" % [_spread(last), unfinished, setup.rules.max_rounds, capped])
	print("wins by seat: %s" % [wins])
	if kinds.size() > 1:
		var avg := []
		for kind: String in kind_places:
			avg.append("%s %.2f" % [kind, float(kind_places[kind]) / (games * seat_kinds.count(kind))])
		print("mean place by bot: %s" % ", ".join(avg))
	var per := []
	for s: String in totals:
		per.append("%s %.1f" % [s, float(totals[s]) / boats])
	print("per boat per game: %s" % ", ".join(per))
	print("cards drawn: %s" % [cards])
	print("bot turns refused (then played plain): %d" % refused)
	print("ties: the winner's round is shared in %d of %d games" % [summary.ties.winner_shared, games])
	print("camps per boat (0/1/2/3+): %s" % [summary.camp_spread])
	for kind: String in summary.timing:
		var tm: Dictionary = summary.timing[kind]
		print("when %s: %d, at %.0f%% +- %.0f%% of the boat's race (fifths %s), by leg %s" % [kind, tm.count, 100 * tm.frac.mean, 100 * tm.frac.sd, tm.fifths, tm.by_leg])
	if out_path == "":
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://runs"))
		out_path = ProjectSettings.globalize_path("res://runs/%s_%s.json" % [setup.name, Time.get_datetime_string_from_system().replace(":", "")])
	var meta := {"setup": setup.name, "parts": setup.names, "map": _props(setup.map), "voyage": _props(setup.voyage), "rules": _props(setup.rules), "map_seed": board.get_meta("seed"), "games": games, "players": n_players, "seat_bots": seat_kinds, "spite": spite, "refused": refused, "cards_drawn": cards}
	var f := FileAccess.open(out_path, FileAccess.WRITE)
	assert(f != null, "can't write %s" % out_path)
	f.store_string(JSON.stringify({"meta": meta, "summary": summary, "games": rows}, "\t"))
	f.close()
	print("metrics: %s" % out_path)
	quit()


## The summary block of the metrics file, from the per-game rows: a _dist()
## for every per-game and per-boat number, wins by seat and grid slot, ties,
## the camp spread, and when each kind of decision is made (timing).
static func _summary(rows: Array[Dictionary], n_players: int) -> Dictionary:
	var first: Array = []
	var last: Array = []
	var margin: Array = []  # rounds from the first finish to the last
	var finish: Array = []  # every finished boat's finish round
	var per_boat := {}  # stat -> values, one per boat
	var spread := {"0": 0, "1": 0, "2": 0, "3+": 0}
	var seat_wins := {}
	var slot_wins := {}
	var winner_shared := 0  # games where another boat finished in the winner's round
	var timing := {}  # kind -> {rounds, fracs, legs}
	for row in rows:
		if row.first_finish > 0:
			first.append(row.first_finish)
		if row.last_finish > 0:
			last.append(row.last_finish)
			margin.append(row.last_finish - row.first_finish)
		var win_round := -1
		for b: Dictionary in row.boats:
			if b.place == 1:
				win_round = b.finish_round
				seat_wins[b.seat] = seat_wins.get(b.seat, 0) + 1
				slot_wins[b.slot] = slot_wins.get(b.slot, 0) + 1
		for b: Dictionary in row.boats:
			if b.place > 1 and b.finish_round == win_round:
				winner_shared += 1
				break
		for b: Dictionary in row.boats:
			if b.finish_round > 0:
				finish.append(b.finish_round)
			var spinnakers := 0
			for e: Dictionary in b.timeline:
				spinnakers += 1 if e.kind == "spinnaker" else 0
				var tm: Dictionary = timing.get_or_add(e.kind, {"rounds": [], "fracs": [], "legs": {}})
				for c in e.n:  # a wind entry counts each card
					tm.rounds.append(e.round)
					if b.finish_round > 0:
						tm.fracs.append(float(e.round) / b.finish_round)
					tm.legs[e.leg] = tm.legs.get(e.leg, 0) + 1
			for st: String in b.stats:
				per_boat.get_or_add(st, []).append(b.stats[st])
			per_boat.get_or_add("spinnakers_raised", []).append(spinnakers)
			var c: int = b.stats.camps
			spread["3+" if c >= 3 else str(c)] += 1
	var out := {"first_finish": _dist(first), "last_finish": _dist(last), "margin": _dist(margin), "finish_round": _dist(finish), "per_boat": {}, "camp_spread": spread, "wins_by_seat": seat_wins, "wins_by_slot": slot_wins, "win_share_sd": sqrt(rows.size() * (1.0 / n_players) * (1.0 - 1.0 / n_players)), "ties": {"winner_shared": winner_shared}, "timing": {}}
	for st: String in per_boat:
		out.per_boat[st] = _dist(per_boat[st])
	for kind: String in timing:
		var tm: Dictionary = timing[kind]
		var fifths := [0, 0, 0, 0, 0]  # finished boats only: share of the race gone
		for x: float in tm.fracs:
			fifths[mini(int(x * 5.0), 4)] += 1
		out.timing[kind] = {"count": tm.rounds.size(), "round": _dist(tm.rounds), "frac": _dist(tm.fracs), "fifths": fifths, "by_leg": tm.legs}
	return out


## mean, sd (population), median, 10th and 90th percentile, min, max, n.
static func _dist(a: Array) -> Dictionary:
	if a.is_empty():
		return {"n": 0, "mean": 0.0, "sd": 0.0, "median": 0, "p10": 0, "p90": 0, "min": 0, "max": 0}
	var mean := 0.0
	for x: float in a:
		mean += x
	mean /= a.size()
	var v := 0.0
	for x: float in a:
		v += (x - mean) * (x - mean)
	var s := a.duplicate()
	s.sort()
	return {"n": a.size(), "mean": mean, "sd": sqrt(v / a.size()), "median": s[s.size() / 2], "p10": s[s.size() / 10], "p90": s[s.size() * 9 / 10], "min": s[0], "max": s[-1]}


## A config's script variables as a dictionary, for the metrics file.
static func _props(o: Object) -> Dictionary:
	var d := {}
	for prop in o.get_property_list():
		if prop.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
			d[prop.name] = o.get(prop.name)
	return d


static func _spread(a: Array[int]) -> String:
	if a.is_empty():
		return "none"
	var d := _dist(a)
	var s := 0
	for x in a:
		s += x
	var sorted := a.duplicate()
	sorted.sort()
	return "mean %.1f, sd %.1f, median %d, 90%% %d, min %d, max %d" % [float(s) / a.size(), d.sd, sorted[sorted.size() / 2], sorted[sorted.size() * 9 / 10], a.min(), a.max()]
