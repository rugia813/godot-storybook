extends PanelContainer
## The browser's left column: app name and Exit, search, Home, the story list grouped by folder (type tags,
## scenario counts, a dot for unsaved edits, search matches highlighted), and the session report entry. In a
## narrow window it becomes an icon rail.

signal back_pressed
signal home_pressed
## A story was picked in the list.
signal story_selected(path: String)
signal report_pressed
## The search text changed; empty when cleared.
signal search_changed(query: String)
## A rail button asked for the full list (narrow windows); `search` when it was the search button.
signal expand_requested(search: bool)

const Style = preload("res://addons/storybook/ui/storybook_style.gd")
const ROW_HEIGHT: float = 30.0


## One row of the list: a folder (toggles) or a story (opens). Drawn by hand to match the design.
class Row extends Button:
	var path: String = ""
	var group: String = ""
	var title: String = ""
	var kind: String = ""
	var meta: String = ""
	var count: int = 0
	var depth: int = 0
	var is_folder: bool = false
	var expanded: bool = true
	var selected: bool = false
	var unsaved: bool = false
	var query: String = ""

	func _init() -> void:
		custom_minimum_size = Vector2(0, ROW_HEIGHT)
		focus_mode = Control.FOCUS_ALL
		for state: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed", &"focus", &"disabled"]:
			add_theme_stylebox_override(state, StyleBoxEmpty.new())
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)
		focus_entered.connect(queue_redraw)
		focus_exited.connect(queue_redraw)

	func _draw() -> void:
		var area: Rect2 = Rect2(Vector2(8, 0), Vector2(size.x - 16, size.y))
		if selected:
			draw_style_box(Style.flat(Style.ACCENT_BG, 6), area)
			draw_rect(Rect2(Vector2(8, 7), Vector2(3, size.y - 14)), Style.ACCENT)
		elif is_hovered():
			draw_style_box(Style.flat(Style.CTL, 6), area)
		if has_focus():
			draw_style_box(Style.flat(Color.TRANSPARENT, 6, Style.ACCENT, 1), area)
		var x: float = 14.0 + depth * 14.0
		var baseline: float = floorf(size.y * 0.5 + 4.5)
		var regular: Font = Style.font(400)
		if is_folder:
			draw_texture_rect(Style.icon("chev_d" if expanded else "chev_r"), Rect2(x, size.y * 0.5 - 7, 14, 14), false,
					Style.TEXT3)
			draw_string(Style.font(600), Vector2(x + 20, baseline), title, HORIZONTAL_ALIGNMENT_LEFT,
					size.x - x - 64, 13, Style.TEXT2)
			var number: String = str(count)
			var width: float = regular.get_string_size(number, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
			draw_string(regular, Vector2(size.x - 20 - width, baseline), number, HORIZONTAL_ALIGNMENT_LEFT, -1, 12,
					Style.TEXT3)
			return
		# The tag column stays when the type is not known yet, so titles line up.
		var text_x: float = x + 50
		if not kind.is_empty():
			Style.draw_tag(self, Vector2(x + 20, floorf(size.y * 0.5 - 7.5)), kind)
		var color: Color = Style.TEXT if selected else Style.TEXT2
		var font: Font = Style.font(600) if selected else regular
		var right: float = size.x - 20.0
		if unsaved:
			draw_circle(Vector2(right - 3, size.y * 0.5), 3.5, Style.WARN)
			right -= 14.0
		if not meta.is_empty():
			var meta_width: float = regular.get_string_size(meta, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
			draw_string(regular, Vector2(right - meta_width, baseline), meta, HORIZONTAL_ALIGNMENT_LEFT, -1, 11,
					Style.TEXT3)
			right -= meta_width + 8.0
		var room: float = right - text_x
		var at: int = title.to_lower().find(query.to_lower()) if not query.is_empty() else -1
		if at < 0:
			draw_string(font, Vector2(text_x, baseline), title, HORIZONTAL_ALIGNMENT_LEFT, room, 13, color)
			return
		# Search match: the matching part in amber, underlined.
		var bold: Font = Style.font(700)
		var parts: Array = [[title.substr(0, at), false], [title.substr(at, query.length()), true],
				[title.substr(at + query.length()), false]]
		for part: Array in parts:
			var part_font: Font = bold if part[1] else font
			var width: float = part_font.get_string_size(part[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
			draw_string(part_font, Vector2(text_x, baseline), part[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 13,
					Style.WARN if part[1] else color)
			if part[1]:
				draw_line(Vector2(text_x, baseline + 3), Vector2(text_x + width, baseline + 3), Style.WARN, 1.0)
			text_x += width


var _entries: Array[Dictionary] = []
## Path of the story shown as selected; "" selects nothing, "home" the Home row.
var _current: String = ""
var _unsaved: PackedStringArray = []
var _collapsed: Dictionary = {}
var _rows: Array[Row] = []
var _compact: bool = false

var _column: VBoxContainer
var _rail: VBoxContainer
var _search: LineEdit
var _search_hint: Label
var _home_button: Button
var _heading: Label
var _list: VBoxContainer
var _empty_label: Label
var _report_count: PanelContainer
var _rail_home: Button
var _rail_report: Button


func _ready() -> void:
	theme_type_variation = &"SidebarPanel"
	custom_minimum_size.x = Style.SIDEBAR_WIDTH
	_build_column()
	_build_rail()
	set_issue_count(0)
	set_compact(false)


## The catalog entries (path, title, group, and optional type, scenarios, presets) from StoryCatalog.
func set_entries(entries: Array[Dictionary]) -> void:
	_entries = entries
	_rebuild()


## Marks `path` as selected without emitting story_selected; "" selects nothing, "home" the Home row.
func select(path: String) -> void:
	_current = path
	_home_button.set_pressed_no_signal(path == "home")
	_rail_home.set_pressed_no_signal(path == "home")
	for row: Row in _rows:
		row.selected = not row.is_folder and row.path == path
		row.queue_redraw()


## Stories with unsaved .tres edits get a dot.
func set_unsaved(paths: PackedStringArray) -> void:
	_unsaved = paths
	for row: Row in _rows:
		row.unsaved = _unsaved.has(row.path)
		row.queue_redraw()


func set_issue_count(count: int) -> void:
	Style.set_chip(_report_count, str(count), Color("#1A1200") if count > 0 else Style.TEXT3,
			Style.WARN if count > 0 else Color.TRANSPARENT)
	_rail_report.tooltip_text = "Session report (%d)" % count


func get_query() -> String:
	return _search.text.strip_edges()


func focus_search() -> void:
	_search.grab_focus()
	_search.select_all()


func clear_search() -> void:
	if not _search.text.is_empty():
		_search.text = ""
		_on_search_changed("")


## The path of the first story the search shows, or "".
func get_first_match() -> String:
	for entry: Dictionary in _filtered():
		return entry["path"]
	return ""


## The row of `path`, for focus and tests; null when the list doesn't show it.
func get_row(path: String) -> Button:
	for row: Row in _rows:
		if not row.is_folder and row.path == path:
			return row
	return null


## The title the list shows for `path`, or "".
func get_row_title(path: String) -> String:
	var row: Row = get_row(path) as Row
	return row.title if row != null else ""


## Narrow windows: the list becomes a rail of icon buttons.
func set_compact(compact: bool) -> void:
	_compact = compact
	_column.visible = not compact
	_rail.visible = compact
	custom_minimum_size.x = Style.RAIL_WIDTH if compact else Style.SIDEBAR_WIDTH


func is_compact() -> bool:
	return _compact


func _build_column() -> void:
	_column = VBoxContainer.new()
	_column.add_theme_constant_override(&"separation", 0)
	add_child(_column)
	var brand: HBoxContainer = HBoxContainer.new()
	brand.custom_minimum_size.y = Style.TOP_BAR_HEIGHT
	brand.add_theme_constant_override(&"separation", 8)
	_column.add_child(_margin(brand, 14, 0, 10, 0))
	var logo: TextureRect = Style.icon_rect("logo", Color.WHITE, 20)
	brand.add_child(logo)
	brand.add_child(Style.label("Storybook", &"Title"))
	brand.add_child(Style.spacer())
	var back: Button = Style.icon_button("exit", "Exit Storybook")
	back.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	back.pressed.connect(back_pressed.emit)
	brand.add_child(back)
	Style.own(back, "BackButton", self)

	_search = LineEdit.new()
	_search.placeholder_text = "Search stories"
	_search.clear_button_enabled = true
	_search.custom_minimum_size.y = 32
	_search.add_theme_stylebox_override(&"normal", _search_box(Style.LINE_HI))
	_search.add_theme_stylebox_override(&"focus", _search_box(Style.ACCENT))
	_column.add_child(_margin(_search, 12, 4, 12, 8))
	var glass: TextureRect = Style.icon_rect("search", Style.TEXT3)
	glass.position = Vector2(10, 8)
	glass.size = Vector2(16, 16)
	_search.add_child(glass)
	_search_hint = Style.label("/", &"Faint", 11)
	_search_hint.add_theme_stylebox_override(&"normal", Style.flat(Color.TRANSPARENT, 4, Style.LINE_HI, 1))
	_search_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_search_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_search_hint.anchor_left = 1.0
	_search_hint.anchor_right = 1.0
	_search_hint.anchor_top = 0.5
	_search_hint.anchor_bottom = 0.5
	_search_hint.offset_left = -28
	_search_hint.offset_right = -10
	_search_hint.offset_top = -9
	_search_hint.offset_bottom = 9
	_search_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_search.add_child(_search_hint)
	_search.text_changed.connect(_on_search_changed)
	_search.text_submitted.connect(func(_text: String) -> void:
		var first: String = get_first_match()
		if not first.is_empty():
			story_selected.emit(first))
	_search.gui_input.connect(_on_search_input)
	Style.own(_search, "Search", self)

	_home_button = Style.text_button("Home", &"NavButton", "home")
	_home_button.toggle_mode = true
	_home_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_home_button.pressed.connect(func() -> void:
		_home_button.set_pressed_no_signal(true)
		home_pressed.emit())
	_column.add_child(_margin(_home_button, 8, 4, 8, 4))
	Style.own(_home_button, "HomeButton", self)

	_heading = Style.heading("Stories")
	_column.add_child(_margin(_heading, 16, 6, 16, 6))
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_column.add_child(scroll)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override(&"separation", 0)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)
	_empty_label = Style.label("", &"Faint")
	_empty_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_empty_label.visible = false
	_column.add_child(_margin(_empty_label, 16, 0, 16, 8))
	_column.move_child(_empty_label.get_parent(), scroll.get_index())

	_column.add_child(HSeparator.new())
	var report: Button = Style.text_button("Session report", &"NavButton", "flag")
	report.alignment = HORIZONTAL_ALIGNMENT_LEFT
	report.custom_minimum_size.y = 36
	report.pressed.connect(report_pressed.emit)
	var overlay: HBoxContainer = HBoxContainer.new()
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.offset_right = -8
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(Style.spacer())
	_report_count = Style.chip("0", Style.TEXT3, Color.TRANSPARENT, 11)
	_report_count.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(_report_count)
	report.add_child(overlay)
	_column.add_child(_margin(report, 8, 8, 8, 8))
	Style.own(report, "ReportButton", self)


func _build_rail() -> void:
	_rail = VBoxContainer.new()
	_rail.add_theme_constant_override(&"separation", 10)
	add_child(_rail)
	_rail.add_child(_margin(Style.icon_rect("logo", Color.WHITE, 20), 0, 14, 0, 8))
	var search: Button = Style.icon_button("search", "Search stories (/)")
	search.pressed.connect(expand_requested.emit.bind(true))
	_rail_home = Style.icon_button("home", "Home", true)
	_rail_home.pressed.connect(func() -> void:
		_rail_home.set_pressed_no_signal(true)
		home_pressed.emit())
	var stories: Button = Style.icon_button("grid", "Stories (S)")
	stories.pressed.connect(expand_requested.emit.bind(false))
	_rail_report = Style.icon_button("flag", "Session report")
	_rail_report.pressed.connect(report_pressed.emit)
	for button: Button in [search, _rail_home, stories]:
		button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		_rail.add_child(button)
	var space: Control = Control.new()
	space.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_rail.add_child(space)
	_rail_report.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_rail.add_child(_margin(_rail_report, 0, 0, 0, 10))


func _filtered() -> Array[Dictionary]:
	var lowered: String = get_query().to_lower()
	if lowered.is_empty():
		return _entries
	return _entries.filter(func(entry: Dictionary) -> bool:
		return String(entry["title"]).to_lower().contains(lowered) or String(entry["group"]).to_lower().contains(lowered))


func _rebuild() -> void:
	var had_focus: String = ""
	for row: Row in _rows:
		if row.has_focus():
			had_focus = row.group if row.is_folder else row.path
		row.queue_free()
	_rows.clear()
	var query: String = get_query()
	var shown: Array[Dictionary] = _filtered()
	if query.is_empty():
		_heading.text = "STORIES  %d" % _entries.size()
	else:
		_heading.text = "%d OF %d MATCH" % [shown.size(), _entries.size()]
	_empty_label.visible = shown.is_empty()
	if _entries.is_empty():
		_empty_label.text = "No stories under %s yet." % StoryCatalog.get_stories_root()
	elif shown.is_empty():
		_empty_label.text = "No story matches “%s”." % query
	var counts: Dictionary = {}
	for entry: Dictionary in shown:
		var group: String = entry["group"]
		while not group.is_empty() and group != ".":
			counts[group] = int(counts.get(group, 0)) + 1
			group = group.get_base_dir()
	var made: Dictionary = {}
	for entry: Dictionary in shown:
		var group: String = entry["group"]
		var walked: String = ""
		var hidden: bool = false
		for segment: String in group.split("/", false):
			walked = segment if walked.is_empty() else walked + "/" + segment
			if hidden:
				break
			if not made.has(walked):
				made[walked] = true
				var folder: Row = Row.new()
				folder.is_folder = true
				folder.group = walked
				folder.title = segment.capitalize()
				folder.count = counts.get(walked, 0)
				folder.depth = walked.count("/")
				folder.expanded = not _is_collapsed(walked)
				folder.tooltip_text = walked
				folder.pressed.connect(_on_folder_pressed.bind(walked))
				_add_row(folder)
			hidden = _is_collapsed(walked)
		if hidden:
			continue
		var row: Row = Row.new()
		row.path = entry["path"]
		row.group = group
		row.title = entry["title"]
		row.kind = entry.get("type", "")
		var scenarios: int = entry.get("scenarios", 0)
		row.meta = "%d scenarios" % scenarios if scenarios > 1 else ""
		row.depth = 0 if group.is_empty() else group.count("/") + 1
		row.selected = row.path == _current
		row.unsaved = _unsaved.has(row.path)
		row.query = query
		row.tooltip_text = row.path
		row.pressed.connect(func() -> void: story_selected.emit(row.path))
		_add_row(row)
	if not had_focus.is_empty():
		_restore_focus.call_deferred(had_focus)


## Gives focus back to the rebuilt row that had it, unless focus went elsewhere meanwhile.
func _restore_focus(key: String) -> void:
	var owner_now: Control = get_viewport().gui_get_focus_owner()
	if owner_now != null and owner_now.is_inside_tree() and not owner_now.is_queued_for_deletion():
		return
	for row: Row in _rows:
		if (row.group if row.is_folder else row.path) == key:
			row.grab_focus()


func _is_collapsed(group: String) -> bool:
	return _collapsed.get(group, false) and get_query().is_empty()


func _add_row(row: Row) -> void:
	_rows.append(row)
	_list.add_child(row)


func _on_folder_pressed(group: String) -> void:
	if not get_query().is_empty():
		return
	_collapsed[group] = not _collapsed.get(group, false)
	_rebuild()


func _on_search_changed(text: String) -> void:
	_search_hint.visible = text.is_empty()
	_rebuild()
	search_changed.emit(text.strip_edges())


func _on_search_input(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey
	if key == null or not key.pressed:
		return
	if key.keycode == KEY_ESCAPE:
		clear_search()
		_search.release_focus()
		_search.accept_event()
	elif key.keycode == KEY_DOWN and not _rows.is_empty():
		for row: Row in _rows:
			if not row.is_folder:
				row.grab_focus()
				break
		_search.accept_event()


func _search_box(border: Color) -> StyleBox:
	var box: StyleBox = Style.padded(Style.flat(Style.FIELD, 6, border, 1), 10, 5)
	box.content_margin_left = 34
	box.content_margin_right = 30
	return box


func _margin(child: Control, left: int, top: int, right: int, bottom: int) -> MarginContainer:
	var margin: MarginContainer = MarginContainer.new()
	margin.add_theme_constant_override(&"margin_left", left)
	margin.add_theme_constant_override(&"margin_top", top)
	margin.add_theme_constant_override(&"margin_right", right)
	margin.add_theme_constant_override(&"margin_bottom", bottom)
	margin.add_child(child)
	return margin
