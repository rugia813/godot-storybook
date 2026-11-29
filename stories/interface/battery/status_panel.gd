extends Control

@export_range(0, 100) var charge: int = 72:
	set(value):
		charge = value
		if is_node_ready():
			_update_display()

@onready var _level: Label = %Level
@onready var _meter: ProgressBar = %Meter


func _ready() -> void:
	_update_display()


func add_charge(amount: int = 10) -> String:
	charge = mini(charge + amount, 100)
	return "Battery charge: %d%%" % charge


func _update_display() -> void:
	_level.text = "%d%%" % charge
	_meter.value = charge
