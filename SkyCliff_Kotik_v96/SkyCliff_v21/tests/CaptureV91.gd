extends SceneTree
# v90: зайцев на карте нет совсем (только в сумке, тяжёлая модель),
# NPC разбросаны по местам и не сходятся в кучу, курочкам ножки
# шагают, кабан не картонный (ноги рысью/галопом), скачки сглажены.
var failures:int=0
func check(c:bool,l:String)->void:
	print("OK " if c else "FAIL ",l)
	if not c:failures+=1
func shot(name:String)->void:
	if DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("/tmp/v91")
	root.get_texture().get_image().save_png("/tmp/v91/"+name+".png")
	print("shot ",name)
func _initialize()->void:call_deferred("go")
func go()->void:
	var w=load("res://world/vale/Vale.tscn").instantiate()
	w.get_node("Vale").sight=1
	root.add_child(w)
	var hero=w.get_node("Climber")
	hero.override_input=true
	Engine.time_scale=4.0
	for i in 25:await physics_frame
	var life=w.life
	# зайцев на карте нет
	var rabbits:=0
	for c in life.creatures:
		if c.kind=="rabbit":rabbits+=1
	check(rabbits==0,"no rabbits on map n=%d"%rabbits)
	check(int(life.counts.get("rabbit",-1))==0,"rabbit count 0")
	# NPC: 14, разбросаны, на земле, маленький радиус прогулки
	var npcs:Array=[]
	for c in life.creatures:
		if c.kind=="npc":npcs.append(c)
	check(npcs.size()==14,"npc 14 n=%d"%npcs.size())
	var min_pair:=999.0
	var on_ground:=0
	for i in range(npcs.size()):
		var a=npcs[i]
		if a.global_position.y>0.5 and a.global_position.y<60.0:on_ground+=1
		check(a.wander_radius<=3.0,"npc %s wander_radius %.1f"%[a.name_text,a.wander_radius])
		for j in range(i+1,npcs.size()):
			var b=npcs[j]
			var d:float=Vector2(a.global_position.x-b.global_position.x,a.global_position.z-b.global_position.z).length()
			if d<min_pair:min_pair=d
	check(on_ground==14,"npc on ground n=%d"%on_ground)
	check(min_pair>8.0,"npc scattered min_pair=%.1f"%min_pair)
	# курочки: ножки отделены и шагают в противофазе
	var chickens:Array=[]
	for c in life.creatures:
		if c.kind=="chicken":chickens.append(c)
	check(chickens.size()==6,"chickens 6 n=%d"%chickens.size())
	var ch=chickens[0]
	check(ch.legs.size()==2,"chicken legs 2 n=%d"%ch.legs.size())
	hero.global_position=ch.global_position+Vector3(6,0,0)
	hero.global_position.y=w.vale.ground(hero.global_position.x,hero.global_position.z)+.15
	ch.state="wander"; ch.wait=99.0
	var leg_min:=[9.0,9.0]; var leg_max:=[-9.0,-9.0]
	for i in 90:
		await physics_frame
		ch.state="wander"; ch.wait=99.0
		for li in 2:
			var r:float=ch.legs[li].rotation.x
			leg_min[li]=minf(leg_min[li],r); leg_max[li]=maxf(leg_max[li],r)
	check(leg_max[0]-leg_min[0]>.7,"chicken leg0 steps range=%.2f"%(leg_max[0]-leg_min[0]))
	check(leg_max[1]-leg_min[1]>.7,"chicken leg1 steps range=%.2f"%(leg_max[1]-leg_min[1]))
	# кабан: 4 ноги с мешами, рысь и галоп
	var boars:Array=[]
	for f in w.forest.foes:
		if f.get("feet")!=null and f.get("charge_dir")!=null:boars.append(f)
	check(boars.size()>=6,"boars n=%d"%boars.size())
	var boar=boars[0]
	check(boar.feet.size()==4,"boar feet 4")
	var feet_meshes:=0
	for foot in boar.feet:
		feet_meshes+=foot.find_children("*","MeshInstance3D",true,false).size()
	check(feet_meshes>=4,"boar leg meshes n=%d"%feet_meshes)
	hero.global_position=boar.global_position+Vector3(30,0,0)
	hero.global_position.y=w.vale.ground(hero.global_position.x,hero.global_position.z)+.15
	boar.state="chase"; boar.speed=3.0
	var trot_range:=0.0
	var prev:float=boar.feet[0].rotation.x
	for i in 60:
		await physics_frame
		boar.state="chase"; boar.speed=3.0
		trot_range=maxf(trot_range,absf(boar.feet[0].rotation.x-prev))
		prev=boar.feet[0].rotation.x
	check(absf(boar.feet[0].rotation.x)+absf(boar.feet[2].rotation.x)>.05 or trot_range>.01,"boar legs trot move")
	# тяжёлый кролик из сумки: модель, анимации, глаза, скачки сглажены
	var bag=w.bag_ui
	check(bag.amount[7]>=1,"bag rabbit x%d"%bag.amount[7])
	hero.global_position=Vector3(0,w.vale.ground(0,54)+.15,54)
	for i in 10:await physics_frame
	bag.use_rabbit()
	var pet=life.nearest_rabbit(9.0,true)
	check(pet!=null,"bag rabbit released")
	if pet:
		check(pet.rabbit_ap!=null and pet.rabbit_ap.has_animation("horse_Jump_Canter"),"light rabbit jump anim")
		var tris:=0
		for mi in pet.body.find_children("*","MeshInstance3D",true,false):
			if mi.mesh:
				for si in mi.mesh.get_surface_count():
					var arr=mi.mesh.surface_get_arrays(si)
					tris+=(arr[Mesh.ARRAY_INDEX].size() if arr[Mesh.ARRAY_INDEX] else arr[Mesh.ARRAY_VERTEX].size())/3
		check(tris>10000 and tris<30000,"light rabbit tris=%d"%tris)
		check(pet.rabbit_eyes.size()==2,"rabbit glowing eyes 2")
		# сквозь кролика не ходим: герой внутри круга выталкивается
		hero.global_position=pet.global_position+Vector3(.3,0,0)
		hero.collide_monsters()
		var push_d:float=Vector2(hero.global_position.x-pet.global_position.x,hero.global_position.z-pet.global_position.z).length()
		check(push_d>1.7,"hero pushed out of rabbit d=%.2f"%push_d)
		# H оставаться: кролик не идёт следом
		check(life.toggle_rabbit_stay() and pet.stay,"rabbit stay on")
		var stay_pos:Vector3=pet.global_position
		hero.global_position=pet.global_position+Vector3(25,0,0)
		hero.global_position.y=w.vale.ground(hero.global_position.x,hero.global_position.z)+.15
		for i in 90:await physics_frame
		check(pet.global_position.distance_to(stay_pos)<.6,"rabbit stays put d=%.2f"%pet.global_position.distance_to(stay_pos))
		check(life.toggle_rabbit_stay() and not pet.stay,"rabbit stay off")
		hero.global_position=pet.global_position+Vector3(3,0,0)
		hero.global_position.y=w.vale.ground(hero.global_position.x,hero.global_position.z)+.15
		for i in 10:await physics_frame
		check(life.try_ride_rabbit(),"mount light rabbit")
		Engine.time_scale=1.0
		# ходьба без Shift: идёт шагом, не скачет
		hero.drive=Vector3(0,0,-1); hero.fast=false
		var walk_start:Vector3=pet.global_position
		var walk_max_y:=0.0
		for i in 180:
			await physics_frame
			walk_max_y=maxf(walk_max_y,pet.global_position.y-w.vale.ground(pet.global_position.x,pet.global_position.z))
		var walked:float=pet.global_position.distance_to(walk_start)
		check(walked>3.0 and walked<10.0,"rabbit walks dist=%.2f"%walked)
		check(walk_max_y<.8,"rabbit walk no hops max_y=%.2f"%walk_max_y)
		# Shift — скакать
		hero.fast=true
		var start:Vector3=pet.global_position
		var max_step:=0.0
		var last:Vector3=pet.global_position
		for i in 240:
			await physics_frame
			max_step=maxf(max_step,pet.global_position.distance_to(last))
			last=pet.global_position
		var rode:float=pet.global_position.distance_to(start)
		check(rode>9.0,"ridden hops dist=%.2f"%rode)
		check(max_step<1.2,"hops smooth max_step=%.2f"%max_step)
		hero.drive=Vector3.ZERO; hero.fast=false
		check(life.try_ride_rabbit(),"dismount")
	# ветка — пол: можно прыгать, не бежит нонстоп; склон не скользит
	check(hero.floor_stop_on_slope and hero.floor_constant_speed,"slope physics stop/constant")
	check(hero.floor_snap_length>=.35,"slope snap %.2f"%hero.floor_snap_length)
	hero.on_branch=true
	hero.velocity=Vector3.ZERO
	hero.jump_buf=.2
	var branch_y:float=hero.global_position.y
	var jumped:=false
	for i in 40:
		await physics_frame
		hero.on_branch=true
		if hero.velocity.y>3.0 or hero.global_position.y>branch_y+.4:jumped=true
	check(jumped,"jump from branch")
	hero.on_branch=false
	# рендеры: деревня без зайцев/NPC по местам, курочка, кабан
	var cam=w.get_node("Camera")
	w.set_process(false); hero.set_process(false)
	hero.global_position=Vector3(0,w.vale.ground(0,54)+.15,54)
	cam.global_position=Vector3(-6,w.vale.ground(-6,44)+7.0,42)
	cam.look_at(Vector3(16,w.vale.ground(16,68)+2.0,68))
	await shot("village-no-rabbits")
	hero.global_position=ch.global_position+Vector3(3,0,3)
	cam.global_position=ch.global_position+Vector3(2.2,1.4,2.6)
	cam.look_at(ch.global_position+Vector3.UP*.35)
	await shot("chicken-legs")
	cam.global_position=boar.global_position+Vector3(3.4,1.8,3.4)
	cam.look_at(boar.global_position+Vector3.UP*.6)
	await shot("boar-legs")
	print("FAILURES ",failures)
	quit(failures)
