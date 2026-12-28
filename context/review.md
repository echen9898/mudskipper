# Review list for Eric (night run, context section 36)

One entry per item built: what it is, how to see it, what to judge, and any call Claude made alone. Newest at the bottom.

## Before the run (session 23)
- **Folder renamed to mudskipper:** the bake's staleness hash used paths that included the folder name, so the rename made both maps stale; it now hashes paths from the project folder and skips dotfiles (`.DS_Store`). Both maps rebaked identically (map.json equal apart from the hash). The C++ build cache was rebuilt from scratch (CMake caches absolute paths). 65 tests pass.
- **.gitignore:** added `.DS_Store`, `*.tmp`, editor folders, `art/_style_lab/out/` (regenerated art trials). Already ignored: `.godot/`, `.venv/`, `runs/`, `native/build|bin|godot-cpp`.
- **Project name:** `project.godot` and CLAUDE.md now say Mudskipper. Note: the C++ library is still called `libyacht_native` (renaming it touches the build and the .gdextension; left as is).
