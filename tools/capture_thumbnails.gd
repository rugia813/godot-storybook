extends SceneTree
## Run with a graphical Godot build and isolated user data. See the Storybook README.

const HOST_SCENE: String = "uid://bkt8vxkk5mcsr"
const THUMBNAIL_WIDTH: int = 384


func _initialize() -> void:
	_capture_catalog.call_deferred()


func _capture_catalog() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("Storybook thumbnails require a graphical renderer.")
		quit(1)
		return
	change_scene_to_file(HOST_SCENE)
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
		await process_frame
		var story: Node = host.get_story_instance()
		if story == null:
			push_error("Could not open story for thumbnail: " + path)
			failed += 1
			continue
		# Give deferred UI layout, animations and viewport textures time to settle.
		await create_timer(3.0, true, false, true).timeout
		await RenderingServer.frame_post_draw
		var image: Image = viewport.get_texture().get_image()
		var output: String = StoryCatalog.thumbnail_path(path)
		if image == null or image.is_empty():
			push_error("Could not read viewport for thumbnail: " + path)
			failed += 1
			continue
		var height: int = roundi(float(image.get_height()) * THUMBNAIL_WIDTH / image.get_width())
		image.resize(THUMBNAIL_WIDTH, maxi(height, 1), Image.INTERPOLATE_LANCZOS)
		var error: Error = image.save_webp(output, true, 0.84)
		if error != OK:
			push_error("Could not save thumbnail %s (%s)" % [output, error_string(error)])
			failed += 1
		else:
			captured += 1
			print("Captured ", path)
	print("Storybook thumbnails: %d captured, %d failed" % [captured, failed])
	quit(0 if failed == 0 and captured > 0 else 1)
