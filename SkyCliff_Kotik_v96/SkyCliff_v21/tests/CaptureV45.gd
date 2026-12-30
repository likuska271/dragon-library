extends SceneTree
var world;var p;var cam:Camera3D
func frames(n):
	for i in n:await physics_frame
func shot(name):
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/v45/"+name+".png")
	print("shot ",name)
func _initialize():call_deferred("go")
func go():
	DirAccess.make_dir_recursive_absolute("/tmp/v45")
	world=load("res://world/Mountain.tscn").instantiate();root.add_child(world)
	p=world.get_node("Climber");p.override_input=true
	cam=Camera3D.new();cam.far=500;root.add_child(cam);cam.current=true
	await frames(40)
	world.get_node("EditorUI").close_editor()
	p.global_position=Vector3(0,0.03,2);p.model.rotation.y=PI;p.velocity=Vector3.ZERO
	p.weapon_taken=true;p.weapon_equipped=true;p.bag_ground=false;p.sync_weapon()
	for clip in ["SwordAttackRight","SwordAttackLeft"]:
		for i in 6:
			var t=[0.24,0.4,0.52,0.57,0.68,0.9][i]
			p.attack_name=clip;p.attack_length=1.25;p.attack_t=1.25-t
			p.ap.play(clip);p.ap.seek(t,true)
			await frames(3)
			var sk=p.model.get_node("Char/Skeleton3D")
			var hand=sk.global_transform*sk.get_bone_global_pose(sk.find_bone("Hand.R"))
			cam.fov=38
			cam.global_position=hand.origin+Vector3(-0.55,0.35,-0.95)
			cam.look_at(hand.origin)
			await shot(clip+"-"+str(i))
	p.attack_t=0
	# мостик: подход и подъём
	p.global_position=Vector3(0,0.03,31.2);p.model.rotation.y=0;p.velocity=Vector3.ZERO
	p.drive=Vector3(0,0,1)
	await frames(55)
	cam.fov=50;cam.global_position=Vector3(4.5,2.4,29.5);cam.look_at(Vector3(0,0.3,34.5))
	await shot("bridge-step")
	await frames(70)
	cam.global_position=Vector3(5.5,3.0,32);cam.look_at(p.global_position+Vector3(0,0.8,0))
	await shot("bridge-on")
	p.drive=Vector3.ZERO
	quit(0)
