extends Control
## The session report: a drawer over the right side of the browser. Write an issue about the story on the
## stage (and its scenario), keep the session's issues in memory, open the story an issue is about, and copy
## them all as Markdown. One report lives with the StoryHost, including while Home is open.

signal issue_count_changed(count: int)
## "Open story" on an issue card.
signal open_story_requested(path: String)
signal closed

const Style = preload("res://addons/storybook/ui/storybook_style.gd")
const DRAWER_WIDTH: float = 440.0


class Issue:
	var title: String
	var kind: String
	var path: String
	var scenario: String
	var feedback: String
	var time: String


var _issues: Array[Issue] = []
var _story_title: String = ""
var _story_kind: String = ""
var _story_path: String = ""
var _scenario: String = ""

var _drawer: PanelContainer
var _count_chip: PanelContainer
var _composer: VBoxContainer
var _story_box: PanelContainer
var _story_title_label: Label
var _story_tag: Control
var _scenario_label: Label
var _story_path_label: Label
var _feedback: TextEdit
var _add_button: Button
var _session_heading: Label
var _issue_list: VBoxContainer
var _no_issues: Label
var _copy_button: Button
var _status: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	var scrim: ColorRect = ColorRect.new()
	scrim.color = Color(0.02, 0.03, 0.05, 0.62)
	scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scrim.gui_input.connect(func(event: InputEvent) -> void:
		var click: InputEventMouseButton = event as InputEventMouseButton
		if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
			close())
	add_child(scrim)
	_drawer = PanelContainer.new()
	_drawer.theme_type_variation = &"DrawerPanel"
	_drawer.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	_drawer.offset_left = -DRAWER_WIDTH
	add_child(_drawer)
	var outer: VBoxContainer = VBoxContainer.new()
	outer.add_theme_constant_override(&"separation", 0)
	_drawer.add_child(outer)

	var header: HBoxContainer = HBoxContainer.new()
	header.add_theme_constant_override(&"separation", 12)
	header.custom_minimum_size.y = 58
	outer.add_child(_padded(header, 24, 0, 16, 0))
	header.add_child(Style.label("Session report", &"Title", 17))
	_count_chip = Style.chip("", Color("#1A1200"), Style.WARN, 11)
	header.add_child(_count_chip)
	header.add_child(Style.spacer())
	var close_button: Button = Style.icon_button("close", "Close (Esc)")
	close_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	close_button.pressed.connect(close)
	header.add_child(close_button)
	outer.add_child(HSeparator.new())

	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_child(scroll)
	var body: VBoxContainer = VBoxContainer.new()
	body.add_theme_constant_override(&"separation", 0)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(body)

	_composer = VBoxContainer.new()
	_composer.add_theme_constant_override(&"separation", 12)
	body.add_child(_padded(_composer, 24, 18, 24, 22))
	_composer.add_child(Style.heading("New issue"))
	_story_box = PanelContainer.new()
	_story_box.add_theme_stylebox_override(&"panel", Style.padded(Style.flat(Style.FIELD, 6, Style.LINE, 1), 12, 8))
	_composer.add_child(_story_box)
	var story_column: VBoxContainer = VBoxContainer.new()
	story_column.add_theme_constant_override(&"separation", 2)
	_story_box.add_child(story_column)
	var story_row: HBoxContainer = HBoxContainer.new()
	story_column.add_child(story_row)
	_story_tag = Tag.new()
	story_row.add_child(_story_tag)
	_story_title_label = Style.label("", &"Strong")
	story_row.add_child(_story_title_label)
	_scenario_label = Style.label("", &"Faint", 13)
	story_row.add_child(_scenario_label)
	_story_path_label = Style.label("", &"Mono", 11)
	_story_path_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	story_column.add_child(_story_path_label)
	_feedback = TextEdit.new()
	_feedback.custom_minimum_size.y = 120
	_feedback.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	_feedback.placeholder_text = "What's wrong, and what did you expect?"
	_feedback.text_changed.connect(func() -> void: _add_button.disabled = _feedback.text.strip_edges().is_empty())
	_feedback.gui_input.connect(_on_feedback_input)
	_composer.add_child(_feedback)
	Style.own(_feedback, "Feedback", self)
	var add_row: HBoxContainer = HBoxContainer.new()
	_composer.add_child(add_row)
	var hint: Label = Style.label("Ctrl+Enter adds the issue", &"Faint")
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_row.add_child(hint)
	_add_button = Style.text_button("Add issue", &"PrimaryButton", "plus")
	_add_button.custom_minimum_size = Vector2(112, 32)
	_add_button.disabled = true
	_add_button.pressed.connect(add_issue)
	add_row.add_child(_add_button)
	Style.own(_add_button, "AddIssue", self)
	body.add_child(HSeparator.new())

	var session: VBoxContainer = VBoxContainer.new()
	session.add_theme_constant_override(&"separation", 12)
	body.add_child(_padded(session, 24, 18, 24, 18))
	_session_heading = Style.heading("This session")
	session.add_child(_session_heading)
	_issue_list = VBoxContainer.new()
	_issue_list.add_theme_constant_override(&"separation", 12)
	session.add_child(_issue_list)
	_no_issues = Style.label("No issues yet. Write one about the story on the stage.", &"Faint")
	_no_issues.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	session.add_child(_no_issues)

	outer.add_child(HSeparator.new())
	var footer: HBoxContainer = HBoxContainer.new()
	footer.custom_minimum_size.y = 64
	outer.add_child(_padded(footer, 24, 0, 24, 0))
	_status = Style.label("Kept until you close Storybook.", &"Faint")
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(_status)
	_copy_button = Style.text_button("Copy as Markdown", &"", "copy")
	_copy_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_copy_button.custom_minimum_size.y = 32
	_copy_button.pressed.connect(copy_report)
	footer.add_child(_copy_button)
	Style.own(_copy_button, "Copy", self)
	_refresh_list()


## Opens the drawer for the story on the stage; with no story (Home) only the session's issues show.
func open_for_story(title: String, path: String, scenario: String = "", kind: String = "") -> void:
	_story_title = title
	_story_path = path
	_scenario = scenario
	_story_kind = kind
	_composer.visible = not path.is_empty()
	_story_title_label.text = title
	(_story_tag as Tag).kind = kind
	_story_tag.visible = not kind.is_empty()
	_scenario_label.text = "· " + scenario if not scenario.is_empty() else ""
	_story_path_label.text = path.trim_prefix(StoryCatalog.get_stories_root() + "/")
	_story_path_label.tooltip_text = path
	_status.text = "Kept until you close Storybook."
	visible = true
	if _composer.visible:
		_feedback.grab_focus()
	elif not _copy_button.disabled:
		_copy_button.grab_focus()


func close() -> void:
	if visible:
		visible = false
		closed.emit()


func is_open() -> bool:
	return visible


func get_issue_count() -> int:
	return _issues.size()


## Adds the written issue for the story on the stage. Returns whether one was added.
func add_issue() -> bool:
	if _story_path.is_empty() or _feedback.text.strip_edges().is_empty():
		return false
	var issue: Issue = Issue.new()
	issue.title = _story_title
	issue.kind = _story_kind
	issue.path = _story_path
	issue.scenario = _scenario
	issue.feedback = _feedback.text.strip_edges()
	issue.time = Time.get_time_string_from_system().substr(0, 5)
	_issues.push_front(issue)
	_feedback.clear()
	_add_button.disabled = true
	_status.text = "Issue added."
	_refresh_list()
	_feedback.grab_focus()
	issue_count_changed.emit(_issues.size())
	return true


## Copies the session's issues as Markdown, and returns the text.
func copy_report() -> String:
	if _issues.is_empty():
		return ""
	var text: String = format_markdown()
	DisplayServer.clipboard_set(text)
	_status.text = "Copied %d issue%s." % [_issues.size(), "" if _issues.size() == 1 else "s"]
	return text


func format_markdown() -> String:
	var sections: PackedStringArray = ["# Storybook session report (%d)" % _issues.size()]
	var number: int = 0
	for index: int in range(_issues.size() - 1, -1, -1):
		var issue: Issue = _issues[index]
		number += 1
		var lines: PackedStringArray = ["## %d. %s" % [number, issue.title], "- File: `%s`" % issue.path]
		if not issue.scenario.is_empty():
			lines.append("- Scenario: %s" % issue.scenario)
		lines.append("")
		lines.append(issue.feedback)
		sections.append("\n".join(lines))
	return "\n\n".join(sections) + "\n"


func _unhandled_key_input(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey
	if visible and key != null and key.pressed and key.keycode == KEY_ESCAPE:
		close()
		get_viewport().set_input_as_handled()


func _on_feedback_input(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey
	if key == null or not key.pressed:
		return
	if key.keycode in [KEY_ENTER, KEY_KP_ENTER] and key.is_command_or_control_pressed():
		add_issue()
		_feedback.accept_event()
	elif key.keycode == KEY_ESCAPE:
		close()
		_feedback.accept_event()


func _refresh_list() -> void:
	for child: Node in _issue_list.get_children():
		child.queue_free()
	for issue: Issue in _issues:
		_issue_list.add_child(_issue_card(issue))
	var count: int = _issues.size()
	_count_chip.visible = count > 0
	Style.set_chip(_count_chip, "%d issue%s" % [count, "" if count == 1 else "s"], Color("#1A1200"), Style.WARN)
	_session_heading.text = "THIS SESSION  %d" % count
	_no_issues.visible = count == 0
	_copy_button.disabled = count == 0


func _issue_card(issue: Issue) -> PanelContainer:
	var card: PanelContainer = PanelContainer.new()
	card.theme_type_variation = &"IssueCard"
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 6)
	card.add_child(column)
	var row: HBoxContainer = HBoxContainer.new()
	column.add_child(row)
	if not issue.kind.is_empty():
		var tag: Tag = Tag.new()
		tag.kind = issue.kind
		row.add_child(tag)
	row.add_child(Style.label(issue.title, &"Strong"))
	if not issue.scenario.is_empty():
		row.add_child(Style.label("· " + issue.scenario, &"Faint", 12))
	row.add_child(Style.spacer())
	row.add_child(Style.label(issue.time, &"Mono", 11))
	var text: Label = Style.label(issue.feedback)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(text)
	var open: Button = Style.text_button("Open story", &"TextLink")
	open.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	open.tooltip_text = issue.path
	open.pressed.connect(func() -> void:
		close()
		open_story_requested.emit(issue.path))
	column.add_child(open)
	return card


func _padded(child: Control, left: int, top: int, right: int, bottom: int) -> MarginContainer:
	var margin: MarginContainer = MarginContainer.new()
	margin.add_theme_constant_override(&"margin_left", left)
	margin.add_theme_constant_override(&"margin_top", top)
	margin.add_theme_constant_override(&"margin_right", right)
	margin.add_theme_constant_override(&"margin_bottom", bottom)
	margin.add_child(child)
	return margin


## A type tag as a control.
class Tag extends Control:
	var kind: String = "":
		set(value):
			kind = value
			queue_redraw()

	func _init() -> void:
		custom_minimum_size = Vector2(26, 15)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		Style.draw_tag(self, Vector2.ZERO, kind)
