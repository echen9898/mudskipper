extends Control
## The players' hands along the bottom of the play screen (context section
## 36, item 8): one pixel-art panel per boat with its colour, leg, wind cards,
## spinnakers, held Sailors' Luck cards and status (camp points at night,
## camped, lobster pot, finished). The panel of the boat to move is raised.
## In hot seat a person's held cards show face down to the others (their count
## only); bots' and the current player's are face up.
##
## Feed it with show_game(game, humans, legs_shown); it redraws itself.

const PANEL_W := 196.0
const PANEL_H := 64.0
const GAP := 10.0
const PX := 2.0  # one art pixel, screen px
const INK := Color("1d1a26")
const PAPER := Color("f3ead2")
const PANEL := Color("27324a")
const PANEL_HI := Color("35466a")
const EDGE := Color("0e1320")
const WIND := Color("7fc4f0")
const SAIL := Color("f0d060")
## held card id -> [short label, card colour]
const CARD_LOOK := {
	"lobsterman": ["TOW", Color("e0605a")],
	"fog": ["FOG", Color("a8b0bc")],
	"oars": ["OAR", Color("c89a5a")],
	"loons": ["+1", Color("6cc08a")],
	"full_moon": ["MOON", Color("e8dc9a")],
	"noreaster": ["NE", Color("7fa8e0")],
}

var _game: RefCounted
var _humans := 0
var _legs := 1
var _colours: Array[Color] = []


## Shows game g: humans = seats 0..humans-1 played by people; legs = legs as
## the player sees them (Board.shown_leg of the last).
func show_game(g: RefCounted, humans: int, legs: int, colours: Array[Color]) -> void:
	_game = g
	_humans = humans
	_legs = maxi(1, legs)
	_colours = colours
	queue_redraw()


func _draw() -> void:
	if _game == null:
		return
	var n: int = _game.players.size()
	var total := n * PANEL_W + (n - 1) * GAP
	var view := get_viewport_rect().size
	var x0 := (view.x - total) * 0.5
	for j in n:
		var raised: bool = j == _game.current and not _game.is_over()
		var at := Vector2(x0 + j * (PANEL_W + GAP), view.y - PANEL_H - (14.0 if raised else 8.0))
		_panel(j, at, raised)


## One boat's panel at its top-left corner.
func _panel(j: int, at: Vector2, raised: bool) -> void:
	var p: RefCounted = _game.players[j]
	var font := ThemeDB.fallback_font
	var r := Rect2(at, Vector2(PANEL_W, PANEL_H))
	# chunky pixel frame: dark edge, body, a lighter top lip
	draw_rect(r.grow(PX), EDGE)
	draw_rect(r, PANEL_HI if raised else PANEL)
	draw_rect(Rect2(at, Vector2(PANEL_W, PX)), Color(1, 1, 1, 0.18))
	var colour: Color = _colours[j % _colours.size()] if not _colours.is_empty() else Color.WHITE
	draw_rect(Rect2(at + Vector2(PX * 3, PX * 3), Vector2(PX * 6, PANEL_H - PX * 6)), colour)
	var who := "P%d %s" % [j + 1, "you" if j < _humans and _humans == 1 else ("person" if j < _humans else "bot")]
	draw_string(font, at + Vector2(22, 15), who, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, PAPER)
	var status := _status(p)
	_right(at + Vector2(PANEL_W - 6, 15), status, 11, SAIL if p.place == 0 else Color("9fe0a0"))
	# wind cards: small blue cards with a curved arrow
	var x := at.x + 22.0
	var y := at.y + 22.0
	for k in p.wind_cards:
		_mini_card(Vector2(x + k * 9.0, y), WIND, true)
	draw_string(font, Vector2(x + maxi(p.wind_cards, 1) * 9.0 + 6, y + 12), "%d wind" % p.wind_cards, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, PAPER)
	# spinnakers: little yellow sails
	var sx := at.x + 120.0
	for k in p.spinnakers:
		_sail(Vector2(sx + k * 12.0, y + 2), p.spinnaker_up and k == 0)
	draw_string(font, Vector2(sx + maxi(p.spinnakers, 1) * 12.0 + 4, y + 12), "spin", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, PAPER)
	# held Sailors' Luck cards
	var hx := at.x + 22.0
	var hy := at.y + 42.0
	var hidden: bool = j < _humans and _humans > 1 and j != _game.current
	for k in p.hand.size():
		var look: Array = CARD_LOOK.get(p.hand[k], ["?", Color.GRAY])
		var cr := Rect2(Vector2(hx + k * 40.0, hy), Vector2(36, 16))
		draw_rect(cr.grow(1), EDGE)
		draw_rect(cr, Color("3b2c48") if hidden else look[1])
		draw_string(font, cr.position + Vector2(18, 12), "?" if hidden else look[0], HORIZONTAL_ALIGNMENT_CENTER, -1, 10, PAPER if hidden else INK)
	var leg := "leg %d/%d" % [mini(_shown_leg(p) + 1, _legs), _legs]
	_right(Vector2(at.x + PANEL_W - 6, hy + 12), leg, 10, Color(PAPER, 0.7))


## Text ending at `end` (its baseline's right end).
func _right(end: Vector2, text: String, size: int, colour: Color) -> void:
	var font := ThemeDB.fallback_font
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	draw_string(font, end - Vector2(w, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, colour)


func _shown_leg(p: RefCounted) -> int:
	return _game.board.shown_leg(p.leg)


## The short status word for boat p.
func _status(p: RefCounted) -> String:
	if p.place > 0:
		return "finished %d" % p.place
	if p.site >= 0:
		if _game.night_on():
			return "camped, %d pt%s" % [p.points, "" if p.points == 1 else "s"]
		return "camped"
	if p.skip > 0:
		return "lobster pot"
	if p.ripped:
		return "ripped sail"
	if _game.night_on() and _game.is_night() and p.rest > 0:
		return "resting"
	if p.spinnaker_up:
		return "spinnaker up"
	return ""


## A small playing card, face up, at its top-left corner.
func _mini_card(at: Vector2, colour: Color, arrow: bool) -> void:
	var r := Rect2(at, Vector2(8, 13))
	draw_rect(r.grow(1), EDGE)
	draw_rect(r, colour)
	if arrow:
		draw_arc(at + Vector2(4, 7), 2.5, -PI * 0.9, PI * 0.4, 6, INK, 1.0)


## A little spinnaker sail; `flying` draws it brighter with a ring.
func _sail(at: Vector2, flying: bool) -> void:
	var pts := PackedVector2Array([at + Vector2(0, 12), at + Vector2(5, 0), at + Vector2(10, 12)])
	draw_colored_polygon(pts, SAIL if flying else Color(SAIL, 0.75))
	draw_polyline(pts + PackedVector2Array([pts[0]]), EDGE, 1.0)
