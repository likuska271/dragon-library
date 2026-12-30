extends SceneTree
func _initialize():
	var grove=preload("res://world/vale/Grove.gd").new()
	grove.baking=FileAccess.open("res://world/vale/Tools/limbs.tmp",FileAccess.WRITE)
	grove.create(null)
	grove.baking.close()
	grove.free()
	quit()
