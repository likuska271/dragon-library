extends SceneTree
# Рендер кабана как в игре (Boar.gd + Meshy-модель) + проверка узлов.
func _initialize()->void:
	var world:=Node3D.new(); root.add_child(world)
	var env:=WorldEnvironment.new(); var e:=Environment.new()
	e.background_mode=Environment.BG_COLOR; e.background_color=Color("9fc8e8")
	e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color=Color("cfe4f2"); e.ambient_light_energy=.85
	env.environment=e; world.add_child(env)
	var sun:=DirectionalLight3D.new(); sun.rotation_degrees=Vector3(-48,-32,0)
	sun.light_energy=1.35; sun.shadow_enabled=true; world.add_child(sun)
	var ground:=MeshInstance3D.new(); var pm:=PlaneMesh.new(); pm.size=Vector2(30,30)
	ground.mesh=pm
	var gm:=StandardMaterial3D.new(); gm.albedo_color=Color("7fae56"); gm.roughness=1.0
	ground.material_override=gm; world.add_child(ground)
	var floor_body:=StaticBody3D.new(); world.add_child(floor_body)
	var floor_shape:=CollisionShape3D.new()
	var box:=BoxShape3D.new(); box.size=Vector3(30,1,30)
	floor_shape.shape=box; floor_shape.position.y=-.5
	floor_body.add_child(floor_shape)
	var hero:=Node3D.new(); hero.position=Vector3(0,0,30); world.add_child(hero)
	var boar=load("res://actors/boar/Boar.gd").new()
	boar.hero=hero
	world.add_child(boar)
	boar.rotation.y=deg_to_rad(24)
	var meshes=boar.find_children("*","MeshInstance3D",true,false)
	await process_frame
	meshes=boar.find_children("*","MeshInstance3D",true,false)
	print("boar meshes ",meshes.size()," feet ",boar.feet.size()," hp ",boar.hp)
	var cam:=Camera3D.new(); world.add_child(cam); cam.current=true
	cam.look_at_from_position(Vector3(1.9,1.25,2.4),Vector3(0,.55,0))
	await process_frame; await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/meshy-boar.png")
	# оглушение: звёздочки над головой
	boar.crash_into_rock()
	for i in 10:await physics_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/meshy-boar-dazed.png")
	print("boar shot done state=",boar.state," hp=",boar.hp)
	quit(0)
