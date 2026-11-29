extends Node3D

const Settings = preload("uid://db1bw5xj33fu2")

@export var settings: Settings = Settings.new()

@onready var _mesh: MeshInstance3D = %Spinner


func _process(delta: float) -> void:
	_mesh.rotate_y(settings.spin_speed * delta)
