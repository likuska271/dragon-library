extends SceneTree
var world;var p;var cam:Camera3D;var editor
func frames(n):
	for i in n:await physics_frame
func shot(name):
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/v33shots/"+name+".png")
	print("shot ",name," tip=",p.hair_tip," turn=",p.hair_turn," anim=",p.ap.current_animation," sitting=",p.sitting," fade=",p.craft_fade)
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
	p.ap.play("Idle");await frames(25)
	view(p.global_position+Vector3(0,1.45,0),Vector3(0.55,0.35,1.9),40);await shot("hair-idle-back")
	p.velocity=Vector3(0,0,-6.5);p.ap.play("Run")
	for i in 4:
		await frames(7);view(p.global_position+Vector3(0,1.45,0),Vector3(0.55,0.35,1.9),40);await shot("hair-run-back-%d"%i)
	view(p.global_position+Vector3(0,1.45,0),Vector3(1.9,0.35,0.4),40);await shot("hair-run-side")
	p.velocity=Vector3.ZERO;p.global_position=Vector3(0,0.03,2);p.model.rotation.y=PI+2.4;await frames(6)
	view(p.global_position+Vector3(0,1.45,0),Vector3(0.8,0.35,1.8),40);await shot("hair-turn")
	p.model.rotation.y=PI;p.velocity=Vector3(0,4.5,0);p.ap.play("Jump");await frames(9)
	view(p.global_position+Vector3(0,1.45,0),Vector3(0.8,0.3,1.9),40);await shot("hair-jump")
	p.velocity=Vector3.ZERO;p.global_position=Vector3(0,0.03,2);p.ap.play("Idle");await frames(20)
	view(bone("Chest")+Vector3(0,-0.12,0),Vector3(0.12,0.12,-1.7),38);await shot("top-belly-front")
	view(bone("Chest")+Vector3(0,-0.12,0),Vector3(-1.7,0.12,-0.2),38);await shot("top-belly-side")
	view(bone("Hips")+Vector3(0,0.16,0),Vector3(0.12,0.12,-1.5),38);await shot("belly-front")
	for g in [1,0]:
		editor.state.gender=g;editor.apply_all();p.weapon_equipped=false;p.sync_weapon()
		p.ap.play("Idle");await frames(20)
		var tag="girl" if g==1 else "boy"
		view(bone("Hand.R")+Vector3(0,-0.08,0),Vector3(-0.4,0.18,-0.6),35);await shot(tag+"-handR-idle")
		view(bone("Hand.L")+Vector3(0,-0.08,0),Vector3(0.4,0.18,-0.6),35);await shot(tag+"-handL-idle")
		p.weapon_taken=true;p.weapon_equipped=true;p.bag_ground=false;p.sync_weapon();p.ap.play("Idle");await frames(20)
		view(bone("Hand.R")+Vector3(0,-0.05,0),Vector3(-0.5,0.28,-0.75),38);await shot(tag+"-handR-sword")
	# костёр: крафт сверху/сбоку, потом переход в сидение C
	editor.state.gender=1;editor.apply_all();p.weapon_equipped=false;p.sync_weapon()
	for c in world.get_children():
		if c is Node3D:c.visible=true
	world.craft_time=2.2
	var craft=world.craft_campfire(p)
	await frames(70)
	var mid=(p.craft_hand_l+p.craft_hand_r)*0.5
	view(mid,Vector3(0.45,1.25,-0.75),40);await shot("craft-top")
	view(mid,Vector3(-1.35,0.35,-0.35),40);await shot("craft-side")
	view(p.global_position+Vector3(0,0.55,0),Vector3(1.5,0.8,-2.2),42);await shot("craft-front")
	await craft
	for i in 3:
		await frames(22)
		view(p.global_position+Vector3(0,0.55,0),Vector3(1.5,0.8,-2.2),42);await shot("craft-to-sit-%d"%i)
	print("CAPTURE V33 DONE sitting=",p.sitting," anim=",p.ap.current_animation)
	quit()
