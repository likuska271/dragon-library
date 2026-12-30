extends SceneTree
var world;var p;var cam:Camera3D;var editor
func frames(n):
	for i in n:await physics_frame
func shot(name):
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/v33shots/"+name+".png")
	print("shot ",name," anim=",p.ap.current_animation," sitting=",p.sitting," crafting=",p.crafting," fade=",p.craft_fade)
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
	p.global_position=Vector3(0,0.03,2);p.model.rotation.y=PI;p.velocity=Vector3.ZERO
	editor.state.gender=1;editor.state.skin="b565a7";editor.state.hair="c96f2e";editor.state.shorts="c96f2e";editor.apply_all()
	p.ap.play("Idle");await frames(20)
	view(bone("Chest")+Vector3(0,-0.10,0),Vector3(0.12,0.12,-1.7),38);await shot("top2-front")
	view(bone("Chest")+Vector3(0,-0.10,0),Vector3(-1.7,0.12,-0.2),38);await shot("top2-side")
	world.craft_time=2.4
	world.craft_campfire(p)
	await frames(75)
	var mid=(p.craft_hand_l+p.craft_hand_r)*0.5
	view(mid,Vector3(0.45,1.25,-0.75),40);await shot("craft-top")
	view(mid,Vector3(-1.35,0.35,-0.35),40);await shot("craft-side")
	view(p.global_position+Vector3(0,0.5,0),Vector3(1.5,0.8,-2.2),42);await shot("craft-front")
	await frames(110)
	for i in 3:
		await frames(24)
		view(p.global_position+Vector3(0,0.5,0),Vector3(1.5,0.8,-2.2),42);await shot("craft-to-sit-%d"%i)
	print("CAPTURE V33B DONE sitting=",p.sitting," anim=",p.ap.current_animation)
	quit()
