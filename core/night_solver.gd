extends "res://core/solver.gd"
## Bot 1 for the night rule (rules v4, context section 35): the exact solo
## solver of core/solver.gd with the round within the day/night cycle added
## to the state, and camp states.
##
## Sailing state, at the start of a boat's turn: block, leg, phase (round
## within the cycle, 0..day+night-1), wind, wind cards (0..wind_cards_max),
## spinnakers, spinnaker up. Camp state: campsite, leg, phase, points earned
## (0..camp_max), wind, cards, spinnakers.
##
## One turn, as the engine plays it (core/game.gd):
##	- day: as in v3 (spend cards, sail, spinnaker), and in the last `dusk`
##	  rounds a move may end in camp (waiting for dark, no points yet);
##	- night: a reefed move of 1 block, then night_move_every - 1 lost turns
##	  (cut short by daybreak), counted as one action of that many turns, so
##	  resting isn't a state; or a move ending in camp (a point at the end of
##	  that round);
##	- at camp at night: stay (a point at the end of the round, to camp_max)
##	  or leave (trade, then a night turn from the site); at dusk: wait;
##	- at daybreak a camp breaks and trades: "cards" (all points as wind
##	  cards) or "spinnaker" (as many spinnakers as allowed, the rest cards),
##	  whichever is worth more;
##	- the wind veers with chance shift_chance each round; nightfall lowers a
##	  flying spinnaker.
## Values are expected turns to finish, solved per leg, last leg first, by
## asynchronous value iteration over blocks (a block's sailing and camp states
## together). The bot picks the turn with the lowest expected value, checked
## against the real game, as Solver does.
##
## ponytail: Full moon, Ripped sail and the damp bag are outside the values
## (noise to it), as the luck deck is for Solver.

var _C := 1  # phases: day_rounds + night_rounds
var _D := 0  # day phases come first: 0.._D-1
var _dusk := 0
var _cmax := 0  # camp_max
var _ps := 0  # floats per phase in a block's sailing values
var _csz := 0  # floats per campsite in the camp values
var _rests := PackedInt32Array()  # per phase: rest turns after a reefed move then
var _readers: Array[PackedInt32Array] = []  # per phase: the phases that read it
var _binom: Array[PackedFloat64Array] = []  # [m][j]: chance the wind veers j times in m rounds
## per (wind, block, heading): end block of a 1-block move (night), or -1;
## and per starting leg the leg after it
var _end1 := PackedInt32Array()
var _end1_leg := PackedInt32Array()
var _cv: Array[PackedFloat32Array] = []  # per leg: plain camp values
var _phase := 0  # phase of the game being chosen for (value_at reads it)


func _build() -> void:
	var rules := _cfg
	assert(fits(rules), "the night solver needs the night rule, energy and upgrades off and a shift chance")
	_nb = _board.width * _board.height
	_nl = _board.legs.size()
	_nc = (rules.wind_cards_max if rules.wind_cards_max > 0 else rules.wind_cards) + 1
	_ns = rules.max_spinnakers + 1
	_D = rules.day_rounds
	_C = rules.day_rounds + rules.night_rounds
	_dusk = rules.dusk
	_cmax = rules.camp_max
	_cs = _ns * 2
	_ws = _nc * _cs
	_ps = 8 * _ws
	_bs = _C * _ps
	_csz = _C * (_cmax + 1) * 8 * _nc * _ns
	_p = rules.shift_chance
	_rests.resize(_C)
	for f in _C:
		var r := 0
		for k in range(1, rules.night_move_every):
			if (f + k) % _C >= _D:
				r += 1
			else:
				break
		_rests[f] = r
	for m in rules.night_move_every + 2:
		var row := PackedFloat64Array()
		for j in m + 1:
			row.append(_choose(m, j) * pow(_p, j) * pow(1.0 - _p, m - j))
		_binom.append(row)
	# per phase: the phases whose values read it (the one before, and night
	# phases whose reefed move and rests end there)
	_readers.resize(_C)
	for g in _C:
		_readers[(g + 1) % _C].append(g)
		var gm := (g + 1 + _rests[g]) % _C
		if g >= _D and gm != (g + 1) % _C:
			_readers[gm].append(g)
	var t0 := Time.get_ticks_msec()
	_tables()
	_night_tables()
	_v.resize(_nl)
	_cv.resize(_nl)
	if use_native and ClassDB.class_exists("NightCore"):
		_core = ClassDB.instantiate("NightCore")
		var starts := PackedInt32Array([0])
		var preds := PackedInt32Array()
		for k in _nb:
			preds.append_array(_pred[k])
			starts.append(preds.size())
		var dims := PackedInt32Array([_nb, _nl, _nc, _ns, _C, _D, _dusk, _cmax, _board.campsites.size()])
		_core.setup(dims, _p, _rests, _water, _site, _end, _spin, _end_leg, _spin_leg, _end1, _end1_leg, starts, preds)
	for leg in range(_nl - 1, -1, -1):
		if stop:
			break
		var r: Array = _core.solve_plain(leg) if _core else _solve_night(leg, PackedByteArray(), [])
		_v[leg] = r[0]
		_cv[leg] = r[1]
	solve_ms = Time.get_ticks_msec() - t0


## True if the rules are the night rule this solver models.
static func fits(rules: RefCounted) -> bool:
	return rules.energy_cost.max() == 0 and rules.night_every == 0 and rules.upgrades == 0 and rules.shift_track == 0 and rules.day_rounds > 0 and rules.night_rounds > 0 and rules.camp_max > 0


static func _choose(n: int, k: int) -> float:
	var r := 1.0
	for i in k:
		r = r * (n - i) / (i + 1)
	return r


## 1-block moves (reefed, at night) and their predecessors, added to _pred.
func _night_tables() -> void:
	var b := _board
	var n := 8 * _nb * 8
	_end1.resize(n)
	_end1.fill(-1)
	_end1_leg = _identity_legs(n)
	var extra: Array[Dictionary] = []
	extra.resize(_nb)
	for k in _nb:
		extra[k] = {}
		for j in _pred[k]:
			extra[k][j] = true
	for k in _water:
		var at := Vector2i(k % b.width, k / b.width)
		for w in 8:
			for h in 8:
				if Rules.off_wind(h, w) == 0:
					continue
				var path := Rules.walk(b, at, h, 1)
				if path.is_empty():
					continue
				var j := (w * _nb + k) * 8 + h
				var e: int = path[-1].y * b.width + path[-1].x
				_end1[j] = e
				extra[e][k] = true
				var touched := _touched(k, h, 1)
				for leg0 in _nl:
					if (touched >> leg0) & 1:
						_end1_leg[j * _nl + leg0] = b.leg_after(leg0, at, path)
	for k in _nb:
		_pred[k] = PackedInt32Array(extra[k].keys())


## Index of a sailing value.
func _vi(k: int, f: int, w: int, c: int, s: int, u: int) -> int:
	return k * _bs + f * _ps + (w % 8) * _ws + c * _cs + s * 2 + u


## Index of a camp value.
func _ci(site: int, f: int, pts: int, w: int, c: int, s: int) -> int:
	return site * _csz + ((f * (_cmax + 1) + pts) * 8 + (w % 8)) * _nc * _ns + c * _ns + s


## Value of the next turn of a boat camped at `site` (block k) in phase f with
## pts points, wind w: its camp value, or at daybreak (f == 0) the better
## trade, then sailing from the site.
func _camp_next(vl: PackedFloat32Array, cvl: PackedFloat32Array, site: int, k: int, f: int, pts: int, w: int, c: int, s: int) -> float:
	if f != 0:
		return cvl[_ci(site, f, pts, w, c, s)]
	return minf(vl[_vi(k, 0, w, mini(c + pts, _nc - 1), s, 0)], _trade_spin(vl, k, 0, pts, w, c, s))


## Value after trading pts points for spinnakers (as many as allowed, the rest
## cards) at block k in phase f.
func _trade_spin(vl: PackedFloat32Array, k: int, f: int, pts: int, w: int, c: int, s: int) -> float:
	var t := mini(pts / 2, _ns - 1 - s)
	return vl[_vi(k, f, w, mini(c + pts - 2 * t, _nc - 1), s + t, 0)]


## Values (sailing, camp) for leg `leg`, camping at no site marked in
## `excluded`; warm = [v, cv] of this leg's plain values to re-settle from.
## Value iteration by phase: every turn moves the phase on, so phase f's values
## depend only on later phases'. Sweep the phases backwards, round the cycle,
## updating the blocks marked in each, until none is marked; a block whose
## values change by more than EPS marks itself and its predecessors in the
## phases that read phase f (_readers). The blocks of one phase are
## independent (NightCore updates them on several threads).
## The GDScript kernel: the reference for NightCore, slow (tests only).
func _solve_night(leg: int, excluded: PackedByteArray, warm: Array) -> Array:
	var v := PackedFloat32Array()
	var cv := PackedFloat32Array()
	var dirty: Array[PackedByteArray] = []
	dirty.resize(_C)
	for f in _C:
		dirty[f].resize(_nb)
	if warm.is_empty():
		v.resize(_nb * _bs)
		v.fill(BIG)
		cv.resize(maxi(1, _board.campsites.size() * _csz))
		cv.fill(BIG)
		for f in _C:
			for k in _water:
				dirty[f][k] = 1
	else:
		v = warm[0].duplicate()
		cv = warm[1].duplicate()
		for s in excluded.size():
			if excluded[s]:
				var at: Vector2i = _board.campsites[s].pos
				for j in _pred[at.y * _board.width + at.x]:
					for f in _C:
						dirty[f][j] = 1
	var a := PackedFloat32Array()
	a.resize(_ps)
	var any := true
	while any and not stop:
		any = false
		for f in range(_C - 1, -1, -1):
			var changed := PackedInt32Array()
			for k in _water:
				if not dirty[f][k]:
					continue
				dirty[f][k] = 0
				any = true
				if _update_night(k, f, leg, v, cv, excluded, a) > EPS:
					changed.append(k)
			for k in changed:
				for f2 in _readers[f]:
					dirty[f2][k] = 1
					for j in _pred[k]:
						dirty[f2][j] = 1
	return [v, cv]


## One update of every sailing state at block k in phase f, then of the camp
## states of the site there in phase f, on leg `leg`. Returns the largest
## change.
func _update_night(k: int, f: int, leg: int, v: PackedFloat32Array, cv: PackedFloat32Array, excluded: PackedByteArray, a: PackedFloat32Array) -> float:
	var change := 0.0
	var smax := _ns - 1
	var night := f >= _D
	var f1 := (f + 1) % _C
	var day_next := f1 < _D
	var m := 1 + _rests[f]
	var fm := (f + m) % _C
	var dusk_ok := night or f >= _D - _dusk
	a.fill(BIG)
	for w2 in 8:
		var any := false
		for h in 8:
			var off := Rules.off_wind(h, w2)
			if off == 0:
				continue
			var j := (w2 * _nb + k) * 8 + h
			for kind in (1 if night else 2):
				var e: int = _end1[j] if night else (_end[j] if kind == 0 else _spin[j])
				if e < 0:
					continue
				any = true
				var leg2: int = _end1_leg[j * _nl + leg] if night else (_end_leg if kind == 0 else _spin_leg)[j * _nl + leg]
				for s in _ns:
					for u in 2:
						var s2 := s
						var u2 := 0
						if not night:
							if kind == 0:
								if off >= 3 and u == 1:
									continue
							else:
								if u == 1:
									s2 = s
								elif s > 0:
									s2 = s - 1
								else:
									continue
								u2 = 1
						var slot := w2 * _ws + s * 2 + u
						if leg2 == _nl:
							for c in _nc:
								a[slot + c * _cs] = minf(a[slot + c * _cs], 1.0)
							continue
						var vl: PackedFloat32Array = v if leg2 == leg else _v[leg2]
						var cvl: PackedFloat32Array = cv if leg2 == leg else _cv[leg2]
						var site := _site[e]
						var camp := dusk_ok and site >= 0 and not (leg2 == leg and not excluded.is_empty() and excluded[site])
						var un := u2 if day_next else 0
						for c in _nc:
							var val: float
							if night:
								val = m
								for jj in m + 1:
									val += _binom[m][jj] * vl[_vi(e, fm, w2 + jj, c, s2, 0)]
							else:
								val = 1.0
								for jj in 2:
									val += _binom[1][jj] * vl[_vi(e, f1, w2 + jj, c, s2, un)]
							if camp:
								var pts := 1 if night else 0
								var cval := 1.0
								for jj in 2:
									cval += _binom[1][jj] * _camp_next(vl, cvl, site, e, f1, pts, w2 + jj, c, s2)
								val = minf(val, cval)
							if val < a[slot + c * _cs]:
								a[slot + c * _cs] = val
		if not any:  # boxed in: the turn is lost, waiting for the wind
			for c in _nc:
				for s in _ns:
					for u in 2:
						var un := u if day_next and not night else 0
						var val := 1.0
						for jj in 2:
							val += _binom[1][jj] * v[_vi(k, f1, w2 + jj, c, s, un)]
						a[w2 * _ws + c * _cs + s * 2 + u] = val
	var kb := k * _bs + f * _ps
	for w in 8:
		for c in _nc:
			for su in _cs:
				var best := BIG
				for n in c + 1:
					best = minf(best, a[((w + n) % 8) * _ws + (c - n) * _cs + su])
				var at := kb + w * _ws + c * _cs + su
				change = maxf(change, absf(v[at] - best))
				v[at] = best
	var site := _site[k]
	if site < 0 or (not excluded.is_empty() and excluded[site]):
		return change
	if not night and f < _D - _dusk:
		return change
	for pts in _cmax + 1:
		var pts1 := mini(pts + 1, _cmax) if night else pts
		for w in 8:
			for c in _nc:
				for s in _ns:
					var val := 1.0
					for jj in 2:
						val += _binom[1][jj] * _camp_next(v, cv, site, k, f1, pts1, w + jj, c, s)
					if night:
						val = minf(val, v[_vi(k, f, w, mini(c + pts, _nc - 1), s, 0)])
						val = minf(val, _trade_spin(v, k, f, pts, w, c, s))
					val = minf(val, BIG)
					var at := _ci(site, f, pts, w, c, s)
					change = maxf(change, absf(cv[at] - val))
					cv[at] = val
	return change


## Values for leg `leg` leaving out the sites in `used`: [sailing, camp].
func _pair(leg: int, used: Array[int]) -> Array:
	if used.is_empty():
		return [_v[leg], _cv[leg]]
	var key := "%d|%s" % [leg, used]
	if not _custom.has(key):
		if _custom.size() > 48:
			_custom.clear()  # ponytail: drop them all, as Solver does
		var excluded := PackedByteArray()
		excluded.resize(_board.campsites.size())
		for s in used:
			excluded[s] = 1
		var t0 := Time.get_ticks_msec()
		_custom[key] = _core.solve_excluding(leg, excluded) if _core else _solve_night(leg, excluded, [_v[leg], _cv[leg]])
		solve_ms += Time.get_ticks_msec() - t0
	return _custom[key]


func _values(leg: int, used: Array[int]) -> PackedFloat32Array:
	var u := used.duplicate()
	u.sort()
	return _pair(leg, u)[0]


## Expected turns to finish from the start of a turn at block b, in the
## current game's phase (_phase).
func value_at(vl: PackedFloat32Array, b: Vector2i, w: int, c: int, s: int, up: bool) -> float:
	return vl[_vi(b.y * _board.width + b.x, _phase, w, clampi(c, 0, _nc - 1), clampi(s, 0, _ns - 1), 1 if up and _phase < _D else 0)]


## The phase of game g's current round.
func _phase_of(g: RefCounted) -> int:
	return (g.round_no - 1) % _C


func choose(g: RefCounted) -> RefCounted:
	_phase = _phase_of(g)
	var i: int = g.current
	var p: RefCounted = g.players[i]
	if p.site >= 0 and g.is_night() and not g.must_pass():
		return _camp_turn(g, i)
	if p.hand.has("full_moon") and g.is_night() and not p.moonlit and not g.must_pass():
		# ponytail: played at the first night turn at sea, and the turn is
		# searched at full speed (moonlit set while choosing); the values
		# still count a reefed night after it
		p.moonlit = true
		var t: RefCounted = super.choose(g)
		p.moonlit = false
		t.cards.push_front({"card": "full_moon"})
		return t
	return super.choose(g)


## A camper's night turn: stay (naming the trade for daybreak) or leave
## (trading now, then a night turn from the site).
func _camp_turn(g: RefCounted, i: int) -> RefCounted:
	var p: RefCounted = g.players[i]
	var used: Array[int] = p.used_sites.duplicate()
	used.sort()
	var pair := _pair(p.leg, used)
	var k: int = p.pos.y * _board.width + p.pos.x
	var site: int = p.site
	var f := _phase
	var c := mini(p.wind_cards, _nc - 1)
	var s := mini(p.spinnakers, _ns - 1)
	var pts1 := mini(p.points + 1, _cmax)
	var stay := 1.0
	for jj in 2:
		stay += _binom[1][jj] * _camp_next(pair[0], pair[1], site, k, (f + 1) % _C, pts1, g.wind + jj, c, s)
	var t := Game.Turn.new()
	# trade at daybreak: whichever is worth more from the site then
	t.restock = "spinnaker" if _trade_spin(pair[0], k, 0, pts1, g.wind, c, s) < pair[0][_vi(k, 0, g.wind, mini(c + pts1, _nc - 1), s, 0)] else "cards"
	var best_leave := {"score": INF}
	var pts: int = 0 if p.soggy else p.points
	for trade: String in ["cards", "spinnaker"]:
		var tn := mini(pts / 2, _ns - 1 - s) if trade == "spinnaker" else 0
		var r := _search(g, i, p.pos, p.leg, g.wind, mini(p.wind_cards + pts - 2 * tn, _nc - 1), s + tn)
		if r.score < best_leave.score:
			best_leave = r
			best_leave.trade = trade
	if best_leave.score < stay - 0.05 and best_leave.heading >= 0:
		t.leave = true
		t.restock = best_leave.trade
		t.wind_cards = best_leave.n
		t.heading = best_leave.heading
		t.camp = best_leave.camp
	return t


## Best turn from block `from` on leg `leg` with the wind at w0 before cards,
## in the current phase, holding c cards and s spinnakers (default: the
## player's): {score, n, heading, raise, camp, restock, wind, from, leg}.
func _search(g: RefCounted, i: int, from: Vector2i, leg: int, w0: int, c0: int = -1, s0: int = -1) -> Dictionary:
	var p: RefCounted = g.players[i]
	var cards: int = p.wind_cards if c0 < 0 else c0
	var spins: int = p.spinnakers if s0 < 0 else s0
	var best := {"score": INF, "n": 0, "heading": -1, "raise": false, "camp": false, "restock": "cards", "wind": w0, "from": from, "leg": leg}
	var used: Array[int] = p.used_sites.duplicate()
	used.sort()
	var here := _pair(leg, used)
	var f := _phase
	var dark := f >= _D
	var night: bool = dark and not p.moonlit  # reefed: a moonlit boat sails as by day
	var f1 := (f + 1) % _C
	var m: int = 1 + _rests[f]
	var dusk_ok := dark or f >= _D - _dusk
	for n in mini(cards, 7) + 1:
		var w := (w0 + n) % 8
		var c: int = mini(cards - n, _nc - 1)
		var moved := false
		for h in 8:
			var off := Rules.off_wind(h, w)
			if off == 0:
				continue
			var can_raise: bool = not night and off >= 3 and spins > 0 and not p.spinnaker_up
			for raise: bool in [false, true] if can_raise else [false]:
				for camp: bool in [false, true] if dusk_ok else [false]:
					var path: Array[Vector2i] = g.move_path(i, h, w, raise, camp, from)
					if path.is_empty():
						continue
					moved = true
					var q: Vector2i = path[-1]
					var e: int = q.y * _board.width + q.x
					var leg2 := _leg_after(leg, from, path)
					var s: int = mini(spins - (1 if raise else 0), _ns - 1)
					var up: bool = not night and off >= 3 and (p.spinnaker_up or raise)
					var score := INF
					if leg2 == _nl:
						if camp:
							continue
						score = 1.0
					else:
						var pair: Array = here if leg2 == leg else [_v[leg2], _cv[leg2]]
						if not camp:
							score = float(m) if night else 1.0
							var mm := m if night else 1
							var ff := (f + mm) % _C
							for jj in mm + 1:
								score += _binom[mm][jj] * pair[0][_vi(e, ff, w + jj, c, s, 1 if up and ff < _D else 0)]
						else:
							var site: int = g.site_at(q)
							if site < 0 or (leg2 == leg and not g.can_camp(i, site)):
								continue
							score = 1.0
							for jj in 2:
								score += _binom[1][jj] * _camp_next(pair[0], pair[1], site, e, f1, 1 if dark else 0, w + jj, c, s)
					score += rng.randf() * noise - _luck(g, path)
					if score < best.score:
						best = {"score": score, "n": n, "heading": h, "raise": raise, "camp": camp, "restock": "cards", "wind": w, "from": from, "leg": leg}
		if not moved:
			var k: int = from.y * _board.width + from.x
			var score := 1.0 + rng.randf() * noise
			for jj in 2:
				score += _binom[1][jj] * here[0][_vi(k, f1, w + jj, c, mini(spins, _ns - 1), 1 if p.spinnaker_up and f1 < _D and not night else 0)]
			if score < best.score:
				best = {"score": score, "n": n, "heading": -1, "raise": false, "camp": false, "restock": "cards", "wind": w, "from": from, "leg": leg}
	return best
