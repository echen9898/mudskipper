extends RefCounted
## Named JSON config files (context/context.md section 15). A file lists only
## the settings that differ from the config class's defaults; an unknown key
## or a value of the wrong type is an error, so a typo can't silently do
## nothing.

const DIR := "res://configs/"


## Sets every key of configs/<kind>/<name>.json on cfg.
##
## Args:
##	cfg: A config object (MapConfig, VoyageConfig, GameConfig, ...).
##	kind: The folder: maps, voyages, rules or setups.
##	name: The file name without .json.
##
## Returns:
##	"" on success, otherwise why it failed (cfg may be partly set).
static func apply(cfg: Object, kind: String, name: String) -> String:
	var path := "%s%s/%s.json" % [DIR, kind, name]
	var data: Variant = read(path)
	if data is String:
		return data
	for key: String in data:
		if not key in cfg:
			return "%s: unknown setting '%s'" % [path, key]
		var v: Variant = _convert(cfg.get(key), data[key])
		if v == null:
			return "%s: '%s' should look like %s, not %s" % [path, key, var_to_str(cfg.get(key)), JSON.stringify(data[key])]
		cfg.set(key, v)
	return ""


## The JSON object in a file, or a String saying why there isn't one.
static func read(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return "no config file " + path
	var json := JSON.new()  # not JSON.parse_string, which logs errors itself
	if json.parse(FileAccess.get_file_as_string(path)) != OK:
		return "%s line %d: %s" % [path, json.get_error_line(), json.get_error_message()]
	if not json.data is Dictionary:
		return path + " is not a JSON object"
	return json.data


## v from JSON as the type of the current value like, or null if it can't be.
## JSON numbers are all floats, and vectors are [x, y] lists.
static func _convert(like: Variant, v: Variant) -> Variant:
	match typeof(like):
		TYPE_INT:
			return int(v) if _number(v) and float(v) == floorf(v) else null
		TYPE_FLOAT:
			return float(v) if _number(v) else null
		TYPE_BOOL, TYPE_STRING:
			return v if typeof(v) == typeof(like) else null
		TYPE_VECTOR2:
			return Vector2(v[0], v[1]) if v is Array and v.size() == 2 and _number(v[0]) and _number(v[1]) else null
		TYPE_DICTIONARY:
			if not v is Dictionary:
				return null
			var out := {}
			for k: String in v:
				out[k] = int(v[k]) if _number(v[k]) and float(v[k]) == floorf(v[k]) else v[k]
			return out
		TYPE_ARRAY:
			if not v is Array:
				return null
			var types := [TYPE_INT, TYPE_FLOAT, TYPE_BOOL, TYPE_STRING, TYPE_VECTOR2]
			var k: int = types.find(like.get_typed_builtin()) if like.is_typed() else -1
			if like.is_typed() and k < 0:
				return null  # an array type this loader doesn't know yet
			var item: Variant = [0, 0.0, false, "", Vector2.ZERO][k] if k >= 0 else null
			var out: Array = like.duplicate()
			out.clear()
			for x: Variant in v:
				var c: Variant = _convert(item, x) if item != null else x
				if c == null:
					return null
				out.append(c)
			return out
	return null


static func _number(v: Variant) -> bool:
	return typeof(v) == TYPE_FLOAT or typeof(v) == TYPE_INT
