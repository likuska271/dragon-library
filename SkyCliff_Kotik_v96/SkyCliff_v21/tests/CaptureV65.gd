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
	DirAccess.make_dir_recursive_absolute("/tmp/v65")
	root.get_texture().get_image().save_png("/tmp/v65/"+name+".png")
	print("shot ",name)
func view(t,o,fov=46.):
	cam.current=true;cam.fov=fov;cam.global_position=t+o;cam.look_at(t)
func _initialize():call_deferred("go")
func go():
	world=load("res://world/Mountain.tscn").instantiate();root.add_child(world)
	p=world.get_node("Climber");p.override_input=true
	cam=Camera3D.new();cam.far=500;root.add_child(cam)
	await frames(12)
	world.cycle.speed=0.0;world.cycle.elapsed=0.0;world.cycle.apply()
	await frames(8)
	check(world.cycle.fog_density<0.004,"fog pushed back %.4f"%world.cycle.fog_density)
	check(world.cycle.ambient_energy<0.21,"ambient lowered %.3f"%world.cycle.ambient_energy)
	check(world.sun.shadow_opacity>0.72,"shadow depth %.2f"%world.sun.shadow_opacity)
	print("sun ",world.cycle.sun_energy," amb ",world.cycle.ambient_color," fog ",world.env.fog_density)
	var ed=world.get_node("EditorUI");ed.close_editor()
	for n in ["ChatUI","BagUI","SkillsUI"]:
		var ui=world.get_node_or_null(n)
		if ui:ui.visible=false
	var f=world.forest
	check(f!=null and f.built,"forest built")
	check(world.get_node_or_null("Highlands")==null,"old map gone")
	check(f.foes.size()==6,"foes on new map %d"%f.foes.size())
	print("spawn ",p.global_position," ground ",f.ground_h(p.global_position.x,p.global_position.z))
	check(absf(p.global_position.y-f.ground_h(p.global_position.x,p.global_position.z))<0.6,"hero grounded on path")
	# арка
	var ax=f.arch_x()
	view(Vector3(ax,f.ground_h(ax,-17.5)+2.2,-17.5),Vector3(3.2,1.6,9.5),48);await shot("arch")
	# ручей и пруд
	var sx=f.stream_x(8.5)
	view(Vector3(sx,0.4,8.5),Vector3(6.5,3.4,7.5),48);await shot("stream")
	# панорама долины
	view(world.DUMMY_POS+Vector3(0,1.0,0),Vector3(2.4,1.2,3.2),46);await shot("vista")
	print("CAPTURE V65 DONE FAILURES ",failures)
	quit(failures)
