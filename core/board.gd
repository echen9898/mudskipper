extends RefCounted
## The board: everything the rules and the views read. No nodes, no drawing.
##
## Two grids. Blocks are the game grid: a block is land or water, and only
## open water blocks can be entered. Art cells are half a block each way; their
## corners hold land heights (0 = water), the input to the marching-squares
## coastline tiles. Corner (i, j) has i in 0..2*width and j in 0..2*height;
## block (bx, by) has its centre at corner (2bx+1, 2by+1).
##
## Positions are in blocks: x east, y south (down the screen), block centres
## at whole numbers.

const Rules := preload("res://core/rules.gd")

const MAX_LEVEL := 4

var width: int
var height: int
var land: PackedByteArray  # per block, 1 = land
## per block, 1 = water closed to sailing: shore padding (map config `pad`,
## context section 27); a cove's notch and mouth are reopened
var closed: PackedByteArray
var coves: Array[Vector2i] = []  # cove notches (section 30): campsite spots on padded maps
var corners: PackedByteArray  # per art-cell corner, land level 0..MAX_LEVEL
var shore: PackedByteArray  # per art cell, top of its lowest step: 0 granite, 1 beach
var trees: Array[Vector2i] = []  # art cells with a spruce
var marks: Array[Vector2i] = []  # A, B, C in course order; a mark's block cannot be entered
## in course order: start line, the marks' rays, finish line. Each is [a, b];
## see rules.gd crosses() for which way counts
var gates: Array[PackedVector2Array] = []
var start_blocks: Array[Vector2i] = []
## start beach slots (context section 33): closed padding a boat may start on
## and leave but never enter; finished boats are drawn on them
var beach: Array[Vector2i] = []
var beach_land: Vector2i  # the step from a slot to the sand
## voyage course (core/voyage.gd): the areas to reach in order, each an
## Array[Vector2i] of blocks; reaching a block of the last one finishes
var legs: Array[Array] = []
## per leg, a mark's gate (context section 29): a ray [a, b] from beside the
## mark out to the edge, crossed with the mark to port (rules.gd crosses());
## crossing it once completes the leg, and crossing back never undoes it.
## Empty for an area leg. Missing entries count as empty.
var leg_gates: Array[PackedVector2Array] = []
var campsites: Array[Campsite] = []
var anchors: Array[Vector2i] = []  # passing or landing on one draws Sailors' Luck


## A marked campsite: a water block next to land where one boat can camp.
class Campsite:
	var pos: Vector2i
	var land_dir: int  # the way to the land, a Rules.DIRS index; wind FROM here = weather shore


func _init(w: int, h: int) -> void:
	width = w
	height = h
	land.resize(w * h)
	closed.resize(w * h)
	corners.resize((2 * w + 1) * (2 * h + 1))
	shore.resize(4 * w * h)


func in_bounds(b: Vector2i) -> bool:
	return b.x >= 0 and b.y >= 0 and b.x < width and b.y < height


func is_land(b: Vector2i) -> bool:
	return land[b.y * width + b.x] == 1


## True if a boat may enter the block: on the board, water, not closed, and
## not a mark.
func is_open(b: Vector2i) -> bool:
	return in_bounds(b) and not is_land(b) and closed[b.y * width + b.x] == 0 and not marks.has(b)


## True if a move may start from b: an open block, or a beach slot.
func can_leave(b: Vector2i) -> bool:
	return is_open(b) or beach.has(b)


## True if the step p -> q completes leg `leg`: it crosses the leg's gate the
## right way, or, for an area leg, q is in the area.
func reaches(leg: int, p: Vector2i, q: Vector2i) -> bool:
	if leg < leg_gates.size() and not leg_gates[leg].is_empty():
		return Rules.crosses(leg_gates[leg], Vector2(p), Vector2(q))
	return legs[leg].has(q)


## The leg a boat is on after sailing path from block `from` while on leg
## `leg`; legs.size() if it finishes. Every leg rule goes through here.
func leg_after(leg: int, from: Vector2i, path: Array[Vector2i]) -> int:
	var p := from
	for q in path:
		while leg < legs.size() and reaches(leg, p, q):
			leg += 1
		p = q
	return leg


## The start and finish squares, [start, finish]: the single blocks of the
## first and last legs when they are squares (VoyageConfig.start_square,
## finish_square), else (-1, -1). They may be the same block.
func line_squares() -> Array[Vector2i]:
	var none := Vector2i(-1, -1)
	if legs.is_empty():
		return [none, none]
	var first: Vector2i = legs[0][0] if legs[0].size() == 1 and gate_mark(0).x < 0 else none
	var last: Vector2i = legs[-1][0] if legs[-1].size() == 1 and gate_mark(legs.size() - 1).x < 0 else none
	return [first, last]


## The open blocks next to q: where a boat can sail into it from in one step.
func approaches(q: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for dy in [-1, 0, 1]:
		for dx in [-1, 0, 1]:
			var b := q + Vector2i(dx, dy)
			if b != q and is_open(b):
				out.append(b)
	return out


## True if leg `leg` is the first of a mark's two gate legs (context section
## 32): views draw the mark once, at its second leg.
func first_gate(leg: int) -> bool:
	return gate_mark(leg).x >= 0 and gate_mark(leg) == gate_mark(leg + 1)


## The leg number players see for engine leg `leg`: a mark's two gate legs
## count as one. shown_leg(legs.size()) is the shown total.
func shown_leg(leg: int) -> int:
	var n := 0
	for l in mini(leg, legs.size()):
		n += 0 if first_gate(l) else 1
	return n


## The mark block a gate leg rounds (its ray starts a quarter block off the
## mark's centre, so rounding gives the mark), or (-1, -1) for an area leg.
func gate_mark(leg: int) -> Vector2i:
	if leg < leg_gates.size() and not leg_gates[leg].is_empty():
		return Vector2i(leg_gates[leg][0].round())
	return Vector2i(-1, -1)


func corner(i: int, j: int) -> int:
	return corners[j * (2 * width + 1) + i]


## Sets land per block and corner heights to match. A block's centre corner
## takes its level. A corner on a block's edge or at a block corner is land
## only if every block touching it is land, so coastlines follow the blocks
## (straight or 45-degree cuts) and anything that looks like water is water.
##
## Args:
##	mask: Per block, 1 = land.
##	levels: Per corner, a height 1..MAX_LEVEL for corners that end up land.
##		Empty means 1 everywhere.
func set_land(mask: PackedByteArray, levels: PackedByteArray = PackedByteArray()) -> void:
	land = mask.duplicate()
	var cw := 2 * width + 1
	for j in 2 * height + 1:
		for i in cw:
			var all_land := true
			for by in _touching(j):
				for bx in _touching(i):
					if not in_bounds(Vector2i(bx, by)) or not is_land(Vector2i(bx, by)):
						all_land = false
			var lv := clampi(levels[j * cw + i], 1, MAX_LEVEL) if not levels.is_empty() else 1
			corners[j * cw + i] = lv if all_land else 0


## Block indices along one axis that touch corner index k: one block if k is
## a block centre (odd), two if it sits on a block boundary (even).
static func _touching(k: int) -> Array[int]:
	return [(k - 1) / 2] if k % 2 == 1 else [k / 2 - 1, k / 2]
