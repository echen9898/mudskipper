extends RefCounted
## Movement rules of the original game (context/context.md section 3), as
## pure functions of a board and the wind.
##
## Directions are indices 0..7 clockwise from north: N, NE, E, SE, S, SW, W,
## NW. The wind is the direction it blows FROM, as sailors say it.

const DIRS: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, -1), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1), Vector2i(-1, 1), Vector2i(-1, 0), Vector2i(-1, -1)]
const NAMES: Array[String] = ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]
## blocks moved, by how far the heading is from the wind in 45-degree steps:
## 0 straight upwind (cannot sail), 1 beat, 2 beam reach, 3 broad reach, 4 run
const BLOCKS: Array[int] = [0, 1, 2, 3, 3]


## How far the heading is from the wind in 45-degree steps: 0 straight
## upwind, 1 beat, 2 beam reach, 3 broad reach, 4 run. Indexes BLOCKS.
static func off_wind(heading: int, wind: int) -> int:
	var off := absi(heading - wind) % 8
	return mini(off, 8 - off)


## Blocks a boat moves on this heading in this wind; 0 means it cannot sail it.
static func blocks_for(heading: int, wind: int) -> int:
	return BLOCKS[off_wind(heading, wind)]


## The blocks a move passes through, ending at its destination; empty if the
## move is illegal. A blocked move stops short (walk()).
static func path(board: RefCounted, from: Vector2i, heading: int, wind: int) -> Array[Vector2i]:
	return walk(board, from, heading, blocks_for(heading, wind))


## The blocks up to n steps along a heading pass through, ending at the last.
## A partial move (context section 21): the walk stops before the first
## closed block (off the board, land, a mark, or in `occupied`, other boats)
## or diagonal corner squeeze, so it is empty only if not even one step is
## open.
static func walk(board: RefCounted, from: Vector2i, heading: int, n: int, occupied: Array[Vector2i] = []) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if heading < 0 or heading > 7:
		return out
	var d := DIRS[heading]
	var p := from
	for k in n:
		var q := p + d
		if not board.is_open(q) or occupied.has(q):
			break
		# ponytail: the original rules don't say whether a corner squeeze is
		# allowed; forbidden here because it looks like sailing through land
		if d.x != 0 and d.y != 0 and not board.is_open(p + Vector2i(d.x, 0)) and not board.is_open(p + Vector2i(0, d.y)):
			break
		out.append(q)
		p = q
	return out


## True if the move p -> q crosses the gate [a, b] the right way: with a, the
## gate's start, on the boat's left (port) side as it crosses. A mark's gate
## is a ray starting next to the mark, so crossing it this way rounds the mark
## to port. Gate ends sit off whole and half block positions, so a move never
## crosses exactly at an end.
static func crosses(gate: PackedVector2Array, p: Vector2, q: Vector2) -> bool:
	# y points down the screen, so a negative cross product means a is on the left
	if (gate[1] - gate[0]).cross(q - p) >= 0:
		return false
	return Geometry2D.segment_intersects_segment(p, q, gate[0], gate[1]) != null
