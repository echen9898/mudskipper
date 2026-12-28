extends RefCounted
## A computer player for rollouts. Scores every choice this turn (wind cards,
## heading, spinnaker, camp) by energy-aware distance fields precomputed for
## each of the 8 winds; plays held cards by rule.
##
## A field gives the turns to finish from every (block, energy) state under a
## fixed wind. Moves cost energy by point of sail; camping at a site is a move
## costing 1 turn (the night) that refills by exposure; at 0 energy the only
## move is the drift (adrift rule) or a tired move, 1 block shorter (v0). So
## when to camp, and whether running dry pays, come out of the search instead
## of hand-tuned weights.
##
## ponytail: one-turn greedy over fixed-wind fields, no boats, spinnakers,
## Ripped sail or rivals in them. Give it lookahead when its play is what the
## rollouts are measuring.

const Rules := preload("res://core/rules.gd")
const Game := preload("res://core/game.gd")
const FAR := 999

## per upgrade count, per leg, per wind: turns to finish from a state while on
## that leg (_idx), with no campsite used on the leg yet. Chained, so fields
## compare: a state's value counts the legs, and the upgrades from nights at
## camp, after it.
##
## A campsite serves a boat once per leg (context section 21), but the
## sites used can't all be in a field's state. So a field leaves out the
## sites the boat has really used on its leg (_custom_fields, rebuilt as
## that set grows) and, after a camp, makes the boat sail on before it can
## camp again (`moveon`).
## ponytail: a field can still plan to sail away from a site and come back
## to camp there again. That costs 2 turns or more, about what the next
## site costs at campsite spacing 4, and the bot replans after every real
## camp. If bots hover round a site again, add the last site to the state.
var to_dest: Array[Array] = []
## per upgrade count, per leg, per wind, per state: turns to finish if the
## boat must sail (not camp) first; what a camp leads into
var moveon: Array[Array] = []
## per upgrade count, per leg: to_dest averaged over the 8 winds, for states
## the current wind can't finish from (a headwind trap): the bot then plays
## for the shift
var mean_dest: Array[Array] = []
## weight on rivals when choosing the wind: each turn of the card also scores
## spite x (turns it saves the rivals, summed). 0 = plays only for itself
var spite := 0.0
var noise := 0.05  # random score jitter, so games differ; below the tiebreak
var rng := RandomNumberGenerator.new()  # reseed per game; the fields depend only on board and rules
var _board: RefCounted
var _cfg: RefCounted
var _E := 1  # energy levels per block: max_energy + 1, or 1 if moves cost none
var _T := 1  # moves-before-dark levels: night_every, or 1 with nightfall off
var _U := 1  # upgrade counts: 0 .. upgrades
var _night := false
var _t0 := 1  # moves before dark of the turn being chosen (1 with nightfall off)
var _prof := 0  # upgrades of the boat being chosen for
var _centres: Array[Vector2] = []  # per leg: the middle of its area, for tiebreaks
var _rest: Array[float] = []  # per leg: straight-line length of the legs after it
var _leg0 := 0  # leg of the boat being chosen for
var _used0: Array[int] = []  # its used campsites, sorted (Game.Player.used_sites)
var _custom := {}  # "u|leg|used sites" -> [8 fields, mean, 8 moveon]: to_dest leaving out used sites


func _init(board: RefCounted, rules: RefCounted, seed_value: int) -> void:
	_board = board
	_cfg = rules
	_E = rules.max_energy + 1 if rules.energy_cost.max() > 0 else 1
	_night = rules.night_every > 0
	_T = rules.night_every if _night else 1
	_U = rules.upgrades + 1
	rng.seed = seed_value
	for leg in board.legs.size():
		var area: Array = board.legs[leg]
		var c := Vector2(board.gate_mark(leg))  # a gate leg: its mark
		if not area.is_empty():
			c = Vector2.ZERO
			for d: Vector2i in area:
				c += Vector2(d) / area.size()
		_centres.append(c)
	_rest.resize(_centres.size())
	for leg in range(_centres.size() - 2, -1, -1):
		_rest[leg] = _rest[leg + 1] + _centres[leg].distance_to(_centres[leg + 1])
	for u in _U:
		var per_leg: Array[Array] = []
		var per_leg_mo: Array[Array] = []
		for leg in board.legs.size():
			per_leg.append([])
			per_leg_mo.append([])
		to_dest.append(per_leg)
		moveon.append(per_leg_mo)
	for w in 8:
		for u in range(_U - 1, -1, -1):
			var ed := _edges(w, u)
			var u_next := mini(u + 1, _U - 1)
			for leg in range(board.legs.size() - 1, -1, -1):
				var up: PackedInt32Array = moveon[u_next][leg][w] if u_next != u else PackedInt32Array()
				var r := _solve(ed, w, u, leg, [], up)
				to_dest[u][leg].append(r[0])
				moveon[u][leg].append(r[1])
	for u in _U:
		var m_dest: Array[PackedFloat32Array] = []
		for leg in board.legs.size():
			m_dest.append(_mean(to_dest[u][leg]))
		mean_dest.append(m_dest)


## The 8 wind fields averaged per state.
static func _mean(fields: Array) -> PackedFloat32Array:
	var m := PackedFloat32Array()
	m.resize(fields[0].size())
	for f: PackedInt32Array in fields:
		for k in f.size():
			m[k] += f[k] / 8.0
	return m


## State index of block index k, energy e, t moves before dark (1.._T).
func _idx(k: int, e: int, t: int) -> int:
	return (k * _E + e) * _T + t - 1


## Every move in wind w with u upgrades, as edges between (block, energy,
## moves before dark) states, and their reverse adjacency for _solve().
func _edges(w: int, u: int) -> Dictionary:
	var b := _board
	var cfg := _cfg
	var E := _E
	var T := _T
	var top := E - 1
	var nb: int = b.width * b.height
	var n := nb * E * T
	var last: int = b.legs.size() - 1
	var drift_on: bool = cfg.drift_energy > 0 and E > 1
	var u_next := mini(u + 1, _U - 1)
	var bonus: Array[int] = [0, 0, 0, 0, 0]
	for k in u:
		bonus[cfg.upgrade_order[k]] = cfg.upgrade_blocks
	var gains := {}  # block index -> energy a daytime camp there gives in this wind
	for s: RefCounted in b.campsites:
		gains[s.pos.y * b.width + s.pos.x] = Game.gain_at(cfg, s.land_dir, w) if E > 1 else 0
	var downwind := PackedInt32Array()  # per block: where a drift ends (itself if blocked)
	downwind.resize(nb)
	for k in nb:
		var at := Vector2i(k % b.width, k / b.width)
		downwind[k] = k
		if b.can_leave(at):
			var dr := Rules.walk(b, at, (w + 4) % 8, 1)
			if not dr.is_empty():
				downwind[k] = dr[0].y * b.width + dr[0].x
	# every move as an edge between states, with the legs its path passes;
	# e_up marks edges into the u + 1 fields (a night at camp)
	var e_from := PackedInt32Array()
	var e_to := PackedInt32Array()
	var e_legs := PackedInt32Array()
	var e_up := PackedByteArray()
	var e_w := PackedByteArray()  # turns the edge costs: 1, plus turns lost after a night at sea
	var e_site := PackedInt32Array()  # block index of the campsite a camp edge uses; -1 if not a camp
	for y in b.height:
		for x in b.width:
			var at := Vector2i(x, y)
			if not b.can_leave(at):
				continue
			var k: int = y * b.width + x
			var sails: Array[PackedInt32Array] = []  # [end, legs, cost, tired end, tired legs]; end -1 if illegal
			for h in 8:
				var off := Rules.off_wind(h, w)
				if Rules.BLOCKS[off] == 0:
					continue
				var steps: int = Rules.BLOCKS[off] + bonus[off]
				var m := _end(at, Rules.walk(b, at, h, steps))
				m.append(cfg.energy_cost[off])
				m.append_array(_end(at, Rules.walk(b, at, h, maxi(steps - 1, 1))))
				sails.append(m)
			var drift := _end(at, Rules.walk(b, at, (w + 4) % 8, 1))
			if drift[0] < 0:  # land or the board edge downwind: the boat stays put
				drift = PackedInt32Array([k, 0])
			var site := gains.has(k)
			for e in E:
				# this turn's moves as [end block, energy after, legs passed]
				var moves: Array[PackedInt32Array] = []
				if e == 0 and drift_on:
					moves.append(PackedInt32Array([drift[0], mini(top, cfg.drift_energy), drift[1]]))
				else:
					var j := 3 if e == 0 and E > 1 else 0  # out of energy (drift off): the tired move
					for m in sails:
						if m[j] >= 0:
							moves.append(PackedInt32Array([m[j], maxi(0, e - m[2]), m[j + 1]]))
				for t in range(1, T + 1):
					var s: int = _idx(k, e, t)
					var all := moves.duplicate()
					if _night and site and t <= cfg.dusk and not (e == 0 and drift_on):
						all.append(PackedInt32Array([k, e, 0]))  # camp at dusk: wait a turn
					for m in all:
						e_from.append(s)
						e_legs.append(m[2])
						e_site.append(-1)
						if not _night:
							e_to.append(_idx(m[0], m[1], 1))
							e_up.append(0)
							e_w.append(1)
						elif t > 1:
							e_to.append(_idx(m[0], m[1], t - 1))
							e_up.append(0)
							e_w.append(1)
						else:
							if gains.has(m[0]):  # night falls on a campsite: full, maybe upgraded
								e_to.append(_idx(m[0], top, T))
								e_up.append(1 if u_next != u else 0)
								e_w.append(1)
								e_site[-1] = m[0]
								# ponytail: also offered as a night at sea, for a used
								# site; a free site always sleeps in the engine, but
								# the camp edge beats this one whenever it is better
								e_from.append(s)
								e_legs.append(m[2])
								e_site.append(-1)
							# a night at sea
							# ponytail: the lost turns count as time only; the day
							# they eat into isn't shortened. Fine while sea_skip is small
							e_to.append(_idx(downwind[m[0]], m[1], T))
							e_up.append(0)
							e_w.append(1 + cfg.sea_skip)
					# a daytime camp: the night is a turn; refills, maybe upgrades
					if not _night and site and (u_next != u or (e < top and gains[k] > 0)):
						e_from.append(s)
						e_to.append(_idx(k, mini(top, e + gains[k]), 1))
						e_legs.append(0)
						e_up.append(1 if u_next != u else 0)
						e_w.append(1)
						e_site.append(k)
	# reverse adjacency in compressed rows, leaving out moves that finish (a
	# move through the finish ends the race there) and camps (seeds in _solve)
	var fin := 1 << last
	var start := PackedInt32Array()
	start.resize(n + 1)
	for j in e_from.size():
		if not e_legs[j] & fin and e_site[j] < 0:
			start[e_to[j] + 1] += 1
	for k in n:
		start[k + 1] += start[k]
	var rev := PackedInt32Array()
	rev.resize(start[n])
	var rev_w := PackedByteArray()
	rev_w.resize(start[n])
	var fill := start.duplicate()
	for j in e_from.size():
		if not e_legs[j] & fin and e_site[j] < 0:
			rev[fill[e_to[j]]] = e_from[j]
			rev_w[fill[e_to[j]]] = e_w[j]
			fill[e_to[j]] += 1
	return {"from": e_from, "to": e_to, "legs": e_legs, "up": e_up, "w": e_w, "site": e_site, "start": start, "rev": rev, "rev_w": rev_w, "n": n}


## The to_dest field of _edges() ed (wind w, u upgrades) for leg `leg`,
## camping only at sites whose block index is not in `excluded`, and its
## moveon. A camp leads into `up_moveon`, the moveon of the u + 1 field
## (same leg and exclusions); empty when u is the top count, where a camp
## (for energy only) leads back into this field. The next leg's to_dest
## fields must already exist.
##
## Returns:
##	[field, moveon].
func _solve(ed: Dictionary, w: int, u: int, leg: int, excluded: Array, up_moveon: PackedInt32Array) -> Array:
	var last: int = _board.legs.size() - 1
	var e_from: PackedInt32Array = ed.from
	var e_to: PackedInt32Array = ed.to
	var e_legs: PackedInt32Array = ed.legs
	var e_up: PackedByteArray = ed.up
	var e_w: PackedByteArray = ed.w
	var e_site: PackedInt32Array = ed.site
	var f := PackedInt32Array()
	f.resize(ed.n)
	f.fill(FAR)
	var bit := 1 << leg
	var u_next := mini(u + 1, _U - 1)
	var own: Array[int] = []  # camps leading back into this field's own moveon
	for j in e_from.size():
		var rest := FAR
		var tu := u_next if e_up[j] else u
		if e_legs[j] & bit:  # reaches the next leg, where every site is free again
			rest = 0 if leg == last else to_dest[tu][leg + 1][w][e_to[j]]
		elif e_site[j] >= 0 and not excluded.has(e_site[j]):
			if up_moveon.is_empty():
				own.append(j)
			else:
				rest = up_moveon[e_to[j]]
		if rest < FAR:
			f[e_from[j]] = mini(f[e_from[j]], e_w[j] + rest)
	_relax(f, ed.start, ed.rev, ed.rev_w)
	var mo := _moveon(ed, f, w, u, leg)
	if not own.is_empty():
		# ponytail: one more pass, not a fixed point; a refill camp's value
		# feeds back into itself only through later camps, worth little
		for j in own:
			if mo[e_to[j]] < FAR:
				f[e_from[j]] = mini(f[e_from[j]], e_w[j] + mo[e_to[j]])
		_relax(f, ed.start, ed.rev, ed.rev_w)
		mo = _moveon(ed, f, w, u, leg)
	return [f, mo]


## Per state of field f (wind w, u upgrades, leg `leg`): turns to finish if
## the boat's next turn is a move, not a camp.
func _moveon(ed: Dictionary, f: PackedInt32Array, w: int, u: int, leg: int) -> PackedInt32Array:
	var last: int = _board.legs.size() - 1
	var e_from: PackedInt32Array = ed.from
	var e_to: PackedInt32Array = ed.to
	var e_legs: PackedInt32Array = ed.legs
	var e_w: PackedByteArray = ed.w
	var e_site: PackedInt32Array = ed.site
	var bit := 1 << leg
	var mo := PackedInt32Array()
	mo.resize(ed.n)
	mo.fill(FAR)
	for j in e_from.size():
		if e_site[j] >= 0:
			continue
		var rest: int = f[e_to[j]]
		if e_legs[j] & bit:
			rest = 0 if leg == last else to_dest[u][leg + 1][w][e_to[j]]
		if rest < FAR:
			mo[e_from[j]] = mini(mo[e_from[j]], e_w[j] + rest)
	return mo


## [8 wind fields, their mean, 8 moveon]: to_dest for u upgrades on leg
## `leg`, leaving out the campsites (indices into board.campsites, sorted)
## already used there. Built on first use and kept, across games too.
func _custom_fields(u: int, leg: int, used: Array[int]) -> Array:
	if used.is_empty():
		return [to_dest[u][leg], mean_dest[u][leg], moveon[u][leg]]
	var key := "%d|%d|%s" % [u, leg, used]
	if not _custom.has(key):
		var excluded: Array[int] = []
		for s in used:
			var at: Vector2i = _board.campsites[s].pos
			excluded.append(at.y * _board.width + at.x)
		var u_next := mini(u + 1, _U - 1)
		var up: Array = _custom_fields(u_next, leg, used)[2] if u_next != u else []
		var fields: Array[PackedInt32Array] = []
		var mos: Array[PackedInt32Array] = []
		for w in 8:
			var r := _solve(_edges(w, u), w, u, leg, excluded, up[w] if u_next != u else PackedInt32Array())
			fields.append(r[0])
			mos.append(r[1])
		_custom[key] = [fields, _mean(fields), mos]
	return _custom[key]


## [end block index, bits of the legs completed] of a move's path from at, or
## [-1, 0] if the move is illegal.
func _end(at: Vector2i, path: Array[Vector2i]) -> PackedInt32Array:
	if path.is_empty():
		return PackedInt32Array([-1, 0])
	var bits := 0
	var p := at
	for q in path:
		for leg in _board.legs.size():
			if _board.reaches(leg, p, q):
				bits |= 1 << leg
		p = q
	return PackedInt32Array([path[-1].y * _board.width + path[-1].x, bits])


## Spreads field f back along the reverse edges (rev[start[k]..start[k+1]]
## lead into state k, costing rev_w turns), from the states that already have
## values: a breadth-first search with a bucket per value.
static func _relax(f: PackedInt32Array, start: PackedInt32Array, rev: PackedInt32Array, rev_w: PackedByteArray) -> void:
	var buckets: Array[PackedInt32Array] = []
	for k in f.size():
		if f[k] < FAR:
			while buckets.size() <= f[k]:
				buckets.append(PackedInt32Array())
			buckets[f[k]].append(k)
	var d := 0
	while d < buckets.size():
		var here := buckets[d]
		for k in here:
			if f[k] != d:
				continue  # reached sooner from another seed
			for r in range(start[k], start[k + 1]):
				var p := rev[r]
				var v := d + rev_w[r]
				if f[p] > v:
					f[p] = v
					while buckets.size() <= v:
						buckets.append(PackedInt32Array())
					buckets[v].append(p)
		d += 1


## The bot's turn for the game's current player.
func choose(g: RefCounted) -> RefCounted:
	var t := Game.Turn.new()
	if g.must_pass():
		return t
	var i: int = g.current
	var p: RefCounted = g.players[i]
	_context(g, p)
	var from: Vector2i = p.pos
	var w0: int = g.wind
	var leg: int = p.leg
	var mine := _d(leg, w0, from, p.energy)
	if p.hand.has("lobsterman"):
		var tow := _best_tow(g, i, from, w0)
		if not tow.is_empty() and tow.d <= mine - 2:
			t.cards.append({"card": "lobsterman", "heading": tow.heading, "blocks": tow.blocks})
			from = tow.q
			leg = tow.leg
	if p.hand.has("fog"):
		var moves := {}
		for j in g.players.size():
			var q0: RefCounted = g.players[j]
			if j == i or q0.place > 0 or q0.site >= 0:
				continue
			# ponytail: judged with the chooser's upgrades, as before this rule
			var was := _as(q0)
			if _d(q0.leg, w0, q0.pos, q0.energy) > mine + 2:
				_as_was(was)
				continue
			var worst := -1
			var far := -1
			for h in g.legal_headings(j, w0):
				var q: Vector2i = g.move_path(j, h, w0, false)[-1]
				if _d(q0.leg, w0, q, q0.energy) > far:
					far = _d(q0.leg, w0, q, q0.energy)
					worst = h
			_as_was(was)
			if worst >= 0:
				moves[j] = worst
		if not moves.is_empty():
			t.cards.append({"card": "fog", "moves": moves})
	var best := _search(g, i, from, leg, w0, p.energy)
	if p.hand.has("noreaster"):
		var ne := _search(g, i, from, leg, Game.NE, p.energy - 1)
		if ne.score < best.score - 2:
			t.cards.append({"card": "noreaster"})
			best = ne
	var rowed: int = p.energy - g.cfg.oars_cost
	if p.hand.has("oars") and rowed >= 0 and best.score >= _d(leg, best.wind, from, p.energy):
		var row := -1
		var row_d := _d(leg, best.wind, from, p.energy)
		for h in 8:
			var q: Vector2i = from + Rules.DIRS[h]
			if _board.is_open(q) and not g.boats(i).has(q) and _d(leg, w0, q, rowed) < row_d:
				row_d = _d(leg, w0, q, rowed)
				row = h
		if row >= 0:
			t.cards.append({"card": "oars", "heading": row})
			return t
	t.wind_cards = best.n
	t.heading = best.heading
	t.spinnaker = best.raise
	t.camp = best.camp
	return t


## A plain turn with no cards or camping, for when choose()'s turn is refused
## (a card drawn mid-turn changed things).
func fallback(g: RefCounted) -> RefCounted:
	var t := Game.Turn.new()
	var legal: Array[int] = g.legal_headings(g.current, g.wind)
	var best := INF
	var p: RefCounted = g.players[g.current]
	_context(g, p)
	for h in legal:
		var path: Array[Vector2i] = g.move_path(g.current, h, g.wind, false)
		var d := _d_after(p.leg, g.wind, p.pos, path, p.energy)
		if d < best:
			best = d
			t.heading = h
	return t


## Sets the moves before dark, upgrades, leg and used campsites the lookups
## default to.
func _context(g: RefCounted, p: RefCounted) -> void:
	_t0 = g.rounds_to_dark() if _night else 1
	_prof = mini(Game.upgraded(p), _U - 1)
	_as(p)


## Points the used-campsite lookups at player p (its leg and used sites);
## returns the previous [leg, used sites], to put back with _as_was().
func _as(p: RefCounted) -> Array:
	var was := [_leg0, _used0]
	_leg0 = p.leg
	_used0 = p.used_sites.duplicate()
	_used0.sort()
	return was


func _as_was(was: Array) -> void:
	_leg0 = was[0]
	_used0 = was[1]


func _search(g: RefCounted, i: int, from: Vector2i, leg0: int, w0: int, energy: int) -> Dictionary:
	var p: RefCounted = g.players[i]
	var cfg: RefCounted = g.cfg
	energy = maxi(0, energy)
	var adrift: bool = energy == 0 and cfg.drift_energy > 0 and _E > 1
	var dusk: bool = _night and _t0 <= cfg.dusk  # camping allowed this turn
	var best := {"score": INF, "n": 0, "heading": -1, "raise": false, "camp": false, "wind": w0}
	var base := _rivals(g, i, w0)
	for n in mini(p.wind_cards, 7) + 1:
		var w := (w0 + n) % 8
		var harm := 0.0 if spite == 0.0 or n == 0 else spite * (base - _rivals(g, i, w))
		var heads: Array = [-1] if adrift else range(8)
		if not adrift and dusk and g.site_at(from) >= 0:
			heads.append(-1)  # camp in place
		for h: int in heads:
			var in_place := h == -1 and not adrift
			var off := 0 if h == -1 else Rules.off_wind(h, w)
			var raises := [false, true] if not adrift and off >= 3 and p.spinnakers > 0 and not p.spinnaker_up else [false]
			for raise: bool in raises:
				for camp: bool in [true] if in_place else [false, true]:
					var path: Array[Vector2i] = []
					var e: int = energy
					if in_place:
						pass
					elif adrift:
						path = g.drift_path(i, w, from)
						e = cfg.drift_energy
					else:
						path = g.move_path(i, h, w, raise, camp, from)
						if path.is_empty():
							continue
						e = maxi(0, energy - cfg.energy_cost[off])
					var q: Vector2i = from if path.is_empty() else path[-1]
					var leg := _leg_after(leg0, from, path)
					var done: bool = leg == _board.legs.size()
					leg = mini(leg, _board.legs.size() - 1)
					var score: float
					if camp:
						var s: int = g.site_at(q)
						var host := false
						for j in g.players.size():
							host = host or (j != i and g.players[j].place == 0 and g.players[j].site == s)
						var used: bool = leg == leg0 and not g.can_camp(i, s)
						if s < 0 or used or (host and p.wind_cards - n < cfg.raft_fee) or (_night and not dusk):
							continue
						if _night:  # waits out the turns to dark, then wakes full
							score = _t0 - 1 + _value(leg, w, q, _E - 1, _T, mini(_prof + 1, _U - 1), true)
						else:  # the night is a turn; the camp's state then sails on
							score = 1.0 + _value(leg, w, q, mini(_E - 1, e + g.camp_gain(s, w)), 1, mini(_prof + 1, _U - 1), true)
						score += 2.0 if host else 0.0
					else:
						score = _after(g, i, leg, w, q, e)
					# tiebreak by straight-line distance, larger than the noise, so
					# plateaus in the fields don't leave the bot wandering
					score += 0.1 * (Vector2(q).distance_to(_centres[leg]) + _rest[leg])
					if done:
						score = -1000.0
					score += n * 0.8 + harm + (0.3 if raise else 0.0) + rng.randf() * noise
					if score < best.score:
						best = {"score": score, "n": n, "heading": h, "raise": raise, "camp": camp, "wind": w}
	return best


## Sum of the racing rivals' turns to finish in wind w, each capped so one
## boat in a headwind trap doesn't swamp the rest.
func _rivals(g: RefCounted, i: int, w: int) -> float:
	var total := 0.0
	for j in g.players.size():
		var q: RefCounted = g.players[j]
		if j != i and q.place == 0:
			var was := _as(q)
			total += minf(_value(q.leg, w, q.pos, q.energy, -1, mini(Game.upgraded(q), _U - 1)), 60.0)
			_as_was(was)
	return total


func _best_tow(g: RefCounted, i: int, from: Vector2i, w: int) -> Dictionary:
	var out := {}
	var p: RefCounted = g.players[i]
	var best := _d(p.leg, w, from, p.energy)
	for h in 8:
		for n in range(1, g.cfg.tow_blocks + 1):
			var path := Rules.walk(_board, from, h, n, g.boats(i))
			if not path.is_empty() and _d_after(p.leg, w, from, path, p.energy) < best:
				best = _d_after(p.leg, w, from, path, p.energy)
				out = {"heading": h, "blocks": n, "q": path[-1], "d": best, "leg": mini(_leg_after(p.leg, from, path), _board.legs.size() - 1)}
	return out


## State index of block b, energy e, t moves before dark (-1: this turn's).
func _at(b: Vector2i, e: int, t: int) -> int:
	return _idx(b.y * _board.width + b.x, clampi(e, 0, _E - 1), clampi(_t0 if t < 0 else t, 1, _T))


## [8 wind fields, mean, 8 moveon] for leg `leg` and u upgrades, leaving out
## the used campsites on their leg (_as).
func _lookup(leg: int, u: int) -> Array:
	if leg == _leg0:
		return _custom_fields(u, leg, _used0)
	return [to_dest[u][leg], mean_dest[u][leg], moveon[u][leg]]


## Turns to finish from block b with energy e while on leg `leg`, t moves
## before dark and u upgrades (-1: the turn being chosen's); with `camped`,
## from a camp just made, so the next turn must sail on.
func _d(leg: int, w: int, b: Vector2i, e: int, t: int = -1, u: int = -1, camped: bool = false) -> int:
	return _lookup(leg, _prof if u < 0 else u)[2 if camped else 0][w][_at(b, e, t)]


## The search's score of a state: turns to finish in wind w, or, if w can't
## finish from it, FAR plus the average over all winds, so the bot still
## prefers rest and position while it waits for a shift.
func _value(leg: int, w: int, b: Vector2i, e: int, t: int = -1, u: int = -1, camped: bool = false) -> float:
	var d := _d(leg, w, b, e, t, u, camped)
	if d < FAR:
		return d
	return FAR + _lookup(leg, _prof if u < 0 else u)[1][_at(b, e, t)] + (1.0 if camped else 0.0)


## _value() of where this turn's move leaves player i: block q, energy e.
## If night falls after it, the night is played out (as the fields do): a
## campsite sleeps, refilled and maybe upgraded; elsewhere it drifts.
func _after(g: RefCounted, i: int, leg: int, w: int, q: Vector2i, e: int) -> float:
	if not _night:
		return _value(leg, w, q, e, 1)
	if _t0 > 1:
		return _value(leg, w, q, e, _t0 - 1)
	var s: int = g.site_at(q)
	if s >= 0 and (leg != _leg0 or g.can_camp(i, s)):
		return _value(leg, w, q, _E - 1, _T, mini(_prof + 1, _U - 1), true)
	var drift: Array[Vector2i] = g.drift_path(i, w, q)
	return _cfg.sea_skip + _value(leg, w, q if drift.is_empty() else drift[0], e, _T)


## Turns to finish after moving along path from block `from` on leg `leg`, with energy e
## after the move: 0 if it finishes.
func _d_after(leg: int, w: int, from: Vector2i, path: Array[Vector2i], e: int) -> int:
	var after := _leg_after(leg, from, path)
	return 0 if after == _board.legs.size() else _d(after, w, path[-1], e)


## The leg a boat is on after moving along path from block `from`, as the
## engine counts it (Board.leg_after); legs.size() if the move finishes.
func _leg_after(leg: int, from: Vector2i, path: Array[Vector2i]) -> int:
	return _board.leg_after(leg, from, path)
