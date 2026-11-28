class_name StoryGalleryHeader
extends Label
## A section title in a StoryGallery: place it among the cells and every cell after it flows in a new row
## group under this title, until the next header.


func _init() -> void:
	add_theme_font_size_override(&"font_size", 20)
	add_theme_color_override(&"font_color", Color(0.92, 0.94, 0.97))
