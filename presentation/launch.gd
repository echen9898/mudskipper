extends RefCounted
## How the menus start a game (context section 36, items 15 to 17): the setup
## chosen on the setup screen is kept in user://setup.json and handed to the
## play scene as its command-line style arguments. Saved games go in five
## slots (context section 39, B4), user://saves/slot_N.save (the setup
## arguments, the game state and the write time) with slot_N.png (a
## screenshot); Continue loads the newest, Load picks one.
##
## It also keeps the slow work off the buttons (context section 39, B3):
## boards are built once per run, in the background where it can (a map takes
## about 4 s to generate), and a game's bot build is left to stop on its own
## thread when the player leaves the game instead of being waited out.

const SETUP_FILE := "user://setup.json"
const SAVE_FILE := "user://save.json"  # the single save before slots; moved into slot 1
const SAVE_DIR := "user://saves/"
const SLOTS := 5
const AUTOSAVE := SLOTS  # a sixth, hidden slot written after every turn; Continue sees it, the slot menu doesn't
const SHOT_WIDTH := 320  # px wide a slot's screenshot is kept at
const Solver := preload("res://core/solver.gd")
const Route := preload("res://core/route.gd")
const ChartView := preload("res://presentation/chart_view.gd")
const DEFAULT := {"setup": "standard", "players": 4, "humans": 1, "map": "", "game": -1}

## Arguments play.gd reads instead of the command line when set (cleared once
## read).
static var args: PackedStringArray = []
# boards by map and voyage ("map|voyage"); nothing changes a board once
# Voyage.setup has laid the course over it, so the menus and games share them.
# A static cache: it lives as long as the program, which is the point
static var _boards := {}
static var _lock := Mutex.new()
static var _builder: Thread  # building boards in the background, or null
static var _retired: Array[Thread] = []  # bot builds told to stop, not yet joined


## The cache key of setup s's board.
static func board_key(s: RefCounted) -> String:
	return "%s|%s" % [s.names.map, s.names.voyage]


## Setup s's board if it has been built, else null (never waits).
static func cached_board(s: RefCounted) -> RefCounted:
	_lock.lock()
	var b: RefCounted = _boards.get(board_key(s))
	_lock.unlock()
	return b


## Setup s's board: from the cache, else from the background build (waited
## for), else built now. Null if no fair board was found.
static func board_for(s: RefCounted) -> RefCounted:
	var b := cached_board(s)
	if b == null and _builder != null:
		_builder.wait_to_finish()
		_builder = null
		b = cached_board(s)
	if b == null:
		b = s.board()
		_keep(s, b)
	return b


## Starts building the boards of setups (loaded without error) not yet built,
## on a background thread; does nothing while an earlier build runs.
static func prefetch(setups: Array) -> void:
	if _builder != null:
		if _builder.is_alive():
			return
		_builder.wait_to_finish()
		_builder = null
	var todo := []
	var keys := {}
	for s: RefCounted in setups:
		if s.error == "" and cached_board(s) == null and not keys.has(board_key(s)):
			keys[board_key(s)] = true
			todo.append(s)
	if todo.is_empty():
		return
	_builder = Thread.new()
	_builder.start(func() -> void:
		for s: RefCounted in todo:
			_keep(s, s.board()))


## Caches board b for setup s, with its chart route line (ChartView).
static func _keep(s: RefCounted, b: RefCounted) -> void:
	if b == null:
		return
	b.set_meta(ChartView.ROUTE_META, Route.line(b))
	_lock.lock()
	_boards[board_key(s)] = b
	_lock.unlock()


## Takes a game's bot-building thread when the game closes: the build is told
## to stop (Solver.stop) and joined later by reap(), so leaving a game doesn't
## wait for the solver to reach a stopping point.
static func retire(t: Thread) -> void:
	if not t.is_alive():
		t.wait_to_finish()  # done already: nothing to stop
		return
	Solver.stop = true
	_retired.append(t)


## True while a retired bot build is still stopping (call reap first).
static func stopping() -> bool:
	return not _retired.is_empty()


## Waits for every background thread (board builds, retired bot builds):
## at quit.
static func join_all() -> void:
	if _builder != null:
		_builder.wait_to_finish()
		_builder = null
	reap(true)


## Quits at once as far as the player sees: the window minimizes while
## background work stops.
static func quit(tree: SceneTree) -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_MINIMIZED)
	tree.quit()


## Joins the retired bot builds that have stopped (all of them, waiting, if
## wait); once none is left, new builds may run again (Solver.stop off).
static func reap(wait: bool) -> void:
	for t: Thread in _retired.duplicate():
		if wait or not t.is_alive():
			t.wait_to_finish()
			_retired.erase(t)
	if _retired.is_empty():
		Solver.stop = false


## The last setup chosen (DEFAULT keys), or DEFAULT.
static func load_setup() -> Dictionary:
	var out := DEFAULT.duplicate()
	if FileAccess.file_exists(SETUP_FILE):
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(SETUP_FILE))
		if d is Dictionary:
			for k: String in out:
				if d.has(k):
					out[k] = d[k]
	if not FileAccess.file_exists("res://configs/setups/%s.json" % out.setup):
		out.setup = DEFAULT.setup  # a setup deleted since it was saved (section 37)
	return out


static func save_setup(s: Dictionary) -> void:
	var f := FileAccess.open(SETUP_FILE, FileAccess.WRITE)
	f.store_string(JSON.stringify(s))


## Play arguments for setup s.
static func args_for(s: Dictionary) -> PackedStringArray:
	var a := PackedStringArray(["--setup=%s" % s.setup, "--players=%d" % int(s.players), "--humans=%d" % int(s.humans)])
	if str(s.map) != "":
		a.append("--map=%s" % s.map)
	if int(s.game) >= 0:
		a.append("--game=%d" % int(s.game))
	return a


## Starts a game with the last setup.
static func start(tree: SceneTree) -> void:
	args = args_for(load_setup())
	tree.change_scene_to_file("res://presentation/play.tscn")


## True if any slot holds a saved game.
static func has_save() -> bool:
	return newest_slot() >= 0


## Continues the newest saved game.
static func continue_saved(tree: SceneTree) -> void:
	load_slot(tree, newest_slot())


## Plays the game saved in slot i (0-based).
static func load_slot(tree: SceneTree, i: int) -> void:
	args = PackedStringArray(["--load=%d" % i])
	tree.change_scene_to_file("res://presentation/play.tscn")


static func slot_file(i: int, dir: String = SAVE_DIR) -> String:
	return "%sslot_%d.save" % [dir, i + 1]


static func shot_file(i: int, dir: String = SAVE_DIR) -> String:
	return "%sslot_%d.png" % [dir, i + 1]


## Writes a save to slot i: data ("args" and "state", as play.gd makes
## them) plus "time" (now, unix seconds); and the screenshot shot, if given,
## scaled down to SHOT_WIDTH.
static func write_slot(i: int, data: Dictionary, shot: Image = null, dir: String = SAVE_DIR) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	var d := data.duplicate()
	d["time"] = Time.get_unix_time_from_system()
	var f := FileAccess.open(slot_file(i, dir), FileAccess.WRITE)
	f.store_string(var_to_str(d))
	f.close()
	if shot != null and not shot.is_empty():
		var img := shot.duplicate() as Image
		img.resize(SHOT_WIDTH, maxi(1, roundi(SHOT_WIDTH * float(img.get_height()) / img.get_width())), Image.INTERPOLATE_BILINEAR)
		img.save_png(shot_file(i, dir))
	elif FileAccess.file_exists(shot_file(i, dir)):
		DirAccess.remove_absolute(shot_file(i, dir))  # not the old game's picture


## The save in slot i, or {} if the slot is empty or unreadable.
static func read_slot(i: int, dir: String = SAVE_DIR) -> Dictionary:
	if dir == SAVE_DIR:
		_adopt_old_save()
	if not FileAccess.file_exists(slot_file(i, dir)):
		return {}
	var d: Variant = str_to_var(FileAccess.get_file_as_string(slot_file(i, dir)))
	return d if d is Dictionary and d.has("args") and d.has("state") else {}


## Slot i's screenshot, or null.
static func slot_shot(i: int, dir: String = SAVE_DIR) -> Texture2D:
	if not FileAccess.file_exists(shot_file(i, dir)):
		return null
	var img := Image.load_from_file(shot_file(i, dir))
	return ImageTexture.create_from_image(img) if img != null else null


## The slot written last, or -1 if all are empty.
static func newest_slot(dir: String = SAVE_DIR) -> int:
	var best := -1
	var best_time := -INF
	for i in SLOTS + 1:  # the autosave too
		var d := read_slot(i, dir)
		if not d.is_empty() and float(d.get("time", 0.0)) > best_time:
			best = i
			best_time = float(d.get("time", 0.0))
	return best


## A save's write time as local "YYYY-MM-DD HH:MM".
static func time_text(unix: float) -> String:
	var local := int(unix) + int(Time.get_time_zone_from_system().bias) * 60
	return Time.get_datetime_string_from_unix_time(local, true).left(16)


## Moves the one save from before slots (SAVE_FILE) into slot 1, if slot 1
## is free, keeping its file time as the write time.
static func _adopt_old_save() -> void:
	if not FileAccess.file_exists(SAVE_FILE) or FileAccess.file_exists(slot_file(0)):
		return
	var d: Variant = str_to_var(FileAccess.get_file_as_string(SAVE_FILE))
	if d is Dictionary and d.has("args") and d.has("state"):
		DirAccess.make_dir_recursive_absolute(SAVE_DIR)
		d["time"] = float(FileAccess.get_modified_time(SAVE_FILE))
		var f := FileAccess.open(slot_file(0), FileAccess.WRITE)
		f.store_string(var_to_str(d))
		f.close()
	DirAccess.remove_absolute(SAVE_FILE)
