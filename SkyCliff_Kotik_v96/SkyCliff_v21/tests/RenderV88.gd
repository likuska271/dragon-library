extends SceneTree
# Рендер-лист v88: гигантский кролик с героем, курочка Meshy, полянка.
func shot(name:String)->void:
	if DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("/tmp/v88")
	root.get_texture().get_image().save_png("/tmp/v88/"+name+".png")
	print("shot ",name)
func _initialize()->void:call_deferred("go")
func go()->void:
	var w=load("res://world/vale/Vale.tscn").instantiate()
	w.get_node("Vale").sight=1
	root.add_child(w)
	var hero=w.get_node("Climber")
	hero.override_input=true
	Engine.time_scale=4.0
	for i in 25:await physics_frame
	var life=w.life
	# кролик из сумки на полянке, герой в седле
	hero.global_position=Vector3(12,w.vale.ground(12,64)+.15,64)
	hero.model.rotation.y=PI; hero.velocity=Vector3.ZERO
	w.bag_ui.use_rabbit()
	var pet=life.nearest_rabbit(8.0,true)
	hero.global_position=pet.global_position+Vector3(2.6,.15,0)
	life.try_ride_rabbit()
	for i in 70:await physics_frame
	pet.rotation.y=deg_to_rad(35)
	for i in 5:await physics_frame
	w.vale.meadow.update(w.vale,0.0,true)
	var cam=w.get_node("Camera")
	var fwd:=Vector3(sin(pet.rotation.y),0,cos(pet.rotation.y))
	var side_v:=Vector3(cos(pet.rotation.y),0,-sin(pet.rotation.y))
	hero.balance._process_modification()
	print("pet=",pet.global_position," hero=",hero.global_position," back=",pet.back_point()," ridden=",life.ridden_rabbit==pet)
	print("model=",hero.model.global_position," model_visible=",hero.model.visible," hero_visible=",hero.visible)
	var sk=hero.model.get_node("Char/Skeleton3D")
	print("hips=",sk.global_transform*sk.get_bone_global_pose(sk.find_bone("Hips")).origin," cam=",cam.global_position)
	for mi in hero.model.find_children("*","MeshInstance3D",true,false):
		print("mesh ",mi.name," visible=",mi.visible," aabb=",mi.global_transform*mi.get_aabb()," interp=",mi.get_global_transform_interpolated().origin," cull_margin=",mi.extra_cull_margin)
	w.set_process(false); hero.set_process(false); w.set_physics_process(false); w.get_node("Vale").set_process(false)
	cam.global_position=pet.global_position-side_v*14.5-fwd*3.0+Vector3.UP*3.6
	cam.look_at(pet.global_position+Vector3.UP*2.3)
	await shot("rabbit-giant-ride")
	# курочка крупно
	var chicken=null
	for c in life.creatures:
		if c.kind=="chicken":chicken=c; break
	chicken.global_position=Vector3(6,w.vale.ground(6,58),58)
	chicken.rotation.y=deg_to_rad(30); chicken.state="idle"; chicken.wait=9.0
	cam.global_position=chicken.global_position+Vector3(1.5,.85,1.9)
	cam.look_at(chicken.global_position+Vector3.UP*.38)
	await shot("chicken-meshy")
	# полянка с зайцами у деревни
	cam.global_position=Vector3(-2,w.vale.ground(-2,50)+5.0,48)
	cam.look_at(Vector3(16,w.vale.ground(16,68)+2.2,68))
	await shot("clearing-rabbits")
	print("render done")
	quit(0)
