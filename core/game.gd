extends RefCounted
## Version 0 rules engine: the 1961 game (context/context.md section 3) as
## changed in session 3. A route of legs from the start, energy by point of sail,
## marked campsites with shore exposure, raft up, and the Sailors' Luck deck.
## Pure logic over a board; no nodes, no drawing.
##
## One call to play(turn) is one turn for the current player. Everything a
## turn can choose is in a Turn. An illegal turn is refused with a reason and
## leaves the game exactly as it was.
##
## A turn, in order:
##	1. A turn is lost if the player is at camp, in a Lobster pot, or blanketed
##	   (an opponent's boat in the block directly upwind).
##	2. Play held Sailors' Luck cards.
##	3. Spend wind cards: each turns the shared wind 45 degrees clockwise.
##	4. Move in full on a legal heading (or row, with Out the oars). Passing an
##	   anchor draws a card; reaching the boat's next route area moves it on to
##	   the next leg, and reaching the last one finishes.
##	5. Optionally make camp, if the move ended on a campsite.

const Rules := preload("res://core/rules.gd")
## cards kept in hand and played on a later turn; the rest act when drawn
const HELD: Array[String] = ["lobsterman", "fog", "oars", "noreaster", "loons", "full_moon"]
const NE := 1


class Player:
	var pos: Vector2i
	var energy: int
	var wind_cards: int
	var spinnakers: int
	var spinnaker_up := false
	var hand: Array[String] = []
	var skip := 0  # turns still to miss (Lobster pot)
	var site := -1  # campsite index while camped
	var nights := 0  # turns still to miss at camp
	var refill := 0  # energy gained on waking
	var ripped := false  # Ripped sail: -1 block per move until the next camp
	var damp := false  # Damp sleeping bag: the next camp costs a night or half its refill (no restock under restock rules)
	var ripped_left := 0  # moves until a Ripped sail mends itself (cfg.ripped_moves)
	var moonlit := false  # Full moon played: full speed at night until morning
	var points := 0  # night rule: camp points earned at the current camp
	var soggy := false  # night rule: this camp was made in a damp sleeping bag, so it earns nothing
	var trade := "cards"  # night rule: how points are traded: "cards", or "spinnaker" (as many as allowed, the rest cards)
	var rest := 0  # night rule: turns still to rest after a reefed move
	var camped_tonight := false  # night rule: camped at some point this night
	var place := 0  # finishing place; 0 while racing
	var leg := 0  # index into board.legs of the area to reach next
	var used_sites: Array[int] = []  # campsites camped at on this leg: closed to this boat until the next leg
	var bonus: Array[int] = [0, 0, 0, 0, 0]  # upgrade blocks by point of sail, indexed like Rules.BLOCKS
	## decisions in order, for rollout timing: {round, leg, kind, n}; kind is
	## "wind" (n cards spent), "spinnaker" (raised) or "camp_cards" /
	## "camp_spinnaker" (the restock; "camp" without restock rules)
	var timeline: Array[Dictionary] = []
	var finish_round := 0  # round the boat finished in; 0 while racing
	var stats := {"turns": 0, "camps": 0, "tired_moves": 0, "cards": 0, "wind_spent": 0, "blanketed": 0, "lost_moves": 0, "drifts": 0, "nights_at_sea": 0, "rafts": 0, "points": 0, "spins_traded": 0}

	func copy() -> Player:
		var c := Player.new()
		for prop in get_property_list():
			if prop.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
				var v: Variant = get(prop.name)
				c.set(prop.name, v.duplicate(true) if v is Array or v is Dictionary else v)
		return c


class Turn:
	## held cards to play first, in order. Each is {"card": id} plus:
	## lobsterman {"heading", "blocks"}; fog {"moves": {player index: heading}};
	## oars {"heading", "blocks" (default 1)} (the row is this turn's move, or
	## comes before it with cfg.oars_then_sail); noreaster, loons (an
	## extra turn after this one), full_moon: nothing
	var cards: Array[Dictionary] = []
	var wind_cards := 0
	var heading := -1  # -1 only when no heading is legal; ignored when adrift
	var spinnaker := false  # raise one for this move (broad reach or run)
	var camp := false  # make camp; the move must end on a campsite
	var damp_night := false  # with a damp sleeping bag: an extra night (true) or half refill
	var restock := "cards"  # with cfg.restock, what a camp restocks: "cards" or "spinnaker"; under the night rule, how its points are traded
	var leave := false  # night rule: break camp (trading the points) and sail on, reefed


var board: RefCounted
var cfg: RefCounted
var players: Array[Player] = []
var wind: int
var current := 0
var first := 0  # who moves first this round (moves on each day with cfg.rotate_first)
var round_no := 1
var finished := 0
var deck: Array[String] = []
var discard: Array[String] = []
var events: Array[String] = []  # one line per event, for rollouts
var card_counts := {}  # card -> times drawn
var track := 0  # weather track; the wind shifts when it reaches cfg.shift_track
var next_shift := 0  # the coming shift in 45-degree steps, + clockwise; public
var _bag: Array[int] = []
var _rng := RandomNumberGenerator.new()
var _rowed := false
var _extra := false  # Up with the loons played: the same player goes again


func _init(board_: RefCounted, cfg_: RefCounted, n_players: int) -> void:
	board = board_
	cfg = cfg_
	wind = cfg.start_wind
	_rng.seed = cfg.seed_value
	for card: String in cfg.deck:
		for k in cfg.deck[card]:
			deck.append(card)
	_shuffle(deck)
	if cfg.shift_track > 0:
		_draw_shift()
	var starts: Array[Vector2i] = board.start_blocks.duplicate()
	assert(starts.size() >= n_players, "board has %d start blocks for %d players" % [starts.size(), n_players])
	var slots: Array[int] = []
	for i in n_players:
		slots.append(i * starts.size() / n_players)
	if cfg.random_grid:
		slots.clear()
		for k in starts.size():
			slots.append(k)
		for k in range(slots.size() - 1, 0, -1):
			var j := _rng.randi_range(0, k)
			var t := slots[k]
			slots[k] = slots[j]
			slots[j] = t
	for i in n_players:
		var p := Player.new()
		p.pos = starts[slots[i]]
		p.energy = cfg.max_energy
		p.wind_cards = cfg.wind_cards
		p.spinnakers = cfg.spinnakers
		players.append(p)


func is_over() -> bool:
	return finished == players.size() or round_no > cfg.max_rounds


## True if the current player's turn is lost whatever they choose: at camp,
## in a Lobster pot, blanketed, or already at the finish.
func must_pass() -> bool:
	var p := players[current]
	var at_finish: bool = p.leg == board.legs.size() - 1 and board.legs[p.leg].has(p.pos)
	if night_on() and p.site >= 0:
		return not is_night()  # at night a camper chooses to stay or leave
	return p.skip > 0 or p.nights > 0 or blanketed(current) or at_finish or (cfg.night_every > 0 and p.site >= 0) or (night_on() and p.rest > 0 and is_night())


## True if the night rule (day and night rounds) is on.
func night_on() -> bool:
	return cfg.day_rounds > 0 and cfg.night_rounds > 0


## True if round r (default: this one) is a night round.
func is_night(r: int = -1) -> bool:
	if not night_on():
		return false
	return ((round_no if r < 0 else r) - 1) % (cfg.day_rounds + cfg.night_rounds) >= cfg.day_rounds


## Rounds left before dark, this one included (1 = night falls after this
## round); 0 if nightfall is off.
func rounds_to_dark() -> int:
	if night_on():
		return 0 if is_night() else cfg.day_rounds - (round_no - 1) % (cfg.day_rounds + cfg.night_rounds)
	if cfg.night_every <= 0:
		return 0
	return cfg.night_every - (round_no - 1) % cfg.night_every


## True if an opponent's boat, sailing (not camped), is in the block directly
## upwind of player i.
func blanketed(i: int) -> bool:
	var up: Vector2i = players[i].pos + Rules.DIRS[wind]
	for j in players.size():
		if j != i and _sailing(j) and players[j].pos == up:
			return true
	return false


## Blocks player i moves on this heading in wind w, after the spinnaker and the
## penalties: out of energy and Ripped sail each take 1, down to 1 at least.
func blocks(i: int, heading: int, w: int, raise: bool) -> int:
	var p := players[i]
	var off := Rules.off_wind(heading, w)
	if off == 0:
		return 0
	if is_night() and not p.moonlit:
		return 1  # reefed: 1 block, no spinnaker
	var n: int = Rules.BLOCKS[off] + p.bonus[off]
	if off >= 3 and (p.spinnaker_up or raise) and p.energy > 0:
		n = maxi(n, cfg.spinnaker_blocks)
	if p.energy <= 0:
		n -= 1
	if p.ripped:
		n -= 1
	return maxi(n, 1)


## The blocks player i's move passes through, ending at its destination, from
## `from` (default: where the boat is); empty if illegal. A blocked move stops
## short (Rules.walk). Other boats block, except that with `raft` the move may
## end on a campsite another boat is camped at, when that is the last block
## the move reaches anyway (only if cfg.raft_up).
func move_path(i: int, heading: int, w: int, raise: bool, raft: bool = false, from: Vector2i = Vector2i(-1, -1)) -> Array[Vector2i]:
	var camped: Array[Vector2i] = []
	for j in players.size():
		if j != i and players[j].place == 0 and players[j].site >= 0:
			camped.append(players[j].pos)
	raft = raft and cfg.raft_up
	var start: Vector2i = players[i].pos if from == Vector2i(-1, -1) else from
	var path := Rules.walk(board, start, heading, blocks(i, heading, w, raise), _sailing_boats(i))
	for k in path.size():
		if camped.has(path[k]) and not (raft and k == path.size() - 1):
			return path.slice(0, k)
	return path


## True if player i is out of energy under the adrift rule: its move is a
## drift, not a sail.
func adrift(i: int) -> bool:
	return cfg.drift_energy > 0 and players[i].energy <= 0


## The drift of a boat at b in wind w: 1 block straight downwind, or empty if
## land or another boat is in the way (the boat stays put).
func drift_path(i: int, w: int, b: Vector2i) -> Array[Vector2i]:
	return Rules.walk(board, b, (w + 4) % 8, 1, boats(i))


## Headings player i can sail in wind w (no spinnaker raised).
func legal_headings(i: int, w: int) -> Array[int]:
	var out: Array[int] = []
	for h in 8:
		if not move_path(i, h, w, false).is_empty():
			out.append(h)
	return out


## Campsite index at block b, or -1.
func site_at(b: Vector2i) -> int:
	for s in board.campsites.size():
		if board.campsites[s].pos == b:
			return s
	return -1


## True if player i may camp at campsite s: a site it hasn't camped at on
## this leg (context section 21).
func can_camp(i: int, s: int) -> bool:
	return s >= 0 and not players[i].used_sites.has(s)


## Energy a camp at campsite s gives in wind w, before the max_energy cap:
## full on a weather shore (wind off the land), half on a lee shore.
func camp_gain(s: int, w: int) -> int:
	return gain_at(cfg, board.campsites[s].land_dir, w)


## camp_gain() from plain data, for the bot's distance fields.
static func gain_at(rules: RefCounted, land_dir: int, w: int) -> int:
	var d := absi(w - land_dir) % 8
	return roundi(rules.max_energy * rules.exposure_refill[mini(d, 8 - d)])


## Plays one turn for the current player. Returns "" if played, else why the
## turn was refused (the game is then unchanged).
func play(t: Turn) -> String:
	assert(not is_over(), "play() called after the game is over")
	var i := current
	var p := players[i]
	if _reach(i, p.pos):  # put on the finish by an opponent's Fog settles
		pass
	elif p.skip > 0:
		p.skip -= 1
		_log(i, "loses the turn: lobster pot warp or a tired crew (%d to go)" % p.skip)
	elif p.nights > 0:
		p.nights -= 1
		if p.nights == 0:
			p.energy = mini(cfg.max_energy, p.energy + p.refill)
			p.site = -1
			p.ripped = false
			_log(i, "breaks camp with %d energy" % p.energy)
		else:
			_log(i, "spends another night at camp")
	elif night_on() and p.site >= 0 and not (is_night() and t.leave):
		if is_night() and (t.restock == "cards" or t.restock == "spinnaker"):
			p.trade = t.restock  # the trade to make at daybreak
		_log(i, "stays at camp" if is_night() else "waits at camp for dark")
	elif night_on() and p.rest > 0 and is_night():
		p.rest -= 1
		_log(i, "rests under reefed sail")
	elif cfg.night_every > 0 and p.site >= 0:
		_log(i, "waits at camp for dark")
	elif blanketed(i):
		p.stats.blanketed += 1
		_log(i, "is blanketed and loses the turn")
	else:
		var saved := _save()
		if night_on() and p.site >= 0:  # leaving camp at night
			_break_camp(i, t.restock)
		var err := _take_turn(i, t)
		if err != "":
			_load(saved)
			return err
	players[i].stats.turns += 1
	if _extra and players[i].place == 0:
		_extra = false
		_log(i, "takes an extra turn")
		return ""
	_extra = false
	_next()
	return ""


func _take_turn(i: int, t: Turn) -> String:
	var p := players[i]
	_rowed = false
	_extra = false
	for c in t.cards:
		var err := _play_card(i, c)
		if err != "":
			return err
		if p.place > 0:
			return ""
	if t.wind_cards < 0 or t.wind_cards > p.wind_cards:
		return "can't spend %d wind cards with %d" % [t.wind_cards, p.wind_cards]
	if t.wind_cards > 0:
		wind = (wind + t.wind_cards) % 8
		p.wind_cards -= t.wind_cards
		p.stats.wind_spent += t.wind_cards
		_note(i, "wind", t.wind_cards)
		_log(i, "turns the wind to %s" % Rules.NAMES[wind])
	if t.camp and t.heading == -1 and (cfg.night_every > 0 or night_on()) and not adrift(i):
		return _camp(i, t)  # camp in place: already on a campsite at dusk
	if not _rowed:
		var err := _sail(i, t)
		if err != "":
			return err
	if t.camp and p.place == 0:
		return _camp(i, t)
	return ""


func _sail(i: int, t: Turn) -> String:
	var p := players[i]
	if adrift(i):
		if t.spinnaker:
			return "can't raise a spinnaker adrift"
		var drift := drift_path(i, wind, p.pos)
		p.spinnaker_up = false
		p.energy = cfg.drift_energy
		p.stats.drifts += 1
		_log(i, "drifts %s, energy %d" % ["to %s" % drift[0] if not drift.is_empty() else "against the shore", p.energy])
		if not drift.is_empty():
			_travel(i, drift)
		return ""
	if t.heading == -1:
		if not legal_headings(i, wind).is_empty():
			return "a legal heading exists, so the boat must move"
		p.stats.lost_moves += 1
		_log(i, "has no legal heading")
		return ""
	var path := move_path(i, t.heading, wind, t.spinnaker, t.camp)
	if path.is_empty():
		return "heading %s is not legal" % Rules.NAMES[clampi(t.heading, 0, 7)]
	var off := Rules.off_wind(t.heading, wind)
	var tired := p.energy <= 0
	var reefed: bool = is_night() and not p.moonlit
	if t.spinnaker:
		if p.spinnakers == 0 or p.spinnaker_up or off < 3 or tired or reefed:
			return "can't raise a spinnaker now"
		p.spinnakers -= 1
		p.spinnaker_up = true
		_note(i, "spinnaker")
	if off <= 2 or tired or reefed:
		p.spinnaker_up = false
	if reefed:
		p.rest = cfg.night_move_every - 1
	p.energy = maxi(0, p.energy - cfg.energy_cost[off])
	if tired:
		p.stats.tired_moves += 1
	if p.ripped and p.ripped_left > 0:
		p.ripped_left -= 1
		p.ripped = p.ripped_left > 0
	_log(i, "sails %s %d to %s, energy %d%s" % [Rules.NAMES[t.heading], path.size(), path[-1], p.energy, " (spinnaker)" if p.spinnaker_up else ""])
	_travel(i, path)
	return ""


func _camp(i: int, t: Turn) -> String:
	var p := players[i]
	var s := site_at(p.pos)
	if s < 0:
		return "no campsite here"
	if not can_camp(i, s):
		return "already camped here on this leg"
	if (cfg.night_every > 0 or night_on()) and rounds_to_dark() > cfg.dusk:
		return "camp only at night or at dusk, the last %d rounds before dark" % cfg.dusk
	if night_on():
		for j in players.size():
			if j != i and players[j].place == 0 and players[j].site == s:
				return "P%d is camped here" % (j + 1)
		if t.restock != "cards" and t.restock != "spinnaker":
			return "trade for cards or a spinnaker, not '%s'" % t.restock
		p.site = s
		p.points = 0
		p.trade = t.restock
		p.soggy = p.damp
		p.damp = false
		p.rest = 0
		p.camped_tonight = p.camped_tonight or is_night()
		p.spinnaker_up = false
		p.used_sites.append(s)
		p.stats.camps += 1
		_note(i, "camp_" + t.restock)
		_log(i, "makes camp%s" % (" in a damp sleeping bag" if p.soggy else ""))
		return ""
	for j in players.size():
		if j != i and players[j].place == 0 and players[j].site == s:
			if p.wind_cards < cfg.raft_fee:
				return "rafting up costs %d wind cards" % cfg.raft_fee
			p.wind_cards -= cfg.raft_fee
			players[j].wind_cards += cfg.raft_fee
			p.stats.rafts += 1
			_log(i, "rafts up with P%d" % (j + 1))
	if cfg.restock and p.damp:
		p.damp = false
		_log(i, "camps in a damp sleeping bag: no restock")
	elif cfg.restock:
		if t.restock == "spinnaker":
			if p.spinnakers >= cfg.max_spinnakers:
				return "already carrying %d spinnakers" % cfg.max_spinnakers
			p.spinnakers += 1
		elif t.restock == "cards":
			p.wind_cards = maxi(p.wind_cards, cfg.wind_cards)
		else:
			return "restock cards or a spinnaker, not '%s'" % t.restock
		_log(i, "restocks %s" % ("a spinnaker" if t.restock == "spinnaker" else "wind cards"))
	p.used_sites.append(s)
	_note(i, "camp_" + t.restock if cfg.restock else "camp")
	if cfg.night_every > 0:  # sleeps at nightfall (_nightfall)
		p.site = s
		p.spinnaker_up = false
		_log(i, "makes camp to wait for dark")
		return ""
	_upgrade(i)
	var gain := camp_gain(s, wind)
	p.nights = 2 if p.ripped and not cfg.restock else 1  # deck v3 dropped the extra night
	if p.damp:
		if t.damp_night:
			p.nights += 1
		else:
			gain /= 2
		p.damp = false
	p.site = s
	p.refill = gain
	p.spinnaker_up = false
	p.stats.camps += 1
	_log(i, "makes camp: %d night(s), +%d energy" % [p.nights, gain])
	return ""


## Night rule: player i leaves camp, trading its points (`trade` "cards" or
## "spinnaker": as many spinnakers as points and the limit allow, 2 points
## each, the rest as wind cards).
func _break_camp(i: int, trade: String) -> void:
	var p := players[i]
	var pts := 0 if p.soggy else p.points
	var spins := 0
	if trade == "spinnaker":
		spins = mini(pts / 2, maxi(0, cfg.max_spinnakers - p.spinnakers))
	p.spinnakers += spins
	p.wind_cards = _card_cap(p.wind_cards + pts - 2 * spins)
	p.stats.points += pts
	p.stats.spins_traded += spins
	_log(i, "breaks camp: %d point(s) for %d spinnaker(s) and %d wind card(s)" % [pts, spins, pts - 2 * spins])
	p.points = 0
	p.soggy = false
	p.site = -1


## Wind cards held after a gain, within cfg.wind_cards_max (0 = no limit).
func _card_cap(n: int) -> int:
	return mini(n, cfg.wind_cards_max) if cfg.wind_cards_max > 0 else n


func _play_card(i: int, c: Dictionary) -> String:
	var p := players[i]
	var card: String = c.get("card", "")
	if not p.hand.has(card):
		return "%s is not in hand" % card
	match card:
		"lobsterman":
			var n: int = c.get("blocks", 0)
			if n < 1 or n > cfg.tow_blocks:
				return "a tow is 1 to %d blocks" % cfg.tow_blocks
			var path := Rules.walk(board, p.pos, c.get("heading", -1), n, boats(i))
			if path.is_empty():
				return "the tow is blocked"
			_use(i, card)
			_travel(i, path)
		"fog":
			var moves: Dictionary = c.get("moves", {})
			_use(i, card)
			for j: int in moves:
				if j == i or j < 0 or j >= players.size() or not _sailing(j):
					return "can't move P%d in the fog" % (j + 1)
				var path := move_path(j, moves[j], wind, false)
				if path.is_empty():
					return "P%d can't sail that way" % (j + 1)
				var q := players[j]
				q.energy = maxi(0, q.energy - cfg.energy_cost[Rules.off_wind(moves[j], wind)])
				q.pos = path[-1]
				_log(i, "sails P%d to %s in the fog" % [j + 1, q.pos])
		"oars":
			var cost: int = cfg.oars_cost if _energy_on() else 0
			if p.energy < cost:
				return "rowing takes %d energy" % cost
			var n: int = c.get("blocks", 1)
			if n < 1 or n > cfg.oars_blocks:
				return "a row is 1 to %d blocks" % cfg.oars_blocks
			var path := Rules.walk(board, p.pos, c.get("heading", -1), n, boats(i))
			if path.size() < n:
				return "can't row that way"
			_use(i, card)
			p.energy -= cost
			p.spinnaker_up = p.spinnaker_up and cfg.oars_then_sail  # a row before the move keeps a flying spinnaker
			_rowed = not cfg.oars_then_sail
			_travel(i, path)
		"noreaster":
			_use(i, card)
			wind = NE
			for j in players.size():
				if _sailing(j) and _energy_on():
					players[j].energy = maxi(0, players[j].energy - 1)
		"loons":
			_use(i, card)
			_extra = true
		"full_moon":
			_use(i, card)
			p.moonlit = true
		_:
			return "%s can't be played" % card
	return ""


func _use(i: int, card: String) -> void:
	players[i].hand.erase(card)
	discard.append(card)
	_log(i, "plays %s" % card)


## Moves player i along path, drawing at anchors and moving through the legs.
func _travel(i: int, path: Array[Vector2i]) -> void:
	var p := players[i]
	for q in path:
		var from := p.pos
		p.pos = q
		if _reach(i, from):
			return
		if board.anchors.has(q):
			_draw(i)


## Moves player i on through every leg its step from `from` completes
## (Board.leg_after). Returns true if that finished it.
func _reach(i: int, from: Vector2i) -> bool:
	var p := players[i]
	var after: int = board.leg_after(p.leg, from, [p.pos] as Array[Vector2i])
	while p.leg < after:
		if p.leg == board.legs.size() - 1:
			_finish(i)
			return true
		p.leg += 1
		p.used_sites.clear()
		_log(i, "reaches route point %d of %d" % [p.leg, board.legs.size()])
	return false


func _draw(i: int) -> void:
	if cfg.deck.is_empty():
		return  # deck off: anchors draw nothing (played cards don't come back)
	if deck.is_empty():
		deck = discard
		discard = []
		_shuffle(deck)
	if deck.is_empty():
		return
	var card: String = deck.pop_back()
	players[i].stats.cards += 1
	card_counts[card] = card_counts.get(card, 0) + 1
	_log(i, "draws %s" % card)
	give(i, card)
	if not HELD.has(card) or not players[i].hand.has(card):
		discard.append(card)


## Player i gets `card` (from the deck, or handed over by a tool measuring
## what a card is worth): a held card goes to the hand if there is room (else
## it is lost), any other acts now. Doesn't touch the deck or discard.
func give(i: int, card: String) -> void:
	var p := players[i]
	if HELD.has(card):
		# ponytail: a full hand loses the new card; let the player choose
		# which to keep if that feels bad in play
		if p.hand.size() < cfg.hand_limit:
			p.hand.append(card)
		return
	match card:
		"cocoa":
			p.energy = mini(cfg.max_energy, p.energy + cfg.cocoa_energy)
		"forecast":
			p.wind_cards = mini(cfg.wind_cards, p.wind_cards + cfg.forecast_cards)
		"radio":
			for j in players.size():
				if j != i and players[j].place == 0 and players[j].wind_cards > 0 and _card_cap(p.wind_cards + 1) > p.wind_cards:
					players[j].wind_cards -= 1
					p.wind_cards += 1
		"lobster_pot":
			p.skip = 2
		"ripped_sail":
			p.ripped = true
			p.ripped_left = cfg.ripped_moves
		"damp_bag":
			p.damp = true
		"spare_spinnaker":
			p.spinnakers = mini(maxi(cfg.max_spinnakers, cfg.spinnakers), p.spinnakers + 1)


## Advances the weather track at the start of a round, shifting the wind when
## it fills.
func _weather() -> void:
	if cfg.shift_track <= 0:
		if cfg.shift_chance > 0.0 and _rng.randf() < cfg.shift_chance:
			wind = (wind + 1) % 8
			events.append("R%d: the wind veers to %s" % [round_no, Rules.NAMES[wind]])
		return
	track += _rng.randi_range(1, 2)
	if track < cfg.shift_track:
		return
	track = 0
	wind = posmod(wind + next_shift, 8)
	events.append("R%d: the wind shifts to %s" % [round_no, Rules.NAMES[wind]])
	_draw_shift()


func _draw_shift() -> void:
	if _bag.is_empty():
		_bag = cfg.shift_bag.duplicate()
		for k in range(_bag.size() - 1, 0, -1):
			var j := _rng.randi_range(0, k)
			var t := _bag[k]
			_bag[k] = _bag[j]
			_bag[j] = t
	next_shift = _bag.pop_back()


## Night falls: boats on a campsite sleep (full refill, maybe an upgrade, a
## lost morning turn for Ripped sail or the Damp bag's extra night); the rest
## drift 1 block downwind with no energy gained.
func _nightfall() -> void:
	events.append("R%d: night falls" % round_no)
	for i in players.size():
		var p := players[i]
		if p.place > 0:
			continue
		var s := site_at(p.pos)
		if s >= 0 and (p.site == s or can_camp(i, s)):
			if not p.used_sites.has(s):
				p.used_sites.append(s)
			var gain: int = cfg.max_energy
			if p.ripped:
				p.skip += 1
				p.ripped = false
			if p.damp:  # ponytail: always the half refill under nightfall; offer the choice in the UI if it matters
				p.damp = false
				gain = cfg.max_energy / 2
			p.energy = maxi(p.energy, gain)
			_upgrade(i)
			p.stats.camps += 1
			_log(i, "sleeps at camp, energy %d" % p.energy)
		else:
			p.stats.nights_at_sea += 1
			p.skip += cfg.sea_skip
			var drift := drift_path(i, wind, p.pos)
			_log(i, "spends the night at sea, drifting %s" % ("to %s" % drift[0] if not drift.is_empty() else "against the shore"))
			if not drift.is_empty():
				_travel(i, drift)
		p.site = -1
		p.spinnaker_up = false


## Gives player i its next upgrade in cfg.upgrade_order, if any are left.
func _upgrade(i: int) -> void:
	var p := players[i]
	if upgraded(p) >= cfg.upgrades:
		return
	for off: int in cfg.upgrade_order:
		if p.bonus[off] == 0:
			p.bonus[off] = cfg.upgrade_blocks
			_log(i, "upgrades the %s" % ["", "beat", "beam reach", "broad reach", "run"][off])
			return


## Number of points of sail player p has upgraded.
static func upgraded(p: Player) -> int:
	return 5 - p.bonus.count(0)  # bonus[0], straight upwind, is never upgraded


func _finish(i: int) -> void:
	finished += 1
	players[i].place = finished
	players[i].finish_round = round_no
	players[i].site = -1
	_log(i, "reaches the destination, place %d" % finished)


func _next() -> void:
	var n := players.size()
	for k in 2 * n:
		current = (current + 1) % n
		if current == first:
			if cfg.night_every > 0 and round_no % cfg.night_every == 0:
				_nightfall()
			_end_round()
			round_no += 1
			_weather()
			if night_on():
				_new_round()
			current = first
		if players[current].place == 0:
			return


## Night rule, at the end of a round: campers earn a point for a night round.
func _end_round() -> void:
	if not is_night():
		return
	for p in players:
		if p.place == 0 and p.site >= 0:
			p.points = mini(p.points + 1, cfg.camp_max)
			p.camped_tonight = true


## Night rule, at the start of round round_no: night falls (spinnakers come
## down) or day breaks (campers trade and sail, rests and full moons end, the
## first player moves on).
func _new_round() -> void:
	var phase: int = (round_no - 1) % (cfg.day_rounds + cfg.night_rounds)
	if phase == cfg.day_rounds:
		events.append("R%d: night falls" % round_no)
		for p in players:
			p.spinnaker_up = false
	elif phase == 0:
		events.append("R%d: day breaks" % round_no)
		for i in players.size():
			var p := players[i]
			if p.place > 0:
				continue
			if p.site >= 0:
				_break_camp(i, p.trade)
			elif not p.camped_tonight:
				p.stats.nights_at_sea += 1
			p.rest = 0
			p.moonlit = false
			p.camped_tonight = false
		if cfg.rotate_first:
			first = (first + 1) % players.size()


## True if moves cost energy (rules before v3).
func _energy_on() -> bool:
	return cfg.energy_cost.max() > 0 or cfg.drift_energy > 0


## True if player j is racing and not camped: under sail, so it blankets.
func _sailing(j: int) -> bool:
	return players[j].place == 0 and players[j].site < 0


## Blocks holding every other racing boat, camped or not.
func boats(i: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for j in players.size():
		if j != i and players[j].place == 0:
			out.append(players[j].pos)
	return out


func _sailing_boats(i: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for j in players.size():
		if j != i and _sailing(j):
			out.append(players[j].pos)
	return out


func _note(i: int, kind: String, n: int = 1) -> void:
	players[i].timeline.append({"round": round_no, "leg": players[i].leg, "kind": kind, "n": n})


func _log(i: int, msg: String) -> void:
	events.append("R%d P%d: %s" % [round_no, i + 1, msg])


func _shuffle(a: Array[String]) -> void:
	for k in range(a.size() - 1, 0, -1):
		var j := _rng.randi_range(0, k)
		var t := a[k]
		a[k] = a[j]
		a[j] = t


func _save() -> Array:
	var ps: Array[Player] = []
	for p in players:
		ps.append(p.copy())
	return [ps, wind, deck.duplicate(), discard.duplicate(), _rng.state, events.size(), finished, card_counts.duplicate(), _extra]


func _load(s: Array) -> void:
	players = s[0]
	wind = s[1]
	deck = s[2]
	discard = s[3]
	_rng.state = s[4]
	events.resize(s[5])
	finished = s[6]
	card_counts = s[7]
	_extra = s[8]


## Everything needed to carry the game on later (context section 36, item 17:
## the pause menu's Save), as plain values; write it with var_to_str. The
## board and the rules are not in it: rebuild them from the same setup.
func save_state() -> Dictionary:
	var ps: Array = []
	for p in players:
		var d := {}
		for prop in p.get_property_list():
			if prop.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
				d[prop.name] = p.get(prop.name)
		ps.append(d)
	return {"players": ps, "wind": wind, "current": current, "first": first, "round_no": round_no, "finished": finished, "deck": deck, "discard": discard, "card_counts": card_counts, "track": track, "next_shift": next_shift, "bag": _bag, "rng": _rng.state, "events": events}


## Restores a save_state() into this game (made from the same setup).
func load_state(d: Dictionary) -> void:
	for i in mini(players.size(), d.players.size()):
		for k: String in d.players[i]:
			var v: Variant = d.players[i][k]
			var cur: Variant = players[i].get(k)
			if cur is Array:
				cur.assign(v)
			elif cur is Dictionary:
				players[i].set(k, v.duplicate(true))
			else:
				players[i].set(k, v)
	wind = d.wind
	current = d.current
	first = d.first
	round_no = d.round_no
	finished = d.finished
	deck.assign(d.deck)
	discard.assign(d.discard)
	card_counts = d.card_counts
	track = d.track
	next_shift = d.next_shift
	_bag.assign(d.bag)
	_rng.state = d.rng
	events.assign(d.events)
