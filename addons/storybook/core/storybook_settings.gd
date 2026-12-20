extends RefCounted
## Story browser settings remembered between sessions, in user://storybook.cfg.

const DEFAULT_PATH: String = "user://storybook.cfg"
const SECTION: String = "storybook"

## Story offered as "Continue" on the home page.
var last_story: String = ""
var auto_replay: bool = true
var inspector_collapsed: bool = false
## Resolution chosen in the view bar for 2D and UI stories; zero uses each story's own.
var resolution_override: Vector2i = Vector2i.ZERO
## Pixel-perfect toggle: -1 follows the project (integer stretch or nearest filtering), 0 off, 1 on.
var pixel_perfect: int = -1
## Story titles that differ from their file names: path to title (StoryCatalog.apply_titles).
var titles: Dictionary = {}
## What the browser learned about each story once it ran: path to {type ("2D", "UI", "3D"), scenarios, presets}
## (StoryCatalog.apply_info).
var story_info: Dictionary = {}
## Story the browser opens on its next start, then forgets. The editor plugin's "Run in Storybook" sets it.
var launch_story: String = ""
## File the settings are read from and written to.
var path: String = DEFAULT_PATH


## Reads the file; missing values (or a missing file) keep their defaults.
func load_file() -> void:
	var config: ConfigFile = ConfigFile.new()
	if config.load(path) != OK:
		return
	last_story = config.get_value(SECTION, "last_story", last_story)
	auto_replay = config.get_value(SECTION, "auto_replay", auto_replay)
	inspector_collapsed = config.get_value(SECTION, "inspector_collapsed", inspector_collapsed)
	resolution_override = config.get_value(SECTION, "ui_resolution", resolution_override)
	titles = config.get_value(SECTION, "titles", titles)
	pixel_perfect = config.get_value(SECTION, "pixel_perfect", pixel_perfect)
	launch_story = config.get_value(SECTION, "launch_story", launch_story)
	story_info = config.get_value(SECTION, "story_info", story_info)


func save_file() -> Error:
	var config: ConfigFile = ConfigFile.new()
	config.set_value(SECTION, "last_story", last_story)
	config.set_value(SECTION, "auto_replay", auto_replay)
	config.set_value(SECTION, "inspector_collapsed", inspector_collapsed)
	config.set_value(SECTION, "ui_resolution", resolution_override)
	config.set_value(SECTION, "titles", titles)
	config.set_value(SECTION, "pixel_perfect", pixel_perfect)
	config.set_value(SECTION, "launch_story", launch_story)
	config.set_value(SECTION, "story_info", story_info)
	return config.save(path)
