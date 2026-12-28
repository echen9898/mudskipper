extends Control
## A chunky pixel-art 3D button (context section 36, item 15): a dark base,
## a face standing DEPTH px above it with a light top lip; it bounces when the
## mouse comes over it and presses down onto its base on click. Emits
## `pressed`.

signal pressed

const DEPTH := 6.0
const EDGE := Color("1d1a26")

@export var text := "Button"
@export var face := Color("e8634f")
var _down := false
var _hover := false
var _bounce: Tween


func _ready() -> void:
	mouse_entered.connect(_on_enter)
	mouse_exited.connect(func() -> void: _hover = false; _down = false; queue_redraw())
	pivot_offset = size * 0.5
	resized.connect(func() -> void: pivot_offset = size * 0.5)


func _on_enter() -> void:
	_hover = true
	if _bounce:
		_bounce.kill()
	_bounce = create_tween()
	_bounce.tween_property(self, "scale", Vector2(1.08, 0.94), 0.08)
	_bounce.tween_property(self, "scale", Vector2(0.97, 1.05), 0.09)
	_bounce.tween_property(self, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_down = true
		elif _down:
			_down = false
			pressed.emit()
		queue_redraw()


func _draw() -> void:
	var lift := 1.0 if _down else DEPTH
	var body := Rect2(Vector2(0, DEPTH - lift), Vector2(size.x, size.y - DEPTH))
	var col := face.lightened(0.12) if _hover else face
	draw_rect(Rect2(Vector2(-2, DEPTH - 2), Vector2(size.x + 4, size.y - DEPTH + 4)), EDGE)  # base outline
	draw_rect(Rect2(Vector2(0, DEPTH), Vector2(size.x, size.y - DEPTH)), face.darkened(0.45))  # base
	draw_rect(body.grow(2), EDGE)
	draw_rect(body, col)
	draw_rect(Rect2(body.position + Vector2(2, 2), Vector2(body.size.x - 4, 3)), col.lightened(0.35))  # lip
	draw_rect(Rect2(body.position + Vector2(2, body.size.y - 4), Vector2(body.size.x - 4, 2)), col.darkened(0.2))
	var font := ThemeDB.fallback_font
	var fs := 18
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var base_y := body.position.y + body.size.y * 0.5 + fs * 0.35
	draw_string_outline(font, Vector2((size.x - w) * 0.5, base_y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, EDGE)
	draw_string(font, Vector2((size.x - w) * 0.5, base_y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("fff6dc"))
