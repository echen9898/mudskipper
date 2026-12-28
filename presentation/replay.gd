extends Node2D
## Replay viewer (context/context.md section 15): re-plays one bot game from
## the rollouts on the baked map and animates it turn by turn. A game is fully
## set by its setup, game number and player count, so nothing is saved.
##
## Controls: Space play/pause, Right/Left one turn, Up/Down speed, Z zoom
## (whole board or close on the boat to move), Home back to the start, Q and
## E swing the camera a quarter turn (section 39, J).
## Command line, after `--`: the setup arguments (core/setup.gd), --game=K
## (rules and bot seed K, as in tools/rollout.gd), --players=4, --turn=N
## (start after N turns), --zoom=close, --pause, --grid=1 (the move grid
## around the boat to move), --hover=H (preview heading H, 0 N .. 7 NW),
## --facing=N|E|S|W (open with that side up).

const PackLoader := preload("res://presentation/pack_loader.gd")
const BoardView := preload("res://presentation/board_view.gd")
const WindRose := preload("res://presentation/ui/wind_rose.gd")
const Setup := preload("res://core/setup.gd")
const Game := preload("res://core/game.gd")
const Bot := preload("res://core/bot.gd")
const Solver := preload("res://core/solver.gd")
const Bots := preload("res://core/bots.gd")
const Daylight := preload("res://presentation/daylight.gd")
const NightLights := preload("res://presentation/night_lights.gd")
const Lighthouses := preload("res://presentation/lighthouses.gd")
const Rules := preload("res://core/rules.gd")
const Facing := preload("res://presentation/facing.gd")

const BLOCK := BoardView.BLOCK
const STEP_TIME := 0.6  # seconds per move at speed 1; a turn with no move is shorter
const SPEEDS: Array[float] = [0.25, 0.5, 1.0, 2.0, 4.0, 8.0]

var _light := CanvasModulate.new()  # dusk and night (Daylight)
var _lamps := NightLights.new()
var _lights_ashore := Lighthouses.new()  # the baked lighthouses' lights at night
var _rules: RefCounted
var _pack := PackLoader.new()
var _board: RefCounted
var _steps: Array[Dictionary] = []  # state before any turn, then after each turn
var _shown := 0  # index into _steps of the turn being animated (or shown)
var _t := 1.0  # progress through the shown turn's animation, 0..1
var _playing := true
var _speed := 2
var _close := false
var _view := BoardView.new()
var _players := 0
var _hud := Label.new()
var _log := Label.new()
var _wind := Node2D.new()
var _title := ""
var _spite := 0.0  # --spite=X, as in tools/rollout.gd
var _grid := 0  # --grid=1: the move grid around the boat to move
var _hover := -1  # --hover=H: preview heading H (0 N .. 7 NW) for the next boat


func _ready() -> void:
	RenderingServer.set_default_clear_color(Color("2f6383"))
	var args := OS.get_cmdline_user_args()
	var game_no := 1
	var players := 4
	var start_turn := 0
	for arg in args:
		if arg.begins_with("--game="):
			game_no = int(arg.trim_prefix("--game="))
		elif arg.begins_with("--players="):
			players = int(arg.trim_prefix("--players="))
		elif arg.begins_with("--turn="):
			start_turn = int(arg.trim_prefix("--turn="))
		elif arg.begins_with("--spite="):
			_spite = float(arg.trim_prefix("--spite="))
		elif arg.begins_with("--grid="):
			_grid = int(arg.trim_prefix("--grid="))
		elif arg.begins_with("--hover="):
			_hover = int(arg.trim_prefix("--hover="))
		elif arg == "--zoom=close":
			_close = true
		elif arg == "--pause":
			_playing = false
	_build_hud()
	var setup: RefCounted = Setup.from_args(args)
	var errors := _pack.load_pack()
	if setup.error != "" or not errors.is_empty():
		_hud.text = setup.error + "\n".join(errors)
		return
	_board = setup.board()
	_simulate(setup, game_no, players)
	_title = "%s, game %d, %d players" % [setup.describe(), game_no, players]
	add_child(_view)
	var why: String = _view.load_board(_board, _pack, setup.names.map)
	if why != "":
		_hud.text = why
		return
	_view.add_child(_lights_ashore)
	for arg in args:
		if arg.begins_with("--facing="):
			_view.set_facing(Facing.parse(arg.trim_prefix("--facing=")))
	_lights_ashore.setup(_view.get("_baked").lighthouses)
	for i in players:
		_view.add_boat()
	_players = players
	_shown = clampi(start_turn, 0, _steps.size() - 1)
	_t = 1.0
	_show()


## Plays the whole game up front, the way tools/rollout.gd plays game K, and
## keeps the state after every turn.
func _simulate(setup: RefCounted, game_no: int, players: int) -> void:
	# the bot tools/rollout.gd picks by default, so game K replays the same
	var bot: RefCounted = Bots.make(_board, setup.rules, 1)
	bot.spite = _spite
	setup.rules.seed_value = game_no
	bot.rng.seed = game_no
	_rules = setup.rules
	add_child(_light)
	_view.add_child(_lamps)  # boat positions are in the view's space
	var g := Game.new(_board, setup.rules, players)
	_steps.append(_snapshot(g, -1, 0))
	while not g.is_over():
		var who: int = g.current
		var seen: int = g.events.size()
		if g.play(bot.choose(g)) != "":
			g.play(bot.fallback(g))
		_steps.append(_snapshot(g, who, seen))


func _snapshot(g: RefCounted, who: int, seen: int) -> Dictionary:
	var boats := []
	for p: RefCounted in g.players:
		boats.append({"pos": p.pos, "leg": p.leg, "energy": p.energy, "wind_cards": p.wind_cards, "spinnakers": p.spinnakers, "spinnaker_up": p.spinnaker_up, "hand": p.hand.duplicate(), "camped": p.site >= 0, "site": p.site, "nights": p.nights, "skip": p.skip, "ripped": p.ripped, "place": p.place})
	return {"who": who, "round": g.round_no if who < 0 else _round_of(g.events, seen), "wind": g.wind, "boats": boats, "events": g.events.slice(seen)}


## The round of the turn that logged events[seen:] (play() may have moved
## round_no on already).
static func _round_of(events: Array[String], seen: int) -> int:
	if seen < events.size():
		return int(events[seen].substr(1, events[seen].find(" ") - 1))
	return 0


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed) or _steps.is_empty():
		return
	match event.keycode:
		KEY_SPACE:
			_playing = not _playing
		KEY_RIGHT:
			_go(_shown + 1)
		KEY_LEFT:
			_go(_shown - 1)
		KEY_UP:
			_speed = mini(_speed + 1, SPEEDS.size() - 1)
		KEY_DOWN:
			_speed = maxi(_speed - 1, 0)
		KEY_Z:
			_close = not _close
		KEY_HOME:
			_go(0)
		KEY_Q, KEY_E:  # an instant swap; play fades (section 39, J)
			_view.set_facing(_view.facing + (-1 if event.keycode == KEY_Q else 1))
			_lights_ashore.setup(_view.get("_baked").lighthouses)
	_show()


## Jumps to the end of turn k, without animating.
func _go(k: int) -> void:
	_shown = clampi(k, 0, _steps.size() - 1)
	_t = 1.0
	_playing = false


func _process(delta: float) -> void:
	if _steps.is_empty() or _players == 0:
		return
	if _playing and not _view.busy():  # turn first, then glide
		var moved := false
		for i in _players:
			moved = moved or (_shown > 0 and _steps[_shown].boats[i].pos != _steps[_shown - 1].boats[i].pos)
		_t += delta * SPEEDS[_speed] / (STEP_TIME if moved else STEP_TIME * 0.3)
		if _t >= 1.0:
			if _shown + 1 < _steps.size():
				_shown += 1
				_t = 0.0
			else:
				_t = 1.0
				_playing = false
	_show()


## Places the boats and camera for the current turn and progress, and fills
## in the HUD.
func _show() -> void:
	if _players == 0:
		return
	var now: Dictionary = _steps[_shown]
	var before: Dictionary = _steps[maxi(_shown - 1, 0)]
	var focus := Vector2.ZERO
	for i in _players:
		var shown: bool = now.boats[i].place == 0 or _t < 1.0 or before.boats[i].place == 0
		# ponytail: no blanketed luff in the replay; play.gd has _blanketer
		var rest: Array = _view.rest_for(now.boats[i].leg, now.boats[i].pos, _steps[0].boats[i].pos, now.boats[i].site, _t >= 1.0 or before.boats[i].pos == now.boats[i].pos)
		var fin: Array = _view.finish_glide(now.boats, i, before.boats[i].pos, _t)
		var at := _view.place_boat(i, Vector2(before.boats[i].pos), Vector2(now.boats[i].pos), _t, shown, now.wind, now.boats[i].spinnaker_up, false, rest[0], rest[1]) if fin.is_empty() else _view.place_boat(i, fin[0], fin[1], fin[2], true, now.wind, now.boats[i].spinnaker_up, false, fin[3], fin[4])
		var lamp: Array = NightLights.lamp_for(_view, _board, at, rest, now.boats[i].site, now.boats[i].place == 0)
		_lamps.set_light(i, lamp[1], lamp[0])
		if i == maxi(now.who, 0):
			focus = at
	var view := get_viewport_rect().size
	var board_px: Vector2 = _view.view_px()
	if _close:
		_view.scale = Vector2.ONE
		_view.position = (view / 2 - focus).floor()
	else:
		var z := minf(view.x / board_px.x, (view.y - 96) / board_px.y)
		_view.scale = Vector2(z, z)
		_view.position = ((view - board_px * z) / 2 + Vector2(0, 40)).floor()
	_wind.queue_redraw()
	_view.set_wind(now.wind)
	_update_preview()
	_view.started = now.boats.all(func(b: Dictionary) -> bool: return b.leg > 0)
	_light.color = Daylight.tint(_rules, _steps[_shown].round)
	var dark := clampf((1.0 - _light.color.v) / (1.0 - Daylight.NIGHT.v), 0.0, 1.0)
	_lamps.set_dark(dark)
	_lights_ashore.set_dark(dark)
	_view.redraw()
	_fill_hud(now)
	_log.reset_size()
	_log.position = Vector2(6, view.y - _log.size.y - 4)


func _fill_hud(now: Dictionary) -> void:
	var lines := PackedStringArray()
	lines.append(_title)
	lines.append("turn %d of %d, round %d   wind from %s   %s x%s   (Space play/pause, Left/Right step, Up/Down speed, Z zoom, Home restart)" % [_shown, _steps.size() - 1, now.round, Rules.NAMES[now.wind], "playing" if _playing else "paused", SPEEDS[_speed]])
	var legs: int = _board.shown_leg(_board.legs.size())
	for i in now.boats.size():
		var b: Dictionary = now.boats[i]
		var status := ""
		if b.place > 0:
			status = "FINISHED %d" % b.place
		elif b.camped:
			status = "camped, %d night(s) left" % b.nights
		elif b.skip > 0:
			status = "lobster pot, %d to go" % b.skip
		lines.append("%sP%d  leg %d/%d  energy %2d  wind cards %2d  spinnakers %d%s%s  hand %s  %s" % [">" if i == now.who else " ", i + 1, mini(_board.shown_leg(b.leg) + 1, legs), legs, b.energy, b.wind_cards, b.spinnakers, " UP" if b.spinnaker_up else "", "  ripped sail" if b.ripped else "", b.hand, status])
	_hud.text = "\n".join(lines)
	# the last turns' events, newest at the bottom
	var ev := PackedStringArray()
	for k in range(maxi(_shown - 7, 1), _shown + 1):
		ev.append_array(_steps[k].events)
	_log.text = "\n".join(ev.slice(-8))


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 2
	add_child(layer)
	for l: Label in [_hud, _log]:
		layer.add_child(l)
		l.add_theme_color_override("font_outline_color", Color.BLACK)
		l.add_theme_constant_override("outline_size", 4)
		l.add_theme_font_size_override("font_size", 11)
	_hud.position = Vector2(6, 4)
	layer.add_child(_wind)
	_wind.draw.connect(_draw_wind)


## A wind arrow at the top right, flying from where the wind blows from.
func _draw_wind() -> void:
	if _steps.is_empty():
		return
	WindRose.draw(_wind, Vector2(get_viewport_rect().size.x - WindRose.RADIUS - 10, WindRose.TOP + 8), _steps[_shown].wind, _view.facing)


## The boat to move next and where it is, for the grid and move preview.
func _next_boat() -> Array:
	var k := mini(_shown + 1, _steps.size() - 1)
	var who: int = maxi(_steps[k].who, 0)
	return [who, Vector2i(_steps[_shown].boats[who].pos)]


## Points the board view's grid and preview at the boat to move next.
func _update_preview() -> void:
	var nb := _next_boat()
	_view.grid_at = nb[1] if _grid else _view.NO_BLOCK
	_view.moves = []
	_view.hovered = -1
	if _hover < 0:
		return
	_view.tint = BoardView.SEAT_COLOURS[nb[0]]
	for h in 8:
		var path := Rules.path(_board, nb[1], h, _steps[_shown].wind)
		if h == _hover:
			_view.hovered = _view.moves.size()
		_view.moves.append(path)
