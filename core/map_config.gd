extends RefCounted
## Settings for one generated board: land only, so everything here is what a
## bake depends on (the voyage is core/voyage_config.gd). Plain data; a named
## file in configs/maps/ lists what differs from these defaults
## (context/context.md section 15). The same config always gives the same board.
##
## Defaults: the medium standard archipelago (context/context.md section 10),
## a first guess at 4 players in about 90 minutes.

var seed_value := 1  # not `seed`, which would shadow the built-in
var width := 60  # blocks
var height := 40
var frequency := 0.09  # noise frequency in cycles per block: higher = smaller islands
var land := 0.08  # noise level above which a block is land: higher = less land
var hill_step := 0.12  # noise per height step above the land level
var edge := 2  # blocks of open water kept along the map edge
var channel := 2  # every water block sits in a channel x channel square of water
var pad := false  # water touching land (side or corner) is closed to sailing
## coves (context section 30): up to this many one-block notches cut into
## straight coasts of a padded map, each a campsite spot with its mouth
## reopened; at least cove_spacing blocks apart
var coves := 0
var cove_spacing := 4.0
## island shapes (context section 27): each a Dictionary {"shape": "ellipse",
## "center": [x, y], "radius": [rx, ry] as fractions of the map, optional
## "angle" in degrees, "rough" (noise weight, default 0.5), "sea" (cuts water
## instead of adding land)}. Empty = pure noise islands (frequency, land)
var layout: Array = []
var coast_detail := 0.5  # layout maps: weight of finer noise on the coasts
var mark_clear := 3.0  # radius of open water kept round each mark, blocks
var start_clear := 5.0  # the same round the start line
## start beach (context section 33): the way a boat on it faces the start
## square, a unit [x, y]; zero = no beach. Slots beach_back blocks behind the
## start, 2 apart across, on the closed padding in front of a straight strip
## of sand
var beach_dir := Vector2.ZERO
var beach_slots := 6
var beach_back := 2
var beach := 0.15  # second noise above which the shore is beach, not granite
var tree_chance := 0.4  # per forest art cell
var max_tries := 50  # seeds tried by generate_fair() before giving up
## course as fractions of the map: start line centre, then marks A, B, C.
## The voyage drops the marks but routes through these spots, which the
## generator keeps open (mark_clear), so a route there fits any baked map
var start := Vector2(0.5, 0.9)
var marks: Array[Vector2] = [Vector2(0.88, 0.5), Vector2(0.5, 0.1), Vector2(0.12, 0.5)]
