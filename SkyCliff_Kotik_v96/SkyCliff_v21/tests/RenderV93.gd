extends SceneTree
# Рендер-лист v93: кабан глаза, кролик откачен на v89 (дыхание в покое), шаг кролика сбоку, скольжение.
func shot(name:String)->void:
	if DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("/tmp/v93")
	root.get_texture().get_image().save_png("/tmp/v93/"+name+".png")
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
	var boar=null
	for f in w.forest.foes:
		if f.get("feet")!=null and f.get("charge_dir")!=null:boar=f; break
	if boar:
		boar.state="chase"; boar.speed=3.0
		for i in 12:await physics_frame
		var bf:=Vector3(sin(boar.rotation.y),0,cos(boar.rotation.y))
		var bs:=Vector3(bf.z,0,-bf.x)
		cam.global_position=boar.global_position+bf*2.3+bs*1.5+Vector3(0,1.05,0)
		cam.look_at(boar.global_position+bf*.55+Vector3.UP*.62)
		await shot("boar-eyes")
	# кролик из сумки: откачен на v89, в покое дышит (клип на начальном кадре)
	Engine.time_scale=1.0
	hero.global_position=Vector3(0,w.vale.ground(0,54)+.15,54)
	w.bag_ui.use_rabbit()
	var pet=life.nearest_rabbit(9.0,true)
	if pet:
		for i in 15:await physics_frame
		var fwd:=Vector3(sin(pet.rotation.y),0,cos(pet.rotation.y))
		var side:=Vector3(fwd.z,0,-fwd.x)
		cam.global_position=pet.global_position+fwd*5.5+side*3.5+Vector3(0,2.8,0)
		cam.look_at(pet.global_position+Vector3.UP*2.6)
		await shot("rabbit-rollback-idle")
		# шаг следом: герой в 7 м, кролик идёт шагом (не скачет)
		hero.global_position=pet.global_position+Vector3(7,0,0)
		hero.global_position.y=w.vale.ground(hero.global_position.x,hero.global_position.z)+.15
		for i in 55:await physics_frame
		fwd=Vector3(sin(pet.rotation.y),0,cos(pet.rotation.y))
		side=Vector3(fwd.z,0,-fwd.x)
		cam.global_position=pet.global_position+side*9.0+fwd*1.5+Vector3(0,3.2,0)
		cam.look_at(pet.global_position+Vector3.UP*2.2)
		await shot("rabbit-step")
		hero.global_position=pet.global_position+Vector3(3,0,0)
		hero.global_position.y=w.vale.ground(hero.global_position.x,hero.global_position.z)+.15
		for i in 10:await physics_frame
		life.try_ride_rabbit()
		for i in 80:await physics_frame
		fwd=Vector3(sin(pet.rotation.y),0,cos(pet.rotation.y))
		side=Vector3(fwd.z,0,-fwd.x)
		cam.global_position=pet.global_position+side*8.5+fwd*2.0+Vector3(0,3.4,0)
		cam.look_at(pet.global_position+Vector3.UP*2.5)
		await shot("rabbit-seat-back")
		life.try_ride_rabbit()
	# скольжение по склону (v92)
	var slope_p:=Vector3(-188,w.vale.ground(-188,120),120)
	var downhill:=Vector3(.95,0,-.31).normalized()
	w.set_physics_process(true)
	hero.global_position=slope_p+Vector3.UP*.25
	w.rebuild_ground(true)
	hero.velocity=Vector3.ZERO; hero.drive=Vector3.ZERO
	hero.reset_physics_interpolation()
	for i in 25:await physics_frame
	hero.drive=downhill
	hero.velocity=downhill*5.0
	hero.begin_slide()
	for i in 65:
		await physics_frame
		hero.drive=downhill
	var sside:=Vector3(downhill.z,0,-downhill.x)
	cam.global_position=hero.global_position+sside*9.0-downhill*3.0+Vector3(0,3.5,0)
	cam.look_at(hero.global_position+Vector3.UP*.7)
	await shot("slope-slide")
	print("render done")
	quit(0)
