extends PanelContainer
## The bar under the stage: replay, play/pause, the timeline (dashed when the story has no duration), elapsed
## time, speed (segmented, or a dropdown in narrow windows), auto-replay and sound. It only shows state and
## reports presses; the host acts.

signal replay_pressed
signal pause_toggled(paused: bool)
signal speed_chosen(speed: float)
signal auto_replay_toggled(enabled: bool)
signal sound_toggled(enabled: bool)

const Style = preload("res://addons/storybook/ui/storybook_style.gd")
const SPEEDS: Array[float] = [0.25, 0.5, 1.0]
const SPEED_LABELS: PackedStringArray = ["¼×", "½×", "1×"]


## The progress line: elapsed over duration, or a dashed line when the story runs without one.
class Timeline extends Control:
	var elapsed: float = 0.0
	var duration: float = 0.0
	var active: bool = false

	func _init() -> void:
		custom_minimum_size = Vector2(80, 20)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_PASS

	func _draw() -> void:
		var y: float = roundf(size.y * 0.5)
		if not active or duration <= 0.0:
			var x: float = 0.0
			while x < size.x:
				draw_line(Vector2(x, y), Vector2(minf(x + 3.0, size.x), y), Style.LINE_HI, 2.0)
				x += 7.0
			return
		var progress: float = clampf(elapsed / duration, 0.0, 1.0)
		var knob: float = roundf(progress * size.x)
		draw_style_box(Style.flat(Style.CTL_HI, 2), Rect2(0, y - 2, size.x, 4))
		draw_style_box(Style.flat(Style.ACCENT, 2), Rect2(0, y - 2, knob, 4))
		draw_circle(Vector2(clampf(knob, 7.0, size.x - 7.0), y), 7.0, Color.WHITE)


var _replay_button: Button
var _pause_button: Button
var _timeline: Timeline
var _time_label: Label
var _speed_panel: PanelContainer
var _speed_buttons: Array[Button] = []
var _speed_option: OptionButton
var _auto_button: Button
var _sound_button: Button
var _shown: String = ""


func _ready() -> void:
	theme_type_variation = &"TransportPanel"
	custom_minimum_size.y = Style.TRANSPORT_HEIGHT
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 10)
	add_child(row)
	_replay_button = Style.icon_button("replay", "Replay (R)")
	_replay_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_replay_button.pressed.connect(replay_pressed.emit)
	row.add_child(_replay_button)
	Style.own(_replay_button, "ReplayButton", self)
	_pause_button = Button.new()
	_pause_button.theme_type_variation = &"PlayButton"
	_pause_button.toggle_mode = true
	_pause_button.custom_minimum_size = Vector2(36, 36)
	_pause_button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pause_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_pause_button.focus_mode = Control.FOCUS_ACCESSIBILITY
	_pause_button.toggled.connect(func(paused: bool) -> void:
		_show_pause_icon(paused)
		pause_toggled.emit(paused))
	row.add_child(_pause_button)
	Style.own(_pause_button, "PauseButton", self)
	_show_pause_icon(false)
	_timeline = Timeline.new()
	row.add_child(_timeline)
	_time_label = Style.label("", &"Mono")
	_time_label.custom_minimum_size.x = 92
	_time_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(_time_label)
	Style.own(_time_label, "ElapsedLabel", self)
	_speed_panel = PanelContainer.new()
	_speed_panel.theme_type_variation = &"SegmentPanel"
	_speed_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_speed_panel)
	var segments: HBoxContainer = HBoxContainer.new()
	segments.add_theme_constant_override(&"separation", 2)
	_speed_panel.add_child(segments)
	var group: ButtonGroup = ButtonGroup.new()
	for index: int in SPEEDS.size():
		var button: Button = Style.text_button(SPEED_LABELS[index], &"SegmentButton")
		button.toggle_mode = true
		button.button_group = group
		button.button_pressed = index == SPEEDS.size() - 1
		button.focus_mode = Control.FOCUS_ACCESSIBILITY
		button.tooltip_text = "Speed %s ([ and ] step)" % SPEED_LABELS[index]
		button.pressed.connect(speed_chosen.emit.bind(SPEEDS[index]))
		segments.add_child(button)
		_speed_buttons.append(button)
	_speed_option = OptionButton.new()
	for label: String in SPEED_LABELS:
		_speed_option.add_item(label)
	_speed_option.select(SPEEDS.size() - 1)
	_speed_option.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_speed_option.focus_mode = Control.FOCUS_ACCESSIBILITY
	_speed_option.item_selected.connect(func(item: int) -> void: speed_chosen.emit(SPEEDS[item]))
	_speed_option.visible = false
	row.add_child(_speed_option)
	_auto_button = Style.text_button("Auto", &"ChipToggle", "loop")
	_auto_button.toggle_mode = true
	_auto_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_auto_button.focus_mode = Control.FOCUS_ACCESSIBILITY
	_auto_button.tooltip_text = "Auto-replay: start over when the story reaches its duration"
	_auto_button.toggled.connect(auto_replay_toggled.emit)
	row.add_child(_auto_button)
	Style.own(_auto_button, "AutoReplayButton", self)
	_sound_button = Style.icon_button("mute", "Unmute story sound", true)
	_sound_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_sound_button.toggled.connect(sound_toggled.emit)
	row.add_child(_sound_button)
	Style.own(_sound_button, "SoundButton", self)


## Greys out the controls while nothing runs (home, loading, failed).
func set_enabled(enabled: bool) -> void:
	for button: Button in [_replay_button, _pause_button, _auto_button] + _speed_buttons:
		button.disabled = not enabled
	_speed_option.disabled = not enabled
	_timeline.active = enabled
	_timeline.modulate.a = 1.0 if enabled else 0.5
	_timeline.queue_redraw()
	if not enabled:
		clear_elapsed()


func set_paused(paused: bool) -> void:
	if _pause_button.button_pressed != paused:
		_pause_button.set_pressed_no_signal(paused)
		_show_pause_icon(paused)


func set_speed(speed: float) -> void:
	for index: int in SPEEDS.size():
		_speed_buttons[index].set_pressed_no_signal(is_equal_approx(SPEEDS[index], speed))
		if is_equal_approx(SPEEDS[index], speed):
			_speed_option.select(index)


func set_auto_replay(enabled: bool) -> void:
	_auto_button.set_pressed_no_signal(enabled)


func set_sound_enabled(enabled: bool) -> void:
	_sound_button.set_pressed_no_signal(enabled)
	_sound_button.icon = Style.icon("sound" if enabled else "mute")
	_sound_button.tooltip_text = "Mute story sound" if enabled else "Unmute story sound"
	_sound_button.accessibility_name = _sound_button.tooltip_text


## Elapsed time in tenths, with the duration when there is one; the timeline follows.
func set_elapsed(elapsed: float, duration: float) -> void:
	var tenths: float = floorf(elapsed * 10.0) / 10.0
	var text: String = "%.1f / %.1f s" % [minf(tenths, duration), duration] if duration > 0.0 else "%.1f s" % tenths
	if text == _shown:
		return
	_shown = text
	_time_label.text = text
	_timeline.elapsed = elapsed
	_timeline.duration = duration
	_timeline.queue_redraw()


func clear_elapsed() -> void:
	_shown = ""
	_time_label.text = ""
	_timeline.elapsed = 0.0
	_timeline.duration = 0.0
	_timeline.queue_redraw()


## Narrow windows: the speed buttons become a dropdown.
func set_compact(compact: bool) -> void:
	_speed_panel.visible = not compact
	_speed_option.visible = compact


func _show_pause_icon(paused: bool) -> void:
	_pause_button.icon = Style.icon("play" if paused else "pause")
	_pause_button.tooltip_text = "Play (Space)" if paused else "Pause (Space)"
	_pause_button.accessibility_name = _pause_button.tooltip_text
