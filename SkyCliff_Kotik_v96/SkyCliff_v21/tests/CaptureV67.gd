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
	DirAccess.make_dir_recursive_absolute("/tmp/v67")
	root.get_texture().get_image().save_png("/tmp/v67/"+name+".png")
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
	var ents=[]
	for foe in f.foes:
		if foe.get("blood_kind")=="amber":ents.append(foe)
	check(ents.size()==3,"oak monsters %d"%ents.size())
	var skels=0;var boars=0
	for foe in f.foes:
		if foe.get("blood_kind")=="none":skels+=1
		if foe.get("blood_kind")=="red":boars+=1
	check(skels==4,"skeletons in graveyard %d"%skels)
	check(boars==4,"boars in glade %d"%boars)
	check(f.get_node_or_null("Graveyard")!=null,"graveyard built")
	check(f.get_node_or_null("WildflowerGlade")!=null,"glade built")
	check(f.get_node_or_null("Footbridge")!=null,"bridge built")
	check(f.get_node_or_null("CrossroadsSignpost")!=null,"signpost built")
	var e=ents[0]
	check(not e.awake,"monster asleep as tree")
	# спящий монстр среди дубов
	e.global_position=f.ground(f.path_x(-6.0)+0.6,-6.0);e.rotation.y=0.15
	var ep:Vector3=e.global_position
	view(ep+Vector3(0,2.3,0),Vector3(5.2,1.7,7.2),48);await shot("asleep")
	# проснулся: герой рядом для масштаба
	p.global_position=ep+Vector3(1.9,0,3.4)
	p.global_position.y=f.ground_h(p.global_position.x,p.global_position.z)
	e.awaken();e.wait=0.0
	for i in 70:await process_frame
	check(e.awake and e.raise>0.9,"monster awake raise %.2f"%e.raise)
	check(e.eyes[0].visible,"amber eyes visible")
	view(ep+Vector3(0.4,2.2,0),Vector3(3.6,1.2,8.6),48);await shot("awake")
	# удар сучьями
	e.attack();e.swing=0.38
	await process_frame;await process_frame
	view(ep+Vector3(0,2.1,0),Vector3(7.8,1.5,5.2),48);await shot("slam")
	e.swing=-1.0
	# янтарная жижа, не кровь
	var hp0=e.hp
	e.hurt(25)
	check(e.hp==hp0-25,"hurt works hp %d"%e.hp)
	# кладбище со скелетами
	view(Vector3(f.GRAVEYARD_X,f.ground_h(f.GRAVEYARD_X,f.GRAVEYARD_Z)+2.0,f.GRAVEYARD_Z),Vector3(13.8,2.2,3.5),48);await shot("graveyard")
	# полянка с кабанчиками
	view(Vector3(f.GLADE_X,f.ground_h(f.GLADE_X,f.GLADE_Z)+1.6,f.GLADE_Z),Vector3(-13.5,3.2,8.5),48);await shot("glade")
	# развилка с указателем и мостом
	view(Vector3(f.fork_x(),f.ground_h(f.fork_x(),2.0)+1.7,2.0),Vector3(4.5,1.6,9.5),48);await shot("fork")
	print("CAPTURE V67 DONE FAILURES ",failures)
	quit(failures)
