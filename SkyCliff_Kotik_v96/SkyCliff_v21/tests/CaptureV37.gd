extends SceneTree
var world;var p;var cam:Camera3D;var editor
func frames(n):
	for i in n:await physics_frame
func shot(name):
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("/tmp/v37shots")
	root.get_texture().get_image().save_png("/tmp/v37shots/"+name+".png")
	print("shot ",name," anim=",p.ap.current_animation)
func view(target:Vector3,offset:Vector3,fov=42.0):
	cam.current=true;cam.fov=fov;cam.global_position=target+offset;cam.look_at(target)
func bone(n)->Vector3:
	var sk=p.model.get_node("Char/Skeleton3D")
	return sk.global_transform*sk.get_bone_global_pose(sk.find_bone(n)).origin
func _initialize():call_deferred("go")
func go():
	world=load("res://world/Mountain.tscn").instantiate();root.add_child(world)
	p=world.get_node("Climber");editor=world.get_node("EditorUI");p.override_input=true
	cam=Camera3D.new();root.add_child(cam)
	var sun=DirectionalLight3D.new();sun.rotation_degrees=Vector3(-50,30,0);sun.light_energy=1.6;root.add_child(sun)
	await frames(40)
	for c in world.get_children():
		if c!=p and c is Node3D:c.visible=false
	for n in ["ChatUI","EditorUI"]:
		var ui=world.get_node_or_null(n)
		if ui:ui.visible=false
	p.global_position=Vector3(0,0.03,2);p.model.rotation.y=PI;p.velocity=Vector3.ZERO
	editor.state.gender=1;editor.state.skin="b565a7";editor.state.hair="c96f2e";editor.state.shorts="c96f2e";editor.apply_all()
	p.weapon_equipped=false;p.sync_weapon();p.ap.play("Idle");await frames(25)
	view(bone("Hand.R")+Vector3(0,-0.08,0),Vector3(-0.4,0.18,-0.6),35);await shot("girl-handR-idle")
	view(bone("Hand.L")+Vector3(0,-0.08,0),Vector3(0.4,0.18,-0.6),35);await shot("girl-handL-idle")
	p.weapon_taken=true;p.weapon_equipped=true;p.bag_ground=false;p.sync_weapon();p.ap.play("Idle");await frames(20)
	view(bone("Hand.R")+Vector3(0,-0.05,0),Vector3(-0.5,0.28,-0.75),38);await shot("girl-handR-sword")
	p.weapon_equipped=false;p.sync_weapon()
	# попа сзади крупно idle и run (модель повёрнута PI, спина в +Z)
	p.global_position=Vector3(0,0.03,2);p.model.rotation.y=PI;p.velocity=Vector3.ZERO;p.ap.play("Idle");await frames(25)
	view(p.global_position+Vector3(0,0.82,0),Vector3(0.08,0.22,1.25),38);await shot("girl-butt-back-idle")
	view(p.global_position+Vector3(0,1.05,0),Vector3(0.1,0.15,-1.5),38);await shot("girl-belly-front")
	p.drive=Vector3(0,0,-1);p.fast=true
	for i in 3:
		await frames(18)
		view(p.global_position+Vector3(0,0.82,0),Vector3(0.12,0.25,1.45),38);await shot("girl-butt-back-run-%d"%i)
	p.drive=Vector3.ZERO;p.fast=false
	print("CAPTURE V37 DONE")
	quit()
