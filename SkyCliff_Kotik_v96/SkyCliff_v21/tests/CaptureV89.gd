extends SceneTree
# v89: зайцы убраны с полянки (все на дальнем лугу), камни/палки
# накиданы по долине и подбираются, чит-лист F1, /item спавн в рюкзак.
var failures:int=0
func check(c:bool,l:String)->void:
	print("OK " if c else "FAIL ",l)
	if not c:failures+=1
func shot(name:String)->void:
	if DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("/tmp/v89")
	root.get_texture().get_image().save_png("/tmp/v89/"+name+".png")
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
	# зайцы: 6, ни одного на полянке у деревни/спавна, все у луга (30,80)
	var rabbits:Array=[]
	for c in life.creatures:
		if c.kind=="rabbit":rabbits.append(c)
	check(rabbits.size()==6,"rabbits 6 count=%d"%rabbits.size())
	var near_clearing:=0
	var near_meadow:=0
	for r in rabbits:
		var xz:=Vector2(r.global_position.x,r.global_position.z)
		if xz.distance_to(Vector2(16,68))<16.0 or xz.distance_to(Vector2(0,54))<24.0:near_clearing+=1
		if xz.distance_to(Vector2(30,80))<22.0:near_meadow+=1
	check(near_clearing==0,"no rabbits on clearing n=%d"%near_clearing)
	check(near_meadow==6,"all rabbits on far meadow n=%d"%near_meadow)
	# камни/палки накиданы, с домом респауна
	var stones:=0; var sticks:=0; var homes:=0
	for d in w.dropped:
		if d.id=="stone":stones+=1
		if d.id=="stick":sticks+=1
		if d.get("home")!=null:homes+=1
	check(stones>=30,"stones scattered n=%d"%stones)
	check(sticks>=24,"sticks scattered n=%d"%sticks)
	check(homes>=stones+sticks-2,"resources have respawn home n=%d"%homes)
	# подбор камня в рюкзак через collect (как E)
	var bag=w.bag_ui
	var before_stone:int=bag.amount[6]
	var stone_drop=null
	for d in w.dropped:
		if d.id=="stone":stone_drop=d; break
	w.collect(stone_drop)
	check(bag.amount[6]==before_stone+1,"collect stone into bag %d->%d"%[before_stone,bag.amount[6]])
	check(w.resource_respawns.size()>=1,"stone respawn queued")
	# чит-лист существует, открывается/закрывается
	var sheet=w.get_node_or_null("CheatSheet")
	check(sheet!=null,"cheat sheet node")
	if sheet:
		sheet.toggle(true)
		check(sheet.panel.visible,"cheat sheet opens")
	# спавн любого предмета в рюкзак: add_item по всем id + алиасы
	var before:Array=bag.amount.duplicate()
	check(bag.add_item("apple",3) and bag.amount[0]==before[0]+3,"spawn apple x3")
	check(bag.add_item("мясо",2) and bag.amount[1]==before[1]+2,"spawn meat alias")
	check(bag.add_item("weapon",1) and hero.weapon_taken,"spawn weapon")
	check(bag.add_item("pants",1) and not hero.trousers,"spawn pants in bag")
	check(bag.add_item("tusk",4) and bag.amount[4]==before[4]+4,"spawn tusk x4")
	check(bag.add_item("палка",5) and bag.amount[5]==before[5]+5,"spawn stick alias x5")
	check(bag.add_item("камень",10) and bag.amount[6]==before[6]+10,"spawn stone alias x10")
	check(bag.add_item("rabbit",1) and bag.amount[7]==before[7]+1,"spawn rabbit")
	check(not bag.add_item("дракон",1),"unknown item rejected")
	# чат-читы /item и /help
	var chat=w.get_node_or_null("ChatUI")
	check(chat!=null,"chat node")
	if chat:
		var b6:int=bag.amount[6]
		chat.run_cheat("/item stone 7")
		check(bag.amount[6]==b6+7,"chat /item stone 7")
		chat.run_cheat("/give палка 2")
		check(bag.amount[5]==before[5]+5+2,"chat /give stick alias")
		if sheet:sheet.toggle(false)
		chat.run_cheat("/help")
		check(sheet!=null and sheet.panel.visible,"chat /help opens cheat sheet")
	# рендеры: полянка без зайцев, с камнями/палками; чит-лист
	var cam=w.get_node("Camera")
	hero.global_position=Vector3(0,w.vale.ground(0,54)+.15,54)
	for i in 10:await physics_frame
	w.vale.meadow.update(w.vale,0.0,true)
	if sheet:sheet.toggle(false)
	w.set_process(false); hero.set_process(false)
	cam.global_position=Vector3(-2,w.vale.ground(-2,50)+5.0,48)
	cam.look_at(Vector3(16,w.vale.ground(16,68)+2.2,68))
	await shot("clearing-no-rabbits")
	if sheet:sheet.toggle(true)
	await shot("cheat-sheet")
	print("FAILURES ",failures)
	quit(failures)
