extends Control
## The dashboard uses the same relative folder paths as the sidebar catalog.

signal story_chosen(path: String)

const StoryThumbnails = preload("res://addons/storybook/core/story_thumbnails.gd")
const StoryHomeFolder = preload("res://addons/storybook/ui/story_home_folder.gd")

const CARD_SCENE: PackedScene = preload("uid://bex8chnernbh1")
const FOLDER_SCENE: PackedScene = preload("uid://d0sb01lsm5lo8")

var _last_path: String
var _collapsed_folders: Dictionary[String, bool] = {}

@onready var _summary_label: Label = %SummaryLabel
@onready var _continue_button: Button = %ContinueButton
@onready var _sections: VBoxContainer = %Sections
@onready var _root_cards: HFlowContainer = %RootCards


func populate(entries: Array[Dictionary], last_path: String) -> void:
	for card: Node in _root_cards.get_children():
		_root_cards.remove_child(card)
		card.queue_free()
	for child: Node in _sections.get_children():
		if child != _root_cards:
			_sections.remove_child(child)
			child.queue_free()

	var folders: Dictionary[String, StoryHomeFolder] = {}
	var last_title: String = ""
	for entry: Dictionary in entries:
		var path: String = entry["path"]
		var title: String = entry["title"]
		var group: String = entry["group"]
		var flow: HFlowContainer = _root_cards
		if not group.is_empty():
			var folder_path: String = ""
			var parent: VBoxContainer = _sections
			for segment: String in group.split("/", false):
				folder_path = folder_path.path_join(segment)
				if not folders.has(folder_path):
					var folder: StoryHomeFolder = FOLDER_SCENE.instantiate() as StoryHomeFolder
					parent.add_child(folder)
					folder.configure(folder_path, not _collapsed_folders.get(folder_path, false))
					folder.expansion_changed.connect(_on_folder_expansion_changed)
					folders[folder_path] = folder
				var branch: StoryHomeFolder = folders[folder_path]
				branch.story_count += 1
				parent = branch.body
			flow = folders[folder_path].cards
		_add_card(flow, path, title)
		if path == last_path:
			last_title = title

	for folder: StoryHomeFolder in folders.values():
		folder.update_heading()
	_root_cards.visible = _root_cards.get_child_count() > 0
	_summary_label.text = "%d stories in %d folders" % [entries.size(), folders.size()]
	_last_path = last_path
	_continue_button.visible = not last_title.is_empty()
	_continue_button.text = "Continue: " + last_title


func _add_card(flow: HFlowContainer, path: String, title: String) -> void:
	var card: Button = CARD_SCENE.instantiate() as Button
	flow.add_child(card)
	flow.show()
	card.tooltip_text = "%s\n%s" % [title, path]
	var name_label: Label = card.get_node("%StoryName") as Label
	name_label.text = title
	card.pressed.connect(story_chosen.emit.bind(path))
	var thumbnail: Texture2D = StoryThumbnails.load_texture(path)
	if thumbnail != null:
		var image: TextureRect = card.get_node("%Thumbnail") as TextureRect
		var missing: Label = card.get_node("%MissingPreview") as Label
		image.texture = thumbnail
		missing.hide()


func _on_folder_expansion_changed(path: String, expanded: bool) -> void:
	_collapsed_folders[path] = not expanded


func _on_continue_pressed() -> void:
	story_chosen.emit(_last_path)
