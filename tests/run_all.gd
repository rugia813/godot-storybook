extends SceneTree
## Runs every test_*.gd in this folder headless and exits non-zero on any failure:
## godot --headless --path . -s res://tests/run_all.gd [-- <name filter>]
## Each test script extends RefCounted and has `func run(t) -> void` (it may await); `t` is this runner.

var _checks: int = 0
var _failures: PackedStringArray = []
var _current: String = ""


func _initialize() -> void:
	_run_all.call_deferred()


func _run_all() -> void:
	var filter: String = OS.get_cmdline_user_args()[0] if not OS.get_cmdline_user_args().is_empty() else ""
	var names: PackedStringArray = []
	for file: String in DirAccess.get_files_at("res://tests"):
		if file.begins_with("test_") and file.ends_with(".gd") and (filter.is_empty() or file.contains(filter)):
			names.append(file)
	names.sort()
	for file: String in names:
		_current = file.get_basename()
		var test: RefCounted = load("res://tests/" + file).new()
		await test.run(self)
	for failure: String in _failures:
		printerr("FAIL ", failure)
	print("%d checks, %d failed (%s)" % [_checks, _failures.size(), ", ".join(names)])
	quit(0 if _failures.is_empty() and _checks > 0 else 1)


## Records one check; `what` describes the expectation.
func check(condition: bool, what: String) -> void:
	_checks += 1
	if not condition:
		_failures.append("%s: %s" % [_current, what])


## Records an equality check, showing both values on failure.
func check_eq(actual: Variant, expected: Variant, what: String) -> void:
	check(typeof(actual) == typeof(expected) and actual == expected, "%s (got %s, expected %s)" % [what, actual, expected])


## Waits `frames` process frames.
func frames(count: int) -> void:
	for _i: int in count:
		await process_frame
