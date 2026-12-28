extends "res://tests/test_case.gd"
## The close view's zoom settling and border clamp (context section 28).

const SmoothZoom := preload("res://presentation/smooth_zoom.gd")
const SeaFrame := preload("res://presentation/sea_frame.gd")


func test_zoom_settles_on_a_crisp_level() -> void:
	# scale 2: crisp levels are 0.5, 1, 1.5, 2
	check(is_equal_approx(SmoothZoom.settle(1.4, 1.0, 2.0, 0.5, 2.0), 1.5), "nearest crisp level")
	check(is_equal_approx(SmoothZoom.settle(1.1, 1.0, 2.0, 0.5, 2.0), 1.5), "a small zoom in still moves one level on")
	check(is_equal_approx(SmoothZoom.settle(0.9, 1.0, 2.0, 0.5, 2.0), 0.5), "a small zoom out still moves one level back")
	check(is_equal_approx(SmoothZoom.settle(1.0, 1.0, 2.0, 0.5, 2.0), 1.0), "no zoom stays put")
	check(is_equal_approx(SmoothZoom.settle(0.6, 1.0, 2.0, 0.645, 2.0), 1.0), "never below the least zoom: rounds up into range")
	check(is_equal_approx(SmoothZoom.settle(2.0, 2.0 - 0.1, 3.0, 0.5, 2.0), 2.0), "never above the most")


func test_zoom_eases_to_the_goal_and_snaps() -> void:
	var z := SmoothZoom.new()
	var pinch := InputEventMagnifyGesture.new()
	pinch.factor = 1.1  # a small pinch out from 1: nearest is still 1
	z.feed(pinch)
	for k in 60:
		z.step(1.0 / 60.0, 2.0, 0.5, 2.0)
	check(is_equal_approx(z.value, 1.5) and is_equal_approx(z.goal, 1.5), "settled crisp at 1.5: %s" % z.value)


func test_view_stays_inside_the_border() -> void:
	var area := Rect2(-50, -50, 1100, 600)
	check(SeaFrame.clamp_centre(Vector2(0, 0), Vector2(400, 200), area) == Vector2(150, 50), "pushed in from the top-left corner")
	check(SeaFrame.clamp_centre(Vector2(500, 250), Vector2(400, 200), area) == Vector2(500, 250), "inside is left alone")
	check(SeaFrame.clamp_centre(Vector2(0, 0), Vector2(2000, 200), area).x == 500, "centred where the view is wider")
	check(is_equal_approx(SeaFrame.min_zoom(Vector2(1100, 300), area), 1.0), "least zoom fills the tighter axis")
