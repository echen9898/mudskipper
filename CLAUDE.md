# Mudskipper (was "Yacht race")

Night run in progress: follow context section 36, commit after each item, log in context/review.md.

Read `context/context.md` before doing anything. Its "Where things stand" section says what is built and what comes next, and its section 2 has the working agreement and the environment gotchas. Discuss first, write the decision in the doc, then build.

- Tests: `godot --headless --path . -s tests/run.gd`
- Native solver (C++, context section 34): `native/build.sh`, then `godot --headless --path . --import` (without it the solver falls back to GDScript, about 30x slower)
- Art: `uv run python -m pixgen.build art assets`, then `godot --headless --path . --import`
- Map test frame: `godot --path . res://presentation/map_test.tscn --write-movie <scratch>/f.png --quit-after 3 -- --view=close` (or `--view=chart`)
- Bake a preset map: `uv run python tools/bake_map.py standard_1` (a file in `configs/maps/`; then `godot --headless --path . --import`)
- Rollouts: `godot --headless --path . -s tools/rollout.gd -- --games=200 [--setup=standard] [--spite=X] [--voyage=out_and_back] [--rules=...] [--out=f.json]` (writes a metrics JSON, default `runs/`) (configs in `configs/`, context section 15)
- Replay a bot game: `godot --path . res://presentation/replay.tscn -- --game=K [--voyage=out_and_back] [--turn=N --pause --zoom=close]` (frame check: add `--write-movie <scratch>/r.png --quit-after 3` before `--`)
- Play: `godot --path . res://presentation/play.tscn -- --setup=standard --players=4 --humans=1` (frame check: add `--write-movie <scratch>/p.png --quit-after 3` before `--` and `--aim=2,-1` after it)
- Undistorted frame check, any scene: add `--windowed` before `--` and `--shot=<scratch>/s.png` after it (saves the full-resolution window after 2 s and quits; `--write-movie` frames are squeezed on this Mac, whose window opens maximized).
- Art trials: `uv run python art/_style_lab/lab.py` (export a board first with `tools/dump_board.gd`; see the lab's docstring)
