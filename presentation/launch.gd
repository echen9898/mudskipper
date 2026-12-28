extends RefCounted
## How the menus start a game (context section 36, items 15 to 17): the setup
## chosen on the setup screen is kept in user://setup.json and handed to the
## play scene as its command-line style arguments; a saved game is
## user://save.json (presentation/play.gd writes and reads it).

const SETUP_FILE := "user://setup.json"
const SAVE_FILE := "user://save.json"
const DEFAULT := {"setup": "standard", "players": 4, "humans": 1, "map": "", "game": -1}

## Arguments play.gd reads instead of the command line when set (cleared once
## read).
static var args: PackedStringArray = []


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


static func has_save() -> bool:
	return FileAccess.file_exists(SAVE_FILE)


## Continues the saved game.
static func continue_saved(tree: SceneTree) -> void:
	args = PackedStringArray(["--load"])
	tree.change_scene_to_file("res://presentation/play.tscn")
