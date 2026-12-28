extends RefCounted
## The camera's four facings (context section 39, J): facing f = 0..3 puts
## N, E, S or W at the top of the screen; 0 is the original view. The one
## transform every drawn piece and the mouse go through: board block
## coordinates (block centres at whole numbers, fractions allowed) to the
## view's, and back. World px are view blocks: a view block v's centre is at
## (v + 0.5) * BLOCK, as before. tools/bake_map.py turns the map the same way
## (its board_to_view, on block corners).

const NAMES: Array[String] = ["N", "E", "S", "W"]


## Board block p as seen facing f, on a board `size` blocks across.
static func to_view(p: Vector2, f: int, size: Vector2i) -> Vector2:
	match posmod(f, 4):
		1:
			return Vector2(p.y, size.x - 1 - p.x)
		2:
			return Vector2(size.x - 1 - p.x, size.y - 1 - p.y)
		3:
			return Vector2(size.y - 1 - p.y, p.x)
	return p


## The board block seen at view block v facing f (to_view's inverse).
static func to_board(v: Vector2, f: int, size: Vector2i) -> Vector2:
	match posmod(f, 4):
		1:
			return Vector2(size.x - 1 - v.y, v.x)
		2:
			return Vector2(size.x - 1 - v.x, size.y - 1 - v.y)
		3:
			return Vector2(v.y, size.y - 1 - v.x)
	return v


## A board direction (an offset in blocks) as seen facing f.
static func dir_to_view(d: Vector2, f: int) -> Vector2:
	match posmod(f, 4):
		1:
			return Vector2(d.y, -d.x)
		2:
			return -d
		3:
			return Vector2(-d.y, d.x)
	return d


## A view direction back on the board (dir_to_view's inverse).
static func dir_to_board(d: Vector2, f: int) -> Vector2:
	return dir_to_view(d, -f)


## The board's size in blocks as seen facing f (E and W swap the sides).
static func view_size(f: int, size: Vector2i) -> Vector2i:
	return size if posmod(f, 2) == 0 else Vector2i(size.y, size.x)


## A compass step (a Rules.DIRS index: a heading, or where the wind blows
## from) as seen facing f: the screen direction it points.
static func dir_index_to_view(d: int, f: int) -> int:
	return posmod(d - 2 * f, 8)


## A screen direction index back to a compass step.
static func dir_index_to_board(d: int, f: int) -> int:
	return posmod(d + 2 * f, 8)


## The facing from a name (N, E, S, W, any case); 0 if it is none of them.
static func parse(name: String) -> int:
	return maxi(NAMES.find(name.to_upper()), 0)
