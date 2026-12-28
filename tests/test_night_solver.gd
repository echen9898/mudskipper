extends "res://tests/test_case.gd"
## The night solver (core/night_solver.gd), on a small board so its GDScript
## kernel is quick.

const Game := preload("res://core/game.gd")
const GameConfig := preload("res://core/game_config.gd")
const NightSolver := preload("res://core/night_solver.gd")
const TestGame := preload("res://tests/test_game.gd")

const ROWS: Array[String] = [
	"####################",
	"#..C.......C.......#",
	"#S................D#",
	"#S................D#",
	"#..................#",
	"#.....C......C.....#",
	"####################",
]


func _rules() -> RefCounted:
	var cfg := GameConfig.new()
	cfg.deck = {}
	cfg.energy_cost.assign([0, 0, 0, 0, 0])
	cfg.shift_chance = 0.2
	cfg.wind_cards = 2
	cfg.wind_cards_max = 3
	cfg.spinnakers = 0
	cfg.max_spinnakers = 1
	cfg.raft_up = false
	cfg.day_rounds = 3
	cfg.night_rounds = 3
	cfg.camp_max = 2
	cfg.dusk = 1
	cfg.start_wind = 6  # W: a run east
	return cfg


func test_night_bots_finish_and_camp() -> void:
	var b: RefCounted = TestGame.new()._board(ROWS)
	NightSolver.use_native = false
	var bot := NightSolver.new(b, _rules(), 1)
	NightSolver.use_native = true
	check(bot._core == null, "the GDScript kernel")
	var cfg := _rules()
	cfg.start_wind = 2  # E: a beat to the finish, so the race spans nights
	var g := Game.new(b, cfg, 2)
	var refused := 0
	while not g.is_over():
		if g.play(bot.choose(g)) != "":
			refused += 1
			check(g.play(bot.fallback(g)) == "", "the fallback turn is legal")
	check(g.finished == 2, "both bots finish (round %d)" % g.round_no)
	check(refused == 0, "no turn refused: %d" % refused)
	var start: float = bot.value_at(bot._v[0], Vector2i(1, 2), 2, 2, 0, false)
	check(start > 1.0 and start < 100.0, "a finite value from the start: %.2f" % start)


func test_more_cards_never_hurt() -> void:
	var b: RefCounted = TestGame.new()._board(ROWS)
	NightSolver.use_native = false
	var bot := NightSolver.new(b, _rules(), 1)
	NightSolver.use_native = true
	var worse := 0
	for k in b.width * b.height:
		var at := Vector2i(k % b.width, k / b.width)
		if not b.is_open(at):
			continue
		for f in bot._C:
			for w in 8:
				var v0: float = bot._v[0][bot._vi(k, f, w, 0, 0, 0)]
				if bot._v[0][bot._vi(k, f, w, 3, 0, 0)] > v0 + 1e-4 or bot._v[0][bot._vi(k, f, w, 0, 1, 0)] > v0 + 1e-4:
					worse += 1
	check(worse == 0, "more cards or spinnakers never raise the expected turns (%d states did)" % worse)


func test_native_night_kernel_matches_gdscript() -> void:
	if not ClassDB.class_exists("NightCore"):
		print("  (NightCore not built: native/build.sh; skipped)")
		return
	var b: RefCounted = TestGame.new()._board(ROWS)
	var native := NightSolver.new(b, _rules(), 1)
	NightSolver.use_native = false
	var script := NightSolver.new(b, _rules(), 1)
	NightSolver.use_native = true
	check(native._core != null and script._core == null, "one solver per kernel")
	var used: Array[int] = [0, 2]
	var pairs := []
	pairs.append([native._v[0], script._v[0], "sailing values"])
	pairs.append([native._cv[0], script._cv[0], "camp values"])
	var nu: Array = native._pair(0, used)
	var su: Array = script._pair(0, used)
	pairs.append([nu[0], su[0], "sailing values without sites 0, 2"])
	pairs.append([nu[1], su[1], "camp values without sites 0, 2"])
	for pr: Array in pairs:
		var worst := 0.0
		for i in pr[0].size():
			worst = maxf(worst, absf(pr[0][i] - pr[1][i]))
		check(pr[0].size() == pr[1].size() and worst == 0.0, "%s: C++ and GDScript differ by up to %f" % [pr[2], worst])
