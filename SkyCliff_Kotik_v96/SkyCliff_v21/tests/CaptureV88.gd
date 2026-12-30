extends SceneTree
# v88: кролик в 3 раза больше, зайцы на полянке у деревни,
# прыжки/езда не сквозь деревья и корни исполинов.
var failures:int=0
func check(c:bool,l:String)->void:
	print("OK " if c else "FAIL ",l)
	if not c:failures+=1
func shot(name:String)->void:
	if DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("/tmp/v88")
	root.get_texture().get_image().save_png("/tmp/v88/"+name+".png")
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
	# зайцы на полянке: минимум трое рядом с деревней/спавном (0,54)
	var near_clearing:=0
	for r in rabbits:
		if Vector2(r.global_position.x,r.global_position.z).distance_to(Vector2(0,54))<30.0:near_clearing+=1
	check(near_clearing>=3,"rabbits on clearing near village n=%d"%near_clearing)
	var r0=rabbits[0]
	# размер x3: AABB модели ~5.7 м длиной, уши высоко
	var aabb:=AABB(); var first:=true
	for mi in r0.body.find_children("*","MeshInstance3D",true,false):
		var box:AABB=mi.global_transform*mi.get_aabb()
		aabb=box if first else aabb.merge(box); first=false
	check(aabb.size.y>3.4,"rabbit x3 height %.2f"%aabb.size.y)
	check(maxf(aabb.size.x,aabb.size.z)>4.2,"rabbit x3 length %.2f"%maxf(aabb.size.x,aabb.size.z))
	check(r0.rabbit_eyes.size()==2,"rabbit glowing eyes")
	# курочки Meshy, обычный размер
	var chicken=null
	for c in life.creatures:
		if c.kind=="chicken":chicken=c; break
	check(chicken!=null,"chicken present")
	if chicken:
		var ca:=AABB(); var cf:=true
		for mi in chicken.body.find_children("*","MeshInstance3D",true,false):
			var box2:AABB=mi.global_transform*mi.get_aabb()
			ca=box2 if cf else ca.merge(box2); cf=false
		check(ca.size.y>.45 and ca.size.y<1.05,"meshy chicken height %.2f"%ca.size.y)
	# трава оптимизирована: пучков заметно меньше, чем 828x37
	for i in 90:await physics_frame
	var grass_instances:=0
	for q in w.vale.meadow.pieces:
		for ob in w.vale.meadow.pieces[q].get_children():
			if ob is MultiMeshInstance3D and ob.multimesh.mesh==w.vale.flora.bank.meadow:
				grass_instances+=ob.multimesh.instance_count
	print("grass instances total=",grass_instances," patches=",w.vale.meadow.pieces.size())
	check(grass_instances>3000 and grass_instances<24000,"grass optimized instances=%d"%grass_instances)
	# сумка -> выпуск -> седло
	var bag=w.bag_ui
	hero.global_position=Vector3(10,w.vale.ground(10,62)+.15,62)
	hero.model.rotation.y=PI; hero.velocity=Vector3.ZERO
	bag.use_rabbit()
	var pet=life.nearest_rabbit(7.0,true)
	check(pet!=null,"released rabbit tamed")
	if pet==null:
		print("FAILURES ",failures); quit(failures); return
	hero.global_position=pet.global_position+Vector3(2.6,.15,0)
	check(life.try_ride_rabbit(),"mount starts")
	for i in 80:await physics_frame
	check(pet.mount_t<0.0 and life.ridden_rabbit==pet,"riding giant rabbit")
	check(absf(hero.global_position.y-pet.global_position.y-2.70)<.1,"hero seated high dy=%.2f"%(hero.global_position.y-pet.global_position.y))
	# руки тянутся к основанию ушей
	var cam=w.get_node("Camera")
	var fwd:=Vector3(sin(pet.rotation.y),0,cos(pet.rotation.y))
	var side_v:=Vector3(cos(pet.rotation.y),0,-sin(pet.rotation.y))
	cam.global_position=pet.global_position+side_v*13.0+fwd*7.0+Vector3.UP*4.6
	cam.look_at(pet.global_position+Vector3.UP*2.2)
	for i in 20:await physics_frame
	hero.balance._process_modification()
	var sk=hero.model.get_node("Char/Skeleton3D")
	for side in ["L","R"]:
		var hand:Vector3=sk.global_transform*sk.get_bone_global_pose(sk.find_bone("Hand."+side)).origin
		var sx:float=1.0 if side=="L" else -1.0
		var ear_base:Vector3=pet.global_transform*Vector3(sx*.28,2.95,1.45)
		print("hand ",side," to ear base d=%.2f"%hand.distance_to(ear_base))
	hero.set_process(false); w.set_process(false)
	await shot("rabbit-giant-ride")
	hero.set_process(true); w.set_process(true)
	# езда в ствол исполина: не сквозь дерево
	var gtrunk=w.vale.grove.trunks[10]
	var trunk_c:=Vector2(gtrunk.x,gtrunk.z)
	var approach:=Vector2(1,0)
	var start_p:=Vector3(gtrunk.x+approach.x*(gtrunk.y*1.25+16.0),0,gtrunk.z)
	start_p.y=pet.surface_top(start_p.x,start_p.z)
	pet.global_position=start_p; pet.state="idle"; pet.rotation.y=atan2(-approach.x,-approach.y)+PI
	# кролик смотрит на ствол (-x): rotation.y так, что facing=(sin,cos)=(-1,0)
	pet.rotation.y=atan2(-1.0,0.0)
	hero.yaw=pet.rotation.y-PI
	hero.drive=Vector3(0,0,-1)
	var min_d:=999.0
	for i in 170:
		await physics_frame
		min_d=minf(min_d,Vector2(pet.global_position.x,pet.global_position.z).distance_to(trunk_c))
	hero.drive=Vector3.ZERO
	for i in 40:await physics_frame
	var end_d:=Vector2(pet.global_position.x,pet.global_position.z).distance_to(trunk_c)
	check(min_d>=gtrunk.y*1.25+.6,"rabbit not inside giant trunk min_d=%.2f need>=%.2f"%[min_d,gtrunk.y*1.25+.6])
	check(end_d>=gtrunk.y*1.25+.6,"rabbit stopped before trunk end_d=%.2f"%end_d)
	# корень: прыжок на корень приземляется на верх, не внутрь
	var found:=false
	var seg_point:=Vector3.ZERO; var seg_top:=0.0
	for cell in w.vale.grove.segments:
		for item in w.vale.grove.segments[cell]:
			var mid:Vector2=item[0]+item[1]*.5
			var top:float=pet.surface_top(mid.x,mid.y)
			var gy:float=w.vale.ground(mid.x,mid.y)
			if top>gy+1.2 and top<gy+3.2 and mid.distance_to(trunk_c)>gtrunk.y*1.25+6.0:
				seg_point=Vector3(mid.x,top,mid.y); seg_top=top; found=true; break
		if found:break
	check(found,"found root top point")
	if found:
		var away_dir:=Vector3(1,0,0)
		var from_p:=seg_point+away_dir*7.0
		from_p.y=pet.surface_top(from_p.x,from_p.z)
		pet.global_position=from_p; pet.state="idle"
		pet.rotation.y=atan2(-1.0,0.0)
		hero.yaw=pet.rotation.y-PI
		pet.hop_to(seg_point,0.6,2.4)
		for i in 80:await physics_frame
		var dy:float=pet.global_position.y-seg_top
		var dxz:float=Vector2(pet.global_position.x,pet.global_position.z).distance_to(Vector2(seg_point.x,seg_point.z))
		check(dxz<2.6 and dy>-0.6,"landed on root top dxz=%.2f dy=%.2f"%[dxz,dy])
		cam.global_position=pet.global_position+Vector3(9,5,9)
		cam.look_at(pet.global_position+Vector3.UP*2.0)
		hero.set_process(false); w.set_process(false)
		await shot("rabbit-on-root")
		hero.set_process(true); w.set_process(true)
	# полянка рендер: зайцы у деревни
	hero.drive=Vector3.ZERO
	cam.global_position=Vector3(2,w.vale.ground(2,54)+4.5,50)
	cam.look_at(Vector3(16,w.vale.ground(16,68)+2.0,68))
	await shot("clearing-rabbits")
	print("FAILURES ",failures)
	quit(failures)
