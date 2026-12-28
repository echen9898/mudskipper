# Yacht race: game design and project context

Created 2026-12-26 from a planning session in the Mudskipper repo, so a fresh session can pick up here. `yacht_race` is a **working name** only (see section 7).

## Where things stand (updated 2026-12-27, session 4)

**Session 24 (2026-12-28):** coves built (section 30). circuit_1 is the standard map (section 37): setups v1 to v4 and circuit_v3 deleted (standard_1 kept for tests). Balance on circuit_1: long course kept (Eric), target camping on a third of nights; v4 now has caps 7/3, `camp_max` 5 and 40 campsites, which gives 35%. **Second run (section 39) built, all groups A to J, one commit per item, logged in `context/review.md`:** HUD counters, pause dims the HUD, fast menus, 5 save slots + Load, camera past edges, grid key G; sail/puff card icons, bigger Luck and buoys, shared wind rose; buoys and tent flags occlude correctly, hatched wind shadows; night solver 168 s → 6 s (multithreaded by phase); blended clouds + birds; 3D lighthouses on grass with sweeping beams; rocks on empty coves, see-through tents; trees as swaying sprites, outlines, textures; four-facing camera (Q/E). 89 tests pass. **Eric reviewed (section 40). Next: section 40's list (clouds above everything and cloud shapes, visible tree sway, facing in saves, fewer trees near lighthouses, rulebook (R) replacing the prompt line, card key hints, wildlife, the other boat models and their sheets), then night-run item 21 (houses).**

**Session 15 (2026-12-27):** section 27 step 1 built: layout shapes, shore padding and `channel`-wide channels, and `configs/maps/circuit_1.json` (see section 27, "Built (session 15)"). standard_1 is bit-identical. **Next: Eric judges the circuit_1 chart, then step 2 (bay start, A/B/C gates to port, solver on gates).**

**Session 17 (2026-12-27):** step 2 built (section 29): gate legs (a mark is a ray; crossing it once with the mark to port rounds it, never undone), the circuit_1 course as a voyage (`--setup=circuit_v3`), a start line turned to face the way the shortest route leaves (vertical on circuit_1), rounded marks greyed for the boat to move, and the chart route line (a smooth curve looping round each buoy). **Next: Eric judges the frames and plays circuit_v3; then step 3 (coves and campsites; circuit_1 has none until then).** **Session 18 (2026-12-28):** black screen fixed; green start/finish square built (section 31); marks now rounded with two rays (section 32). Decided, not built: coves (30), boat sheets moored/camp (31), beach start and finish, and wakes (33). **Next: speed up the solver (now about 122 s on circuit_1), then sheets, beach, wakes, coves (order in section 33).** **Session 19 (2026-12-28):** solver value iteration ported to C++ (section 34): circuit_1 builds in 4.6 s, values bit-identical. **Next: the `moored` and `camp` boat sheets (section 31): Eric said go, they are already decided there, so build them without another round of discussion (ask only if something in section 31 is unclear); then beach start and finish, wakes, coves (section 33).** **Session 20 (2026-12-28):** `moored` and `camp` sheets built and shown in play and replay (section 31, "Built (session 20)"). Eric approved them. **Next: beach start and finish, then wakes, then coves (section 33).** **Session 21 (2026-12-28):** beach start and finish built and revised after Eric's look (section 33, "Built (session 21)"). **Session 22:** items 1 and 2 of section 33's list built (no rocks on the start beach, boats nudged up onto the sand). Item 3 built too (camp pulled up on beaches, bow out at anchor off rock; the bake's beach flags drive it), and the turn ring sits under the boat even on sand. **Session 23:** Eric: camping isn't worth it in play; proposed a night under reefed sail and a new deck (section 35, proposed, waiting on Eric). **Night run progress (session 23, unattended):** items 1 to 11, 13 to 18, 20 (lighthouses, `presentation/lighthouses.gd`) and 23 (wakes, `presentation/wakes.gd`) built and committed, one commit each (see `git log` and `context/review.md`). Item 12 (reefed sheets, art) not started. **First: section 37 (circuit_1 becomes the standard map, delete old setups). Then: items 19 to 23 (swaying trees and more detail + bushes: trees are baked into land.png, so swaying needs them drawn as separate sprites, plan that first; houses; wildlife), then 12, then 24 (coves) if time.** Code-drawn pieces so far live in presentation/ (cards_hud, daylight, night_lights, clouds, ui/); new world decor can follow clouds.gd (a Node2D child of the BoardView, seeded).**Night run (section 36, decided end of session 23): build its items in order, committing after each, logging in context/review.md.** **Section 35 decided (end of session 23): next, build its six steps in order without another round of discussion (list at the end of section 35); anything needing Eric's eye or feel goes on a list for him.** **Earlier next: item 4 (bots and Sailors' Luck, discuss first; Claude's opening: measure an average card's worth in turns from rollouts before touching the bot), then wakes, coves.** **Earlier next: the three items in section 33's "Next (Eric, end of session 21)": no rocks on the start beach, boats nudged up onto beaches, camp afloat at anchor off cliffs vs pulled up on beaches; bots going for Sailors' Luck (discuss how first); then wakes, coves.** **Black screen fixed (session 18):** `play.tscn --setup=circuit_v3` was black because `Solver.new` ran in `_ready()` and takes about 81 s on circuit_1 (the board 3 s). Play now builds the bot on a thread (the board draws in about 2 s, the HUD says "the bots are planning their routes..." until it's ready, bot turns wait). Quitting mid-build sets `Solver.stop`, which cuts the build short so the thread can be joined. `replay.tscn` still builds the solver up front (it plays the whole game before showing anything), so it is still slow to open on circuit_1. A faster solver is a separate job.

**Session 16 (2026-12-27):** camera and zoom decided (end of section 28): full screen, render at window resolution, smooth zoom that settles crisp, no zoom into the chart, camera clamped to a border; Eric picked the fading border (built). **Next: step 2 (gates, vertical start line, chart route line).**

**Session 15, later (Eric):** circuit_1 route agreed; new decisions in section 28 (a real routing choice per leg and a scenario catalogue, nautical chart look and chart in play, spinnakers and cards shown, auto-baking, start line orthogonal to the first leg, chart route line). Chart restyle and chart in play, auto-baking and circuit_1 at 80 × 56 built (section 28, "Built"). Eric liked the layout. **Next: discuss camera borders and zoom (end of section 28), then step 2 with the vertical start line and the chart route line.**

**Session 14, later (Eric):** the order changes: targets (step 4) now, then **build section 20's new map, and run the first balancing loop there, not on standard_1**: balance depends heavily on the layout, so settings (and even which rules) belong to a map. Targets decided in principle in section 26: no mechanic redundant (tested by ablation), camping core, equal only under equal strategies. **Section 27's map plan decided (layout-guided generator, padding, coves own the campsites, ABC circuit with gates). Next: build section 27 steps 1 to 5 in order (step 1: layout generator as a standalone tool with a plain input format, since layouts will later come from descriptions and real maps; padding; 4-wide channels; chart frame for Eric). Still open: a rule to make camping core, and how the wind starts and shifts.**

**Session 14 (2026-12-27):** step 3 built: rollouts write a metrics JSON (per-game rows + summary with sd and percentiles, camp spread, ties, wins by grid slot, and decision timing), and the `raft_up` flag (off in v3). See section 25, "Built (session 14)". **Found: grid slot 0 (leftmost) wins 69 of 200 against 50 ± 6 expected; about 37% of boats never camp. Next: step 4, settle the game targets with Eric (the metrics file now gives the numbers to set bounds on).**

**Session 13 (2026-12-27):** bots decided (section 24): bot 1, an exact solo solver (value iteration over block × wind × cards × spinnakers × leg, made possible by veering-only wind), balances maps in a Claude Code loop (rollouts across personalities → read metrics against game targets → change settings → repeat); bot 2 (ISMCTS) later for the hard opponent; opponents are easy/normal/hard × personality. **Eric agreed section 22/23's rule recommendations (veer clockwise, 3 wind cards, camp restock: cards or +1 spinnaker, start with 1 spinnaker, drop upgrades for now; single finish square and start side rule behind a flag; turn order = grid order). Steps 1 and 2 (rules v3, bot 1) built, see section 25 "Built (session 13)". Next: step 3, the rollout metrics file (with the camp spread per boat), and the raft-up flag (section 25, issue 2).**

**Session 12 (2026-12-27):** both section 21 rule changes built (partial moves, campsites once per leg, the bot's fields leaving out used sites); see section 21, "Built (session 12)". **Next: settle sections 22 and 23 with Eric: start line and single finish square (with rollouts), wind veering one way with far fewer wind cards, camping restocks wind cards or a spinnaker; then upgrades; then better bots (section 23).**

**Session 11 (2026-12-27):** the full Mirror sheet, turn animations, luff loops, a balloon spinnaker tied at the masthead (jib down while it flies) and the longer aiming reach built (section 19, "Built (session 11)" and Eric's notes after it). **Next: follow the roadmap in section 21:** (1) the two rule changes (no revisiting a campsite in the same leg; partial moves instead of all-or-nothing), (2) the other three boats, (3) the rest of section 19, (4) section 20 (bigger map, shore padding and coves, currents, camera rule), (5) pause and main menus, (6) visual polish, wildlife and icons, (7) remove the scrolling text on the left. Eric may still playtest the turn timings.

**Session 10 handoff:** next is **the full Mirror boat sheet** (section 19, "Decided"): plan with Eric first, then build. Eric will playtest slice 4 along the way. The rest of section 19 (wind dial, waves, contours, cliffs) waits.

**Session 10 (2026-12-27):** the four quick fixes (whose-turn ring included) and slice 4 (spinnaker, wind cards, camp prompt) built (end of section 18). **Next: Eric playtests slice 4; then slice 5 (camp cutscene, three new boats) or the mark-rounding rule. New ideas noted in section 19 (sail trim per heading and tack, wind dial, wind cues, calmer open water, varied depth contours).**

**Session 9 (2026-12-27):** play scene build plan agreed and slices 1 to 2 built (section 18: shared board view, symmetric grid boxes, `presentation/play.tscn` with N players and M humans). Then playtest fixes (buoys, red illegal aims, runway pulse, wind shadows) and slice 3 (camera). **Next: the quick fixes from Eric's second playtest notes (end of section 18: no route rectangles, lettered buoys, whose-turn cue, drop the becalmed text), then slice 4; the mark-rounding rule (red to port, green to starboard) is decided but not built.**

**Session 8 (2026-12-27):** step 5 decided (section 18: grid, mouse moves, camera, four boats); grid trials in the replay viewer. Grid style 7 picked (fix its lopsided corners). **Next: build the play scene** (section 18, order).

**Session 7 handoff:** nightfall, sea_skip and boat upgrades built and rolled out (section 17, table at its end). Then Eric chose camping for upgrades only. **Rules v2 decided: downwind-first, 4 upgrades, 24 sites, no energy, no nightfall** (`--setup=v2`, end of section 17). **Next: step 5** (mouse controls, hot seat, boat glide, camera follow) on `--setup=v2`. The HUD should show each boat's upgrades; the replay viewer's status line still talks about energy and nights.

**Session 6 handoff:** rules v1 decided and built (section 16: adrift at 3, weather track, denser campsites; `--setup=v1`), plus adversarial bots (`--spite=X`). **Next: Eric picks a camping incentive (section 16, options A to C; Claude recommends nightfall), build it, re-run, then step 5.** Watch a game: `godot --path . res://presentation/replay.tscn -- --setup=v1 [--spite=1] --game=K`. **Session 5:** the out-and-back stalls were bot bugs (item 3b). **Before resuming, read `/Users/eric/Desktop/gamedev/manual/`** (Eric compiled game-design advice from YouTube videos; start with its `HANDOFF.md` and `design_manual.md`) and bring whatever applies to balancing.

**Session 4 handoff:**

- **Done this session:** named configs, setups and route legs (section 15, built and checked), and the **replay viewer** (`presentation/replay.tscn`, section 15). Order agreed with Eric: configs, then the replay viewer, then balancing.
- **Next: balancing (step 4b), starting with out and back** (`--voyage=out_and_back`, already a config file). Eric agreed to out and back as the first course shape.
	1. Re-run `rollout.gd -- --games=200 --voyage=out_and_back` and watch a few games in the replay viewer (`--game=K`, including ones that hit the cap).
	2. The bot had two out-and-back bugs, both fixed: an unchained tiebreak (boats never touched the turnaround), and crippled boats steering by full-length camp distances (boats stuck in a column near the north island).
	3. **Latest out-and-back rollout** (after both fixes, 200 games, 4 players): first finish 36.3 rounds (30 to 51), last finish 52.3 in the games that finished, but **65 of 200 games still hit the 200-round cap**. Wins by seat {1: 47, 2: 53, 3: 9, 4: 88}. Per boat: 5.6 camps, 28.9 tired moves, 10.4 wind cards spent. The race length is on target, but some boats still stall, probably the bot when it is out of energy. Open a capped game in the replay viewer first (for example `--voyage=out_and_back --game=9`).
	3b. **Session 5 (2026-12-27): the stalls were two bot bugs, both fixed in `bot.gd`.** (a) The camp branch of `_search` rebuilt the score and dropped the straight-line tiebreak, so every campsite looked ~5 better: boats left camp, sailed 2 blocks and came back (game 9). (b) A crippled boat scored "camp, then home" as camp distance + 2 + **0.2** × distance home, so a camp *behind* it always won: with the wind stuck at NE and no wind cards, it beat 5 turns north, ran dry and went back to the same camp forever (game 7). Now it counts the distance home in full.
		- After (a) only: 21 capped, 1.8 camps per boat, wins {1: 48, 2: 47, 3: 72, 4: 33}.
		- **After (a) and (b): 0 capped,** first finish 32.4 (31 to 39), last 42.6, but **0.0 camps** and 28.4 tired moves per boat, and **seat 1 wins 195 of 200**. Point to point unchanged.
		- **Finding:** under v0, running out of energy costs too little. Limping is only ~20% slower (37 turns tired against 31 fresh from the same block), so a night plus a detour never pays and nobody camps. The 0.2 weight was hiding this. A rule question for Eric (out-of-energy penalty, camp spacing), next to natural wind shifts for the seat-1 edge.
	3c. **Session 5, in progress when context was cleared: the "adrift" trial.** Discussed with Eric:
		- Eric's point: in the original you can never stop. Heave-to (skip a turn at 0 energy, +2) was rejected as likely letting boats sit every few turns instead of camping. Random drift was rejected (luck belongs in the cards).
		- **On trial (not decided):** at 0 energy you can't sail; your turn is a forced drift of 1 block downwind (later wind plus tidal stream, once tides exist), and you gain `drift_energy`. Blocked by land or a boat: no move. Spinnaker comes down. Wind cards and held cards can still be played, so spending wind cards steers the drift. Camping is allowed if the drift ends on a campsite.
		- Eric's worry: a drift in a good direction would make exhaustion harmless. Claude's reply: you run dry beating (cost 2), when downwind is the wrong way; downwind you only lose speed (1 block against 3). The **rollouts decide**: Eric asked Claude to test and come back with the best-balanced proposal.
		- **Plan agreed:** (1) engine: `drift_energy` in `game_config.gd` (0 = off = v0, tired moves as now; >0 = adrift), a `drift_path()` in `game.gd`, and a drift branch at the top of `_sail`; a new `drifts` stat. (2) **Bot rewrite of its energy logic:** replace `to_dest_tired`, `to_camp`, `to_camp_tired`, `_tired`, the crippled branch and the 0.4-per-energy camp guess with **energy-aware distance fields**: per leg and wind, turns to finish from each (block, energy 0..max). Moves cost energy by point of sail, camping at a site is a move costing 1 turn (the night) that refills by exposure, and at 0 energy the only move is the drift (or a tired move when drift is off). Board is 60×40, so about 26k states per field: cheap. `Bot.new` will need the rules config (exposure, costs, max energy). (3) Re-run v0 with the new bot as the baseline, then `drift_energy` 1 and 2 as `configs/rules/*.json`, then add natural wind shifts. Compare camps per boat (target 1 to 3), drifts, capped games, finish spread and seat wins.
	3d. **Session 6 (2026-12-27): adrift trial built and run.** Engine: `drift_energy` in `game_config.gd`, `Game.adrift()`, `drift_path()`, the drift branch in `_sail`, a `drifts` stat, `camp_gain()`/`gain_at()` shared with the bot, and a test. Bot: rewritten on energy-aware fields over (block, energy), as planned; `Bot.new(board, rules, seed)`. Fields build in about 1 s per wind set. Configs: `rules/drift_1,2,3,4,6.json`, `voyages/_trial_dense_camps.json` (24 campsites, spacing 4). Out and back, results (200 games for v0/drift_1/drift_2, 100 for the rest):

		| Rules / voyage | First finish | Capped | Camps | Drifts | Wind cards spent | Seat wins 1/2/3/4 |
		| --- | --- | --- | --- | --- | --- | --- |
		| v0, new bot | 32.7 | 0 | 0.0 | 0 (28 tired) | 3.1 | 46/3/113/38 |
		| drift_1 | 95.5 | 200 | 0.2 | 80 | 2.5 | |
		| drift_2 | 49.5 | 195 | 0.6 | 65 | 4.5 | |
		| drift_3 | 32.6 | 0 | 0.0 | 8.7 | 10.7 | 79/0/2/19 % |
		| drift_4 | 28.3 | 72 | 0.0 | 15.5 | 9.5 | |
		| drift_6 | 27.4 | 0 | 0.0 | 3.8 | 8.7 | 100/0/0/0 % |
		| dense camps, v0 | 33.2 | 0 | 0.5 | 0 (27 tired) | 2.8 | 71/22/5/2 % |
		| dense camps, drift_2 | 43.1 | 37 | **2.2** | 20 | 11.3 | 38/14/33/15 % |
		| dense camps, drift_3 | 31.1 | 6 | 0.6 | 7.3 | 10.7 | 55/7/9/29 % |

		- **The new bot confirms the v0 finding:** with optimal camp planning it still never camps under v0. Not a bot artefact.
		- **drift 1 to 2 is a trap, not harmless:** beat 1, drift 1 back is zero upwind progress. In a fixed headwind a boat can't get more than one refill (about 5 blocks) upwind of a camp, so the fixed-wind fields go unreachable (999) and the bot crawls by tiebreak. Capped games are boats pinned in a headwind with no wind cards left.
		- **drift 3 or more is a free mini-camp anywhere,** so nobody detours to a real one.
		- **Adrift makes the wind matter:** wind cards spent go from 3 to 10-11 of 12 in every drift config.
		- **Dense camps + drift_2 is the only config on target** for camps (2.2), length (43) and seat spread, but 37% of games cap. Natural wind shifts should dissolve the traps (a pinned boat waits for the wind instead of forever).
		- Loophole seen: a drift blocked by a lee shore gains energy without moving, which is the heave-to Eric rejected, by the back door. Harmless at drift 3; with drift 2 it lets boats creep along a lee shore.
		- Proposal to Eric (not decided): keep adrift at `drift_energy` 2, denser campsites, and build natural wind shifts next, then re-run this table.
	4. Then tune energy and the campsite spacing so boats camp 1 to 3 times, then natural wind shifts and the starting grid (step 4b list below). Rule changes go to Eric first; numbers go in new `configs/rules/*.json` files, not the `.gd` defaults.
- **Parked in the viewer:** the boat sprite's sails assume the wind blows down the page, so only the hull heading is right. A wind axis on the sheet fixes it later (step 5).


- **Read sections 10 to 14 first.** They hold every decision so far, the map test as built, and the art trials and their outcome; sections 13 and 14 cover the full-game steps built so far. The session 3 decisions below (luck, course, camping) override section 3 where they differ. Sections 4 to 9 are the earlier proposals; section 10 overrides them where they disagree.
- **Built:**
	- the Godot 4.8 project;
	- the board, rules, course check and archipelago generator in `core/`;
	- the version 0 rules engine, voyage course, rollout bot and rollout report (section 14);
	- the map viewer, `presentation/map_test.tscn`, with a close view and a chart view. Seed 1 shows the baked preset map with animated water;
	- a full-screen fix (`screen_fit.gd`);
	- 19 headless tests, all passing;
	- the art trial lab (`art/_style_lab/lab.py`), five tree species (`art/trees/`), and the map bake (`tools/bake_map.py`, output in `maps/`).
- **Art direction, decided:** painterly palette, ledges and cliffs mixed, beaches and slabs, shore rocks, five Maine tree species, light from the front for now (to judge again once all the details are in), and the boat unchanged. Details are in section 12.
- **Full game: plan decided 2026-12-26.**
	- **Maps are baked offline for now:** a few good standard preset maps. A procedural mode, with Godot rendering the look at runtime, comes later.
	- **Map size stays as it is** for the standard default (71 to 88 turns under a fixed wind). A short game could be about 40 turns and a long one about 120, later.
	- **Goal:** test the whole game end to end, and come out of it with a good standard default map.
	- **Order:**
		1. ~~the four new tree models~~ (done);
		2. ~~the bake script~~ (done);
		3. ~~the baked map in Godot, plus the water shader~~ (done);
		4. ~~version 0 of the rules engine~~ (done, section 14);
		4b. **next: a short balancing pass,** decided 2026-12-26, before step 5. Start from the findings at the end of section 14. Suggested order, each change judged by a 200-game rollout against the last one:
			- **course shape:** a longer, winding route (destination across the map, or a route that has to pass through thorofares), aiming at about 40 rounds;
			- **natural wind shifts** (section 4, idea 1), so a downwind run doesn't last all race and seat 1's edge shrinks;
			- **energy budget and campsite spacing,** so most boats camp 1 to 3 times;
			- **starting grid** spaced so nobody is blanketed on turn 1.
			- Discuss each rule change with Eric before building it; tuning numbers in `game_config.gd` and `map_config.gd` is fine without asking. Record what was tried and the results in section 14;
		5. mouse controls, hot seat, boat glide and camera follow;
		6. computer player, home screen and pause menu.
- **Sailors' Luck and anchors, decided 2026-12-26 (session 3):**
	- **Anchor squares: yes,** about 6 to start.
	- **Theme: dinghy cruising and camping in Maine** (beaching, island campsites, rowing), not big-yacht cruising. Cards are data.
	- **No cards that duplicate the always-on physics** (for example "Fair tide" is out; the tide model already rewards that).
	- Originals to keep, reskinned: **Good crew** (take an extra turn) and **Fog settles** (make one move with each opponent's yacht, without changing the wind). **Lobster pot** replaces the original Doldrums as the **skip two turns** card. Also keep a card that **returns wind cards** (probably more than 1).
- **Course and camping, decided 2026-12-26 (session 3):**
	- **No marks to round.** A start and a destination, with camping along the way in coves and on islands.
	- **Energy:** a second resource. Moving uses it; out of energy means a penalty (around −1 block per move). Camping refills it; food refills part of it while underway; luck cards can drain it or change the next camp's refill. The budget is about N turns, set later by balancing.
	- **Camp next to land** (narrowed to marked campsites below). Off a cliff or rocky shore, the boat stays at anchor with a tent over the boom. On a beach, the boat is dragged up, sails down, facing the way the beach faces.
	- Camp-related luck cards, such as a ripped sail or broken gear that costs an extra night or a penalty until the next camp.
	- **Maine wildlife, animated:** moose, puffins, lobsters, seals, great white sharks and others. Rare ambient appearances across the map, plus appearances when a boat comes near or camps.
	- **Energy cost follows the point of sail:** downwind is cheaper and faster, upwind costs more and is slower. Maps must offer many route options; keep the balance between simple enough and interesting enough.
	- **Marked campsites, one boat per site.** Fewer options means less to think about (camping only at marked sites; Claude's reading, to confirm).
	- **Camp cinematic:** when a player camps, zoom in and play a day-to-night animation. When their turn comes back, play a sped-up night-to-day before returning to the map.
	- **No fishing or animal food anywhere** (the game is for Eric's partner, who is vegan). Card effects can stay; names change.
	- **Card timing:** some cards apply at once; others can be held and played later, but not on the turn they are drawn.
	- **Balancing by AI playthroughs is a core part of the work,** not an afterthought: Claude runs rollouts and helps Eric tune the numbers.
	- Parked for balancing: an upwind counterpart to the spinnaker ("sheet to tiller", softening the upwind energy cost).
	- **Accepted from Claude's session 3 proposals:** camping only at marked sites; the refill depends on the campsite's exposure (weather shore full, wind along the shore about three-quarters, lee shore half), judged when you make camp; beach or anchor is only how the camp looks (no launch penalty); a hold limit of 2 cards.
	- **Wildlife is visual-only.** All the animals proposed in session 3 go in (seal, puffin, moose, eagle and osprey, great white, porpoise, minke, lobster, loon, raccoon, gulls and cormorants), placed by habitat, with ambient, near-boat and at-camp triggers.
	- **Cards accepted so far:** Lobster pot, Good crew (to get a Maine name), Squall line, Hot cocoa, Ripped sail, Out the oars (hold), Smoky sou'wester, a Nor'easter (new), Friendly lobsterman (tow, back from the first list), Weather forecast (take back N wind cards, start at 3), Campfire potluck, Damp sleeping bag. The rest of the session 3 list is not ruled out.
	- **Sailors' Luck cards are secret and never traded.** Eric wants a mechanic that gets players interacting over wind cards. Proposed in session 3.
	- **Raft up, decided:** you may camp at an occupied campsite by paying the occupant 2 wind cards; they can't refuse. Trading wind cards for energy is parked until balancing.
	- **Base deck for version 0, decided** (10 types; copies per type set by the rollouts; ids in `core/game_config.gd`):

		| Card | Timing | Effect |
		| --- | --- | --- |
		| Friendly lobsterman | Hold | Tow up to 3 blocks in any direction, ignoring the wind |
		| Fog settles | Hold | Make one move with each opponent's boat, wind unchanged |
		| Out the oars | Hold | Row 1 block in any direction, upwind included, for 2 energy |
		| Hot cocoa | Now | +2 energy |
		| Radio check | Now | Every other player gives you 1 wind card |
		| Lobster pot | Now | Pot warp round the rudder: skip two turns |
		| Ripped sail | Now | −1 block per move until you camp; that camp takes an extra night |
		| Damp sleeping bag | Now | Next camp: an extra night or half refill, your choice |
		| Weather forecast | Now | Take back 3 wind cards (up to the starting 12) |
		| Nor'easter | Hold | Wind to NE; every boat not camped loses 1 energy |

	- Up with the loons (extra turn, the original Good crew) moved to the reserve when the lobsterman replaced it.

	- **Reserve cards** (brainstorm, not ruled out):
		- Up with the loons (hold): take an extra turn.
		- Smoky sou'wester (hold): wind to SW.
		- Campfire potluck: next camp is a full refill plus 2 wind cards.
		- Squall line: every boat flying a spinnaker loses it.
		- Sea smoke (hold): no one changes the wind until your next turn.
		- Seal escort: +1 block on the next move.
		- Hiking hard (hold): the next upwind move costs no extra energy.
		- Lighthouse keeper's porch: next camp is a full refill whatever the exposure.
		- Trail mix in the dry bag (hold): +3 energy.
		- Fiddleheads on the bank: +2 energy if next to land.
		- Kissed a ledge: next move at most 1 block.
		- Ferry wake: −1 energy, pushed 1 block downwind.
		- Leaky dry bag: discard a held card (if none, −1 energy).
		- Lost a paddle: no Out the oars until the next camp.
		- Rudder pin overboard: next camp takes an extra night.
		- Raccoons in the food bag: next camp refills half.
		- Seasick in the chop: −2 energy.
		- Radio check, targeted variant: take 2 wind cards from one player of your choice.
	- This replaces the mark course in section 3, so the course check in `core/` needs rewriting for start to destination.
	- **Balance comes later,** through AI playthroughs (text-based rollouts Claude runs and reads). Deck size, card counts and wind cards returned will depend on the map, and the procedural rules for setting up maps come out of that work.
	- **Waiting on Eric:** pick from the ten new card candidates proposed in session 3.
- **Later, noted 2026-12-26:**
	- More boats: typical dinghy-cruising boats such as small catamarans (from a web review), and maybe a larger cruising boat one day.
	- Weather animations, such as cloud shadows passing over the map (the *Sea of Stars* feel).
- **Still open, from earlier:**
	- Tall cliffs can hide water a player needs to see; limit cliff height if it bites in play.
	- Rocks or awash ledges in open water would look good but read as obstacles. Gameplay decision needed.
	- The boat-hiding shader has only been checked offline. Watch for it once boats move (step 5).
- **Not git-tracked yet:** this folder has no repo. Eric makes every git save himself.

**How to read the labels**

- **Decided:** Eric agreed to it.
- **Proposed:** suggested, not yet agreed.
- **Open:** still a question.

---

## 1. What we are building

**Decided.** A smaller game than Mudskipper, meant to reach a fun first version quickly:

- A turn-based sailing race on a grid. The base rules are the 1961 Parker Brothers board game *Yacht Race* (section 3), with a few more mechanics.
- Sere's Mirror dinghy, the R/V Mudskipper, is the player's boat.
- **Procedurally generated maps.** A main goal is learning to make 2D tile maps and artwork that combine into new maps.
- Some animation.
- Local play: hot seat (players take turns on one screen) and/or against the computer. **No online multiplayer.**

**Eric's main concern is the graphics. It has to look nice.** The Mudskipper art tests were encouraging, Sere's dinghy especially.

**Next step, decided:** a **map test**, to see what kinds of maps can be generated and how they look. That comes before any game code. Narrowed on 2026-12-26 to a single archipelago map with thorofares (section 10).

## 2. Working agreement (carried over from Mudskipper)

- Eric is new to game development. Explain game-engine and graphics ideas when they first come up. He has a computer vision and robotics background, so pitch it at that level.
- **Discuss, then write the decision in this doc, then build.** For a new topic, give options with a recommendation and ask, rather than implementing.
- Likeness, charm and fun are Eric's call. Automated checks only catch technical faults.
- Python style: tabs, full type annotations, Google docstrings, configs as dataclasses, exact pinned versions with `uv`.
- **Environment gotchas:**
	- Eric makes every git save and push himself. A hook blocks any Bash command whose text contains the c-word for git saves, even inside strings or heredocs, so use the Write/Edit tools for docs that mention it. Only stage files with `git add`.
	- Don't create a `.python-version` file; it breaks pyenv's `python3` here.
	- `rm -rf $VAR` is blocked. Use literal paths.
	- **Never screen-capture Eric's display.** To see a Godot frame, use `godot --path . <scene> --write-movie <scratch>/f.png --quit-after 3`.
	- Godot traps hit before: `size_changed` re-entrancy, `JSON.parse_string` logging errors, and `seed`/`log` shadowing built-ins.

## 3. Base rules: the original game

Source: [RulesPal transcription](https://rulespal.com/yacht-race/rulebook), a secondary source, not the original rulebook. Also [BoardGameGuys](https://boardgameguys.com/yacht-race) and [Board Game Directory](https://boardgame-directory.vercel.app/games/1757).

- **Board:** an ocean chart divided into square **blocks**. Only whole water blocks can be entered.
- **Players:** 2 to 6, one yacht each. Numbered blocks 1 to 6, dealt at random, set the turn order: highest first, then clockwise.
- **Course:** cross the start line from the NE, E or SE. Round marks A, B and C, keeping each to port (on your left). Cross the finish. A reverse course is C, B, A, keeping marks to starboard. A yacht must be fully past a line.
- **Movement:** you can never sail straight upwind, so 7 of the 8 directions are available.

	| Point of sail | Angle off the wind | Blocks |
	| --- | --- | --- |
	| Beat | 45° | 1 |
	| Beam reach | 90° | 2 |
	| Broad reach | about 135° | 3 |
	| Run | 180° | 3 |

	- A move must be completed in full.
	- Land, the board edge or another yacht blocks a direction.
	- You must move if any legal direction exists; otherwise you lose the turn.
- **Wind Change cards (12 each, 72 in all):** before moving, spend any number of cards to turn the wind 45° clockwise per card. **The wind is shared by everyone.** That is the heart of the game: helping yourself can hand the next boat a run.
- **Spinnakers (3 each):** on a broad reach or run, raise one to move **5** blocks instead of 3. It is lost as soon as you have to beat or beam reach.
- **Sailors' Luck:** passing over or landing on an anchor block draws a card. For example, "Fog settles": you make one move with each opponent's yacht.
- **Blanketing:** an opponent in one of your 8 neighbouring blocks, directly upwind of you, makes you lose your turn and stops you changing the wind.
- **Win:** first to finish wins. The race carries on for places.
- **Short game:** 6 wind cards and 2 spinnakers each, on a shorter course.
- The starting wind is from the northwest.

**Weak spots** to fix:

- Once your cards run out, there are few real decisions.
- Losing a whole turn to blanketing is harsh.
- The luck cards swing too much.

## 4. Proposed changes and additions

**Proposed, not agreed. Eric to pick 2 or 3 for version 1.**

1. **Visible forecast:** show the next natural wind shift one turn ahead, so players can plan.
2. **Currents and tide:** tiles that push a boat one block. Procedural maps make these interesting.
3. **Gusts and lulls:** patches of +1 or −1 block, visible on the water.
4. **Tacking cost:** turning through the wind loses a block.
5. **Softer blanketing:** −1 block instead of losing the turn.
6. **Rewritten luck cards** with Maine flavour, such as fog, a lobster pot tangle or a seal sighting. Smaller swings, and some give a choice.

**Animations, proposed:** the boat gliding between blocks, sails flapping when it tacks, the spinnaker going up, a wake, a wind vane, and shimmering water. Each is a parameter sweep rendered by pixgen.

## 5. Procedural maps

**Proposed.** This is the subject of the next test.

1. Generate land with noise: islands, ledges, channels. Maine coast character: granite, spruce, cobble beaches.
2. Draw coastlines with **autotiles**. pixgen renders every coastline case once, and Godot's TileMapLayer picks the right tile for each square. This was done before in Mudskipper's art spike with marching squares: `games/mudskipper/art/terrain/slab` has 4 tops × 15 cases, and `art/islands/layout.py` arranges them.
3. Place the start line, marks and finish.
4. **Fairness and finishability check:** under every one of the 8 wind directions, a shortest-path search over the grid, following the point-of-sail rules, must find a route between each pair of marks. Reject maps with dead ends or one-block channels.
5. Add features by rule: current zones, shallows, luck squares and decor (lobster buoys, seals on ledges, a lighthouse).

**Open questions for the map test:**

- Square blocks with 8 directions, as in the original, or hexes? **Recommended: squares,** because they match the dinghy's existing 16 headings.
- Block size in pixels.
- Camera: straight top-down like a chart, or the oblique view Mudskipper uses.
- How much land, and what kinds of course: open water, an archipelago, a harbour.

## 6. Computer opponents and local play

**Proposed.**

- **AI:** for each legal move, including how many wind cards to spend and whether to raise a spinnaker, compute the shortest sailing distance to the next mark under the resulting wind. Use a shortest-path search, Dijkstra, with the point-of-sail move lengths. Choose the best move. Difficulty comes from look-ahead depth and added randomness.
- **Tests:** the rules engine is pure logic, testable headless. Computer players can play thousands of games to check balance and map fairness.
- **Hot seat:** almost everything is public (wind, card counts, positions), so one shared screen works.

**Open:** maximum number of players. Proposed: up to 4, any mix of people and computer players.

## 7. Name and originality

Game rules can't be copyrighted, so borrowing the mechanics is fine. Everything else is ours: art, board, card text and the extra rules. "Yacht Race" is that game's exact title, so **choose a different title before release.** Keep the folder name for now.

## 8. Technology and reuse

**Proposed:** the same setup as Mudskipper.

- **Godot 4** project. Display settings that worked in Mudskipper (`games/mudskipper/project.godot`):
	- 640 by 360 minimum view, integer scale, nearest-neighbour filtering, 2D snapped to whole pixels.
	- `presentation/screen_fit.gd` grows the view to fill the window.
- **Art from code with pixgen** (`gamedev/pixgen`, read `pixgen/context.md`). The game keeps `art/<category>/<name>/model.py` and `spec.json`. pixgen renders, finishes to true pixels, checks, and exports a pack for Godot. Build with `uv run python -m pixgen.build art assets`, then `godot --headless --path . --import`.
- **Python tooling** via `uv`, with `pyproject.toml` like Mudskipper's: `pixgen = { path = "../../pixgen", editable = true }`, Python 3.14, pytest pinned.

**What to reuse from Mudskipper** (`games/mudskipper/`):

| What | Where | Notes |
| --- | --- | --- |
| Mirror dinghy model | `art/boat/mudskipper/model.py`, `spec.json` | 16 headings, sails posed by angle off the wind. Palettes `palettes/mudskipper.json` (Sere's colours) and `mirror-classic.json` |
| Art style lab | `art/_style_lab/` | Renders objects in several colour styles side by side: standard, soft pastel, **warm textured (Eastward)**, flat muted. Run with `uv run python sheet.py`. Built on code Claude Desktop wrote (tent, lobster boat, house; a renderer that saves material, normal, position and shadow per pixel; procedural shingle, plank and brick textures) |
| Relighting test | `art/_reference/style_trial/relight_*.png` | `pixgen.raster_mesh.mesh_buffers` returns per-pixel normals. Best look: banded palette tones from the light, plus a whole-scene colour grade |
| Terrain tiles | `art/terrain/slab`, `art/islands/` | Marching-squares coastline tiles, rule-based island terrain, terrain palettes (summer, painterly, bold, postcard) |
| Spruce | `art/trees/spruce` | |

**Art findings so far, from Mudskipper:**

- Eric likes the **Eastward-style warm textured** colour. Summer vs painterly palettes are undecided.
- **Shape style is the biggest open art question.** Generic mesh deformations (squash, top-heavy, wobble) barely change the look. Shape language has to be written into each model: which shapes, how thick, which details, what is exaggerated. References proposed: A Short Hike, Alba, Eastward, Children of Morta, Tunic, Sword & Sworcery.
- Visual direction for Mudskipper was pre-rendered sprites with normal-map lighting (Children of Morta / Tunic feel). It may suit this game too.

## 9. Roadmap

**Superseded by section 10** (brainstorm, 2026-12-26). Kept for history.

1. ~~Map test: several kinds of map~~ → one archipelago map first.
2. **Version 0:** rules engine with headless tests, one fixed map, placeholder art, hot seat plus a simple computer player.
3. **Version 1:** procedural maps in the game, pixgen tiles, the dinghy.
4. **Version 2:** the chosen extra mechanics, animations, polish.

## 10. Decisions from the first brainstorm (2026-12-26)

**Decided:**

- **Original rules first.** Version 1 implements the 1961 ruleset (section 3) as written. The work goes into graphics, animation and feel. The new mechanics in section 4 are deferred.
- **Modularity is a priority**, because procedural boards are the key later feature. The board, the rules and the presentation are separate (see the seams below).
- **Later features, in rough order of interest:**
	- **Tides,** for a coastal cruising race in Maine. Narrow channels should strengthen the tidal stream, ideally from a rough physics model that gives each part of the map an integer "tide score". The tide moves boats, which adds a second decision alongside the wind.
	- **Changes to the wind rules** (not chosen yet).
	- **More Sailors' Luck event types,** with the cards working as a random event generator.
- **The length of a game can be set, and the map is generated from it.** The first target is a medium standard game: **4 players in about 90 minutes**.
- **Controls are mouse clicks only.** A simple home screen and a simple pause menu.
- **The whole board on one screen is rejected.** Players need both an overview of the whole board and a close view of their own boat.
- **The game grid and the art grid are separate,** so small things can be drawn and animated in detail: water lapping on the shore, waves.
- **Water style is a mix:** living-chart elements with animated natural touches on top.
- **First map:** one standard archipelago with thorofares (narrow channels between islands).

- **Camera (decided, revised after looking at reference games):**
	- **Two views.** The **close view** is an oblique RPG view like Sea of Stars and Eastward. Eric also named Octopath Traveler for this view. The **chart view** is for long-term planning.
	- **Most of the game is played in the close view.** It must show enough for short- and medium-term strategy. The chart is needed every few turns at most.
	- **The close view always shows the same number of blocks,** whatever the window size.
	- Earlier decision, now replaced: straight top-down map with an oblique dinghy. The whole scene is now oblique, so the dinghy, terrain and props share one angle. Mudskipper's slab tiles and dinghy are already drawn this way.
	- Pixel art stays at integer scale.
	- Eric's reference likes: Sea of Stars (most), Eastward, Octopath Traveler.
	- Draw order by screen height (Godot's y-sort), so a boat further north is drawn behind one further south.
- **Dinghy work this needs (decided in principle):** in `model.py` the wind always blows down the page, so theta is also the heading. The game wind turns, so the model needs **two axes, heading and wind**:
	- The hull is turned to the heading, and the sails are posed from theta = heading − wind.
	- That is about 8 headings × 8 angles off the wind, plus in-between 22.5° headings for turn animations.
	- Choose heading angles so the hull **appears** along the grid's diagonals on screen. Foreshortening in the oblique render bends the 45° headings otherwise.

**Proposed (awaiting Eric):**

- **Camera, decided 2026-12-26 (the size is a starting point, to tune once a map is on screen):**
	- **Close view: drawn in 2D (Sea of Stars style), not true 3D (Octopath style).** Keep it simple. Octopath-style 3D is a possible later option: a second renderer of the same board data, with no rule changes.
	- **Fixed size of the close view** (replaces `screen_fit.gd`'s grow-to-fill from Mudskipper):
		- 960 × 540 base resolution, which scales to exactly 2× on a 1080p screen and 4× on 4K. Other aspect ratios get bars filled by the interface frame.
		- 32 px blocks, so **30 × 17 blocks visible**: about ±15 blocks across and ±8 up and down from your boat. That covers about two spinnaker runs.
	- Drag to pan the close view. At the start of each turn the camera glides to the active boat. One click or key switches to the chart.
	- **The overview is its own chart view:** a nautical chart of the whole board drawn at its own resolution (the "living chart"). The two views crossfade. This sidesteps the problem that pixel art can't be shrunk below 1× and stay crisp.
- **Map size from game length,** first guess:
	- 90 minutes ≈ 35 to 45 rounds of 4 turns. An average move is about 2.3 blocks, so the course is about 90 blocks of sailing.
	- That gives roughly a **60 × 40 block** map with **32 px blocks** made of 2 × 2 art tiles of 16 px.
	- Calibrate by simulation later: computer players race the course headless, and their turn counts set the length-to-size curve.
- **Everything in Godot (GDScript), not Python:** the generator, the fairness check and the rules engine, because the game must generate maps at runtime from the length setting. Python stays only for offline pixgen art.
- **Tide model sketch:**
	- Solve steady potential flow on the water blocks: open-sea edges at high or low water, land as walls, using Jacobi iterations.
	- Narrows speed up the flow on their own, because the same volume has to pass through less width.
	- Round the flow speed to an integer of 0 to 2 blocks and the direction to one of 8. It flips between flood and ebb, with slack water between, over a cycle of turns.
- **Seams in the code:**
	- **Board data:** layers per block (terrain, depth, later tide) plus the course (marks and gates). It has no nodes and no drawing.
	- **Generator:** a config with seed and length is turned into a Board. The first map is the generator with a fixed seed, approved by eye.
	- **Rules engine:** pure logic over the Board and the game state, tested headless.
	- **Sailors' Luck deck:** cards are data, so new event types are new entries, not new code.
	- **Presentation:** the chart view, the detail view, boats and the interface. It reads the state and never changes it.
	- No interfaces until a second implementation exists (for example, a second wind model).

**Open:** whether Mudskipper is paused while this game is built.

## 11. Map test, first pass (2026-12-26)

**Built:**

- **Project layout:** like Mudskipper. Godot 4.8 with a fixed 960 × 540 view, integer scaling and nearest-neighbour filtering. `pyproject.toml` uses pixgen as an editable path. `tests/run.gd` and `presentation/pack_loader.gd` are copied from Mudskipper.
- **Art copied from Mudskipper**, re-specced for a new `board` camera (10 px/m at 35°, half of Mudskipper's `world` scale):
	- `terrain/slab`: art cells 16 × 9 px, 6 px height steps. It has its own constants instead of importing `islands/island.py`.
	- `boat/mudskipper`: 64 × 64.
	- `trees/spruce`: 44 × 65.
	- The palettes they use.
- **A block is 32 × 18 px on screen,** because the oblique view squashes the ground. The close view therefore shows **30 × 30 blocks**, more vertically than the 30 × 17 planned.
- **`core/`, pure logic with no nodes:**
	- `board.gd`: blocks plus the heights at art-cell corners.
	- `rules.gd`: points of sail, legal moves, crossing gates.
	- `course.gd`: fewest turns per wind, a breadth-first search over (block, gates passed).
	- `map_config.gd`: plain data.
	- `map_gen.gd`: noise → land per block, with water forced open round the course. Every water block must belong to a 2 × 2 square of water (no channel under 2 blocks wide). Enclosed lakes are filled. Then heights, shore type and trees come from more noise.
- **Rounding marks:** each mark's gate is a ray pointing away from the middle of the course. Crossing it with the mark on your port side counts. Crossing back undoes it, so a boat can't dip past and return. A test checks that a mark which can only be passed on starboard makes the course impossible.
- **Coastlines follow the block grid:** a corner is land only if every block touching it is land. Coasts are therefore straight or cut at 45°, and anything that looks like water can be sailed. Organic detail has to come from the art, not the geometry.
- **`presentation/map_test.tscn`:**
	- Close view: water shaded by distance to land, small crosses marking block corners, a dashed start line, placeholder buoys, 4 dinghies.
	- Chart view: paper, shoal tints, inked coast, the course, the rounding rays, a wind arrow, and the area the close view shows.
	- Tab switches views, dragging pans, clicking the chart jumps the close view there.
- **7 headless tests pass:** `godot --headless --path . -s tests/run.gd`.

**Findings for Eric to judge:**

- **Course length:** under each fixed wind, one boat with no cards or spinnaker needs **71 to 88 turns** on seed 1. The 90-minute target was about 40. Wind changes and spinnakers will cut that, but the map or course is probably too big. Calibrate once computer players exist.
- **Look:** the islands read as blocky, a direct result of coasts following the grid. The depth bands are square rings, because distance is measured as the number of grid steps with diagonal steps allowed, not as a straight-line distance.

**Commands:**

- Build art: `uv run python -m pixgen.build art assets`, then `godot --headless --path . --import`.
- Render a frame: `godot --path . res://presentation/map_test.tscn --write-movie <scratch>/f.png --quit-after 3 -- --view=chart --seed=1`.

## 12. Art style trials (2026-12-26)

**Eric's feedback on the first pass:** black borders when full screen; the island and water art lacks character and 3D feel.

- **Borders fixed:** `presentation/screen_fit.gd` is copied from Mudskipper with a 960 × 540 base. The view now grows to fill the window at a whole scale.
	- This relaxes "the close view always shows the same number of blocks": windows that aren't 16:9 see a little more of the board.
	- The fix is untested at odd window sizes, because `--write-movie` always records at the base size.
- **Trial lab:** `art/_style_lab/lab.py` (exploration code).
	- `tools/dump_board.gd` exports a generated board.
	- Each variant renders the same close-view window as **one sculpted height field** through pixgen, instead of stacked slab tiles, then adds water, trees, boats and the grid in numpy.
	- **Island shapes:** granite ledges (terraced), rolling green (domes with sandy coves), bold cliffs (sheer walls, flat tops).
	- **Light:** "front" is today's `art.json` light. "back" (from behind left) gives lit tops, shaded walls, and shadows on the water.
	- **Palettes:** summer and painterly.
	- **Water:** depth bands dithered between colours, a surf line plus a broken second line, island shadows, and the game-grid crosses.
	- **Land details:** grass patches, streaks down the granite walls, a bright lip on cliff tops, and a rockweed band at the waterline.
	- Output: `art/_style_lab/out/sheet.png`.
- **Second pass, after Eric's feedback** ("sheets look a lot better; trees too big; coasts are always ledges; likes the water colours"):
	- Spruce drawn at 45, 55 and 65 % of its 6 m size, picked at random per tree.
	- **Shore variety:** broad noise along the coast makes about a third of it **sand beach** (the island steps back about 2.5 m behind a low ramp, with pale sandy shallows offshore) and a third **sloping pink granite slab**. The rest keeps each shape's own edge. All three shapes get this.
	- Palettes: `terrain-summer` sand is warmer and brighter; both palettes gain a `slab` ramp.
	- **Rocks:** low-poly boulders inside the land mesh, so they share its light and outline. They stay within about 2 m of the coast, more on slabs and fewer on beaches.
	- **Water texture:** small hand-drawn wave crests on open water (jittered grid, thicker offshore) and faint darker ripple dashes.
	- **Open:** rocks or awash ledges in open water would look good but read as obstacles. That needs a gameplay decision first.
- **Decided after the second pass:**
	- **Palette: painterly.**
	- **Island shape: a mix of ledges and cliffs.** Broad noise picks cliff or ledge along each stretch of coast, with a short blend between them. Beaches and slabs are laid on top, as before. Variants `mixed_painterly` (light from behind) and `mixed_painterly_front`.
	- **Later wish:** water animation in the manner of Sea of Stars (lapping shore foam, moving wave crests, glints).
- **Decided after the third look:**
	- **Trees: five coastal Maine species,** each with 2 or 3 sizes and a small colour shift:
		- red spruce (have it): dense inland forest, the most common;
		- balsam fir: a smooth, symmetric, bluer spire, mixed in with the spruce;
		- eastern white pine: taller and lopsided with flat plumes, standing alone above the canopy;
		- paper birch: white trunk and a round light crown, at forest edges and clearings;
		- pitch pine: short and twisted, on exposed ledges and headlands.
	- **The boat stays as it is.** Eric wants to judge it on the full screen with animations first.
	- **Light from the front for now.** It will be judged again once all the visual details are in.
- **Resolved since:** the direction is picked (above); maps are baked offline for now (section 13); the spruce has painterly colours, sizes and four companion species. Still open: tall cliffs hiding water a player needs to see.

## 13. Full game, steps 1 to 3 as built (2026-12-26)

**Step 1: trees.**

- `art/trees/` has `balsam_fir`, `white_pine`, `paper_birch` and `pitch_pine`, sharing mesh pieces in `art/trees/parts.py` (trunk, cone tier, lumpy blob).
- Each species has a painterly palette, and spruce gained one too (`spruce-painterly`).
- The models face the camera along x, so sideways spread goes along y.
- Trees are drawn at 45 to 75 % of life size, three shades each. In the forest: mostly spruce, about 30 % fir, 2 % white pine, and birch on the thin edges of clumps. Pitch pine stands alone on open ground near the coast. The mix is set in `pick_tree()` in the lab.

**Steps 2 and 3: bake, and the baked map in Godot.**

- **Bake:** `uv run python tools/bake_map.py 1 [seed ...]` writes `maps/standard_<seed>/` in about 20 s per map. It runs `tools/dump_board.gd`, then renders the whole board plus 3 blocks of sea round it with the chosen look.
	- It reuses the style lab's functions directly (marked `ponytail:`). Move them into their own module when the lab is retired.
	- Only seed 1 is baked so far.
- **Layers:**
	- `land.png`: land, rocks and trees, with alpha marking land.
	- `water.png`: per pixel, the distance from the coast (R, metres × 10), the island shadow (G) and the beach weight (B).
	- `depth.png`: per land pixel, the board row a boat must be south of to be drawn over it, as (row + margin) × 1000 = R × 256 + G.
	- `map.json`: the sizes, the camera and the board's land.
- **Changed from the plan:** land is not cut into strips, one per row. A depth layer plus a small boat shader (`presentation/occlude.gdshader`) hides exactly the part of a boat behind nearer land, which strips can't do for tall cliffs. Trees are baked into the land and its depth for now; they become sprites when they sway.
- **Camera:** elevation changed from 35° to 34.2289° (in `art/art.json` and `content/art.json`, which the pack loader checks against each other), so a block is exactly 32 × 18 px and the baked art lines up with the game grid. All assets were rebuilt.
- **Godot:**
	- `presentation/baked_map.gd` loads a map, checks that its land matches the regenerated board, and stacks water, an overlay for the grid (`overlay`, in world coordinates), then land. `occluder(at, board_y)` gives a boat its hiding material.
	- `presentation/water.gdshader` draws the water from its data layer, mirroring `water()` in the lab, with animation: breathing surf, a drifting broken second surf line, blinking glints, and wave crests that rise and fall.
	- `map_test` uses the baked map when the seed has one and falls back to slab tiles otherwise.
- **Checked:** `depth.png` survives Godot's import exactly, and the hiding rule cuts a boat at the waterline behind land to its south (a Python copy of the shader's test). It hasn't yet been seen live on a moving boat.

## 14. Full game, step 4 as built: rules engine version 0 (2026-12-26)

**Built** (all pure logic in `core/`, no nodes):

- `voyage.gd`: lays the voyage course over a generated board **without changing its land**, so the baked map stays valid. Marks and gates are cleared; the destination is the open blocks within 1.6 of `MapConfig.destination` (default (0.5, 0.1), where mark B was). It places 10 campsites (water blocks beside land, at least 7 apart, kept 5 from the start and destination) and 6 anchors (open sea, no land within 1 block, 8 apart). Each campsite faces its land (`land_dir`); `beach` is looks only. `fewest_turns()` is the fixed-wind check from start to destination.
- `game_config.gd`: every number, as plain data (energy 10, beat costs 2 and everything else 1, 12 wind cards, 3 spinnakers, hand limit 2, raft fee 2, deck counts).
- `game.gd`: the engine. `play(turn)` takes a `Turn` (held cards, wind cards, heading, spinnaker, camp, damp choice), refuses an illegal turn with a reason and leaves the game unchanged. The turn order is in the file header.
- `bot.gd`: the rollout computer player. Distance fields per wind (normal and tired) to the destination and to the nearest campsite, a one-turn greedy search, and simple rules for held cards. A limping boat (out of energy or ripped sail) heads for whichever is nearer, home or a camp.
- `tools/rollout.gd`: `godot --headless --path . -s tools/rollout.gd -- --games=200 --players=4 [--log] [--trace=K]` prints the balance report: rounds to the first and last finish, wins by seat, per-boat stats, cards drawn, and games that hit the round cap.
- `Rules.walk()` and `Rules.off_wind()` were split out of `Rules.path()` for the engine to reuse.

**Rule details Claude filled in** (placeholders; change any):

- Wind cards still turn the wind clockwise only, as in the original. Fog moves charge the moved boat's energy and don't trigger anchors.
- Out of energy (0) means −1 block and no spinnaker. Energy floors at 0, so a beat with 1 energy left still goes.
- Camping: end a move on a campsite and declare it. The next turn is the night (plus 1 for a ripped sail, plus 1 if the damp bag's night is chosen). The refill is fixed when you make camp and applied when you break camp; the sail is mended then.
- Camped boats don't blanket and can't be moved by fog. Other boats can't pass through them, only raft up by ending there.
- A held card drawn with a full hand is discarded (`ponytail:` note in `_draw`).
- One draw per anchor passed. The tow and oars trigger anchors and the destination.

**First rollouts, standard map seed 1** (200 games each, bots):

| | 4 players | 2 players |
| --- | --- | --- |
| Rounds to first finish | 8.8 (7 to 14) | 9.0 |
| Rounds to last finish | 12.3 | 10.0 |
| Seat 1 wins | 64 % | 80 % |
| Camps per boat | 0.0 | 0.0 |
| Moves out of energy | 1.1 | 0.4 |

- **The race is far too short:** about 10 rounds against a target of about 40. The course runs straight north, and the first player turns the wind to S, so everyone runs downwind under spinnaker.
- **Camping never happens:** 10 energy outlasts a 10-round race.
- **Seat 1 wins most:** whoever turns the wind first gets the run first. The wind only changes when someone spends a card, so once it's a run nobody changes it.
- **Starting-grid blanketing:** boats start side by side, so some seats are blanketed on turn 1.
- These point at the course shape (a longer, winding route, maybe across the map), natural wind shifts (section 4, idea 1), and a smaller energy budget. Balancing work, not yet decided.

## 15. Configs, setups and routes (decided 2026-12-27)

**Decided** (Eric agreed to Claude's proposal), before the replay viewer and balancing:

- **Three config types, each a named JSON file** under `configs/`:
	- `configs/maps/<name>.json`: land only (seed, size, noise, the spots kept open). This is what a bake depends on; `maps/<name>/` is its bake and keeps a copy of the config it was baked from.
	- `configs/voyages/<name>.json`: the route, campsites and anchors. Changing it never touches the baked art.
	- `configs/rules/<name>.json`: the game rules (`core/game_config.gd`).
- **A setup names one of each:** `configs/setups/<name>.json` = `{"map", "voyage", "rules"}`. Every tool takes `--setup=<name>` (default `standard`), and `--map=`, `--voyage=` or `--rules=` swaps one part.
- **Files list only what differs from the defaults** in the `.gd` class, so comparing two configs is a short diff. Unknown keys are an error. Since every file is a diff from the `.gd` defaults, **don't tune by changing a default**: that silently changes every config. Tune in the files.
- **A route is a list of areas to reach in order**, after the start: `[north]` is point to point, `[north, start]` is out and back. Each boat tracks its leg; reaching the last area finishes.
- **JSON, not Godot `.tres`:** the Python bake reads map configs too, and JSON is plain text to diff.
- **The replay viewer saves no replay files:** a game is fully set by setup + game seed + bot seed, so the viewer re-simulates it and animates each turn.

**Built (step 1 of section 15):**

- `configs/` holds `maps/standard_1.json`, `voyages/point_to_point.json` and `out_and_back.json`, `rules/v0.json`, and `setups/standard.json` (standard_1 + point_to_point + v0).
- `core/config_file.gd` loads a file onto a config object (ints, floats, vectors, typed arrays, the deck), `core/setup.gd` loads a setup with swaps and builds its board, and `core/voyage_config.gd` took the voyage settings out of `map_config.gd`.
- The engine tracks `Player.leg`; `board.legs` replaced `board.destination`. The bot's distance fields are chained per leg, so values on different legs compare, and so is its straight-line tiebreak. Without the chained tiebreak, boats never touched the turnaround.
- `bake_map.py` takes a map config name and copies the config into the bake folder; `map_test` takes `--map=` instead of `--seed=`.
- **Checked:** the 200-game rollout on `standard` matches the section 14 numbers exactly, the re-bake of `standard_1` is byte-identical, and 24 tests pass (new: legs in order, out and back, config loading and swaps).
- **First out-and-back rollout (bots, 200 games, 4 players):** fewest turns by fixed wind 31 to 40. First finish 34 rounds in every game, seat 3 wins all 200, 36 games hit the round cap, 1.7 camps and 34 tired moves per boat. These look wrong (no spread at all) and are the first thing to look at in the replay viewer.

**Built (step 2 of section 15): the replay viewer.**

- `presentation/replay.tscn`: re-plays game K exactly as `rollout.gd` plays it (rules seed K, bot seed K), takes the same setup arguments, and animates turn by turn on the baked map.
- Shows the route areas (TURN n, FINISH), campsites (tents) and anchors (red ?), boats tinted per seat with labels, a wind arrow, a HUD line per boat (leg, energy, wind cards, spinnakers, hand, camp or pot) and the last events.
- Controls: Space, Left/Right, Up/Down speed, Z zooms between the whole board and close on the boat to move, Home. `--turn=N --pause --zoom=close` for frame checks.
- `baked_map.gd` gained `move_occluder()`, so a moving boat keeps its hiding material.
- Boat theta is the hull heading (sheet: clockwise from up the screen). Checked: a NE move points NE.
- **Bot fix found with it:** a crippled boat (0 energy or ripped sail) now steers by a tired camp field (`to_camp_tired`). Point-to-point numbers are unchanged.

## 16. Rules v1: adrift, denser campsites, natural wind shifts (decided 2026-12-27)

**Decided** (Eric: "accept any recommendations that get us to a minimum playable version that's balanced and reasonable; tweak from there"):

- **Adrift at `drift_energy` 3** (section 15 item 3d; 2 was proposed, 3 chosen after the runs below). At 0 energy the turn is a forced drift 1 block downwind, +3 energy. A drift blocked by land or a boat still gains the energy, so no boat is ever pinned for good.
- **Denser campsites** on out and back: 24 sites, at least 4 blocks apart.
- **Natural wind shifts, by a weather track** (design manual section 3):
	- Each round, before seat 1's turn, the track advances 1 or 2 (random). When it reaches `shift_track`, the wind shifts and the track empties.
	- The size and direction of the next shift is drawn from a shuffled bag (`shift_bag`, in 45-degree steps, + clockwise): mostly 45, sometimes 90, either way. Refilled and reshuffled when empty, so a race can't be all calm or all chaos.
	- Everyone sees the track and the next shift (for the HUD later; the bot ignores the forecast for now).
	- Starting value: `shift_track` 7, about one shift every 5 rounds. 0 turns shifts off (v0).
- Wind cards still turn clockwise only.
- **Named files:** `configs/rules/v1.json`, `configs/voyages/out_and_back_v1.json`, `configs/setups/v1.json`. The `standard` setup stays as it was until v1's numbers are agreed.
- **Bot:** when the current wind's field can't finish from a state (a headwind trap), it scores by FAR plus the field averaged over all 8 winds (`mean_dest`), so it rests and positions while waiting for a shift. Small gain (camps up, fewer caps).
- `rollout.gd` now prints the median and 90th percentile next to the mean.

**Runs, `--setup=v1` (out_and_back_v1), 200 games, 4 players** (first and last finish as medians):

| drift / track / other | First | Last | Capped | Camps | Drifts | Seat wins 1/2/3/4 |
| --- | --- | --- | --- | --- | --- | --- |
| 2 / 7 | 39 | 83 | 2 | 2.1 | 15 | 67/38/55/40 |
| 2 / 5 | ~42 | ~80 | 0 | 2.0 | 14 | 71/46/47/36 |
| **3 / 7 (v1)** | **29** | **42** | **0** | 0.7 | 7 | 92/18/27/63 |
| 3 / 7, max energy 14 | 26 | 42 | 0 | 0.7 | 5 | 42/152/5/1 |
| 3 / 7, beat costs 3 | 46 | 100 | 21 | 1.7 | 20 | |
| 3 / 7, max 14, beat 3 | 33 | 61 | 2 | 1.4 | 9 | 96/24/36/44 |
| 3 / 7, max 20, costs 3/2/1/1 | 32 | 85 | 31 | 2.1 | 13 | |
| 3 / 7, rotate first seat each round | 30 | 44 | 0 | 0.8 | 7 | 113/35/27/25 |
| 3 / 7, no wind cards | 61 | 93 | 27 | | | 74/36/45/45 |

- **Chosen: drift 3, track 7.** A tight race (winner 29, last boat 42), nothing capped, wind cards all used (11.6 of 12). Wind wins over camping for the minimum version.
- **Camping rises only with a long tail:** in every run, more camps came with stragglers 40+ rounds behind. Bots camp when in trouble, not by plan. So camping stays below the 1-3 target (0.7) for now. To revisit: make a camp give more than energy (design manual section 2, "wake rested").
- **Seat 1 edge (46%) is not explained yet.** Ruled out: start position (reversed starts, seat 1 still wins), same-round finishes (only 15-23 games), the starting wind (random start wind, same pattern), blanketing (seat 4 is blanketed most and wins). Seats 2 and 3 drift about 30% more: they sail in winds a rival just set. Rotating the first seat made it worse (dropped). Likely partly the bot (it never turns the wind to spoil a rival, design manual section 1); judge again with people in hot seat.
- **Adversarial bots (`--spite=X`, rollout and replay):** when weighing a wind change the bot also scores X times the turns it saves the rivals. 200 games, v1 (medians):

	| spite | First | Last | Camps | Drifts | Blanketed | Seat wins 1/2/3/4 |
	| --- | --- | --- | --- | --- | --- | --- |
	| 0 | 29 | 42 | 0.7 | 7 | 1.3 | 92/18/27/63 |
	| 0.3 | 36 | 70 | 1.1 | 12 | 1.9 | 90/66/14/30 |
	| 1 | 75 | 85 | 0.8 | 20 | 4.5 | 54/70/44/32 |
	| 3 | 71 | 81 | 0.8 | 19 | 3.8 | 74/58/47/21 |

	- With spite, seats even out (seat 1 27-37%), but races take 2.5 times as long: a wind war burns everyone's cards and leaves them in headwinds. The seat 1 edge was mostly the self-only bot, as guessed.
	- Eric (2026-12-27): camping needs a much bigger incentive, or a bigger penalty for not camping. **Waiting on Eric's pick** from Claude's options:
		- **A. Nightfall (recommended):** every N rounds (about 10) night falls; the HUD counts down to dark. A boat not at a campsite then spends the night adrift: turn lost, drift downwind, no energy gain. About 3 camps in a 40-round race; the choice is push on to a better camp or stop early. Bot: fields gain a rounds-to-dark dimension (about 10 times the states, still feasible).
		- **B. Wake rested:** a camp also gives +1 block per move until the energy runs out. A reward, cheap for the bot. Add on top of A if nightfall feels like a chore.
		- **C. Weary when low:** below 3 energy every move is 1 block shorter. Small; probably not enough alone.
		- Ruled out: a smaller drift refill (1 or 2 traps boats upwind, section 15 item 3d).
	- Also proposed, not decided: a limit of 2 wind cards per turn (spite runs show wind wars), and the bot valuing anchors at the deck's average card value (it ignores them now: 0.9 cards drawn per boat).
- Next: a camping incentive (Eric's ask), then step 5 (mouse controls, hot seat), using `--setup=v1`.

## 17. Nightfall and boat upgrades (decided 2026-12-27, session 7)

**Decided** (Eric picked nightfall, with changes):

- **Nightfall, not too often.** Night falls at the end of every `night_every`-th round (trial values 12, 15, 20; aim for about 2 nights a race). Every boat on a campsite sleeps there; every boat at sea spends a **night at sea**: it drifts 1 block downwind and gains nothing. Nights cost no turns (everyone stops), so the price of a night at sea is what you miss.
- **Dusk:** in the last `dusk` rounds (3) before dark a boat may make camp at a campsite (after its move, or in place if it is already on one) and wait there for night. Claiming a site early costs distance; pushing on risks finding no free site. That is the competition. One boat per site; raft up still costs 2 wind cards.
- **Binary refill:** a night at camp is a full refill. Exposure (weather shore, lee shore) is dropped as too hard to read in play. `exposure_refill` stays only for the old v1 rules.
- **No daytime camping** when nightfall is on.
- **Boat upgrades (trial):** each night at camp gives one upgrade: +`upgrade_blocks` (1) on one point of sail (beat, beam reach, broad reach or run), each point at most once, at most `upgrades` in a race. The player picks at nightfall (each boat keeps an order of preference; the UI will ask). If camping for upgrades works, the energy budget can go (all energy costs 0), leaving the core: camp to upgrade, navigate the wind and tides, the luck cards and the other boats.
- **Rollouts decide the configuration** to propose: nightfall with energy, nightfall with upgrades and no energy, and both. Measures: camps and nights at sea per boat, raft-ups, race length, capped games, seat wins.
- Card side effects under nightfall: Ripped sail costs one lost turn the next morning; Damp sleeping bag halves that night's refill.
- Bot: fields gain a moves-before-dark dimension and, with upgrades, one set of fields per upgrade count, chained like legs. The bot always upgrades in the order beat, reach, broad, run (people may choose differently).

**Built (session 7):** `night_every`, `dusk`, `sea_skip`, `upgrades`, `upgrade_blocks` in `game_config.gd`; `Game.rounds_to_dark()`, `_nightfall()`, `Player.bonus` and `Player.plan`; stats `nights_at_sea` and `rafts`. All off by default, so v0/v1 are unchanged (26 tests pass). The bot's fields are weighted now (a night at sea costs 1 + `sea_skip`). Trial files: `configs/rules/_trial_*.json`, `configs/voyages/_trial_out_and_back_40.json` (40 sites, spacing 3).

**Runs** (`--setup=v1`, out and back, 200 games, 4 players; medians for finishes; per boat for camps and nights at sea). "u" = upgrades (3), no energy; "n" = nightfall with energy and drift 3; "b" = both. sN = `sea_skip` N.

| Rules | Sites | First | Last | Camps | At sea | Seat wins 1/2/3/4 |
| --- | --- | --- | --- | --- | --- | --- |
| v1 (no night) | 24 | 29 | 44 | 0.7 | | 98/37/7/58 |
| n15 | 24 | 32 | 47 | 0.4 | 1.9 | 60/72/16/52 |
| u15 | 24 | 27 | 33 | 0.6 | 0.9 | 72/40/69/19 |
| b15 | 24 | 32 | 55 | 0.9 | 1.6 | 33/81/24/62 |
| n15 s2 | 24 | 38 | 65 | 0.8 | 2.2 | 60/59/17/64 |
| u15 s2 | 24 | 29 | 38 | 0.9 | 0.9 | 93/49/28/30 |
| n15 s1 | 40 | 32 | 63 | 1.1 | 1.5 | 66/27/58/49 |
| b15 s1 | 40 | 29 | 40 | 1.2 | 0.6 | 62/76/8/54 |
| u15 s2 | 40 | 25 | 34 | 1.0 | 0.5 | 63/110/19/8 |
| u12 s2 | 40 | 27 | 32 | 1.2 | 0.8 | 95/19/13/73 |
| u10 s2 | 40 | 25 | 33 | 1.4 | 0.9 | 153/18/16/13 |
| b12 s2 | 40 | 30 | 47 | 1.5 | 1.2 | 86/77/18/19 |

- **A 1-block night drift is no penalty:** with `sea_skip` 0 the bots take the night at sea over a detour (camps 0.1 to 1.0).
- **Too few sites near the route:** at 24 sites, boats beating up the middle in a column contest the same few sites and the late ones spend the night at sea. 40 sites lift camps to about 1 per night (most boats camp the first night).
- **The race is short for nights:** 25 to 35 rounds gives 1 to 2 nights at `night_every` 12 to 15; the second night falls near the finish, where boats push on. 2 to 3 camps needs a longer race or more frequent nights.
- **Upgrades without energy give the cleanest race:** 25 to 34 rounds, no caps, no drifting, small spread. Energy adds stragglers (last finish 47 to 65).
- **New seat-1 edge from nightfall:** night falls at the end of a round, so seat 1 moves first at every dusk and gets first pick of campsites. More nights, bigger edge (u10: seat 1 wins 77%).
- Side note: anchors drew almost no cards with 40 sites (cards 0.0 per boat). To check: the sites may crowd out anchor placement.

**Camping for upgrades only (Eric, session 7):** no energy (all costs 0), no nightfall. Camping is daytime again: stop at a campsite, lose the next turn (the night), gain the next upgrade. The order is one rule for every boat, `upgrade_order` in `game_config.gd` (replaces the per-boat plan). Trial files `configs/rules/_trial_camp_{up,down}_{3,4}.json`; up = beat, reach, broad, run; down = the reverse. 200 games, medians:

| Order, upgrades | Sites | First | Last | Camps | Wind cards spent | Seat wins 1/2/3/4 |
| --- | --- | --- | --- | --- | --- | --- |
| up, 3 or 4 (identical) | 24 | 24 | 31 | 1.1 | 4.1 | 60/76/43/21 |
| up, 3 or 4 | 40 | 23 | 30 | 1.2 | 4.0 | 51/98/27/24 |
| down, 3 | 24 | 23 | 37 | 0.9 | 9.4 | 74/65/40/21 |
| down, 3 | 40 | 24 | 37 | 1.1 | 8.9 | 114/52/25/9 |
| **down, 4** | **24** | **30** | **43** | **2.6** | 7.8 | **55/62/28/55** |
| down, 4 | 40 | 25 | 36 | 1.9 | 8.2 | 111/21/9/59 |

- **The beat upgrade is the prize.** It doubles upwind speed (1 block to 2). Upwind first, boats camp once for it and never again: later upgrades aren't worth a turn, so 3 and 4 upgrades play the same. Beating at 2 also makes the wind matter less (4 wind cards spent of 12).
- **Downwind first with 4 upgrades makes a ladder:** run, broad, reach, then the beat last, so a boat camps through the cheap ones to reach it. 2.6 camps per boat (in target), a 30-to-43-round race, the best seat spread so far (seat 1 at 28%), wind still contested (7.8 cards).
- 40 sites made it worse here (more camps close to the start, a faster race, seat 1 at 55%). Anchors drew almost no cards with 40 sites, which changes games too; still to check.
- **Decided (Eric, 2026-12-27): rules v2 = downwind first, 4 upgrades, 24 sites, no energy, no nightfall.** Files: `configs/rules/v2.json`, `configs/setups/v2.json` (map standard_1, voyage out_and_back_v1). Use `--setup=v2` from now on. Nightfall, energy and the `_trial_*` files stay in the code and configs for later trials.

## 18. Step 5: grid, move preview, camera, more boats (proposed 2026-12-27, session 8)

**Trial built (replay viewer only):** `--grid=N` (0 none, 1 corner ticks, 2 thin lines, 3 checker, 4 centre dots, 5 lines fading out about 6 blocks from the boat to move) and `--hover=H` (preview heading H for the next boat: every landing block outlined faintly, the hovered path filled, its landing block filled and outlined, in the seat colour). The preview uses `Rules.path`, so it ignores upgrades and other boats; the play scene will use `Game.move_path`. Example: `godot --path . res://presentation/replay.tscn -- --setup=v2 --game=1 --turn=12 --pause --zoom=close --grid=5 --hover=4`.

Also `--grid=6` (rounded outlines with a gap, fading like 5) and `--grid=7` (rounded faint fill); with 6 or 7 the preview boxes are rounded too.

**Decided (Eric, session 8):**

- **Grid:** style 5, the grid fading out around the boat to move, shown only on your own turn. **Picked: style 7, rounded faint fill.** To fix: the squares look lopsided. Likely cause: `r.grow(-1.5)` puts the edges on half pixels and the StyleBox draws without anti-aliasing, so the corners round unevenly; use whole-pixel rects (for example grow by 2) and check each corner at 3× zoom. The blocks themselves stay 32 × 18 (the map's foreshortening), so the squares are wide by design.
- **Move preview:** only legal moves appear; illegal headings are not drawn at all. With the mouse within a radius of the boat, the move offered is the legal heading closest to the angle from the boat to the mouse (measured in block units, so diagonals follow the 32 × 18 block diagonals), with its path and landing block lit. Click to confirm. Outside that radius the mouse is free: click, drag to pan, and wheel to zoom. Later, wind cards redraw the preview.
- **Camera, as proposed:** one `Camera2D` in place of moving `_world`, tweened in position and zoom with ease in-out. Hand-offs between boats: a plain pan if the next boat is on screen; otherwise a hop (zoom out until both boats fit, pan, zoom in), 0.6 to 1.2 s scaled by distance, skippable with a click. The camp cutscene zooms in on the campsite (about 2×), plays day to night, and the same hop takes the camera on.
- **Boats:** a John Welsford Walkabout, a Gary Dierking wa'apa, a Phil Bolger Micro, and the Mirror (the Mudskipper) with Sere's colours. Cosmetic first (one per seat, replacing the tint hack in `LOOKS`). **Each boat gets its own strongly contrasting hull and sail colours, and only one boat has white sails.** different stats only later, after rollouts. Each needs 16 headings, sail and camp states (beached or at anchor with the boom tent); build the wind axis into new sheets from the start (the sail issue parked in step 5).
- **Order (agreed):** the step 5 play scene (mouse moves, preview, grid, hot seat, camera, boat glide) on the Mirror first; then the three new boats.

**Play scene build plan (agreed with Eric, session 9):**

- **Seats:** N players, M humans, N − M bots, set on the command line (`--players=N --humans=M`; humans take seats 1 to M) on top of the usual setup arguments, so any mix is a config away. Humans share the machine (hot seat).
- **Slices, each frame-checked:** (1) a shared board view taken out of `replay.gd` (baked map, course, boat sprites with occluders, wind arrow) that the replay viewer and play scene both use; grid style 7 fixed to **symmetric rounded squares or rectangles** (whole-pixel rects, every corner the same). (2) The play scene core: mouse heading preview through `Game.move_path`, click to confirm, the fading grid on a human's turn, forced passes skipped with a log line, boat glide. (3) The `Camera2D` with pan, hop, drag and wheel zoom. (4) Turn extras as keys plus a HUD readout first: spinnaker toggle, wind cards +/− (the preview redraws), a camp prompt on a campsite landing. (5) The camp cutscene, then the three new boats.
- **Held Sailors' Luck cards:** dealt and shown in the HUD but not playable by humans in the first build; their UI (fog's targeting especially) gets its own discussion once moving feels right.

**Built (session 9), slices 1 and 2:**

- `presentation/board_view.gd`: the baked map, course, boats (`place_boat` glides one straight move), and the grid and move preview (`grid_at`, `moves`, `hovered`, `tint`). The replay viewer uses it; its trial styles are gone (`--grid=1` turns on the chosen style, `--hover=H` stays). Rounded boxes are pixel masks rasterised from the shape (pixel centres tested against a rounded rect), so every corner is identical; StyleBoxFlat is no longer used.
- `presentation/play.tscn`: `godot --path . res://presentation/play.tscn -- --setup=v2 --players=4 --humans=1 [--game=K]`. Mouse within 4 blocks of your boat aims (legal headings only, nearest angle in block units, `pick_heading`, tested in `tests/test_play.gd`), click sails. Bots and forced passes play after a 0.35 s pause; boats glide 0.6 s. The camera snaps to the boat to move (slice 3 replaces it). No spinnaker, wind cards or camping for people yet (slice 4). `--aim=DX,DY` fixes the mouse for frame checks.

**Eric's playtest notes and decisions (session 9):**

- **Aim radius is a circle on screen** (it was 4 blocks in block units, an ellipse 128 × 72 px, so it reached further across than up and down). The heading picked is still the nearest angle in block units.
- **Illegal headings show red** (this replaces "illegal headings are not drawn at all"). The mouse picks the nearest of all 8 headings; an illegal one lights the block next to the boat that way in red, and a click does nothing. That way there are no dead zones where the mouse does nothing.
- **Runway lights:** the hovered move's tiles stay lit and a brighter pulse runs from the boat along the path to the landing block, then a longer pause, then again.
- **Marks are buoys, rounded by colour (rule decided, not built):** as in the original game, a mark must be rounded, **red to port, green to starboard**, with a curved arrow above the buoy showing the way round. Each turn area gets a buoy at its centre, drawn larger than the map test's placeholder can. The engine, bots and rollouts for rounding come as their own step after the camera (it needs balancing per mark: which colour where). Until then the buoys and arrows are drawn but not enforced, and every mark is red.
- **Blanketing cue:** every sailing boat casts a faint wind shadow on the block directly downwind of it (where it would blanket a boat). A boat in an opponent's shadow is marked becalmed, and the HUD says who blankets whom. Later, with the new boat sheets: a **luffing sail and noticeably less heel** on the blanketed boat's sprite.
- **Spinnaker:** the HUD shows a raised spinnaker; a sprite for it comes with the new boat sheets.

**Built (session 9), playtest fixes and slice 3 (camera):**

- Aim radius 110 screen px (a circle at any zoom); the nearest of all 8 headings is picked, and an illegal one is shown as a red box on the next block. Runway pulse: `PULSE_STEP` 0.08 s per tile, `PULSE_REST` 0.7 s (board_view.gd, `pulse_at`, tested).
- Buoys: a red can with a white band and a curved arrow over it (anticlockwise seen from above = to port), at each turn area's centre; FINISH keeps its label.
- Wind shadows: a dark rounded patch on the block downwind of every sailing boat; a blanketed boat's label reads "P2 becalmed"; the HUD lists "blanketed by" and "blanketing", and "spinnaker up".
- Camera: a `Camera2D` in play.gd. It rides along with the gliding boat, then hands off to the next boat to move: a 0.45 s pan if that boat is on screen, else a hop (pull back until both fit, blended in 1/zoom; 0.6 to 1.2 s by distance; `hop_frame`, tested). Bots wait until the camera arrives. A click skips a camera move. Away from your boat, left-drag pans and the wheel zooms (0.5× to 2×; hops come back to your zoom). Forced passes get no hand-off, so the camera doesn't visit a camped boat just to watch it pass.
- **Next:** Eric tries the camera; then slice 4 (spinnaker, wind cards, camp prompt), and the rounding rule as its own step.

**Eric's second playtest notes (session 9, end; not built yet, take these first next session):**

Quick fixes, decided:

- **Drop the white route rectangles** under the buoys and the finish (`ROUTE` fill in board_view.gd). The finish then needs its own marker (see icons below).
- **Number or letter the buoys** to show the order to sail them (the map test's buoys had letters A, B, C).
- **Show whose turn it is** on the board, not only by `>` in the HUD. Not designed yet; options to bring to Eric: a seat-coloured ring or pulse under the boat to move, a small bobbing marker above it, or the move grid alone (people only).
- **No "becalmed" text after the label.** The wind shadow stays; the blanketed boat's cue moves to the sprite (luffing sail, less heel, with the new boat sheets).
- **The P1..P4 labels may go** once the four boats look distinct (the new boat sheets). They crowd the board.

**Built (session 10):** route rectangles gone; buoys lettered A, B, C beside the can (`_buoy`'s `letter`); the finish is a small chequered flag on a pole (`_finish_flag`, no text); the "becalmed" label note removed (`set_note` gone; the HUD's blanketed by / blanketing lines stay).

**Whose-turn cue (Eric picked, built session 10):** a soft ring in the seat colour on the water under the boat to move, breathing slowly (`ring_at`, `RING_PERIOD` 1.6 s), for bots too; hidden while a boat glides or the camera moves. Maybe later (Eric: "let's see"): the boat bobs or animates on its turn.

**Slice 4 built (session 10):** keys on a person's turn, with a HUD readout after the prompt. **S** toggles "raise a spinnaker", applied only when the aimed move is a broad reach or run and the boat has one; **+ / −** spend wind cards (0 up to the cards held, at most 7), and the wind arrow, the HUD's wind and the move preview all turn with them; **C** toggles camping, and the HUD offers "[C] campsite here" only when the aimed move lands on a campsite. The choices reset after each move. `Play.human_turn` builds the turn and its path, so the preview and the click always agree (tested in `test_game.gd`). No legal heading (original rules: spend wind cards, then move if any heading is legal, else lose the turn): a person's turn passes by itself only if no wind their cards can reach opens a heading (`Play.can_move`, tested); otherwise the HUD says "no heading in this wind: [+] turn it, or [Enter] pass", and Enter spends the chosen cards and passes. Not done: held Sailors' Luck cards (own discussion), the camp cutscene (slice 5).

Open problems, to discuss:

- **Crowding and overlap:** boats stacked in neighbouring blocks, labels and markers overlap, and boats behind islands get lost (the occluder hides them). Ideas to bring: a silhouette or outline of the boat drawn through the land when occluded (a common trick: draw the hidden part flat in the seat colour), dropping the labels, smaller markers, and nudging stacked sprites.
- **Better icons, later:** Sailors' Luck anchors (now a red "?" circle), the finish line, the buoy letters and all label text (a pixel font instead of Godot's fallback font), and campsites.
- **Sites must make sense on the land:** Eric said "anchor sites should be beaches or clear little coves, not randomly placed; mold the islands so, even on procedural maps." Confirm which he means: the campsites (tents, where a boat anchors or beaches overnight; most likely) or the Sailors' Luck anchors (open water now). Either way, the generator should shape a cove or beach where a site goes (map_gen.gd and voyage.gd; baked maps need re-baking), not drop sites on any shore block. Note `make_site` already has a ponytail note that its beach test doesn't match the baked art's beaches.

## 19. Wind you can see, and calmer water (ideas, Eric, session 10; not decided)

Noted to discuss before building. Most of it hangs on one thing: the wind direction reaching the art (today only the hull heading is right; see section 18, boats).

- **Sail trim per heading and tack:** every one of the 16 hull headings needs each trim (close-hauled, close reach, beam reach, broad reach, run; spinnaker on the runs), on both tacks (boom to port or to starboard by which side the wind comes from), chosen from the heading and the wind. This is the "wind axis" planned for the new boat sheets: build it into them from the start, so 16 headings × 5 trims × 2 tacks per boat (a mirror cannot halve it: the map is foreshortened and lit from one side). Also the blanketed boat's luffing sail and lighter heel (section 18).
- **Spinnaker sprites:** the spinnaker up at every point of sail it flies on (broad reach and run, both tacks), for all 16 headings of every boat.
- **Turn animations (Eric: "the next big tests"):** in-between frames when a boat changes heading: the hull swinging through the headings between, and the boom coming across on a tack or gybe. Needs the sheets to hold the in-between trims and a short sequence player in board_view (today a boat snaps to its new heading at the start of the glide).
- **Wind indicator:** bigger, a full dial with all 8 directions marked and a needle or arrow that swings (eased) when the wind shifts or wind cards are previewed, instead of jumping.
- **Wind cues on the board:** (a) sail trims change on every boat when the wind shifts (comes free with the item above); (b) the occasional cloud shadows drift downwind; (c) trees sway, leaning downwind. Open: tree sway is probably a vertex or UV shader on the baked tree layer (needs the trees as their own layer or mask in the bake, with a weight that is 0 at the trunk base); check what the bake keeps separate (tools/bake_map.py, pixgen).
- **Open-water waves:** too crowded now (the crest marks in `presentation/water.gdshader`, one per 26 px cell). Keep the coastal waves as they are; make the open-water marks the same style as the coastal ones, and fewer and fainter.
- **Depth contours:** they follow the island outlines too closely. Vary them: noise on the depth field before contouring, so bands widen and narrow and some shoals and deep holes stand on their own (bake side: tools/bake_map.py and pixgen's contour code); re-bake the preset maps.

- **Cliffs and rocks (roadmap, later):** the cliffs are too jagged and not textured enough. Read the manual first: `/Users/eric/Desktop/gamedev/manual/manual.md` section 6 "Granite: edges, cracks and moss" (edge highlights, suggested cracks in the light faces, moss as same-brightness greens, softer in-between colours at edges, contact shadows) and its notes on rock showing below the waterline; then propose changes to the terrain pass (art/terrain, pixgen) and smoother cliff outlines, judged on re-bakes.

**Decided (Eric, session 10): next is the full Mirror sheet** (as the first test of the new boat sheets, before the other three boats): all 16 headings × every trim × both tacks, spinnaker sets, the blanketed luff, and turn animations (hull swinging through headings, boom coming across on a tack or gybe), wired into board_view so trims follow the wind. Plan it with Eric first (frame count, how pixgen renders sails per trim, how the animation player sequences frames).

**Mirror sheet plan (decided, Eric, session 11):**

- The game only rests on 8 headings × 8 winds (angle off the wind 0, ±45, ±90, ±135, 180); the 22.5° in-betweens show only in turns and wind shifts. Rendering is cheap (98 frames in under a second).
- **Exact angle, not trim bands.** State `sail`: axes `heading` (16, clockwise from up the screen) × `wind` (angle off the wind, signed by tack: positive = wind over the port bow, sails to starboard; 17 values, with both +180 and −180 so a dead run keeps its boom side) × `luff` (0/1: blanketed, sails flapping on their own side, less heel). The trim comes from the angle (`pose()` in model.py).
- State `spin`: heading × wind (|angle| ≥ 112.5, both tacks) × `fill` (0.25, 0.5, 0.75, 1). **The spinnaker animates going up and coming down** through the fill frames (manual section 11: narrower as it goes up, hold the last frame).
- State `gybe`: heading × `boom` (in-between boom angles as it crosses at a run) × `spin` (0/1). A tack needs no extra frames: it passes through the head-to-wind frames, where the boom is central.
- **Turn first, then glide.** board_view keeps each boat's pose and plays a sequence when the target changes: the hull steps 22.5° at a time the shorter way, the angle following the wind, with the gybe frames put in where the boom crosses at a run; uneven frame times (hold, smear as the boom crosses, settle). The glide waits until the turn has played. A wind shift uses the same sequence, so every boat's trim eases to the new wind.
- Previewing wind cards (+ / −) previews the trim on every boat (Claude's default; Eric didn't answer, to confirm).
- pixgen change: sheets wrap rows at 8192 px so a state with hundreds of frames fits a GPU texture (layouts under that width are unchanged).

**Built (session 11):** `model.py` takes `heading` and `wind` apart (plus `luff`, a `spinnaker()` with a `fill` hoist, and gybe boom frames); `spec.json` has the three states, 1184 frames per palette (sheet 8192 × 680); the canvas grew to 64 × 68, pivot (32, 50), because the spinnaker reaches 48 px above the waterline. Spinnaker colours, to judge: gold on Sere's boat, off-white on classic (a new `spinnaker` ramp in each palette). pixgen's `sheet_layout` wraps at `MAX_WIDTH` 8192 (pytest added). board_view: `place_boat(..., wind, spin, luff)`, `turn_frames()` (tested in `test_play.gd`: shorter way, tack without boom frames, gybe with them, trim then hoist), `busy()`; play.gd and replay.gd hold the glide while a boat turns; play previews trims for the wind cards chosen. Not done: blanketed luff in the replay (play only), luff with the spinnaker up (shows full), a gybe overshoot frame, frame times in the spec (constants in board_view for now). For Eric to judge: the trims and the spinnaker in play, and the turn timings (`HULL_STEP`, `TRIM_STEP`, `GYBE`, `HOIST`, `DOUSE`).

**Eric's notes on it, and what was done (session 11):**

- **Spinnaker tied at the masthead** (its head climbs the mast during the hoist), **the jib comes down while it flies** (every spin, spinluff and spin-gybe frame), and **fuller**: a bigger forward belly with broad shoulders, the luff and leech bowing out sideways so it reads as a balloon from behind too, and more shading (`soft_parts` 0.25 + 0.8 × light).
- **Luffing animates:** `sail`'s `luff` axis is now 0 (drawing) or 1..3, a loop of a wave running along the main and jib; new state `spinluff` (heading × wind × luff 1..3) has the spinnaker's luff curling in and its belly collapsing and refilling. board_view loops them (`LUFF_TIMES` 0.12 / 0.07 / 0.1 s, each boat offset) for blanketed boats and for any boat head to wind (inside `IRONS`, 35°). 2145 frames per palette.
- **Aiming reach:** the circle in which the mouse aims now reaches one block past the farthest landing block of any legal move (at least `PICK_RADIUS`), so a spinnaker run can be aimed at its end.
- **One block of padding off land:** decided, see section 20.
- **Second round (Eric):** the spinnaker's head now goes to the top of the rig, the gunter yard's peak (the mainsail's head), not the lower mast's top where the jib is hoisted. Polar sheet: `uv run python tools/boat_polar.py <out.png>` (both palettes, wind from the top, spinnaker up where it flies). "Luff when the wind turns onto your bow" is already covered: any boat resting inside `IRONS` (35° off the wind) plays the luff loop, whether it got there by turning or by a wind shift.

## 20. Shore padding, coves, currents and a bigger map (decided in outline, Eric, session 11; plan before building)

Eric's direction, to turn into a plan with him in the next session:

1. **One block of padding off land:** water blocks next to land are closed to sailing, so boats never sit against rocks or cliffs. **Campsites stay open as exceptions**, which makes them distinct detours.
2. **Campsites in coves and bays:** the generator shapes a cove, beach or bay where each site goes, so the land itself invites you in and reads logically, not just the tent marker (ties to the open "sites must make sense on the land" problem in section 18; `make_site` in voyage.gd, map_gen.gd; baked maps need re-baking).
3. **Wider channels:** today the generator guarantees 2-wide channels (`test_channels_at_least_two_wide`); padding needs them wider (at least 4 open blocks wall to wall, so 2 sailable).
4. **Current as a function of channel width:** weak but present in open water, stronger the narrower the gap between islands (the "tides" idea of section 10, now with a rule for its strength). Rule design (direction, how it moves a boat, tidal cycle or not) still to discuss.
5. **A new, somewhat larger map, playable like the original game:** start leaving a bay at the bottom right, round marks A, B, C to port, a central island with smaller islands round it making channels and route choices. Probably a hand-shaped preset in `configs/maps/` (or a generator mode), re-baked; then rollouts to check length and balance.
6. **Camera rule round the central island (idea):** when the island would hide the boat on its far side, rotate or shift the camera. Note: the map is baked from one view direction with lighting and foreshortening, so true rotation needs bakes from other directions; cheaper options are a silhouette of the boat drawn through the land, or panning the camera so the boat isn't behind the island. Discuss.

Suggested order: (5) the map layout first, with (1) and (3) built into it, then (2) coves for its campsites, then (4) currents (a rules change, with rollouts), then (6) once boats sail behind the central island.

## 21. Two rule changes and the roadmap from here (decided, Eric, session 11)

**Rule changes, decided (build first, then rollouts to compare with v2):**

1. **No revisiting a campsite in the same leg:** a campsite can be used once per player per leg. After a boat camps at a site, that site is closed to that boat until it rounds the next mark (starts its next leg); then it opens to it again. Other boats are unaffected. Engine: a per-player set of used sites, cleared when `Player.leg` advances; `move_path`'s camp check and the HUD's "[C] campsite here" offer respect it; the bot's camp fields must skip used sites (per player).
2. **Partial moves replace "the full distance or not at all":** if a heading is blocked partway (land, a mark, the board edge or another boat; boats still can't be passed through), the boat sails as far as it can in that direction and stops before the block. A heading is illegal only if not even one block is open (or it is straight upwind). This changes `Rules.walk` / `Rules.path`, `Game.legal_headings` and `move_path`, the bot's distance fields (a move now always reaches its last open block), `Course.fewest_turns`, and the play preview (a shortened path). Open details to settle while building: the corner-squeeze rule stays (it stops the boat before the squeeze); energy and spinnaker use are as for the full move; a shortened move that ends on a campsite may camp.

**Built (session 12, 2026-12-27):**

- **Partial moves:** `Rules.walk` stops before the first closed block (land, mark, board edge, boat, corner squeeze) instead of failing; empty only if the first step is closed. Everything that walks follows: `move_path`, `legal_headings`, `Course.fewest_turns`, the bot's fields, replay arrows, the play preview. The Lobsterman tow and Fog settles stop short too. Settled: a camped boat stops you before it; you may raft up only when its site is where your move ends anyway, not by stopping short on purpose.
- **Campsites once per leg:** `Player.used_sites`, cleared when `p.leg` advances; `Game.can_camp(i, s)`; `_camp` refuses a used site ("already camped here on this leg"), raft-ups included; under nightfall a used site sleeps as a night at sea. The play HUD only offers "[C]" at a free site, and the board draws the mover's used sites as grey tents (`board_view.closed_sites`).
- **Bot (Eric chose the correct option, b):** the bot's fields leave out the sites a player has really used on its leg (`_custom_fields`, built when first needed and cached by upgrades, leg and used set, across games), and after a camp the boat must sail on before camping again (`moveon`). A field can still imagine sailing away from a site and coming back to it (2+ turns, about the next site's cost); the bot replans after every real camp. Costs little: the 200-game v2 rollout takes 40 s against 34 s.
- Tests: partial moves (land, boat, edge, squeeze), once per leg, camped boat blocking; 38 pass.

**Rollouts, v2, 200 games, 4 players:**

| | First finish | Last finish | Capped | Camps per boat | Wind cards spent | Seat wins 1/2/3/4 |
| --- | --- | --- | --- | --- | --- | --- |
| before (old bot, revisits allowed) | 30.1 | 44.0 | 0 | 2.6 | 7.8 | 55/62/28/55 |
| once per leg, full moves (check) | 24.8 | 30.8 | 0 | 0.1 | 5.1 | 71/80/34/15 |
| **once per leg + partial moves (now)** | 21.5 | 29.4 | 0 | **0.0** | 6.4 | **11/185/4/0** |

**Findings, for Eric (not decided):**

1. **Camping is dead under v2 once revisits are gone.** The old 2.6 camps were the hovering bug: 4 upgrades for 4 nights at one site, no detour. Honestly priced, a chain of camps at different sites does save turns under a fixed wind (up to 6 from the start), but the bot steers by the best wind its cards can buy, and in those winds the upgrades are worth about their nights plus detours. The upgrade order (run, broad, beam, beat) puts the big gain (beat 1 to 2 blocks) last, behind three small ones. Levers: the beat upgrade first, bigger upgrades, or upgrades that come with something else (wind cards back).
2. **Partial moves let a leader block a channel.** All boats queue in one column up the x = 30 channel and are stopped short behind the boat ahead; before, a blocked heading was illegal and they took another line. Seat 2 wins because seat 1 spends wind cards on turn 1 and hands it a spinnaker run (it led the old table too), and then nobody can pass. Options: let boats pass through each other (stop only on land and marks), more start-area room, or keep it (blocking as tactics) and fix the seat-2 handoff.

**Spinnaker colours:** fine as they are (Eric).

**Roadmap, in Eric's order:**

1. The two rule changes above.
2. **More boats:** the other three boat models on the Mirror's sheet layout (sail, spin, spinluff, gybe states; contrasting colours; section 18's four-boat plan).
3. **The rest of section 19:** wind dial, wind cues (cloud shadows, tree sway), calmer open-water waves, varied depth contours, cliffs and rocks.
4. **Section 20:** the new somewhat larger map like the original, shore padding with campsites in coves and bays, wider channels, currents set by channel width, the camera rule for the central island.
5. **Menus:** a pause menu and a main menu.
6. **Visual polish:** more detail in rocks, water and trees; wildlife (section 10's list); new icons for anchorages and the Sailors' Luck cards (section 18, better icons); generally prettier.
7. **Remove the scrolling text on the left of the screen** (the HUD and event lines in play), replacing what players need with the proper interface (manual section 10: draw it from a list of what players need each turn).

Order to bring to Eric for the rest: the water and contour fixes are bake and shader work that stand alone (quick wins); the dial next; sail trim with the new boat sheets (slice 5); tree sway and clouds last.

## 22. Blocking, predictable wind, and camping as resupply (discussion, session 12; decided, Eric, session 13)

Eric's questions after the session 12 rollouts, with Claude's views. Settle these first next session, then build and roll out.

1. **Leader blocking a channel: keep it as a tactic.** Blocking is a fair move when there is another way round. The fault is the map: the standard_1 start funnels everyone into one channel (x = 30). The fix belongs in the section 20 map: start in open water, at least two route choices round each island, and stretches of open water where you can let it rip. Until then, judge seat balance on a map that has those.
2. **Wind: too much control, too little to plan around.** Each boat starts with 12 wind cards (48 between four boats), and the natural shift goes randomly ±1 or ±2. So a boat can usually buy the wind it wants, and the route is decided turn by turn instead of planned. In the original the wind started from a fixed direction and only turned one way. Claude's proposal:
	- **Shifts veer only one way (clockwise), on the visible track,** like a front passing through (SW, then W, then NW). Then everyone can see which headings get better or worse as the race goes on, and timing becomes a skill: which side of the island to take and when to cash in a run. The direction a leg favours changes over the race, which is the "worth more early than late" point.
	- **Far fewer wind cards** (about 3 to 4 to start), so each turn of the wind is a real decision. That also shrinks the seat 2 handoff: seat 1 spending a card for itself and handing seat 2 a run happens less.
3. **Camping as resupply, Eric's idea: Claude is for it.** Start with few wind cards and 0 or 1 spinnaker. Each camp, choose one: refill wind cards to N, **or** +1 spinnaker (maybe a third option: an upgrade, or drop upgrades altogether to keep the rules small). Why it should help:
	- it makes camping a real choice of *where* and *when*, not only *whether*;
	- it ties the three systems together (wind, spinnaker, camps);
	- choosing what to restock makes boats differ, and you can read rivals' plans from their picks.
	
	Risk: "almost mandatory" camping turns into a chore if sites sit off the routes. Section 20's coves along the routes, plus a cost of 1 lost turn, keep it a decision. The rollouts should check that camps per boat is 1 to 3 and the spread of finishes.
4. **Bot work it needs:** the bot's fields hold no wind cards or spinnakers, so they can't see the value of a restock. Two ways: a price per card in turns, measured from rollouts (cheap), or put a small card count in the state (wind cards 0 to 4: five times the states, fine for v2 with energy off). Pick one when the rules are settled.
5. **Fun is Eric's call.** The rollouts can show whether boats camp and whether seats are balanced, not whether it is fun: playtest a hot-seat game on the new rules before tuning further.

Suggested order: decide items 2 and 3 → a `v3` rules config (veering track, few wind cards, the restock choice) → bot item 4 → rollouts on standard_1 → section 20's map with open water and multiple channels, then judge blocking (item 1) there.

## 23. Start and finish, and the bots (Eric, session 12; decided session 13, bots superseded by section 24)

**Start and finish, Eric's direction:**

- **The original had one start/finish square that you had to pass through, and the finish could only be entered from 6 of the 8 directions** (the two side directions blocked). Claude's reading: the square stands for the gap in a real finish line between two marks (committee boat and pin), and the blocked sides are those marks, so you have to cross the line, not slide along it. It also makes boats fight over one square near the end (blanketing, blocking), and nobody can finish at the same moment. Not known whether the start had the same rule.
- **Decided (Eric):**
	- a **starting line that every boat must cross**;
	- the **starting grid is a straight line behind the start square, never stacked** (no two boats in one block, and no boat directly downwind of another);
	- **boats are placed on that line in a random order every game;**
	- start and finish can be the same square (standard map, out and back) or different (a linear race in later maps).
- **To test with rollouts before deciding:** (a) a single finish square with the two side approaches blocked, against today's finish area; (b) the same side rule for the start square, or not. Compare same-round finishes (ties), the spread of finishes, seat wins and capped games. Note: a random grid order is not the same as the turn order; seat 1 still moves first. Decide whether the turn order is randomized too, or follows the grid.

**Bots, answers to Eric's questions:**

- **They are not LLM agents.** `core/bot.gd` is hand-written GDScript inside the game. Each turn it tries every choice (wind cards 0 to 7, each heading, spinnaker yes or no, camp yes or no) and scores where each one lands with precomputed distance fields (turns to finish from each block under a fixed wind, worked out backwards from the finish with a breadth-first search). It takes the best score. It looks one turn ahead, with rules of thumb for the cards. It runs in about 0.1 s a turn, which is why 200-game rollouts take about 40 s.
- **Its limits:** the fields assume the wind never changes, and they ignore other boats, wind cards and spinnakers in hand, and the luck deck. So it can't plan to save cards, can't time the shifts, and doesn't block or avoid being blocked.
- **Next step, a future phase (Eric: after balancing and upgrades):** add wind cards and spinnakers to the field state first, because the camping-as-resupply rules need it (section 22, item 4). Then a real search:
	- **ISMCTS** (information set Monte Carlo tree search, for hidden cards and random wind), using the current fields as the playout policy and the score for cut-off positions. It's the natural fit and needs no training.
	- **Self-play RL** (an AlphaZero-style network guiding the search) is stronger, but needs a fast simulator outside Godot (the rules ported to Python or C++) and lots of compute. Worth it only if ISMCTS falls short.
- **The catch:** balance numbers are only as good as the bots that produce them. A weak bot misprices rules (session 12: the old bot's camping was a bug). So get the bot to a decent level (card-aware fields at least) before fine-tuning the numbers.

**Order agreed (Eric):** the start and finish rules and section 22's wind and camping rules (with rollouts) → upgrades (keep, drop, or a camp choice) → better bots.

## 24. Bots: two jobs, two families, and balancing as a Claude Code loop (decided, Eric, session 13)

Supersedes section 23's "next step" for the bots. Section 22's veering-only wind makes an exact solo solver possible, which section 23 didn't plan for.

**Two jobs, set up differently:**

- **Balancing bots** price the rules and maps in rollouts: as strong and fast as we can make them, no deliberate mistakes.
- **Opponent bots** are for playing against: fun, readable, with a difficulty setting.

**Bot 1, the exact solo solver (build first; the balancing bot):**

- With the wind veering one way at a known chance, a solo race is a small Markov decision process. State: block × wind × wind cards in hand (0 to the cap) × spinnakers × leg (plus whatever section 22's rules settle, e.g. sites used). Solve it by value iteration: the same backwards pass the current fields make, but averaging over the wind's chance of shifting. About a few hundred thousand states on standard_1, so it's computed at game start, or baked with the map.
- It plays the race itself well: times the shifts, saves cards, values a restock at camp. That covers section 22's item 4 (card-aware fields).
- It treats rival boats and rivals' wind cards as noise. That's acceptable for balancing at first. Check it against blocking once the section 20 maps have several channels.

**Bot 2, ISMCTS (later; the hard opponent):** information set Monte Carlo tree search over all boats' turns, filling in guesses for rivals' hands and the luck deck. Bot 1 scores positions where the search is cut off and guides the playouts. That gives it blocking, covering a rival and card fights. Too slow to be the bulk rollout bot. Self-play RL stays on the shelf unless bot 2 falls short.

**Personalities (both jobs):** scoring weights on top of the solver's value: spite (helping or hurting rivals with the wind), card hoarding against spending, love of spinnaker runs, risk (variance-averse or variance-seeking), and a plan-commitment bonus so a bot doesn't look twitchy. Balancing runs a mix of personalities, so a map isn't balanced for only one play style.

**Opponents: difficulty × personality.** Every difficulty comes in each personality.

| Difficulty | Planner | Choice |
| --- | --- | --- |
| Easy | frozen-wind fields (today's bot: doesn't see shifts coming) | softmax, high temperature (loose, plausible mistakes) |
| Normal | bot 1 | softmax, moderate temperature |
| Hard | bot 2 (ISMCTS over bot 1) | best move, or a low temperature |

Softmax choice: each option is picked with a chance that grows with its score, and the temperature sets how loose that is. So mistakes are near misses (a slightly worse side of an island), not nonsense.

**Balancing as part of the procedural pipeline (a Claude Code workflow):**

For each new map and player setting (player count, rules config), Claude runs a loop:

1. generate or bake the map with its settings: starting wind, shift chance, campsite placement, card and spinnaker counts and so on;
2. run rollouts with bot 1 across a few personalities;
3. read the metrics against the game targets;
4. reason about which setting to change, and why;
5. change it and repeat until the targets are met; then save the balanced settings with the map (`configs/maps/`) together with the rollout report that justified them.

Needed for this: a written list of **game targets** with bounds (to settle with Eric before the first loop). Candidates: seat wins within a band of even; spread of finishes; same-round finishes (ties); camps per boat 1 to 3; no capped games; race length in turns; how often the lead changes; how close the personalities finish (no single dominant style). Rollouts must take a map and a settings file from the command line and write a metrics file Claude can read (JSON next to the report).

**Order:** v3 rules (sections 22 and 23) → bot 1 → game targets and the rollout metrics file → the balancing loop on standard_1 → personalities and difficulties for play → bot 2.

## 25. Rules v3, decided, and the step list (Eric, session 13)

**Decided (Claude's session 13 recommendations, Eric agreed):**

- natural wind shifts veer **clockwise only**, on the visible track; the chance of a shift each round is a config value (balancing tunes it);
- **3 wind cards** to start;
- **camping restocks:** each camp, pick one: refill wind cards to 3, or +1 spinnaker; boats start with **1 spinnaker**; **upgrades dropped** for now (could come back later as a third restock option);
- start line every boat must cross; grid in a straight line behind the start square, never stacked, in a random order each game; **turn order = grid order**;
- **single finish square** with its two side approaches blocked, and the same rule on the start square: both behind rules flags, compared with today's finish area in rollouts.

**Steps:**

1. **Rules v3** (`configs/` rules file + engine + tests): veering shifts, 3 cards, restock choice at camp, 1 spinnaker, upgrades off, start line and grid, turn order = grid order, finish and start square flags. The current bot plays it (frozen-wind fields), with a simple rule for the restock pick.
2. **Bot 1, the exact solo solver** (section 24), replacing the fields for v3. Check: it beats the old bot head to head, and it camps and saves cards.
3. **Rollout metrics file:** rollouts take map and settings on the command line and write JSON next to the report.
4. **Game targets:** settle the list and bounds with Eric.
5. **First balancing loop on standard_1:** finish flags compared; shift chance, starting wind, card and spinnaker counts tuned to the targets.
6. **Hot-seat playtest of v3** (Eric: fun is his call).
7. Back to section 21's roadmap: more boats, section 19's visuals, section 20's map (open water, multiple channels; then judge blocking, and add the balancing loop to the map pipeline), menus, polish, HUD.
8. **Personalities and difficulties** for opponents (section 24's table).
9. **Bot 2 (ISMCTS)** for the hard difficulty.

**Built (session 13): steps 1 and 2.**

- **Rules v3** (`configs/rules/v3.json`, `configs/voyages/out_and_back_v3.json`, `configs/setups/v3.json`):
	- `shift_chance` 0.2 (the wind veers 1 step clockwise; about v2's average rate), used when `shift_track` is 0;
	- `restock` (a camp still costs a turn, then refills wind cards to `wind_cards` or gives +1 spinnaker up to `max_spinnakers` = 2; `Turn.restock`);
	- `random_grid` (one shuffle puts the seats on the grid; the turn order stays the seat order);
	- energy off, upgrades off, 3 cards, 1 spinnaker.
	- Voyage: `start_square` (leg 0 is the single square at the map start; the grid is a row of `grid_slots` = 4 blocks `grid_back` = 2 behind it, 2 apart, so no boat blankets another in any wind); `finish_square` (the last route point is one square); `line_marks` (closed mark blocks either side of each square, across the course: drawn as yellow cans).
	- Variants for comparison: `out_and_back_v3_open` (squares, no marks) and `out_and_back_v3_area` (start square, today's finish area).
	- Play: [C] cycles sail on, camp for wind cards, camp for a spinnaker. The board draws the start square as a flag.
- **Bot 1** (`core/solver.gd`): value iteration per leg over block × wind × cards (0..3) × spinnakers (0..2) × spinnaker up, expected turns to finish; the current leg's values leave out used campsites (re-solved warm from the plain values, cheap). It solves in about 15 s at start (GDScript, one thread). `tools/rollout.gd`, play and replay use it whenever the rules fit (`Solver.fits`: energy, nightfall and upgrades off, no track); `--bot=fields` forces the old bot, `--bots=solver,fields,...` sets one per seat and reports the mean place by bot.
- **Checks:** with cards, spinnakers and shifts off, its values equal `Voyage.fewest_turns` exactly in all 8 winds (test); more cards or spinnakers never raise a value (test). Head to head on v3 (2 × 50 games, seats swapped): **the solver wins 90 of 100**, mean place 2.0 against the old bot's 2.9. It camps (1.0 per boat) and spends about 3.9 wind cards a race. 44 tests pass.

**Rollouts, v3, solver bots, 200 games, 4 players:**

| Finish | First finish | Last finish | Camps per boat | Wind cards spent | Seat wins 1/2/3/4 |
| --- | --- | --- | --- | --- | --- |
| square + line marks (`v3`) | 20.8 | 29.5 | 1.0 | 3.9 | 47/55/56/42 |
| square, no marks (`_open`) | 20.4 | 29.2 | 1.0 | 3.9 | 62/52/50/36 |
| today's area (`_area`) | 20.1 | 28.7 | 1.0 | 3.7 | 58/58/51/33 |

Compare session 12's v2 (old bot): 11/185/4/0 seat wins. The marked square is the most even here, but 200 games can't separate 47 from 62 with confidence (about ±7 per seat). Ties aren't counted yet: that comes with step 3's metrics file.

**Issues and questions for Eric (not decided):**

1. **Start and finish share one square on out and back,** so the side rule can't differ between them: one flag (`line_marks`) covers both. Testing them separately only makes sense on a point-to-point course.
2. **Raft fee vs cards restock:** paying 2 cards to raft up means nothing when you then refill to 3. **Decided (Eric): leave raft-up out of v3** (to build: a rules flag so a campsite with a boat camped on it is closed to others; reading: no rafting at all, not a free raft-up; confirm if unsure).
3. **Radio can take a boat past 3 cards;** the solver plans as if it had 3 (it can still spend them all).
4. **Every boat camps about once.** Probably one camp for a spinnaker before the run home; check with the per-boat camp spread in step 3's metrics.
5. **15 s solve at start:** play and replay freeze for that long. Fixes: cache the solved values on disk per map + voyage + rules (instant after the first time), or threads. Worth doing before the playtest (step 6).
6. **The old fields bot can't value a restock** (it never camps under v3). It stays for the old rules and as the starting point for "easy" (section 24).

**Built (session 14): step 3, and the raft-up flag (issue 2).**

- **Metrics file:** `tools/rollout.gd --out=path.json` (default `runs/<setup>_<time>.json`; `runs/` is git- and Godot-ignored). Three blocks:
	- `meta`: setup and part names, the full map, voyage and rules settings as resolved, map seed, games, players, bot per seat, spite, refused turns, cards drawn;
	- `games`: one row per game: seed, first and last finish round (-1 if capped), and per boat: seat, grid slot, bot, place, finish round, every stat, and its **timeline** (every decision: round, leg, kind, count);
	- `summary`: for every number a distribution (mean, **sd**, median, p10, p90, min, max, n): first and last finish, margin, finish round, and each per-boat stat plus spinnakers raised; the camp spread per boat (0/1/2/3+); wins by seat and by grid slot, with the sd a fair share would have; ties (games where another boat finishes in the winner's round); **timing** per decision kind (`wind` per card, `spinnaker`, `camp_cards`, `camp_spinnaker`): when in rounds, when as a share of that boat's race (finished boats), counts by fifth of the race and by leg.
	- The text report adds sd, ties, the camp spread and timing lines. Rows are kept so the balancing loop can compute new statistics without rerunning.
- **Engine:** `Player.timeline` and `Player.finish_round` (core/game.gd, logged as decisions are made, so refused turns roll them back).
- **`raft_up`** (rules, default true; `v3.json` sets false): a move can no longer end on a campsite where another boat is camped, so the site is closed. The bots need no change: their camp moves come from `move_path`.
- 46 tests pass (new: no raft-up closes an occupied site; the timeline records a card then a camp).

**Rollout, v3, 200 games, 4 solver bots** (`runs/v3_2026-12-27T185931.json`):

- first finish 20.8 ± 3.3, last 29.4 ± 3.8, margin 8.5 ± 3.6; winner's round shared in 18 games;
- per boat: wind cards 3.9 ± 2.1, camps 1.0 ± 1.0, spinnakers raised 1.5 ± 0.5, blanketed 0.9 ± 1.1;
- camp spread: 292 boats camp 0 times, 284 once, 172 twice, 52 three or more (issue 4: not "everyone once", it is spread wide);
- wins by seat 47/57/56/40; **by grid slot 69/55/38/38 (left to right)**: slot 0 is about 3 sd above a fair 50, so the grid is not even yet;
- timing (share of the boat's race, by fifths): wind cards are spent throughout, a little less in the second fifth (777/301/730/561/754); spinnakers mostly early or late, hardly in the middle (494/215/30/200/225, the leg 1 beat); camps cluster in the second fifth (cards 71/134/74/101/53, spinnaker 86/118/31/69/62), none on leg 0.

**Questions for Eric:** the slot 0 edge (move the grid, or rotate slots: a balancing knob for step 5); whether 37% of boats never camping is fine; and step 4, the targets list.

## 26. Game targets, and balancing per map (decided in principle, Eric, session 14)

**Decided (Eric, session 14):** the first balancing loop runs on section 20's new map, not standard_1. Balance depends heavily on the layout, so **balanced settings belong to a map**: each map in `configs/maps/` carries its own tuned settings and the rollout report that justifies them, and maps may run different rulesets (flags such as `line_marks` or the finish square). This also works backwards: if no settings bring a map onto the targets, the map changes, so the targets become design rules for map making.

**New step order** (replaces section 25's steps 5 to 7):

4. Game targets (this section).
5. Plan, then build section 20's map (layout with padding and wider channels first; coves next; currents later as a rules change).
6. First balancing loop on the new map, against these targets.
7. Hot-seat playtest of v3 on it.
8. Then section 25's remaining steps: more boats, section 19's visuals, menus, HUD, personalities and difficulties, bot 2.

**Targets (decided in principle, Eric, session 14; numbers are first guesses, tuned as we learn).** For 4 players, 200 games. "Now" is standard_1 v3 (section 25, session 14), for reference only. With 200 games a fair win share is 50 ± 6 (1 sd).

**The governing rule: no mechanic is redundant.** Camping, wind cards, spinnakers, Sailors' Luck and blanketing must each change who wins. The test is an **ablation**: take the mechanic away (forbid one bot to use it, or turn it off with a rules flag) and the result must change clearly. If it doesn't, the mechanic (or the map) changes.

| # | Target | Metric | Bound (first guess) | Now |
| --- | --- | --- | --- | --- |
| **Fairness: equal under chance and equal strategies, not equal for all styles** | | | | |
| 1 | No grid slot favoured, with identical bots | `wins_by_slot` | every slot within fair ± 2 sd (38 to 62 per 200) | 69/55/38/38: fails |
| 2 | No seat (turn order) favoured, with identical bots | `wins_by_seat` | the same band | 47/57/56/40: passes |
| 3 | Play styles differ by map: a feature, not a bug | mean place and wins by personality | measured and reported per map, no bound; the map's report says which styles it favours | not measured |
| **Length** | | | | |
| 4 | Games end | games that hit the round cap | 0 | 0 |
| 5 | About 90 minutes for 4 players | last finish, median | 30 to 40 rounds (assumes about 2 to 3 minutes a round; the playtest calibrates it) | 29 |
| 6 | A length you can plan an evening around | last finish, sd / mean | 15% at most | 13% |
| **Closeness: finishing times have a reasonable shape** | | | | |
| 7 | Close at the front | winner's gap to second | 1 round or less in at least 35% of games | to add |
| 8 | Stragglers not left far behind | margin (first to last), median / last finish | 25% at most | 29% |
| 9 | One hump, no long tail | gap of each place behind the winner: per-place distribution, skew, p90 | places spread evenly; each place's p90 within 2 × its median gap | to add |
| 10 | The lead changes hands | lead changes per game (leader by solver value at the end of each round) | 2 or more on average | to add |
| **Skill and luck** | | | | |
| 11 | Skill pays, but luck still matters; never a coin flip | 1 strong bot against 3 normal (once difficulties exist; the fair share is 25%) | the strong bot wins 40% to 75% | not measured |
| **Mechanics used and not redundant** | | | | |
| 12 | **Camping is core**: boats camp regularly after the first leg, not so often it's a chore | camps per boat; share that never camp; camps per leg after leg 0 | never camp 5% at most; about 1 camp per leg after the first (mean 1.5 to 3 a race) | 37% never; 1.0 a race: fails |
| 13 | Camping changes results | ablation: one bot that may not camp | it finishes at least 0.5 places worse on average | to add |
| 14 | The restock is a real choice | spinnaker share of camps | 30% to 70% | 46% |
| 15 | Wind cards matter | spent per boat; ablation: one bot that may not spend them | at least 2.5 spent; the ablated bot 0.5 places worse | 3.9; to add |
| 16 | **Spinnakers get you ahead or let you catch up** | ablation: one bot without spinnakers; places gained in the next 3 rounds after a raise, split by leaders and trailers | ablated bot 0.5 places worse; trailers gain places after raising. Use may bunch on some legs (normal, it's the map and the wind) | to add |
| 17 | Sailors' Luck matters | ablation: the deck off by rules flag | the results shift: lead changes or the spread of places change clearly | to add |
| 18 | Blanketing matters | blanketed per boat; ablation: blanketing off | 0.5 to 2 a race; switching it off clearly changes closeness or lead changes | 0.9; to add |
| 19 | Choices spread through the race | for wind cards and camps: **share (%)** of each kind in each fifth of the race, after leg 0 for camps | 10% or more in every fifth (spinnakers exempt: they follow the legs) | wind 10% lowest; camps 9% |

**Metrics to add for the balancing loop:** the winner's gap (7), per-place gap shape (9), lead changes (10), ablations (13, 15 to 18: bot restrictions plus rules flags for the deck and blanketing), catch-up after a spinnaker (16), per-fifth shares as percentages (19), camps per leg (12), and personalities and difficulties (3, 11) when they exist.

**Open, to settle on the new map:**

- **Making camping core** (target 12 fails today): incentivize it further, or penalize not camping with one clean rule. Design after the map exists, with rollouts.
- **Starting wind and how it shifts:** chance (today's veer), players, or a mix. Important to the game's feel; settle with the map, since it decides which legs are beats and runs (and so where spinnakers pay).

## 27. The new map: plan (Claude's proposal; A to D decided, Eric, session 14)

**Decided (Eric):** A, the layout-guided generator; B, padding on sides and corners with 4-wide channels; C, campsites belong to the map, in coves; D, the ABC circuit to port with gates. E (size) is a first guess for rollouts to settle.

**The layout generator is a tool, not just one map (Eric):** later, islands will be written from **descriptions** (text in, layout out) and from **real maps** (recreate real places, e.g. a stretch of the Maine coast). So build it as a standalone layout stage with a plain, documented input format (a list of shapes now; a coastline mask or polygons later) that any source can produce, separate from the noise, padding, channel and cove passes that run on any layout. Next session: build steps 1 to 5 in order, checking each with Eric (frames for steps 1, 3, 4).

**Step 1 details (decided, Eric, session 15):**
- **Layout format:** a `layout` list in the map config, each entry a shape in map fractions: `{"shape": "ellipse", "center": [x, y], "radius": [rx, ry], "angle": deg, "rough": r, "sea": bool}` (radius as fractions of width and height). Each shape scores a block, 1 at its centre, 0 on its edge, negative outside; the block's value is the best land score, cut down by any `sea` shape (bays), plus noise times the winning shape's `rough`; land where that is above 0, and hill height from the same value. Later sources (descriptions, real coastlines) become new shape types, such as `polygon` and `mask`, feeding the same value; nothing after it changes. An empty layout is today's pure noise, so standard_1 is unchanged.
- **Padding is a per-map flag** (`pad`): water touching land on a side or a corner is closed (`board.closed`, honoured by `is_open`). Off-map counts as open sea. Campsites reopen their block (step 3).
- **Channels:** `channel` (default 2) generalises the 2 × 2 rule: every water block sits in a `channel` × `channel` square of water (squares may run off the map). The new map uses 4, leaving 2 sailable blocks after padding.
- **First map:** `configs/maps/circuit_1.json`, 64 × 44, a central island, smaller ones round it, land with a bay at the bottom right. Course still from the old defaults until step 2.

**Built (session 15), step 1:** `MapConfig.layout`, `channel`, `pad`; `map_gen.gd` `_shapes()`/`_height()` (one height value drives land and hills), `_widen_channels(size)` (off-map squares count as sea), `_pad()` filling `board.closed`, which `is_open()` honours; the chart hatches closed water. `circuit_1` uses `edge: 0` so the mainland runs off the corner, and rough 0.8 to 0.9 for natural coasts. Tests: standard_1 pinned by hash, shape centres give land/sea, padding exact, every water block in a 4 × 4 water square, circuit_1 fair. The old default course still sits on circuit_1 (62 to 81 fixed-wind turns) until step 2. **circuit_1 route (Eric, session 15):** the start is tucked deep in the bay, with land (the mainland's north arm) between it and A; A is high on the right; from A boats drop south under a peninsula running down from the north edge, then go up to B; then C on the left and home. Guts and islets give faster or slower options: a back door north out of the bay, an islet in the bay mouth, a gut splitting the central island. Lesson: build a bay from land arms round water, not by cutting a `sea` shape into an ellipse's soft edge (noise eats everything round it). Fixed-wind turns now 84 to 113, against about 45 to 55 wanted (part E): length gets tuned at step 5, by map size or mark spacing. **Known gap for step 3:** `voyage.gd` picks campsites from open blocks with land beside them, which padding closes, so a padded map gets no campsites until coves land.

Builds section 20 items 1, 2, 3 and 5. Currents (4) and the camera rule (6) come later. Today's map for comparison: noise islands on 60 × 40, the ABC course takes 71 to 86 turns by fixed wind, out and back 34 to 44.

**A. How the map is made: a layout-guided generator (recommended).** A map config lists a few **island shapes** as fractions of the map (a central island; smaller islands round it; the land round a bay at the bottom right), each an ellipse with a size and a jaggedness. The generator blends them with the existing noise, so coastlines stay natural and each seed differs, but the structure is guaranteed. This keeps maps procedural (the key later feature) and gives the balancing loop **map knobs** it can turn (move an island, widen a channel, shift the grid), not only rules knobs. Alternatives: a hand-drawn text map (fastest to iterate, but not procedural and nothing for the loop to turn), or pure noise with checks (can't promise a central island). The layout is our own, generated: a circuit round islands, not a copy of the 1961 board.

**B. Padding and wider channels (section 20, items 1 and 3).** A water block touching land, sides or corners, is closed to sailing, except campsites. The generator guarantees channels at least 4 open blocks wall to wall (2 sailable), replacing today's 2-wide rule. A campsite then sits in the closed ring but can be entered straight from the sailable water next to it.

**C. Coves for campsites (item 2).** The generator cuts a small notch into the shore where each site goes, so the site sits with land on three sides and reads as a sheltered spot. This moves campsite placement from the voyage into the map (coves change the land, so they must be baked), and the voyage then only chooses which coves are in use.

**D. Course.** Start leaving the bay (grid inside it, the start square at its mouth), round marks A, B and C to port, a counter-clockwise circuit round the central island, finish back at the bay mouth. Rounding is a gate (the original rule; `board.gates` and `Rules.crosses` exist, and the course search uses them), so a boat must really go round a mark, not just touch an area. The solver's legs advance on crossing a gate instead of reaching an area. The small islands round the centre give two or three ways along each leg.

**E. Size from the length target.** Today the last boat finishes in about 0.7 × the fixed-wind turn count (29 rounds on a 34-to-44-turn course). For the 30-to-40-round target (section 26, target 5) the circuit should take **about 45 to 55 turns by fixed wind**: much shorter than today's ABC (71 to 86). So the map grows a little for padding and wider channels (about 64 × 44), while the circuit is tighter than today's diamond. Mark positions are config fractions, so the balancing loop tunes the length.

**F. Steps, each with a check:**

1. Layout generator, padding, 4-wide channels: tests (padding closes shore blocks, channel width), and a chart frame for Eric to judge by eye.
2. Course: bay, start square, gates for A, B, C to port, finish; the solver on gates. Tests: a boat that cuts inside a mark hasn't rounded it; solver values equal the fewest turns with cards and shifts off (as in session 13).
3. Coves and campsites in them: test (each site has land on three sides), chart and close-view frames.
4. Bake the art; frame check in play.
5. Rollouts with the section 26 metrics (and the new ones: gaps, lead changes, ablations), then the first balancing loop.

## 28. Route choices, the chart, and maps that look after themselves (decided, Eric, session 15)

**Every leg offers at least one real "where" choice.** Each gate should come with at least one routing decision whose options are both good, under different strategies or circumstances. The channel rule is the base case:
- **Two channels:** the less direct one is narrow (later a current can make it faster if timed right, and a boat in it can be blocked), and the more direct one is wide. Or both are narrow, so boats can block each other and force others round. **Never two wide channels:** everyone takes the direct one, so there is no choice.
- **A catalogue of classic scenarios, each a recipe that gives real trade-offs** (Claude's proposal, for Eric to confirm or add to):
	1. *Gut or go round:* a short narrow gut (blockable, a current later) against a longer open passage.
	2. *Play the shift:* two ways round an island, one better on today's wind and the other after the next veer (the wind veers predictably, section 25), so the choice is when to commit.
	3. *Camp detour:* a cove campsite just off the direct line: lose turns now, restock cards or a spinnaker for later.
	4. *Inside or outside at a mark:* a tight inside line (shorter, crowded, blockable) against a wide outside line (longer, clear).
	5. *Downwind run or reach:* a longer line that lets a spinnaker fly against a shorter one that can't.
	The layout check (step 1 onward) judges each leg against this list.
- `circuit_1` grows to about **80 × 56**, and its legs follow the channel rule; a higher turn count is fine (Eric).

**Start line orthogonal to the first direction of travel**, so no boat starts behind another: the line runs perpendicular to the first leg's heading (snapped to vertical or horizontal), the grid in rows behind it. On `circuit_1` it is vertical, facing west out of the bay. Built in step 2.

**Chart route line:** the dashed course on the chart is the shortest path through open water that rounds each mark the right way (crossing its gate on the right side, port or starboard), never cutting across land, smoothed into an any-angle line players can read as a reference. Built with step 2's gates.

**Chart look: a nautical chart.** Blue water shaded by depth, like a real chart (pale in the shallows, deeper blue offshore); land in chart yellow; the grid drawn lightly in the water only; the wind direction shown on the chart (later the tide too, if tides come in). Padding is not hatched; it shows as the grid's absence round the shore. Coastlines on layout maps get finer noise on the shape edges so they break up like the noise islands. The chart becomes a view in play too (Tab), not just in the map test.

**Each player's spinnakers and wind cards are visible in both views** (close and chart).

**Art applies to every map automatically.** A map's art is baked offline (`tools/bake_map.py`); the water shader runs live on any bake, but trees, rocks and island art are in the bake. So: `bake_map.py` with no names bakes every map that is missing or stale (stale: its config or any art or bake code changed; a hash of those inputs is stored in `map.json`), and a test fails naming every stale map. One command after any art change.

**Order:** chart restyle (as a reusable chart node, then Tab in play), bake automation and a baked `circuit_1`, the bigger layout under the channel rule, then step 2 with the start line and route line.

**Built (session 15), the first three items of the order:**
- **Chart:** `presentation/chart_view.gd`, one node used by the map test and by play (Tab, or `--chart` to open on it; a click looks there in the close view). Blue water by depth with faint contours every second band, chart-yellow land, the grid only on sailable water, a compass rose with the wind (and the spend preview in play), boats as seat-coloured dots, campsites as small tents. Play's HUD sits above it, so every player's wind cards and spinnakers show on both views. Layout coasts get finer noise (`MapConfig.coast_detail`, default 0.5).
- **Auto-baking:** `tools/bake_map.py` with no names bakes every missing or stale map; `--check` lists them. `map.json` keeps `inputs`, a hash of the map config, the bake script, `tools/dump_board.gd`, `art/` (not `boat/`, which maps don't use) and pixgen's sources; the check also regenerates each board and compares land. `tests/test_bake.gd` runs the check, so a stale bake fails the tests. A full bake of a map takes about 20 s. Rebaking standard_1 gave identical images.
- **circuit_1 at 80 × 56**, laid out per leg under the channel rule: leg 1, two narrow exits either side of an islet in the bay mouth (a blocking escape); legs 1 and 2 share an islet off the north arm's end, its gap to the arm narrow and direct for leg 1 (up to A), the gap to the peninsula tip wider and direct for leg 2 (under the tip to B); leg 3, wide water south-east of the NW island against a narrow line along the top edge; leg 4, a wide passage south of the central island against a narrow gut through it. Fixed-wind turns 108 to 146 on the old default course (fine, Eric).
- **Found:** where land runs off the map edge, the bake's margin shows it cut off straight (visible at the bottom and right of circuit_1). Fix later: carry edge land on into the margin in the bake.

**New asks (Eric, end of session 15; discuss before building):**
- **Camera borders:** the close view can't be panned past the map's edges, and the edge has a nice border graphic (a framed chart edge, or the sea fading out to a painted border; options to bring).
- **Zoom in and out of the map.** Note: play already has wheel zoom (0.5× to 2×, `ZOOMS` in `play.gd`), which scales the pixel art smoothly, but it only heard mouse-wheel clicks, and Eric's Mac trackpad sends gestures; fixed session 15 (pinch, or two-finger scroll up and down). The map test has no zoom. **Eric tried it (session 15):** zoom works in play on standard_1, but not on the new map: almost certainly because circuit_1 can only be opened in the map test (no setup uses it yet), which has no zoom; **done (session 15): the map test's close view now zooms the same way** (wheel, pinch, two-finger scroll, 0.5× to 2×). Also the zoom is **too sensitive with too few levels between**: Eric wants many more, finer steps so it feels smooth and continuous (smaller step per wheel click or gesture, perhaps eased towards the target zoom, and keep crisp whole-number levels in mind). Options to discuss: whole-number zoom steps only (crisp pixels), smooth zoom between them, and a hand-off from the most zoomed-out close view to the chart as the "fully out" level, so zoom feels continuous.
- Then step 2 (gates, vertical start line, chart route line).

**Decided (Eric, session 16):**
- **Full screen at launch** (`window/size/mode`; `--windowed` on the command line for frame checks).
- **Render at window resolution:** stretch mode `canvas_items`, so a game pixel is drawn at the screen's scale and zooms of k / scale are crisp (k / 2 on a 1920 × 1080 screen: 0.5, 1, 1.5, 2).
- **Smooth zoom that settles crisp:** each wheel click or gesture moves a target zoom by a small step, the camera eases towards it, and when input stops the target snaps to a crisp level: the nearest one, or the next one on in the direction zoomed if the nearest is where the gesture started, so any gesture lands somewhere new.
- **No zooming into the chart:** the close view zooms out no further than the zoom at which the map (with its border) still covers the screen; Tab stays the only way to the chart and back.
- **Camera borders:** the view can't pan past the map's border. Three border looks to try side by side on a sheet, zoomed out and in: (a) a chart neatline (graduated black-and-white bars, one per block, on chart paper), (b) the sea fading out to dark, (c) a painted wooden frame with brass corners. Eric picks one.

**Built (session 16):** `presentation/smooth_zoom.gd` (goal, ease, settle; 4% per wheel click) and `presentation/sea_frame.gd` (the three looks, `bounds`, `min_zoom`, `clamp_centre`), used by the map test and play (**Eric picked the fade**, session 16; the other two looks were removed). Play holds the view with Camera2D limits; a drag starts from where the view is. Full screen and `--shot=PATH` (an undistorted full-resolution frame, any scene) live in `screen_fit.gd`. Found: on this Mac the window opens maximized (3456 × 2160, scale 3, so crisp zooms are thirds: 2/3, 1, 4/3...), and `--write-movie` squeezes it into 1920 × 1080; use `--shot`. The least zoom on circuit_1 shows the map's full height. Tests: `tests/test_camera.gd`.

## 29. Step 2: gates, the start line and the route line (decided and built, Eric, session 17)

**Decided (Eric):**
- **A mark is a ray** from the buoy out to the edge. Crossing it once, the right way (mark to port), completes the mark, and **a rounding is never undone**: sailing back across the ray changes nothing. Without crossing it you have to go round. So a boat may dip across the ray and come straight back; with the ray on the far side of the buoy from the course, that is sailing round the buoy as a turning mark, which is fine.
- **A rounded mark is greyed out** while it is that player's turn (close view and chart).
- **The start line faces the first direction of travel** (section 28); it didn't on circuit_1 because the course was still the old map course.
- **The chart route line is a smooth, rounded curve** (no corners, cartoonish but realistic) tracing the shortest 8-direction route as a reference.

**Built (session 17):**
- **One rule for finishing a leg:** `Board.reaches(leg, p, q)` (the step crosses the leg's gate the right way, or lands in an area leg) and `Board.leg_after(leg, from, path)`. The engine (`Game._reach`), the solver's move tables, the fields bot and `Voyage.fewest_turns` all go through it, so area legs (standard_1's voyages) behave as before. Gate legs live in `board.leg_gates` (empty for an area leg); `gate_mark(leg)` gives the buoy.
- **Voyage marks:** `VoyageConfig.marks`, rounded to port before the route; each mark's block is closed (`board.marks`) and its gate is a ray pointing away from the middle of the marks, snapped to the compass axis (A east, B north, C west on circuit_1). `VoyageConfig.start` lets a voyage move its start square without rebaking the map (`MapConfig.start` also shapes the land).
- **Start and finish lines** turn to face the way the shortest route (`core/route.gd`) leaves the start and arrives at the finish, falling back to the straight line. A square that is both start and finish gets one line (two would box it in). On circuit_1 the start square is at (70, 42), the line vertical, the 4-slot grid two blocks east.
- **`configs/voyages/circuit_1.json`** (A, B, C, home to the start square, start and finish squares with line ends) and **`configs/setups/circuit_v3.json`** (circuit_1 + v3 rules). Fixed-wind turns 110 to 149 by wind.
- **Route line** (`core/route.gd`): Dijkstra on the 8-direction grid over (block, leg); the path pulled taut through open water, keeping each gate step; each mark replaced by an arc of radius 1.2 round its buoy, mark to port, on tangents in and out; then resampled and Chaikin-smoothed, at the widest spacing (4 down to 0.5 blocks) whose curve stays off land and off marks. The chart draws it dashed, with each gate's ray dotted out to the edge.
- **Views:** play sets `leg` on the board view and chart; marks of earlier legs draw grey with no arrow. The close view draws buoys at gate marks and the yellow cans only for line ends. The map test still shows the old map course (it lays no voyage).
- Tests (`tests/test_gates.gd`): the ray rounds only the right way and only outside the mark, crossing back doesn't undo, circuit_1's vertical start line and 4 grid slots, the route curve stays off land and crosses every gate in order, and the solver equals fixed-wind turns on gates.
- **Known:** circuit_1 has no campsites until step 3 (padding closes the shore blocks the voyage picks from). The solver is slow to build on 80 × 56 (play takes a while to open).

## 30. Step 3: coves and campsites (decided, Eric, session 18; not built yet)

**Decided (Eric):** the cove shape is a notch cut into the land at a straight stretch of coast: the site is a former land block with land on three sides, and the padding block in front of it is reopened as the mouth, the one way in from sailable water (a boat in the mouth blocks the cove). Cutting into land, not building headlands out, keeps the 4-wide channels whole.

**Proposed with it (Claude, not objected to):** the map owns the coves (`coves`, `cove_spacing` in the map config, from the map's seed, baked), placed only where the land is deep enough behind and beside the notch; the voyage picks which coves are in use (`campsites`, `campsite_spacing`), unused coves stay as empty notches; maps without padding (standard_1) keep today's shore-block picking. A site's `land_dir` points to the back of the cove, so camp energy is unchanged. Checks: tests (each site has land on three straight sides, each mouth reachable from sailable water, standard_1 hash unchanged), chart and close-view frames, then rebake circuit_1. Pinned cove positions (for the "camp detour" recipe, section 28) later.

**Built (session 24), the carving:** `MapConfig.coves` (0 = none, so every map is unchanged) and `cove_spacing` (4). `MapGen._carve_coves` runs after the channel and lake clean-up: a candidate is a land block with land behind and on both sides, water in front (the mouth), and a block ahead of the mouth that padding leaves open; picked in a seeded order, spaced, away from the start and its beach; the notch becomes water and, after padding, the notch and mouth are reopened. `Board.coves` lists the notches; on a padded map the voyage camps only in coves (`make_site` already points `land_dir` to the back). Test: `test_coves_are_notches_with_one_way_in`. Not yet switched on for circuit_1 (see section 37: coverage).

## 31. Start/finish square and new boat sheets (decided, Eric, session 18)

**Start and finish square (build first):**
- No cans, no chequered flag: too crowded. The square is drawn as a **solid green, symmetric rounded square on the grid** (opaque, not a translucent shading), always visible, with **"START"** above it; once every boat has crossed it the label becomes **"FINISH"**. Where start and finish are different squares, the start square goes once everyone has crossed and the finish square says FINISH throughout.
- The blocks either side stay closed (the rule is unchanged, they are just not drawn).
- **All approach tiles** (open blocks next to the square, up to 6: three behind, three in front) are outlined in green, each with a small arrow pointing into the square.
- The chart shows the same square and label, smaller.

**Boat sheets (pixgen model, `art/boat/mudskipper`):**
- `moored`: sails down (main lowered onto the boom, jib rolled), axes heading x hoist (0, 1/2, 1) so sails drop and rise in a quick in-between frame. Shown on the start grid before a boat's first move, and once it has finished, waiting for the rest.
- `camp`: sails down and a boom tent over the boom to the gunwales, heading axis. A camped boat points **nose in towards the shore** (heading towards the site's `land_dir`). Very faint smoke puffs drift from the stern end of the tent, drawn by the game (one effect for every heading), not baked.

**Order:** the square, then the boat sheets, then step 3 (section 30).

**Built (session 18), the square:** `Board.line_squares()` ([start, finish], single-block end legs) and `Board.approaches(q)` (open neighbours); `BoardView._line_squares()` draws the opaque green rounded box (`LINE_GREEN`, the grid's symmetric mask), START/FINISH above it, each approach tile outlined with an arrow in; the chart draws the same, smaller. `started` on both views (every boat past leg 0), set by play and replay. The cans and the start/finish flag are gone; a finish **area** (old standard_1 voyages) still gets the flag. Test: circuit_1's square is start and finish, entered from 6 blocks, none through a line end.

**Built (session 20), the boat sheets:** `model.py` `stowed(hoist, tent)`: boom central, main flaked on the boom as a thin bundle and jib rolled round the forestay (a line) at hoist 0; at 1/2 and 1 both slack and rising, the gunter yard swinging up from along the boom; the tent is a ridge over the boom (x 0.45 to -1.45) down to just outside the gunwales, new `tent` ramp in both palettes (khaki on mudskipper, canvas cream on classic). Spec states `moored` (heading x hoist 0, 0.5, 1) and `camp` (heading x tent [1]). `BoardView.place_boat` takes `rest` ("", "moored", "camp") and `face`; `BoardView.rest_for` decides it (camped once stopped at its site, nose along the site's `land_dir`; moored while on leg 0 and still on its grid slot, nose to the start square). Coming to rest plays one half-hoist frame, then the bare hull turns 22.5 degrees at a time to face (`stow_frames`); leaving rest plays half then full hoist, then the usual turn. Smoke: three very faint puffs (alpha 0.22) from the tent's stern end, rising and drifting right, a child node of the boat sprite (seat tints are now `self_modulate`, so the smoke stays white). Not yet: finished boats are still hidden (they show moored on the beach with section 33); smoke ignores the wind direction. Test: `stow_frames` order and every moored/camp frame in the pack.

## 32. Rounding a mark with two rays (decided and built, Eric, session 18)

**Problem (Eric):** a mark greyed out the moment a boat crossed its single ray, halfway round. A line through the mark crossed on both halves was considered and dropped: it forces a 180 degree loop, so at marks where the course turns less (B on circuit_1, about 90 degrees) a boat would have to circle on.

**Decided:** each mark has **two rays**, both crossed with the mark to port, in order: first the line from the **next** point continued back past the mark, then the line from the **previous** point continued on past it. A boat sailing round crosses them in that order; at a hairpin they coincide. Previous and next are the start, the other marks and the first route point after them, in straight lines (land between doesn't matter). Never undone, as before.

**Built:** `Voyage._gates` makes two gate legs per mark (exact directions, start a (0.25, 0.125) offset off the buoy's centre so moves between block centres never graze a ray end). The engine, solver, fields bot and route needed nothing new (they all go through `Board.reaches`/`leg_after`); `Route.smooth` loops once per mark. `Board.first_gate(leg)` and `Board.shown_leg(leg)`: views draw each mark once (greyed when both gates are done; the chart draws both rays, each greying as crossed, clipped at the map edge), and the HUD counts a mark as one leg (circuit_1 still shows 5). Tests: the 90 degree turn needs both rays in order; circuit_1's rays point away from the neighbours; the route curve crosses all six gates in order; solver equals fixed-wind turns. **Cost:** the solver builds in about 122 s on circuit_1 (was 81 s: 8 legs instead of 5). Speeding the solver up is now worth a session.

## 33. Beach start and finish, and wakes (decided, Eric, end of session 18; not built)

**Eric:**
- When a boat crosses the finish, on that same turn it sails slowly to a little beach near the finish, nose in, sails down, and stays drawn there (no flicker on the finish square).
- Boats also **start** on that beach: sails down, nose towards the start square. The beach is the start line: every map has a long beach where you start.
- Wake animations under the boats, stronger with every extra block moved: 1 block is choppy (beating into the wind, bow slapping), downwind the boat sits flat with a long trail; the spinnaker shows the most speed.

**Decided (Eric, agreeing to Claude's proposal):**
- **Start beach, a map feature on every map** (like coves, baked): a straight stretch of sand behind the start line and parallel to it, at least one slot per boat plus spare, straight so every slot is equally far from the start square. The bake forces sand there (today beaches come from noise). The grid slots move onto the beach's edge blocks (reopened padding, as campsites reopen it). Boats start **sails down, nose towards the start square** (`moored` sheet, section 31).
- **Finish:** on the turn a boat crosses the finish it glides slowly along a smooth curve to the next free beach slot, turns nose in, and lowers its sails (the in-between `hoist` frame); it stays drawn there. A finished boat is out of the rules: **its turns are skipped and only boats still racing get turns** (the engine already does this: `Game` passes over players with a place, `core/game.gd` around line 612). Beach slots are closed to sailing. Where start and finish differ, the finish gets a beach too.
- **circuit_1:** the start square moves nearer the bay's east shore (the back of the bay, about 15 blocks east today) and the beach runs along that shore.
- **Wakes drawn in code**, not baked: foam pixels snapped to the art's pixel grid, under each boat while it glides, scaled by blocks moved: 1 block (beating) no trail, bow spray puffs, the boat pitches and bobs; 2 to 3 a short V-wake, slight bob; the most blocks with the spinnaker up, the boat flat with a long V-wake and centre trail. The trail lingers a couple of seconds after the glide; boats at rest get a faint ripple.

**Build plan (session 21, Claude, within the decision above):**
- Map config `beach_dir` (the way a boat on the beach faces the start square, a unit [x, y]; zero = no beach, so standard_1 is unchanged), `beach_slots` (6: 4 boats plus 2 spare) and `beach_back` (2: slots this many blocks behind the start square). The generator forces a straight strip of land one block behind the slot row, `2 * beach_slots - 1` long, with beach sand on its art cells, and clears water from the slot row to the start. The slots are 2 apart, as the grid was, so no boat blankets another.
- The slots are the strip's padding blocks and **stay closed**: `Board.beach` lists them, and `Board.can_leave(b)` (open, or a beach slot) is what the solver and the fields bot use for where a move may start. Nobody sails into a slot (`Rules.walk` checks only the blocks entered), so "beach slots are closed to sailing" holds without a new rule. With a beach, the voyage puts the start grid on it (instead of `grid_back` / `grid_slots`).
- Finish: `BoardView.beach_slot` gives each finished boat, in finishing order, the first slot not held by an earlier finisher or a boat still on its start slot. On its finishing turn a boat glides to the square, then on to its slot; at rest it shows `moored` nose in (towards the sand). Finished boats stay drawn on the board and the chart. Maps without a beach keep hiding finished boats.
- circuit_1: the voyage's own start goes, so the square is the map's start (74, 42); the beach faces west, slots at x = 76, sand at x = 77, along the bay's east shore. Rebake.

**Built (session 21):** as planned above, then changed after Eric's first look:
- **Start square back where it was** (voyage start and finish (70, 42), Eric: too close to the shore at 74). The beach is placed from the *map's* start (74, 42) and `beach_back` 2, so the slots are at x = 76, 6 blocks behind the square; the voyage may put its square anywhere.
- **5 slots** (4 boats plus 1 spare): the bay is only 11 blocks across there.
- **Every slot can sail off in every wind** (Eric: P1 and P4 couldn't move): the generator clears water two blocks past the end slots, so padding never closes the blocks in front of a slot. Test: from every slot, some heading is legal in each of the 8 winds.
- **Real sand** (Eric: it was rocks): the bake ignored `Board.shore` and picks beaches from its own noise. `dump_board.gd` now writes the sand blocks; `bake_map.beach_weight` turns them into a soft box, a block wider each way; `lab.vary_shore(..., force=)` forces beach there with the ramp stretched to about 5 m of sand (over a block and a half), and `lab.water_data(..., force=)` gives it sandy shallows. Without a beach both are unchanged (standard_1's rebake is byte-identical).

Tests: 65 pass. Not yet watched: a finish in a replay.

**Next (Eric, end of session 21; decided, build without another round of discussion):**
1. **No rocks on the start beach.** The bake still scatters rocks there (`lab.rock_tris`, few on beaches but not none): none where the forced beach weight (`bake_map.beach_weight`) is high.
2. **Boats sit slightly higher up the beach.** Boats on beach slots (start, and finished boats) are drawn nudged towards the sand (`Board.beach_land`), so they look pulled up on it rather than floating off it. Draw offset only; the slot block is unchanged.
3. **Camping looks depend on the cove's back** (applies to coves, section 30, and to today's shore campsites): if the back of the site is cliff/rock, the boat camps afloat with an **anchor line drawn off the bow** (camp on the boat in the water); if the back is beach, the boat is **pulled up onto the beach a bit** (the same nudge as item 2). `Campsite.beach` already exists but comes from `Board.shore` noise, which the bake ignores (see the "Real sand" note above), so first make the bake and the game agree on which sites are beach: e.g. the bake forces beach behind sites flagged beach, as it now does for the start beach.

4. **Bots go for Sailors' Luck** (Eric: the bots never do; they should, so the game is fair). Decided that they should; *how* is not decided yet: discuss first (section 2). Starting point: the solver (sections 24, 25, 34) plans a solo race and gives a Sailors' Luck card no value, so a detour to an anchor never pays in its sums. Options to weigh: an expected value per card held (measured from rollouts), a turns-saved bonus for passing or landing on an anchor, or the cards as extra state in the solver. Check with rollouts how often bots then draw luck, against how often people would.

Then: wakes (section 33), coves (section 30).

**Built (session 22):** items 1 and 2. (1) `lab.rock_tris` puts no rock where the forced beach weight is over 0.3; its random draws are unchanged, so rocks elsewhere stay where they were (the standard_1 rebake is byte-identical; circuit_1 was rebaked). (2) `BoardView.place_boat` draws a boat on a beach slot `BEACH_NUDGE` (0.9 blocks, Eric: fully on the sand, not half in the water) towards the sand, easing in or out as it glides on or off the slot; its land occluder is lowered `BEACH_LIFT` (2) rows there, so the sand no longer hides the stern. The whose-turn ring is now drawn under the boat wherever it sits, sand included (Eric): its own node over the land, under the boat, with the boat's land occluder.

**Item 3 built (session 22):** the art decides and the game reads it. The bake writes `beach` to `map.json`, one flag per block: 1 where at least half the field points on the block's coastal fringe (first 2 m of land) are beach (`bake_map.beach_blocks`). `BakedMap.is_beach(b)` reads it. `Campsite.beach` and its shore-noise guess are gone (nothing read them). A camped boat whose site backs onto a beach block faces nose in and is pulled `CAMP_HAUL` (0.4 blocks; natural beaches are narrower than the start beach, 0.9 went onto the grass) up it, easing over `HAUL_TIME` (0.6 s) once it has turned; off rock it lies **bow out to sea** (Claude's call: nose in, the anchor line ran into the cliff and read as a line tied to the rocks) with an anchor line from the stemhead down into the water and a fleck of foam. standard_1 marks 162 of 756 land blocks as beach, circuit_1 153 of 979 (no campsites on circuit_1 until coves). Checked in `replay.tscn --setup=v3 --game=3 --turn=16` (P1 on a beach site, P3 off rock). Tests: 65 pass.

**Order (Claude's suggestion, not objected to):** solver speed-up (122 s on circuit_1 blocks every playtest), then the `moored` and `camp` sheets (section 31), then the beach start and finish, then wakes, then step 3 coves (section 30).

## 34. Solver speed-up: the value iteration in C++ (decided, Eric, session 19)

**Measured (circuit_1, 3,064 open blocks, 8 legs, no campsites yet):** move tables 2.9 s, value iteration 119 s (about 20 updates per block per leg, 0.28 ms each in GDScript). Options weighed: a value-ordered queue, a leaner inner loop, a disk cache, threads, a C++ port. **Eric: the C++ port, straight off.**

**Plan:**
- A GDExtension (`native/`, built with CMake against godot-cpp pinned to a fixed revision and generated from Godot 4.8's own `--dump-extension-api`) with one class, `SolverCore`. It holds only the kernel: `_solve` and `_update` (asynchronous value iteration over a queue of blocks), fed the packed move tables, campsites, predecessors and later legs' values.
- The move tables stay in GDScript, so the rules (`Rules.walk`, `Board.leg_after`, gates) keep one home.
- `core/solver.gd` uses `SolverCore` when the class exists and keeps its GDScript kernel otherwise (library not built), and a test checks the two give the same values on a small board.
- The built library is not saved in the repo; `native/build.sh` fetches godot-cpp and builds it (macOS arm64 first).

**Built (session 19):** `native/` (`src/solver_core.{h,cpp}`, `CMakeLists.txt`, `yacht_native.gdextension`, `build.sh`; `godot-cpp/`, `build/` and `bin/` are git-ignored). Run `native/build.sh` once, then `godot --headless --path . --import` so Godot lists the extension. `Solver.use_native` (static, default true) picks the kernel; `_core.solve_plain(leg)` and `_core.solve_excluding(leg, excluded)` replace `_solve` when SolverCore exists. **circuit_1 builds in 4.6 s (was 122 s): 2.9 s move tables (GDScript), about 1.7 s value iteration.** The C++ values are **bit-identical** to GDScript's (test `test_native_kernel_matches_gdscript`, every leg plus a re-solve without two sites), which needed `-ffp-contract=off` (clang otherwise fuses multiply-adds and rounds differently). Replay opens circuit_1 in about 9 s. `Solver.stop` is now checked between legs only (a leg takes under a second).

## 35. Night under reefed sail, and a new deck (proposed, Claude, session 23; Eric to decide)

**Eric (session 23, from playing):** camping isn't worth it, because moving on always beats a detour. Either force camping (sites act like buoys, one per leg, or at night), or make sites easy enough to reach that a detour pays. He likes a day/night cycle. At night a boat still sailing reefs the main and drops the jib (new sheets and animations per boat), moves only 1 block every 2 turns, and gets no camp reward. So people stretch the day and then camp. Energy is gone for good: rework the deck, with Claude's own effects and placeholder names (Maine names later).

**What section 17 learned (the last nightfall trial, energy era):** (a) a night at sea that costs little gets taken over a detour (a 1-block drift: camps 0.1 to 1.0 per boat); (b) night fell at the end of a round, so seat 1 moved first at every dusk and took the best site (u10: seat 1 won 77%); (c) races of 25 to 35 rounds fit only 1 or 2 nights; (d) 24 sites left boats in a column competing for the same few.

**Proposal (Claude):**
- **Night lasts rounds** (it is not an instant): `day_rounds` (e.g. 10), then `night_rounds` (e.g. 4). A boat at sea at night sails reefed: it moves on every other turn only, 1 block, any legal heading, with no spinnaker. Wind cards still work. Over a 4-round night that is 2 blocks, against about 8 to 12 in daylight. That is the price, and it is large, unlike section 17's drift.
- **Camping happens only at night.** A boat that ends a move on a free campsite during the night, or is on one when night falls, camps until morning and restocks at dawn (wind cards to 3, or +1 spinnaker, as in v3). Daytime camping goes away: sites become night stops, like buoys you choose. **Soft forcing, not hard:** a leader near the finish may push on reefed, which is the "stretch it" choice. Hard forcing (one site per leg) takes that choice away, and would need a site per leg on every map.
- **Dusk is visible:** the HUD and the wind dial count down rounds to dark, and the sky darkens over the last 2 rounds.
- **Seat-1 edge (section 17b):** the first mover changes every day (it rotates one seat). It's cheap and fair, and it fits section 25's turn order = grid order.
- **Sites:** one boat per site (no raft-up, as in v3). Coves (section 30) set how many sites lie near the route. Density is a balancing knob: rollouts tune it so the typical boat finds a site within the last 2 to 3 rounds of the day.
- **Race length:** about 2 to 3 nights a race. On standard_1 (about 21 to 29 rounds in v3) that means `day_rounds` around 8; circuit_1 is longer.
- **Solver:** the round within the day/night cycle becomes part of the state (about 14 values), so its tables grow about 14×: circuit_1's 1.7 s iteration becomes perhaps 25 s. Fine in rollouts; play already builds on a thread. Rival boats taking sites stays unmodelled (it re-solves without used sites, as now).
- **Art after rollouts:** a reefed sheet per boat (reefed main, no jib), plus night lighting (darker palette, a lantern at the masthead, a campfire at beach camps). These come only once rollouts show the rule works.

**Deck v3 (Claude; names are placeholders).** Energy cards go: Hot cocoa, Damp sleeping bag (as an energy card) and the Nor'easter's energy loss. "Hold" cards are kept and played on your turn; "Now" cards take effect when drawn. Copies in brackets.

| Card | Kind | Effect |
| --- | --- | --- |
| Friendly lobsterman (2) | Hold | Tow up to 3 blocks, any direction (as now) |
| Fog settles (2) | Hold | Make one move with each rival boat (as now) |
| Out the oars (2) | Hold | Row 1 block any direction, upwind too (now free) |
| Up with the loons (2) | Hold | Take an extra turn (the original Good crew, back from the reserve) |
| Full moon (2) | Hold | Tonight, sail at full speed instead of reefed (night rule) |
| Nor'easter (1) | Hold | The wind goes round to NE |
| Borrowed spinnaker (2) | Now | +1 spinnaker (up to the limit) |
| Radio check (2) | Now | Each rival gives you 1 wind card (as now) |
| Weather forecast (2) | Now | Wind cards back up to 3 |
| Lobster pot (1) | Now | Skip 2 turns (as now) |
| Ripped sail (2) | Now | −1 block per move until your next camp |
| Damp sleeping bag (1) | Now | Your next camp gives no restock |

Mostly good (14 of 21), with 4 bad ones. Every effect matters under v3. **Measure each card's worth** (finish rounds with one boat drawing at anchors and the others not, per card) before the bot gets an anchor bonus: a per-draw value in turns, added to the solver's move cost for each anchor passed (section 33, item 4).

**Suggested order:** (1) deck v3 and the card-worth rollouts on standard_1 under v3 (no night needed); (2) the night rule in the engine and the solver, then rollouts against section 26's targets (camps per boat, nights at sea, seat spread); (3) the solver's anchor bonus; (4) the reefed sheets and night look; (5) wakes and coves as before.

**Eric's answers (session 23):**
- **Daytime camping goes away.**
- **Day and night the same length**, long enough to pull into a camp and make the most of it, and to use your wind cards: maybe 5 and 5, maybe 8 and 8.
- **No upgrades** (faster boats are too strong, worst of all early on). A camp gives **points, traded when you leave** (or at dawn): 1 point = 1 wind card, 2 points = 1 spinnaker, in any mix, with **a cap per camp** so camping isn't too strong. You may leave camp early in the night and sail on under the night penalty.
- **Plenty of campsites:** from most sensible routes along the course you can always reach one before day comes back (not from everywhere).

**Claude's thoughts (proposed, for Eric to confirm):**
- **Night speed** (still open: "half and half" meant day/night, not speed): keep Eric's first idea. A reefed boat moves 1 block on every other turn, with no spinnaker. Config `night_move_every` (2).
- **The cap makes the leave-early choice.** One point per night round at camp, at most `camp_max` (try 3). Once a boat has its 3 points, staying gains nothing, so it creeps on reefed. Arriving late, or leaving early, means fewer points. The real choice is "how long do I stay", so the night isn't dead time.
- **Day/night length: rollouts first, then your feel in play.** Configs `day_rounds` and `night_rounds`. Try 5/5, 6/6 and 8/8 on standard_1 and compare: race length, nights per race (aim for 2 to 3), camps, points per camp, nights at sea, seat spread. My guess: 8/8 makes races long (about 2 nights and perhaps 40 or more rounds). 5/5 gives more nights, but a 5-round dusk-to-camp window is tight.
- **Hand limits** (the trade can overshoot): wind cards at most `wind_cards_max` (try 5; you still start with 3), spinnakers at most 2 as now.
- **Turns while everyone camps:** in play, rounds where every boat stays camped skip quickly (a short fade), so a night isn't 8 clicks of waiting.
- **Site coverage becomes a map check** (like the solver's reachability): along the course corridor (blocks within a few of a fastest route), the nearest free site is at most `site_reach` daytime turns away (try 2), and every stretch has more sites than boats. The voyage placer (and later coves, section 30) adds sites until it passes; a test fails when a map doesn't. Reason: nightfall depends on how far a boat has got, not on where it is, so coverage must hold along the whole course, not only at a few spots.
- **First mover rotates each day** (as above).
- **Solver:** its state gains the round within the cycle (10 to 16 values) and, while camped, the points earned (0 to 3), so the tables grow about 15 to 20×. In C++ that is perhaps 30 s on circuit_1 and less on standard_1. Acceptable for rollouts; play builds on a thread.

**Decided (Eric, end of session 23): Claude's thoughts above, as written.** Build without another round of discussion, in this order, checking each step with tests and rollouts:
1. Deck v3 (the table above; energy cards out) and card-worth rollouts on standard_1 under v3 (per card: finish rounds when one boat draws at anchors and the others don't). Write the worth table here.
2. The night rule in the engine (`day_rounds`, `night_rounds`, `night_move_every`, camp points with `camp_max`, `wind_cards_max`, first mover rotating each day, daytime camping off, upgrades off) as a new rules file, plus tests.
3. The solver on the day/night cycle and camp points (the C++ kernel too; bit-identical test kept).
4. The site coverage check and placer (`site_reach`), plus a test.
5. Rollouts on standard_1: 5/5, 6/6, 8/8 (and `camp_max` 2/3/4 if needed) against section 26's targets; write the table here with a recommendation. Eric picks by feel in play.
6. The solver's anchor bonus (the deck's measured average per draw), then cards drawn per boat before and after, and the deck-off ablation.
Leave for Eric: reefed sheets and night look, card names, the final day/night lengths.

## 36. The night run (decided, Eric, session 23): what Claude builds unattended

**The project is now called Mudskipper** (folder `games/mudskipper`, was `yacht_race`; `project.godot` name changed). It is a git repo (remote `origin`, GitHub `mudskipper`). **Commit after every finished item** (Eric's standing OK for this run; one item per commit, message names the item number), so each can be reviewed or reverted alone. Never push; Eric pushes.

**How to work:** build in the order below without stopping to ask. Run the tests after every item (`godot --headless --path . -s tests/run.gd`); check every visual item with an undistorted frame (`--windowed ... --shot=`) and look at it. Calls Claude makes alone are fine (Eric: the graphics have looked good so far) but each gets an entry in **`context/review.md`**: what was built, the command to see it, what Eric should judge, and any decision made alone with its reason. If an item is blocked, write why in review.md and go on to the next one that doesn't depend on it. Update "Where things stand" at the end of each item.

**A. Rules and bots:** section 35's steps 1 to 6, in its order (deck v3 and card worth; night rule as rules v4; solver on the cycle; site coverage; day/night rollouts; anchor bonus).

**B. Play screen:**
7. **Remove the scrolling white event text** in play (keep it in replay and behind a `--debug` flag).
8. **Cards HUD:** each player's hand shown on screen: wind cards, spinnakers, held Sailors' Luck cards (face up for the player whose turn it is or for bots; humans' hands hidden from each other in hot seat, count only), camp points at night. Claude designs it (pixel-art panel, card icons).
9. **Wind rose:** decorate it more (a compass-rose look: points, a fleur-de-lis north, a ring; still readable at a glance).
10. **Better icons** for campsites and Sailors' Luck anchors (section 18's "better icons").

**C. Night look and camp flow (after A's step 2):**
11. Dusk darkening over the last 2 day rounds, a night tint, the HUD counting rounds to dark.
12. **Reefed sheets** for each boat with sheets (reefed main, jib down, a reef/shake-out frame), through the pixgen pipeline in the Mirror sheet's style; used when sailing at night.
13. Lantern at the masthead at night; campfire or glowing tent at beach camps, anchor light at rock camps.
14. Camp flow in play: [C] stay or leave at night; leaving asks for the trade (cards / spinnaker); rounds where every boat is camped skip quickly.

**D. Menus:**
15. **Home page:** "MUDSKIPPER" in round, balloon-like cartoon pixel letters over an animated background of ocean waves and islands (no game UI). Buttons: **Setup game, Start game, Quit**: chunky pixel-art 3D buttons that bounce on hover and press down on click.
16. **Setup game screen:** number of players, how many are bots, map, rules/setup, day and night lengths, seed (random by default); Start game uses the last setup.
17. **Pause menu** (Esc in play): Resume, Save, Back to main menu. Save writes the game to `user://`; the home page shows **Continue** when a save exists (Claude's addition: a save needs somewhere to load it).

**E. The world:**
18. **Clouds:** semi-transparent, few, drifting with the wind direction (their shadows on the water optional).
19. **Trees sway** with the wind direction; more detail on trees, rocks and islands; **small bushes** to scale.
20. **Lighthouses:** 4 or 5 Maine styles (e.g. white conical tower, black and white bands, square tower with keeper's house, red brick, squat granite), on headlands and islands, one or two per map, the lamp lit at night.
21. **Houses:** a few Maine-style houses (shingled cottages, a fish house on stilts, docks running out), placed sparingly so the map feels remote but lived in.
22. **Wildlife** (section 10's list: seal, puffin, moose, eagle and osprey, great white, porpoise, minke, lobster, loon, raccoon, gulls, cormorants), by habitat, animating now and then, more often near boats sailing or making camp. Visual only.
23. **Wakes** (section 33, decided).
24. Stretch: coves (section 30).

Map art changes (19 to 21) go through the bake: rebake both maps and keep `test_every_map_baked_and_current` green. Placement of lighthouses, houses and wildlife comes from the board (seeded), so a map always looks the same.

**Left for Eric tomorrow** (all in review.md): day/night lengths by feel, every visual item, the camp flow and pause/save, card names, and each call Claude made alone.

**Built (night run, item 1): deck v3 and card worth.** `configs/rules/v3.json` now carries the deck v3 table (copies as in section 35). Engine: `Game.give(i, card)` (a card from the deck or from a tool), `loons` (an extra turn: the same player goes again), `full_moon` (held; sets `Player.moonlit`, used by the night rule), `spare_spinnaker`, Damp sleeping bag under restock = that camp restocks nothing; energy-only effects (oars' cost, the Nor'easter's drain) apply only when energy is on; with the deck off (`deck` empty) anchors draw nothing. Two cards changed after measuring (rules settings, so old setups are unchanged): **Ripped sail** lasts `ripped_moves` (4) moves instead of until the next camp (it cost 5.9 rounds), and **Out the oars** rows up to `oars_blocks` (2) blocks *before* the move (`oars_then_sail`), keeping a flying spinnaker (as the move itself it was worth nothing). The solver plays loons at once and searches rows. Tool: `tools/card_worth.gd` (paired games, deck off, one seat handed the card at round 3; `--cards=`, `--round=`).

Card worth, v3 on standard_1, 400 paired games each (sd of a single game's difference about 3 to 5, so each mean is ±0.2 to 0.25):

| Card | Rounds sooner | Places gained |
| --- | --- | --- |
| Borrowed spinnaker | +2.95 | +0.58 |
| Radio check | +2.14 | +0.62 |
| Friendly lobsterman | +1.85 | +0.47 |
| Out the oars (row 2, then sail) | +1.42 | +0.28 |
| Up with the loons | +1.11 | +0.26 |
| Weather forecast | +1.11 | +0.20 |
| Fog settles | +0.89 | +0.39 (it slows rivals) |
| Nor'easter | +0.77 | +0.02 |
| Full moon | 0 (no night in v3) | 0 |
| Ripped sail (4 moves) | −1.23 | −0.26 |
| Damp sleeping bag | −1.39 | −0.24 |
| Lobster pot | −2.44 | −0.48 |

**Deck average about +0.83 rounds per card drawn** (by copies; re-measure under the night rules, where Full moon counts). That is the anchor bonus for step 6.

**Built (night run, item 2): the night rule, rules v4.** `configs/rules/v4.json`, `configs/setups/v4.json` (standard_1, out_and_back_v3): v3 plus `day_rounds` 6, `night_rounds` 6, `night_move_every` 2, `camp_max` 3, `wind_cards_max` 5, `rotate_first`, `dusk` 2, restock off. Engine (`core/game.gd`): `night_on()`, `is_night(r)`, `rounds_to_dark()` for the cycle; at night `blocks()` is 1 unless `moonlit`, no spinnaker, and a reefed move sets `Player.rest` (a lost turn). `_camp` under the night rule: at night or in the last `dusk` day rounds, on a site no one is camped at; the camper's turn at night is stay (default) or `Turn.leave` (trade, then sail reefed); `_end_round` gives each camper a point per night round (to `camp_max`); `_new_round` drops spinnakers at nightfall, and at daybreak breaks every camp (trade by `Player.trade`, set from `Turn.restock` when camping or leaving), counts `nights_at_sea` for boats that never camped that night, ends rests and full moons, and moves `first` on (`rotate_first`). Points trade at 1 = 1 wind card, 2 = 1 spinnaker (as many as the limit allows when trading "spinnaker"), cards stop at `wind_cards_max` (Radio check too). A damp sleeping bag makes that camp earn nothing. Tests: `tests/test_night.gd` (7). **Bots don't play it yet** (step 3): today's solver doesn't fit v4, and the fields bot never leaves camp.

**Built (night run, item 3): the night solver.** `core/night_solver.gd` (extends `core/solver.gd`, which now builds in an overridable `_build()`; its `fits()` excludes the night rule) and the C++ kernel `NightCore` (`native/src/night_core.{h,cpp}`, registered next to SolverCore). State: block, leg, phase in the cycle, wind, cards (0..`wind_cards_max`), spinnakers, spinnaker up; camp states (site, phase, points, wind, cards, spinnakers). A reefed night move and its rest turns are one action of that many turns (cut short by daybreak), so resting is not a state; dusk camps wait without points; night camps earn a point per round; a camper stays or leaves (better trade, then a night turn from the site); at daybreak the better trade is taken. The camper's stay turn names the daybreak trade (`Turn.restock`, the engine now stores it). `core/bots.gd` picks the bot for a rule set (`Bots.make`, `Bots.kind`); play, replay, rollout and card_worth use it. Tests: `tests/test_night_solver.gd` (bots finish on a small board, more cards never hurt, C++ = GDScript exactly; first try). Standard_1 under v4: built in 9.3 s; 100 games in 30 s.

First v4 rollout (standard_1, 100 games, 4 bots): first finish 35.0 ± 4.8 rounds, last 45.0 ± 4.6; **camps 1.1 per boat but nights at sea 1.9 per boat** (of about 3 nights), camp spread 72/238/86/4 (0/1/2/3+); seat wins 30/28/28/14; wind cards 3.4. So the reefed night isn't yet enough to send boats to camp, or the sites are too far from the route: items 4 (coverage) and 5 (tuning).

**Built (night run, item 4): campsite coverage.** `VoyageConfig.site_reach` (blocks of water, about 2 daytime turns at 5; 0 = off), `site_choice` (2), `site_cover` (0.95), `corridor` (3), `cover_spacing` (3). `Voyage.coverage(board, cfg)`: the share of the corridor (open blocks within `corridor` of `Route.shortest` round the course) with at least `site_choice` sites within `site_reach` steps through water. `Voyage._cover`: after the usual spread of sites, adds shore sites greedily (most uncovered corridor blocks first) until `site_cover` or no candidate helps. New voyage `out_and_back_v4` (v3's plus `site_reach` 5); `--setup=v4` uses it. Test: every setup whose rules have a night must have a coverage check and at least 85% coverage. **standard_1: v3's 24 sites cover 16% of the corridor; v4 adds 12 (36 sites) for 90%** (the rest is open water no shore site reaches; coves would close it).

v4 rollout with coverage (100 games): first finish 31.0 ± 4.0, last 41.1 ± 3.2; **camps 1.9 per boat, nights at sea 0.7** (were 1.1 and 1.9); camp spread 5/93/235/67 (0/1/2/3+); seat wins 21/23/27/29; wind cards spent 4.6. Cards drawn: none (the bots don't value anchors yet: step 6).

**Built (night run, item 5): day/night rollouts.** Trial rules `configs/rules/_trial_night_{5,6,8}_{same}_c{2,3,4}.json` (v4 with day = night rounds and `camp_max`), voyage `out_and_back_v4`, 200 games each, 4 night-solver bots; metrics in `runs/night/` (git-ignored); table by `uv run python tools/night_table.py runs/night/*.json`. New stats: `points` (traded) and `spins_traded`.

| Day/night, camp_max | Last finish (median, sd/mean) | Margin / last | Winner's gap ≤ 1 | Camps per boat | Never camp | Nights at sea | Points per camp | Spinnaker share of points | Wind cards | Seat wins |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 5/5, 2 | 41, 9% | 20% | 42% | 2.08 | 0% | 1.10 | 1.91 | 57% | 3.9 | 59/52/42/47 |
| 5/5, 3 | 40, 9% | 20% | 38% | 1.95 | 2% | 1.20 | 2.51 | 53% | 4.4 | 59/45/35/61 |
| 5/5, 4 | 40, 8% | 20% | 36% | 1.98 | 1% | 1.13 | 3.01 | 53% | 4.8 | 69/41/41/49 |
| 6/6, 2 | 41, 10% | 25% | 30% | 2.03 | 0% | 0.77 | 1.83 | 58% | 3.8 | 71/44/38/47 |
| 6/6, 3 | 40, 9% | 26% | 32% | 1.95 | 1% | 0.69 | 2.66 | 49% | 4.6 | 44/41/61/54 |
| 6/6, 4 | 40, 9% | 25% | 30% | 1.90 | 1% | 0.70 | 3.02 | 48% | 5.0 | 59/43/56/42 |
| 8/8, 2 | 38, 10% | 15% | 45% | 1.86 | 2% | 0.29 | 1.84 | 61% | 3.5 | 64/51/44/41 |
| **8/8, 3** | **38, 12%** | **24%** | **30%** | **1.76** | **2%** | **0.28** | **2.54** | **50%** | **4.1** | **49/50/51/50** |
| 8/8, 4 | 38, 9% | 18% | 28% | 1.72 | 2% | 0.28 | 2.83 | 52% | 4.1 | 62/48/59/31 |

Against section 26: every run meets length (5: 30 to 40 rounds, a touch over at 5/5 and 6/6), length spread (6: ≤ 15%), camping core (12: 1.5 to 3 camps, ≤ 5% never) and the real choice (14: spinnaker share 30% to 70%). They differ in nights at sea (8/8 has the fewest: long nights make the reefed crawl too slow to be worth it), closeness (7: winner's gap ≤ 1 in 35%: met by 5/5 c2 and c3 and 8/8 c2) and seat fairness (2: 38 to 62 per 200: 5/5 c4 and 6/6 c2 fail). Seat counts carry about ±7 of noise.

**Claude's recommendation, now the v4 default: 8/8 with camp_max 3** (Eric's instinct: long enough to pull into a camp and use it; the fairest seats; 2.5 points per camp means staying longer is a real choice). Its weak spot is closeness (30% against 35%); 8/8 with camp_max 2 is closer (45%) but less fair by seat and makes the stay nearly automatic (1.84 of 2 points). **Eric picks by feel in play.**

**Built (night run, item 6): bots go for Sailors' Luck.** `GameConfig.anchor_bonus` (turns a draw is worth): both solvers' turn search scores a move that passes an anchor that much better (`Solver._luck`; myopic: the values don't plan detours, see the ponytail note). v3 uses 0.83 (its deck average), v4 0.72. Night bots now play Full moon. v4 card worth (300 paired games): Full moon +3.21, Borrowed spinnaker +3.10, Up with the loons +1.94, Radio check +1.85, Out the oars +1.41, Friendly lobsterman +1.24, Weather forecast +0.85, Nor'easter +0.83, Fog settles −0.35 (but +0.45 places: it slows rivals), Ripped sail −1.74, Lobster pot −3.71; deck average **+0.72** rounds per draw. v3 rollouts (200 games): cards drawn per boat 0.4 without the bonus, 0.7 with it, **1.7 with it and 12 anchors** (winner's round shared in 33 games against 22 with the deck off); so `out_and_back_v4` now has 12 anchors (spacing 5). The deck-off ablation on 6 anchors barely changed race length: with few anchors luck can't matter (target 17); 12 anchors is the fix to judge.

## 37. circuit_1 is the standard map (decided, session 23, after the night run)

Eric: delete the old setups and use circuit_1 as the standard map from now on (standard_1, the noise-generated map, retires).

Build plan:
1. New voyage `configs/voyages/circuit_1_v4.json`: circuit_1's course plus the night campsite settings from `out_and_back_v4` (site_reach, coverage, 12 anchors, spacing 5). New setup `configs/setups/standard.json` = {map circuit_1, voyage circuit_1_v4, rules v4} (it takes over the name "standard", which `Setup.from_args` already defaults to).
2. Delete setups v1, v2, v3, v4, circuit_v3 and the old `standard.json`. Repoint everything that names them: `Launch.DEFAULT`, `home.gd` (background), tests (grep `setup=\|named(` in tests/ and tools/), review.md commands. Tests that need the old rules can name the parts by swap or use small test boards. Delete standard_1's map config, bake and art only if nothing still needs them (map_test defaults to it: switch it to circuit_1).
3. Time the night bot build on circuit_1 (9 s on standard_1); if it's slow, it already runs on a thread in play.
4. Re-run the v4 balance on circuit_1 (day/night table, camp cap, card worth, anchor bonus) since settings are per map (section 26); keep 8/8 and cap 3 unless the numbers say otherwise, and log the results here.
5. Tests green, `test_every_map_baked_and_current` green, one commit per step.

**Found (session 24), coverage on circuit_1:** with no coves circuit_1 has 0 campsites (padding closes every shore block). Coves built (section 30), but even every cove the coasts allow (56 at spacing 3) covers little of the corridor (1,446 open blocks within 3 of the shortest route), because the route crosses wide open water:

| site_reach | ≥1 site in reach | ≥2 sites |
|---|---|---|
| 5 (v4's) | 38% | 11% |
| 8 | 73% | 58% |
| 10 | 86% | 78% |
| 12 | 93% | 89% |

Waiting on Eric: longer reach plus an earlier dusk, islets in the open stretches, or both.

**Decided (Eric, session 24):** option 1 first (longer reach, earlier dusk); islets later if the rollouts say camping is still too rare, probably a combination.

**Built (session 24), steps 1 to 3:**
1. circuit_1 gets `coves: 60, cove_spacing: 3` (56 fit), rebaked. `circuit_1_v4` = circuit_1's course + `site_reach` 10, `site_choice` 1, 12 anchors (spacing 5): 29 campsites, 85.6% coverage (the test's 85% floor holds). Rules v4 `dusk` 2 → 4 (boats may make camp from 4 rounds before dark). `standard` = circuit_1 + circuit_1_v4 + v4.
2. Setups v1 to v4 and circuit_v3 deleted. `Launch.DEFAULT`, home and saved launch settings (a deleted setup falls back to standard) point at standard; tests that need the old boards name the parts (`{"map": "standard_1", "voyage": "out_and_back_v3", "rules": "v3"}`, or circuit_1 + `circuit_1` voyage + v3). **standard_1 stays**: tests use it (pinned hash, solver checks, fast). map_test and dump_board default to circuit_1.
3. Night bot build on circuit_1: **96 s** (native NightCore; 9 s on standard_1). Play builds it on a thread, so humans can move but the first bot turn waits. A speed-up is a separate job if it bothers in play.
4. **For Eric's eye:** a one-block cove reads only as a small dent in the cliff art (`godot --path . res://presentation/map_test.tscn --windowed -- --at=57,42 --zoom=2`); the campsite icon will mark it in play.

**Built (session 24), group E:** night bot build on the standard setup (circuit_1, v4 caps 7/3) **168 s to about 6 s**: NightCore iterates by phase (each turn moves the phase on, so sweep the phases backwards and update a phase's blocks on all cores), and the move tables skip `Board.leg_after` for moves that reach no leg. Same values bit for bit between C++ and GDScript; against the old kernel within EPS, except boxed-in and camp states the old queue never re-settled, which drop (a fix). Details in review.md.

## 38. Eric's notes after a look (session 24): future tasks, not yet planned

Still open from section 37: how to shorten the race (Claude recommends shortening the course to about 50 fixed-wind turns, keeping 8/8 days).

**Occlusion and visibility**
- Buoys don't occlude boats behind them; they should.
- Campsites on the far side of land masses are hard or impossible to spot.
- Places that look like good campsites but aren't one: make real campsites visually distinct from other land. Ideas: little rocks on that shore, or cliffs, to block off campsite-looking topography while keeping the coast varied (Eric prefers the rocks).
- Idea: a camera that swings to four facings (N, E, S, W), chosen by the player; campsites must stay visible from every facing somehow. Would also help the campsite visuals.

**Lighthouses** (they look good, but)
- Placement: on grass, not on the cliffs, and sited so they look less cartoonish.
- At night: project realistic light on the map, ideally a beam sweeping round, or at least a realistic glow or pulse.
- Full 3D models and more realistic pixel-art renders; right now they look like flat vignettes.

**Clouds:** a few circles looks OK, not great. More circles so they're puffier and filled in, blended inside so they read as one shape with highlights and texture; shadows too (flat bases dropped).

**Wind rose:** use the same one in the chart view and the map view, and make it a bit bigger.

**Card icons:** the spinnaker icon looks too much like the camp icon: make it a sail, stacked by how many you hold. The wind card should look like a little puff of wind.

**Bots:** take too long to plan at the start again (96 s night build on circuit_1, section 37 step 3).

**Menus**
- The pause menu doesn't dim the player status/cards HUD at the bottom; it should.
- Save: five slots, each with its write time and a screenshot of the game.
- Load on the main menu too; Continue loads the latest save.

**Land art**
- Some tree outlines are broken by the land they sit on: fix when trees become full sprites.
- Missing outlines on land features; texture for rocks, cliffs and grass.

**Fine for now:** wakes; campsite looks (apart from occlusion).

**Decided (Eric, session 24), race length:** keep the long circuit_1 course (about 113 rounds to the first finish). Boats sail and camp more on it, and a longer race leaves room for strategy and for refilling wind cards and spinnakers. Target a **ratio** instead: camp on **about a third of nights** (30 to 40%; the probe gave 26%: 1.9 camps against 5.4 nights at sea). **Raise the card caps:** compare wind cards / spinnakers 5/2 (today), 7/3 and 9/4, 50 games each, and pick by the camp ratio and the spread of wins by seat.

**More notes (Eric, session 24):**
- **Camera:** let the camera go a bit past the map edges, so the cards HUD at the bottom can drop fully off the map instead of covering it.
- **Menus:** slight delays and pauses when buttons are pressed; make them respond at once.
- **Tents:** the little flags on tents are hidden by the beach when the tent is in the foreground (occlusion again).
- **Sizes:** Sailors' Luck icons bigger; Sailors' Luck and buoys slightly bigger overall, so they stand out more.
- **Grid toggle:** a key to show every grid tile.
- **Top-left text:** drop the game setup lines; keep only the round number and how many rounds until day or night. Style it as pixel-art counters and a pixel font, and make it bigger.

## 39. The second run (decided, Eric, session 24): section 38's notes, built unattended

Eric: once the card-cap rollouts finish, build everything in section 38 without stopping, using **small screenshots** and **fresh starts**.

**How to work (on top of section 36's rules: tests after every item, one commit per item, an entry in `context/review.md` per item, update "Where things stand"):**
- **Fresh starts:** the main session hands each group below to its own subagent, which starts from this file instead of a long conversation. The main session only reads short reports.
- **Small screenshots:** `--windowed --resolution 1280x800` before `--`, then `sips -Z 1000 <png>` before reading; crop with `sips -c` when only one corner matters. Never read a full 3456×2160 frame.
- **Trimmed output:** pipe tests through `grep -E "FAIL|passed"` and rollouts through `tail`.

**Order:**
- **A. Balance:** pick the card caps from the 5/2, 7/3, 9/4 rollouts (camp on about a third of nights, seat spread); if no cap reaches the ratio, try `camp_max` 4 or the anchor bonus next. Write the table in section 37.
- **B. HUD and menus:** top-left text cut to the round number and rounds until day/night, in pixel-art counters and a pixel font, bigger; the pause menu dims the cards HUD; menu buttons respond at once; five save slots (write time plus screenshot), Load on the home page, Continue loads the latest save; the camera can go a bit past the map edges so the cards HUD drops off the map; a grid toggle key.
- **C. Icons and sizes:** spinnaker icon as a sail, stacked by count; wind card as a puff of wind; Sailors' Luck icons and buoys bigger; one wind rose for chart and map, a bit bigger.
- **D. Occlusion and wind shadows:** buoys hide boats behind them; tent flags drawn over the beach in front. Blanketed (wind-shadow) squares look like shadows, so the boats seem to float: draw them as an outline with diagonal hatching inside instead of a solid grey (Eric).
- **E. Bot start-up:** cut the 96 s night solver build on circuit_1 (profile first).
- **F. Clouds:** more circles, puffier and filled in, and **blended inside** so the circles they're made of don't show: one shape with some highlights and texture; the same for their shadows. (Eric, revised: flat bases not needed.) A likely way: draw each cloud's circles into one offscreen mask (or merge with a soft threshold, metaball-style), then shade the merged shape once: rim light on the sun side, a soft darker underside, a little noise texture. Shadows come from the same mask, offset and tinted. **Birds:** a few flying through now and then with the clouds: small and faint, but noticeable (Eric).
- **G. Lighthouses:** on grass, not cliffs, sited less cartoonishly; at night, a sweeping beam or a realistic glow or pulse.
- **H. Campsite readability:** small rocks (or cliffs) on shores that look like campsites but aren't; make campsites behind land easier to spot.
- **I. Build (Eric: go for it, we can change it later):** full 3D lighthouse models with more realistic pixel-art renders; trees as full sprites (fixes broken outlines), land outlines and rock, cliff and grass textures. Commit as you go.
- **J. Build last (Eric: go for it, can change later):** the camera swinging to four facings (N, E, S, W) at the player's command, campsites visible from every facing. The baked art is lit and drawn for one facing, so this likely means baking four views per map (or rendering the land from heights per facing); plan in review.md first, then build. Commit as you go.

**Card-cap rollouts (session 24), circuit_1, 50 games each, 4 night bots.** Camp share = camps / (camps + nights at sea).

| caps wind/spin | camps | nights at sea | camp share | first finish | seat wins 1/2/3/4 | solver build |
|---|---|---|---|---|---|---|
| 5/2 (v4) | 1.9 | 5.6 | 25% | 115 | 11/13/12/14 | 97 s |
| 7/3 | 2.2 | 5.7 | 28% | 122 | 23/9/9/9 | 171 s |
| 9/4 | 2.2 | 5.7 | 28% | 122 | 22/6/11/11 | 266 s |

Raised caps barely move the ratio and both give **seat 1 nearly half the wins** (about 3 sd over fair, twice), and the build time grows with the hand size. Next: 7/3 with `camp_max` 4 and 5.

More runs (7/3 caps, 50 games each):

| variant | camps | nights at sea | camp share | first finish | seat wins 1/2/3/4 |
|---|---|---|---|---|---|
| camp_max 4 | 2.1 | 5.6 | 27% | 119 | 22/8/7/13 |
| camp_max 5 | 2.2 | 5.4 | 29% | 118 | 15/11/11/13 |
| camp_max 5, reefed move every 3 night rounds | 2.0 | 5.7 | 26% | 117 | 12/18/9/11 |
| **camp_max 5, 40 campsites (spacing 3)** | **2.6** | **4.9** | **35%** | **116** | **13/18/10/9** |

**Picked (Claude, on Eric's target):** v4 now has wind cards 7, spinnakers 3, `camp_max` 5; `circuit_1_v4` has 40 campsites at spacing 3 (41 with the coverage top-up). On target for camping on a third of nights; seats within about 2 sd. Where camps were short, the limit was a site within reach at dusk, not the reward. Costs: the night solver build grows to about 3 min with the bigger hand (group E of section 39 works on it).

## 40. Eric's notes after the second run (session 24, end)

**Liked:** the grid, cliff speckle, birds, lighthouses (the night beams especially), wind and spinnaker icons, the camera swing. Home page showing only north is fine. Trees vanishing near lighthouses on a swing is fine: just put fewer trees near lighthouses.

**To do next (fresh session, same unattended way of working as section 39: one subagent per group, small screenshots, tests and a commit per item, review.md entries):**
1. **Clouds above everything:** they pass through land today; draw them (and their shadows on top of the land too) above all world layers: land, trees, lighthouses, boats.
2. **Cloud shapes:** more cloud-shaped: flatter bottoms, rounded, billowing tops; ten or more distinct shape types (cumulus, long flat stratocumulus, small fair-weather puffs, towering, wispy, and so on). Slightly transparent so boats show through, still textured.
3. **Trees sway visibly:** today the sway isn't noticeable. Trees should bend a bit, with leaf/needle texture on the crown surface that warps slightly in the wind (gusts rolling through).
4. **Save the camera facing with the game** (save slots and Continue).
5. **Fewer trees near lighthouses** (clear a wider ring) so swings don't make trees pop.
6. **Wildlife** (night-run item 22, not built yet): section 10's list (seal, puffin, moose, eagle and osprey, great white, porpoise, minke, lobster, loon, raccoon, gulls, cormorants), by habitat, animating now and then, more often near boats sailing or making camp. Visual only.
7. **The other boat models** with all their sheets (sailing, turns, spinnaker, moored, camp, reefed: night-run item 12), through the pixgen pipeline in the Mirror sheet's style (sections 19, 21 item 2, 31).

8. **Rulebook instead of the prompt line:** remove the rules/keys text line at the bottom by the cards HUD. Add a rulebook that opens with **R** or by clicking a small page icon labelled "rules" at the top left by the counters: it lists all the controls and explains the rules of the game, so the screen stays clean. Under the words on the cards HUD, small key hints: "(S)" under spinnaker and "(+/-)" under wind cards.

**Answered:** shore padding exists (circuit_1 `pad`: water touching land is closed). The G grid outlined padding squares too; **fixed (session 24)**: it now outlines only squares a boat may enter.

**Built (session 25, short):** item 1 (clouds and their shadows at z 980: over land, trees, lighthouses and boats, under the tent x-rays and labels; the cloud shapes, item 2, are not done), item 4 (saves keep the camera facing), item 5 (trees cleared in a 6 m ring round each lighthouse, the same for every facing, so swings pop none; both maps rebaked). Also, Eric asked mid-session: **autosave after every turn** goes to a hidden sixth slot (`Launch.AUTOSAVE`, no screenshot), and Continue loads whichever slot is newest. **Left:** 2, 3, 6, 7.
