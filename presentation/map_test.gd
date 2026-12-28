extends Node2D
## Map test (context/context.md section 10): one generated archipelago, seen
## in the close view (oblique, slab tiles) and the chart view (top-down).
##
## Controls: drag to pan the close view, wheel, pinch or two-finger scroll to
## zoom it (as in play), Tab switches views, a click on the chart jumps the
## close view there. Command line, after `--`:
##	--view=close|chart  --map=NAME (configs/maps/, default circuit_1)
##	--at=X,Y (block the close view centres on)  --zoom=Z (start zoom)
##	--night (the night tint with the lighthouses lit)

const PackLoader := preload("res://presentation/pack_loader.gd")
const MapConfig := preload("res://core/map_config.gd")
const ConfigFile_ := preload("res://core/config_file.gd")
const MapGen := preload("res://core/map_gen.gd")
const Course := preload("res://core/course.gd")
const Rules := preload("res://core/rules.gd")
const BakedMap := preload("res://presentation/baked_map.gd")
const ChartView := preload("res://presentation/chart_view.gd")
const SmoothZoom := preload("res://presentation/smooth_zoom.gd")
const SeaFrame := preload("res://presentation/sea_frame.gd")
const Daylight := preload("res://presentation/daylight.gd")
const Lighthouses := preload("res://presentation/lighthouses.gd")

const BLOCK := Vector2(32, 18)  # a block on screen in the close view
const CELL := Vector2(16, 9)  # an art cell: half a block
const STEP := 6  # px per height level
const ZOOMS := Vector2(0.5, 2.0)  # zoom limits, as in play
## water by art cells from the nearest land: shore to open sea
const WATER: Array[Color] = [Color("7cc4bb"), Color("5fb0ae"), Color("4a9aa6"), Color("3d859b"), Color("36728f"), Color("2f6383")]
const TICK := Color(1, 1, 1, 0.22)  # block-corner marks on the water

var _pack := PackLoader.new()
var _board: RefCounted
var _map_name := "circuit_1"
var _baked: Node2D  # the baked preset map, if this seed has one; else slab tiles
var _turns: Array[int] = []
var _depth := PackedByteArray()  # per art cell, capped distance to land
var _wind := 7  # NW, the original game's starting wind
var _at := Vector2.ZERO  # block the close view centres on
var _zoom := SmoothZoom.new()
var _frame := SeaFrame.new()
var _frames: Dictionary = {}  # cache: key -> AtlasTexture
var _world := Node2D.new()
var _chart := ChartView.new()
var _hud := Label.new()
var _last_size := Vector2.ZERO


func _ready() -> void:
	RenderingServer.set_default_clear_color(WATER[-1])
	var errors := _pack.load_pack()
	var cfg := MapConfig.new()
	var view := "close"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--map="):
			_map_name = arg.trim_prefix("--map=")
		elif arg.begins_with("--view="):
			view = arg.trim_prefix("--view=")
		elif arg.begins_with("--at="):
			var xy := arg.trim_prefix("--at=").split(",")
			_at = Vector2(float(xy[0]), float(xy[1]))
		elif arg.begins_with("--zoom="):
			_zoom.goal = float(arg.trim_prefix("--zoom="))
			_zoom.finish()
	var hud_layer := CanvasLayer.new()
	hud_layer.layer = 2
	add_child(hud_layer)
	hud_layer.add_child(_hud)
	_hud.position = Vector2(6, 4)
	_hud.add_theme_color_override("font_outline_color", Color.BLACK)
	_hud.add_theme_constant_override("outline_size", 3)
	var cfg_err := ConfigFile_.apply(cfg, "maps", _map_name)
	if cfg_err != "":
		errors.append(cfg_err)
	_board = MapGen.generate_fair(cfg)
	if not errors.is_empty() or _board == null:
		_hud.text = "Pack rejected:\n" + "\n".join(errors) if not errors.is_empty() else "no fair board in %d seeds" % cfg.max_tries
		return
	if _at == Vector2.ZERO:
		_at = Vector2(_board.start_blocks[0]) + Vector2(3, -6)
	_turns = Course.turns_by_wind(_board)
	_depth = _water_depth()
	add_child(_world)
	_build_close()
	if "--night" in OS.get_cmdline_user_args() and _baked != null:
		var night := CanvasModulate.new()
		night.color = Daylight.NIGHT
		add_child(night)
		var lights := Lighthouses.new()
		_world.add_child(lights)
		lights.setup(_baked.lighthouses)
		lights.set_dark(1.0)
	var chart_layer := CanvasLayer.new()
	chart_layer.layer = 1
	add_child(chart_layer)
	chart_layer.add_child(_chart)
	_chart.board = _board
	_chart.wind = _wind
	_show(view)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_TAB:
		_show("close" if _chart.visible else "chart")
	elif event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT and not _chart.visible:
		_at -= event.relative / BLOCK / _zoom.value
		# keep the clamped spot, so dragging back moves at once
		_at = _clamped_px() / BLOCK - Vector2(0.5, 0.5)
		_place_world()
	elif not _chart.visible and _zoom.feed(event):
		pass
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and _chart.visible:
		_at = _chart.to_block(event.position)
		_show("close")


# screen_fit.gd may grow the view when the window changes, so re-centre
func _process(delta: float) -> void:
	if _board == null:
		return
	var lo := maxf(ZOOMS.x, SeaFrame.min_zoom(_view_size(), SeaFrame.bounds(_frame.board_px)))
	_zoom.step(delta, SmoothZoom.screen_scale(self), lo, ZOOMS.y)
	_place_world()
	if _view_size() != _last_size:
		_last_size = _view_size()
		_chart.queue_redraw()


## The game view in game pixels: at least 960 x 540, more on other window shapes.
func _view_size() -> Vector2:
	return get_viewport_rect().size


func _show(view: String) -> void:
	_chart.visible = view == "chart"
	_world.visible = not _chart.visible
	_place_world()
	var half := _view_size() / BLOCK / 2 / _zoom.value
	_chart.look = Rect2(_at - half, half * 2)
	_chart.queue_redraw()
	var winds := PackedStringArray()
	for k in 8:
		winds.append("%s %d" % [Rules.NAMES[k], _turns[k]])
	_hud.text = "%s view, seed %d, wind from %s\nfewest turns to sail the course, by wind: %s\ndrag to pan, Tab for the %s" % [view, _board.get_meta("seed"), Rules.NAMES[_wind], ", ".join(winds), "close view" if _chart.visible else "chart"]


func _place_world() -> void:
	var z := _zoom.value
	# the view stays inside the border (section 28)
	var centre := _clamped_px()
	_world.scale = Vector2.ONE * z
	_world.position = (_view_size() / 2 - centre * z).floor()


## The close view's centre in world pixels: _at, kept inside the border.
func _clamped_px() -> Vector2:
	return SeaFrame.clamp_centre(_block_px(_at), _view_size() / _zoom.value, SeaFrame.bounds(_frame.board_px))


## Close-view pixel of a block position (block centres at whole numbers).
static func _block_px(p: Vector2) -> Vector2:
	return (p + Vector2(0.5, 0.5)) * BLOCK


# --- close view ---------------------------------------------------------


func _build_close() -> void:
	var baked := BakedMap.new()
	var why := baked.load_map(BakedMap.dir_for(_map_name), _board, BLOCK)
	if why.is_empty():
		_baked = baked
		_world.add_child(baked)
		baked.set_wind(_wind)
		baked.overlay.draw.connect(_draw_grid.bind(baked.overlay))
	else:
		print(why, "; drawing slab tiles")
		var water := Node2D.new()
		water.draw.connect(_draw_water.bind(water))
		_world.add_child(water)
	# far rows first, low steps first, so nearer and higher tiles cover the rest;
	# trees, marks and boats go in after the row they stand on
	var by_row := {}
	for t: Vector2i in _board.trees:
		by_row.get_or_add(t.y, []).append(["tree", t])
	for k in _board.marks.size():
		var m: Vector2i = _board.marks[k]
		by_row.get_or_add(2 * m.y + 1, []).append(["mark", m, "ABC"[k]])
	for k in mini(4, _board.start_blocks.size()):
		var s: Vector2i = _board.start_blocks[k * 2 % _board.start_blocks.size()]
		by_row.get_or_add(2 * s.y + 1, []).append(["boat", s, "mudskipper" if k == 0 else "classic"])
	for j in 2 * _board.height:
		for level in range(1, _board.MAX_LEVEL + 1 if _baked == null else 1):
			for i in 2 * _board.width:
				var c := _case(i, j, level)
				if c == 0:
					continue
				var top: int = _board.shore[j * 2 * _board.width + i] if level == 1 else mini(level, 3)
				_sprite("terrain/slab", "slab", {"top": top, "case": c}, Vector2(i * CELL.x, (j + 1) * CELL.y - (level - 1) * STEP))
		for item: Array in by_row.get(j, []):
			match item[0]:
				"tree":
					if _baked != null:
						continue  # baked into the land
					var t: Vector2i = item[1]
					_sprite("trees/spruce", "default", {}, Vector2(t.x * CELL.x + 8, t.y * CELL.y + 5 - _low(t.x, t.y) * STEP))
				"mark":
					_world.add_child(_buoy(_block_px(Vector2(item[1])), item[2]))
				"boat":
					var at := _block_px(Vector2(item[1]))
					var boat := _sprite("boat/mudskipper", "sail", {"heading": 45.0, "wind": 45.0}, at, item[2])
					if _baked != null:
						boat.material = _baked.occluder(at, item[1].y)
	_frame.board_px = Vector2(_board.width, _board.height) * BLOCK
	_world.add_child(_frame)


## Marching-squares code of art cell (i, j) for corners at or above level.
func _case(i: int, j: int, level: int) -> int:
	var b: RefCounted = _board
	return int(b.corner(i, j + 1) >= level) | int(b.corner(i + 1, j + 1) >= level) << 1 | int(b.corner(i + 1, j) >= level) << 2 | int(b.corner(i, j) >= level) << 3


## Lowest corner height of art cell (i, j).
func _low(i: int, j: int) -> int:
	var b: RefCounted = _board
	return mini(mini(b.corner(i, j), b.corner(i + 1, j)), mini(b.corner(i, j + 1), b.corner(i + 1, j + 1)))


## Per art cell, its distance in cells to the nearest cell with any land,
## capped at the deepest water colour.
func _water_depth() -> PackedByteArray:
	var w: int = 2 * _board.width
	var h: int = 2 * _board.height
	var depth := PackedByteArray()
	depth.resize(w * h)
	depth.fill(WATER.size() - 1)
	var frontier: Array[Vector2i] = []
	for j in h:
		for i in w:
			if _case(i, j, 1) != 0:
				depth[j * w + i] = 0
				frontier.append(Vector2i(i, j))
	var d := 0
	while not frontier.is_empty() and d < WATER.size() - 2:
		d += 1
		var next: Array[Vector2i] = []
		for p in frontier:
			for dy in [-1, 0, 1]:
				for dx in [-1, 0, 1]:
					var q := p + Vector2i(dx, dy)
					if q.x >= 0 and q.y >= 0 and q.x < w and q.y < h and depth[q.y * w + q.x] > d:
						depth[q.y * w + q.x] = d
						next.append(q)
		frontier = next
	return depth


func _draw_water(node: Node2D) -> void:
	var w: int = 2 * _board.width
	for j in 2 * _board.height:
		for i in w:
			node.draw_rect(Rect2(Vector2(i, j) * CELL, CELL), WATER[_depth[j * w + i]])
	_draw_grid(node)


func _draw_grid(node: Node2D) -> void:
	var w: int = 2 * _board.width
	# the game grid: a small cross at every block corner with water all round
	for by in _board.height + 1:
		for bx in _board.width + 1:
			if _board.corner(2 * bx, 2 * by) == 0 and _depth[mini(2 * by, 2 * _board.height - 1) * w + mini(2 * bx, w - 1)] > 0:
				var p := Vector2(bx, by) * BLOCK
				node.draw_rect(Rect2(p - Vector2(1, 0), Vector2(3, 1)), TICK)
				node.draw_rect(Rect2(p - Vector2(0, 1), Vector2(1, 3)), TICK)
	var g: PackedVector2Array = _board.gates[0]
	_dashed(node, _block_px(g[0]), _block_px(g[1]), Color.WHITE, 4.0)


## A placeholder racing mark: a red can buoy with its letter.
func _buoy(at: Vector2, letter: String) -> Node2D:
	var n := Node2D.new()
	n.position = at
	n.draw.connect(func() -> void:
		n.draw_circle(Vector2(0, 1), 5, Color(0, 0, 0, 0.25))
		n.draw_rect(Rect2(-3, -10, 6, 11), Color("c83c32"))
		n.draw_rect(Rect2(-3, -6, 6, 2), Color.WHITE)
		n.draw_string(ThemeDB.fallback_font, Vector2(-3, -13), letter, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color.WHITE)
	)
	return n


func _sprite(id: String, state: String, axes: Dictionary, at: Vector2, variant := "") -> Sprite2D:
	var key := "%s %s %s %s" % [id, state, axes, variant]
	if not _frames.has(key):
		_frames[key] = _pack.frame(id, state, axes, variant)
	var s := Sprite2D.new()
	s.texture = _frames[key]
	s.centered = false
	s.offset = -_pack.pivot(id)
	s.position = at
	_world.add_child(s)
	return s


static func _dashed(node: CanvasItem, a: Vector2, b: Vector2, color: Color, dash: float) -> void:
	var n := int(a.distance_to(b) / dash)
	for k in range(0, n, 2):
		node.draw_line(a.lerp(b, float(k) / n), a.lerp(b, float(k + 1) / n), color)
