extends SceneTree
var world;var p;var cam:Camera3D
func frames(n):
	for i in n:await physics_frame
func shot(name):
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("/tmp/v59b")
	root.get_texture().get_image().save_png("/tmp/v59b/"+name+".png")
	print("shot ",name)
func view(t,o,fov=42.):
	cam.current=true;cam.fov=fov;cam.global_position=t+o;cam.look_at(t)
func _initialize():call_deferred("go")
func go():
	world=load("res://world/Mountain.tscn").instantiate();root.add_child(world)
	p=world.get_node("Climber");p.override_input=true
	cam=Camera3D.new();cam.far=500;root.add_child(cam)
	await frames(35)
	world.get_node("EditorUI").close_editor()
	for n in ["ChatUI","BagUI","SkillsUI"]:
		var ui=world.get_node_or_null(n)
		if ui:ui.visible=false
	p.global_position=Vector3(0,.03,2);p.model.rotation.y=PI*.8;p.velocity=Vector3.ZERO
	p.equip_weapon(true);p.draw_t=0;p.combat_cd=0;p.sync_weapon()
	await frames(12)
	view(p.global_position+Vector3(0,.8,0),Vector3(1.5,.6,-2.0));await shot("scabbard")
	p.combat_cd=5
	await frames(16)
	view(p.global_position+Vector3(0,.8,0),Vector3(1.5,.6,-2.0));await shot("drawing")
	var skel=load("res://actors/skeleton/Skeleton.gd").new()
	skel.kind="Warrior";skel.hero=p;world.add_child(skel)
	skel.global_position=Vector3(2.2,0,2);skel.rotation.y=-.6
	skel.awake=true;skel.rise=1.0;skel.walking=true
	await frames(18)
	view(skel.global_position+Vector3(0,.75,0),Vector3(1.5,.55,-2.1));await shot("skeleton-walk")
	skel.walking=false;skel.swing_kind=1;skel.swing=.30
	await frames(3)
	view(skel.global_position+Vector3(0,.75,0),Vector3(1.5,.55,-2.1));await shot("skeleton-swing")
	world.blood_fx(Vector3(2.2,.95,2),Vector3(.8,.3,-.5))
	await frames(9)
	view(Vector3(2.2,.8,2),Vector3(2.2,.8,-2.6));await shot("blood")
	print("CAPTURE V59B DONE")
	quit()
