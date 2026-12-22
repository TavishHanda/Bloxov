extends Node3D
## The backpack a dead scav or sniper leaves (scenes/backpack_bag.tscn): shown once its body has fallen (FallenBody).


func _ready() -> void:
	if DisplayServer.get_name() != "headless":
		FallenBody.swap(get_parent() as Node3D, self)
