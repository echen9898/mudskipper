extends RefCounted
## Picks the bot that plays a rule set: the night solver for the night rule
## (rules v4), the solver for v3-style rules, else the old fields bot.

const Bot := preload("res://core/bot.gd")
const Solver := preload("res://core/solver.gd")
const NightSolver := preload("res://core/night_solver.gd")


## A new bot for these rules on this board.
static func make(board: RefCounted, rules: RefCounted, seed_value: int) -> RefCounted:
	if NightSolver.fits(rules):
		return NightSolver.new(board, rules, seed_value)
	if Solver.fits(rules):
		return Solver.new(board, rules, seed_value)
	return Bot.new(board, rules, seed_value)


## "night", "solver" or "fields": the kind make() gives.
static func kind(rules: RefCounted) -> String:
	return "night" if NightSolver.fits(rules) else ("solver" if Solver.fits(rules) else "fields")
