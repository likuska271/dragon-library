extends SceneTree
# v75: кабан цельный — голова (Snout) жёстко встроена в тело, без отдельного
# смещения/поворота ни в одном состоянии. Движение только телом целиком,
# ногами и звёздочками оглушения. Рендер крупно + замер отклонения головы
# от позы покоя по всем состояниям: graze/walk/chase-look/wind/charge/
# dazed/hurt/death. Смерть не табуреткой, лут/резание трупа не сломаны.
# Запуск: xvfb-run godot --path . -s tests/BoarWholeV75.gd -- after
class HeroStub extends CharacterBody3D:
	var climbing:bool=false
	var shoves:int=0
	func shove(_dir:Vector3,_power:float,_damage:float)->void:
		shoves+=1
var failures:int=0
var cam:Camera3D
var boar:Node3D
var hero:HeroStub
var prefix:String="after"
var rest_pos:Vector3
var rest_rot:Vector3
var max_dev_pos:float=0.0
var max_dev_rot:Vector3=Vector3.ZERO
var body_pitch_min:float=9.0
var body_pitch_max:float=-9.0
func check(cond:bool,label:String)->void:
	print("OK " if cond else "FAIL ",label)
	if not cond:failures+=1
func track()->void:
	var dp:float=boar.snout.position.distance_to(rest_pos)
	max_dev_pos=maxf(max_dev_pos,dp)
	var dr:Vector3=(boar.snout.rotation-rest_rot).abs()
	max_dev_rot=max_dev_rot.max(dr)
	body_pitch_min=minf(body_pitch_min,boar.body.rotation.x)
	body_pitch_max=maxf(body_pitch_max,boar.body.rotation.x)
func frames(n:int)->void:
	for i in n:
		await physics_frame
		track()
func shot(name:String,cam_off:Vector3,look_off:Vector3)->void:
	boar.set_physics_process(false)
	cam.global_position=boar.global_position+cam_off
	cam.look_at(boar.global_position+look_off)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("/tmp/boar75")
	root.get_texture().get_image().save_png("/tmp/boar75/"+prefix+"-"+name+".png")
	print("shot ",prefix,"-",name," snout_pos=",boar.snout.position," snout_rot=",boar.snout.rotation," body_rot=",boar.body.rotation)
	boar.set_physics_process(true)
func reset_boar(hero_pos:Vector3,state:String)->void:
	boar.position=Vector3.ZERO
	boar.rotation=Vector3.ZERO
	boar.velocity=Vector3.ZERO
	boar.speed=0.0
	boar.hp=90
	boar.stun=0.0
	boar.turn_rate=0.0
	boar.home=Vector3.ZERO
	boar.body.rotation=Vector3.ZERO
	boar.body.position=Vector3.ZERO
	hero.position=hero_pos
	hero.shoves=0
	boar.enter(state)
func _initialize()->void:
	var args:PackedStringArray=OS.get_cmdline_user_args()
	if args.size()>0:prefix=args[0]
	call_deferred("go")
func go()->void:
	root.size=Vector2i(900,650)
	Engine.max_physics_steps_per_frame=40
	var env:=WorldEnvironment.new()
	var e:=Environment.new()
	e.background_mode=Environment.BG_COLOR
	e.background_color=Color(0.62,0.78,0.88)
	e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color=Color(0.75,0.82,0.9)
	e.ambient_light_energy=0.85
	env.environment=e
	root.add_child(env)
	var sun:=DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-48.0,-35.0,0.0)
	sun.light_energy=1.15
	sun.shadow_enabled=true
	root.add_child(sun)
	var ground:=MeshInstance3D.new()
	var plane:=PlaneMesh.new()
	plane.size=Vector2(60.0,60.0)
	ground.mesh=plane
	var gmat:=StandardMaterial3D.new()
	gmat.albedo_color=Color(0.42,0.58,0.34)
	ground.material_override=gmat
	root.add_child(ground)
	var floor_body:=StaticBody3D.new()
	var floor_shape:=CollisionShape3D.new()
	var box:=BoxShape3D.new()
	box.size=Vector3(60.0,1.0,60.0)
	floor_shape.shape=box
	floor_shape.position.y=-0.5
	floor_body.add_child(floor_shape)
	root.add_child(floor_body)
	hero=HeroStub.new()
	hero.position=Vector3(0.0,0.0,30.0)
	root.add_child(hero)
	boar=load("res://actors/boar/Boar.gd").new()
	boar.position=Vector3(0.0,0.05,0.0)
	boar.hero=hero
	root.add_child(boar)
	rest_pos=boar.snout.position
	rest_rot=boar.snout.rotation
	print("rest snout pos=",rest_pos," rot=",rest_rot)
	cam=Camera3D.new()
	cam.fov=42.0
	root.add_child(cam)
	cam.current=true
	await frames(5)
	# 1) graze: пасётся, герой далеко. Ждём пик кивка (если голова кивает).
	reset_boar(Vector3(0.0,0.0,30.0),"graze")
	boar.phase=PI/2.0
	for i in 90:
		await physics_frame
		track()
		if boar.snout.rotation.x>0.30 or (i>25 and boar.body.rotation.x>0.055):break
	await shot("graze-side",Vector3(3.1,1.05,0.15),Vector3(0.0,0.68,0.1))
	await shot("graze-head",Vector3(1.75,0.95,0.75),Vector3(0.0,0.72,0.45))
	# 2) walk: идёт домой вперёд.
	reset_boar(Vector3(0.0,0.0,30.0),"graze")
	boar.home=Vector3(0.0,0.05,14.0)
	await frames(110)
	print("walk speed=",boar.speed," pos=",boar.position)
	await shot("walk-side",Vector3(3.2,1.1,0.2),Vector3(0.0,0.68,0.1))
	# 3) chase-look: герой под углом, кабан доворачивает.
	reset_boar(Vector3(sin(1.2)*8.0,0.0,cos(1.2)*8.0),"chase")
	for i in 30:
		await physics_frame
		track()
		if absf(boar.snout.rotation.y)>0.36 or i>=20:break
	print("chase snout_rot_y=",boar.snout.rotation.y," body_rot_y=",boar.body.rotation.y," turn_rate=",boar.turn_rate)
	await shot("chase-look",Vector3(2.6,1.35,2.6),Vector3(0.0,0.7,0.25))
	await shot("chase-head",Vector3(1.8,0.95,1.15),Vector3(0.0,0.72,0.45))
	# 4) wind: роет копытом перед чаржем, герой спереди.
	reset_boar(Vector3(0.0,0.0,4.4),"wind")
	await frames(16)
	print("wind clock=",boar.clock," snout_rot=",boar.snout.rotation," body_rot=",boar.body.rotation)
	await shot("wind-side",Vector3(3.1,1.05,0.3),Vector3(0.0,0.68,0.15))
	await shot("wind-head",Vector3(1.75,0.9,0.95),Vector3(0.0,0.7,0.45))
	# 5) charge: разгон по прямой.
	reset_boar(Vector3(0.0,0.0,9.0),"wind")
	boar.clock=0.88
	for i in 140:
		await physics_frame
		track()
		if boar.state=="charge" and boar.speed>6.0:break
	await frames(6)
	print("charge state=",boar.state," speed=",boar.speed," snout_rot=",boar.snout.rotation)
	await shot("charge-side",Vector3(3.4,1.15,0.2),Vector3(0.0,0.68,0.1))
	# 6) dazed: врезался в камень, звёздочки.
	reset_boar(Vector3(0.0,0.0,5.0),"charge")
	boar.charge_dir=Vector3.FORWARD
	boar.crash_into_rock()
	await frames(18)
	print("dazed state=",boar.state," hp=",boar.hp," stars=",boar.stars[0].visible," body_rot=",boar.body.rotation)
	check(boar.state=="dazed" and boar.stars[0].visible,"dazed + stars visible")
	await shot("dazed-34",Vector3(2.7,1.6,2.9),Vector3(0.0,0.75,0.25))
	boar.hurt(10)
	check(boar.hp==60 and boar.state=="dazed","dazed double damage, hp=%d state=%s"%[boar.hp,boar.state])
	# 7) hurt/stun: обычный удар.
	reset_boar(Vector3(0.0,0.0,30.0),"graze")
	await frames(5)
	boar.hurt(14)
	await frames(6)
	print("hurt state=",boar.state," hp=",boar.hp," body_pitch=",boar.body.rotation.x)
	await shot("hurt-side",Vector3(3.1,1.05,0.15),Vector3(0.0,0.68,0.1))
	# 8) death: смерть, верхние ноги и морда к земле, не табуреткой.
	reset_boar(Vector3(0.0,0.0,30.0),"graze")
	await frames(20)
	boar.hurt(999)
	await frames(75)
	await create_timer(1.0).timeout # твин переворота в реальном времени
	print("dead state=",boar.state," hp=",boar.hp," body_pos=",boar.body.position," body_rot=",boar.body.rotation)
	print("dead snout pos=",boar.snout.position," rot=",boar.snout.rotation)
	for i in 4:
		var foot:MeshInstance3D=boar.feet[i]
		var waabb:AABB=foot.global_transform*foot.get_aabb()
		print("dead foot",i," node_y=%.3f aabb_y=%.3f..%.3f"%[foot.global_position.y,waabb.position.y,waabb.position.y+waabb.size.y])
	var head_aabb:AABB=boar.snout.global_transform*boar.snout.get_aabb()
	print("dead head aabb y=%.3f..%.3f center=%s"%[head_aabb.position.y,head_aabb.position.y+head_aabb.size.y,head_aabb.get_center()])
	var body_aabb:AABB=boar.body.global_transform*boar.body.get_aabb()
	print("dead body aabb y=%.3f..%.3f"%[body_aabb.position.y,body_aabb.position.y+body_aabb.size.y])
	await shot("dead-side",Vector3(3.3,1.2,0.2),Vector3(0.3,0.45,0.1))
	await shot("dead-top",Vector3(0.4,4.2,0.9),Vector3(0.3,0.3,0.1))
	await shot("dead-head",Vector3(1.9,0.95,1.5),Vector3(0.3,0.45,0.45))
	# лут на E и резание трупа: условия Climber/Melee не сломаны
	check(boar.hp<=0 and boar.blood_kind=="red","loot/cut conditions hp<=0 blood_kind=red")
	check(boar.muzzle.disabled,"muzzle collider disabled on death")
	var mesh_count:int=0
	var stack:Array=[boar]
	while not stack.is_empty():
		var n:Node=stack.pop_back()
		if n is MeshInstance3D:mesh_count+=1
		for c in n.get_children():stack.append(c)
	print("mesh instances under boar=",mesh_count)
	check(mesh_count>=6,"corpse meshes for scars (body+head+4 legs) =%d"%mesh_count)
	# главный инвариант: голова никуда не отходила ни в одном состоянии
	print("MAX head deviation: pos=%.4f rot=%s body_pitch_range=%.3f..%.3f"%[max_dev_pos,max_dev_rot,body_pitch_min,body_pitch_max])
	check(max_dev_pos<0.001,"head position never moves, max dev %.4f"%max_dev_pos)
	check(max_dev_rot.x<0.001 and max_dev_rot.y<0.001 and max_dev_rot.z<0.001,"head rotation never moves, max dev %s"%str(max_dev_rot))
	print("FAILURES=",failures)
	quit(1 if failures>0 else 0)
