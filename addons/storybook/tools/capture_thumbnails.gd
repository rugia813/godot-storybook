extends SceneTree
## Refreshes cached thumbnails in bulk. Run with a graphical Godot build and isolated user data.

const HOST_SCENE: String = "uid://bkt8vxkk5mcsr"


func _initialize() -> void:
	_capture_catalog.call_deferred()


func _capture_catalog() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("Storybook thumbnails require a graphical renderer.")
		quit(1)
		return
	var open_error: Error = change_scene_to_file(HOST_SCENE)
	if open_error != OK:
		push_error("Could not open Storybook: " + error_string(open_error))
		quit(1)
		return
	await scene_changed
	var host: StoryHost = current_scene as StoryHost
	var viewport: SubViewport = host.get_node("%StoryViewport") as SubViewport
	var inspector: Button = host.get_node("%InspectorButton") as Button
	host.set_auto_replay(false)
	host.set_resolution_preset(0)
	inspector.button_pressed = false
	var selected_paths: PackedStringArray = OS.get_cmdline_user_args()
	var captured: int = 0
	var failed: int = 0
	for entry: Dictionary in StoryCatalog.scan():
		var path: String = entry["path"]
		if not selected_paths.is_empty() and not selected_paths.has(path):
			continue
		host.load_story(path)
		while host.is_loading_story():
			await process_frame
		var story: Node = host.get_story_instance()
		if story == null:
			push_error("Could not open story for thumbnail: " + path)
			failed += 1
			continue
		# Give deferred UI layout, animations and viewport textures time to settle.
		await create_timer(3.0, true, false, true).timeout
		await RenderingServer.frame_post_draw
		var image: Image = StoryThumbnails.capture(viewport)
		if image == null:
			push_error("Could not read viewport for thumbnail: " + path)
			failed += 1
			continue
		var error: Error = StoryThumbnails.save_cached(path, image)
		if error != OK:
			push_error("Could not cache thumbnail for %s: %s" % [path, error_string(error)])
			failed += 1
		else:
			captured += 1
			print("Captured ", path)
	print("Storybook thumbnails: %d captured, %d failed" % [captured, failed])
	quit(0 if failed == 0 and captured > 0 else 1)
