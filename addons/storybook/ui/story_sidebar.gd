extends PanelContainer
## The browser's left column: Back and Home buttons, search, and the story tree grouped by folder.

signal back_pressed
signal home_pressed
## A story was picked in the tree.
signal story_selected(path: String)

const GROUP_COLOR: Color = Color(0.62, 0.68, 0.78)

var _entries: Array[Dictionary] = []
## Path of the story shown as selected; "" selects nothing.
var _current: String = ""
var _syncing: bool = false

@onready var _back_button: Button = %BackButton
@onready var _home_button: Button = %HomeButton
@onready var _search: LineEdit = %Search
@onready var _tree: Tree = %StoryTree


func _ready() -> void:
	_back_button.pressed.connect(back_pressed.emit)
	_home_button.pressed.connect(home_pressed.emit)
	_search.text_changed.connect(func(_text: String) -> void: _rebuild())
	_tree.item_selected.connect(_on_item_selected)


## Shows the catalog entries (path, title, group) from StoryCatalog.scan().
func set_entries(entries: Array[Dictionary]) -> void:
	_entries = entries
	_rebuild()


## Marks `path` as selected without emitting story_selected; "" clears the selection.
func select(path: String) -> void:
	_current = path
	_syncing = true
	var found: TreeItem = _find_item(_tree.get_root(), path)
	if found != null:
		found.select(0)
	else:
		_tree.deselect_all()
	_syncing = false


func _rebuild() -> void:
	var filter: String = _search.text.strip_edges().to_lower()
	_syncing = true
	_tree.clear()
	var root: TreeItem = _tree.create_item()
	var groups: Dictionary = {}
	for entry: Dictionary in _entries:
		if not filter.is_empty() and not (String(entry["title"]).to_lower().contains(filter) or String(entry["group"]).to_lower().contains(filter)):
			continue
		var item: TreeItem = _tree.create_item(_get_group_item(entry["group"], root, groups))
		item.set_text(0, entry["title"])
		item.set_metadata(0, entry["path"])
		item.set_tooltip_text(0, entry["path"])
		if entry["path"] == _current:
			item.select(0)
	_syncing = false


func _get_group_item(group: String, root: TreeItem, groups: Dictionary) -> TreeItem:
	if group.is_empty():
		return root
	if groups.has(group):
		return groups[group]
	var item: TreeItem = _tree.create_item(_get_group_item(group.get_base_dir(), root, groups))
	item.set_text(0, group.get_file().capitalize())
	item.set_selectable(0, false)
	item.set_custom_color(0, GROUP_COLOR)
	groups[group] = item
	return item


func _find_item(item: TreeItem, path: String) -> TreeItem:
	if item == null:
		return null
	if item.get_metadata(0) == path:
		return item
	for child: TreeItem in item.get_children():
		var found: TreeItem = _find_item(child, path)
		if found != null:
			return found
	return null


func _on_item_selected() -> void:
	if _syncing:
		return
	var selected: TreeItem = _tree.get_selected()
	if selected != null and selected.get_metadata(0) is String:
		story_selected.emit(selected.get_metadata(0))
