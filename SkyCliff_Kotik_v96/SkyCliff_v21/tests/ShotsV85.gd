extends SceneTree
func shot(n:String)->void:
	for i in 6:await physics_frame
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("/tmp/v85")
	root.get_texture().get_image().save_png("/tmp/v85/"+n+".png")
	print("shot ",n)
func _initialize()->void:call_deferred("go")
func go()->void:
	var w=load("res://world/vale/Vale.tscn").instantiate()
	w.get_node("Vale").sight=1
	root.add_child(w)
	var hero=w.get_node("Climber")
	hero.override_input=true
	for i in 16:await physics_frame
	var editor=w.get_node("EditorUI")
	editor.state.gender=1
	editor.apply_gender()
	if editor.panel:editor.panel.visible=false
	hero.editor_open=false
	# 1) девочка с починенным топиком спереди-сбоку крупно
	w.teleport_to(Vector3(0,0,54),"")
	hero.yaw=2.75; hero.pitch=0.10; hero.distance=2.4
	hero.model.rotation.y=PI-2.75+PI
	await shot("v85-top")
	# 2) пинок: середина удара у трубы
	var pipe=null
	for foe in w.forest.foes:
		if foe.get_script() and foe.get_script().resource_path.ends_with("Boar.gd"):
			pipe=foe; break
	pipe.hp=0
	pipe.global_position=Vector3(2.6,w.vale.ground(2.6,50.6)+0.15,50.6)
	var pp:Vector3=pipe.global_position
	hero.global_position=Vector3(pp.x+0.4,pp.y+0.1,pp.z+1.25)
	hero.velocity=Vector3.ZERO
	hero.facing=Vector3(0,0,-1); hero.yaw=1.35; hero.pitch=0.12; hero.distance=3.6
	hero.model.rotation.y=PI
	hero.start_kick()
	hero.set_process(false)
	hero.kick_t=0.50
	for i in 4:await physics_frame
	hero.kick_pose()
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/v85/v85-kick.png")
	print("shot v85-kick")
	hero.set_process(true)
	# 3) трубы у деревни
	w.teleport_to(Vector3(0,0,58),"")
	hero.yaw=0.2; hero.pitch=0.22; hero.distance=7.0
	await shot("v85-village")
	# 4) скелет рядом, герой не внутри него
	for foe in w.forest.foes:
		if foe.get_script() and foe.get_script().resource_path.ends_with("Skeleton.gd"):
			hero.global_position=foe.global_position+Vector3(0,0.15,0)
			hero.velocity=Vector3.ZERO
			for i in 8:await physics_frame
			hero.yaw=0.6; hero.pitch=0.15; hero.distance=4.5
			await shot("v85-skeleton")
			break
	quit(0)
