class_name StoryGalleryCell
extends PanelContainer
## One scenario in a StoryGallery: a caption above, the content (this node's children, added in the
## scene editor) in the middle and an optional note below.

## Short title of the scenario.
@export var caption: String = "":
	set(value):
		caption = value
		_refresh()
## What the scenario shows or does, under the content. Hidden when empty.
@export_multiline var note: String = "":
	set(value):
		note = value
		_refresh()

## Stretches the content to the cell's height, for a cell that fills its parent instead of flowing in a gallery.
@export var fill_content: bool = false:
	set(value):
		fill_content = value
		_refresh()

@onready var _caption_label: Label = %Caption
@onready var _content: VBoxContainer = %Content
@onready var _note_label: Label = %Note
@onready var _column: VBoxContainer = %Column


func _ready() -> void:
	# Children added to this scene's root are the content.
	for child: Node in get_children():
		if child != _column:
			child.reparent(_content, false)
	_refresh()


func _refresh() -> void:
	if not is_node_ready():
		return
	_caption_label.text = caption
	_note_label.text = note
	_note_label.visible = not note.is_empty()
	_content.size_flags_vertical = Control.SIZE_EXPAND_FILL if fill_content else Control.SIZE_FILL
