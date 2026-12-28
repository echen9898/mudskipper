extends "res://tests/test_case.gd"
## Every map's art is current (context section 28): a stale or missing bake
## fails here, so a forgotten `uv run python tools/bake_map.py` can't slip by.


func test_every_map_baked_and_current() -> void:
	var out: Array = []
	var code := OS.execute("uv", ["run", "python", ProjectSettings.globalize_path("res://tools/bake_map.py"), "--check"], out, true)
	check(code == 0, "stale bakes, run `uv run python tools/bake_map.py`:\n%s" % "".join(out))
