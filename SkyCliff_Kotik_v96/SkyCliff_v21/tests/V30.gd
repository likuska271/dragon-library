extends SceneTree
var failed=0
func check(c,label):
	if not c:failed+=1
	print("OK " if c else "FAIL ",label)
func frames(n):
	for i in n:await physics_frame
func _initialize():call_deferred("go")
func go():
	var world=load("res://world/Mountain.tscn").instantiate()
	root.add_child(world)
	var p=world.get_node("Climber")
	p.override_input=true
	await frames(30)
	var editor=world.get_node("EditorUI")
	var bag=world.bag_ui
	# ось кисти: измеренная, не 244.7; штрих по оси зеркалится сам в себя
	editor.state.gender=1;editor.apply_all()
	print("axis y96=",editor.face_axis_x(96)," y287=",editor.face_axis_x(287)," y479=",editor.face_axis_x(479))
	check(editor.face_axis_x(287)>200.0 and editor.face_axis_x(287)<220.0 and editor.face_axis_x(479)>218.0,"brush axis measured from face front")
	editor.marks_img.fill(Color(0,0,0,0))
	editor.asymmetric=false;editor.erase=false
	var ax=int(round(editor.face_axis_x(287.0)))
	editor.stroke_segment(Vector2(ax,287),Vector2(ax,287))
	check(editor.marks_img.get_pixel(ax,287).a>0,"center stroke painted")
	editor.marks_img.fill(Color(0,0,0,0))
	editor.stroke_segment(Vector2(ax-40,287),Vector2(ax-40,287))
	check(editor.marks_img.get_pixel(ax+40,287).a>0,"mirror symmetric around face axis")
	# костёр: дистанция и сидение без ожога
	bag.amount[5]=4;bag.amount[6]=8
	world.craft_time=0.6
	world.craft_campfire(p)
	await frames(20)
	check(p.crafting,"craft running")
	var pile=world.campfires[world.campfires.size()-1]
	var dist=p.global_position.distance_to(pile.global_position)
	print("pile dist=",dist)
	check(dist>0.75 and dist<0.9,"campfire at safe distance")
	var sk=p.model.get_node("Char/Skeleton3D")
	var hl=p.craft_hand_l
	var hr=p.craft_hand_r
	print("handL local=",sk.get_bone_global_pose(sk.find_bone("Hand.L")).origin," handR local=",sk.get_bone_global_pose(sk.find_bone("Hand.R")).origin," shoulderL=",sk.get_bone_global_pose(sk.find_bone("UpperArm.L")).origin," phase=",p.craft_phase," anim=",p.ap.current_animation)
	print("hands dist=",hl.distance_to(hr)," drill=",p.craft_drill.global_position if p.craft_drill else null," tip=",p.craft_tip)
	check(hl.distance_to(hr)<0.35,"hands together at drill")
	await frames(90)
	check(not p.crafting and p.sitting,"craft done, sitting by fire")
	var fire=world.campfires[world.campfires.size()-1]
	check(float(fire.get_meta("fuel"))>.9,"fire lit")
	p.hp=80.0;world.burning=0.0;world.burn_time=0.0
	for i in 180:world._process(1.0/60.0)
	print("hp sitting by fire 3s=",p.hp," burning=",world.burning)
	check(p.hp>80.0 and world.burning<=0.0,"sitting by fire: HP regen, no burn")
	# огонь горения по телу, не между ног одной точкой
	world.burning=3.0;p.hp=100.0
	world._process(1.0/60.0)
	check(world.burn_fx!=null and world.burn_fx.get_child_count()>=8,"burn fx distributed spots")
	var ys=[]
	for fx in world.burn_fx.get_children():ys.append(fx.position.y)
	print("burn fx heights=",ys)
	check(ys.min()<0.15 and ys.max()>0.6,"burn fx feet to towel")
	world.burning=0.0
	# смерть: падение, счётчик 5, исчезновение, возрождение
	bag.amount[5]=7
	var skills_before=world.get_node("Skills").value("toughness")
	p.hp=5.0
	p.shove(Vector3(1,0,0))
	# shove может не убить при высокой стойкости: добиваем напрямую
	if not p.dead:p.hp=0.0
	await frames(10)
	check(p.dead and p.hp==0.0,"0 HP = dead")
	await frames(80)
	print("death_t=",p.death_t," count label=",world.death_count.text," visible=",world.death_count.visible)
	check(world.death_count.visible and world.death_count.text in ["5","4"],"counter 5s on screen")
	var tr=0.0
	for n in p.model.get_children():
		if n is MeshInstance3D:tr=maxf(tr,n.transparency)
	await frames(150)
	var tr2=0.0
	var stack=[p.model]
	while not stack.is_empty():
		var n=stack.pop_back()
		if n is MeshInstance3D:tr2=maxf(tr2,n.transparency)
		for c in n.get_children():stack.append(c)
	print("transparency early=",tr," late=",tr2," death_t=",p.death_t)
	check(tr2>0.4,"character gradually disappears")
	check(p.dead,"still dead before counter ends")
	await frames(220)
	print("after respawn hp=",p.hp," dead=",p.dead," pos=",p.global_position," sticks=",bag.amount[5])
	check(not p.dead and p.hp==100.0,"respawn full HP after 5s counter")
	check(bag.amount[5]==7,"bag preserved after death")
	check(world.get_node("Skills").value("toughness")>=skills_before,"skills preserved after death")
	print("V30 FAILED=",failed)
	quit(1 if failed else 0)
