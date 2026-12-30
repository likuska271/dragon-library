extends SceneTree
# v54: диск солнца и свечение в одном месте; мягкость края тени до/после.
func _initialize()->void:call_deferred("go")
func shot(name:String)->void:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/v54/"+name+".png")
	print("shot ",name)
func go()->void:
	DirAccess.make_dir_recursive_absolute("/tmp/v54")
	# --- тень: минимальная сцена, настройки как в игре ---
	var we:=WorldEnvironment.new()
	var env:=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color(.55,.65,.8)
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color(.75,.8,.95)
	env.ambient_light_energy=.35
	we.environment=env
	root.add_child(we)
	var ground:=MeshInstance3D.new()
	var pm:=PlaneMesh.new(); pm.size=Vector2(30,30)
	ground.mesh=pm
	var gm:=StandardMaterial3D.new(); gm.albedo_color=Color(.72,.58,.38)
	ground.material_override=gm
	root.add_child(ground)
	var box:=MeshInstance3D.new()
	var bm:=BoxMesh.new(); bm.size=Vector3(3,3,3)
	box.mesh=bm; box.position=Vector3(0,1.5,0)
	var bmat:=StandardMaterial3D.new(); bmat.albedo_color=Color(.5,.35,.25)
	box.material_override=bmat
	root.add_child(box)
	var sun:=DirectionalLight3D.new()
	sun.shadow_enabled=true
	sun.directional_shadow_max_distance=65
	sun.directional_shadow_mode=DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_blend_splits=true
	sun.shadow_bias=.045
	root.add_child(sun)
	sun.look_at(Vector3(.56,-.56,.795))
	var cam:=Camera3D.new(); cam.fov=50.0; cam.far=200.0
	root.add_child(cam); cam.current=true
	cam.global_position=Vector3(0,7,9)
	cam.look_at(Vector3(0,0,-1))
	# было: blur 3.4, opacity .76
	sun.shadow_blur=3.4; sun.shadow_opacity=.76; sun.light_angular_distance=3.5
	for i in 10:await physics_frame
	await shot("shadow-before")
	# стало: blur 9, opacity .68, angular 6
	sun.shadow_blur=9.0; sun.shadow_opacity=.68; sun.light_angular_distance=6.0
	for i in 10:await physics_frame
	await shot("shadow-after")
	we.queue_free(); ground.queue_free(); box.queue_free(); sun.queue_free()
	for i in 5:await physics_frame
	# --- солнце: настоящий мир, фаза где солнце далеко от запечённого места ---
	var world:Node=load("res://world/Mountain.tscn").instantiate()
	root.add_child(world)
	var p:Node3D=world.get_node("Climber")
	p.override_input=true
	for i in 15:await physics_frame
	var ed:Node=world.get_node_or_null("EditorUI")
	if ed:ed.close_editor()
	cam.global_position=Vector3(-32.0,3.0,6.0)
	world.cycle.elapsed=.80*2160.0
	world.cycle.apply()
	cam.look_at(cam.global_position+world.cycle.sun_dir*100.0)
	for i in 5:await physics_frame
	await shot("sun-disc-glow")
	# закат: солнце низко, свечение вокруг диска у горизонта
	world.cycle.elapsed=.13*2160.0
	world.cycle.apply()
	cam.look_at(cam.global_position+world.cycle.sun_dir*100.0)
	for i in 5:await physics_frame
	await shot("sun-sunset")
	quit(0)
