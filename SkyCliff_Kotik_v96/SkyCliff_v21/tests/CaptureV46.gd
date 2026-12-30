extends SceneTree
var world;var p;var cam:Camera3D
func frames(n):
	for i in n:await physics_frame
func shot(name):
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/v46/"+name+".png")
	print("shot ",name)
func _initialize():call_deferred("go")
func go():
	DirAccess.make_dir_recursive_absolute("/tmp/v46")
	world=load("res://world/Mountain.tscn").instantiate();root.add_child(world)
	p=world.get_node("Climber");p.override_input=true;p.weapon_taken=true
	cam=Camera3D.new();cam.far=500;root.add_child(cam);cam.current=true
	await frames(15)
	world.get_node("EditorUI").close_editor()
	# три удара мечом по манекену с разных высот
	for k in 2:
		p.reset(true);p.equip_weapon(true);p.stamina=100.
		p.position=world.DUMMY_POS+Vector3(1.33,.02,0)
		p.yaw=PI*.5;p.model.rotation.y=-PI*.5;p.pitch=[-.35,-.1,.15][k]
		await frames(26)
		p.try_attack();p.attack_name=["SwordAttackRight","SwordAttackLeft","SwordAttackRight"][k]
		await frames(66)
	var cuts=0
	for c in world.dummy_swing.get_children():cuts+=c.get_meta("cut_count",0)
	print("dummy cuts ",cuts)
	for c in world.dummy_swing.get_children():print("piece ",c.name," pos ",c.global_position," cuts ",c.get_meta("cut_count",0)," origins ",c.get_meta("origins",[])," overlay ",c.material_overlay)
	cam.fov=42
	cam.global_position=world.DUMMY_POS+Vector3(1.6,1.45,2.3)
	cam.look_at(world.DUMMY_POS+Vector3(0,1.1,0.55))
	await frames(4)
	await shot("dummy-scars")
	quit(0 if cuts>=2 else 1)
