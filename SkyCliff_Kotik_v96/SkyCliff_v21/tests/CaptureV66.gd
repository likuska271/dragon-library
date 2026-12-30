extends SceneTree
var world;var p;var cam:Camera3D
var failures:=0
func check(c:bool,label:String):
	print("OK " if c else "FAIL ",label)
	if not c:failures+=1
func frames(n):
	for i in n:await physics_frame
func shot(name):
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("/tmp/v66")
	root.get_texture().get_image().save_png("/tmp/v66/"+name+".png")
	print("shot ",name)
func view(t,o,fov=46.):
	cam.current=true;cam.fov=fov;cam.global_position=t+o;cam.look_at(t)
func _initialize():call_deferred("go")
func go():
	world=load("res://world/Mountain.tscn").instantiate();root.add_child(world)
	p=world.get_node("Climber");p.override_input=true
	cam=Camera3D.new();cam.far=500;root.add_child(cam)
	await frames(14)
	world.cycle.speed=0.0;world.cycle.elapsed=0.0;world.cycle.apply()
	await frames(8)
	var ed=world.get_node("EditorUI");ed.close_editor()
	for n in ["ChatUI","BagUI","SkillsUI"]:
		var ui=world.get_node_or_null(n)
		if ui:ui.visible=false
	var f=world.forest
	check(f!=null and f.built,"forest built")
	check(f.tree_count>=40,"ancient oaks from her map %d"%f.tree_count)
	check(f.leaf_cluster_count>2000,"oak leaf clusters %d"%f.leaf_cluster_count)
	check(f.get_node_or_null("AncientOaks")!=null,"oak wood mesh present")
	check(world.hp_fill!=null and world.hp_fill.visible,"HP bar in HUD")
	p.hp=62.0
	await frames(3)
	check(absf(world.hp_fill.size.x-218.0*0.62)<2.0,"HP bar follows hp %.0f"%world.hp_fill.size.x)
	check(world.hp_label.text.begins_with("HP 6"),"HP label "+world.hp_label.text)
	p.hp=100.0
	await frames(3)
	var ax=f.arch_x()
	# тропа с геройскими дубами к арке (камера как в её сцене)
	var tx=f.path_x(14.5)-0.5
	view(Vector3(ax,f.ground_h(ax,-17.5)+2.65,-17.5),Vector3(tx-ax,0.4,32.0),48);await shot("trail")
	# дуб крупно: ствол, корни, лианы, крона
	var hx=f.path_x(1.2)-8.2
	view(Vector3(hx,f.ground_h(hx,1.2)+3.4,1.2),Vector3(7.5,1.8,7.5),50);await shot("oak")
	# арка и валуны с каменным материалом её карты
	view(Vector3(ax,f.ground_h(ax,-17.5)+2.0,-17.5),Vector3(3.4,1.4,10.0),48);await shot("arch")
	print("CAPTURE V66 DONE FAILURES ",failures)
	quit(failures)
