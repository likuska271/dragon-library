extends SceneTree
var failures:int=0
func check(c:bool,l:String)->void:
	print("OK " if c else "FAIL ",l)
	if not c:failures+=1
func _initialize()->void:call_deferred("go")
func go()->void:
	var w=load("res://world/vale/Vale.tscn").instantiate()
	w.get_node("Vale").sight=2
	root.add_child(w)
	var hero=w.get_node("Climber")
	hero.override_input=true
	for i in 16:await physics_frame
	check(w.teleport_menu!=null and not w.teleport_menu.visible,"teleport menu built hidden")
	w.toggle_teleport_menu(true)
	check(w.teleport_menu.visible,"menu opens F6")
	var before:Vector3=hero.global_position
	w.teleport_menu_go(3)
	for i in 8:await physics_frame
	check(not w.teleport_menu.visible,"menu closes after choice")
	check(hero.global_position.distance_to(before)>10.0,"menu teleport moved hero to dragon cliff")
	# digits = weapon, not teleport
	hero.weapon_taken=true
	hero.choose_weapon_slot(KEY_1)
	check(not hero.weapon_equipped,"digit 1 fists")
	hero.choose_weapon_slot(KEY_2)
	check(hero.weapon_equipped,"digit 2 sword equipped")
	var pos:Vector3=hero.global_position
	hero.choose_weapon_slot(KEY_5)
	check(hero.global_position==pos and hero.weapon_equipped,"digit 5 empty slot, no teleport, sword stays")
	# animation untouched: styles ids unchanged by digits
	var run_id:int=hero.styles.run_id
	var jump_id:int=hero.styles.jump_id
	hero.choose_weapon_slot(KEY_3)
	check(hero.styles.run_id==run_id and hero.styles.jump_id==jump_id,"animation styles untouched")
	check(hero.ap.has_animation("Run") or hero.ap.has_animation("Walk"),"our animation present")
	w.teleport_to(Vector3(198,0,7),"")
	hero.global_position.y=1.6
	hero.velocity.y=-5.0
	hero.ap.play("Fall")
	for i in 40:await physics_frame
	check(hero.ap.current_animation!="Fall","dive cancels fall anim got %s"%hero.ap.current_animation)
	check(hero.swimming and hero.model.rotation.x<-0.5,"swim/dive pose got swim=%s rot=%f"%[hero.swimming,hero.model.rotation.x])
	print("FAILURES ",failures)
	quit(failures)
