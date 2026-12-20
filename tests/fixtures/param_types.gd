extends Node2D
## Test target with one property of every type the param editor handles.

@export var text: String = "hello"
@export_multiline var notes: String = "a\nb"
@export var tag: StringName = &"tag"
@export var cell: Vector2i = Vector2i(2, 3)
@export var offset3: Vector3 = Vector3(1, 2, 3)
@export var area: Rect2 = Rect2(1, 2, 3, 4)
@export var area_i: Rect2i = Rect2i(1, 2, 3, 4)
@export_flags("Fire", "Water", "Earth") var elements: int = 5
@export_range(0, 10) var level: int = 3
@export var tint: Color = Color.RED
@export var mode_name: StringName = &"x"
