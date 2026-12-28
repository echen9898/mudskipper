extends Node2D
## The board as the replay viewer and the play scene both show it (context
## section 18): the baked map, the course, the move grid and preview, and the
## boats. World pixels: block b's top-left corner at b * BLOCK, b as seen from
## the camera's facing (context section 39, J): every piece goes through
## px() and view(), board coordinates in, the facing's out (facing.gd).

const BakedMap := preload("res://presentation/baked_map.gd")
const Rules := preload("res://core/rules.gd")
const Facing := preload("res://presentation/facing.gd")

const BLOCK := Vector2(32, 18)  # a block on screen at zoom 1; the bake's block size
## per seat: the sprite's paint variant and a tint, so 4 boats tell apart
const LOOKS: Array = [["mudskipper", Color.WHITE], ["classic", Color.WHITE], ["classic", Color(0.6, 0.85, 1.0)], ["classic", Color(1.0, 0.9, 0.45)]]
const SEAT_COLOURS: Array[Color] = [Color("e8e8e8"), Color("e0605a"), Color("7fc4f0"), Color("f0d060")]
const CAMP := Color("f0c060")
const ANCHOR := Color("e04a3c")
const GRID_REACH := 6.0  # blocks from grid_at at which the grid has faded out
const GRID_ALPHA := 0.16
const RADIUS := 5  # corner radius of grid and preview boxes, px
const BEACH_NUDGE := 0.9  # blocks a boat on a beach slot is drawn towards the sand
const GHOST_Z := 990  # tent x-rays: over the trees and boats, under the labels
const BEACH_LIFT := 2.0  # rows the land occluder is lowered for a boat on a slot
const CAMP_HAUL := 0.4  # blocks a camped boat is pulled up a natural beach (narrower than the start beach)
const HAUL_TIME := 0.6  # seconds to pull a camped boat up a beach, or push it off
const BOW_PX := 14.0  # bow tip from the sprite origin along the heading, ground px
const ANCHOR_RODE := Color("3b2c22")
const ILLEGAL := Color("e04040")
const SHADOW := Color(0.02, 0.08, 0.16, 0.55)  # a boat's wind shadow: its outline and hatching
const HATCH_GAP := 5  # px between the wind shadow's diagonal hatch lines
const BUOY_RED := Color("c83c32")
const LINE_GREEN := Color("3ec45a")  # the start and finish square (context section 31)
const BUOY_DONE := Color(0.55, 0.55, 0.55)  # a mark the boat to move has rounded
const BUOY_SCALE := 1.25  # marks drawn a quarter bigger than first built, to stand out (section 39, C3)
## runway lights: seconds for the pulse to pass one tile, its glow, and the
## rest after it reaches the landing block
const PULSE_STEP := 0.08
const PULSE_GLOW := 0.35
const PULSE_REST := 0.7
const RING_PERIOD := 1.6  # seconds per breath of the whose-turn ring
## boat turn frames (context section 19): seconds per hull step and per trim
## step; the gybe's boom frames, held then fast as it crosses (a smear) then
## slower; the spinnaker going up (fills last) and coming down (quicker)
const HULL_STEP := 0.07
const TRIM_STEP := 0.09
const GYBE := [[0.14, 60.0], [0.06, 25.0], [0.04, -25.0], [0.1, -60.0]]  # [seconds, boom] from starboard to port
const HOIST := [[0.08, 0.25], [0.09, 0.5], [0.14, 0.75]]
const DOUSE := [[0.06, 0.75], [0.06, 0.5], [0.06, 0.25]]
const HOIST_STEP := 0.12  # seconds on the in-between frame as sails drop or rise
## camp smoke (context section 31): seconds per puff's life, puffs alive at
## once, peak alpha; the tent's stern end from the boat's pivot, px (the sheet's
## 10 px a metre, the ground squeezed by the camera's 34 degree elevation)
const SMOKE_LIFE := 2.4
const SMOKE_PUFFS := 3
const SMOKE_ALPHA := 0.22
const STERN_PX := 14.0
const GROUND_Y := 0.56
const TENT_TOP := 8.0
const SPIN_FROM := 112.5  # the spinnaker shows from this angle off the wind
const IRONS := 35.0  # closer to the wind than this, the sails flap
## a flapping sail's loop: seconds on each of the sheet's luff frames 1..3
const LUFF_TIMES: Array[float] = [0.12, 0.07, 0.1]

## the grid fades out around this block; NO_BLOCK hides it
var grid_at := NO_BLOCK
## every block outlined (the grid key in play, context section 39, B6)
var full_grid := false
## the move preview: every move's path (landing block last), in the colour
## `tint`; `hovered` indexes the one lit, -1 for none
var moves: Array = []
var hovered := -1
var tint := Color.WHITE
## a heading that cannot be sailed, shown in red on this block; NO_BLOCK for none
var illegal_at := NO_BLOCK
var shadows: Array[Vector2i] = []  # blocks in a sailing boat's wind shadow
var closed_sites: Array[int] = []  # campsites the boat to move has used this leg: drawn grey
var leg := 0  # the leg the boat to move is on: marks of earlier legs are drawn grey
var started := false  # every boat has crossed the start: a start that is also the finish says FINISH
## whose turn: a soft ring under the boat on this block (on the water, or on
## the sand where the boat is pulled up), pulsing slowly in `ring_colour`;
## NO_BLOCK for none
var ring_at := NO_BLOCK
var ring_colour := Color.WHITE

const NO_BLOCK := Vector2i(-1, -1)

## the camera's facing, 0..3 = N, E, S, W at the top (facing.gd); set_facing()
var facing := 0

var _pack: RefCounted
var _board: RefCounted
var _baked: Node2D
var _boats: Array[Sprite2D] = []
var _labels: Array[Label] = []
## per boat: its pose at the end of its frame queue, [heading, angle off the
## wind (signed by tack, +-180 a run keeping its boom side), spinnaker up]
var _goal: Array = []
var _queue: Array = []  # per boat: frames still to play, [state, axes, seconds]
var _frame_t: Array[float] = []  # per boat: seconds into the front frame
var _rest: Array[String] = []  # per boat: "" under sail, "moored" or "camp" (see place_boat)
var _smoke: Array[Node2D] = []  # per boat: its camp smoke, drawn over the sprite
var _anchor: Array[Node2D] = []  # per boat: the anchor line of a camp afloat
var _haul: Array[float] = []  # per boat: 0 afloat .. 1 pulled up a camp beach
var _haul_goal: Array[float] = []
var _haul_dir: Array[Vector2] = []  # per boat: the way up its camp beach
var _drawn: Array = []  # per boat: [block, drawn position in blocks, occluder row]
var _ring := Node2D.new()  # the whose-turn ring: over the land, under the boat
## the mark buoys, each its own node sorted by row with the boats and hidden
## by land in front, so a buoy hides a boat behind it (section 39, D1)
var _buoys: Array[Node2D] = []
## the campsite tents, likewise, so beach behind a tent doesn't cover its
## pennant (section 39, D2)
var _tents: Array[Node2D] = []
var _rocks: Array[Node2D] = []  # the empty coves' shore rocks
var _masks := {}  # cache: [size, fill, width] -> rounded-box mask texture
var _pulse := 0.0  # seconds since the runway pulse last left the boat
var _clock := 0.0  # seconds since start, for the ring
var _pulsed: Array = []  # the move the pulse runs along; a new one restarts it


## Loads the baked map for a board and draws its course.
##
## Args:
##	board: The board.
##	pack: A loaded PackLoader, for the boat sprites.
##	map_name: The map config the board came from (configs/maps/).
##
## Returns:
##	"" on success, otherwise why it failed.
func load_board(board: RefCounted, pack: RefCounted, map_name: String) -> String:
	_board = board
	_pack = pack
	_baked = BakedMap.new()
	var why: String = _baked.load_map(BakedMap.dir_for(map_name), board, BLOCK)
	if why != "":
		return why
	add_child(_baked)
	_baked.overlay.draw.connect(_draw_overlay)
	_ring.material = _baked.occluder(Vector2.ZERO, 0.0)
	_ring.draw.connect(_draw_ring)
	add_child(_ring)
	_add_buoys()
	_add_tents()
	_add_cove_rocks()
	return ""


## Shore rocks over every cove the voyage leaves empty (section 39, H), so
## only real campsites read as places to land. Sorted a row's worth under
## the boats and tents of the cove's row: a boat in the empty notch is in
## front of its back shore.
func _add_cove_rocks() -> void:
	for b: Vector2i in empty_coves(_board):
		var rocks: Sprite2D = _baked.cove_rocks(b)
		if rocks != null:
			rocks.z_index = int(view(Vector2(b)).y * 10) - 8
			add_child(rocks)
			_rocks.append(rocks)


## The board's coves that are not campsites (section 39, H): the voyage
## left them empty, so they get shore rocks.
static func empty_coves(board: RefCounted) -> Array[Vector2i]:
	var sites := {}
	for s: RefCounted in board.campsites:
		sites[s.pos] = true
	var out: Array[Vector2i] = []
	for b: Vector2i in board.coves:
		if not sites.has(b):
			out.append(b)
	return out


## One node per campsite tent, sorted half a row under the boats of its row:
## a camped boat, drawn nudged up its beach, still stands over its own tent.
func _add_tents() -> void:
	for k in _board.campsites.size():
		var b: Vector2i = _board.campsites[k].pos
		var row := view(Vector2(b)).y
		var n := Node2D.new()
		n.position = px(Vector2(b))
		n.z_index = int(row * 10) - 5
		n.material = _baked.occluder(n.position, row)
		n.draw.connect(func() -> void: draw_tent(n, Vector2.ZERO, closed_sites.has(k)))
		add_child(n)
		_tents.append(n)
		# the same tent seen through the land in front of it (section 39, H):
		# a site behind a headland or trees still shows where it is
		var ghost := Node2D.new()
		ghost.position = n.position
		ghost.z_index = GHOST_Z  # over the trees, which are sprites now
		ghost.material = _baked.occluder(n.position, row, true)
		ghost.draw.connect(func() -> void: draw_tent_ghost(ghost, Vector2.ZERO, closed_sites.has(k)))
		add_child(ghost)
		_tents.append(ghost)


## One node per mark buoy, added before the boats so a boat in the same row
## draws over it; a boat a row or more behind (higher up the screen) is under it.
func _add_buoys() -> void:
	var letter := 0
	for l in _board.legs.size():
		var m: Vector2i = _board.gate_mark(l)
		if _board.first_gate(l):
			continue  # a mark's two gate legs: drawn once, at the second
		if m.x < 0 and l == _board.legs.size() - 1 or m.x < 0 and l == 0 and _board.legs[l].size() == 1:
			continue  # a start or finish square, or an old finish area: _draw_overlay()
		var centre := px(Vector2(m)) + Vector2(0, 0.12) * BLOCK
		var row := view(Vector2(m)).y
		if m.x < 0:  # a leg with no mark (no map has one today): its area's middle
			centre = Vector2.ZERO
			for b: Vector2i in _board.legs[l]:
				centre += px(Vector2(b)) / _board.legs[l].size()
			row = centre.y / BLOCK.y - 0.5
		var n := Node2D.new()
		n.position = centre.round()
		n.z_index = int(row * 10)
		n.material = _baked.occluder(n.position, row)
		var k := letter
		# every mark is rounded to port for now (context section 29)
		n.draw.connect(func() -> void: _buoy(n, Vector2.ZERO, BUOY_DONE if l < leg else BUOY_RED, true, char(65 + k), l < leg))
		add_child(n)
		_buoys.append(n)
		letter += 1


## Adds the boat for the next seat, with its P1..P4 label.
func add_boat() -> void:
	var seat := _boats.size()
	var s := Sprite2D.new()
	s.centered = false
	s.offset = -_pack.pivot("boat/mudskipper")
	s.self_modulate = LOOKS[seat][1]  # self_: the camp smoke stays untinted
	s.material = _baked.occluder(Vector2.ZERO, 0.0)
	add_child(s)
	_boats.append(s)
	_goal.append(null)
	_queue.append([])
	_frame_t.append(0.0)
	_rest.append("")
	var smoke := Node2D.new()
	smoke.visible = false
	smoke.set_meta("heading", 0.0)
	smoke.draw.connect(_draw_smoke.bind(smoke))
	s.add_child(smoke)
	_smoke.append(smoke)
	var anchor := Node2D.new()
	anchor.visible = false
	anchor.set_meta("heading", 0.0)
	anchor.draw.connect(_draw_anchor.bind(anchor))
	s.add_child(anchor)
	_anchor.append(anchor)
	_haul.append(0.0)
	_haul_goal.append(0.0)
	_haul_dir.append(Vector2.ZERO)
	_drawn.append([NO_BLOCK, Vector2.ZERO, 0.0])
	var l := Label.new()
	l.text = "P%d" % (seat + 1)
	l.add_theme_color_override("font_color", SEAT_COLOURS[seat])
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 4)
	l.add_theme_font_size_override("font_size", 11)
	l.z_index = 1000  # over every boat
	add_child(l)
	_labels.append(l)


## Places boat i part way (t, 0..1, eased) along a straight move from block a
## to block b, facing along it; a boat that stays put keeps its heading. When
## its heading, trim or spinnaker changes, the boat first plays the turn
## (busy() is true until it has); hold t at 0 meanwhile, so it turns, then glides.
##
## Args:
##	wind: The wind it sails in, a Rules.DIRS index it blows from.
##	spin: Its spinnaker is up.
##	luff: It is blanketed: the sails flap and it heels less.
##
## Returns:
##	The boat's position in world pixels.
##	rest: "" under sail, else at rest with sails down (context section 31):
##		"moored" (on the start grid) or "camp" (boom tent up). Going to rest
##		lowers the sails, then the hull turns to `face`; leaving it hoists them.
##	face: The way a resting boat points, a block offset (zero: as it is).
func place_boat(i: int, a: Vector2, b: Vector2, t: float, shown: bool, wind: int = 0, spin: bool = false, luff: bool = false, rest: String = "", face: Vector2 = Vector2.ZERO) -> Vector2:
	# the sheets are drawn for screen headings: work in the view (facing.gd)
	var board_b := b
	var board_face := face
	a = view(a)
	b = view(b)
	face = Facing.dir_to_view(face, facing)
	wind = Facing.dir_index_to_view(wind, facing)
	var h: float = 0.0 if _goal[i] == null else _goal[i][0]
	if rest != "" and face != Vector2.ZERO:
		h = fposmod(snappedf(rad_to_deg(atan2(face.x, -face.y)), 22.5), 360.0)
	elif a != b:
		# 0 bow up the screen, 90 right, in 22.5-degree steps
		h = fposmod(snappedf(rad_to_deg(atan2(b.x - a.x, a.y - b.y)), 22.5), 360.0)
	var off := wrapf(h - wind * 45.0, -180.0, 180.0)
	if _goal[i] == null:
		_goal[i] = [h, 180.0 if off == -180.0 else off, spin]
		_rest[i] = rest
	var g: Array = _goal[i]
	if rest != "":
		if _rest[i] == "" or g[0] != h:
			_queue[i].append_array(stow_frames(g[0], h, _rest[i] == ""))
			_goal[i] = [h, g[1], false]
		_rest[i] = rest
	else:
		if _rest[i] != "":
			_queue[i].append_array([["moored", {"heading": g[0], "hoist": 0.5}, HOIST_STEP], ["moored", {"heading": g[0], "hoist": 1.0}, HOIST_STEP]])
			# the sails go up slack; the trim starts from the boat's own angle
			_goal[i] = [g[0], wrapf(g[0] - wind * 45.0, -180.0, 180.0), false]
			_rest[i] = ""
			g = _goal[i]
		if g[0] != h or g[2] != spin or (g[1] != off and not (absf(g[1]) == 180.0 and absf(off) == 180.0)):
			var frames := turn_frames(g[0], g[1], g[2], h, off, spin)
			_queue[i].append_array(frames[0])
			_goal[i] = frames[1]
	var p := a.lerp(b, smoothstep(0.0, 1.0, t))
	# boats on beach slots sit pulled up towards the sand (context section 33)
	var nudge := _beach_nudge(a).lerp(_beach_nudge(b), smoothstep(0.0, 1.0, t))  # a and b in the view
	# camped with beach behind: pulled up it once turned nose in; with rock
	# behind: afloat at anchor (context section 33, item 3)
	var camp_beach: bool = rest == "camp" and face != Vector2.ZERO and _baked.is_beach(Vector2i(board_b.round()) + Vector2i(board_face.round()))
	if camp_beach:
		_haul_dir[i] = face.normalized()
	_haul_goal[i] = 1.0 if camp_beach and _queue[i].is_empty() else 0.0
	nudge += _haul_dir[i] * CAMP_HAUL * smoothstep(0.0, 1.0, _haul[i])
	p += nudge
	var at := (p + Vector2(0.5, 0.5)) * BLOCK
	var s := _boats[i]
	var flap := luff or absf(_goal[i][1]) < IRONS
	var f: Array
	if not _queue[i].is_empty():
		f = _queue[i][0]
	elif rest != "":
		f = ["camp", {"heading": h, "tent": 1.0}, 0.0] if rest == "camp" else ["moored", {"heading": h, "hoist": 0.0}, 0.0]
	else:
		# each boat's loop starts at its own time, so flapping boats aren't in step
		f = pose_frame(_goal[i], luff_frame(_clock + i * 0.37) if flap else 0)
	_smoke[i].visible = shown and f[0] == "camp"
	_smoke[i].set_meta("heading", h)
	_anchor[i].visible = shown and f[0] == "camp" and not camp_beach
	if _anchor[i].get_meta("heading") != h:
		_anchor[i].set_meta("heading", h)
		_anchor[i].queue_redraw()
	s.texture = _pack.frame("boat/mudskipper", f[0], f[1], LOOKS[i][0])
	s.position = at
	s.visible = shown
	s.z_index = int(p.y * 10)
	# up on the sand the beach mustn't hide the hull: land counts as in front
	# only BEACH_LIFT rows further south, easing in with the nudge
	var row := p.y + BEACH_LIFT * minf(nudge.length() / CAMP_HAUL, 1.0)
	_baked.move_occluder(s.material, at, row)
	_drawn[i] = [Vector2i(board_b.round()), p, row]
	_labels[i].position = at + Vector2(-8, -42)
	_labels[i].visible = shown
	return at


## Very faint puffs rising from the stern end of a camped boat's tent, one
## effect for every heading (context section 31).
func _draw_smoke(node: Node2D) -> void:
	var h := deg_to_rad(float(node.get_meta("heading")))
	var stern := Vector2(-sin(h) * STERN_PX, cos(h) * STERN_PX * GROUND_Y - TENT_TOP)
	for k in SMOKE_PUFFS:
		var u := fposmod(_clock / SMOKE_LIFE + float(k) / SMOKE_PUFFS, 1.0)
		# ponytail: drifts the same way in any wind; pass the wind in if it should lean downwind
		var at := (stern + Vector2(3.0 * u, -12.0 * u)).round()
		node.draw_circle(at, 1.0 + 2.0 * u, Color(0.92, 0.92, 0.9, SMOKE_ALPHA * (1.0 - u)))


## A camp afloat's anchor line: from the stemhead forward and down into the
## water, with a fleck of foam where it enters, snapped to the art's pixels.
func _draw_anchor(node: Node2D) -> void:
	var h := deg_to_rad(float(node.get_meta("heading")))
	var ahead := Vector2(sin(h), -cos(h) * GROUND_Y)
	var bow := (ahead * BOW_PX + Vector2(0, -3)).round()
	var wet := (ahead * (BOW_PX + 10.0)).round()
	node.draw_line(bow, wet, ANCHOR_RODE, 1.0, false)
	node.draw_rect(Rect2(wet + Vector2(-1, 0), Vector2(3, 1)), Color(0.9, 0.95, 0.95, 0.7))


## True while any boat is still playing a turn.
func busy() -> bool:
	for q: Array in _queue:
		if not q.is_empty():
			return true
	return false


## The frame [state, axes, seconds] a boat rests on in pose [heading, angle,
## spinnaker up]; luff 1..3 picks a frame of the flapping loop, 0 none.
static func pose_frame(pose: Array, luff: int) -> Array:
	if pose[2] and absf(pose[1]) >= SPIN_FROM:
		if luff > 0:
			return ["spinluff", {"heading": pose[0], "wind": pose[1], "spin": 1.0, "luff": float(luff)}, 0.0]
		return ["spin", {"heading": pose[0], "wind": pose[1], "fill": 1.0}, 0.0]
	return ["sail", {"heading": pose[0], "wind": pose[1], "luff": float(luff)}, 0.0]


## How a boat rests, [rest, face] for place_boat: camped (nose in to a beach, bow out at anchor off rock)
## once it has stopped at its site; moored nose to the start square while it
## is still on its grid slot, before its first move; else under sail.
##
## Args:
##	leg, pos, site: The boat's leg, block and campsite (-1 none).
##	start: Its block on the start grid.
##	still: It is not gliding.
func rest_for(leg: int, pos: Vector2i, start: Vector2i, site: int, still: bool) -> Array:
	if site >= 0 and still:
		# beach behind: nose in, to be pulled up it; rock: bow out to sea, at
		# anchor (place_boat tells them apart by the block the bow faces)
		var s: RefCounted = _board.campsites[site]
		var land := Vector2(Rules.DIRS[s.land_dir])
		return ["camp", land if _baked.is_beach(s.pos + Rules.DIRS[s.land_dir]) else -land]
	if leg == 0 and pos == start:
		var sq: Vector2i = _board.line_squares()[0]
		return ["moored", Vector2(sq - pos) if sq.x >= 0 else Vector2.ZERO]
	return ["", Vector2.ZERO]


## True if campsite `site` backs onto a beach (the boat is pulled up it).
func camp_on_beach(site: int) -> bool:
	var s: RefCounted = _board.campsites[site]
	return _baked.is_beach(s.pos + Rules.DIRS[s.land_dir])


## The draw offset, in view blocks, of a boat resting at view block v:
## towards the sand on a beach slot, zero anywhere else.
func _beach_nudge(v: Vector2) -> Vector2:
	var b := Vector2i(Facing.to_board(v, facing, _size()).round())
	return Facing.dir_to_view(Vector2(_board.beach_land), facing) * BEACH_NUDGE if _board.beach.has(b) else Vector2.ZERO


## The board's size in blocks.
func _size() -> Vector2i:
	return Vector2i(_board.width, _board.height)


## Board block p (centres at whole numbers, fractions allowed) in the
## camera's facing: its view block (facing.gd).
func view(p: Vector2) -> Vector2:
	return Facing.to_view(p, facing, _size())


## Board block p's centre in world px, in the camera's facing.
func px(p: Vector2) -> Vector2:
	return (view(p) + Vector2(0.5, 0.5)) * BLOCK


## The board block (fractional) under world px `at`: px()'s inverse.
func board_at(at: Vector2) -> Vector2:
	return Facing.to_board(at / BLOCK - Vector2(0.5, 0.5), facing, _size())


## A board offset in blocks as an offset in world px, in the facing.
func dir_px(d: Vector2) -> Vector2:
	return Facing.dir_to_view(d, facing) * BLOCK


## The board's size in world px as the facing shows it.
func view_px() -> Vector2:
	return Vector2(Facing.view_size(facing, _size())) * BLOCK


## Swings the view to facing f (0..3): the baked map's view for it, then
## every course marker placed again; boats keep their headings on the
## board (their screen headings turn) and are placed by the next
## place_boat(). Does nothing if the bake has no views for other facings.
func set_facing(f: int) -> void:
	f = posmod(f, 4)
	if f == facing or not (f == 0 or _baked.has_facings()):
		return
	var turn := f - facing
	for i in _goal.size():
		if _goal[i] != null:
			_goal[i][0] = fposmod(_goal[i][0] - 90.0 * turn, 360.0)
		_queue[i].clear()
		_haul_dir[i] = Facing.dir_to_view(Facing.dir_to_board(_haul_dir[i], facing), f)
		_anchor[i].set_meta("heading", -1.0)  # redrawn at the new heading
	facing = f
	_baked.set_facing(f)
	for n in _buoys + _tents + _rocks:
		n.queue_free()
	_buoys.clear()
	_tents.clear()
	_rocks.clear()
	_add_buoys()
	_add_tents()
	_add_cove_rocks()
	redraw()


## The beach slot a finished boat is drawn on (context section 33): in
## finishing order, the first slot not taken by an earlier finisher or by a
## boat still on its start slot. (-1, -1) if it hasn't finished or the map has
## no beach.
##
## Args:
##	players: Every boat, each with pos, leg and place (Game players or
##		replay snapshots).
##	i: The boat.
func beach_slot(players: Array, i: int) -> Vector2i:
	if players[i].place == 0 or _board.beach.is_empty():
		return NO_BLOCK
	var taken: Array[Vector2i] = []
	for p: Variant in players:
		if p.place == 0 and p.leg == 0:
			taken.append(p.pos)
	var order := range(players.size()).filter(func(j: int) -> bool: return players[j].place > 0)
	order.sort_custom(func(x: int, y: int) -> bool: return players[x].place < players[y].place)
	for j: int in order:
		for b in _board.beach:
			if not taken.has(b):
				taken.append(b)
				if j == i:
					return b
				break
	return NO_BLOCK


## How to draw a finished boat this turn, [a, b, t, rest, face] for
## place_boat, or [] if it hasn't finished or there is no beach: on its
## finishing turn it sails to the finish (first half), then on to its beach
## slot; at rest it is moored nose in to the sand.
##
## Args:
##	players, i: As for beach_slot.
##	from: Its block before this turn.
##	t: Progress through the turn, 0..1.
func finish_glide(players: Array, i: int, from: Vector2i, t: float) -> Array:
	var slot := beach_slot(players, i)
	if slot == NO_BLOCK:
		return []
	var p := Vector2(players[i].pos)
	if from == players[i].pos or t >= 1.0:
		return [Vector2(slot), Vector2(slot), 1.0, "moored", Vector2(_board.beach_land)]
	# ponytail: two straight glides with a stop at the square, not one curve
	if t < 0.5:
		return [Vector2(from), p, t * 2.0, "", Vector2.ZERO]
	return [p, Vector2(slot), t * 2.0 - 1.0, "", Vector2.ZERO]


## The frames a boat plays coming to rest: the sails drop (one in-between
## frame) if `lower`, then the bare hull turns the shorter way from h0 to h1.
static func stow_frames(h0: float, h1: float, lower: bool) -> Array:
	var out: Array = [["moored", {"heading": h0, "hoist": 0.5}, HOIST_STEP]] if lower else []
	var dh := fposmod(h1 - h0 + 180.0, 360.0) - 180.0
	var h := h0
	for k in roundi(absf(dh) / 22.5):
		h = fposmod(h + signf(dh) * 22.5, 360.0)
		out.append(["moored", {"heading": h, "hoist": 0.0}, HULL_STEP * 2.0])  # paddled round: slower
	return out


## The luff loop's frame, 1..3, t seconds into it.
static func luff_frame(t: float) -> int:
	var total := 0.0
	for d in LUFF_TIMES:
		total += d
	t = fposmod(t, total)
	for k in LUFF_TIMES.size():
		t -= LUFF_TIMES[k]
		if t < 0.0:
			return k + 1
	return LUFF_TIMES.size()


## The frames a boat plays to go from one pose to another, and the pose it
## ends in. The spinnaker comes down first; the hull swings the shorter way in
## 22.5-degree steps, its angle off the wind following it; then the trim
## eases to the new wind; then the spinnaker goes up. Crossing a run gybes
## (the boom frames); passing head to wind tacks (the boom is central there).
##
## Args:
##	h0, a0, s0: Heading, angle off the wind (signed, +-180 keeping the boom
##		side) and spinnaker up, now.
##	h1, a1, s1: The same, wanted; a1 of +-180 is met by either sign.
##
## Returns:
##	[frames, pose]: frames are [state, axes, seconds], pose [h, a, spin].
static func turn_frames(h0: float, a0: float, s0: bool, h1: float, a1: float, s1: bool) -> Array:
	var out: Array = []
	var h := h0
	var a := a0
	var up := s0
	if s0 and not s1:
		if absf(a) >= SPIN_FROM:
			for d: Array in DOUSE:
				out.append(["spin", {"heading": h, "wind": a, "fill": d[1]}, d[0]])
		up = false
	var dh := fposmod(h1 - h0 + 180.0, 360.0) - 180.0
	for k in roundi(absf(dh) / 22.5):
		a = _trim_step(out, h, a, signf(dh) * 22.5, up)
		h = fposmod(h + signf(dh) * 22.5, 360.0)
		out.append(pose_frame([h, a, up], 0))
		out[-1][2] = HULL_STEP
	var da := fposmod(a1 - a + 180.0, 360.0) - 180.0
	if absf(a1) == 180.0 and absf(a) == 180.0:
		da = 0.0
	for k in roundi(absf(da) / 22.5):
		a = _trim_step(out, h, a, signf(da) * 22.5, up)
		out.append(pose_frame([h, a, up], 0))
		out[-1][2] = TRIM_STEP
	if s1 and not up:
		if absf(a) >= SPIN_FROM:
			for d: Array in HOIST:
				out.append(["spin", {"heading": h, "wind": a, "fill": d[1]}, d[0]])
		up = true
	return [out, [h, a, up]]


## One 22.5-degree step of the angle off the wind; adds the gybe's boom
## frames to `out` if it crosses a run.
##
## Returns:
##	The new angle.
static func _trim_step(out: Array, h: float, a: float, step: float, spin: bool) -> float:
	if absf(a) != 180.0 or signf(step) != signf(a):
		return a + step
	# ponytail: no overshoot frame past the far side yet (manual section 11)
	var sgn := signf(a)  # +1: boom to starboard, crossing to port
	for g: Array in GYBE:
		out.append(["gybe", {"heading": h, "boom": sgn * g[1], "spin": 1.0 if spin else 0.0}, g[0]])
	return -a + step


func _process(delta: float) -> void:
	_pulse += delta
	_clock += delta
	for i in _queue.size():
		_frame_t[i] += delta
		while not _queue[i].is_empty() and _frame_t[i] >= _queue[i][0][2]:
			_frame_t[i] -= _queue[i][0][2]
			_queue[i].pop_front()
		if _queue[i].is_empty():
			_frame_t[i] = 0.0
		if _smoke[i].visible:
			_smoke[i].queue_redraw()
		_haul[i] = move_toward(_haul[i], _haul_goal[i], delta / HAUL_TIME)
	_place_ring()


## Puts the whose-turn ring under the boat on ring_at, wherever it is drawn.
func _place_ring() -> void:
	_ring.visible = ring_at != NO_BLOCK
	if not _ring.visible:
		return
	var p := view(Vector2(ring_at))
	var row := p.y
	for d: Array in _drawn:
		if d[0] == ring_at:
			p = d[1]
			row = d[2]
	_ring.position = (p + Vector2(0.5, 0.62)) * BLOCK
	_ring.z_index = maxi(int(p.y * 10) - 1, 0)  # ties: added before the boats, so under them
	_baked.move_occluder(_ring.material, _ring.position, row)
	_ring.queue_redraw()


## The whose-turn ring: two ellipses squashed like the blocks (the map's
## foreshortening), breathing. Points, not a draw transform, so the land
## occluder sees the real pixel positions.
func _draw_ring() -> void:
	var breath := 0.5 + 0.5 * sin(_clock * TAU / RING_PERIOD)
	for k in 2:
		var r: float = [15.0 + 2.0 * breath, 21.0 + 3.0 * breath][k]
		var pts := PackedVector2Array()
		for n in 41:
			var a := TAU * n / 40.0
			pts.append(Vector2(cos(a), sin(a) * BLOCK.y / BLOCK.x) * r)
		_ring.draw_polyline(pts, Color(ring_colour, [0.25 + 0.35 * breath, 0.12 * breath][k]), [3.0, 2.0][k], true)


## The wind, from source w (0 = N): the trees sway away from it.
func set_wind(w: int) -> void:
	_baked.set_wind(Facing.dir_index_to_view(w, facing))


## Redraws the course, grid and preview (after changing them).
func redraw() -> void:
	_baked.overlay.queue_redraw()
	for n in _buoys + _tents:
		n.queue_redraw()


## A campsite icon centred at c (context section 36, item 10): an A-frame
## tent, two-tone canvas, dark door, a pennant on the pole, over a soft
## shadow; grey when closed to the boat to move.
static func draw_tent(ci: CanvasItem, c: Vector2, closed: bool) -> void:
	var lit := Color(0.62, 0.62, 0.62) if closed else CAMP
	var shade := lit.darkened(0.3)
	var ink := Color("1d1a26")
	var oval := PackedVector2Array()  # points, not a draw transform: the land occluder reads them
	for n in 16:
		oval.append(c + Vector2(0, 6) + Vector2(cos(TAU * n / 16.0), sin(TAU * n / 16.0) * 0.35) * 9.0)
	ci.draw_colored_polygon(oval, Color(0, 0, 0, 0.3))
	var top := c + Vector2(0, -7)
	var l := c + Vector2(-8, 5)
	var r := c + Vector2(8, 5)
	ci.draw_colored_polygon(PackedVector2Array([top, c + Vector2(0, 5), l]), lit)
	ci.draw_colored_polygon(PackedVector2Array([top, r, c + Vector2(0, 5)]), shade)
	ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -2), c + Vector2(2.5, 5), c + Vector2(-2.5, 5)]), ink)
	ci.draw_polyline(PackedVector2Array([l, top, r, l]), ink, 1.0)
	ci.draw_line(top, top + Vector2(0, -4), ink, 1.0)
	if not closed:
		ci.draw_colored_polygon(PackedVector2Array([top + Vector2(0, -4), top + Vector2(4, -3), top + Vector2(0, -2)]), ANCHOR)


## A campsite tent seen through land (section 39, H): drawn only where land
## hides the tent itself, a light outline round a faint fill of the tent's
## colour, a dark edge, with the pole and pennant, so it reads as "a site back there"
## without looking like part of the land.
static func draw_tent_ghost(ci: CanvasItem, c: Vector2, closed: bool) -> void:
	var lit := Color(0.62, 0.62, 0.62) if closed else CAMP
	var rim := Color(1.0, 0.97, 0.86, 0.95)
	var top := c + Vector2(0, -7)
	var l := c + Vector2(-8, 5)
	var r := c + Vector2(8, 5)
	ci.draw_colored_polygon(PackedVector2Array([top, r, l]), Color(lit, 0.5))
	ci.draw_polyline(PackedVector2Array([l, top, r, l]), Color(0.11, 0.1, 0.15, 0.45), 3.0)  # a dark edge, so the rim shows on pale grass too
	ci.draw_polyline(PackedVector2Array([l, top, r, l]), rim, 1.5)
	ci.draw_line(c + Vector2(0, -2), c + Vector2(0, 5), rim, 1.0)
	ci.draw_line(top, top + Vector2(0, -4), rim, 1.0)
	if not closed:
		ci.draw_colored_polygon(PackedVector2Array([top + Vector2(0, -4), top + Vector2(4, -3), top + Vector2(0, -2)]), Color(ANCHOR, 0.8))


## A Sailors' Luck marker centred at c: a navy medallion with a gold rim and
## a white anchor (shank, ring, stock and curved arms). Sized up in section
## 39 (C3) to stand out: the medallion by a quarter, the anchor by half.
static func draw_luck(ci: CanvasItem, c: Vector2) -> void:
	var ink := Color("1d1a26")
	var gold := Color("e8c060")
	ci.draw_circle(c, 9.5, ink)
	ci.draw_circle(c, 8.3, gold)
	ci.draw_circle(c, 6.8, Color("24406e"))
	var w := Color.WHITE
	ci.draw_arc(c + Vector2(0, -5.2), 1.5, 0, TAU, 10, w, 1.4)
	ci.draw_line(c + Vector2(0, -3.7), c + Vector2(0, 5.2), w, 1.8)
	ci.draw_line(c + Vector2(-3.2, -2.2), c + Vector2(3.2, -2.2), w, 1.5)
	ci.draw_arc(c + Vector2(0, 0.8), 4.6, PI * 0.15, PI * 0.85, 10, w, 1.8)
	ci.draw_line(c + Vector2(-4.3, 2.3), c + Vector2(-5.2, 0.8), w, 1.5)
	ci.draw_line(c + Vector2(4.3, 2.3), c + Vector2(5.2, 0.8), w, 1.5)


## Grid, route areas, campsites, anchors and the move preview, on the overlay
## between water and land.
func _draw_overlay() -> void:
	var o: Node2D = _baked.overlay
	if full_grid:  # outlines, so the tiles read without tinting the sea; only squares a boat may enter (padding left out)
		for by in _board.height:
			for bx in _board.width:
				if _board.is_open(Vector2i(bx, by)):
					_box(o, Vector2i(bx, by), 1, Color(1, 1, 1, 0.22), 1)
	if grid_at != NO_BLOCK:
		for by in _board.height:
			for bx in _board.width:
				var b := Vector2i(bx, by)
				var a := GRID_ALPHA * (1.0 - Vector2(b - grid_at).length() / GRID_REACH)
				if a > 0.0 and _board.is_open(b):
					_box(o, b, 2, Color(1, 1, 1, a), 0)
	for b in shadows:  # outlined and hatched, not filled: a solid patch read as the boat's cast shadow (section 39, D3)
		o.draw_texture(_hatch(Vector2i(BLOCK) - Vector2i(2, 2)), view(Vector2(b)) * BLOCK + Vector2(1, 1), SHADOW)
	_line_squares(o)
	for l in _board.legs.size():
		var centre := Vector2.ZERO
		for b: Vector2i in _board.legs[l]:
			centre += px(Vector2(b)) / _board.legs[l].size()
		if _board.first_gate(l) or _board.gate_mark(l).x >= 0:
			continue  # marks are their own nodes: _add_buoys()
		if (l == 0 or l == _board.legs.size() - 1) and _board.legs[l].size() == 1:
			pass  # a start or finish square: _line_squares()
		elif l == _board.legs.size() - 1:
			_finish_flag(o, centre.round())  # ponytail: a finish area (old voyages) keeps the flag
	# the line ends beside a start or finish square stay closed but aren't
	# drawn: the approach tiles show the way in (context section 31)
	for a: Vector2i in _board.anchors:
		draw_luck(o, px(Vector2(a)))
	var lit: Array = moves[hovered] if hovered >= 0 else []
	if lit != _pulsed:
		_pulsed = lit
		_pulse = 0.0
	var cycle := lit.size() * PULSE_STEP + PULSE_REST
	for m in moves.size():
		var path: Array = moves[m]
		for k in path.size():
			var last: bool = k == path.size() - 1
			if m == hovered:
				# the hovered move: its path lit, its landing block lit and
				# outlined, and runway lights running out from the boat
				var glow := PULSE_GLOW * pulse_at(fmod(_pulse, cycle), k)
				_box(o, path[k], 1, Color(tint, (0.5 if last else 0.28) + glow), 0)
				if last:
					_box(o, path[k], 1, Color(tint, 0.95), 2)
			elif last:
				# every other landing block: a faint outline, so the choices show
				_box(o, path[k], 1, Color(tint, 0.45), 1)
	if illegal_at != NO_BLOCK:
		_box(o, illegal_at, 1, Color(ILLEGAL, 0.35), 0)
		_box(o, illegal_at, 1, Color(ILLEGAL, 0.95), 2)


## Runway-light glow, 0..1, of tile k (0 next to the boat) at t seconds into
## the pulse cycle: a short bump as the pulse passes, PULSE_STEP per tile.
static func pulse_at(t: float, k: int) -> float:
	var u := (t - k * PULSE_STEP) / (PULSE_STEP * 2.0)
	if u < 0.0 or u > 1.0:
		return 0.0
	return sin(u * PI)


## A can buoy standing at c (its waterline), with a curved arrow above it
## showing the way round: anticlockwise seen from above for to port (the mark
## on the boat's left), clockwise for to starboard.
## Its letter (A, B, C: the order to sail the marks) stands beside it. A
## mark already rounded (`done`) drops its arrow and greys its letter.
func _buoy(o: Node2D, c: Vector2, colour: Color, to_port: bool, letter: String, done := false) -> void:
	# scaled by hand, not with draw_set_transform: the land occluder reads
	# the drawn points, which a draw transform would leave unscaled
	var k := BUOY_SCALE
	o.draw_circle(c + Vector2(0, 1) * k, 8 * k, Color(0, 0, 0, 0.25))
	o.draw_rect(Rect2(c + Vector2(-5, -16) * k, Vector2(10, 17) * k), Color.BLACK)
	o.draw_rect(Rect2(c + Vector2(-4, -15) * k, Vector2(8, 15) * k), colour)
	o.draw_rect(Rect2(c + Vector2(-4, -10) * k, Vector2(8, 3) * k), Color.WHITE)
	var font := ThemeDB.fallback_font
	var at := c + Vector2(8 * k, -2)  # the letter, unscaled so it stays crisp
	if done:
		o.draw_string_outline(font, at, letter, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 4, Color(0, 0, 0, 0.5))
		o.draw_string(font, at, letter, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, BUOY_DONE)
		return
	# the arrow: three quarters of a flat ellipse, its head at the open end
	var pts := PackedVector2Array()
	var sweep := 1.5 * PI
	for n in 25:
		# from the near side; y runs down the screen, so +angle is clockwise
		var a := PI / 2.0 + (-sweep if to_port else sweep) * n / 24.0
		pts.append(c + Vector2(cos(a) * 11.0, -27.0 + sin(a) * 4.0) * k)
	o.draw_polyline(pts, Color.BLACK, 3.0 * k)
	o.draw_polyline(pts, Color.WHITE, 1.0 * k)
	var tip := pts[-1]
	var back := (pts[-1] - pts[-3]).normalized()
	var head := PackedVector2Array([tip + back * 4.0 * k, tip + (-back * 2.0 + back.orthogonal() * 3.0) * k, tip + (-back * 2.0 - back.orthogonal() * 3.0) * k])
	o.draw_colored_polygon(head, Color.WHITE)
	o.draw_polyline(head + PackedVector2Array([head[0]]), Color.BLACK, 1.0 * k)
	o.draw_string_outline(font, at, letter, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 4, Color.BLACK)
	o.draw_string(font, at, letter, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color.WHITE)


## The start and finish squares (context section 31): a solid green rounded
## square labelled START or FINISH, and each block it can be entered from
## outlined, with an arrow into it. A start that isn't also the finish goes
## once every boat has crossed it.
func _line_squares(o: Node2D) -> void:
	var sq: Array[Vector2i] = _board.line_squares()
	var shown: Array = []  # [block, label]
	if sq[0] == sq[1]:
		if sq[0].x >= 0:
			shown.append([sq[0], "FINISH" if started else "START"])
	else:
		if sq[0].x >= 0 and not started:
			shown.append([sq[0], "START"])
		if sq[1].x >= 0:
			shown.append([sq[1], "FINISH"])
	var font := ThemeDB.fallback_font
	for e: Array in shown:
		var q: Vector2i = e[0]
		var mid := px(Vector2(q))
		for b in _board.approaches(q):
			_box(o, b, 2, LINE_GREEN, 2)
			var c := px(Vector2(b))
			var u := (mid - c).normalized()
			var tip := c + u * 7.0
			o.draw_line(c - u * 5.0, tip - u * 3.0, LINE_GREEN, 2.0, true)
			o.draw_colored_polygon(PackedVector2Array([tip, tip - u * 5.0 + u.orthogonal() * 3.5, tip - u * 5.0 - u.orthogonal() * 3.5]), LINE_GREEN)
		_box(o, q, 2, LINE_GREEN, 0)
		var w := font.get_string_size(e[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		var at := Vector2(mid.x - w / 2.0, view(Vector2(q)).y * BLOCK.y - 3.0)
		o.draw_string_outline(font, at, e[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 4, Color(0, 0, 0, 0.7))
		o.draw_string(font, at, e[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color.WHITE)


## The finish: a chequered flag on a pole standing at c (its foot).
func _finish_flag(o: Node2D, c: Vector2) -> void:
	o.draw_set_transform(c)
	o.draw_circle(Vector2(0, 1), 6, Color(0, 0, 0, 0.25))
	o.draw_rect(Rect2(-1, -26, 3, 27), Color.BLACK)
	o.draw_rect(Rect2(0, -25, 1, 25), Color.WHITE)
	o.draw_rect(Rect2(1, -27, 18, 12), Color.BLACK)
	for k in 8:
		@warning_ignore("integer_division")
		var cell := Vector2i(k % 4, k / 4)
		o.draw_rect(Rect2(Vector2(2, -26) + Vector2(cell) * Vector2(4, 5), Vector2(4, 5)), Color.WHITE if (cell.x + cell.y) % 2 == 0 else Color("202020"))
	o.draw_set_transform(Vector2.ZERO)


## A rounded box in board block b, inset by `inset` px on every side: filled
## if width is 0, else an outline `width` px thick.
func _box(o: Node2D, b: Vector2i, inset: int, c: Color, width: int) -> void:
	var size := Vector2i(BLOCK) - Vector2i(inset, inset) * 2
	o.draw_texture(_mask(size, width), view(Vector2(b)) * BLOCK + Vector2(inset, inset), c)


## A white rounded-box mask, rasterised by testing each pixel centre against
## the shape, so it is mirror-symmetric both ways (StyleBoxFlat without
## anti-aliasing rounded the four corners differently).
func _mask(size: Vector2i, width: int) -> ImageTexture:
	var key := [size, width]
	if _masks.has(key):
		return _masks[key]
	var img := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	for y in size.y:
		for x in size.x:
			var p := Vector2(x + 0.5, y + 0.5)
			var inside := _in_round_rect(p, Vector2.ZERO, Vector2(size), RADIUS)
			if width > 0:
				inside = inside and not _in_round_rect(p, Vector2(width, width), Vector2(size - Vector2i(width, width)), RADIUS - width)
			if inside:
				img.set_pixel(x, y, Color.WHITE)
	_masks[key] = ImageTexture.create_from_image(img)
	return _masks[key]


## A white mask of a rounded box's 1 px outline with diagonal hatching
## inside, rasterised like _mask().
func _hatch(size: Vector2i) -> ImageTexture:
	var key := [size, "hatch"]
	if _masks.has(key):
		return _masks[key]
	var img := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	for y in size.y:
		for x in size.x:
			var p := Vector2(x + 0.5, y + 0.5)
			if not _in_round_rect(p, Vector2.ZERO, Vector2(size), RADIUS):
				continue
			var edge := not _in_round_rect(p, Vector2.ONE, Vector2(size - Vector2i.ONE), RADIUS - 1)
			if edge or (x + y) % HATCH_GAP == 0:
				img.set_pixel(x, y, Color.WHITE)
	_masks[key] = ImageTexture.create_from_image(img)
	return _masks[key]


## True if point p lies in the rectangle lo..hi with corners rounded by r.
static func _in_round_rect(p: Vector2, lo: Vector2, hi: Vector2, r: float) -> bool:
	if p.x < lo.x or p.y < lo.y or p.x > hi.x or p.y > hi.y:
		return false
	r = maxf(r, 0.0)
	var q := Vector2(clampf(p.x, lo.x + r, hi.x - r), clampf(p.y, lo.y + r, hi.y - r))
	return p.distance_to(q) <= r
