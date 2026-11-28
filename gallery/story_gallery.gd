class_name StoryGallery
extends Control
## A scrollable, wrapping gallery for UI stories: add StoryGalleryCells as children (in the scene
## editor) and they flow left to right, then wrap onto the next row. A StoryGalleryHeader child starts a
## new titled section. Fills its parent.

## Narrowest a cell gets, in pixels; cells with a wider content keep their own width.
@export_range(0.0, 2000.0, 1.0, "suffix:px") var min_cell_width: float = 360.0:
	set(value):
		min_cell_width = value
		_apply_layout()
## Gap between cells, in pixels.
@export_range(0, 128, 1, "suffix:px") var spacing: int = 16:
	set(value):
		spacing = value
		_apply_layout()

@onready var _column: VBoxContainer = %Column
@onready var _scroll: ScrollContainer = %Scroll
@onready var _backdrop: ColorRect = %Backdrop


func _ready() -> void:
	# Children added to this scene's root belong in the sections: cells flow, headers split.
	var flow: HFlowContainer = null
	for child: Node in get_children():
		if child == _scroll or child == _backdrop:
			continue
		if child is StoryGalleryHeader:
			child.reparent(_column, false)
			flow = null
			continue
		if flow == null:
			flow = HFlowContainer.new()
			flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_column.add_child(flow)
		child.reparent(flow, false)
	_apply_layout()


func _apply_layout() -> void:
	if not is_node_ready():
		return
	_column.add_theme_constant_override(&"separation", spacing)
	for section: Node in _column.get_children():
		var flow: HFlowContainer = section as HFlowContainer
		if flow == null:
			continue
		flow.add_theme_constant_override(&"h_separation", spacing)
		flow.add_theme_constant_override(&"v_separation", spacing)
		for cell: Node in flow.get_children():
			var control: Control = cell as Control
			if control != null:
				control.custom_minimum_size.x = maxf(control.custom_minimum_size.x, min_cell_width)
