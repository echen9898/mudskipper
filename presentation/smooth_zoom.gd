extends RefCounted
## Smooth zoom that settles on a crisp level (context section 28, session 16).
##
## Each wheel click or gesture moves a goal zoom a small step; value eases
## towards it. When input stops, the goal snaps to a crisp level: one where a
## game pixel covers a whole number of screen pixels (k / scale).

const STEP := 1.04  # goal zoom per wheel click or unit of two-finger scroll
const EASE := 14.0  # how fast value follows the goal, per second
const SETTLE := 0.15  # seconds without input before the goal snaps crisp

var value := 1.0  # the zoom to draw at
var goal := 1.0
var _from := 1.0  # the goal when the gesture began
var _idle := INF  # seconds since the last zoom input


## Takes a zoom input. Returns false if the event is not one.
func feed(event: InputEvent) -> bool:
	var f := factor(event)
	if f == 0.0:
		return false
	if _idle >= SETTLE:
		_from = goal
	goal *= f
	_idle = 0.0
	return true


## Advances the ease, and snaps the goal crisp once input has stopped.
##
## Args:
##	delta: Seconds since the last step.
##	scale: Screen pixels per game pixel at zoom 1.
##	lo: The smallest zoom allowed.
##	hi: The largest zoom allowed.
func step(delta: float, scale: float, lo: float, hi: float) -> void:
	goal = clampf(goal, lo, hi)
	value = clampf(value, lo, hi)
	_idle += delta
	if _idle >= SETTLE and _idle - delta < SETTLE:
		goal = settle(goal, _from, scale, lo, hi)
	var t := 1.0 - exp(-EASE * delta)
	value = goal if absf(value - goal) < 0.002 else exp(lerpf(log(value), log(goal), t))


## Jumps straight to the goal (before a camera move that sets its own zoom).
func finish() -> void:
	value = goal


## How much a zoom input scales the goal: 0 if the event is not one. A Mac
## trackpad sends gestures, not wheel clicks: pinch, or two-finger scroll up
## and down, zooms.
static func factor(event: InputEvent) -> float:
	if event is InputEventMagnifyGesture:
		return event.factor
	if event is InputEventPanGesture:
		return pow(STEP, -event.delta.y)
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
		return STEP
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		return 1.0 / STEP
	return 0.0


## The crisp level a gesture from `from` to `goal` lands on: the nearest, or
## the next one on in the direction zoomed if the nearest is where it began,
## within [lo, hi].
static func settle(goal: float, from: float, scale: float, lo: float, hi: float) -> float:
	var k := roundi(goal * scale)
	if is_equal_approx(k / scale, from) and not is_equal_approx(goal, from):
		k += 1 if goal > from else -1
	return clampi(k, ceili(lo * scale - 0.001), maxi(floori(hi * scale + 0.001), ceili(lo * scale - 0.001))) / scale


## Screen pixels per game pixel at zoom 1, for the viewport n is in.
static func screen_scale(n: Node) -> float:
	return float(n.get_tree().root.size.x) / n.get_viewport_rect().size.x
