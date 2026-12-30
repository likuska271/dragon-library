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
	DirAccess.make_dir_recursive_absolute("/tmp/v64")
	root.get_texture().get_image().save_png("/tmp/v64/"+name+".png")
	print("shot ",name)
func view(t,o,fov=46.):
	cam.current=true;cam.fov=fov;cam.global_position=t+o;cam.look_at(t)
func _initialize():call_deferred("go")
func go():
	world=load("res://world/Mountain.tscn").instantiate();root.add_child(world)
	p=world.get_node("Climber");p.override_input=true
	cam=Camera3D.new();cam.far=500;root.add_child(cam)
	await frames(50)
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
	# вид от спавна по тропе к арке
	view(Vector3(f.path_x(-2),2.2,-2),Vector3(2.5,2.6,15),50);await shot("trail")
	# герой на тропе
	view(p.global_position+Vector3(0,1.0,0),Vector3(2.2,1.4,-3.4),44);await shot("hero-path")
	# арка
	var ax=f.arch_x()
	view(Vector3(ax,f.ground_h(ax,-17.5)+2.2,-17.5),Vector3(3.2,1.6,9.5),48);await shot("arch")
	# ручей и пруд
	var sx=f.stream_x(8.5)
	view(Vector3(sx,0.4,8.5),Vector3(6.5,3.4,7.5),48);await shot("stream")
	# панорама долины
	view(world.DUMMY_POS+Vector3(0,1.0,0),Vector3(2.4,1.2,3.2),46);await shot("vista")
	# скелеты за аркой
	for foe in f.foes:
		foe.awake=true
		if foe.get("rise")!=null:foe.rise=1.0
	await frames(20)
	view(Vector3(f.path_x(-26),f.ground_h(f.path_x(-26),-26)+1.0,-26),Vector3(2.6,1.6,5.5),46);await shot("skeletons")
	print("CAPTURE V64 DONE FAILURES ",failures)
	quit(failures)
