extends Node
## Joins presentation/launch.gd's background threads when the program quits
## (context section 39, B3): they are static, and Godot crashes at exit if a
## Thread is destroyed while it runs. An autoload, so on any quit (Quit
## button, window close, --shot) it leaves the tree after the scene does.

const Launch := preload("res://presentation/launch.gd")


func _exit_tree() -> void:
	Launch.join_all()
