extends SceneTree
func _initialize():
	var grove=preload("res://Grove.gd").new()
	grove.baking=FileAccess.open("res://Tools/limbs.tmp",FileAccess.WRITE)
	grove.create(null)
	grove.baking.close()
	grove.free()
	quit()
