extends Node2D
## The Setup game screen (context section 36, item 16): number of players,
## how many are people, the setup (map + rules, a file in configs/setups/),
## and the seed (random by default). Saved for Start game (presentation/
## launch.gd); Start game here starts at once.

const PixelButton := preload("res://presentation/ui/pixel_button.gd")
const Launch := preload("res://presentation/launch.gd")
const Setup := preload("res://core/setup.gd")
const INK := Color("fff6dc")

var _s := Launch.load_setup()
var _setups: Array[String] = []
var _labels := {}


func _ready() -> void:
	RenderingServer.set_default_clear_color(Color("1f4f6a"))
	for f in DirAccess.get_files_at("res://configs/setups"):
		if f.ends_with(".json"):
			_setups.append(f.get_basename())
	var ui := CanvasLayer.new()
	add_child(ui)
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_CENTER)
	col.offset_left = -230
	col.offset_right = 230
	col.offset_top = -200
	col.offset_bottom = 220
	col.add_theme_constant_override("separation", 14)
	ui.add_child(col)
	var title := Label.new()
	title.text = "SETUP GAME"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 30)
	title.add_theme_color_override("font_color", Color("f2b33d"))
	title.add_theme_color_override("font_outline_color", Color("1d1a26"))
	title.add_theme_constant_override("outline_size", 8)
	col.add_child(title)
	_row(col, "players", func(d: int) -> void: _s.players = clampi(int(_s.players) + d, 1, 4); _s.humans = mini(int(_s.humans), int(_s.players)))
	_row(col, "people", func(d: int) -> void: _s.humans = clampi(int(_s.humans) + d, 0, int(_s.players)))
	_row(col, "setup", func(d: int) -> void: _s.setup = _setups[posmod(_setups.find(str(_s.setup)) + d, _setups.size())])
	_row(col, "seed", func(d: int) -> void: _s.game = maxi(-1, int(_s.game) + d))
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 20)
	bar.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_child(bar)
	for b: Array in [["Back", Color("8a7fa8"), _back], ["Start game", Color("f2b33d"), _start]]:
		var btn := PixelButton.new()
		btn.text = b[0]
		btn.face = b[1]
		btn.custom_minimum_size = Vector2(190, 52)
		btn.pressed.connect(b[2])
		bar.add_child(btn)
	_refresh()


## A row: name, value, and - / + buttons calling change(-1 / +1).
func _row(col: VBoxContainer, key: String, change: Callable) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	col.add_child(row)
	var name_l := Label.new()
	name_l.text = key
	name_l.custom_minimum_size = Vector2(110, 0)
	var value := Label.new()
	value.custom_minimum_size = Vector2(190, 0)
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for l: Label in [name_l, value]:
		l.add_theme_font_size_override("font_size", 20)
		l.add_theme_color_override("font_color", INK)
		l.add_theme_color_override("font_outline_color", Color("1d1a26"))
		l.add_theme_constant_override("outline_size", 6)
	row.add_child(name_l)
	for d: int in [-1, 1]:
		var btn := PixelButton.new()
		btn.text = "-" if d < 0 else "+"
		btn.face = Color("4fb8c9")
		btn.custom_minimum_size = Vector2(52, 44)
		btn.pressed.connect(func() -> void: change.call(d); _refresh())
		row.add_child(btn)
		if d < 0:
			row.add_child(value)
	_labels[key] = value


func _refresh() -> void:
	_labels.players.text = "%d" % int(_s.players)
	_labels.people.text = "%d (bots: %d)" % [int(_s.humans), int(_s.players) - int(_s.humans)]
	_labels.setup.text = str(_s.setup)
	_labels.seed.text = "random" if int(_s.game) < 0 else "%d" % int(_s.game)
	Launch.prefetch([Setup.named(str(_s.setup))])  # so Start game needn't build the map (section 39, B3)


func _back() -> void:
	Launch.save_setup(_s)
	get_tree().change_scene_to_file("res://presentation/home.tscn")


func _start() -> void:
	Launch.save_setup(_s)
	Launch.start(get_tree())
