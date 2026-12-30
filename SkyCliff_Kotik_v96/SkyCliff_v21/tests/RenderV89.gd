extends SceneTree
# Рендер v89: полянка без зайцев (камни/палки), чит-лист F1.
func shot(name:String)->void:
	if DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("/tmp/v89")
	root.get_texture().get_image().save_png("/tmp/v89/"+name+".png")
	print("shot ",name)
func _initialize()->void:call_deferred("go")
func go()->void:
	var w=load("res://world/vale/Vale.tscn").instantiate()
	w.get_node("Vale").sight=1
	root.add_child(w)
	var hero=w.get_node("Climber")
	hero.override_input=true
	Engine.time_scale=4.0
	for i in 40:await physics_frame
	hero.global_position=Vector3(4,w.vale.ground(4,58)+.15,58)
	hero.velocity=Vector3.ZERO
	w.vale.eye.position=hero.global_position+Vector3.UP*1.73
	w.vale.last=Vector2i(999,999); w.vale.refresh()
	for i in 40:await physics_frame
	w.vale.meadow.update(w.vale,0.0,true)
	var cam=w.get_node("Camera")
	w.set_process(false); hero.set_process(false); w.set_physics_process(false); w.get_node("Vale").set_process(false)
	cam.global_position=Vector3(-2,w.vale.ground(-2,50)+5.0,48)
	cam.look_at(Vector3(16,w.vale.ground(16,68)+2.2,68))
	await shot("clearing-no-rabbits")
	var sheet=w.get_node_or_null("CheatSheet")
	if sheet:sheet.toggle(true)
	await shot("cheat-sheet")
	print("render done")
	quit(0)
