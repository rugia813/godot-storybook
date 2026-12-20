extends PanelContainer
## The browser's toolbar and variant row: title, replay, pause, speed, auto-replay, elapsed time, preview
## scale, pixel-perfect, resolution, inspector toggle, sound, report, and the scenario and preset pickers.
## It only shows state and reports presses; the host acts.

signal replay_pressed
signal pause_toggled(paused: bool)
signal speed_chosen(speed: float)
signal auto_replay_toggled(enabled: bool)
## Item of the resolution menu: 0 is the story's own, then the view frame's presets.
signal resolution_chosen(item: int)
signal inspector_toggled(open: bool)
signal sound_toggled(enabled: bool)
signal report_pressed
signal scenario_chosen(index: int)
## Item of the preset picker: 0 is the authored values, then the definition's presets.
signal preset_chosen(item: int)
signal pixel_perfect_toggled(enabled: bool)

const SPEEDS: Array[float] = [0.25, 0.5, 1.0]
const SOUND_OFF_ICON: Texture2D = preload("res://addons/storybook/ui/sound_off.svg")
const SOUND_ON_ICON: Texture2D = preload("res://addons/storybook/ui/sound_on.svg")

var _speed_buttons: Array[Button] = []
var _shown_tenths: int = -1
var _shown_duration: float = -1.0

@onready var _title_label: Label = %TitleLabel
@onready var _replay_button: Button = %ReplayButton
@onready var _pause_button: Button = %PauseButton
@onready var _auto_replay_button: CheckButton = %AutoReplayButton
@onready var _elapsed_label: Label = %ElapsedLabel
@onready var _resolution_option: OptionButton = %ResolutionOption
@onready var _inspector_button: Button = %InspectorButton
@onready var _sound_button: Button = %SoundButton
@onready var _report_button: Button = %ReportButton
@onready var _scale_label: Label = %ScaleLabel
@onready var _pixel_button: Button = %PixelButton
@onready var _variant_row: HBoxContainer = %ScenarioRow
@onready var _scenario_label: Label = %ScenarioLabel
@onready var _scenario_option: OptionButton = %ScenarioOption
@onready var _preset_label: Label = %PresetLabel
@onready var _preset_option: OptionButton = %PresetOption


func _ready() -> void:
	_speed_buttons.assign([%Speed025, %Speed05, %Speed1])
	_replay_button.pressed.connect(replay_pressed.emit)
	_pause_button.toggled.connect(pause_toggled.emit)
	for i: int in _speed_buttons.size():
		_speed_buttons[i].pressed.connect(speed_chosen.emit.bind(SPEEDS[i]))
	_auto_replay_button.toggled.connect(auto_replay_toggled.emit)
	_resolution_option.item_selected.connect(resolution_chosen.emit)
	_inspector_button.toggled.connect(inspector_toggled.emit)
	_sound_button.toggled.connect(sound_toggled.emit)
	_report_button.pressed.connect(report_pressed.emit)
	_scenario_option.item_selected.connect(scenario_chosen.emit)
	_preset_option.item_selected.connect(preset_chosen.emit)
	_pixel_button.toggled.connect(pixel_perfect_toggled.emit)


func set_title(text: String) -> void:
	_title_label.text = text


func get_title() -> String:
	return _title_label.text


## Shows or hides the controls that only make sense while a story runs.
func set_story_controls_visible(show_controls: bool) -> void:
	_replay_button.visible = show_controls
	_pause_button.visible = show_controls
	_auto_replay_button.visible = show_controls
	_elapsed_label.visible = show_controls
	_inspector_button.visible = show_controls
	for button: Button in _speed_buttons:
		button.visible = show_controls


func set_replay_enabled(enabled: bool) -> void:
	_replay_button.disabled = not enabled


func set_paused(paused: bool) -> void:
	if _pause_button.button_pressed != paused:
		_pause_button.set_pressed_no_signal(paused)


func set_speed(speed: float) -> void:
	for i: int in _speed_buttons.size():
		_speed_buttons[i].set_pressed_no_signal(is_equal_approx(SPEEDS[i], speed))


func set_auto_replay(enabled: bool) -> void:
	_auto_replay_button.set_pressed_no_signal(enabled)


func set_inspector_open(open: bool) -> void:
	_inspector_button.set_pressed_no_signal(open)


func set_sound_enabled(enabled: bool) -> void:
	_sound_button.set_pressed_no_signal(enabled)
	_sound_button.icon = SOUND_ON_ICON if enabled else SOUND_OFF_ICON
	_sound_button.tooltip_text = "Mute story sound" if enabled else "Unmute story sound"
	_sound_button.accessibility_name = _sound_button.tooltip_text


func set_report_count(count: int) -> void:
	_report_button.text = "Report (%d)" % count


## Shows the elapsed time in tenths, with the duration when there is one.
func set_elapsed(elapsed: float, duration: float) -> void:
	var tenths: int = int(elapsed * 10.0)
	if tenths == _shown_tenths and duration == _shown_duration:
		return
	_shown_tenths = tenths
	_shown_duration = duration
	var total: String = " / %.1f s" % duration if duration > 0.0 else " s"
	_elapsed_label.text = "%.1f%s" % [tenths / 10.0, total]


func clear_elapsed() -> void:
	_shown_tenths = -1
	_shown_duration = -1.0
	_elapsed_label.text = ""


func set_resolution_items(labels: PackedStringArray, selected: int) -> void:
	_resolution_option.clear()
	for label: String in labels:
		_resolution_option.add_item(label)
	_resolution_option.select(selected)


func select_resolution(item: int) -> void:
	_resolution_option.select(item)


## Shows or hides the view controls of 2D and UI stories: scale, pixel-perfect and resolution.
func set_view_controls_visible(show_controls: bool) -> void:
	_resolution_option.visible = show_controls
	_pixel_button.visible = show_controls
	_scale_label.visible = show_controls and not _scale_label.text.is_empty()


## The pixel-perfect toggle; `fixed` when the story's definition decides it.
func set_pixel_perfect(enabled: bool, fixed: bool) -> void:
	_pixel_button.set_pressed_no_signal(enabled)
	_pixel_button.disabled = fixed
	_pixel_button.tooltip_text = "Set by this story's definition" if fixed else "Scale the preview by whole numbers only, with sharp pixels"


## Shows the preview scale; zero hides it.
func set_view_scale(view_scale: float, integer: bool) -> void:
	if view_scale <= 0.0:
		_scale_label.text = ""
	elif integer:
		_scale_label.text = "%d×" % roundi(view_scale)
	else:
		_scale_label.text = "%.2f×%s" % [view_scale, " (downscaled)" if view_scale < 1.0 else ""]
	_scale_label.visible = _resolution_option.visible and not _scale_label.text.is_empty()


func show_scenarios(names: PackedStringArray) -> void:
	_fill(_scenario_option, names)
	_scenario_label.show()
	_scenario_option.show()
	_variant_row.show()


func hide_scenarios() -> void:
	_scenario_label.hide()
	_scenario_option.hide()
	_variant_row.visible = _preset_option.visible


## Shows the preset picker with "Authored values" first; no names hides it.
func show_presets(names: PackedStringArray) -> void:
	var has_presets: bool = not names.is_empty()
	if has_presets:
		var items: PackedStringArray = ["Authored values"]
		items.append_array(names)
		_fill(_preset_option, items)
	_preset_label.visible = has_presets
	_preset_option.visible = has_presets
	_variant_row.visible = has_presets or _scenario_option.visible


func select_preset(item: int) -> void:
	_preset_option.select(item)


func _fill(option: OptionButton, names: PackedStringArray) -> void:
	option.clear()
	for item_name: String in names:
		option.add_item(item_name)
	option.select(0)
