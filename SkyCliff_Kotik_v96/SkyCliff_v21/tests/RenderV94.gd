extends SceneTree
# v94: рендер-лист плавания отдельной сценой (мировой рендер
# программно слишком медленный): настоящий Climber с клипами
# WaterMotion, вода-плоскость, кадры Swim сбоку, Swim лицо
# крупно, TreadWater, середина Dive.
func shot(name:String)->void:
	await process_frame
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("/tmp/v94")
	root.get_texture().get_image().save_png("/tmp/v94/"+name+".png")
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
	# вода: бирюзовая полупрозрачная плоскость на y=0
	var water:=MeshInstance3D.new()
	var pm:=PlaneMesh.new(); pm.size=Vector2(40,40)
	water.mesh=pm
	var wm:=StandardMaterial3D.new()
	wm.albedo_color=Color(.05,.62,.60,.72)
	wm.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	wm.roughness=.25
	water.material_override=wm
	world.add_child(water)
	var cam:=Camera3D.new()
	cam.name="Camera"
	cam.fov=55.0
	world.add_child(cam)
	cam.current=true
	# настоящий герой: Climber + Boy как в Vale.tscn, _ready ставит
	# клипы WaterMotion install-ом
	var hero:=CharacterBody3D.new()
	hero.name="Climber"
	hero.set_script(load("res://player/Climber.gd"))
	var capsule:=CollisionShape3D.new()
	capsule.name="Capsule"
	var shape:=CapsuleShape3D.new()
	shape.radius=.365; shape.height=2.12
	capsule.shape=shape
	capsule.position=Vector3(0,1.06,0)
	hero.add_child(capsule)
	var boy=load("res://player/Boy.glb").instantiate()
	boy.name="Boy"
	boy.rotation.y=PI
	hero.add_child(boy)
	hero.override_input=true
	world.add_child(hero)
	for i in 10:await physics_frame
	print("clips swim=",hero.ap.has_animation("Swim")," tread=",hero.ap.has_animation("TreadWater")," dive=",hero.ap.has_animation("Dive"))
	hero.global_position=Vector3(0,.05,0)
	hero.velocity=Vector3.ZERO
	hero.model.rotation.y=.6
	# сдвиг модели в воду, как _process делает в игре (здесь
	# process выключен, чтобы камера не уехала)
	hero.model.position.y=-1.5
	hero.set_physics_process(false)
	hero.set_process(false)
	var fwd:=Vector3(sin(hero.model.rotation.y),0,cos(hero.model.rotation.y))
	var side:=Vector3(fwd.z,0,-fwd.x)
	hero.ap.speed_scale=1.0
	hero.ap.play("Swim"); hero.ap.seek(.45,true)
	cam.look_at_from_position(side*4.6+fwd*.6+Vector3(0,1.1,0),Vector3(0,.05,0))
	await shot("swim-side")
	hero.ap.play("Swim"); hero.ap.seek(1.05,true)
	cam.look_at_from_position(fwd*3.2+side*2.4+Vector3(0,1.2,0),Vector3(0,.15,0))
	await shot("swim-face")
	hero.ap.play("TreadWater"); hero.ap.seek(.7,true)
	cam.look_at_from_position(fwd*3.8+side*2.4+Vector3(0,1.2,0),Vector3(0,.15,0))
	await shot("tread-water")
	hero.ap.play("Dive"); hero.ap.seek(.62,true)
	cam.look_at_from_position(side*4.8+Vector3(0,1.4,0),Vector3(0,.0,0))
	await shot("dive-mid")
	print("render done")
	quit(0)
