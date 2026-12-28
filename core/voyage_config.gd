extends RefCounted
## Settings for the voyage laid over a board (core/voyage.gd): the route,
## campsites and anchors. Changing these never touches the land, so baked maps
## stay valid. A named file in configs/voyages/ lists what differs from these
## defaults (context/context.md section 15).

var seed_value := 1  # places the campsites and anchors
## areas to reach in order after the start, as fractions of the map; the last
## finishes. [north] is point to point, [north, start] out and back
var route: Array[Vector2] = [Vector2(0.5, 0.1)]
## marks to round to port before the route, in order, as fractions of the
## map (context section 29): each is a closed buoy block with a gate, a ray
## from it out to the edge, pointing away from the middle of the marks; a
## boat rounds it by crossing the ray once with the mark on its left
var marks: Array[Vector2] = []
## where the course starts, as a fraction of the map; (-1, -1) uses the map's
## start (MapConfig.start), which also shapes the land, so a voyage can move
## its start without rebaking the map
var start := Vector2(-1, -1)
var radius := 1.6  # blocks round each route point that count as reaching it
var keep_clear := 5.0  # no campsite or anchor this close to the start or a route point
var campsites := 10
var campsite_spacing := 7.0  # blocks between campsites, at least
var anchors := 6
var anchor_spacing := 8.0
## rules v3 (context sections 23, 25): a start square every boat must sail
## through first (leg 0), with the boats on a grid behind it: one row across
## the course, grid_back blocks behind, slots 2 apart so no boat blankets
## another in any wind
var start_square := false
var grid_back := 2
var grid_slots := 4
## the last route point is a single finish square, not an area round it
var finish_square := false
## a closed mark block either side of each start or finish square, across the
## way the course runs through it: the line's two ends, so a boat can't slide
## along the line into the square
var line_marks := false
## campsite coverage for the night rule (context section 35): every block of
## the course corridor (open blocks within `corridor` of the shortest route)
## should have at least site_choice campsites within site_reach blocks of
## water (about 2 daytime turns at 5); the placer adds shore sites until
## site_cover of the corridor does. site_reach 0 = no check, no extra sites
var site_reach := 0
var site_choice := 2
var site_cover := 0.95
var corridor := 3
var cover_spacing := 3.0  # blocks between an added site and any other, at least
