extends Control
## The play screen's top-left counters (context section 39, group B): the
## round number and, under the night rule, the rounds until dark (a sun) or
## until dawn (a moon), as chunky pixel-art panels in the pixel font.
##
## Feed it with show_clock(round_no, phase, left); it redraws itself.

const PixelFont := preload("res://presentation/ui/pixel_font.gd")

const PX := 2.0  # one art pixel of the panel frame, screen px
const LABEL_PX := 2.0  # screen px per font cell, small labels
const NUMBER_PX := 4.0  # screen px per font cell, the big numbers
const PAD := 8.0
const GAP := 10.0
const PANEL := Color("27324a")
const EDGE := Color("0e1320")
const PAPER := Color("f3ead2")
## phase -> [label, number colour, icon]
const LOOKS := {
	"day": ["DARK IN", Color("f0d060"), "sun"],
	"dusk": ["DARK IN", Color("f0904a"), "sun"],
	"night": ["DAWN IN", Color("a8c8f0"), "moon"],
}
const ICONS := {
	"sun": ["..#..", "#...#", "..#..", ".###.", "#####", ".###.", "..#..", "#...#", "..#.."],
	"moon": ["..###", ".##..", "##...", "##...", "##...", "##...", "##...", ".##..", "..###"],
}

var _round := 1
var _phase := ""  # "", "day", "dusk" or "night"
var _left := 0


## Shows round round_no; phase is "" (no night rule), "day", "dusk" (the
## last day rounds, camping open) or "night", and left the rounds until dark
## or dawn.
func show_clock(round_no: int, phase: String, left: int) -> void:
	if round_no == _round and phase == _phase and left == _left:
		return
	_round = round_no
	_phase = phase
	_left = left
	queue_redraw()


func _draw() -> void:
	var at := Vector2(10, 10)
	at.x += _counter(at, "ROUND", str(_round), PAPER, "") + GAP
	if LOOKS.has(_phase):
		var look: Array = LOOKS[_phase]
		_counter(at, look[0], str(_left), look[1], look[2])


## One counter panel at its top-left corner: a small label over a big
## number, with an icon left of the number. Returns the panel's width.
func _counter(at: Vector2, label: String, number: String, colour: Color, icon: String) -> float:
	var ipx := floorf(PixelFont.H * NUMBER_PX / 9.0)  # the 9-row icon about as tall as a digit, whole px
	var icon_w: float = 0.0 if icon == "" else ICONS[icon][0].length() * ipx + PAD
	var inner := Vector2(maxf(PixelFont.width(label, LABEL_PX), icon_w + PixelFont.width(number, NUMBER_PX)), PixelFont.H * (LABEL_PX + NUMBER_PX) + PAD * 0.75)
	var r := Rect2(at, inner + Vector2(PAD, PAD) * 2)
	# the cards HUD's chunky frame: dark edge, body, a lighter top lip
	draw_rect(r.grow(PX), EDGE)
	draw_rect(r, PANEL)
	draw_rect(Rect2(at, Vector2(r.size.x, PX)), Color(1, 1, 1, 0.18))
	var top := at + Vector2(PAD, PAD)
	PixelFont.draw_text(self, top, label, LABEL_PX, Color(PAPER, 0.8))
	var row := top + Vector2(0, PixelFont.H * LABEL_PX + PAD * 0.75)
	if icon != "":
		PixelFont.draw_cells(self, row, ICONS[icon], ipx, colour)
		row.x += icon_w
	PixelFont.draw_text(self, row, number, NUMBER_PX, colour)
	return r.size.x
