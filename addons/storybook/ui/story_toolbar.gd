extends PanelContainer
## The browser's toolbar and scenario row: title, replay, pause, speed, auto-replay, elapsed time,
## resolution, inspector toggle, sound and report. It only shows state and reports presses; the host acts.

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
@onready var _scenario_row: HBoxContainer = %ScenarioRow
@onready var _scenario_option: OptionButton = %ScenarioOption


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


func set_resolution_visible(show_menu: bool) -> void:
	_resolution_option.visible = show_menu


func show_scenarios(names: PackedStringArray) -> void:
	_scenario_option.clear()
	for scenario_name: String in names:
		_scenario_option.add_item(scenario_name)
	_scenario_option.select(0)
	_scenario_row.show()


func hide_scenarios() -> void:
	_scenario_row.hide()
