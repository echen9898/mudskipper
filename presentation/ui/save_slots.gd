extends Control
## The five save slots as a list of cards (context section 39, B4): each
## shows its screenshot, write time and round, or "empty". Used by the pause
## menu (save: any slot) and the home page (load: filled slots only), over a
## dim; a Back button closes it. Emits `picked(slot)` or `closed`.

signal picked(slot: int)
signal closed

const Launch := preload("res://presentation/launch.gd")
const PixelButton := preload("res://presentation/ui/pixel_button.gd")
const PixelFont := preload("res://presentation/ui/pixel_font.gd")
const CARD := Vector2(440, 78)
const SHOT := Vector2(112, 70)  # the screenshot's box on a card (16:10)
const GAP := 8.0
const PANEL := Color("27324a")
const PANEL_HI := Color("35466a")
const EDGE := Color("0e1320")
const PAPER := Color("f3ead2")

var saving := false  # true: any slot can be picked (and overwritten)
var _cards: Array[Control] = []
var _info: Array[Dictionary] = []  # per slot: {} if empty, else time, round, shot
var _title := Label.new()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0.05, 0.07, 0.12, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var col := VBoxContainer.new()
	col.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	col.grow_horizontal = Control.GROW_DIRECTION_BOTH
	col.grow_vertical = Control.GROW_DIRECTION_BOTH
	col.add_theme_constant_override("separation", int(GAP))
	add_child(col)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override("font_size", 26)
	_title.add_theme_color_override("font_outline_color", Color("1d1a26"))
	_title.add_theme_constant_override("outline_size", 6)
	col.add_child(_title)
	for i in Launch.SLOTS:
		var card := Control.new()
		card.custom_minimum_size = CARD
		card.mouse_filter = Control.MOUSE_FILTER_STOP
		card.draw.connect(_draw_card.bind(card, i))
		card.mouse_entered.connect(card.queue_redraw)
		card.mouse_exited.connect(card.queue_redraw)
		card.gui_input.connect(_card_input.bind(i))
		col.add_child(card)
		_cards.append(card)
	var back := PixelButton.new()
	back.text = "Back"
	back.face = Color("8a7fa8")
	back.custom_minimum_size = Vector2(220, 52)
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.pressed.connect(func() -> void: hide(); closed.emit())
	col.add_child(back)


## Opens the list, reading the slots afresh; saving: any slot can be
## picked, else only filled ones.
func open(for_saving: bool) -> void:
	saving = for_saving
	_title.text = "SAVE TO A SLOT" if saving else "LOAD A GAME"
	_info.clear()
	for i in Launch.SLOTS:
		var d := Launch.read_slot(i)
		_info.append({} if d.is_empty() else {"time": float(d.get("time", 0.0)), "round": int(d.state.get("round_no", 0)), "shot": Launch.slot_shot(i)})
	for c in _cards:
		c.queue_redraw()
	show()


func _card_input(event: InputEvent, i: int) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		if saving or not _info[i].is_empty():
			picked.emit(i)


func _draw_card(card: Control, i: int) -> void:
	var info: Dictionary = _info[i] if i < _info.size() else {}
	var live := saving or not info.is_empty()
	var hover := live and Rect2(Vector2.ZERO, card.size).has_point(card.get_local_mouse_position())
	var r := Rect2(Vector2.ZERO, card.size)
	card.draw_rect(r.grow(2), EDGE)
	card.draw_rect(r, PANEL_HI if hover else PANEL)
	card.draw_rect(Rect2(Vector2.ZERO, Vector2(r.size.x, 2)), Color(1, 1, 1, 0.18))
	var box := Rect2(Vector2(4, 4), SHOT)
	card.draw_rect(box.grow(1), EDGE)
	card.draw_rect(box, Color("1f4f6a"))
	var tex: Texture2D = info.get("shot")
	if tex != null:
		card.draw_texture_rect(tex, box, false)
	var x := box.end.x + 12
	var ink := PAPER if live else Color(PAPER, 0.45)
	PixelFont.draw_text(card, Vector2(x, 10), "SLOT %d" % (i + 1), 2.0, ink)
	var font := ThemeDB.fallback_font
	if info.is_empty():
		card.draw_string(font, Vector2(x, 48), "empty", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, ink)
	else:
		card.draw_string(font, Vector2(x, 46), Launch.time_text(info.time), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, ink)
		card.draw_string(font, Vector2(x, 66), "round %d" % info.round, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(ink, 0.75))
