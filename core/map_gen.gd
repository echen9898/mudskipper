extends RefCounted
## Procedural archipelago: a map config in, a board out.
##
## 1. Land per block from a height value: noise alone, or the config's layout
##    shapes plus noise (context section 27), with open water forced round
##    the course and along the map edge.
## 2. Clean-up at block level: no water channel narrower than `channel`
##    blocks, no enclosed lakes, coves, and shore padding if `pad`.
## 3. Corner heights from the same value; shore type and trees from more
##    noise, for the art.
## 4. Course: start line, marks A, B, C and their gates.

const Board := preload("res://core/board.gd")
const Course := preload("res://core/course.gd")


## The first board from seed_value upwards that every one of the 8 winds can
## finish, or null if none in max_tries. Its seed is in board_seed().
static func generate_fair(cfg: RefCounted) -> RefCounted:
	var base: int = cfg.seed_value
	for k in cfg.max_tries:
		cfg.seed_value = base + k
		var board := generate(cfg)
		if not Course.turns_by_wind(board).has(-1):
			cfg.seed_value = base
			board.set_meta("seed", base + k)
			return board
	cfg.seed_value = base
	return null


static func generate(cfg: RefCounted) -> RefCounted:
	var w: int = cfg.width
	var h: int = cfg.height
	var board := Board.new(w, h)
	var noise := _noise(cfg.seed_value, cfg.frequency)
	var shapes := _shapes(cfg.layout, w, h)
	if not shapes.is_empty():
		# finer noise for layout coasts, so big smooth shapes break up like
		# noise islands (section 28)
		shapes[0].detail = _noise(cfg.seed_value + 2, cfg.frequency * 3.0)
	var start := Vector2i((cfg.start * Vector2(w - 1, h - 1)).round())
	var marks: Array[Vector2i] = []
	for m: Vector2 in cfg.marks:
		marks.append(Vector2i((m * Vector2(w - 1, h - 1)).round()))
	var mask := PackedByteArray()
	mask.resize(w * h)
	for by in h:
		for bx in w:
			var b := Vector2i(bx, by)
			var clear: bool = bx < cfg.edge or by < cfg.edge or bx >= w - cfg.edge or by >= h - cfg.edge
			clear = clear or Vector2(b - start).length() < cfg.start_clear
			for m in marks:
				clear = clear or Vector2(b - m).length() < cfg.mark_clear
			mask[by * w + bx] = 1 if not clear and _height(cfg, noise, shapes, bx, by) > 0.0 else 0
	var slots := _force_beach(cfg, mask, start)
	_widen_channels(mask, w, h, cfg.channel)
	_fill_lakes(mask, w, h, start)
	var coves := _carve_coves(cfg, mask, start, slots)
	# heights on art-cell corners, in block units: corner (i, j) is at (i/2, j/2)
	var cw := 2 * w + 1
	var levels := PackedByteArray()
	levels.resize(cw * (2 * h + 1))
	for j in 2 * h + 1:
		for i in cw:
			levels[j * cw + i] = 1 + maxi(0, int(_height(cfg, noise, shapes, i * 0.5 - 0.5, j * 0.5 - 0.5) / cfg.hill_step))
	board.set_land(mask, levels)
	if cfg.pad:
		_pad(board)
	for c: Array in coves:  # reopen the notch and its mouth
		for b: Vector2i in c:
			board.closed[b.y * w + b.x] = 0
		board.coves.append(c[0])
	board.beach = slots
	board.beach_land = -Vector2i(cfg.beach_dir.round())
	var shore_noise := _noise(cfg.seed_value + 1, cfg.frequency * 2.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = cfg.seed_value
	for j in 2 * h:
		for i in 2 * w:
			board.shore[j * 2 * w + i] = 1 if shore_noise.get_noise_2d(i * 0.5, j * 0.5) > cfg.beach else 0
			var low := mini(mini(board.corner(i, j), board.corner(i + 1, j)), mini(board.corner(i, j + 1), board.corner(i + 1, j + 1)))
			if low >= 3 and rng.randf() < cfg.tree_chance:
				board.trees.append(Vector2i(i, j))
	for b in slots:
		# sand on the strip and the block behind it, so the beach reads wide
		for d in [1, 2]:
			var l: Vector2i = b + board.beach_land * d
			for k in 4:
				var c := Vector2i(2 * l.x + k % 2, 2 * l.y + k / 2)
				if board.in_bounds(l) and board.is_land(l):
					board.shore[c.y * 2 * w + c.x] = 1
	_place_course(board, start, marks)
	return board


## The start beach's slots (MapConfig.beach_dir), after forcing its land into
## mask: a straight strip one block behind the slot row, from the first slot
## to the last, and `channel` rows of water in front of it reaching two
## blocks past the end slots, so the channel clean-up leaves the slots alone
## and padding never closes the blocks in front of a slot (every slot can
## sail off in any wind). Empty without a beach.
static func _force_beach(cfg: RefCounted, mask: PackedByteArray, start: Vector2i) -> Array[Vector2i]:
	var slots: Array[Vector2i] = []
	var dir := Vector2i(cfg.beach_dir.round())
	if dir == Vector2i.ZERO:
		return slots
	var across := Vector2i(absi(dir.y), absi(dir.x))
	var n: int = cfg.beach_slots
	for s in range(-n - 1, n + 2):
		for d in range(cfg.beach_back + 1 - cfg.channel, cfg.beach_back + 2):
			var b: Vector2i = start - dir * d + across * s
			var sand: bool = d == cfg.beach_back + 1
			if b.x >= 0 and b.y >= 0 and b.x < cfg.width and b.y < cfg.height and (absi(s) < n or not sand):
				mask[b.y * cfg.width + b.x] = 1 if sand else 0
	for k in n:
		slots.append(start - dir * cfg.beach_back + across * (2 * k - n + 1))
	return slots


static func _noise(seed_value: int, frequency: float) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.seed = seed_value
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = frequency
	n.fractal_octaves = 4
	return n


## Layout shapes in block units, ready for _height(). An unknown shape type is
## an error and is left out.
static func _shapes(layout: Array, w: int, h: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for s: Dictionary in layout:
		if s.get("shape", "") != "ellipse":
			push_error("map layout: unknown shape %s" % [s])
			continue
		var a := deg_to_rad(float(s.get("angle", 0.0)))
		out.append({"c": Vector2(s.center[0], s.center[1]) * Vector2(w - 1, h - 1), "r": Vector2(s.radius[0], s.radius[1]) * Vector2(w, h), "rot": Vector2(cos(a), -sin(a)), "rough": float(s.get("rough", 0.5)), "sea": bool(s.get("sea", false))})
	return out


## How far above the land level a point is (blocks, x east, y south): land
## where > 0, and hill steps of hill_step above that. Without shapes, noise
## against `land`. With shapes, the best land shape's score (1 at its centre,
## 0 on its edge), cut down by any sea shape, plus noise times the deciding
## shape's rough.
static func _height(cfg: RefCounted, noise: FastNoiseLite, shapes: Array[Dictionary], x: float, y: float) -> float:
	var n := noise.get_noise_2d(x, y)
	if shapes.is_empty():
		return n - cfg.land
	var v := -1.0
	var rough := 0.5
	for land_pass: bool in [true, false]:
		for s in shapes:
			if s.sea == land_pass:
				continue
			var d: Vector2 = Vector2(x, y) - s.c
			var local := Vector2(d.x * s.rot.x - d.y * s.rot.y, d.x * s.rot.y + d.y * s.rot.x)  # rotated by -angle
			var score: float = 1.0 - (local / s.r).length()
			if land_pass and score > v or not land_pass and -score < v:
				v = score if land_pass else -score
				rough = s.rough
	return v + rough * (n + cfg.coast_detail * shapes[0].detail.get_noise_2d(x, y))


## Turns into land every water block that is not part of a size x size square
## of water, until none is left, so every channel is at least size blocks wide.
## Squares may run off the map, which counts as open sea.
static func _widen_channels(mask: PackedByteArray, w: int, h: int, size: int) -> void:
	var changed := true
	while changed:
		changed = false
		var keep := PackedByteArray()
		keep.resize(w * h)
		for y0 in range(1 - size, h):
			for x0 in range(1 - size, w):
				var all_water := true
				for k in size * size:
					var x := x0 + k % size
					var y := y0 + k / size
					if x >= 0 and y >= 0 and x < w and y < h and mask[y * w + x] == 1:
						all_water = false
						break
				if not all_water:
					continue
				for k in size * size:
					var x := x0 + k % size
					var y := y0 + k / size
					if x >= 0 and y >= 0 and x < w and y < h:
						keep[y * w + x] = 1
		for k in w * h:
			if mask[k] == 0 and keep[k] == 0:
				mask[k] = 1
				changed = true


## Cuts up to cfg.coves notches into mask (context section 30), each a land
## block turned to water: land behind it and on both sides, water in front
## (the mouth), and a block ahead of the mouth that padding leaves open, so
## the mouth is the way in from open sea. Picked
## in a seeded random order, cove_spacing apart, away from the start and its
## beach. Returns [notch, mouth] pairs.
static func _carve_coves(cfg: RefCounted, mask: PackedByteArray, start: Vector2i, slots: Array[Vector2i]) -> Array[Array]:
	var out: Array[Array] = []
	if cfg.coves <= 0:
		return out
	var w: int = cfg.width
	var h: int = cfg.height
	var is_land := func(b: Vector2i) -> bool: return b.x >= 0 and b.y >= 0 and b.x < w and b.y < h and mask[b.y * w + b.x] == 1
	var is_sea := func(b: Vector2i) -> bool: return b.x >= 0 and b.y >= 0 and b.x < w and b.y < h and mask[b.y * w + b.x] == 0
	var cands: Array[Array] = []
	for y in h:
		for x in w:
			var b := Vector2i(x, y)
			if not is_land.call(b) or Vector2(b - start).length() < cfg.start_clear + 3.0:
				continue
			var near_beach := false
			for s in slots:
				near_beach = near_beach or Vector2(b - s).length() < 4.0
			if near_beach:
				continue
			for d: Vector2i in [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]:
				var side := Vector2i(d.y, d.x)
				var ok: bool = is_sea.call(b + d) and is_land.call(b - d) and is_land.call(b + side) and is_land.call(b - side)
				var way_out := false  # a block in front of the mouth stays open after padding
				for k in [-1, 0, 1]:
					var f: Vector2i = b + d * 2 + side * k
					var clear := true
					for q: Vector2i in [f + Vector2i(-1, -1), f + Vector2i(0, -1), f + Vector2i(1, -1), f + Vector2i(-1, 0), f, f + Vector2i(1, 0), f + Vector2i(-1, 1), f + Vector2i(0, 1), f + Vector2i(1, 1)]:
						clear = clear and (is_sea.call(q) or not (q.x >= 0 and q.y >= 0 and q.x < w and q.y < h))
					way_out = way_out or (clear and is_sea.call(f))
				ok = ok and way_out
				if ok:
					cands.append([b, b + d])
	var rng := RandomNumberGenerator.new()
	rng.seed = cfg.seed_value + 3
	for k in range(cands.size() - 1, 0, -1):
		var j := rng.randi_range(0, k)
		var t: Array = cands[k]
		cands[k] = cands[j]
		cands[j] = t
	for c: Array in cands:
		if out.size() == cfg.coves:
			break
		var far := true
		for o: Array in out:
			far = far and Vector2(c[0] - o[0]).length() >= cfg.cove_spacing
		if far:
			out.append(c)
			mask[c[0].y * w + c[0].x] = 0
	return out


## Closes every water block with land on a side or a corner (context
## section 27). Off the map counts as open sea.
static func _pad(board: RefCounted) -> void:
	for y in board.height:
		for x in board.width:
			var b := Vector2i(x, y)
			if board.is_land(b):
				continue
			for dy in [-1, 0, 1]:
				for dx in [-1, 0, 1]:
					var q := b + Vector2i(dx, dy)
					if board.in_bounds(q) and board.is_land(q):
						board.closed[y * board.width + x] = 1


## Turns into land all water not connected (side by side) to the start.
static func _fill_lakes(mask: PackedByteArray, w: int, h: int, start: Vector2i) -> void:
	var reached := PackedByteArray()
	reached.resize(w * h)
	var todo: Array[Vector2i] = [start]
	reached[start.y * w + start.x] = 1
	while not todo.is_empty():
		var p: Vector2i = todo.pop_back()
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var q := p + d
			var k := q.y * w + q.x
			if q.x >= 0 and q.y >= 0 and q.x < w and q.y < h and mask[k] == 0 and reached[k] == 0:
				reached[k] = 1
				todo.append(q)
	for k in w * h:
		if reached[k] == 0:
			mask[k] = 1


## Start line across the start block's north edge, crossed northwards to start
## and southwards to finish; boats start in the 2 rows below it. Each mark's
## gate is a ray pointing away from the middle of the course.
static func _place_course(board: RefCounted, start: Vector2i, marks: Array[Vector2i]) -> void:
	board.marks = marks
	# ends off whole and half positions: see Rules.crosses()
	var a := Vector2(start.x - 3.4, start.y - 0.5)
	var b := Vector2(start.x + 3.4, start.y - 0.5)
	board.gates.assign([PackedVector2Array([a, b])])
	var middle := Vector2.ZERO
	for m in marks:
		middle += Vector2(m) / marks.size()
	for m in marks:
		var away := Vector2(m) - middle
		var u := Vector2(signf(away.x), 0) if absf(away.x) > absf(away.y) else Vector2(0, signf(away.y))
		var o := Vector2(m) + Vector2(absf(u.y), absf(u.x)) * 0.25
		board.gates.append(PackedVector2Array([o, o + u * 1000.0]))
	board.gates.append(PackedVector2Array([b, a]))
	for dy in [0, 1]:
		for dx in range(-3, 4):
			var s := start + Vector2i(dx, dy)
			if board.is_open(s):
				board.start_blocks.append(s)
