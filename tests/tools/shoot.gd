extends SceneTree
## Opens the story browser on one story and saves a screenshot of the whole window. Needs a graphical
## renderer. Usage: godot --path . -s res://tests/tools/shoot.gd -- --story <res path> --shot <absolute png path>
## [--wait <seconds>] [--size <width>x<height>]. Only uses StoryHost's public API, so it works across the redesign.

const HOST_SCENE: String = "res://addons/storybook/ui/story_host.tscn"


func _initialize() -> void:
	_shoot.call_deferred()


func _shoot() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var story: String = _arg(args, "--story")
	var shot: String = _arg(args, "--shot")
	var wait: float = float(_arg(args, "--wait", "1.0"))
	var window: PackedStringArray = _arg(args, "--size", "1600x900").split("x")
	root.size = Vector2i(int(window[0]), int(window[1]))
	DisplayServer.window_set_size(root.size)
	change_scene_to_file(HOST_SCENE)
	await scene_changed
	var host: StoryHost = current_scene as StoryHost
	host.set_auto_replay(false)
	(host.get_node("%InspectorButton") as Button).button_pressed = true
	if not story.is_empty():
		host.load_story(story)
		while host.is_loading_story():
			await process_frame
	await create_timer(wait, true, false, true).timeout
	await RenderingServer.frame_post_draw
	var error: Error = root.get_texture().get_image().save_png(shot)
	print("shot %s -> %s (%s)" % [story, shot, error_string(error)])
	quit(0 if error == OK else 1)


func _arg(args: PackedStringArray, name: String, fallback: String = "") -> String:
	var at: int = args.find(name)
	return args[at + 1] if at >= 0 and at + 1 < args.size() else fallback
