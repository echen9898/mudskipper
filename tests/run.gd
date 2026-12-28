extends SceneTree
## Runs every test_* method in tests/test_*.gd and exits 0 if all pass, else 1.
##
## Usage: godot --headless --path . -s tests/run.gd
##
## A test fails if a check() fails or if Godot logs any error while it runs,
## such as a call on null: GDScript prints those and carries on, which would
## otherwise look like a pass.


class ErrorCatcher extends Logger:
	var errors: Array[String] = []

	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, _error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		errors.append("%s (%s:%d %s)" % [rationale if rationale else code, file, line, function])


func _initialize() -> void:
	var catcher := ErrorCatcher.new()
	OS.add_logger(catcher)
	var passed := 0
	var failed := 0
	for file in DirAccess.get_files_at("res://tests"):
		if not (file.begins_with("test_") and file.ends_with(".gd")):
			continue
		var script: GDScript = load("res://tests/" + file)
		if script == null or not script.can_instantiate():
			failed += 1
			print("FAIL %s: does not load" % file)
			continue
		for method in script.get_script_method_list():
			if not method.name.begins_with("test_"):
				continue
			catcher.errors.clear()
			var case: RefCounted = script.new()
			case.call(method.name)
			var problems: Array[String] = case.failures + catcher.errors
			if problems.is_empty():
				passed += 1
				print("PASS %s %s" % [file, method.name])
			else:
				failed += 1
				print("FAIL %s %s" % [file, method.name])
				for p in problems:
					print("    " + p)
	print("%d passed, %d failed" % [passed, failed])
	quit(1 if failed else 0)
