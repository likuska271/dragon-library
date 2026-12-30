extends SceneTree
# v93: рендер откаченного кролика (v89) отдельной сценой — покой
# (дыхание, клип шага на начальном кадре), шаг в середине клипа,
# морда крупно (голубые светящиеся глаза). Мировой рендер программно
# слишком медленный, кролика проверяем здесь крупно.
func shot(name:String)->void:
	await process_frame
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("/tmp/v93")
	root.get_texture().get_image().save_png("/tmp/v93/"+name+".png")
	print("shot ",name)
func _initialize()->void:call_deferred("go")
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
	rabbit.kind="rabbit"
	rabbit.variant=0
	rabbit.name_text="Большой кролик"
	world.add_child(rabbit)
	rabbit.rotation.y=deg_to_rad(65)
	var cam:=Camera3D.new()
	world.add_child(cam)
	cam.current=true
	# покой: дыхание, клип на начальном кадре
	rabbit.state="idle"; rabbit.walking=false; rabbit.clock=1.1
	rabbit.animate(.016,5.0)
	print("idle anim=",rabbit.rabbit_anim," speed=",rabbit.rabbit_ap.speed_scale," pos=",rabbit.rabbit_ap.current_animation_position)
	cam.look_at_from_position(Vector3(5.6,3.2,5.2),Vector3(0,2.1,0))
	await shot("rabbit-rollback-idle")
	# шаг: середина клипа horse_Walk, ноги в шаге, не растянуты
	rabbit.walking=true; rabbit.state="walk"
	rabbit.animate(.016,5.0)
	rabbit.rabbit_ap.seek(rabbit.rabbit_ap.get_animation("horse_Walk").length*.45,true)
	rabbit.animate(.001,5.0)
	print("walk anim=",rabbit.rabbit_anim," speed=",rabbit.rabbit_ap.speed_scale," pos=",rabbit.rabbit_ap.current_animation_position)
	cam.look_at_from_position(Vector3(7.2,3.1,1.2),Vector3(0,2.0,0))
	await shot("rabbit-step")
	# морда крупно: голубые светящиеся глаза как в v89
	rabbit.walking=false; rabbit.state="idle"; rabbit.clock=2.0
	rabbit.animate(.016,5.0)
	var fwd:=Vector3(sin(rabbit.rotation.y),0,cos(rabbit.rotation.y))
	var side:=Vector3(fwd.z,0,-fwd.x)
	cam.look_at_from_position(fwd*5.2+side*3.2+Vector3(0,3.6,0),fwd*1.4+Vector3(0,2.7,0))
	await shot("rabbit-face")
	quit(0)
