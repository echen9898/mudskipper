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
	# wind cards: little puffs of wind, one per card, fanned like the sails
	# (front on the left, drawn last); the row squeezes past 6 so a bigger
	# hand stays clear of the sails
	var x := at.x + 22.0
	var y := at.y + 22.0
	var n: int = p.wind_cards
	var step := minf(8.0, 40.0 / maxf(n - 1, 1))
	for k in range(n - 1, -1, -1):
		_puff(Vector2(x + k * step, y + 1), false)
	if n == 0:
		_puff(Vector2(x, y + 1), true)
	draw_string(font, Vector2(x + maxf(n - 1, 0) * step + 23, y + 12), "%d wind" % n, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, PAPER)
	# spinnakers: striped balloon sails, stacked one per spinnaker held (the
	# back ones peek out to the right); a flying one stands in front, outlined
	var sx := at.x + 116.0
	var stack: int = p.spinnakers + (1 if p.spinnaker_up else 0)
	for k in range(stack - 1, -1, -1):
		_sail(Vector2(sx + k * 8.0, y - 2), p.spinnaker_up and k == 0)
	if stack == 0:
		_sail_outline(Vector2(sx, y - 2))
	draw_string(font, Vector2(sx + maxi(stack - 1, 0) * 8.0 + 17, y + 12), "%d spin" % p.spinnakers, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, PAPER)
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


## A little puff of wind at its top-left corner (about 20 x 12 px): a
## pale blue cloud of three bumps with a white highlight, two white gust
## lines trailing from its left. `empty` draws a faint outline only (no cards).
func _puff(at: Vector2, empty: bool) -> void:
	var bumps: Array[Vector3] = [Vector3(9, 7, 3.2), Vector3(13, 4.5, 4.2), Vector3(17, 7, 3.2)]  # x, y, radius
	if empty:
		for b in bumps:
			draw_arc(at + Vector2(b.x, b.y), b.z, 0, TAU, 12, Color(PAPER, 0.3), 1.0)
		return
	for b in bumps:  # dark rim first, so the fills overlap into one outlined shape
		draw_circle(at + Vector2(b.x, b.y), b.z + 1.0, EDGE)
	draw_rect(Rect2(at + Vector2(8, 7), Vector2(10, 4.2)), EDGE)
	for b in bumps:
		draw_circle(at + Vector2(b.x, b.y), b.z, WIND)
	draw_rect(Rect2(at + Vector2(9, 7), Vector2(8, 3.2)), WIND)
	draw_circle(at + Vector2(12, 3.5), 1.6, Color(1, 1, 1, 0.8))
	for g in [Vector3(0, 5, 6), Vector3(2, 9, 5)]:  # gusts: x, y, length
		draw_line(at + Vector2(g.x, g.y), at + Vector2(g.x + g.z, g.y), Color.WHITE, 1.5)
	draw_arc(at + Vector2(0, 3.5), 1.5, PI * 0.5, PI * 1.5, 6, Color.WHITE, 1.2)


## A little spinnaker at its top-left corner (about 12 x 17 px): a mast and
## a bellied half-balloon sail in yellow, red and white bands, unlike the
## camp's A-frame tent. `flying` adds a white outline (the one flown now).
func _sail(at: Vector2, flying: bool) -> void:
	var bands: Array[Color] = [SAIL, Color("d8503c"), PAPER, SAIL]
	var mast := at + Vector2(1, 0)
	var h := 17.0
	var outline := PackedVector2Array()
	for b in bands.size():
		var band := PackedVector2Array()
		var y0 := h * b / bands.size()
		var y1 := h * (b + 1) / bands.size()
		for n in 5:  # the bellied leech, top to bottom of this band
			var yy: float = lerpf(y0, y1, n / 4.0)
			band.append(mast + Vector2(_belly(yy, h), yy))
		band.append(mast + Vector2(0, y1))
		if _belly(y0, h) > 0.01:  # the top band starts at the head: no repeat
			band.append(mast + Vector2(0, y0))
		draw_colored_polygon(band, bands[b])
	for n in 13:
		var yy := h * n / 12.0
		outline.append(mast + Vector2(_belly(yy, h), yy))
	outline.append(mast + Vector2(0, h))  # the foot
	draw_polyline(outline, Color.WHITE if flying else EDGE, 1.5 if flying else 1.0)
	draw_line(at + Vector2(0, -1), at + Vector2(0, h + 1), EDGE, 1.5)


## The empty slot: a faint sail outline when no spinnaker is held.
func _sail_outline(at: Vector2) -> void:
	var outline := PackedVector2Array()
	for n in 13:
		var yy := 17.0 * n / 12.0
		outline.append(at + Vector2(1 + _belly(yy, 17.0), yy))
	draw_polyline(outline, Color(PAPER, 0.3), 1.0)
	draw_line(at + Vector2(0, -1), at + Vector2(0, 18), Color(PAPER, 0.3), 1.0)


## How far the sail bellies out from the mast at height yy of h: a half
## ellipse 10 px deep, fullest a little below the middle like a filled kite.
static func _belly(yy: float, h: float) -> float:
	var t := clampf((yy - h * 0.55) / (h * 0.55), -1.0, 1.0)
	return 10.0 * sqrt(1.0 - t * t)
