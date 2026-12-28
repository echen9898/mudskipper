extends RefCounted
## Settings for one game under the version 0 rules. Plain data; a named file
## in configs/rules/ lists what differs from these defaults (context/context.md
## section 15), so tune in those files, not here. Every number is a
## placeholder for AI-playthrough balancing.

var seed_value := 1  # shuffles the Sailors' Luck deck
var start_wind := 7  # NW, as in the original
var wind_cards := 12  # each, also the most a Weather forecast refills to
var spinnakers := 3
var spinnaker_blocks := 5
var max_energy := 10
## energy per move by point of sail, indexed like Rules.BLOCKS. Beating costs
## most, so upwind legs empty you and camps get planned round the wind
var energy_cost: Array[int] = [0, 2, 1, 1, 1]
var oars_cost := 2
## deck v3 (context section 35): Out the oars rows 1 block before the move
## instead of being the move
var oars_then_sail := false
var oars_blocks := 1  # the most a row goes (a turn's "blocks" says how far)
## Ripped sail lasts this many moves; 0 = until the next camp (as before)
var ripped_moves := 0
## 0: out of energy means tired moves, 1 block shorter (v0). Above 0: "adrift"
## (on trial, context section 15): at 0 energy the turn is a forced drift of 1
## block downwind that gains this much energy; cards can still be played
var drift_energy := 0
var hand_limit := 2  # held Sailors' Luck cards
var raft_fee := 2  # wind cards paid to the boat already camped
## false: a campsite with a boat camped on it is closed to others (rules v3,
## context section 25 issue 2: a cards restock makes the fee meaningless)
var raft_up := true
var forecast_cards := 3
var cocoa_energy := 2
var tow_blocks := 3
## camp refill as a fraction of max_energy, by 45-degree steps between the
## wind and blowing straight off the land: 0-1 weather shore, 2 along, 3-4 lee
var exposure_refill: Array[float] = [1.0, 1.0, 0.75, 0.5, 0.5]
## the Sailors' Luck deck: card -> copies
var deck := {"lobsterman": 2, "fog": 2, "oars": 2, "noreaster": 1, "forecast": 2, "cocoa": 3, "radio": 2, "lobster_pot": 1, "ripped_sail": 2, "damp_bag": 2}
## natural wind shifts (context section 16): each round a weather track
## advances 1 or 2, and on reaching this the wind shifts; 0 = no shifts (v0)
var shift_track := 0
## shift sizes in 45-degree steps, + clockwise, drawn without replacement and
## reshuffled when empty: mostly small, sometimes big
var shift_bag: Array[int] = [1, 1, 1, -1, -1, -1, 2, -2]
## nightfall (context section 17): night falls at the end of every Nth round;
## boats on a campsite sleep (full refill, an upgrade), the rest drift 1 block
## downwind. 0 = off (daytime camping as in v0/v1)
var night_every := 0
var sea_skip := 0  # turns lost the morning after a night at sea (tired crew)
var dusk := 3  # rounds before dark in which a boat may make camp and wait
## boat upgrades: at most this many in a race, one per night at camp, each
## +upgrade_blocks on one point of sail (each point once). 0 = off
var upgrades := 0
var upgrade_blocks := 1
## points of sail upgraded in this order (1 beat, 2 beam reach, 3 broad reach,
## 4 run), the same for every boat
var upgrade_order: Array[int] = [1, 2, 3, 4]
## rules v3 (context section 25): each round the wind veers 45 degrees
## clockwise with this chance. Used only when shift_track is 0
var shift_chance := 0.0
## rules v3: a camp restocks instead of refilling energy: the camper picks
## wind cards back up to wind_cards, or +1 spinnaker up to max_spinnakers
var restock := false
var max_spinnakers := 2
## rules v3: seats take random start blocks (the grid order is random; the
## turn order is the seat order)
var random_grid := false
## turns a Sailors' Luck draw is worth to the solver bots (the deck's average,
## measured by tools/card_worth.gd; context section 35): a move that passes
## an anchor scores that much better. 0 = the bots ignore anchors
var anchor_bonus := 0.0
var max_rounds := 200  # a game stops here even if boats are still racing
## night under reefed sail (context section 35; rules v4). Rounds of day, then
## rounds of night; 0 = off. At night a boat at sea moves 1 block (no
## spinnaker) and then rests night_move_every - 1 turns; a boat may camp on a
## free campsite (or in the last `dusk` rounds of day, waiting for dark) and
## earns 1 point per night round there, at most camp_max, traded when it
## leaves or at dawn: 1 point = 1 wind card, 2 points = 1 spinnaker
var day_rounds := 0
var night_rounds := 0
var night_move_every := 2
var camp_max := 3
## most wind cards a boat may hold (camp trades and Radio check stop here);
## 0 = no limit
var wind_cards_max := 0
## the first player of a round moves on one seat every new day
var rotate_first := false
