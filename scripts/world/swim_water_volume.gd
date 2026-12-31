extends Area3D
## Place this volume over the sea side of a coastal tile. Its CollisionShape3D
## must cover the swim area and its top face must match the water surface.

@export var surface_height: float = 0.0

func _ready() -> void:
	add_to_group("swimmable_water")
	collision_layer = 2
	collision_mask = 0
	monitoring = false
	monitorable = true
