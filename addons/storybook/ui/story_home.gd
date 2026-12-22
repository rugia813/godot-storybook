extends Control
## The home page: the catalog by folder as cards with thumbnails, a Continue card for the story opened last,
## search results while the story list has a query, and the steps to a first story when there are none.
## Folders use the same relative paths as the story list.

signal story_chosen(path: String)
signal refresh_pressed
signal clear_search_pressed

const Style = preload("res://addons/storybook/ui/storybook_style.gd")
const StoryThumbnails = preload("res://addons/storybook/core/story_thumbnails.gd")
const CARD_SIZE: Vector2 = Vector2(304, 218)
const THUMB_HEIGHT: float = 164.0


## One story card: thumbnail (or "No preview yet"), type tag, title with the search match, meta.
class StoryCard extends Button:
	var path: String = ""
	var title: String = ""
	var kind: String = ""
	var meta: String = ""
	var query: String = ""
	var thumbnail: Texture2D
	var marked: bool = false

	func _init() -> void:
		custom_minimum_size = CARD_SIZE
		focus_mode = Control.FOCUS_ALL
		for state: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed", &"focus", &"disabled"]:
			add_theme_stylebox_override(state, StyleBoxEmpty.new())
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)
		focus_entered.connect(queue_redraw)
		focus_exited.connect(queue_redraw)

	func _draw() -> void:
		var whole: Rect2 = Rect2(Vector2.ZERO, size)
		var hovered: bool = is_hovered()
		draw_style_box(Style.flat(Style.BAR.lightened(0.03) if hovered else Style.BAR, 8,
				Style.LINE_HI if hovered else Style.LINE, 1), whole)
		if marked or has_focus():
			draw_style_box(Style.flat(Color.TRANSPARENT, 10, Style.ACCENT, 2), whole.grow(3))
		var thumb_rect: Rect2 = Rect2(6, 6, size.x - 12, THUMB_HEIGHT)
		draw_style_box(Style.flat(Style.FIELD, 6), thumb_rect)
		if thumbnail != null:
			var fitted: Vector2 = thumbnail.get_size() * minf(thumb_rect.size.x / thumbnail.get_width(),
					thumb_rect.size.y / thumbnail.get_height())
			draw_texture_rect(thumbnail, Rect2(thumb_rect.get_center() - fitted * 0.5, fitted).intersection(thumb_rect), false)
		else:
			var center: Vector2 = thumb_rect.get_center()
			draw_texture_rect(Style.icon("camera"), Rect2(center + Vector2(-8, -20), Vector2(16, 16)), false, Style.TEXT3)
			var regular: Font = Style.font(400)
			var note: String = "No preview yet"
			var width: float = regular.get_string_size(note, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
			draw_string(regular, Vector2(center.x - width * 0.5, center.y + 12), note, HORIZONTAL_ALIGNMENT_LEFT, -1, 12,
					Style.TEXT3)
		var baseline: float = THUMB_HEIGHT + 6 + 30
		var x: float = 12.0
		if not kind.is_empty():
			Style.draw_tag(self, Vector2(x, baseline - 11), kind)
			x += 30.0
		var right: float = size.x - 12.0
		if not meta.is_empty():
			var small: Font = Style.font(400)
			var meta_width: float = small.get_string_size(meta, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
			draw_string(small, Vector2(right - meta_width, baseline), meta, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Style.TEXT3)
			right -= meta_width + 10.0
		var bold: Font = Style.font(600)
		var at: int = title.to_lower().find(query.to_lower()) if not query.is_empty() else -1
		if at < 0:
			draw_string(bold, Vector2(x, baseline), title, HORIZONTAL_ALIGNMENT_LEFT, right - x, 14, Style.TEXT)
			return
		for part: Array in [[title.substr(0, at), false], [title.substr(at, query.length()), true],
				[title.substr(at + query.length()), false]]:
			var width: float = bold.get_string_size(part[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
			draw_string(bold, Vector2(x, baseline), part[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 14,
					Style.WARN if part[1] else Style.TEXT)
			if part[1]:
				draw_line(Vector2(x, baseline + 3), Vector2(x + width, baseline + 3), Style.WARN, 1.0)
			x += width


var _entries: Array[Dictionary] = []
var _last_path: String = ""
var _query: String = ""
var _collapsed: Dictionary = {}
var _content: VBoxContainer
var _scroll: ScrollContainer


func _ready() -> void:
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_scroll)
	var margin: MarginContainer = MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for side: String in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 40)
	margin.add_theme_constant_override(&"margin_top", 28)
	margin.add_theme_constant_override(&"margin_bottom", 40)
	_scroll.add_child(margin)
	_content = VBoxContainer.new()
	_content.add_theme_constant_override(&"separation", 16)
	margin.add_child(_content)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Style.BG)


## Rebuilds the page from the catalog entries and the story opened last.
func populate(entries: Array[Dictionary], last_path: String) -> void:
	_entries = entries
	_last_path = last_path
	_rebuild()


## The story list's search; the page shows matches while it is not empty.
func set_query(query: String) -> void:
	_query = query
	if is_node_ready():
		_rebuild()


## The page's title for the top bar.
func get_heading() -> String:
	return "Home" if _query.is_empty() else "Search"


## The story Continue opens, or "" when there is none.
func get_continue_path() -> String:
	if _query.is_empty():
		for entry: Dictionary in _entries:
			if entry["path"] == _last_path:
				return _last_path
	return ""


func _rebuild() -> void:
	for child: Node in _content.get_children():
		_content.remove_child(child)
		child.queue_free()
	if _entries.is_empty():
		_build_empty_catalog()
	elif not _query.is_empty():
		_build_search()
	else:
		_build_catalog()
	_scroll.scroll_vertical = 0


func _build_catalog() -> void:
	var groups: PackedStringArray = []
	for entry: Dictionary in _entries:
		if not groups.has(entry["group"]):
			groups.append(entry["group"])
	var folders: int = groups.size() - (1 if groups.has("") else 0)
	_add_title("Stories", "%d stor%s in %d folder%s · %s" % [_entries.size(), "y" if _entries.size() == 1 else "ies",
			folders, "" if folders == 1 else "s", StoryCatalog.get_stories_root()])
	var last: Dictionary = {}
	for entry: Dictionary in _entries:
		if entry["path"] == _last_path:
			last = entry
	if not last.is_empty():
		_content.add_child(_continue_card(last))
	for group: String in groups:
		var cards: HFlowContainer = _flow()
		for entry: Dictionary in _entries:
			if entry["group"] == group:
				cards.add_child(_card(entry))
		if group.is_empty():
			_content.add_child(cards)
			continue
		var header: HBoxContainer = HBoxContainer.new()
		header.add_theme_constant_override(&"separation", 8)
		var expanded: bool = not _collapsed.get(group, false)
		var toggle: Button = Style.text_button(_folder_title(group), &"NavButton", "chev_d" if expanded else "chev_r")
		toggle.add_theme_font_override(&"font", Style.font(700))
		toggle.add_theme_font_size_override(&"font_size", 15)
		toggle.add_theme_color_override(&"font_color", Style.TEXT)
		toggle.add_theme_constant_override(&"h_separation", 8)
		toggle.add_theme_stylebox_override(&"normal", Style.empty_box(4, 4))
		toggle.tooltip_text = group
		toggle.pressed.connect(func() -> void:
			_collapsed[group] = expanded
			_rebuild())
		header.add_child(toggle)
		var count: Label = Style.label(str(cards.get_child_count()), &"Faint")
		header.add_child(count)
		var line: HSeparator = HSeparator.new()
		line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		header.add_child(line)
		_content.add_child(header)
		cards.visible = expanded
		_content.add_child(cards)


func _build_search() -> void:
	var lowered: String = _query.to_lower()
	var matches: Array[Dictionary] = _entries.filter(func(entry: Dictionary) -> bool:
		return String(entry["title"]).to_lower().contains(lowered) or String(entry["group"]).to_lower().contains(lowered))
	if matches.is_empty():
		_add_title("No story matches “%s”" % _query, "Search looks at story titles and folder names.")
		var clear: Button = Style.text_button("Clear search", &"OutlineButton", "close")
		clear.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		clear.tooltip_text = "Esc in the search field"
		clear.pressed.connect(clear_search_pressed.emit)
		_content.add_child(clear)
		return
	_add_title("%d stor%s match “%s”" % [matches.size(), "y" if matches.size() == 1 else "ies", _query],
			"Enter opens the first match. Esc clears the search.")
	var cards: HFlowContainer = _flow()
	for index: int in matches.size():
		var column: VBoxContainer = VBoxContainer.new()
		column.add_theme_constant_override(&"separation", 8)
		var card: StoryCard = _card(matches[index])
		card.marked = index == 0
		column.add_child(card)
		var folder: String = _folder_title(matches[index]["group"])
		column.add_child(Style.label(folder if not folder.is_empty() else "(top level)", &"Faint"))
		cards.add_child(column)
	_content.add_child(cards)


func _build_empty_catalog() -> void:
	var center: VBoxContainer = VBoxContainer.new()
	center.add_theme_constant_override(&"separation", 14)
	center.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	center.custom_minimum_size.x = 640
	var top_gap: Control = Control.new()
	top_gap.custom_minimum_size.y = 110
	center.add_child(top_gap)
	var badge: PanelContainer = PanelContainer.new()
	badge.add_theme_stylebox_override(&"panel", Style.padded(Style.flat(Style.ACCENT_BG, 14), 20, 20))
	badge.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	badge.add_child(Style.icon_rect("folder", Style.ACCENT_TEXT, 32))
	center.add_child(badge)
	var title: Label = Style.label("No stories yet", &"Title", 24)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center.add_child(title)
	var root: String = StoryCatalog.get_stories_root()
	var subtitle: Label = Style.label("Storybook looks for *%s files under %s." % [StoryCatalog.STORY_SUFFIX, root], &"Muted")
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center.add_child(subtitle)
	var steps_panel: PanelContainer = PanelContainer.new()
	steps_panel.add_theme_stylebox_override(&"panel", Style.padded(Style.flat(Color("#171A20"), 10, Style.LINE, 1), 22, 18))
	center.add_child(steps_panel)
	var steps: VBoxContainer = VBoxContainer.new()
	steps.add_theme_constant_override(&"separation", 14)
	steps_panel.add_child(steps)
	var texts: PackedStringArray = [
		"Save a scene as %s/<folder>/<name>%s." % [root, StoryCatalog.STORY_SUFFIX],
		"Add a StoryDefinition node directly under its root.",
		"Press Refresh, or reopen Storybook.",
	]
	for index: int in texts.size():
		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override(&"separation", 12)
		var number: Label = Style.label(str(index + 1), &"Strong", 12)
		number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		number.custom_minimum_size = Vector2(24, 24)
		number.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		number.add_theme_stylebox_override(&"normal", Style.flat(Style.CTL_HI, 12))
		row.add_child(number)
		row.add_child(Style.label(texts[index]))
		steps.add_child(row)
	steps.add_child(HSeparator.new())
	var plugin_row: HBoxContainer = HBoxContainer.new()
	plugin_row.add_child(Style.icon_rect("info", Style.TEXT3))
	plugin_row.add_child(Style.label("With the editor plugin on: Project > Tools > Storybook: New Story…", &"Faint", 13))
	steps.add_child(plugin_row)
	var refresh: Button = Style.text_button("Refresh", &"PrimaryButton", "replay")
	refresh.custom_minimum_size = Vector2(120, 36)
	refresh.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	refresh.pressed.connect(refresh_pressed.emit)
	center.add_child(refresh)
	var setting: Label = Style.label("%s in Project Settings" % StoryCatalog.SETTING_STORIES_ROOT, &"Mono", 11)
	setting.add_theme_color_override(&"font_color", Style.TEXT3)
	setting.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center.add_child(setting)
	_content.add_child(center)


func _add_title(text: String, subline: String) -> void:
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 4)
	var title: Label = Style.label(text, &"Title", 26)
	title.add_theme_font_override(&"font", Style.font(700))
	column.add_child(title)
	column.add_child(Style.label(subline, &"Muted"))
	_content.add_child(column)
	var gap: Control = Control.new()
	gap.custom_minimum_size.y = 4
	_content.add_child(gap)


func _continue_card(entry: Dictionary) -> PanelContainer:
	var panel: PanelContainer = PanelContainer.new()
	panel.theme_type_variation = &"CardPanel"
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 22)
	panel.add_child(row)
	var thumb: TextureRect = TextureRect.new()
	thumb.custom_minimum_size = Vector2(240, 135)
	thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	thumb.texture = StoryThumbnails.load_texture(entry["path"])
	var thumb_back: PanelContainer = PanelContainer.new()
	thumb_back.add_theme_stylebox_override(&"panel", Style.flat(Style.FIELD, 6))
	thumb_back.add_child(thumb)
	row.add_child(thumb_back)
	var text: VBoxContainer = VBoxContainer.new()
	text.alignment = BoxContainer.ALIGNMENT_CENTER
	text.add_theme_constant_override(&"separation", 6)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(text)
	text.add_child(Style.heading("Continue"))
	text.add_child(Style.label(entry["title"], &"Title", 19))
	var meta: PackedStringArray = []
	if not String(entry["group"]).is_empty():
		meta.append(_folder_title(entry["group"]))
	meta.append("opened last")
	text.add_child(Style.label(" · ".join(meta), &"Muted"))
	var open_column: VBoxContainer = VBoxContainer.new()
	open_column.alignment = BoxContainer.ALIGNMENT_CENTER
	open_column.add_theme_constant_override(&"separation", 8)
	row.add_child(open_column)
	var open: Button = Style.text_button("Open", &"PrimaryButton", "play")
	open.custom_minimum_size = Vector2(136, 36)
	open.alignment = HORIZONTAL_ALIGNMENT_LEFT
	open.pressed.connect(story_chosen.emit.bind(entry["path"]))
	open_column.add_child(open)
	Style.own(open, "ContinueButton", self)
	var hint: Label = Style.label("or press Enter", &"Faint")
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	open_column.add_child(hint)
	var end_gap: Control = Control.new()
	end_gap.custom_minimum_size.x = 2
	row.add_child(end_gap)
	return panel


func _card(entry: Dictionary) -> StoryCard:
	var card: StoryCard = StoryCard.new()
	card.path = entry["path"]
	card.title = entry["title"]
	card.kind = entry.get("type", "")
	card.query = _query
	var scenarios: int = entry.get("scenarios", 0)
	var presets: int = entry.get("presets", 0)
	if scenarios > 1:
		card.meta = "%d scenarios" % scenarios
	elif presets > 0:
		card.meta = "%d preset%s" % [presets, "" if presets == 1 else "s"]
	card.thumbnail = StoryThumbnails.load_texture(entry["path"])
	card.tooltip_text = "%s\n%s" % [entry["title"], entry["path"]]
	card.pressed.connect(story_chosen.emit.bind(entry["path"]))
	return card


static func _folder_title(group: String) -> String:
	var parts: PackedStringArray = []
	for segment: String in group.split("/", false):
		parts.append(segment.capitalize())
	return " › ".join(parts)


func _flow() -> HFlowContainer:
	var flow: HFlowContainer = HFlowContainer.new()
	flow.add_theme_constant_override(&"h_separation", 20)
	flow.add_theme_constant_override(&"v_separation", 20)
	return flow
