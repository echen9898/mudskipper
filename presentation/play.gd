extends Node2D
## The play scene (context/context.md section 18): N boats, the first M
## sailed by people sharing the machine (hot seat), the rest by bots.
##
## On a person's turn, point near your boat: the heading closest to the mouse
## is previewed (its path lit with runway lights, the other landing blocks
## outlined), or shown red if it cannot be sailed. Click to sail it. Forced
## passes play themselves. Away from your boat, drag to pan and wheel to zoom;
## a click skips a camera move. Before clicking: S raises a spinnaker for the
## move, + and - spend wind cards (the wind and the preview turn with them),
## and C makes camp if the move lands on a campsite. Under the night rule, at
## camp at night: Enter stays, T picks the trade (cards or a spinnaker), a
## click breaks camp and sails on reefed. G shows every grid tile. Q and E
## swing the camera a quarter turn (section 39, J: N, E, S or W at the top).
## Tab shows the chart (section 28); a click on it looks there in the close
## view.
## Command line, after `--`: the setup arguments (core/setup.gd), --players=N
## (default 4), --humans=M (default 1; seats 1 to M), --game=K (shuffle and
## bot seed; default random), and --aim=DX,DY (fix the mouse at this offset
## from the boat to move, in blocks, for frame checks), --chart (open on the
## chart), --debug (show the setup line and the scrolling event log, bottom
## left), --round=N (start at round N, for frame checks of dusk and night),
## --paused (open on the pause menu, for frame checks), --grid (open with
## every grid tile shown), --look=X,Y (open the close view on block X,Y, for
## frame checks), --facing=N|E|S|W (open with that side up).

const PackLoader := preload("res://presentation/pack_loader.gd")
const BoardView := preload("res://presentation/board_view.gd")
const WindRose := preload("res://presentation/ui/wind_rose.gd")
const CardsHud := preload("res://presentation/cards_hud.gd")
const Daylight := preload("res://presentation/daylight.gd")
const Launch := preload("res://presentation/launch.gd")
const PixelButton := preload("res://presentation/ui/pixel_button.gd")
const RoundCounters := preload("res://presentation/ui/round_counters.gd")
const SaveSlots := preload("res://presentation/ui/save_slots.gd")
const NightLights := preload("res://presentation/night_lights.gd")
const Clouds := preload("res://presentation/clouds.gd")
const Wakes := preload("res://presentation/wakes.gd")
const Lighthouses := preload("res://presentation/lighthouses.gd")
const ChartView := preload("res://presentation/chart_view.gd")
const Setup := preload("res://core/setup.gd")
const Game := preload("res://core/game.gd")
const Bot := preload("res://core/bot.gd")
const Bots := preload("res://core/bots.gd")
const Rules := preload("res://core/rules.gd")
const SmoothZoom := preload("res://presentation/smooth_zoom.gd")
const SeaFrame := preload("res://presentation/sea_frame.gd")
const Facing := preload("res://presentation/facing.gd")

const BLOCK := BoardView.BLOCK
const STEP_TIME := 0.6  # seconds a boat takes to glide through one move
const BOT_PAUSE := 0.35  # seconds before a bot moves, so its turn reads
const PICK_RADIUS := 110.0  # screen px from the boat within which the mouse aims, at least
const PAN_TIME := 0.45  # seconds for a camera pan to a boat already on screen
const HOP_TIME := Vector2(0.6, 1.2)  # seconds for a hop, shortest to longest
const HOP_SPEED := 1500.0  # world px per second a hop's length adds to its time
const ZOOMS := Vector2(0.5, 2.0)  # wheel zoom limits
const HUD_TOP := 80.0  # screen px the round counters take at the top
const HUD_BOTTOM := CardsHud.PANEL_H + 40.0  # screen px the cards (raised) and the prompt line take
const POINTS: Array[String] = ["", "beat", "reach", "broad", "run"]  # points of sail, indexed like Rules.BLOCKS
const SWING_FADE := 0.12  # seconds to fade out, and again in, as the camera swings

var _pack := PackLoader.new()
var _board: RefCounted
var _game: RefCounted
var _bot: RefCounted  # null until _bot_thread has built it
var _bot_thread := Thread.new()
var _make_bot := Callable()  # builds the bot; started on _bot_thread by _start_bot
var _humans := 1
var _view := BoardView.new()
var _chart := ChartView.new()
var _hud := Label.new()  # the prompt line over the cards HUD (and load errors)
var _counters := RoundCounters.new()  # top left: the round, rounds to dark or dawn
var _lights_ashore := Lighthouses.new()  # the baked lighthouses' lights at night
var _wakes := Wakes.new()  # foam under gliding boats
var _clouds := Clouds.new()  # drifting with the wind
var _lamps := NightLights.new()  # lanterns, campfires, anchor lights
var _light := CanvasModulate.new()  # dusk and night over the board (Daylight)
var _pause := Control.new()  # Esc: Resume, Save, Main menu (item 17)
var _pause_col := VBoxContainer.new()  # the pause menu's buttons
var _pause_note := Label.new()  # PAUSED, or what Save did
var _slots := SaveSlots.new()  # Save: pick one of five slots (section 39, B4)
var _shot: Image  # the game as it was when the pause menu opened, for a save
var _args := PackedStringArray()  # the setup arguments this game was made from, for Save
var _cards := CardsHud.new()  # the players' hands, bottom of the screen
var _log := _hidden_label()  # the event log: hidden unless --debug (context section 36)
var _wind := Node2D.new()
var _title := ""
var _from: Array[Vector2i] = []  # each boat's block at the start of the glide
var _start: Array[Vector2i] = []  # each boat's block on the start grid
var _t := 1.0  # progress through the glide, 0..1; 1 when no boat is moving
var _mover := 0  # the seat that made the move being shown
var _wait := 0.0  # seconds left before the bot to move plays
var _aim := Vector2.INF  # --aim: a fixed mouse offset in blocks
var _heading := -1  # the heading previewed for the person to move, -1 none
var _legal := false  # whether _heading can be sailed
var _raise := false  # S: raise a spinnaker if the move allows one
var _spend := 0  # + and -: wind cards to spend this turn
var _camp := false  # C: make camp if the move lands on a campsite
var _restock := "cards"  # C again, under restock rules: what the camp restocks
var _trade := "cards"  # T at camp under the night rule: what the points become
var _cam := Camera2D.new()
var _cam_seat := -1  # the boat the camera is on or moving to
var _zoom := SmoothZoom.new()  # the player's zoom; hops come back to its goal
var _zoom_lo := ZOOMS.x  # the least zoom at which the map covers the screen
var _frame := SeaFrame.new()
var _hop := {}  # the camera move under way: from, to, z0, fit, time; {} when still
var _hop_u := 1.0  # progress through it, 0..1
var _dragging := false
var _fade := ColorRect.new()  # covers the swing between facings
var _swinging := false


func _ready() -> void:
	RenderingServer.set_default_clear_color(Color("2f6383"))
	var args := OS.get_cmdline_user_args()
	if not Launch.args.is_empty():  # started from the menus
		args = Launch.args
		Launch.args = PackedStringArray()
	var saved := {}
	for arg in args:  # Continue (--load: the newest) or Load (--load=SLOT): its setup, then its state
		if arg == "--load" or arg.begins_with("--load="):
			var slot := Launch.newest_slot() if arg == "--load" else int(arg.trim_prefix("--load="))
			saved = Launch.read_slot(slot) if slot >= 0 else {}
	if not saved.is_empty():
		args = saved.args
	_args = args
	var players := 4
	var game_no := randi() % 100000
	var start_round := 1
	var hand := PackedStringArray()
	for arg in args:
		if arg.begins_with("--players="):
			players = int(arg.trim_prefix("--players="))
		elif arg.begins_with("--humans="):
			_humans = int(arg.trim_prefix("--humans="))
		elif arg.begins_with("--game="):
			game_no = int(arg.trim_prefix("--game="))
		elif arg.begins_with("--round="):
			start_round = int(arg.trim_prefix("--round="))
		elif arg.begins_with("--hand="):
			hand = arg.trim_prefix("--hand=").split(",")
		elif arg == "--debug":
			_log.visible = true
		elif arg.begins_with("--aim="):
			var xy := arg.trim_prefix("--aim=").split(",")
			_aim = Vector2(float(xy[0]), float(xy[1]))
	add_child(_light)
	_build_hud()
	var setup: RefCounted = Setup.from_args(args)
	var errors := _pack.load_pack()
	if setup.error != "" or not errors.is_empty():
		_hud.text = setup.error + "\n".join(errors)
		return
	if players < 1 or players > BoardView.LOOKS.size() or _humans < 0 or _humans > players:
		_hud.text = "need 1 to %d players and 0 to that many humans" % BoardView.LOOKS.size()
		return
	_board = Launch.board_for(setup)  # built once per run (section 39, B3)
	setup.rules.seed_value = game_no
	_game = Game.new(_board, setup.rules, players)
	_game.round_no = start_round  # --round: frame checks at dusk or night
	if hand.size() >= 2:  # --hand=W,S: every boat's wind cards and spinnakers, for frame checks
		for p: RefCounted in _game.players:
			p.wind_cards = int(hand[0])
			p.spinnakers = int(hand[1])
	if not saved.is_empty():
		_game.load_state(saved.state)
	# bot 1 (the solver) when the rules fit it, as tools/rollout.gd picks.
	# Built off the main thread: the solver takes about 80 s on circuit_1, and
	# the board should draw meanwhile (it only reads the board)
	var board: RefCounted = _board
	_make_bot = func() -> RefCounted:
		var bot: RefCounted = Bots.make(board, setup.rules, 1)
		bot.rng.seed = game_no
		return bot
	_start_bot()
	_title = "%s, game %d, %d players (%d human)" % [setup.describe(), game_no, players, _humans]
	add_child(_view)
	_view.add_child(_lamps)  # boat positions are in the view's space
	_view.add_child(_clouds)
	_clouds.setup(Vector2(_board.width, _board.height) * BLOCK, game_no)
	var why: String = _view.load_board(_board, _pack, setup.names.map)
	if why != "":
		_hud.text = why
		return
	_view.get("_baked").overlay.add_child(_wakes)  # above the water, under land and boats
	_view.add_child(_lights_ashore)
	_lights_ashore.setup(_view.get("_baked").lighthouses)
	_frame.board_px = _view.view_px()
	add_child(_frame)
	_fit_limits()
	var chart_layer := CanvasLayer.new()
	chart_layer.layer = 1  # under the HUD, so cards and spinnakers show on both views
	add_child(chart_layer)
	chart_layer.add_child(_chart)
	_chart.board = _board
	_chart.visible = "--chart" in args
	_pause.visible = "--paused" in args
	_view.full_grid = "--grid" in args
	for arg in args:
		if arg.begins_with("--facing="):
			_view.set_facing(Facing.parse(arg.trim_prefix("--facing=")))
			_after_swing()
	if int(saved.get("facing", 0)) != 0 and _view.get("_baked").has_facings():  # the save's facing wins (section 40, 4)
		_view.set_facing(int(saved.facing))
		_after_swing()
	for i in players:
		_view.add_boat()
		_from.append(_game.players[i].pos)
		_start.append(_game.players[i].pos)
	_wait = BOT_PAUSE
	add_child(_cam)
	_cam_seat = _game.current
	_cam.position = _boat_px(_cam_seat)
	for arg in args:
		if arg.begins_with("--look="):
			var xy := arg.trim_prefix("--look=").split(",")
			_cam.position = _view.px(Vector2(float(xy[0]), float(xy[1])))


## Starts building the bot, unless a game left a moment ago is still stopping
## its build (they share Solver.stop): then _process tries again next frame,
## and the screen doesn't wait (section 39, B3).
func _start_bot() -> void:
	Launch.reap(false)
	if not Launch.stopping():
		_bot_thread.start(_make_bot)


func _exit_tree() -> void:
	if _bot_thread.is_started():
		Launch.retire(_bot_thread)  # it stops on its own; leaving doesn't wait (section 39, B3)


func _process(delta: float) -> void:
	if _game == null or _from.is_empty():
		return
	if _bot == null and _bot_thread.is_started() and not _bot_thread.is_alive():
		_bot = _bot_thread.wait_to_finish()
		_make_bot = Callable()
	if _make_bot.is_valid() and not _bot_thread.is_started():
		_start_bot()
	if _hop_u >= 1.0:
		_zoom_lo = maxf(ZOOMS.x, SeaFrame.min_zoom(get_viewport_rect().size, SeaFrame.bounds(_frame.board_px)))
		_zoom.step(delta, SmoothZoom.screen_scale(self), _zoom_lo, ZOOMS.y)
		_cam.zoom = Vector2.ONE * _zoom.value
	_fit_limits()
	if _hop_u < 1.0:
		_hop_u = minf(_hop_u + delta / _hop.time, 1.0)
		var f := hop_frame(_hop.from, _hop.to, _hop.z0, _zoom.goal, _hop.fit, _hop_u)
		_cam.position = f[0]
		_cam.zoom = Vector2.ONE * f[1]
	elif _t < 1.0:
		if not _view.busy():  # turn first, then glide
			_t = minf(_t + delta / STEP_TIME, 1.0)
	elif not _game.is_over():
		_advance(delta)
	_show()


## Where the view may go at the camera's zoom: inside the border (section
## 28), and far enough past the top and bottom that the HUD can clear the map.
func _view_area() -> Rect2:
	return SeaFrame.view_area(_frame.board_px, maxf(_cam.zoom.x, 0.01), HUD_TOP, HUD_BOTTOM)


## Keeps the camera's limits on _view_area() as the zoom changes.
func _fit_limits() -> void:
	var area := _view_area()
	_cam.limit_left = int(area.position.x)
	_cam.limit_top = int(area.position.y)
	_cam.limit_right = int(area.end.x)
	_cam.limit_bottom = int(area.end.y)


## Plays whatever needs no person: forced passes and bot turns (after a short
## pause). A person's turn waits for a click.
func _advance(delta: float) -> void:
	if _pause.visible:
		return  # paused: nobody moves
	var i: int = _game.current
	# a person waits to choose unless no wind their cards can reach opens a
	# heading (original rules: spend cards, then move if you can, else pass)
	if i < _humans and not _game.must_pass() and can_move(_game):
		return
	if _cam_seat != i and not _game.must_pass():
		return  # the camera is still on its way
	if i >= _humans and _bot == null:
		return  # the bot is still being built
	if i >= _humans and _all_camped():
		_wait = 0.0  # a round everyone sleeps through goes quickly
	_wait -= delta
	if _wait > 0.0:
		return
	if i < _humans:
		_play(Game.Turn.new())
	else:
		_play(_bot.choose(_game))


## Plays a turn for the seat to move (the bot's fallback if refused) and
## starts the glide of every boat it moved.
func _play(t: RefCounted) -> void:
	_mover = _game.current
	for j in _from.size():
		_from[j] = _game.players[j].pos
	if _game.play(t) != "":
		_game.play(_bot.fallback(_game))
	Launch.write_slot(Launch.AUTOSAVE, {"args": _args, "state": _game.save_state(), "facing": _view.facing})
	_t = 0.0
	_wait = BOT_PAUSE
	_raise = false
	_spend = 0
	_camp = false


func _unhandled_input(event: InputEvent) -> void:
	if _game == null or _from.is_empty():
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		if _slots.visible:
			_slots.hide()
			_pause_col.show()
		elif not _pause.visible:
			_shot = get_viewport().get_texture().get_image()  # the last frame, without the menu
			_pause_note.text = "PAUSED"
			_pause.show()
		else:
			_pause.hide()
		return
	if _pause.visible:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_G:
		_view.full_grid = not _view.full_grid
		return
	if event is InputEventKey and event.pressed and not event.echo and (event.keycode == KEY_Q or event.keycode == KEY_E) and not _chart.visible:
		_swing(-1 if event.keycode == KEY_Q else 1)
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_TAB:
		_chart.visible = not _chart.visible
		_show()
		return
	if _chart.visible:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			_cam.position = _view.px(_chart.to_block(event.position))
			_chart.visible = false
			_show()
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if not event.pressed:
			_dragging = false
		elif _hop_u < 1.0:
			_hop_u = 1.0  # skip the camera move
			_cam.position = _hop.to
			_cam.zoom = Vector2.ONE * _zoom.value
		elif _heading >= 0:
			if _legal:
				var t: RefCounted = human_turn(_game, _heading, _spend, _raise, _camp, _restock)[0]
				if _camped_at_night():
					t.leave = true  # a click at camp breaks camp and sails on
					t.restock = _trade
				_play(t)
		else:
			_dragging = true
	elif _hop_u >= 1.0 and _zoom.feed(event):
		pass
	elif event is InputEventMouseMotion and _dragging:
		# from where the view is (the limits may hold it), and kept inside,
		# so dragging back moves at once
		var view := get_viewport_rect().size / _cam.zoom.x
		_cam.position = SeaFrame.clamp_centre(_cam.get_screen_center_position() - event.relative / _cam.zoom.x, view, _view_area())
	elif event is InputEventKey and event.pressed and not event.echo and _my_turn():
		var cards: int = mini(_game.players[_game.current].wind_cards, 7)
		match event.keycode:
			KEY_S:
				_raise = not _raise
			KEY_C:
				# under restock rules C cycles: sail on, camp for cards, camp
				# for a spinnaker
				if not _camp:
					_camp = true
					_restock = "cards"
				elif (_game.cfg.restock or _game.night_on()) and _restock == "cards":
					_restock = "spinnaker"
				else:
					_camp = false
			KEY_EQUAL, KEY_PLUS, KEY_KP_ADD:
				_spend = mini(_spend + 1, cards)
			KEY_MINUS, KEY_KP_SUBTRACT:
				_spend = maxi(_spend - 1, 0)
			KEY_T:
				_trade = "spinnaker" if _trade == "cards" else "cards"
			KEY_ENTER, KEY_KP_ENTER:
				if _camped_at_night():
					var stay := Game.Turn.new()
					stay.restock = _trade  # the trade to make at daybreak
					_play(stay)
				elif _game.legal_headings(_game.current, (_game.wind + _spend) % 8).is_empty():
					var t := Game.Turn.new()
					t.wind_cards = _spend
					_play(t)  # no heading in this wind: spend the cards and pass


## True if the boat to move is camped and it is night (stay or leave).
func _camped_at_night() -> bool:
	return _game.night_on() and _game.is_night() and _game.players[_game.current].site >= 0


## True if every boat still racing is camped.
func _all_camped() -> bool:
	for p: RefCounted in _game.players:
		if p.place == 0 and p.site < 0:
			return false
	return true


## True if the current player has a legal heading in some wind their wind
## cards can reach (0 to 7 cards spent).
static func can_move(g: RefCounted) -> bool:
	var i: int = g.current
	for n in mini(g.players[i].wind_cards, 7) + 1:
		if not g.legal_headings(i, (g.wind + n) % 8).is_empty():
			return true
	return false


## True while a person can choose their move (no glide or camera move).
func _my_turn() -> bool:
	return _game != null and _t >= 1.0 and _hop_u >= 1.0 and not _game.is_over() and _game.current < _humans and not _game.must_pass()


## The turn a person's choices make, and the move it sails.
##
## Args:
##	g: The game; the move is for its current player.
##	heading: The heading to sail.
##	spend: Wind cards to spend first (each turns the wind 45 degrees clockwise).
##	raise: Raise a spinnaker, if this point of sail and the boat allow one;
##		ignored otherwise, so the toggle can stay on while aiming around.
##	camp: Make camp, if the move lands on a campsite; ignored otherwise.
##	restock: Under restock rules, what the camp restocks: "cards" or
##		"spinnaker".
##
## Returns:
##	[Turn, path]; the path is empty if the move is illegal.
static func human_turn(g: RefCounted, heading: int, spend: int, raise: bool, camp: bool, restock: String = "cards") -> Array:
	var i: int = g.current
	var p: RefCounted = g.players[i]
	var w: int = (g.wind + spend) % 8
	var t := Game.Turn.new()
	t.heading = heading
	t.wind_cards = spend
	t.spinnaker = raise and Rules.off_wind(heading, w) >= 3 and p.spinnakers > 0 and not p.spinnaker_up and p.energy > 0
	var path: Array[Vector2i] = g.move_path(i, heading, w, t.spinnaker, camp)
	t.camp = camp and not path.is_empty() and g.can_camp(i, g.site_at(path[-1]))
	if g.night_on() and not g.is_night() and g.rounds_to_dark() > g.cfg.dusk:
		t.camp = false  # night rule: camping only at dusk or at night
	t.restock = restock
	return [t, path]


## The heading (index into Rules.DIRS) closest in angle to the mouse, legal
## or not, or -1 with the mouse on the boat.
##
## Args:
##	delta: The mouse's offset from the boat's block centre, in blocks, so
##		diagonals follow the 32 x 18 block diagonals.
static func pick_heading(delta: Vector2) -> int:
	if delta.length() < 0.25:
		return -1
	return posmod(roundi(atan2(delta.x, -delta.y) / (PI / 4.0)), 8)


## The camera at progress u (0..1) through a move from a at zoom z0 to b at
## zoom z1, eased in and out. If fit is below both zooms, it pulls back to
## about fit half way (a hop); else it is a plain pan.
##
## Returns:
##	[position, zoom].
static func hop_frame(a: Vector2, b: Vector2, z0: float, z1: float, fit: float, u: float) -> Array:
	var e := smoothstep(0.0, 1.0, u)
	# blend in 1/zoom (the width seen), so the pull-back is even both ways
	var mid := (1.0 / z0 + 1.0 / z1) / 2.0
	var seen := lerpf(1.0 / z0, 1.0 / z1, e) + maxf(0.0, 1.0 / fit - mid) * sin(u * PI)
	return [a.lerp(b, e), 1.0 / seen]


## Hands the camera to boat i: a pan if it is on screen, else a hop that
## pulls back until both fit.
func _hand_off(i: int) -> void:
	_cam_seat = i
	_zoom.finish()
	var a := _cam.get_screen_center_position()  # the limits may hold the view off _cam.position
	var b := _boat_px(i)
	var view := get_viewport_rect().size / _cam.zoom.x
	var on_screen := Rect2(a - view * 0.4, view * 0.8).has_point(b)
	var gap := (b - a).abs() + get_viewport_rect().size * 0.25
	var fit := 99.0 if on_screen else maxf(_zoom_lo, minf(get_viewport_rect().size.x / gap.x, get_viewport_rect().size.y / gap.y))
	var time := PAN_TIME if on_screen else clampf(HOP_TIME.x + a.distance_to(b) / HOP_SPEED, HOP_TIME.x, HOP_TIME.y)
	_hop = {"from": a, "to": b, "z0": _cam.zoom.x, "fit": fit, "time": time}
	_hop_u = 0.0


func _boat_px(i: int) -> Vector2:
	return _view.px(Vector2(_game.players[i].pos))


## Q (turn = -1) or E (+1): swings the camera a quarter turn round the
## board (section 39, J). The art differs per facing, so no spin: a quick
## fade out, the swap, a fade in, the view staying on the same board point.
func _swing(turn: int) -> void:
	if _swinging or not _view.get("_baked").has_facings():
		return
	_swinging = true
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 1.0, SWING_FADE)
	tw.tween_callback(func() -> void:
		var at := _view.board_at(_cam.get_screen_center_position())
		if _hop_u < 1.0:  # a camera move under way ends where it was going
			at = _view.board_at(_hop.to)
			_hop_u = 1.0
			_cam.zoom = Vector2.ONE * _zoom.value
		_view.set_facing(_view.facing + turn)
		_after_swing()
		_cam.position = _view.px(at)
		_show())
	tw.tween_property(_fade, "color:a", 0.0, SWING_FADE)
	tw.tween_callback(func() -> void: _swinging = false)


## What follows the view's facing besides the board view: the map's size
## (the border, the camera's limits, the clouds), the lighthouses' lights,
## the wakes (their old specks are in the old frame).
func _after_swing() -> void:
	_frame.board_px = _view.view_px()
	_frame.queue_redraw()
	_clouds.resize(_view.view_px())
	_lights_ashore.setup(_view.get("_baked").lighthouses)
	_wakes.clear()
	_fit_limits()


## The board heading the mouse aims at, from its offset from the boat's
## block centre on screen (in blocks, as pick_heading), facing f; -1 with
## the mouse on the boat.
static func board_heading(screen: Vector2, f: int) -> int:
	var h := pick_heading(screen)
	return -1 if h < 0 else Facing.dir_index_to_board(h, f)


## Places the boats, the camera and the preview, and fills in the HUD.
func _show() -> void:
	var g: RefCounted = _game
	var focus := Vector2.ZERO
	var who: int = _mover if _t < 1.0 else g.current
	_view.shadows.clear()
	_view.closed_sites = g.players[who].used_sites
	_view.leg = g.players[who].leg
	_chart.leg = g.players[who].leg
	var started := true
	for p: RefCounted in g.players:
		started = started and p.leg > 0
	_view.started = started
	_chart.started = started
	_view.ring_at = BoardView.NO_BLOCK if g.is_over() or _t < 1.0 or _hop_u < 1.0 else g.players[who].pos
	_view.ring_colour = BoardView.SEAT_COLOURS[who]
	for j in _from.size():
		var p: RefCounted = g.players[j]
		var shown: bool = p.place == 0 or _t < 1.0
		# while a person previews wind cards, every boat trims to that wind
		var w: int = (g.wind + _spend) % 8
		var rest: Array = _view.rest_for(p.leg, p.pos, _start[j], p.site, _t >= 1.0 or _from[j] == p.pos)
		var fin: Array = _view.finish_glide(g.players, j, _from[j], _t)
		var at := _view.place_boat(j, Vector2(_from[j]), Vector2(p.pos), _t, shown, w, p.spinnaker_up, _blanketer(j) >= 0, rest[0], rest[1]) if fin.is_empty() else _view.place_boat(j, fin[0], fin[1], fin[2], true, w, p.spinnaker_up, false, fin[3], fin[4])
		var moved: Vector2i = p.pos - _from[j]
		_wakes.track(j, at, maxi(absi(moved.x), absi(moved.y)))
		var lamp: Array = NightLights.lamp_for(_view, _board, at, rest, p.site, p.place == 0)
		_lamps.set_light(j, lamp[1], lamp[0])
		if j == who:
			focus = at
		if p.place == 0 and p.site < 0:
			_view.shadows.append(p.pos - Rules.DIRS[g.wind])
	if _t < 1.0 and not _dragging:
		_cam.position = focus  # ride along with the boat gliding
	elif _t >= 1.0 and _hop_u >= 1.0 and who != _cam_seat and not g.is_over() and not g.must_pass():
		_hand_off(who)
	_update_preview()
	_clouds.set_wind(Facing.dir_index_to_view(g.wind, _view.facing))
	_view.set_wind(g.wind)
	var tint := Daylight.tint(g.cfg, g.round_no)
	_lights_ashore.set_dark(clampf((1.0 - _light.color.v) / (1.0 - Daylight.NIGHT.v), 0.0, 1.0))
	_lamps.set_dark(clampf((1.0 - _light.color.v) / (1.0 - Daylight.NIGHT.v), 0.0, 1.0))
	_light.color = _light.color.lerp(tint, minf(1.0, get_process_delta_time() * 1.5)) if _light.is_inside_tree() else tint
	_view.redraw()
	_wind.queue_redraw()
	_wind.visible = not _chart.visible  # the chart has its own wind rose
	if _chart.visible:
		_chart.wind = (g.wind + _spend) % 8
		_chart.boats.clear()
		for j in _from.size():
			var slot: Vector2i = _view.beach_slot(g.players, j)
			if g.players[j].place == 0 or slot != BoardView.NO_BLOCK:
				_chart.boats.append([Vector2(g.players[j].pos if slot == BoardView.NO_BLOCK else slot), BoardView.SEAT_COLOURS[j]])
		# the close view's box on the north-up chart: its corners turned back
		# to the board (section 39, J)
		var half := get_viewport_rect().size / _cam.zoom.x / 2
		var mid := _cam.get_screen_center_position()
		var a := _view.board_at(mid - half)
		var b := _view.board_at(mid + half)
		_chart.look = Rect2(Vector2(minf(a.x, b.x), minf(a.y, b.y)), (a - b).abs())
		_chart.queue_redraw()
	_fill_hud()


## On a person's turn: the grid around their boat and the move preview.
func _update_preview() -> void:
	var i: int = _game.current
	_view.grid_at = BoardView.NO_BLOCK
	_view.moves = []
	_view.hovered = -1
	_view.illegal_at = BoardView.NO_BLOCK
	_heading = -1
	if _t < 1.0 or _hop_u < 1.0 or _game.is_over() or i >= _humans or _game.must_pass():
		return
	var me: Vector2i = _game.players[i].pos
	var moves := {}  # heading -> path, legal headings only
	for h in 8:
		var path: Array = human_turn(_game, h, _spend, _raise, _camp)[1]
		if not path.is_empty():
			moves[h] = path
	var centre := _view.px(Vector2(me))
	var mouse_px := _aim * BLOCK if _aim != Vector2.INF else _view.get_local_mouse_position() - centre
	# the aiming circle reaches a block past the farthest landing, so a long
	# move (a spinnaker run) can be aimed at its end
	var reach := PICK_RADIUS
	for path: Array in moves.values():
		reach = maxf(reach, (_view.px(Vector2(path[-1])) - centre).length() * _cam.zoom.x + BLOCK.x * _cam.zoom.x)
	if mouse_px.length() * _cam.zoom.x <= reach:  # a circle on screen
		_heading = board_heading(mouse_px / BLOCK, _view.facing)
	_legal = moves.has(_heading)
	if _heading >= 0 and not _legal:
		_view.illegal_at = me + Rules.DIRS[_heading]
	_view.grid_at = me
	_view.tint = BoardView.SEAT_COLOURS[i]
	for h: int in moves:
		if h == _heading:
			_view.hovered = _view.moves.size()
		_view.moves.append(moves[h])


## The opponent whose sailing boat blankets boat i (in the block directly
## upwind of it), or -1.
func _blanketer(i: int) -> int:
	var p: RefCounted = _game.players[i]
	if p.place > 0 or p.site >= 0:
		return -1
	for j in _game.players.size():
		var q: RefCounted = _game.players[j]
		if j != i and q.place == 0 and q.site < 0 and q.pos == p.pos + Rules.DIRS[_game.wind]:
			return j
	return -1


func _fill_hud() -> void:
	var g: RefCounted = _game
	var lines := PackedStringArray()
	if _bot == null:
		lines.append("the bots are planning their routes...")
	var i: int = g.current
	var prompt := ""
	if g.is_over():
		prompt = "race over"
	elif i < _humans:
		prompt = "P%d to sail: point near your boat and click" % (i + 1)
		if _my_turn():
			prompt += "   " + _choices()
	else:
		prompt = "P%d (bot) is sailing" % (i + 1)
	var wind := Rules.NAMES[g.wind] if _spend == 0 else "%s, turned to %s" % [Rules.NAMES[g.wind], Rules.NAMES[(g.wind + _spend) % 8]]
	lines.append("wind from %s   %s" % [wind, prompt])
	var c := clock(g)
	_counters.show_clock(g.round_no, c[0], c[1])
	_cards.show_game(g, _humans, _board.shown_leg(_board.legs.size()), BoardView.SEAT_COLOURS)
	_hud.text = "\n".join(lines)
	_log.text = "\n".join(PackedStringArray([_title] + Array(g.events.slice(-8))))
	_log.reset_size()
	_log.position = Vector2(6, get_viewport_rect().size.y - _log.size.y - 4)


## The HUD readout of a person's choices for this move: spinnaker, wind cards
## and, when the aimed move lands on a campsite, the camp prompt.
func _choices() -> String:
	var p: RefCounted = _game.players[_game.current]
	var out := PackedStringArray()
	if _camped_at_night():
		out.append("CAMPED, %d of %d points" % [p.points, _game.cfg.camp_max])
		out.append("[T] trade for %s" % ("a spinnaker (2 pts)" if _trade == "spinnaker" else "wind cards"))
		out.append("[Enter] stay   or aim and click to break camp and sail on, reefed")
		return "   ".join(out)
	if p.spinnaker_up:
		out.append("spinnaker flying")
	elif p.spinnakers > 0:
		out.append("[S] spinnaker %s" % ("RAISE (broad reach or run)" if _raise else "off"))
	out.append("[+/-] wind cards %d" % _spend)
	if _game.legal_headings(_game.current, (_game.wind + _spend) % 8).is_empty():
		out.append("no heading in this wind: [+] turn it, or [Enter] pass")
	if _heading >= 0 and _legal:
		var tp: Array = human_turn(_game, _heading, _spend, _raise, true)
		if tp[0].camp:
			var what := ("CAMP for a spinnaker" if _restock == "spinnaker" else "CAMP for wind cards") if _game.cfg.restock else ("CAMP (points for %s)" % ("a spinnaker" if _restock == "spinnaker" else "wind cards") if _game.night_on() else "CAMP")
			out.append("[C] campsite here: %s" % (what if _camp else "sail on"))
	return "   ".join(out)


## The time of day for the counters: [phase, rounds left], phase "" without
## the night rule (rounds left 0), else "night" (left: rounds to dawn), "dusk"
## (the last cfg.dusk day rounds, camping open) or "day" (left: rounds to
## dark).
static func clock(g: RefCounted) -> Array:
	if not g.night_on():
		return ["", 0]
	var cycle: int = g.cfg.day_rounds + g.cfg.night_rounds
	if g.is_night():
		return ["night", cycle - (g.round_no - 1) % cycle]
	var dark: int = g.rounds_to_dark()
	return ["dusk" if dark <= g.cfg.dusk else "day", dark]


## The pause menu (Esc): a dim screen with Resume, Save and Main menu.
func _build_pause(layer: CanvasLayer) -> void:
	_pause.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause.visible = false
	var dim := ColorRect.new()
	dim.color = Color(0.05, 0.07, 0.12, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause.add_child(dim)
	var col := _pause_col
	col.set_anchors_preset(Control.PRESET_CENTER)
	col.offset_left = -110
	col.offset_right = 110
	col.offset_top = -110
	col.offset_bottom = 110
	col.add_theme_constant_override("separation", 18)
	_pause.add_child(col)
	var note := _pause_note
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.text = "PAUSED"
	note.add_theme_font_size_override("font_size", 26)
	col.add_child(note)
	for b: Array in [["Resume", Color("8fcf5a"), func() -> void: _pause.visible = false], ["Save", Color("4fb8c9"), _open_slots], ["Main menu", Color("e8634f"), func() -> void: get_tree().change_scene_to_file("res://presentation/home.tscn")]]:
		var btn := PixelButton.new()
		btn.text = b[0]
		btn.face = b[1]
		btn.custom_minimum_size = Vector2(220, 52)
		btn.pressed.connect(b[2])
		col.add_child(btn)
	layer.add_child(_pause)
	_pause.add_child(_slots)
	_slots.hide()
	_slots.picked.connect(func(slot: int) -> void:
		_save_game(slot)
		_pause_note.text = "SAVED TO SLOT %d" % (slot + 1)
		_slots.hide()
		_pause_col.show())
	_slots.closed.connect(_pause_col.show)


## Save in the pause menu: the slots, unless a boat is moving.
func _open_slots() -> void:
	if _game == null or _t < 1.0:
		_pause_note.text = "can't save yet"
		return
	_pause_col.hide()
	_slots.open(true)


## Writes the game to save slot `slot`: the setup arguments, the state and
## the screenshot taken as the pause menu opened.
func _save_game(slot: int) -> void:
	Launch.write_slot(slot, {"args": _args, "state": _game.save_state(), "facing": _view.facing}, _shot)


static func _hidden_label() -> Label:
	var l := Label.new()
	l.visible = false
	return l


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 2
	add_child(layer)
	for l: Label in [_hud, _log]:
		layer.add_child(l)
		l.add_theme_color_override("font_outline_color", Color.BLACK)
		l.add_theme_constant_override("outline_size", 4)
		l.add_theme_font_size_override("font_size", 11)
	# the prompt line, centred just over the cards HUD
	_hud.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_hud.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hud.offset_left = 0.0
	_hud.offset_right = 0.0
	_hud.offset_bottom = -CardsHud.PANEL_H - 20.0
	_hud.offset_top = _hud.offset_bottom
	_hud.grow_vertical = Control.GROW_DIRECTION_BEGIN  # more lines push it up
	_counters.set_anchors_preset(Control.PRESET_FULL_RECT)
	_counters.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_counters)
	_fade.color = Color(Color("2f6383"), 0.0)  # the sea's colour, so the swing reads as a blink of water
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_fade)
	layer.move_child(_fade, 0)  # under the prompt, the cards and the counters
	var top := CanvasLayer.new()
	top.layer = 3  # over the cards, counters and wind rose, so the pause dims them too
	add_child(top)
	_build_pause(top)
	_cards.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cards.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_cards)
	layer.add_child(_wind)
	_wind.draw.connect(func() -> void: if _game != null: WindRose.draw(_wind, Vector2(get_viewport_rect().size.x - WindRose.RADIUS - 10, WindRose.TOP + 8), (_game.wind + _spend) % 8, _view.facing))
