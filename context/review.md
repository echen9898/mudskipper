# Review list for Eric (night run, context section 36)

One entry per item built: what it is, how to see it, what to judge, and any call Claude made alone. Newest at the bottom.

## Before the run (session 23)
- **Folder renamed to mudskipper:** the bake's staleness hash used paths that included the folder name, so the rename made both maps stale; it now hashes paths from the project folder and skips dotfiles (`.DS_Store`). Both maps rebaked identically (map.json equal apart from the hash). The C++ build cache was rebuilt from scratch (CMake caches absolute paths). 65 tests pass.
- **.gitignore:** added `.DS_Store`, `*.tmp`, editor folders, `art/_style_lab/out/` (regenerated art trials). Already ignored: `.godot/`, `.venv/`, `runs/`, `native/build|bin|godot-cpp`.
- **Project name:** `project.godot` and CLAUDE.md now say Mudskipper. Note: the C++ library is still called `libyacht_native` (renaming it touches the build and the .gdextension; left as is).

## Item 1: deck v3 and card worth (section 35, step 1)
- **What:** the new deck in `configs/rules/v3.json`; new cards Up with the loons (extra turn), Full moon (held, for the night rule), Borrowed spinnaker (`spare_spinnaker`), Damp sleeping bag = next camp restocks nothing. Measuring tool `tools/card_worth.gd`. Worth table in context section 35 ("Built (night run, item 1)").
- **See it:** `godot --headless --path . -s tools/card_worth.gd -- --rules=v3 --games=400` (about 5 minutes).
- **Calls made alone:**
  - **Ripped sail** now lasts 4 moves (it cost 5.9 rounds until the next camp, the single biggest swing in the deck).
  - **Out the oars** rows up to 2 blocks *before* your move and keeps a flying spinnaker (as a replacement for the move it was worth nothing; now +1.4).
  - Both are rules settings (`ripped_moves`, `oars_blocks`, `oars_then_sail`), so older setups are unchanged.
- **Judge:** whether the swings feel right (good cards +1 to +3 rounds, bad −1 to −2.5); the names.
- **Found on the way:** with the deck off, played cards went back into the discard pile and were drawn again at anchors; now an empty deck means no draws.

## Item 2: the night rule (rules v4; section 35, step 2)
- **What:** `--setup=standard` = v3 plus day 6 / night 6 rounds, reefed night moves (1 block, then a rest turn), camping only at night or in the last 2 day rounds (dusk, waiting for dark), 1 point per night round at camp up to 3, traded at leaving or dawn (1 = wind card, 2 = spinnaker), at most 5 wind cards, first player rotating each day. Details in context section 35, "Built (night run, item 2)".
- **Calls made alone:** dusk camping (the last 2 day rounds): without it a boat can only camp by landing on a site during the night itself, since boats can't stop in daylight; points come only from night rounds, so camping early costs ground. Nights at sea are counted as nights in which a boat never camped.
- **Judge:** later, in play (needs items 3 and 14).

## Item 3: the night solver (section 35, step 3)
- **What:** bots that play the night rule exactly (expected turns over the day/night cycle, camp points, stay/leave, the daybreak trade). GDScript reference plus a C++ kernel that matches it bit for bit. Standard_1 solves in about 9 s.
- **See it:** `godot --headless --path . -s tools/rollout.gd -- --setup=standard --games=100`.
- **Found:** boats camp about once a race and spend about 2 of 3 nights at sea: camping still doesn't pay enough, or sites are too far off the route. Items 4 and 5 look at that.
- **Judge:** nothing yet to see in play.

## Item 4: campsite coverage (section 35, step 4)
- **What:** a check that campsites are within about 2 daytime turns (5 blocks of water) of the course, with a choice of 2, and a placer that adds shore sites until 95% of the course corridor passes (or no site helps). On standard_1 the old 24 sites covered only 16% of the course; the placer adds 12 (36 in all) for 90%.
- **Effect:** under v4, camps per boat 1.1 → 1.9 and nights at sea 1.9 → 0.7; nearly every boat camps.
- **See it:** `godot --path . res://presentation/replay.tscn -- --setup=standard --game=1` (the extra tents along the course; the replay is still v3-styled: no night look yet).
- **Calls made alone:** reach measured in blocks of water, not turns (wind-free, so a map passes or fails whatever the wind); the test asks 85%, not 95%, because open water on standard_1 can't be reached from any shore (coves, section 30, should fix that).
- **Judge:** whether 36 tents on standard_1 look crowded.

## Item 5: day/night length rollouts (section 35, step 5)
- **What:** 9 configurations (5/5, 6/6, 8/8 × camp cap 2/3/4), 200 games each. Table and reading in context section 35 ("Built (night run, item 5)"). Tool: `uv run python tools/night_table.py runs/night/*.json`.
- **Decided alone (yours to change):** v4 now defaults to **8 day / 8 night rounds, camp cap 3**: the fairest by seat (49/50/51/50), fewest nights at sea, 2.5 points per camp. Weak spot: the winner is within a round of second in only 30% of games (target 35%).
- **Judge:** the length by feel when you play; to try another, `--rules=_trial_night_5_5_c2` (any of the 9).

## Item 7: no scrolling event text in play
- **What:** the white event log at the bottom left of `play.tscn` is hidden; `--debug` (after `--`) shows it again. The replay viewer keeps its log.
- **Judge:** nothing to judge; the top-left HUD text stays until item 8's cards panel replaces it.

## Item 8: cards HUD
- **What:** `presentation/cards_hud.gd`: a pixel-framed panel per boat along the bottom (seat colour bar, wind cards as little blue cards, spinnakers as yellow sails, held Sailors' Luck cards as labelled mini cards, leg, and a status word: camped with points, resting, lobster pot, ripped sail, spinnaker up, finished). The boat to move has its panel raised and lighter. In hot seat (2+ people) a person's held cards show face down (?) to the others. The per-player text lines at the top are gone; the round line now says the time of day under the night rule ("day, 3 to dark (dusk: camp now)" / "NIGHT, 5 to dawn").
- **See it:** `godot --path . res://presentation/play.tscn -- --setup=standard --players=4 --humans=1`.
- **Calls made alone:** layout, colours, short card labels (TOW, FOG, OAR, +1, MOON, NE); Godot's fallback font (a pixel font is a later polish item).
- **Judge:** the look; whether hidden hands in hot seat is the rule you want.

## Item 9: wind rose
- **What:** the wind indicator (top right in play and replay) is now a compass rose: parchment disc, double ring with 32 ticks, an 8-point star, a red three-petal north marker, and a bold blue wind arrow (white outline) blowing from the wind's source. Drawn in code (`BoardView.draw_wind`), crisp at any zoom. The chart's own rose is unchanged.
- **Judge:** the look and size (about 60 px across).

## Item 10: campsite and Sailors' Luck icons
- **What:** campsites are a two-tone A-frame tent (lit and shaded faces, dark door, red pennant, soft shadow; grey without the pennant when closed to the boat to move). Sailors' Luck anchors are a navy medallion with a gold rim and a white anchor (they were a red "?" disc). Code-drawn: `BoardView.draw_tent`, `BoardView.draw_luck`, reusable by the chart and the HUD.
- **Judge:** the look. Note a tent's pennant can hide behind land (the overlay draws under the land layer).
- **Also:** the night bots now play Full moon (they held it forever before): at the first night turn at sea, and that turn is planned at full speed.

## Item 11: dusk and night light
- **What:** `presentation/daylight.gd` gives a tint per round under the night rule: white by day, warming over the last 2 day rounds (dusk), deep blue at night, a pale dawn on the first day round; a `CanvasModulate` applies it to the board (not the HUD) in play (eased in) and replay. The round line counts rounds to dark and to dawn (item 8).
- **See it:** `godot --path . res://presentation/replay.tscn -- --setup=standard --game=3 --turn=40 --pause` (night); `--turn=28` for dusk.
- **Judge:** the colours (night may be too dark to read the board; the constants are at the top of daylight.gd). The letterbox outside the map isn't tinted.

## Item 14: camp flow in play (night rule)
- **What:** at dusk or night, aim at a campsite and press C to camp (C again picks the trade: points for wind cards or a spinnaker). At camp at night the HUD says "CAMPED, n of 3 points"; **Enter** stays the round, **T** switches the trade, and **a click** on a heading breaks camp (trading now) and sails on reefed. Camping isn't offered before dusk. Bots don't pause in rounds where every racing boat is camped.
- **See it:** `godot --path . res://presentation/play.tscn -- --setup=standard --players=4 --humans=1` and sail to dusk (round 7 under 8/8).
- **Calls made alone:** the T key for the trade (C already cycles camp on/off); a person still presses Enter for each night round they stay (so they can leave any round); bots skip quickly.
- **Judge:** whether pressing Enter through a long night is tedious (an "auto-stay until points are full" toggle is easy to add).

## Item 13: lights at night
- **What:** `presentation/night_lights.gd`: PointLight2D glows (they shine through the night tint) that fade in with dusk: a warm lantern at each sailing boat's masthead, a flickering campfire ashore at a beach camp, a small white anchor light at a camp off rock; none for moored or finished boats. In play and replay (`NightLights.lamp_for` picks the light for both).
- **See it:** `godot --path . res://presentation/replay.tscn -- --setup=standard --game=3 --turn=40 --pause --zoom=close`. Play has a new frame-check option `--round=N` (start at round N; use 9 for night under 8/8).
- **Judge:** 2D lights multiply the colour under them, so on blue water and sails the glow reads whiter than a true warm orange; if you want orange flames, the next step is drawn flame sprites over the light.

## Items 15 and 16: home page and setup screen
- **What:** `presentation/home.tscn` is now the main scene (F5 / `godot --path .`): "MUDSKIPPER" in fat, round balloon letters (code-drawn from a 5x7 grid as overlapping dots with an outline, shine and shadow; each letter bobs out of step) over standard_1's islands with the camera drifting slowly; chunky pixel 3D buttons (`presentation/ui/pixel_button.gd`) that bounce on hover and press down on click: Setup game, Start game, Quit (and Continue, item 17). `presentation/setup_screen.tscn`: players, people (rest are bots), setup (any file in configs/setups/: map + rules), seed (random by default), Back and Start game; the choice is kept in `user://setup.json` (`presentation/launch.gd`), which Start game on the home page uses.
- **See it:** `godot --path .`
- **Calls made alone:** the six balloon colours; a plain blue backdrop on the setup screen; the setup is chosen as a whole (map + rules together) rather than map and rules separately, since settings belong to a map (section 26); day/night lengths are not on the screen yet (they live in the rules file).
- **Judge:** the title letters and buttons; what else belongs on the setup screen.

## Item 17: pause menu with Save
- **What:** Esc in play opens a dimmed pause menu (Resume, Save, Main menu); nobody moves while it's open. Save writes the setup arguments and the full game state (`Game.save_state()`, written with var_to_str) to `user://save.json`; the home page then shows **Continue**, which rebuilds the same setup and loads the state (`Game.load_state()`). Test: a game saved mid-race plays on identically after loading.
- **Calls made alone:** the Continue button on the home page (a save needs somewhere to load); one save slot; Save is refused mid-glide ("can't save yet").
- **Judge:** the flow; whether you want several save slots or a save on quit.

## Item 6: bots go for Sailors' Luck
- **What:** the bots count each anchor a move passes as worth the deck's average card (v3 0.83, v4 0.72 rounds); they now play Full moon (worth +3.2 rounds under v4). v4's voyage has 12 anchors (was 6). Cards drawn per boat on v3: 0.4 → 0.7 with the bonus → 1.7 with 12 anchors.
- **Calls made alone:** the bonus is in the turn search only (bots take anchors near their path, they don't plan detours two moves ahead); 12 anchors.
- **Judge:** whether 12 anchors look too many; Full moon and Lobster pot are the biggest swings (+3.2 / −3.7 rounds).

## Item 18: clouds
- **What:** `presentation/clouds.gd`: 6 soft clouds (clusters of translucent circles, a faint shadow on the sea) drifting with the wind, easing round when it shifts, wrapping round the map; seeded per game. In play (follows the game's wind) and on the home page (from the west).
- **Judge:** they are smooth, not pixel-snapped: say if you want them dithered/pixelated to match the art, fewer, slower, or more opaque.

## Item 23: wakes
- **What:** `presentation/wakes.gd`: foam specks on the overlay (above the water, under land and boats), snapped to the 2 px grid, laid as a boat glides: a 1-block move (a beat) only throws bow spray; 2 to 3 blocks a short V; 4 or more (spinnaker) a long V with a centre trail; specks spread and fade over about 2 s. In play.
- **Not checked by eye:** the frame checks stop before a boat glides, so I haven't watched it move. Play a few turns and judge strength, length and colour. Not added: the bobbing/pitching of the boat itself, and a faint ripple at rest (section 33).

## Item 20: lighthouses
- **What:** `presentation/lighthouses.gd`: 5 code-drawn Maine styles (white cone; black-and-white bands; square tower with a keeper's house; red brick; squat granite), each with a gallery, a yellow lantern room and a red cap. Two per map, on the headlands most surrounded by sea, far apart, seeded by the map; lamps glow at dusk/night. In play only.
- **Checked:** all 5 styles by a frame with them placed in view on purpose (that placement was removed). Not checked: where they stand on standard_1 (about (1840, 425) px and (80, 47) px; the second one is right at the map's corner, so pick a better rule if it looks wrong). The night glow was much too bright and has been turned down, but not re-checked by eye.
- **Judge:** the styles; whether the headland rule picks good spots; code-drawn here rather than through the bake: move them into the bake if you want them in the map art.

## Second run (section 39), B1: top-left round counters
- **What:** the top-left text is now two chunky pixel panels in a new code-drawn 5x7 pixel font (`presentation/ui/pixel_font.gd`, letters shared with the balloon title): **ROUND n**, and under the night rule **DARK IN n** with a sun (yellow; orange in the dusk rounds, when camping opens) or **DAWN IN n** with a moon (pale blue). Numbers at 4 px per font pixel, labels at 2. `presentation/ui/round_counters.gd`; the count comes from `Play.clock(g)` (tested).
- **See it:** `godot --path . res://presentation/play.tscn -- --players=4 --humans=1 --round=7` (dusk; `--round=9` for night).
- **Calls made alone:** the setup line (setup, map, voyage, rules, game number) moved into the `--debug` log, so the game number is still there for bug reports. The turn prompt ("P1 to sail ... [S] spinnaker ... [+/-] wind cards", camp prompts, "the bots are planning...") is still needed to learn the keys, so it moved to one centred line just over the cards HUD instead of being dropped; the wind name stays in it.
- **Judge:** the font and panel look and size; whether the prompt line over the cards should go too (e.g. into a help key).

## Second run (section 39), B2: the pause menu dims the cards HUD
- **What:** the pause menu now sits on its own canvas layer above the HUD, so its dim covers the cards, the round counters, the prompt line and the wind rose. New frame-check flag `--paused` (opens on the pause menu).
- **See it:** `godot --path . res://presentation/play.tscn -- --players=4 --humans=1 --paused` (or Esc in play).
- **Judge:** the dim strength (unchanged, 60%).

## Second run (section 39), B3: menu buttons respond at once
- **Found (measured):** the buttons themselves were fine (they act on release, as buttons do); the pauses were scene loads on the main thread. Every visit to the home page **generated the backdrop map again (3.9 s)**; Start game generated the game's map again (**4.5 s**, of which 3.8 s map and 0.5 s the chart's route line); **Main menu from a game waited for the bots' solver to reach a stopping point (6 to 11 s** while the bots were still planning).
- **What:** `presentation/launch.gd` now keeps each board for the rest of the run (`board_for`, keyed by map and voyage; nothing changes a board after the voyage is laid) with its chart route line, and builds boards on a background thread (`prefetch`): the home page starts the backdrop's and the last setup's at once and fades the backdrop in when ready; the setup screen prefetches the setup you pick. Leaving a game hands the bot build to Launch (`retire`) to stop on its own thread; a new game starts its bot build as soon as the old one has stopped, without holding the screen. A new autoload, `presentation/exit_guard.gd`, joins these threads at quit (Godot crashes if a running thread is destroyed). Quit minimizes the window first, then quits.
- **Now:** home page 0.1 s (first time; the islands fade in about 4 s later), back to home 5 ms, Start game 0.13 to 0.2 s, Main menu 2 ms. Test: a board is built once per run.
- **See it:** `godot --path .` and click around (Setup game, Back, Start game, Esc, Main menu, Start game).
- **Calls made alone:** an autoload for the quit join (the only node that outlives every scene); the solver's stop flag is shared (`Solver.stop`, core/, not touched), so a game started while a left game's build is still stopping waits (on screen, "the bots are planning") until it has; a per-build stop flag in the solver would remove that wait.
- **Judge:** whether anything still feels slow; not checked by eye: that Quit minimizes the window cleanly in full screen.

## Second run (section 39), B4: five save slots, Load, Continue = newest
- **What:** saves go in five slots, `user://saves/slot_N.save` (setup arguments, game state, write time) plus `slot_N.png` (a 320 px screenshot). Pause menu > Save opens the slot list (screenshot, local write time, round, or "empty"); a click writes that slot and the menu says "SAVED TO SLOT n". The home page has **Load** (the same list; only filled slots respond) next to **Continue**, which loads the newest save. `presentation/ui/save_slots.gd` (the list), slot logic in `presentation/launch.gd` (tested: newest slot for Continue, read-back, screenshot kept, overwrite). Play takes `--load=SLOT` (0-based; `--load` alone = newest).
- **See it:** `godot --path .` then Start game, Esc, Save, pick a slot; Main menu; Load.
- **Calls made alone:** the screenshot is the frame just before the pause menu opened (so the menu isn't in it; it does include the HUD); a filled slot is overwritten without asking; your old single save (`user://save.json`) moved into slot 1 (its file time as the write time, no screenshot); Esc in the slot list goes back to the pause menu.
- **Judge:** the list's look; whether overwriting should ask first; whether the picture should leave the HUD out.

## Second run (section 39), B5: camera past the map edges for the HUD
- **What:** the camera may now go past the bottom of the map by the height of the cards HUD and prompt line (104 screen px), and past the top by the round counters' height (80 screen px), worked out at the current zoom (`SeaFrame.view_area`, tested), so at the bottom edge the cards sit over the dark border instead of the map. Sides unchanged. The least zoom still comes from the plain border.
- **See it:** `godot --path . res://presentation/play.tscn -- --players=4 --humans=1` and drag the view to the bottom of the map.
- **Calls made alone:** room at the top as well (the counters cover the top-left corner the same way); none at the sides.
- **Judge:** whether the extra dark band feels like too much; the prompt line's second row (when the bots are planning) still touches the map's last row.

## Second run (section 39), B6: grid toggle
- **What:** **G** in play outlines every grid block (faint white rounded outlines, the move grid's box shape) on the overlay between the water and the land, so the land art covers the blocks under it and the tiles read only on water. G again hides it; the move grid round your boat still shows either way. Frame-check flag `--grid`.
- **See it:** `godot --path . res://presentation/play.tscn -- --players=4 --humans=1 --grid` (or press G).
- **Calls made alone:** the G key; outlines rather than filled boxes (filled boxes tinted the whole sea); land blocks are not drawn over the land; works on any turn but not in the chart view; the prompt line doesn't mention G (it's already long).
- **Judge:** the outline strength (22% white); whether land blocks should show too.

## Second run (section 39), C1: spinnaker icon as a sail, stacked
- **What:** the cards HUD's spinnakers are now little side-on sails: a dark mast and a bellied half-balloon sail in yellow, red, white and yellow bands (the camp is an A-frame tent; these have no point at the top or a flat base). One sail per spinnaker held, fanned: the front one on the left, each one behind peeking out 8 px to the right; the label reads "N spin". A spinnaker being flown counts as one more sail at the front of the stack with a white outline; with none at all, a faint outline sail holds the place. New frame-check flag `--hand=W,S` (every boat gets W wind cards and S spinnakers).
- **See it:** `godot --path . res://presentation/play.tscn -- --players=4 --humans=1 --hand=5,3` (try `--hand=0,0` and `--hand=2,1`).
- **Calls made alone:** side view rather than a front-on "parachute" spinnaker (front-on read as a hot-air balloon at this size); stripes for the classic spinnaker look; the flown one shown in the stack (before, the stack skipped it, so a boat flying its last spinnaker showed nothing).
- **Judge:** whether it reads as a sail at a glance; the fan spacing; the colours.

## Second run (section 39), C2: wind cards as puffs of wind
- **What:** each wind card in the cards HUD is now a little puff of wind: a pale blue three-bump cloud with a dark rim and a white highlight, and two white gust lines (one curled) trailing off its left side. Fanned like the sails (front puff on the left, the rest peeking out 8 px each); past 6 cards the row squeezes so it never runs into the sails. With none, a faint outline puff holds the place. The old blue mini cards are gone.
- **See it:** `godot --path . res://presentation/play.tscn -- --players=4 --humans=1 --hand=5,2` (or `--hand=1,0`).
- **Calls made alone:** dropped the card frame (a puff inside an 8 px card was unreadable); only the front puff shows its gust lines (the others' are under it).
- **Judge:** whether it reads as wind rather than a cloud; five overlapping puffs are countable but busy, so say if you prefer them spaced apart or a single puff with the number.

## Second run (section 39), C3: Sailors' Luck and buoys bigger
- **What:** close view: the Sailors' Luck medallion is a quarter bigger (radius 7.5 to 9.5) and the white anchor inside it half as big again (thicker strokes), so the anchor fills more of the disc; the mark buoys (can, stripe, the arrow round it) are drawn 25% bigger (`BoardView.BUOY_SCALE`), their letter 13 to 15 pt (kept unscaled so it stays crisp). Chart: mark dots 4 to 5 px, letters 12 to 15 pt, to match.
- **See it:** `godot --path . res://presentation/play.tscn -- --players=4 --humans=1 --game=1` (anchors near the start; pan up-right to mark A); `--chart` (or Tab) for the chart.
- **Calls made alone:** the chart still shows no Sailors' Luck anchors (it never has); I left it so, as adding them is a new feature rather than a size change. Say if the chart should show them (a small gold dot would do).
- **Judge:** the sizes (the medallion is now a little taller than a block row); whether the buoy should grow more than 25%.

## Second run (section 39), C4: one wind rose for every view, a bit bigger
- **What:** the compass rose (parchment disc, rings and ticks, 8-point star, red fleur at north, the bold blue wind arrow) now lives in `presentation/ui/wind_rose.gd` (`WindRose.draw(canvas_item, centre, wind)`). Play, replay and the chart all call it. The chart's old plain rose and `BoardView.draw_wind` are gone. It is 25% bigger (`WindRose.SCALE`) and has a small parchment tag under it, "wind NW", in every view (the chart's rose had that label before). Play and replay put it in the top-right corner. The chart puts it in the paper margin to the right of the chart when it fits (so it hides no marks: at its old place inside the corner it covered mark A's letter on circuit_1), or else inside the top-right corner.
- **See it:** `godot --path . res://presentation/play.tscn -- --players=4 --humans=1`, then Tab for the chart.
- **Calls made alone:** the name tag in every view (a rose that is "the same one" in both views needed it in both or neither, and the name helps at a glance); the margin placement on the chart.
- **Judge:** the size; whether the "wind NW" tag in the close view repeats the prompt line too much.

## Second run (section 39), D1: buoys hide boats behind them
- **What:** each mark buoy (can, stripe, arrow, letter) is now its own node, sorted by row with the boats (`z_index` = row x 10, like a boat) and carrying the land occluder at its own row, instead of being drawn on the overlay under everything. A boat a row or more behind a buoy (higher up the screen) is now hidden behind it, a boat in front or in the same row draws over it, and land in front of a buoy still hides it (land behind it no longer clips its arrow). `_buoy` scales its points by hand instead of with `draw_set_transform`, since the occluder reads the drawn points.
- **See it:** `godot --path . res://presentation/replay.tscn -- --game=3` and watch a boat round mark A from the north.
- **Calls made alone:** the arrow and the letter count as part of the buoy, so they hide a boat behind too; the P1..P4 labels stay over everything.
- **Judge:** whether the arrow should stay over boats behind (it's tall, so it covers more of a boat behind than the can does).

## Second run (section 39), D2: tent pennants over the beach behind them
- **What:** the campsite tents are now their own nodes too (like D1's buoys), each with the land occluder at its own row, so only land in front of a tent hides it. The beach behind a tent in the water no longer covers its pole and red pennant. They sort half a row under the boats of the same row, so a camped boat (drawn nudged up its beach) still stands over its own tent, and a boat a row behind is hidden by a tent in front. The tent's soft shadow is drawn as an oval of points (the occluder reads drawn points, not a draw transform).
- **See it:** `godot --path . res://presentation/play.tscn -- --players=4 --humans=1` and look at the tents on the big west island's south shore.
- **Calls made alone:** the whole tent icon is sorted, not just the pennant (one rule for every standing marker).
- **Judge:** nothing new beyond the pennants now showing.

## Second run (section 39), D3: wind shadows outlined and hatched
- **What:** a blanketed block (a sailing boat's wind shadow) is no longer a solid grey-navy patch: it is a 1 px rounded outline with "/" diagonal hatching inside, 5 px apart, in a darker navy at 55% (`SHADOW`, `HATCH_GAP`; the mask is built once, like the grid's boxes). The water shows through, so it no longer reads as a boat's cast shadow.
- **See it:** `godot --path . res://presentation/play.tscn -- --players=4 --humans=1`: the blocks just downwind of the other boats.
- **Calls made alone:** dark navy lines (same hue as before, stronger) rather than white, so they don't compete with the move grid's white outlines; one hatch direction whatever the wind.
- **Judge:** the line strength and spacing; whether the hatching should run along the wind instead.

## Second run (section 39), E: night bot build 168 s to 6 s
- **What:** `Bots.make` on the standard setup (circuit_1, v4 with caps 7/3) took **168 s** (4 s GDScript move tables, then about 20 s of NightCore value iteration per leg, 8 legs). Now **about 6 s** (1.4 s tables, about 0.6 s per leg). Two changes: (1) **value iteration by phase** (`NightCore::solve`, and the GDScript reference `_solve_night`): every turn moves the phase on, so a phase's values depend only on later phases'; the kernel sweeps the phases backwards round the cycle, updating only marked blocks, and updates the blocks of one phase on all cores (same values on any number of threads). On one thread it's 31 s, so the order alone gives 5x and threads another 5x. (2) **move tables skip `Board.leg_after`** for moves whose one-block steps reach no leg (a leg bit per step, from `Board.reaches`): the same tables, 3 s less. A custom re-solve without two used sites takes about 0.13 s.
- **Values:** C++ and GDScript still agree bit for bit (test kept). Compared with the old kernel, every value is within 0.008 (under EPS) or **lower**: about 4,700 states per leg drop, by up to 345 turns, and a few hundred camp states on the last leg by up to 120. These are blocks boxed in for one wind (the turn is lost, so the value reads its own block's next phase) and camp nights, which also read their own block. The old queue never re-queued a block for its own change, so those values stayed stuck high. Both kernels start at BIG and only come down, so lower means closer to the true value. That is a fix, but the bot's play in those states may change slightly.
- **Calls made alone:** no disk cache (not needed at 6 s, and 1.2 GB of values); left the v3 solver (`solver_core.cpp`) alone, though its boxed-in update has the same self-read (it's v3 only now).
- **Judge:** the first bot turn in play should now wait only a few seconds. Memory is unchanged (about 1.2 GB of night values in C++, plus the same again in GDScript copies), which is worth a look some day.

## Second run (section 39), F1: clouds merged into one puffy, shaded shape
- **What:** each cloud is now about 25 to 40 circles (one big one in the middle, a few body puffs, a ring of billows, bigger along the top) merged into one shape and shaded once into a small texture at setup (`presentation/clouds.gd`, `puffs()` and `shade()`; about 110 ms for the six clouds, then one texture draw per cloud and shadow a frame). The outline is the circles' union with the necks filled by a metaball field; the light comes off a height map that is a smooth union of a dome per circle, so the billows show as soft bumps with no seams: lit from the upper left (away from the shadow), a white rim on the sun side, shaded folds between billows, a darker underside, a little noise, in four flat tones (white to a cool blue-grey) at 1 map pixel per texel. The lit tones are nearly opaque (95%), the shade a little thinner (80%), the outermost pixels 50%. The shadow is the same shape, flat navy at 16% (8% on its edge), offset down-right as before. Still six, drifting with the wind, seeded, in play and on the home page.
- **See it:** `godot --path . res://presentation/play.tscn -- --players=4 --humans=1 --game=5` (two clouds in the first view: by the lighthouse and over the south island).
- **Calls made alone:** clouds about a third smaller across than my first try (the full-size ones covered a third of the screen at play zoom); more opaque than the old 40% puffs (at that alpha the shading vanished and they read as fog or glass); no ordered dither (a checkerboard looked noisy at this pixel size; noise breaks up the tone steps instead); round underneath, no flat base, as you asked.
- **Judge:** size and opacity (`ALPHAS`, the `w` range in `puffs()`); whether the shadow should be stronger; the tones (`TONES`).

## Second run (section 39), F2: birds now and then
- **What:** `presentation/birds.gd`: every 18 to 40 s a loose V of 3 to 7 small dark birds (half-wingspan 3 to 4.5 px, navy at 60%) crosses the part of the map on screen, at 28 to 40 px/s, in any heading, flapping in bursts (a gull-like bent wing) and gliding between with the wings a little raised, each bird bobbing slightly. Flocks start just outside the current view and leave past the far side, so they're seen wherever the camera is; the first comes 1.5 s in, already part way across. Timing, headings and flock shapes are seeded (from the game's seed, like the clouds). The clouds add the birds as a child, so they're in play and on the home page with no other changes, and fly over the clouds.
- **See it:** `godot --path . res://presentation/play.tscn -- --players=4 --humans=1 --game=5` (a flock crosses the sea north-west of the middle island in the first seconds); then watch for the next ones.
- **Calls made alone:** dark silhouettes rather than white gulls (white would read as the sea's wave flecks; not tried); spawning from the camera view rather than across the whole map (a flock crossing the full map would rarely be on screen); over the clouds rather than under (under, a cloud would hide them half the time).
- **Judge:** how often (`WAIT`), size and strength (`SPAN`, `COLOUR`), speed.

## Second run (section 39), G and I (lighthouses): 3D models baked onto grass headlands, sweeping beams at night
- **What:** the five Maine styles are now 3D meshes (`art/lighthouses/model.py`, palette `art/palettes/lighthouse-painterly.json`): tapered tower (white cone with an oil house; black-and-white bands with a keeper's house; square tower on the gable of a Cape house; red brick with a keeper's house; squat granite), stone footing, door and windows, gallery deck and rail, glazed lantern room, cap and vent; houses with gable roofs and brick chimneys, set landward (north-west) of the tower. `tools/bake_map.py` renders them with the board camera, the map's light (front left) and pixgen's tones and outlines, and draws them **into land.png per pixel in 3D**: a pixel shows only where the model is nearer the camera than the terrain, so the footing sinks into the grass, and the depth map takes the model's ground depth so boats and trees sort against it. The code-drawn towers are gone; the towers now show in play, replay and map_test.
- **Placement (bake):** grass only (meadow or forest, trees cleared round the tower and in front of it), 2.5 to 6 m back from the coast and at least 1 m up (never a cliff face), level under the tower (it stands at the lowest point, so nothing floats), the ground behind it where the house goes no lower and at most 1.2 m higher; the most open to the sea within about 10 m wins (points, headlands, small islands), meadow a little ahead of forest, 4 blocks in from the faded map edge, 60 m apart, two per map. Styles are a seeded shuffle per map: standard_1 has the white cone and the granite tower, circuit_1 the square tower with its house (on the small island north-east of the start) and the granite tower (west). map.json now lists each one's style, lamp and foot (world px); `BakedMap.lighthouses` passes them on.
- **Night (`presentation/lighthouses.gd`):** each lighthouse turns two opposite beams (a rotating lens): a soft additive PointLight2D cone, narrow at the lamp, widening a little, fading out about 12 blocks away, turning in a level circle at lamp height (so squeezed to an ellipse by the camera's elevation), 6 to 10 s a turn by style. The lantern glows and **flashes as a beam swings past the viewer**, with a faint halo on the ground round the tower. All fade in with dusk like the other night lights. In play and replay.
- **See it:** day: `godot --path . res://presentation/map_test.tscn -- --view=close --at=51,24 --zoom=2` (the square tower on its island) and `--at=7,10` (granite, west); night: add `--night` (new map_test flag: night tint, lighthouses lit).
- **Calls made alone:** baked into the land rather than sprites placed at load (sits into the terrain, sorts with boats, matches the trees); towers about 4 to 5 m to the cap at 0.8 scale (a little over the trees); beams as 2D lights, so on water they take the water's colour (a pale cyan shaft) rather than a white haze; beams light land too (no occlusion); one beam pair per lighthouse, no per-light flash codes. Refactor: `lab.load_model` / `lab.model_mesh` split out of `lab.model_sprite`.
- **Judge:** the models (proportions, the gallery's dark ring, roof colour), size against trees, the sites (both maps), beam strength and reach (`BEAM_ENERGY`, `BEAM_REACH`), turn speed (`PERIODS`), the flash.

## Second run (section 39), H1: rocks where a shore looks like a campsite but isn't
- **What:** two kinds of small granite boulders, made with the bake's own rock generator (`lab.boulder`, split out of `lab.rock_tris`), so they look like the rocks already on the coast.
  - **Empty coves get a rock pile.** The bake renders, for every cove, a pile of up to 10 boulders along the notch's shore, drawn in 3D against the terrain like the lighthouses (only the pixels nearer the camera than the land). The piles go into `maps/<map>/cove_rocks.png`, one 96 x 80 cell per cove, listed in map.json (`coves`, `cove_cell`, `cove_pivot`). In play and replay, `BoardView` puts a pile on every cove the voyage left empty (`BoardView.empty_coves`, `BakedMap.cove_rocks(b)`). On the standard setup that is 15 of the 56 coves.
  - **Open beaches get a rocky waterline.** On maps with coves, natural beaches more than 2 blocks from every cove (`COVE_CLEAR`) get boulders along the waterline (`bake_map.beach_rocks`, `BEACH_ROCKS` 0.2 per field point, 0.3 to 0.6 m). The sand behind stays, so the coast still varies, but the beach no longer reads as a place to land. The start beach is left clear, and so are the beaches in and beside coves (a cove's own beach is what makes a beach camp).
- **Why the split (calls made alone):** the voyage picks which coves are campsites, and the bake doesn't know the voyage. A setup can swap the voyage (`--voyage=`, other setups), and the same map would then need different rocks. So the bake makes a pile for **every** cove and the game shows the piles for the coves its voyage leaves empty. Nothing about voyages goes into the bake, and the piles still look baked. I turned down two other options. Letting the map config own which coves are campsites would move a voyage choice into the map. Baking the standard voyage's sites would be wrong for every other voyage. Beaches away from coves can never be campsites on a padded map (the voyage camps only in coves there), so those rocks are fixed per map and go straight into land.png. Maps without coves (standard_1) are unchanged: their campsites can be any shore block. Its rebake is byte-identical.
- **See it:** `godot --path . res://presentation/play.tscn -- --players=4 --humans=1 --look=24,36` (new frame-check flag `--look=X,Y`: open the close view on that block). The empty cove at (24,37) is full of boulders, and the beach camp at (20,37) to its left is clear. `--look=60,34` shows a rocky natural beach on the bay's north shore.
- **Judge:** the amount: the pile size (`COVE_ROCKS`, the boulder size), and the beach rock density (`BEACH_ROCKS`; at 0.05 it was a few pebbles and the beach still looked inviting); whether `COVE_CLEAR` 2 blocks leaves too much open sand near coves. Cliffs instead of rocks were not tried. Non-beach dents in the cliff coast (not coves) get nothing new. They didn't read as landing spots to me.

## Second run (section 39), H2: campsites behind land show through it
- **What:** each campsite tent now has a "ghost" drawn with the land occluder reversed (`occlude.gdshader`'s new `behind` uniform; `BakedMap.occluder(at, row, true)`). It shows only the parts of the tent that land or trees in front hide. Where the tent is in plain view nothing changes. Where a headland, an island or forest hides it (the north-facing coves, seen from the south), its outline shows on top of the land at the site: a cream rim over a dark edge, a faint fill in the tent's colour (grey when closed to the boat to move), and the pole and pennant (`BoardView.draw_tent_ghost`). A tent half hidden shows half solid, half ghost.
- **See it:** `godot --path . res://presentation/play.tscn -- --players=4 --humans=1 --look=49,25`: the site behind the lighthouse island shows through it, and the one on its south shore is solid. `--look=30,24`: two sites behind the forest.
- **Calls made alone:** an x-ray outline at the site itself rather than a floating marker above the land (it marks the exact block, and it adds nothing to the screen where the tent is already visible); the same for closed sites, in grey. Hidden boats and Sailors' Luck anchors get no ghost (not asked; anchors sit in open water).
- **Judge:** the strength of the ghost on the forest (rim and fill alpha in `draw_tent_ghost`). Also, is an outline enough, or do you want a marker that lifts above the land? The four-facing camera (group J) may make this less needed.

## Second run (section 39), I1: trees as sprites that sway with the wind (night-run item 19, first half)
- **What:** the bake no longer paints trees into land.png. It writes `trees.png` (every species, size and shade, cropped to one 37 x 52 cell each) and lists each tree in map.json (`trees`: foot in world px, cell, sort row; `tree_cell`, `tree_pivot`, `tree_columns`). Same spots, species and picks as before, so the forests are as full as they were (circuit_1: 2151 trees). `BakedMap` draws them with `presentation/trees.gdshader`: one MultiMeshInstance2D per tenth of a row, at the z_index a boat in that row gets, so boats, tents and trees sort by row like everything else. A tree is hidden only where land more than 0.35 rows in front of its foot stands over it (below the foot, the ground just in front never hides it), so the ground a tree stands on no longer nibbles its outline (granite used to poke through the forest where the lower trees were cut).
- **Sway:** `BakedMap.set_wind(w)` (`BoardView.set_wind`, called by play and replay with the game's wind, map_test with its NW wind). The crowns lean downwind (0.6 px at the top) and swing about that (0.9 px), shifted in whole pixels per sprite row so they stay crisp; gusts roll downwind across the forest with a little per-tree jitter; a wind change eases round over about 2 s. Costs one shared material and about 400 small draw calls.
- **Depth:** `depth.png` is now land only (boats are sorted against trees by row, not masked by tree silhouettes, which would leave slivers as the trees move); `tree_depth.png` keeps the old land-and-trees depth for the campsite x-ray (H2), whose ghost now draws over the trees (`GHOST_Z`).
- **See it:** `godot --path . res://presentation/map_test.tscn -- --view=close --at=30,24 --zoom=2`, or play.
- **Calls made alone:** same art as before (the spruce/fir/pine/birch models); sway this small (`lean`, `sway` in trees.gdshader: at 1 to 2 px it reads as a breeze, at 6 px as a gale); a tent's x-ray now draws over a boat in front of it too (rare, faint).
- **Judge:** the sway amount and speed (watch a forest a while), and whether any tree now shows over a ridge that should hide it (`slack`).

## Second run (section 39), I2: outlines on the land
- **What:** the terrain palette (`art/palettes/terrain-painterly.json`) had its outline tone (tone 0) equal to its darkest shade, so the land had no outlines at all. Each material now has a dark outline shade, like the trees' and the lighthouses'. pixgen's silhouette ring and its outlines where materials meet at a depth jump now show. New `lab.edges()` (called by the bake after `detail()`) adds the ones pixgen can't see: the **top edge of every wall, riser and bank** (the first pixel of a steep face under a level top: cliff tops, ledge steps, coastal banks; a dark line under the existing bright grass lip), and **ridges in front of the same ground** (a depth jump of 1 m within one material). The waterline gets no dark line (the surf draws that edge). Cove rock piles and shore boulders pick up the outline too.
- **See it:** `godot --path . res://presentation/map_test.tscn -- --view=close --at=30,24 --zoom=2`.
- **Calls made alone:** the outline shades (darker and a little cooler than each ramp's base, softer than the trees' near-black); no line at the waterline; thresholds `CREASE_TOP` 0.8, `CREASE_FACE` 0.55, `RIDGE_M` 1.0 in lab.py.
- **Judge:** the strength (the shades in the palette's first column), and whether the cliff-top line wants to be thicker.

## Second run (section 39), I3: texture on rocks, cliffs, sand and grass
- **What:** new `lab.texture()` (bake, between `detail()` and `edges()`), in each ramp's own shades and lit like the meshes (front left, above): **grass** (meadow and forest floor) gets small tufts, a lit "v" over a shadow pixel (`TUFTS` 1.2% of grass pixels); **granite and slab** (cliffs, shore rocks, boulders) get a speckle (`SPECKLE` 3.5%) and short horizontal joints, a dark crack with a lit lip above, every 7 px jittered per column band, across the existing vertical streaks; **sand** a faint grain speckle. Both maps rebaked.
- **See it:** `godot --path . res://presentation/map_test.tscn -- --view=close --at=30,24 --zoom=2` (the big cliff on the west end of the middle island shows the joints and speckle; the meadow on the east end the tufts).
- **Calls made alone:** screen-space texture (a fixed seed per pixel) rather than texture in 3D: the art is baked for one view, so it can't swim; joints run level on the screen, which reads right on the front-facing cliffs that dominate the view.
- **Judge:** the speckle on big flat cliff faces may read a little dotty (lower `SPECKLE`, or cluster it); tuft density; whether the joints want to be longer or more regular (blockier granite).
