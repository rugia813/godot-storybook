extends RefCounted
## StoryCatalog finds the example stories, grouped and sorted, without loading them.


func run(t: SceneTree) -> void:
	var entries: Array[Dictionary] = StoryCatalog.scan("res://stories")
	var paths: PackedStringArray = []
	for entry: Dictionary in entries:
		paths.append(entry["path"])
	t.check_eq(paths, PackedStringArray([
		"res://stories/gameplay/obstacle_course.story.tscn",
		"res://stories/gameplay/pixel_turret.story.tscn",
		"res://stories/interface/battery/low_charge.story.tscn",
		"res://stories/interface/battery/normal_charge.story.tscn",
		"res://stories/three_d/turntable.story.tscn",
	]), "scan order")
	t.check_eq(entries[2]["group"], "interface/battery", "nested group")
	t.check_eq(entries[2]["title"], "Low Charge", "title from file name")
	t.check_eq(StoryCatalog.scan("res://tests/fixtures").size(), 5, "fixtures scan")
