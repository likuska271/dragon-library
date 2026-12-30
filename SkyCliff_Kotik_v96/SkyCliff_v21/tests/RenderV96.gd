extends SceneTree
# v96: рендер приручённого кабана отдельной сценой — шаг следом
# в двух фазах рыси сбоку, покой, морда крупно (глаза, без звёздочек).
func shot(name:String)->void:
	await process_frame
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("/tmp/v96")
	root.get_texture().get_image().save_png("/tmp/v96/"+name+".png")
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
	var pm:=PlaneMesh.new(); pm.size=Vector2(80,80)
	ground.mesh=pm
	var gm:=StandardMaterial3D.new(); gm.albedo_color=Color("7fae56"); gm.roughness=1.0
	ground.material_override=gm
	world.add_child(ground)
	var floor_body=StaticBody3D.new()
	var cs=CollisionShape3D.new(); var box=BoxShape3D.new()
	box.size=Vector3(80,1,80); cs.shape=box; cs.position.y=-.5
	floor_body.add_child(cs); world.add_child(floor_body)
	var src="extends Node3D\nvar velocity=Vector3.ZERO\nvar climbing=false\nfunc shove(d,s,dmg):pass\n"
	var gd=GDScript.new(); gd.source_code=src; gd.reload()
	var hero=gd.new(); hero.position=Vector3(0,0,30); world.add_child(hero)
	var boar=load("res://actors/boar/Boar.gd").new()
	boar.hero=hero; boar.position=Vector3(0,.1,0)
	world.add_child(boar)
	var cam:=Camera3D.new()
	world.add_child(cam)
	cam.current=true
	await physics_frame; await physics_frame
	boar.enter("dazed"); boar.set_stars_visible(true)
	boar.tame()
	# разгон следом, кадр в середине шага
	for i in 70:await physics_frame
	print("follow speed=",boar.speed," pos=",boar.position)
	cam.look_at_from_position(boar.position+Vector3(4.6,1.5,.4),boar.position+Vector3(0,.55,0))
	await shot("follow-step-a")
	for i in 14:await physics_frame
	cam.look_at_from_position(boar.position+Vector3(4.6,1.5,.4),boar.position+Vector3(0,.55,0))
	await shot("follow-step-b")
	# покой рядом с героем
	hero.position=boar.position+Vector3(0,0,2.0)
	for i in 150:await physics_frame
	print("idle speed=",boar.speed)
	cam.look_at_from_position(boar.position+Vector3(4.6,1.5,.4),boar.position+Vector3(0,.55,0))
	await shot("idle-side")
	# морда крупно спереди-сбоку: глаза светятся, звёздочек нет
	cam.look_at_from_position(boar.position+Vector3(2.2,1.3,3.4),boar.position+Vector3(0,.65,.7))
	await shot("face")
	quit(0)
