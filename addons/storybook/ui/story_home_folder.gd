class_name StoryHomeFolder
extends VBoxContainer

signal expansion_changed(path: String, expanded: bool)

var story_count: int = 0
var _path: String

@onready var body: VBoxContainer = %Body
@onready var cards: HFlowContainer = %Cards
@onready var _toggle: Button = %Toggle
@onready var _indented: MarginContainer = %Indented


func configure(path: String, expanded: bool) -> void:
	_path = path
	_toggle.set_pressed_no_signal(expanded)
	_indented.visible = expanded


func update_heading() -> void:
	var disclosure: String = "\u25be" if _toggle.button_pressed else "\u25b8"
	_toggle.text = "%s  %s (%d)" % [disclosure, _path.get_file().capitalize(), story_count]
	_toggle.tooltip_text = _path


func _on_toggled(expanded: bool) -> void:
	_indented.visible = expanded
	update_heading()
	expansion_changed.emit(_path, expanded)
