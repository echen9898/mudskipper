extends RefCounted
## A setup: one named map, voyage and rules (context/context.md section 15).
## configs/setups/<name>.json is {"map", "voyage", "rules"}, each the name of a
## file in configs/maps/, configs/voyages/ or configs/rules/.
##
## Command line, for every tool: --setup=NAME (default standard), and
## --map=, --voyage= or --rules= to swap one part.

const ConfigFile_ := preload("res://core/config_file.gd")  # not ConfigFile, a built-in
const MapConfig := preload("res://core/map_config.gd")
const VoyageConfig := preload("res://core/voyage_config.gd")
const GameConfig := preload("res://core/game_config.gd")
const MapGen := preload("res://core/map_gen.gd")
const Voyage := preload("res://core/voyage.gd")

var name := ""
var names := {"map": "", "voyage": "", "rules": ""}
var map := MapConfig.new()
var voyage := VoyageConfig.new()
var rules := GameConfig.new()
var error := ""  # why loading failed; "" if it worked


## Loads a setup, with parts swapped by name.
##
## Args:
##	setup_name: A file in configs/setups/.
##	swaps: Part ("map", "voyage" or "rules") -> file name to use instead.
static func named(setup_name: String, swaps: Dictionary = {}) -> RefCounted:
	var s := new()
	s.name = setup_name
	var data: Variant = ConfigFile_.read("%ssetups/%s.json" % [ConfigFile_.DIR, setup_name])
	if data is String:
		s.error = data
		return s
	for part: String in s.names:
		s.names[part] = swaps.get(part, data.get(part, ""))
		if s.names[part] == "":
			s.error = "setup %s names no %s" % [setup_name, part]
			return s
	for key: String in data:
		if not s.names.has(key):
			s.error = "setup %s: unknown part '%s'" % [setup_name, key]
			return s
	for part_cfg: Array in [["maps", s.map, "map"], ["voyages", s.voyage, "voyage"], ["rules", s.rules, "rules"]]:
		s.error = ConfigFile_.apply(part_cfg[1], part_cfg[0], s.names[part_cfg[2]])
		if s.error != "":
			return s
	return s


## The setup the command line asks for (see the file header).
static func from_args(args: PackedStringArray) -> RefCounted:
	var setup_name := "standard"
	var swaps := {}
	for arg in args:
		if arg.begins_with("--setup="):
			setup_name = arg.trim_prefix("--setup=")
		for part: String in ["map", "voyage", "rules"]:
			if arg.begins_with("--%s=" % part):
				swaps[part] = arg.trim_prefix("--%s=" % part)
	return named(setup_name, swaps)


## The board with the voyage laid over it, or null if no fair board was found.
func board() -> RefCounted:
	var b: RefCounted = MapGen.generate_fair(map)
	if b != null:
		Voyage.setup(b, voyage, map.start)
	return b


## One line naming the parts, for reports.
func describe() -> String:
	return "setup %s (map %s, voyage %s, rules %s)" % [name, names.map, names.voyage, names.rules]
