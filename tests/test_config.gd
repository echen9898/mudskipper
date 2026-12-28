extends "res://tests/test_case.gd"
## Named config files and setups (context/context.md section 15).

const ConfigFile_ := preload("res://core/config_file.gd")
const Setup := preload("res://core/setup.gd")
const GameConfig := preload("res://core/game_config.gd")
const VoyageConfig := preload("res://core/voyage_config.gd")


func test_json_values_take_the_config_types() -> void:
	var cfg := GameConfig.new()
	check(ConfigFile_._convert(cfg.max_energy, 8.0) is int, "whole numbers become ints")
	check(ConfigFile_._convert(cfg.max_energy, 8.5) == null, "8.5 is no int")
	check(ConfigFile_._convert(cfg.energy_cost, [0.0, 3.0, 1.0, 1.0, 1.0]) == [0, 3, 1, 1, 1], "typed int arrays")
	check(ConfigFile_._convert(cfg.deck, {"cocoa": 4.0}).cocoa is int, "deck counts become ints")
	var route: Variant = ConfigFile_._convert(VoyageConfig.new().route, [[0.5, 0.1], [0.5, 0.9]])
	check(route is Array and route.is_typed() and route[1] == Vector2(0.5, 0.9), "routes become typed Vector2 arrays: %s" % [route])
	check(ConfigFile_._convert(VoyageConfig.new().route, [[0.5]]) == null, "a one-number point is refused")


func test_every_setup_and_config_loads() -> void:
	for kind_cfg: Array in [["maps", "res://core/map_config.gd"], ["voyages", "res://core/voyage_config.gd"], ["rules", "res://core/game_config.gd"]]:
		for file in DirAccess.get_files_at(ConfigFile_.DIR + kind_cfg[0]):
			var err := ConfigFile_.apply(load(kind_cfg[1]).new(), kind_cfg[0], file.get_basename())
			check(err == "", err)
	for file in DirAccess.get_files_at(ConfigFile_.DIR + "setups"):
		var s: RefCounted = Setup.named(file.get_basename())
		check(s.error == "", s.error)


func test_swaps_replace_one_part() -> void:
	var s: RefCounted = Setup.named("standard", {"voyage": "out_and_back"})
	check(s.error == "" and s.names.voyage == "out_and_back" and s.names.map == "standard_1", s.describe())
	check(s.voyage.route.size() == 2, "the swapped voyage was loaded")
	check(Setup.named("standard", {"rules": "no_such_rules"}).error != "", "a missing file is an error")
