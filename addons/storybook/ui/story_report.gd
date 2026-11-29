class_name StoryReport
extends PopupPanel
## One report lives with the StoryHost, including while the dashboard is open.

signal issue_count_changed(count: int)

class Issue:
	var title: String
	var path: String
	var scenario_path: String
	var feedback: String

var _issues: Array[Issue] = []
var _story_title: String
var _story_path: String
var _scenario_path: String

@onready var _story_name: Label = %StoryName
@onready var _story_file: RichTextLabel = %StoryFile
@onready var _composer: VBoxContainer = %Composer
@onready var _feedback: TextEdit = %Feedback
@onready var _add_button: Button = %AddIssue
@onready var _history: RichTextLabel = %History
@onready var _count: Label = %IssueCount
@onready var _copy_button: Button = %Copy
@onready var _status: Label = %Status


func open_for_story(title: String, path: String, scenario_path: String) -> void:
	_story_title = title
	_story_path = path
	_scenario_path = scenario_path
	_story_name.text = title
	_story_name.tooltip_text = title
	_story_file.text = path if scenario_path.is_empty() else "%s\nScenario: %s" % [path, scenario_path]
	_composer.visible = not path.is_empty()
	_feedback.clear()
	_add_button.disabled = true
	_status.text = ""
	popup_centered_clamped(Vector2i(904, 828) if _composer.visible else Vector2i(904, 540))
	if _composer.visible:
		_feedback.grab_focus()
	elif not _copy_button.disabled:
		_copy_button.grab_focus()


func _on_feedback_changed() -> void:
	_add_button.disabled = _feedback.text.strip_edges().is_empty()


func _on_add_issue() -> void:
	if _story_path.is_empty() or _feedback.text.strip_edges().is_empty():
		return
	var issue: Issue = Issue.new()
	issue.title = _story_title
	issue.path = _story_path
	issue.scenario_path = _scenario_path
	issue.feedback = _feedback.text
	_issues.append(issue)
	var count: int = _issues.size()
	_history.text = _format_issues()
	_count.text = "%d issue%s" % [count, "" if count == 1 else "s"]
	_copy_button.disabled = false
	_feedback.clear()
	_add_button.disabled = true
	_status.text = "Issue added"
	_feedback.grab_focus()
	issue_count_changed.emit(count)


func _on_copy() -> void:
	if _issues.is_empty():
		return
	DisplayServer.clipboard_set("Storybook session report (%d)\n\n%s" % [_issues.size(), _format_issues()])
	_status.text = "Session report copied"


func _format_issues() -> String:
	var sections: PackedStringArray = []
	for index: int in _issues.size():
		var issue: Issue = _issues[index]
		var heading: String = "%d. %s\nFile: %s" % [index + 1, issue.title, issue.path]
		if not issue.scenario_path.is_empty():
			heading += "\nScenario: " + issue.scenario_path
		sections.append("%s\n%s" % [heading, issue.feedback])
	return "\n\n".join(sections)
