extends SceneTree
# Срочный рендер кролика отдельно от мира: модель, седло, уши раздвинуты.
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
	var Fauna=load("res://world/vale/Fauna.gd")
	var fauna=Fauna.new()
	fauna.f=load("res://world/vale/Flora.gd").new()
	fauna.rng.seed=7391
	var rabbit=fauna.rabbit(world,0)
	rabbit.rotation.y=deg_to_rad(-24)
	# уши раздвинуты, как под всадником
	for ear in rabbit.find_children("Ear*","Node3D",true,false):
		ear.rotation.z=.52 if ear.position.x<0 else -.52
		ear.rotation.x=-.18
	var cam:=Camera3D.new()
	world.add_child(cam)
	cam.look_at_from_position(Vector3(2.0,1.45,2.9),Vector3(0,.88,0))
	cam.current=true
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var img:=root.get_texture().get_image()
	img.save_png("/tmp/rabbit-shot.png")
	print("shot rabbit ",img.get_size())
	quit(0)
