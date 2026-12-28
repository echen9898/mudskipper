extends "res://tests/test_case.gd"
## Bot 1, the exact solo solver (core/solver.gd).

const Game := preload("res://core/game.gd")
const Setup := preload("res://core/setup.gd")
const Solver := preload("res://core/solver.gd")
const Voyage := preload("res://core/voyage.gd")


func test_values_match_fixed_wind_turns_without_cards_or_shifts() -> void:
	var s: RefCounted = Setup.named("standard", {"map": "standard_1", "voyage": "out_and_back_v3", "rules": "v3"})
	s.rules.wind_cards = 0
	s.rules.spinnakers = 0
	s.rules.max_spinnakers = 0
	s.rules.shift_chance = 0.0
	var b: RefCounted = s.board()
	var bot := Solver.new(b, s.rules, 1)
	for w in 8:
		var best := INF
		for st: Vector2i in b.start_blocks:
			best = minf(best, bot.value_at(bot._v[0], st, w, 0, 0, false))
		check(is_equal_approx(best, float(Voyage.fewest_turns(b, w))), "wind %d: solver %.2f, breadth-first %d" % [w, best, Voyage.fewest_turns(b, w)])


func test_cards_and_spinnakers_never_hurt_and_bots_finish() -> void:
	var s: RefCounted = Setup.named("standard", {"map": "standard_1", "voyage": "out_and_back_v3", "rules": "v3"})
	var b: RefCounted = s.board()
	var bot := Solver.new(b, s.rules, 1)
	var worse := 0
	for k in range(0, b.width * b.height, 7):
		var at := Vector2i(k % b.width, k / b.width)
		if not b.is_open(at):
			continue
		for w in 8:
			var v00: float = bot.value_at(bot._v[1], at, w, 0, 0, false)
			if bot.value_at(bot._v[1], at, w, 3, 0, false) > v00 + 1e-4 or bot.value_at(bot._v[1], at, w, 0, 2, false) > v00 + 1e-4:
				worse += 1
	check(worse == 0, "more cards or spinnakers never raise the expected turns (%d states did)" % worse)
	var g := Game.new(b, s.rules, 4)
	while not g.is_over():
		if g.play(bot.choose(g)) != "":
			check(g.play(bot.fallback(g)) == "", "the fallback turn is legal")
	check(g.finished == 4 and g.round_no < 60, "four solver bots finish (round %d)" % g.round_no)


func test_native_kernel_matches_gdscript() -> void:
	if not ClassDB.class_exists("SolverCore"):
		print("  (SolverCore not built: native/build.sh; skipped)")
		return
	var s: RefCounted = Setup.named("standard", {"map": "standard_1", "voyage": "out_and_back_v3", "rules": "v3"})
	var b: RefCounted = s.board()
	var native := Solver.new(b, s.rules, 1)
	Solver.use_native = false
	var script := Solver.new(b, s.rules, 1)
	Solver.use_native = true
	check(native._core != null and script._core == null, "one solver per kernel")
	var used: Array[int] = [0, 2]
	var pairs := []
	for leg in b.legs.size():
		pairs.append([native._v[leg], script._v[leg], "leg %d" % leg])
	pairs.append([native._values(0, used), script._values(0, used), "leg 0 without sites 0, 2"])
	for pr: Array in pairs:
		var worst := 0.0
		for i in pr[0].size():
			worst = maxf(worst, absf(pr[0][i] - pr[1][i]))
		check(pr[0].size() == pr[1].size() and worst == 0.0, "%s: C++ and GDScript values differ by up to %f" % [pr[2], worst])
