extends Control
## "MUDSKIPPER" (or any word from its letters) in round, balloon-like pixel
## letters (context section 36, item 15): each letter is a 5x7 grid whose lit
## cells are drawn as overlapping fat dots (a dark outline pass, a coloured
## body, a light shine on the upper cells), so strokes swell and round off.
## Letters bob gently, out of step, like balloons on strings.

const GLYPHS := {
	"M": ["#...#", "##.##", "#.#.#", "#.#.#", "#...#", "#...#", "#...#"],
	"U": ["#...#", "#...#", "#...#", "#...#", "#...#", "#...#", ".###."],
	"D": ["####.", "#...#", "#...#", "#...#", "#...#", "#...#", "####."],
	"S": [".####", "#....", "#....", ".###.", "....#", "....#", "####."],
	"K": ["#...#", "#..#.", "#.#..", "##...", "#.#..", "#..#.", "#...#"],
	"I": ["#####", "..#..", "..#..", "..#..", "..#..", "..#..", "#####"],
	"P": ["####.", "#...#", "#...#", "####.", "#....", "#....", "#...."],
	"E": ["#####", "#....", "#....", "####.", "#....", "#....", "#####"],
	"R": ["####.", "#...#", "#...#", "####.", "#.#..", "#..#.", "#...#"],
}
## body colours, letter by letter (cycled): sunny balloon colours
const COLOURS: Array[Color] = [Color("f2b33d"), Color("e8634f"), Color("4fb8c9"), Color("8fcf5a"), Color("f28fb0"), Color("f2d45a")]
const OUTLINE := Color("2a1b2e")

@export var word := "MUDSKIPPER"
@export var cell := 11.0  # px per grid cell
var _t := 0.0


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	var gap := cell * 2.0
	var letter_w := 5 * cell
	var total := word.length() * letter_w + (word.length() - 1) * gap
	var x0 := (size.x - total) * 0.5
	var y0 := (size.y - 7 * cell) * 0.5
	for k in word.length():
		var g: Array = GLYPHS.get(word[k], [])
		var bob := sin(_t * 2.0 + k * 0.7) * cell * 0.35
		var o := Vector2(x0 + k * (letter_w + gap), y0 + bob)
		var body: Color = COLOURS[k % COLOURS.size()]
		for pass_no in 4:
			for row in g.size():
				for col in 5:
					if g[row][col] != "#":
						continue
					var c := o + Vector2(col + 0.5, row + 0.5) * cell
					match pass_no:
						0: draw_circle(c + Vector2(0, cell * 0.35), cell * 1.1, Color(0, 0, 0, 0.25))  # shadow below
						1: draw_circle(c, cell * 1.08, OUTLINE)
						2: draw_circle(c, cell * 0.86, body)
						3:
							if row < 3:
								draw_circle(c + Vector2(-0.2, -0.25) * cell, cell * 0.3, body.lightened(0.55))
