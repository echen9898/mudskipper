# Review list for Eric (night run, context section 36)

One entry per item built: what it is, how to see it, what to judge, and any call Claude made alone. Newest at the bottom.

## Before the run (session 23)
- **Folder renamed to mudskipper:** the bake's staleness hash used paths that included the folder name, so the rename made both maps stale; it now hashes paths from the project folder and skips dotfiles (`.DS_Store`). Both maps rebaked identically (map.json equal apart from the hash). The C++ build cache was rebuilt from scratch (CMake caches absolute paths). 65 tests pass.
- **.gitignore:** added `.DS_Store`, `*.tmp`, editor folders, `art/_style_lab/out/` (regenerated art trials). Already ignored: `.godot/`, `.venv/`, `runs/`, `native/build|bin|godot-cpp`.
- **Project name:** `project.godot` and CLAUDE.md now say Mudskipper. Note: the C++ library is still called `libyacht_native` (renaming it touches the build and the .gdextension; left as is).

## Item 1: deck v3 and card worth (section 35, step 1)
- **What:** the new deck in `configs/rules/v3.json`; new cards Up with the loons (extra turn), Full moon (held, for the night rule), Borrowed spinnaker (`spare_spinnaker`), Damp sleeping bag = next camp restocks nothing. Measuring tool `tools/card_worth.gd`. Worth table in context section 35 ("Built (night run, item 1)").
- **See it:** `godot --headless --path . -s tools/card_worth.gd -- --setup=v3 --games=400` (about 5 minutes).
- **Calls made alone:**
  - **Ripped sail** now lasts 4 moves (it cost 5.9 rounds until the next camp, the single biggest swing in the deck).
  - **Out the oars** rows up to 2 blocks *before* your move and keeps a flying spinnaker (as a replacement for the move it was worth nothing; now +1.4).
  - Both are rules settings (`ripped_moves`, `oars_blocks`, `oars_then_sail`), so older setups are unchanged.
- **Judge:** whether the swings feel right (good cards +1 to +3 rounds, bad −1 to −2.5); the names.
- **Found on the way:** with the deck off, played cards went back into the discard pile and were drawn again at anchors; now an empty deck means no draws.
