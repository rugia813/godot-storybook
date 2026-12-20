@tool
extends ConfirmationDialog
## The editor plugin's "New Story…" dialog: title, folder and root type, with the resulting path (or what is
## wrong) shown before OK. Creates the scene with story_scaffold.gd.

## A story scene was written at `path`.
signal story_created(path: String)

const Scaffold = preload("res://addons/storybook/editor/story_scaffold.gd")

var _title_edit: LineEdit
var _folder_edit: LineEdit
var _type_option: OptionButton
var _description_edit: LineEdit
var _path_label: Label


func _init() -> void:
	title = "New Story"
	ok_button_text = "Create"
	min_size = Vector2i(520, 0)
	var grid: GridContainer = GridContainer.new()
	grid.columns = 2
	add_child(grid)
	_title_edit = _add_line(grid, "Title", "Slime patrol")
	_folder_edit = _add_line(grid, "Folder", "res://stories/enemies")
	_type_option = OptionButton.new()
	for root_type: String in Scaffold.ROOT_TYPES:
		_type_option.add_item(root_type)
	_add_row(grid, "Root type", _type_option)
	_description_edit = _add_line(grid, "Description", "What to look at, what to try")
	_path_label = Label.new()
	_path_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_path_label.custom_minimum_size = Vector2(0.0, 44.0)
	_add_row(grid, "", _path_label)
	_title_edit.text_changed.connect(_refresh.unbind(1))
	_folder_edit.text_changed.connect(_refresh.unbind(1))
	_type_option.item_selected.connect(_refresh.unbind(1))
	confirmed.connect(_create)
	# Enter in a field presses Create (ignored while it is disabled).
	register_text_enter(_title_edit)
	register_text_enter(_folder_edit)
	register_text_enter(_description_edit)


## Shows the dialog with `folder` filled in (the stories root when empty).
func open_in(folder: String) -> void:
	_folder_edit.text = (folder if not folder.is_empty() else StoryCatalog.get_stories_root()).trim_suffix("/")
	_title_edit.text = ""
	_description_edit.text = ""
	_refresh()
	popup_centered()
	_title_edit.grab_focus()


func _refresh() -> void:
	var problem: String = Scaffold.describe_problem(_folder_edit.text, _title_edit.text, _get_root_type())
	get_ok_button().disabled = not problem.is_empty()
	if not problem.is_empty():
		_path_label.text = problem
		return
	var path: String = Scaffold.story_path(_folder_edit.text, _title_edit.text)
	_path_label.text = path
	var root: String = StoryCatalog.get_stories_root().trim_suffix("/") + "/"
	if not path.begins_with(root):
		_path_label.text += "\nNot under the stories root (%s): the browser won't list it." % root


func _create() -> void:
	var path: String = Scaffold.create(_folder_edit.text, _title_edit.text, _get_root_type(), _description_edit.text)
	if not path.is_empty():
		story_created.emit(path)


func _get_root_type() -> String:
	return Scaffold.ROOT_TYPES[maxi(_type_option.selected, 0)]


func _add_line(grid: GridContainer, label: String, placeholder: String) -> LineEdit:
	var edit: LineEdit = LineEdit.new()
	edit.placeholder_text = placeholder
	_add_row(grid, label, edit)
	return edit


func _add_row(grid: GridContainer, label: String, control: Control) -> void:
	var caption: Label = Label.new()
	caption.text = label
	grid.add_child(caption)
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_child(control)
