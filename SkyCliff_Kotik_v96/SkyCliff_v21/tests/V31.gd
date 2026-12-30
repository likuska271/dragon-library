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
	var sk=world.get_node("Skills")
	# ловкость есть в свитке, шрифты древние с кириллицей
	var ids=[]
	for d in sk.DEFS:ids.append(d[0])
	check("agility" in ids,"agility in skills defs")
	check(sk.FONT_TITLE.has_char(0x041B) and sk.FONT_TEXT.has_char(0x044F),"fonts have cyrillic")
	# шанс: 0 при 0, выше при 100, остаётся маленьким
	sk.values["agility"]=0.0
	check(p.dodge_chance()==0.0,"dodge chance 0 at agility 0")
	sk.values["agility"]=5.0
	var c5=p.dodge_chance()
	sk.values["agility"]=100.0
	var c100=p.dodge_chance()
	print("chance 5=",c5," 100=",c100)
	check(c5>0.0 and c5<0.02,"chance tiny at start 5")
	check(c100>c5 and c100<=0.15,"chance higher at 100, still small")
	# уворот: без урона, анимация отскока, +0.1 ловкости, всплывает текст
	sk.values["agility"]=50.0
	p.hp=100.0;p.hit_cd=0.0;p.dodge_roll=0.0
	var pos0=p.global_position
	p.shove(Vector3(1,0,0))
	check(p.hp==100.0,"dodge: no damage")
	check(p.dodge_t>0.0,"dodge: animation timer running")
	check(sk.values["agility"]>=50.1,"dodge: agility +0.1")
	check(sk.announce_label.text=="Увернулся!","dodge: announce text")
	await frames(15)
	var moved=p.global_position.distance_to(pos0)
	print("dodge moved=",moved," dir=",p.dodge_dir)
	check(moved>0.5,"dodge: actually leapt aside")
	await frames(30)
	check(p.dodge_t==0.0,"dodge: finished")
	# обычный удар без уворота как раньше
	p.hp=100.0;p.hit_cd=0.0;p.dodge_roll=0.99
	var tough0=sk.values["toughness"]
	p.shove(Vector3(1,0,0))
	print("hp after normal hit=",p.hp)
	check(p.hp<100.0 and p.hp>75.0,"normal hit: damage as before")
	check(p.dodge_t==0.0 and p.stagger>0.0,"normal hit: stagger, no dodge")
	p.dodge_roll=-1.0
	# костёр: меч рядом на земле, не в руках; встал — обратно в руку
	p.weapon_taken=true;p.weapon_equipped=true;p.bag_ground=false;p.sync_weapon()
	p.hp=100.0;p.sitting=false
	world.craft_time=0.6
	world.craft_campfire(p)
	await frames(20)
	check(p.crafting and p.bag_ground and p.ground_weapon.visible and not p.held_weapon.visible,"craft: sword on ground beside")
	await frames(90)
	check(not p.crafting and p.sitting and p.bag_ground,"craft done: sitting, sword still beside")
	p.toggle_sit()
	await frames(5)
	check(not p.bag_ground and p.held_weapon.visible,"stand up: sword back in hand")
	# кисть тело: зеркало шеи/груди/плеч не одной осью
	var editor=world.get_node("EditorUI")
	editor.marks_img.fill(Color(0,0,0,0));editor.asymmetric=false;editor.erase=false
	editor.stroke_segment(Vector2(170,430),Vector2(170,430))
	var found=false
	for y in range(400,470):
		for x in range(240,340):
			if editor.marks_img.get_pixel(x,y).a>0:found=true
	check(found,"brush body mirror painted opposite side")
	print("V31 FAILED=",failed)
	quit(1 if failed else 0)
