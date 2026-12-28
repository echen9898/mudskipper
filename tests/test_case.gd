extends RefCounted
## Base for test files. Extend it by path, not class_name, so the runner works
## without the editor's class cache:  extends "res://tests/test_case.gd"

var failures: Array[String] = []


## Records a failure instead of stopping, so one run reports every problem.
func check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
