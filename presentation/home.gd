extends Node2D
## The home page (context section 36, item 15): "MUDSKIPPER" in balloon
## letters over the islands and the moving sea (standard_1's baked map, a
## camera drifting slowly over it), and three buttons: Setup game, Start game,
## Quit (plus Continue, the newest save, and Load, any of the five save
## slots, when a saved game exists: item 17, section 39 B4). Start game plays
## the last setup (presentation/launch.gd). The buttons show at once; the
## backdrop's board is built in the background the first time (Launch caches
## it, with the last setup's, so Start game needn't build it either) and
## fades in when ready.

const PackLoader := preload("res://presentation/pack_loader.gd")
const BoardView := preload("res://presentation/board_view.gd")
const Setup := preload("res://core/setup.gd")
const BalloonTitle := preload("res://presentation/ui/balloon_title.gd")
const PixelButton := preload("res://presentation/ui/pixel_button.gd")
const Launch := preload("res://presentation/launch.gd")
const Clouds := preload("res://presentation/clouds.gd")
const SaveSlots := preload("res://presentation/ui/save_slots.gd")

var _pack := PackLoader.new()
var _view: Node2D  # the backdrop, made once its board is ready
var _cam := Camera2D.new()
var _centre := Vector2.ZERO
var _span := Vector2.ZERO
var _t := 0.0
var _setup: RefCounted = Setup.named("standard")  # the backdrop's map; null once shown


func _ready() -> void:
	RenderingServer.set_default_clear_color(Color("2f6383"))  # the sea, until the backdrop fades in
	if _setup.error == "":
		Launch.prefetch([_setup, Setup.named(str(Launch.load_setup().setup))])
	else:
		_setup = null
	_cam.zoom = Vector2.ONE * 1.25
	add_child(_cam)
	var ui := CanvasLayer.new()
	add_child(ui)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(root)
	var title := BalloonTitle.new()
	title.set_anchors_preset(Control.PRESET_TOP_WIDE)
	title.offset_top = 40
	title.offset_bottom = 170
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(title)
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_CENTER)
	col.add_theme_constant_override("separation", 18)
	col.offset_left = -110
	col.offset_right = 110
	col.offset_top = -10
	col.offset_bottom = 230
	root.add_child(col)
	var slots := SaveSlots.new()
	var buttons: Array = []
	if Launch.has_save():
		buttons.append(["Continue", Color("8fcf5a"), func() -> void: Launch.continue_saved(get_tree())])
		buttons.append(["Load", Color("b98fd6"), func() -> void: col.hide(); title.hide(); slots.open(false)])
	buttons.append(["Setup game", Color("4fb8c9"), func() -> void: get_tree().change_scene_to_file("res://presentation/setup_screen.tscn")])
	buttons.append(["Start game", Color("f2b33d"), func() -> void: Launch.start(get_tree())])
	buttons.append(["Quit", Color("e8634f"), func() -> void: Launch.quit(get_tree())])
	for b: Array in buttons:
		var btn := PixelButton.new()
		btn.text = b[0]
		btn.face = b[1]
		btn.custom_minimum_size = Vector2(220, 52)
		btn.pressed.connect(b[2])
		col.add_child(btn)
	root.add_child(slots)
	slots.hide()
	slots.picked.connect(func(slot: int) -> void: Launch.load_slot(get_tree(), slot))
	slots.closed.connect(func() -> void: col.show(); title.show())


## Shows board (setup's) behind the menu, fading in.
func _show_backdrop(setup: RefCounted, board: RefCounted) -> void:
	if not _pack.load_pack().is_empty():
		return
	_view = BoardView.new()
	add_child(_view)
	move_child(_view, 0)  # under the camera and the menu
	if _view.load_board(board, _pack, setup.names.map) != "":
		return
	_span = Vector2(board.width, board.height) * BoardView.BLOCK
	_centre = _span * 0.5
	var sky := Clouds.new()
	_view.add_child(sky)
	sky.setup(_span, 3)
	sky.set_wind(6)  # from the west
	_view.get("_baked").overlay.visible = false  # no tents, anchors or start line behind the menu
	_view.modulate.a = 0.0
	create_tween().tween_property(_view, "modulate:a", 1.0, 0.6)


func _process(delta: float) -> void:
	Launch.reap(false)  # join a game's stopped bot build, if any
	if _setup != null:
		var board := Launch.cached_board(_setup)
		if board != null:
			_show_backdrop(_setup, board)
			_setup = null
	_t += delta
	# a slow figure-of-eight drift over the middle of the map
	_cam.position = _centre + Vector2(sin(_t * 0.05), sin(_t * 0.1) * 0.5) * _span * 0.25
