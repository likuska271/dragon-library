extends SceneTree
var failures:int=0
func check(c:bool,l:String)->void:
	print("OK " if c else "FAIL ",l)
	if not c:failures+=1
func shot(n:String)->void:
	for i in 6:await physics_frame
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("/tmp/v82")
	root.get_texture().get_image().save_png("/tmp/v82/"+n+".png")
	print("shot ",n)
func _initialize()->void:call_deferred("go")
func go()->void:
	var w=load("res://world/vale/Vale.tscn").instantiate()
	w.get_node("Vale").sight=8 # программный рендер: быстрее, в игре 15
	root.add_child(w)
	var hero=w.get_node("Climber")
	hero.override_input=true
	for i in 40:await physics_frame
	print("hero ",hero.global_position," ground ",w.vale.ground(hero.global_position.x,hero.global_position.z)," onfloor ",hero.is_on_floor())
	check(hero.is_on_floor(),"hero on vale ground")
	check(w.get_node_or_null("BagUI")!=null and w.get_node_or_null("EditorUI")!=null,"bag+editor")
	check(w.forest.foes.size()==14,"foes 14 got %d"%w.forest.foes.size())
	var swords:=0
	for wi in range(1,9):
		if w.get_node_or_null("WorldWeapon" if wi==1 else "WorldWeapon"+str(wi)):swords+=1
	check(swords==8,"swords 8 got %d"%swords)
	check(w.dropped.is_empty(),"no sticks/stones scattered")
	check(w.vale.rider!=null,"dragon present")
	# walk forward a bit with override drive
	hero.drive=Vector3(0,0,-1); hero.fast=false
	for i in 50:await physics_frame
	hero.drive=Vector3.ZERO
	print("hero after walk ",hero.global_position)
	check(hero.global_position.z<53.0,"hero walks in vale")
	# village hero shot: camera behind hero looking at village
	hero.global_position=Vector3(0,w.vale.ground(0,54)+0.1,54)
	hero.yaw=0.0; hero.pitch=0.05; hero.distance=5.6
	hero.reset_physics_interpolation()
	w.rebuild_ground(true)
	await shot("v82-hero-village")
	# boars
	w.teleport_to(Vector3(20,0,40),"")
	hero.yaw=-0.7; hero.pitch=-0.08; hero.distance=7.0
	await shot("v82-boars")
	# ent
	w.teleport_to(Vector3(-30,0,16),"")
	hero.yaw=0.9; hero.pitch=-0.05; hero.distance=8.0
	await shot("v82-ent")
	# skeletons ruins
	w.teleport_to(Vector3(-110,0,-80),"")
	hero.yaw=-0.8; hero.pitch=-0.05; hero.distance=8.0
	await shot("v82-skeletons")
	# dragon cliff hero near dragon
	var n:Vector3=w.vale.rider.nest
	w.teleport_to(n+Vector3(7,0,5),"")
	hero.yaw=2.4; hero.pitch=0.05; hero.distance=8.0
	await shot("v82-dragon")
	# map on M
	w.teleport_to(Vector3(0,0,54),"")
	w.toggle_map()
	for i in 20:await physics_frame
	await shot("v82-map")
	w.toggle_map()
	# water from above: reef/lake area hero on shore looking down-ish
	w.teleport_to(Vector3(198,0,20),"")
	hero.yaw=0.0; hero.pitch=0.45; hero.distance=9.0
	await shot("v82-water")
	print("FAILURES ",failures)
	quit(failures)
