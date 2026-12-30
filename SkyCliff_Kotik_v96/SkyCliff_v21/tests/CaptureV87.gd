extends SceneTree
# v87: большие кролики — быстрые прыжки, седло/запрыгивание, уши
# раздвинуты, герой держится за основание ушей, кролик в сумке.
var failures:int=0
func check(c:bool,l:String)->void:
	print("OK " if c else "FAIL ",l)
	if not c:failures+=1
func shot(name:String)->void:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("/tmp/v87")
	root.get_texture().get_image().save_png("/tmp/v87/"+name+".png")
	print("shot ",name)
func _initialize()->void:call_deferred("go")
func go()->void:
	var w=load("res://world/vale/Vale.tscn").instantiate()
	w.get_node("Vale").sight=1
	root.add_child(w)
	var hero=w.get_node("Climber")
	hero.override_input=true
	Engine.time_scale=4.0
	for i in 20:await physics_frame
	var life=w.life
	var rabbits:Array=[]
	for c in life.creatures:
		if c.kind=="rabbit":rabbits.append(c)
	check(rabbits.size()==6,"rabbits 6 count=%d"%rabbits.size())
	var r=rabbits[0]
	check(r.body.find_children("*","MeshInstance3D",true,false).size()>=3,"rabbit glb model")
	check(r.rabbit_ap!=null and r.rabbit_ap.has_animation("horse_Jump_Canter"),"rabbit glb jump anim")
	check(r.rabbit_eyes.size()==2,"rabbit glowing eyes")
	# цветы как в паке + домов школы/мастерских нет
	check(life.flower_rigs.size()>40,"flower rigs %d"%life.flower_rigs.size())
	var flower_kinds:={}
	for rig in life.flower_rigs:flower_kinds[rig.kind]=int(flower_kinds.get(rig.kind,0))+1
	check(flower_kinds.size()==6,"flower kinds 6 %s"%str(flower_kinds))
	var dandelion=null
	for rig in life.flower_rigs:
		if rig.kind==5:dandelion=rig; break
	check(dandelion!=null and dandelion.motes.size()==3,"dandelion motes")
	var house_labels:=0
	for n in life.find_children("*","Label3D",true,false):
		if n.text in ["Школа магии · свет","Кузница"]:house_labels+=1
	check(house_labels==0,"no school/workshop houses labels=%d"%house_labels)
	check(life.orbs.is_empty(),"no school orbs")
	var npc=null
	for c in life.creatures:
		if c.kind=="npc":npc=c; break
	check(npc!=null and npc.npc_ap!=null,"npc animation player")
	if npc:
		npc.state="wander"; npc.wait=9.0
		npc.wander=npc.global_position+Vector3(6,0,0)
		hero.global_position=npc.global_position+Vector3(30,0,30)
		for i in 12:await physics_frame
		check(npc.npc_ap.current_animation=="Walk","npc walk anim not sliding %s"%npc.npc_ap.current_animation)
	# курицы обычные, не гигантские; удар снимает HP
	var chicken=null
	for c in life.creatures:
		if c.kind=="chicken":chicken=c; break
	check(chicken!=null,"chicken present")
	if chicken:
		var aabb:=AABB()
		var first:=true
		for mi in chicken.body.find_children("*","MeshInstance3D",true,false):
			var box:AABB=mi.global_transform*mi.get_aabb()
			aabb=box if first else aabb.merge(box)
			first=false
		check(aabb.size.y<1.0,"chicken normal height %.2f"%aabb.size.y)
		var hp0:int=chicken.hp
		hero.global_position=chicken.global_position+Vector3(0,.15,1.2)
		hero.model.rotation.y=PI
		hero.melee.begin()
		hero.melee.contact(hero,chicken.global_position+Vector3(-.5,.5,0),chicken.global_position+Vector3(.5,.5,0),.07,false)
		check(chicken.hp<hp0,"hit removes HP %d->%d"%[hp0,chicken.hp])
	# быстрый прыжок дикого кролика
	var start:Vector3=r.global_position
	r.wait=0.0
	hero.global_position=r.global_position+Vector3(3.5,0.2,0)
	var saw_hop:=false
	var max_y:=0.0
	for i in 90:
		await physics_frame
		if r.state=="hop":saw_hop=true
		max_y=maxf(max_y,r.global_position.y-start.y)
	check(saw_hop,"wild rabbit hops")
	check(r.global_position.distance_to(start)>3.0,"rabbit hop distance %.2f"%r.global_position.distance_to(start))
	check(max_y>.55,"rabbit hop arc height %.2f"%max_y)
	# сумка: кролик для теста x1
	var bag=w.bag_ui
	check(bag.amount[7]>=1,"bag rabbit x%d"%bag.amount[7])
	check(bag.icons[7].visible,"bag rabbit icon visible")
	# выпуск из сумки: расширяется приручённым рядом
	hero.global_position=Vector3(10,w.vale.ground(10,62)+.15,62)
	hero.model.rotation.y=PI
	hero.velocity=Vector3.ZERO
	var before:int=bag.amount[7]
	bag.use_rabbit()
	check(bag.amount[7]==before-1,"bag rabbit used")
	var pet=life.nearest_rabbit(5.0,true)
	check(pet!=null,"released rabbit tamed near hero")
	if pet==null:
		print("FAILURES ",failures); quit(failures); return
	# запрыгивание в седло
	hero.global_position=pet.global_position+Vector3(1.6,.15,0)
	check(life.try_ride_rabbit(),"mount starts")
	check(pet.mount_t>=0.0,"mount arc running")
	var mount_max:=0.0
	for i in 70:
		await physics_frame
		mount_max=maxf(mount_max,hero.global_position.y-pet.global_position.y)
	check(pet.mount_t<0.0,"mount finished")
	check(mount_max>1.35,"mount arc over saddle h=%.2f"%mount_max)
	check(life.ridden_rabbit==pet and pet.ridden,"riding rabbit")
	check(absf(hero.global_position.y-pet.global_position.y-.84)<.08,"hero seated in saddle dy=%.2f"%(hero.global_position.y-pet.global_position.y))
	for i in 20:await physics_frame
	# руки у основания ушей (камеру к герою: скелет вне кадра не обрабатывается)
	var cam0=w.get_node("Camera")
	cam0.global_position=pet.global_position+Vector3(3.5,2.0,3.5)
	cam0.look_at(pet.global_position+Vector3.UP*1.0)
	for i in 30:await physics_frame
	hero.balance._process_modification() # скелет вне кадра камеры теста не обновляется сам
	var sk=hero.model.get_node("Char/Skeleton3D")
	for side in ["L","R"]:
		var hand:Vector3=sk.global_transform*sk.get_bone_global_pose(sk.find_bone("Hand."+side)).origin
		var sx:float=1.0 if side=="L" else -1.0
		var ear_base:Vector3=pet.global_transform*Vector3(sx*.11,1.12,.58)
		check(hand.distance_to(ear_base)<.42,"hand %s holds ear base d=%.2f"%[side,hand.distance_to(ear_base)])
	# езда: WASD через drive, быстрые прыжки вперёд
	hero.drive=Vector3(0,0,-1)
	hero.yaw=pet.rotation.y-PI
	var ride_start:Vector3=pet.global_position
	for i in 90:await physics_frame
	var rode:float=pet.global_position.distance_to(ride_start)
	check(rode>9.0,"ridden rabbit fast hops dist=%.2f in 3s"%rode)
	hero.drive=Vector3.ZERO
	for i in 40:await physics_frame
	# рендер: герой в седле крупно сбоку-спереди
	var cam=w.get_node("Camera")
	hero.set_process(false)
	var fwd:=Vector3(sin(pet.rotation.y),0,cos(pet.rotation.y))
	var side_v:=Vector3(cos(pet.rotation.y),0,-sin(pet.rotation.y))
	cam.global_position=pet.global_position+side_v*5.2+fwd*3.2+Vector3.UP*2.2
	cam.look_at(pet.global_position+Vector3.UP*1.05)
	await shot("rabbit-ride")
	# цветы рядом: ряд всех 6 видов у деревни
	cam.global_position=Vector3(0,w.vale.ground(0,46)+2.2,39.5)
	cam.look_at(Vector3(0,w.vale.ground(0,46)+.9,46))
	await shot("flowers-row")
	cam.global_position=Vector3(7.5,w.vale.ground(7.5,46)+1.5,43.2)
	cam.look_at(Vector3(7.5,w.vale.ground(7.5,46)+1.1,46))
	await shot("dandelion-close")
	# слезть и уменьшить в сумку (G)
	check(life.try_ride_rabbit(),"dismount")
	check(life.ridden_rabbit==null and hero.rabbit_ride==null,"dismounted clean")
	hero.global_position=pet.global_position+Vector3(1.5,.15,0)
	var bag_before:int=bag.amount[7]
	check(life.shrink_rabbit(),"shrink rabbit")
	check(bag.amount[7]==bag_before+1 and not pet.visible,"shrunk rabbit in bag")
	# лес: коллизия ствола исполина, лазанье, мобы только на ветвях
	var gtrunk=w.vale.grove.trunks[10]
	hero.global_position=Vector3(gtrunk.x,w.vale.ground(gtrunk.x,gtrunk.z)+.2,gtrunk.z)
	for i in 6:await physics_frame
	var td:=Vector2(hero.global_position.x-gtrunk.x,hero.global_position.z-gtrunk.z).length()
	check(td>=gtrunk.y+.2,"grove trunk collision d=%.2f r=%.2f"%[td,gtrunk.y])
	check(not w.hero_on_branches(),"ground hero not on branches")
	var vk=null
	for c in life.creatures:
		if c.kind=="vetkohvat":vk=c; break
	if vk:
		vk.state="idle"; vk.cool=0.0; vk.wait=9.0; vk.aggro_t=0.0
		vk.global_position=hero.global_position+Vector3(8,20,0)
		for i in 20:await physics_frame
		check(vk.state=="idle","vetkohvat ignores ground hero state=%s"%vk.state)
	check(w.start_tree_climb(),"tree climb grab")
	hero.drive=Vector3(0,0,-1)
	var climb_y0:float=hero.global_position.y
	for i in 40:await physics_frame
	hero.drive=Vector3.ZERO
	check(hero.global_position.y>climb_y0+1.5,"tree climb up %.1f->%.1f"%[climb_y0,hero.global_position.y])
	check(w.hero_on_branches(),"climbing hero on branches")
	if vk:
		vk.state="idle"; vk.cool=0.0; vk.wait=9.0
		vk.global_position=hero.global_position+Vector3(8,6,0)
		for i in 20:await physics_frame
		check(vk.state in ["aim","dive"],"vetkohvat attacks on branches state=%s"%vk.state)
		vk.state="idle"; vk.cool=99.0
	w.end_tree_climb(true)
	print("FAILURES ",failures)
	quit(failures)
