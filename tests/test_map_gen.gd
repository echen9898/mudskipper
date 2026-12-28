extends "res://tests/test_case.gd"
## The archipelago generator: deterministic, clean, and finishable.

const MapConfig := preload("res://core/map_config.gd")
const MapGen := preload("res://core/map_gen.gd")
const Course := preload("res://core/course.gd")
const ConfigFile_ := preload("res://core/config_file.gd")


func test_same_config_same_board() -> void:
	var a := MapGen.generate(MapConfig.new())
	var b := MapGen.generate(MapConfig.new())
	check(a.land == b.land and a.corners == b.corners and a.trees == b.trees, "the same config gives the same board")


func test_channels_at_least_two_wide() -> void:
	var b := MapGen.generate(MapConfig.new())
	for y in b.height:
		for x in b.width:
			if b.is_land(Vector2i(x, y)) or _in_cove(b, Vector2i(x, y)):
				continue
			var in_square := false
			for dy in [-1, 0]:
				for dx in [-1, 0]:
					var ok := true
					for k in 4:
						var q := Vector2i(x + dx + k % 2, y + dy + k / 2)
						ok = ok and b.in_bounds(q) and not b.is_land(q)
					in_square = in_square or ok
			if not in_square:
				check(false, "water block %s is in no 2 x 2 square of water" % [Vector2i(x, y)])
				return


func test_fair_board_finishable_in_every_wind() -> void:
	var b := MapGen.generate_fair(MapConfig.new())
	check(b != null, "a fair board is found within max_tries seeds")
	if b != null:
		var turns := Course.turns_by_wind(b)
		check(not turns.has(-1), "every wind can finish: %s" % [turns])
		check(b.marks.size() == 3 and b.gates.size() == 5 and not b.start_blocks.is_empty(), "course has 3 marks, 5 gates and start blocks")


func test_standard_1_unchanged_by_layout_code() -> void:
	var b := MapGen.generate_fair(MapConfig.new())
	# pinned from the board before layouts, padding and channel sizes (session 15)
	check(hash(b.land) == 2264278290 and hash(b.corners) == 2537197952, "the default noise map is bit-identical to before")
	check(b.closed.count(1) == 0, "no padding unless the map asks for it")


func _circuit() -> RefCounted:
	var cfg := MapConfig.new()
	var err := ConfigFile_.apply(cfg, "maps", "circuit_1")
	check(err == "", err)
	return cfg


func test_layout_shapes_make_land_and_sea() -> void:
	var cfg := _circuit()
	var b := MapGen.generate(cfg)
	var land_cfg := _circuit()
	land_cfg.layout = cfg.layout.filter(func(s: Dictionary) -> bool: return not s.get("sea", false))
	var land_b := MapGen.generate(land_cfg)  # land centres checked without the sea cuts
	for s: Dictionary in cfg.layout:
		var sea: bool = s.get("sea", false)
		var c := Vector2i((Vector2(s.center[0], s.center[1]) * Vector2(b.width - 1, b.height - 1)).round())
		c = c.clamp(Vector2i.ZERO, Vector2i(b.width - 1, b.height - 1))
		check((b if sea else land_b).is_land(c) != sea, "shape centred at %s gives %s" % [c, "sea" if sea else "land"])


func test_padding_closes_shore_water() -> void:
	var b := MapGen.generate(_circuit())
	for y in b.height:
		for x in b.width:
			var p := Vector2i(x, y)
			if b.is_land(p):
				continue
			var shore := false
			for d in 9:
				var q := p + Vector2i(d % 3 - 1, d / 3 - 1)
				shore = shore or b.in_bounds(q) and b.is_land(q)
			if _in_cove(b, p):
				continue
			if shore != (b.closed[y * b.width + x] == 1) or (shore and b.is_open(p)):
				check(false, "block %s: next to land %s, closed %s" % [p, shore, b.closed[y * b.width + x]])
				return


## True if p is a cove's notch or mouth (the open block beside a notch).
func _in_cove(b: RefCounted, p: Vector2i) -> bool:
	for c: Vector2i in b.coves:
		if c == p or (absi(c.x - p.x) + absi(c.y - p.y) == 1 and b.is_open(p)):
			return true
	return false


func test_coves_are_notches_with_one_way_in() -> void:
	var cfg := _circuit()
	cfg.coves = 40
	var b := MapGen.generate(cfg)
	check(b.coves.size() >= 20, "circuit_1 fits at least 20 coves, got %d" % b.coves.size())
	var sides: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
	for c in b.coves:
		var land := 0
		var ways: Array[Vector2i] = []
		for d in sides:
			land += 1 if b.is_land(c + d) else 0
			if b.is_open(c + d):
				ways.append(c + d)
		check(b.is_open(c) and land == 3 and ways.size() == 1, "cove %s: open notch, land on 3 sides, one mouth" % c)
		if ways.size() != 1:
			return
		var out := false  # the mouth leads to water no land touches
		for e in 9:
			var q: Vector2i = ways[0] + 2 * (ways[0] - c) + Vector2i(e % 3 - 1, e / 3 - 1) - (ways[0] - c)
			out = out or (q != ways[0] and q != c and b.is_open(q) and not _in_cove(b, q))
		check(out, "cove %s: its mouth opens onto sailable water" % c)


func test_channels_at_least_four_wide() -> void:
	var b := MapGen.generate(_circuit())
	for y in b.height:
		for x in b.width:
			if b.is_land(Vector2i(x, y)) or _in_cove(b, Vector2i(x, y)):
				continue
			var in_square := false
			for k in 16:
				var ok := true
				for m in 16:
					var q := Vector2i(x - k % 4 + m % 4, y - k / 4 + m / 4)
					ok = ok and not (b.in_bounds(q) and b.is_land(q))  # off the map is open sea
				in_square = in_square or ok
			if not in_square:
				check(false, "water block %s is in no 4 x 4 square of water" % [Vector2i(x, y)])
				return


func test_circuit_1_fair() -> void:
	check(MapGen.generate_fair(_circuit()) != null, "circuit_1 finds a board every wind can finish")
