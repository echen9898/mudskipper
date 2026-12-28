#!/bin/sh
# Builds the SolverCore GDExtension (context section 34) into native/bin/.
# Fetches godot-cpp at a pinned revision and generates its bindings from the
# installed Godot's own API dump, so they match this Godot exactly.
set -e
cd "$(dirname "$0")"
REV=7d69bf214ce5f4bd2a75ce9047f606bdd536e679  # godot-cpp master, 2026-12
if [ ! -f godot-cpp/CMakeLists.txt ]; then
	mkdir -p godot-cpp
	git -C godot-cpp init -q
	git -C godot-cpp fetch -q --depth 1 https://github.com/godotengine/godot-cpp "$REV"
	git -C godot-cpp checkout -q FETCH_HEAD
fi
mkdir -p build
(cd build && godot --headless --dump-extension-api >/dev/null 2>&1)
cmake -S . -B build -DCMAKE_BUILD_TYPE=Release -DGODOTCPP_CUSTOM_API_FILE="$PWD/build/extension_api.json"
cmake --build build --config Release -j 8
