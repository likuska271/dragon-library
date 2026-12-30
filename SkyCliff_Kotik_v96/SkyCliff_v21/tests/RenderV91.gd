extends SceneTree
# Рендер-лист v90: деревня без зайцев, курочка с ножками, кабан, кролик.
func shot(name:String)->void:
	if DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("/tmp/v91")
	root.get_texture().get_image().save_png("/tmp/v91/"+name+".png")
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
	var life=w.life
	var cam=w.get_node("Camera")
	hero.global_position=Vector3(4,w.vale.ground(4,58)+.15,58)
	hero.velocity=Vector3.ZERO
	w.vale.eye.position=hero.global_position+Vector3.UP*1.73
	w.vale.last=Vector2i(999,999); w.vale.refresh()
	for i in 30:await physics_frame
	w.vale.meadow.update(w.vale,0.0,true)
	w.set_process(false); hero.set_process(false); w.set_physics_process(false); w.get_node("Vale").set_process(false)
	cam.global_position=Vector3(-2,w.vale.ground(-2,50)+5.0,48)
	cam.look_at(Vector3(16,w.vale.ground(16,68)+2.2,68))
	await shot("village-no-rabbits")
	var ch=null
	for c in life.creatures:
		if c.kind=="chicken":ch=c; break
	if ch:
		ch.state="wander"
		for i in 12:await physics_frame
		var cf:=Vector3(sin(ch.rotation.y),0,cos(ch.rotation.y))
		cam.global_position=ch.global_position+cf*1.6+Vector3(0.9,0.8,0)
		cam.look_at(ch.global_position+Vector3.UP*.35)
		await shot("chicken-legs")
	var boar=null
	for f in w.forest.foes:
		if f.get("feet")!=null and f.get("charge_dir")!=null:boar=f; break
	if boar:
		boar.state="chase"; boar.speed=3.0
		for i in 12:await physics_frame
		var bf:=Vector3(sin(boar.rotation.y),0,cos(boar.rotation.y))
		cam.global_position=boar.global_position+bf*2.6+Vector3(1.6,1.2,0)
		cam.look_at(boar.global_position+Vector3.UP*.6)
		await shot("boar-legs")
	# кролик из сумки крупно: светящиеся глаза, седло
	hero.global_position=Vector3(0,w.vale.ground(0,54)+.15,54)
	w.bag_ui.use_rabbit()
	var pet=life.nearest_rabbit(9.0,true)
	if pet:
		for i in 15:await physics_frame
		var fwd:=Vector3(sin(pet.rotation.y),0,cos(pet.rotation.y))
		cam.global_position=pet.global_position+fwd*6.0+Vector3(3.0,3.0,0)
		cam.look_at(pet.global_position+Vector3.UP*2.4)
		await shot("rabbit-light-eyes")
	print("render done")
	quit(0)
