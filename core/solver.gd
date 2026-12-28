extends RefCounted
## Bot 1, the exact solo solver (context section 24): the balancing bot for
## rules v3. Same interface as core/bot.gd (choose, fallback, rng, spite).
##
## A solo race under v3 is a small Markov decision process. State: block,
## leg, wind, wind cards in hand (0..wind_cards), spinnakers (0..
## max_spinnakers), spinnaker up or not. One turn: spend n cards (the wind
## turns n steps clockwise), sail a heading (raise a spinnaker or not), maybe
## camp where the move ends (a lost turn, then restock cards or a spinnaker);
## then the wind veers one step with chance shift_chance per round. Value =
## expected turns to finish, found by value iteration per leg, last leg
## first. The bot then picks the turn with the lowest expected value, checked
## against the real game (other boats, used campsites, Ripped sail).
##
## A campsite serves a boat once per leg, but the used sites can't all be in
## the state. So, as in bot.gd, the current leg's values leave out the sites
## the boat has really used there (_custom), re-solved from the plain values
## when a boat camps; elsewhere a value may still imagine camping twice at a
## site in one leg. The bot replans after every real camp.
##
## ponytail: rivals' boats and wind cards, blanketing, the luck deck and
## Ripped sail are outside the values (noise to it). Bot 2 (ISMCTS) adds the
## rivals; section 24.

const Game := preload("res://core/game.gd")
const Rules := preload("res://core/rules.gd")
const BIG := 1000.0  # value of a state that can't finish
const EPS := 0.01  # value iteration stops when no value moves more than this

## Set from another thread to cut a build short (play quitting while its bot
## is still being built); the half-built solver is then useless.
## ponytail: one flag for every solver in the process; per-instance if two
## builds ever need stopping apart
static var stop := false
## Use the C++ kernel (SolverCore, native/, context section 34) when it is
## built; false forces the GDScript kernel (the reference, for tests).
static var use_native := true
var spite := 0.0  # unused here yet (personalities, section 24); bot.gd's meaning
var noise := 0.01  # random score jitter, so games differ; below any real gap
var rng := RandomNumberGenerator.new()
var solve_ms := 0  # time spent solving, for reports
var _board: RefCounted
var _cfg: RefCounted
var _nb := 0  # blocks
var _nl := 0  # legs
var _nc := 1  # wind card counts: 0..wind_cards
var _ns := 1  # spinnaker counts: 0..max_spinnakers
var _bs := 0  # floats per block in a value array: 8 winds x _nc x _ns x 2
var _ws := 0  # floats per wind
var _cs := 0  # floats per card count
var _p := 0.0  # chance the wind veers in a round
var _water := PackedInt32Array()  # open block indices
var _site := PackedInt32Array()  # per block: campsite index, or -1
## per (wind, block, heading): end block of a move without / with a spinnaker
## up (-1 if illegal or no spinnaker on that point of sail), and per
## starting leg the leg after it (_nl: finished)
var _end := PackedInt32Array()
var _spin := PackedInt32Array()
var _end_leg := PackedInt32Array()
var _spin_leg := PackedInt32Array()
var _step_legs := PackedInt32Array()  # per (block, heading): legs a step reaches (_step_masks)
var _pred: Array[PackedInt32Array] = []  # per block: blocks with a move ending there
var _v: Array[PackedFloat32Array] = []  # per leg: plain values
var _custom := {}  # "leg|used sites" -> values leaving out those sites on that leg
var _core: Object  # SolverCore, or null: the GDScript kernel solves


func _init(board: RefCounted, rules: RefCounted, seed_value: int) -> void:
	_board = board
	_cfg = rules
	rng.seed = seed_value
	_build()


## Sizes, tables and values (core/night_solver.gd builds its own).
func _build() -> void:
	var board := _board
	var rules := _cfg
	assert(fits(rules), "the solver needs energy, nightfall and upgrades off, and a shift chance instead of the track")
	_nb = board.width * board.height
	_nl = board.legs.size()
	_nc = rules.wind_cards + 1
	_ns = rules.max_spinnakers + 1
	_cs = _ns * 2
	_ws = _nc * _cs
	_bs = 8 * _ws
	_p = rules.shift_chance
	var t0 := Time.get_ticks_msec()
	_tables()
	_v.resize(_nl)
	if use_native and ClassDB.class_exists("SolverCore"):
		_core = ClassDB.instantiate("SolverCore")
		var starts := PackedInt32Array([0])
		var preds := PackedInt32Array()
		for k in _nb:
			preds.append_array(_pred[k])
			starts.append(preds.size())
		_core.setup(_nb, _nl, _nc, _ns, _p, _water, _site, _end, _spin, _end_leg, _spin_leg, starts, preds)
	for leg in range(_nl - 1, -1, -1):
		if stop:
			break
		_v[leg] = _core.solve_plain(leg) if _core else _solve(leg, PackedByteArray(), PackedFloat32Array())
	solve_ms = Time.get_ticks_msec() - t0


## True if rules are ones the solver models (rules v3 and its variants).
static func fits(rules: RefCounted) -> bool:
	return rules.energy_cost.max() == 0 and rules.night_every == 0 and rules.upgrades == 0 and rules.shift_track == 0 and (rules.day_rounds == 0 or rules.night_rounds == 0)


## Move tables, campsites and predecessors.
func _tables() -> void:
	var b := _board
	_site.resize(_nb)
	_site.fill(-1)
	for s in b.campsites.size():
		_site[b.campsites[s].pos.y * b.width + b.campsites[s].pos.x] = s
	var n := 8 * _nb * 8
	_end.resize(n)
	_end.fill(-1)
	_spin.resize(n)
	_spin.fill(-1)
	_end_leg = _identity_legs(n)
	_spin_leg = _identity_legs(n)
	_step_masks()
	var preds: Array[Dictionary] = []
	preds.resize(_nb)
	for k in _nb:
		preds[k] = {}
	for k in _nb:
		if stop:
			break
		var at := Vector2i(k % b.width, k / b.width)
		if not b.can_leave(at):
			continue
		_water.append(k)
		for w in 8:
			for h in 8:
				var off := Rules.off_wind(h, w)
				if off == 0:
					continue
				var j := (w * _nb + k) * 8 + h
				for spin: bool in [false, true]:
					if spin and off < 3:
						continue
					var path := Rules.walk(b, at, h, maxi(Rules.BLOCKS[off], _cfg.spinnaker_blocks) if spin else Rules.BLOCKS[off])
					if path.is_empty():
						continue
					var e: int = path[-1].y * b.width + path[-1].x
					preds[e][k] = true
					# ponytail: written out per array; a packed array picked by
					# a ternary may be a copy
					if spin:
						_spin[j] = e
					else:
						_end[j] = e
					var touched := _touched(k, h, path.size())
					if touched == 0:
						continue  # leg unchanged from every leg (filled in)
					for leg0 in _nl:
						if not (touched >> leg0) & 1:
							continue
						var leg: int = b.leg_after(leg0, at, path)
						if spin:
							_spin_leg[j * _nl + leg0] = leg
						else:
							_end_leg[j * _nl + leg0] = leg
	_pred.resize(_nb)
	for k in _nb:
		_pred[k] = PackedInt32Array(preds[k].keys())


## Per-move leg table for n moves with every move leaving the leg unchanged:
## [0, 1, .., _nl - 1] n times.
func _identity_legs(n: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	for leg in _nl:
		out.append(leg)
	while out.size() < n * _nl:
		out.append_array(out.slice(0, mini(out.size(), n * _nl - out.size())))
	return out


## Fills _step_legs: per (block, heading), a bit per leg the one-block step
## from that block that way reaches (Board.reaches). Board.leg_after moves a
## boat off leg l only on a step that reaches l, so a move whose steps reach
## no leg leaves every leg as it was, and the tables skip leg_after for it.
func _step_masks() -> void:
	var b := _board
	assert(_nl < 63, "a leg bit per leg in an int")
	_step_legs.resize(_nb * 8)
	_step_legs.fill(0)
	for k in _nb:
		var p := Vector2i(k % b.width, k / b.width)
		if not b.is_open(p):
			continue
		for h in 8:
			var q := p + Rules.DIRS[h]
			var mask := 0
			for leg in _nl:
				if b.reaches(leg, p, q):
					mask |= 1 << leg
			_step_legs[k * 8 + h] = mask


## The legs reached by any of the n one-block steps from block k heading h.
func _touched(k: int, h: int, n: int) -> int:
	var d := Rules.DIRS[h]
	var step: int = d.y * _board.width + d.x
	var mask := 0
	for i in n:
		mask |= _step_legs[(k + i * step) * 8 + h]
	return mask


## Values for leg `leg`, camping at no site marked in `excluded` (per site, 1
## = used); started from `warm` (plain values of this leg) if given, which
## only re-settles the blocks near the excluded sites and whatever that
## changes. Asynchronous value iteration over a queue of blocks.
func _solve(leg: int, excluded: PackedByteArray, warm: PackedFloat32Array) -> PackedFloat32Array:
	var v := PackedFloat32Array()
	var queue := PackedInt32Array()
	var queued := PackedByteArray()
	queued.resize(_nb)
	if warm.is_empty():
		v.resize(_nb * _bs)
		v.fill(BIG)
		# every block once; those that can finish settle first and push the
		# blocks that sail to them, so values spread outwards from the goal
		for k in _water:
			queue.append(k)
			queued[k] = 1
	else:
		v = warm.duplicate()
		for s in excluded.size():
			if excluded[s]:
				var at: Vector2i = _board.campsites[s].pos
				for j in _pred[at.y * _board.width + at.x]:
					if not queued[j]:
						queue.append(j)
						queued[j] = 1
	var head := 0
	var a := PackedFloat32Array()
	a.resize(_bs)
	while head < queue.size() and not stop:
		var k := queue[head]
		head += 1
		queued[k] = 0
		if _update(k, leg, v, excluded, a) > EPS:
			for j in _pred[k]:
				if not queued[j]:
					queue.append(j)
					queued[j] = 1
		if head > 4096 and head * 2 > queue.size():
			queue = queue.slice(head)  # keep the queue short
			head = 0
	return v


## One Bellman update of every state at block k on leg `leg` (values v,
## scratch a, _bs floats). Returns the largest change.
func _update(k: int, leg: int, v: PackedFloat32Array, excluded: PackedByteArray, a: PackedFloat32Array) -> float:
	var q := 1.0 - _p
	var q2 := q * q
	var pq2 := 2.0 * _p * q
	var p2 := _p * _p
	var top := _nc - 1
	var smax := _ns - 1
	a.fill(BIG)
	# a[w2, c, s, u]: best turn after the cards, sailing in wind w2
	for w2 in 8:
		var wn := (w2 + 1) % 8
		var wn2 := (w2 + 2) % 8
		var any := false
		for h in 8:
			var off := Rules.off_wind(h, w2)
			if off == 0:
				continue
			var j := (w2 * _nb + k) * 8 + h
			for kind in 2:  # 0 plain move, 1 under spinnaker
				var e: int = _end[j] if kind == 0 else _spin[j]
				if e < 0:
					continue
				any = true
				var leg2: int = (_end_leg if kind == 0 else _spin_leg)[j * _nl + leg]
				for s in _ns:
					for u in 2:
						# which (s, u) states take this move, and to what
						var s2 := s
						var u2 := 0
						if kind == 0:
							if off >= 3 and u == 1:
								continue  # a flying spinnaker always pulls
						else:
							if u == 1:
								s2 = s
							elif s > 0:
								s2 = s - 1  # raise one
							else:
								continue
							u2 = 1
						var slot := w2 * _ws + s * 2 + u
						if leg2 == _nl:
							for c in _nc:
								a[slot + c * _cs] = minf(a[slot + c * _cs], 1.0)
							continue
						var vl: PackedFloat32Array = v if leg2 == leg else _v[leg2]
						var base := e * _bs + s2 * 2 + u2
						var site := _site[e]
						var camp := site >= 0 and not (leg2 == leg and not excluded.is_empty() and excluded[site])
						# camping for cards: the same for every c
						var cards := BIG
						if camp:
							var cb := e * _bs + top * _cs + s2 * 2
							cards = 2.0 + q2 * vl[cb + w2 * _ws] + pq2 * vl[cb + wn * _ws] + p2 * vl[cb + wn2 * _ws]
						for c in _nc:
							var t := base + c * _cs
							var val := 1.0 + q * vl[t + w2 * _ws] + _p * vl[t + wn * _ws]
							if camp:
								val = minf(val, cards)
								if s2 < smax:
									var sb := e * _bs + c * _cs + (s2 + 1) * 2
									val = minf(val, 2.0 + q2 * vl[sb + w2 * _ws] + pq2 * vl[sb + wn * _ws] + p2 * vl[sb + wn2 * _ws])
							if val < a[slot + c * _cs]:
								a[slot + c * _cs] = val
		if not any:  # boxed in: the turn is lost, waiting for the wind
			for c in _nc:
				for s in _ns:
					for u in 2:
						var t := k * _bs + c * _cs + s * 2 + u
						a[w2 * _ws + c * _cs + s * 2 + u] = 1.0 + q * v[t + w2 * _ws] + _p * v[t + wn * _ws]
	# v[w, c, s, u] = best over n cards spent of a[w + n, c - n, s, u]
	var change := 0.0
	var kb := k * _bs
	for w in 8:
		for c in _nc:
			for su in _cs:
				var best := BIG
				for n in c + 1:
					best = minf(best, a[((w + n) % 8) * _ws + (c - n) * _cs + su])
				var at := kb + w * _ws + c * _cs + su
				change = maxf(change, absf(v[at] - best))
				v[at] = best
	return change


## Values for leg `leg` leaving out the sites in `used` (sorted campsite
## indices) there; the plain values if none.
func _values(leg: int, used: Array[int]) -> PackedFloat32Array:
	if used.is_empty():
		return _v[leg]
	var key := "%d|%s" % [leg, used]
	if not _custom.has(key):
		if _custom.size() > 48:
			_custom.clear()  # ponytail: drop them all; an LRU if re-solving shows in rollouts
		var excluded := PackedByteArray()
		excluded.resize(_board.campsites.size())
		for s in used:
			excluded[s] = 1
		var t0 := Time.get_ticks_msec()
		_custom[key] = _core.solve_excluding(leg, excluded) if _core else _solve(leg, excluded, _v[leg])
		solve_ms += Time.get_ticks_msec() - t0
	return _custom[key]


## Expected turns to finish from the start of a turn at block b on leg
## `leg`, in wind w, with c cards, s spinnakers, spinnaker up or not.
func value_at(vl: PackedFloat32Array, b: Vector2i, w: int, c: int, s: int, up: bool) -> float:
	return vl[(b.y * _board.width + b.x) * _bs + (w % 8) * _ws + mini(c, _nc - 1) * _cs + mini(s, _ns - 1) * 2 + (1 if up else 0)]


## The expected value of landing at b after a move made in wind w, and
## `rounds` rounds of chance for the wind to veer (1 for a move, 2 with a
## night at camp after it).
func _landing(vl: PackedFloat32Array, b: Vector2i, w: int, c: int, s: int, up: bool, rounds: int) -> float:
	var q := 1.0 - _p
	if rounds == 1:
		return q * value_at(vl, b, w, c, s, up) + _p * value_at(vl, b, w + 1, c, s, up)
	return q * q * value_at(vl, b, w, c, s, up) + 2.0 * _p * q * value_at(vl, b, w + 1, c, s, up) + _p * _p * value_at(vl, b, w + 2, c, s, up)


## The bot's turn for the game's current player.
func choose(g: RefCounted) -> RefCounted:
	var t := Game.Turn.new()
	if g.must_pass():
		return t
	var i: int = g.current
	var p: RefCounted = g.players[i]
	var from: Vector2i = p.pos
	var leg: int = p.leg
	var w0: int = g.wind
	if p.hand.has("loons"):
		t.cards.append({"card": "loons"})  # an extra turn is never worse now than later
	var best := _search(g, i, from, leg, w0)
	if p.hand.has("lobsterman"):
		for h in 8:
			for n in range(1, g.cfg.tow_blocks + 1):
				var path := Rules.walk(_board, p.pos, h, n, g.boats(i))
				if path.is_empty():
					continue
				var leg2 := _leg_after(leg, p.pos, path)
				if leg2 == _nl:
					continue  # ponytail: a tow over the finish; the search below finishes anyway
				var tow := _search(g, i, path[-1], leg2, w0)
				if tow.score < best.score - 1.0:
					best = tow
					best.tow = {"card": "lobsterman", "heading": h, "blocks": n}
	if best.has("tow"):
		t.cards.append(best.tow)
		from = best.from
		leg = best.leg
	if p.hand.has("fog"):
		var moves := _fog(g, i)
		if not moves.is_empty():
			t.cards.append({"card": "fog", "moves": moves})
	if p.hand.has("noreaster"):
		var ne := _search(g, i, from, leg, Game.NE)
		if ne.score < best.score - 1.0:
			t.cards.append({"card": "noreaster"})
			best = ne
			w0 = Game.NE
	if p.hand.has("oars") and g.cfg.oars_then_sail:
		var row_best := best
		for h in 8:
			for n in range(1, g.cfg.oars_blocks + 1):
				var path := Rules.walk(_board, from, h, n, g.boats(i))
				if path.size() < n or _leg_after(leg, from, path) != leg:
					continue
				var r := _search(g, i, path[-1], leg, w0)  # w0: after a Nor'easter, if played
				if r.score < row_best.score - 0.5:
					row_best = r
					row_best.row = [h, n]
		if row_best.has("row"):
			t.cards.append({"card": "oars", "heading": row_best.row[0], "blocks": row_best.row[1]})
			best = row_best
	elif p.hand.has("oars") and p.energy >= g.cfg.oars_cost:
		var vl := _values(leg, p.used_sites)
		for h in 8:
			var path := Rules.walk(_board, from, h, 1, g.boats(i))
			if path.is_empty() or _leg_after(leg, from, path) != leg:
				continue
			var row := 1.0 + _landing(vl, path[0], w0, p.wind_cards, p.spinnakers, false, 1)
			if row < best.score - 0.5:
				t.cards.append({"card": "oars", "heading": h})
				return t
	t.wind_cards = best.n
	t.heading = best.heading
	t.spinnaker = best.raise
	t.camp = best.camp
	t.restock = best.restock
	return t


## Best turn from block `from` on leg `leg` with the wind at w0 before cards:
## {score, n, heading, raise, camp, restock, wind, from, leg}.
func _search(g: RefCounted, i: int, from: Vector2i, leg: int, w0: int) -> Dictionary:
	var p: RefCounted = g.players[i]
	var best := {"score": INF, "n": 0, "heading": -1, "raise": false, "camp": false, "restock": "cards", "wind": w0, "from": from, "leg": leg}
	var used: Array[int] = p.used_sites.duplicate()
	used.sort()
	var here := _values(leg, used)
	for n in mini(p.wind_cards, 7) + 1:
		var w := (w0 + n) % 8
		var c: int = p.wind_cards - n
		var moved := false
		for h in 8:
			var off := Rules.off_wind(h, w)
			if off == 0:
				continue
			var can_raise: bool = off >= 3 and p.spinnakers > 0 and not p.spinnaker_up and p.energy > 0
			for raise: bool in [false, true] if can_raise else [false]:
				for camp: bool in [false, true]:
					var path: Array[Vector2i] = g.move_path(i, h, w, raise, camp, from)
					if path.is_empty():
						continue
					moved = true
					var q: Vector2i = path[-1]
					var leg2 := _leg_after(leg, from, path)
					var s: int = p.spinnakers - (1 if raise else 0)
					var up: bool = off >= 3 and (p.spinnaker_up or raise)
					var options: Array[Array] = []  # [score, restock]
					if leg2 == _nl:
						if camp:
							continue
						options.append([1.0, "cards"])
					else:
						var vl := here if leg2 == leg else _v[leg2]
						if not camp:
							options.append([1.0 + _landing(vl, q, w, c, s, up, 1), "cards"])
						else:
							var site: int = g.site_at(q)
							if site < 0 or (leg2 == leg and not g.can_camp(i, site)):
								continue
							var fee := 0
							for j in g.players.size():
								if j != i and g.players[j].place == 0 and g.players[j].site == site:
									fee = g.cfg.raft_fee
							if c < fee:
								continue
							options.append([2.0 + _landing(vl, q, w, maxi(c - fee, g.cfg.wind_cards), s, false, 2), "cards"])
							if s < g.cfg.max_spinnakers:
								options.append([2.0 + _landing(vl, q, w, c - fee, s + 1, false, 2), "spinnaker"])
					var luck := _luck(g, path)
					for o in options:
						var score: float = o[0] - luck + rng.randf() * noise
						if score < best.score:
							best = {"score": score, "n": n, "heading": h, "raise": raise, "camp": camp, "restock": o[1], "wind": w, "from": from, "leg": leg}
		if not moved:  # boxed in this wind: spend the cards and wait
			var score := 1.0 + _landing(here, from, w, c, p.spinnakers, p.spinnaker_up, 1) + rng.randf() * noise
			if score < best.score:
				best = {"score": score, "n": n, "heading": -1, "raise": false, "camp": false, "restock": "cards", "wind": w, "from": from, "leg": leg}
	return best


## The anchor bonus for a move along path: cfg.anchor_bonus per anchor it
## passes (each draws a card), if the deck is on. Only the turn search counts
## it, not the values.
## ponytail: myopic (the values don't plan a detour two moves ahead); put the
## bonus in the kernels if bots still miss anchors they should take
func _luck(g: RefCounted, path: Array[Vector2i]) -> float:
	if _cfg.anchor_bonus == 0.0 or g.cfg.deck.is_empty():
		return 0.0
	var n := 0
	for q in path:
		n += 1 if _board.anchors.has(q) else 0
	return n * _cfg.anchor_bonus


## Fog: each racing rival not far behind is sailed the way that leaves it
## furthest from finishing (by the plain values).
func _fog(g: RefCounted, i: int) -> Dictionary:
	var moves := {}
	var me: RefCounted = g.players[i]
	var mine := value_at(_values(me.leg, me.used_sites), me.pos, g.wind, me.wind_cards, me.spinnakers, me.spinnaker_up)
	for j in g.players.size():
		var r: RefCounted = g.players[j]
		if j == i or r.place > 0 or r.site >= 0:
			continue
		if value_at(_v[r.leg], r.pos, g.wind, r.wind_cards, r.spinnakers, r.spinnaker_up) > mine + 2.0:
			continue
		var worst := -1
		var far := -INF
		for h in g.legal_headings(j, g.wind):
			var path: Array[Vector2i] = g.move_path(j, h, g.wind, false)
			var leg2 := _leg_after(r.leg, r.pos, path)
			var d := 0.0 if leg2 == _nl else value_at(_v[leg2], path[-1], g.wind, r.wind_cards, r.spinnakers, false)
			if d > far:
				far = d
				worst = h
		if worst >= 0:
			moves[j] = worst
	return moves


## A plain turn with no cards or camping, for when choose()'s turn is refused
## (a card drawn mid-turn changed things).
func fallback(g: RefCounted) -> RefCounted:
	var t := Game.Turn.new()
	var i: int = g.current
	var p: RefCounted = g.players[i]
	var best := INF
	for h in g.legal_headings(i, g.wind):
		var path: Array[Vector2i] = g.move_path(i, h, g.wind, false)
		var leg2 := _leg_after(p.leg, p.pos, path)
		var d := 0.0 if leg2 == _nl else value_at(_v[leg2], path[-1], g.wind, p.wind_cards, p.spinnakers, false)
		if d < best:
			best = d
			t.heading = h
	return t


## The leg a boat is on after moving along path from block `from`, as the
## engine counts it (Board.leg_after); legs.size() if the move finishes.
func _leg_after(leg: int, from: Vector2i, path: Array[Vector2i]) -> int:
	return _board.leg_after(leg, from, path)
