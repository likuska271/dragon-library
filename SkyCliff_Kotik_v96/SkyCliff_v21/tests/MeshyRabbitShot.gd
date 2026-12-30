extends SceneTree
# Рендер Meshy-кролика как в игре (Creature): светящиеся глаза, седло.
func _initialize()->void:
	var world:=Node3D.new()
	root.add_child(world)
	var env:=WorldEnvironment.new()
	var e:=Environment.new()
	e.background_mode=Environment.BG_COLOR
	e.background_color=Color("9fc8e8")
	e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color=Color("cfe4f2")
	e.ambient_light_energy=.85
	e.glow_enabled=true
	env.environment=e
	world.add_child(env)
	var sun:=DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-48,-32,0)
	sun.light_energy=1.35
	sun.shadow_enabled=true
	world.add_child(sun)
	var ground:=MeshInstance3D.new()
	var pm:=PlaneMesh.new(); pm.size=Vector2(30,30)
	ground.mesh=pm
	var gm:=StandardMaterial3D.new(); gm.albedo_color=Color("7fae56"); gm.roughness=1.0
	ground.material_override=gm
	world.add_child(ground)
	var rabbit=load("res://actors/v83/Creature.gd").new()
	rabbit.kind="rabbit"
	rabbit.variant=0
	world.add_child(rabbit)
	rabbit.rotation.y=deg_to_rad(-24)
	var cam:=Camera3D.new()
	world.add_child(cam)
	cam.current=true
	cam.look_at_from_position(Vector3(1.7,1.35,2.5),Vector3(0,.8,0))
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/meshy-rabbit-idle.png")
	# середина прыжка: анимация + глаза за головой
	if rabbit.rabbit_ap:
		rabbit.rabbit_ap.play("horse_Jump_Canter")
		rabbit.rabbit_ap.seek(rabbit.rabbit_ap.get_animation("horse_Jump_Canter").length*.45,true)
		rabbit.animate(.016,5.0)
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/meshy-rabbit-jump.png")
	# морда крупно: светящиеся глаза
	cam.look_at_from_position(Vector3(.85,1.25,1.75),Vector3(0,1.0,.55))
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/meshy-rabbit-face.png")
	print("shots done eyes=",rabbit.rabbit_eyes[0].position," ",rabbit.rabbit_eyes[1].position)
	quit(0)
