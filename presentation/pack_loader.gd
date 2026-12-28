extends RefCounted
## The only code that reads asset packs (pixgen's output in res://assets).
##
## load_pack() reads pack.json and every asset.json, loads the sheets through
## Godot's import system, and checks it all against what the game expects
## (content/art.json). frame() then returns an AtlasTexture for an asset,
## state, axis values and palette variant.
##
## Images go through load(), never a file path: an exported app has no PNGs,
## only their imported versions. The JSON files need *.json in the export
## filter.

const FORMAT := 2  # 2: named cameras

var assets: Dictionary = {}  # id -> asset.json contents
var _sheets: Dictionary = {}  # "id/variant" -> Texture2D


## Reads and checks the pack. Returns every problem found; empty means usable.
func load_pack(dir: String = "res://assets", expected_path: String = "res://content/art.json") -> Array[String]:
	var expected: Variant = _read_json(expected_path)
	var pack: Variant = _read_json(dir.path_join("pack.json"))
	if expected == null or pack == null:
		return _one("cannot read %s or %s" % [expected_path, dir.path_join("pack.json")])
	var found := {}
	var sheets := {}
	for id: String in pack.get("assets", []):
		var asset: Variant = _read_json(dir.path_join(id).path_join("asset.json"))
		if asset == null:
			continue  # check() reports it as missing
		found[id] = asset
		for variant: String in asset.get("sheets", {}):
			var path := dir.path_join(id).path_join(asset.sheets[variant])
			sheets[id + "/" + variant] = load(path) if ResourceLoader.exists(path) else null
	var errors := check(pack, found, sheets, expected)
	if errors.is_empty():
		assets = found
		_sheets = sheets
	return errors


## Every reason the pack is unusable. Pure, so tests can feed it broken data.
static func check(pack: Dictionary, found: Dictionary, sheets: Dictionary, expected: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	if int(pack.get("format", -1)) != FORMAT:
		errors.append("pack format %s, this game reads %d" % [pack.get("format"), FORMAT])
	var cameras: Dictionary = pack.get("cameras", {})
	for name: String in cameras:
		if not expected.cameras.has(name):
			errors.append("pack camera %s is not in content/art.json" % name)
			continue
		for key in ["ppm", "elevation_deg"]:
			if cameras[name].get(key) != expected.cameras[name][key]:
				errors.append("pack camera %s: %s is %s, the game expects %s" % [name, key, cameras[name].get(key), expected.cameras[name][key]])
	for id: String in pack.get("assets", []):
		if not found.has(id):
			errors.append("%s: asset.json missing" % id)
			continue
		var asset: Dictionary = found[id]
		if not cameras.has(asset.get("camera", "")):
			errors.append("%s: camera %s is not in pack.json" % [id, asset.get("camera")])
		for variant: String in asset.sheets:
			var sheet: Texture2D = sheets.get(id + "/" + variant)
			if sheet == null:
				errors.append("%s: sheet %s missing" % [id, asset.sheets[variant]])
				continue
			for state: String in asset.states:
				var body: Dictionary = asset.states[state]
				var want := 1
				for values: Array in body.axes.values():
					want *= values.size()
				if body.frames.size() != want:
					errors.append("%s %s: %d frames, axes need %d" % [id, state, body.frames.size(), want])
				for r: Array in body.frames:
					if r[0] + r[2] > sheet.get_width() or r[1] + r[3] > sheet.get_height():
						errors.append("%s %s %s: frame %s is outside the %dx%d sheet" % [id, variant, state, r, sheet.get_width(), sheet.get_height()])
						break
	return errors


## The frame for these axis values, e.g. frame("wildlife/moose", "idle",
## {"facing": 90}). Variant "" means the asset's first. Null if not found.
func frame(id: String, state: String, axes: Dictionary = {}, variant: String = "") -> AtlasTexture:
	var asset: Dictionary = assets.get(id, {})
	if asset.is_empty() or not asset.states.has(state):
		push_error("no asset %s with state %s" % [id, state])
		return null
	if variant == "":
		variant = asset.sheets.keys()[0]
	# frames are in itertools.product order: the last axis changes fastest
	var body: Dictionary = asset.states[state]
	var index := 0
	for axis: String in body.axes:
		var values: Array = body.axes[axis]
		var i := values.find(float(axes.get(axis, values[0])))
		if i < 0:
			push_error("%s %s: %s has no value %s" % [id, state, axis, axes[axis]])
			return null
		index = index * values.size() + i
	var r: Array = body.frames[index]
	var tex := AtlasTexture.new()
	tex.atlas = _sheets[id + "/" + variant]
	tex.region = Rect2(r[0], r[1], r[2], r[3])
	return tex


## The point of the frame that sits on the ground or water line, in pixels.
func pivot(id: String) -> Vector2:
	var p: Array = assets[id].pivot
	return Vector2(p[0], p[1])


func is_placeholder(id: String) -> bool:
	return assets[id].placeholder


static func _read_json(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	var json := JSON.new()
	return json.data if json.parse(FileAccess.get_file_as_string(path)) == OK and json.data is Dictionary else null


static func _one(message: String) -> Array[String]:
	return [message]
