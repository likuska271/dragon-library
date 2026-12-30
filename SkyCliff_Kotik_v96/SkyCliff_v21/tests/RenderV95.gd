extends SceneTree
# v95: рендер кролика в покое отдельной сценой — сбоку в двух
# фазах дыхания, спереди, морда крупно (глаза). Ноги под телом,
# тело не раздувается.
func shot(name:String)->void:
	await process_frame
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("/tmp/v95")
	root.get_texture().get_image().save_png("/tmp/v95/"+name+".png")
	print("shot ",name)
func _initialize()->void:call_deferred("go")
func settle(rabbit,clock:float)->void:
	rabbit.state="idle"; rabbit.walking=false
	for i in 70:
		rabbit.clock=clock+float(i)/60.0
		rabbit.animate(1.0/60.0,5.0)
		await process_frame
	rabbit.clock=clock
	rabbit.animate(.001,5.0)
func go()->void:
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
	var pm:=PlaneMesh.new(); pm.size=Vector2(60,60)
	ground.mesh=pm
	var gm:=StandardMaterial3D.new(); gm.albedo_color=Color("7fae56"); gm.roughness=1.0
	ground.material_override=gm
	world.add_child(ground)
	var rabbit=load("res://actors/v83/Creature.gd").new()
	rabbit.kind="rabbit"; rabbit.variant=0
	rabbit.name_text="Большой кролик"
	world.add_child(rabbit)
	rabbit.rotation.y=deg_to_rad(90)
	var cam:=Camera3D.new()
	world.add_child(cam)
	cam.current=true
	# сбоку, вдох (грудь чуть шире)
	await settle(rabbit,0.98)
	print("breath in chest=",rabbit.rabbit_sk.get_bone_pose_scale(rabbit.rabbit_chest_bone)," body=",rabbit.body.scale)
	cam.look_at_from_position(Vector3(0,2.4,7.2),Vector3(0,1.9,0))
	await shot("idle-side-in")
	# сбоку, выдох
	await settle(rabbit,2.94)
	print("breath out chest=",rabbit.rabbit_sk.get_bone_pose_scale(rabbit.rabbit_chest_bone)," body=",rabbit.body.scale)
	await shot("idle-side-out")
	# спереди
	rabbit.rotation.y=0.0
	await settle(rabbit,1.5)
	cam.look_at_from_position(Vector3(0,2.6,7.8),Vector3(0,2.0,0))
	await shot("idle-front")
	# морда крупно: голубые светящиеся глаза
	var fwd:=Vector3(sin(rabbit.rotation.y),0,cos(rabbit.rotation.y))
	var side:=Vector3(fwd.z,0,-fwd.x)
	cam.look_at_from_position(fwd*5.2+side*3.0+Vector3(0,3.6,0),fwd*1.4+Vector3(0,2.7,0))
	await shot("idle-face")
	quit(0)
