extends RefCounted
## Integer fitting of the preview, and the resolution menu's items.

const ViewFrame = preload("res://addons/storybook/ui/story_view_frame.gd")


func run(t: SceneTree) -> void:
	var view: Dictionary = ViewFrame.fit_view(Vector2(1018, 820), Vector2i(320, 180), true)
	t.check_eq(view["scale"], 3.0, "largest whole scale that fits")
	t.check_eq(view["shrink"], 3, "container shrink matches the scale")
	t.check_eq(view["size"], Vector2(960, 540), "size is the design size times the scale")
	t.check_eq(view["position"], Vector2(29, 140), "centred on whole pixels")
	view = ViewFrame.fit_view(Vector2(300, 200), Vector2i(320, 180), true)
	t.check(not view["integer"] and view["scale"] < 1.0, "below 1× it falls back to a smooth downscale")
	t.check_eq(view["shrink"], 1, "no shrink when downscaled")
	view = ViewFrame.fit_view(Vector2(1018, 820), Vector2i(320, 180), false)
	t.check(not view["integer"] and is_equal_approx(view["scale"], 1018.0 / 320.0), "smooth fit uses the full ratio")
	t.check_eq(view["size"], Vector2(1018, 572), "smooth fit size")

	var project: Vector2i = ViewFrame.get_project_resolution()
	t.check_eq(ViewFrame.get_resolution_item(Vector2i.ZERO), 0, "story default item")
	t.check_eq(ViewFrame.get_resolution_size(1), project, "project item")
	t.check_eq(ViewFrame.get_resolution_item(project), 1, "project size maps back")
	t.check_eq(ViewFrame.get_resolution_size(2), Vector2i(1280, 720), "first preset after the fixed items")
	t.check_eq(ViewFrame.get_resolution_item(Vector2i(1920, 1080)), 3, "preset maps back")
	t.check_eq(ViewFrame.get_resolution_labels().size(), 2 + ViewFrame.RESOLUTION_PRESETS.size(), "labels")
