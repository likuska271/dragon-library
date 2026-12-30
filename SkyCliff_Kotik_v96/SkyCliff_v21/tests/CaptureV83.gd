extends SceneTree
var failures:int=0
func check(c:bool,l:String)->void:
	print("OK " if c else "FAIL ",l)
	if not c:failures+=1
func shot(n:String)->void:
	for i in 8:await physics_frame
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("/tmp/v83")
	root.get_texture().get_image().save_png("/tmp/v83/"+n+".png")
	print("shot ",n)
func face(hero,target:Vector3)->void:
	var d:Vector3=target-hero.global_position; d.y=0.0
	hero.yaw=atan2(-d.x,-d.z)
func _initialize()->void:call_deferred("go")
func go()->void:
	Engine.time_scale=2.2 # программный рендер медленный: симуляция быстрее
	var w=load("res://world/vale/Vale.tscn").instantiate()
	w.get_node("Vale").sight=2 # программный рендер: быстрее, в игре 15
	root.add_child(w)
	var hero=w.get_node("Climber")
	hero.override_input=true
	for i in 16:await physics_frame
	var life=w.life
	var counts:Dictionary=life.counts
	print("counts ",counts," foes ",w.forest.foes.size())
	check(hero.is_on_floor(),"hero on vale ground")
	# количества по списку
	var boars:=0; var ents:=0; var skels:=0
	for foe in w.forest.foes:
		var path:String=foe.get_script().resource_path
		if path.ends_with("Boar.gd"):boars+=1
		elif path.ends_with("Ent.gd"):ents+=1
		elif path.ends_with("Skeleton.gd"):skels+=1
	check(boars==6,"boars 6 got %d"%boars)
	check(ents==3,"ents 3 got %d"%ents)
	check(skels==9,"skeletons 9 got %d"%skels)
	check(int(counts.get("sheep",0))==6,"sheep 6")
	check(int(counts.get("chicken",0))==6,"chickens 6")
	check(int(counts.get("deer",0))==6,"deer 6")
	check(int(counts.get("wolf",0))==6,"wolves 6")
	check(int(counts.get("bear",0))==3,"bears 3")
	check(int(counts.get("vetkohvat",0))==20,"vetkohvaty 20 got %s"%counts.get("vetkohvat",0))
	check(int(counts.get("vetkohvat_leaf",0))==10 and int(counts.get("vetkohvat_spined",0))==10,"vetkohvaty 10+10")
	check(int(counts.get("flyer",0))==8,"flyers 8")
	check(int(counts.get("sprite",0))==12,"mushroom sprites 12 got %s"%counts.get("sprite",0))
	check(int(counts.get("glow_mushroom",0))==11,"glow mushrooms 11 got %s"%counts.get("glow_mushroom",0))
	check(int(counts.get("fish",0))==112,"fish 112")
	check(int(counts.get("npc",0))==14,"npc 14 got %s"%counts.get("npc",0))
	check(int(counts.get("moth",0))==12 and int(counts.get("spirit",0))==2 and int(counts.get("golem",0))==2,"cave magic moths/spirits/golems")
	check(w.vale.rider!=null,"dragon 1 present")
	check(w.dropped.is_empty(),"no sticks/stones scattered")
	# --- поведение веткохватов: прыжок между деревьями ---
	var vets:Array=[]
	var flyers:Array=[]
	for c in life.creatures:
		if c.kind=="vetkohvat":vets.append(c)
		elif c.kind=="flyer":flyers.append(c)
	var vet=vets[0]
	w.teleport_to(Vector3(0,0,54),"")
	vet.cool=99.0; vet.wait=0.0; vet.state="idle"
	var vet_start:Vector3=vet.global_position
	var saw_leap:=false
	for i in 240:
		await physics_frame
		if vet.state=="leap":saw_leap=true
		if saw_leap and vet.state=="idle":break
	check(saw_leap,"vetkohvat leaps between trees")
	check(vet.global_position.distance_to(vet_start)>3.0,"vetkohvat landed on another perch")
	# --- налёт веткохвата на героя ---
	hero.hp=100.0
	w.teleport_to(Vector3(-24,0,44),"") # под деревом у деревни
	vet.global_position=vet.perches[vet.perch_i]
	vet.state="idle"; vet.cool=0.0; vet.wait=99.0; vet.aggro_t=5.0
	var saw_dive:=false
	for i in 400:
		await physics_frame
		for v in vets:
			if v.state=="dive":saw_dive=true
		if hero.hp<100.0:break
	check(saw_dive,"vetkohvat dives at hero")
	check(hero.hp<100.0,"vetkohvat hit hero hp=%s"%hero.hp)
	# --- приручение палкой ---
	hero.hp=100.0
	w.bag_ui.amount[5]=1
	var sheep=null
	for c in life.creatures:
		if c.kind=="sheep":sheep=c; break
	w.teleport_to(sheep.global_position+Vector3(1.5,0,0),"")
	for i in 10:await physics_frame
	life.try_tame()
	var tamed_any:bool=sheep.tamed or life.tamed_boars.size()>0
	for c in life.creatures:
		if c.tamed:tamed_any=true
	check(tamed_any,"taming with stick works")
	# --- дух пещеры лечит ---
	hero.hp=50.0
	var spirit=life.spirits[0]
	hero.set_physics_process(false)
	hero.global_position=spirit.global_position+Vector3(1.5,-1.2,1.5)
	for i in 40:await physics_frame
	check(hero.hp>50.0,"cave spirit heals hp=%s"%hero.hp)
	hero.set_physics_process(true)
	# --- налёт стража острова ---
	hero.hp=100.0; hero.hit_cd=0.0
	var flyer=flyers[0]
	var isle_c:Vector3=w.vale.isles.center(0)
	hero.set_physics_process(false)
	hero.global_position=Vector3(isle_c.x,w.vale.isles.top(0,isle_c),isle_c.z)
	hero.reset_physics_interpolation()
	flyer.state="circle"; flyer.clock=3.0; flyer.cool=0.0; flyer.wait=99.0
	flyer.global_position=isle_c+Vector3(30,16,0)
	var saw_fly_dive:=false
	for i in 400:
		await physics_frame
		if i%80==0:print("flyer state ",flyer.state," pos ",flyer.global_position," hero ",hero.global_position)
		if flyer.state=="dive":saw_fly_dive=true
		if hero.hp<100.0:break
	check(saw_fly_dive,"island flyer dives")
	check(hero.hp<100.0,"flyer hit hero hp=%s"%hero.hp)
	hero.hp=100.0
	print("FAILURES ",failures)
	quit(failures)
