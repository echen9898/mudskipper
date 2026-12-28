extends Node
## Fills the window with the game at a whole-number pixel scale.
##
## Godot's integer scale mode alone floors the scale and leaves borders up to
## one scale step wide, and aspect "expand" still recomputes the drawn area
## from the 960x540 base. This picks the largest whole scale that keeps at
## least BASE game pixels visible, then sizes the game view to the window at
## that scale (aspect "keep" takes it as given), so the border is under one
## game pixel.
##
## Also, for any scene: full screen at launch unless --windowed or
## --write-movie is given, and --shot=PATH after `--` saves the window at its
## full resolution after SHOT_AFTER seconds, then quits (an undistorted frame
## check: --write-movie squeezes the window into its own frame size, which
## on a screen that opens the window maximized changes the shape).

const BASE := Vector2i(960, 540)
const SHOT_AFTER := 2.0


var _last_window := Vector2i.ZERO
var _shot := ""
var _age := 0.0


# full screen at launch (context section 28); frame checks keep the window
func _ready() -> void:
	var args := OS.get_cmdline_args()
	if not ("--windowed" in args or "--write-movie" in args):
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shot="):
			_shot = arg.trim_prefix("--shot=")


# ponytail: polls the window size each frame instead of using size_changed.
# The signal fires midway through Godot's own layout pass, which then
# overwrites a size set from inside it, and a deferred handler never ran.
func _process(delta: float) -> void:
	_age += delta
	if _shot != "" and _age > SHOT_AFTER:
		get_viewport().get_texture().get_image().save_png(_shot)
		_shot = ""
		get_tree().quit()
	var win: Vector2i = get_tree().root.size
	if win != _last_window:
		_last_window = win
		_fit(win)


func _fit(win: Vector2i) -> void:
	var s: int = maxi(1, mini(win.x / BASE.x, win.y / BASE.y))
	get_tree().root.content_scale_size = win / s

