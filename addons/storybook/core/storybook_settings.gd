extends RefCounted
## Story browser settings remembered between sessions, in user://storybook.cfg.

const DEFAULT_PATH: String = "user://storybook.cfg"
const SECTION: String = "storybook"

## Story offered as "Continue" on the home page.
var last_story: String = ""
var auto_replay: bool = true
var inspector_collapsed: bool = false
## Resolution chosen in the toolbar for 2D stories; zero uses each story's own.
var resolution_override: Vector2i = Vector2i.ZERO
## Story titles that differ from their file names: path to title (StoryCatalog.apply_titles).
var titles: Dictionary = {}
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


func save_file() -> Error:
	var config: ConfigFile = ConfigFile.new()
	config.set_value(SECTION, "last_story", last_story)
	config.set_value(SECTION, "auto_replay", auto_replay)
	config.set_value(SECTION, "inspector_collapsed", inspector_collapsed)
	config.set_value(SECTION, "ui_resolution", resolution_override)
	config.set_value(SECTION, "titles", titles)
	return config.save(path)
