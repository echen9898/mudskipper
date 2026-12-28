extends SceneTree
## Writes a generated board to JSON, for offline art experiments.
##
## Usage: godot --headless --path . -s tools/dump_board.gd -- --map=circuit_1
##	--out=PATH  (--map names a file in configs/maps/)

const MapConfig := preload("res://core/map_config.gd")
const MapGen := preload("res://core/map_gen.gd")
const ConfigFile_ := preload("res://core/config_file.gd")


func _initialize() -> void:
	var cfg := MapConfig.new()
	var out := "user://board.json"
	var map_name := "circuit_1"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--map="):
			map_name = arg.trim_prefix("--map=")
		elif arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
	var err := ConfigFile_.apply(cfg, "maps", map_name)
	if err != "":
		printerr(err)
		quit(1)
		return
	var b: RefCounted = MapGen.generate_fair(cfg)
	var marks := []
	for m: Vector2i in b.marks:
		marks.append([m.x, m.y])
	var starts := []
	for s: Vector2i in b.start_blocks:
		starts.append([s.x, s.y])
	var sand := []
	for s: Vector2i in b.beach:
		sand.append([s.x + b.beach_land.x, s.y + b.beach_land.y])
	var coves := []
	for c: Vector2i in b.coves:
		coves.append([c.x, c.y])
	var data := {"beach": sand, "coves": coves, "config_seed": cfg.seed_value, "seed": b.get_meta("seed"), "width": b.width, "height": b.height, "land": Array(b.land), "marks": marks, "start_blocks": starts}
	var f := FileAccess.open(out, FileAccess.WRITE)
	f.store_string(JSON.stringify(data))
	f.close()
	print("wrote ", out)
	quit()
