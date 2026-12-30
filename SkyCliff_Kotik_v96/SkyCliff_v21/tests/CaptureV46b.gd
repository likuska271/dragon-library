extends SceneTree
func frames(n):
	for i in n:await physics_frame
func _initialize():call_deferred("go")
func go():
	DirAccess.make_dir_recursive_absolute("/tmp/v46")
	var world=load("res://world/Mountain.tscn").instantiate();root.add_child(world)
	var p=world.get_node("Climber");p.override_input=true
	var cam=Camera3D.new();cam.far=500;root.add_child(cam);cam.current=true
	await frames(15)
	world.get_node("EditorUI").close_editor()
	p.global_position=Vector3(3,0,6);p.velocity=Vector3.ZERO
	# тот же механизм царапин, что и при ударе мечом: три разреза по торсу манекена
	var scars=load("res://weapons/Scars.gd").new()
	var torso=world.dummy_swing.get_child(0)
	for k in 3:
		scars.motion=Vector3(0.3,-1,0.15).normalized()
		var c=torso.global_position+Vector3(0.35,0.12-0.16*k,0.1-0.08*k)
		scars.target(world.dummy_swing.get_children(),c+Vector3(0.6,0.25,0),c-Vector3(0.6,0.25,0),c,torso.global_position,false)
	print("torso cuts ",torso.get_meta("cut_count",0))
	print("origins ",torso.get_meta("origins"))
	print("tangents ",torso.get_meta("tangents"))
	print("widths ",torso.get_meta("widths"))
	print("depths ",torso.get_meta("depths"))
	print("torso basis ",torso.global_basis)
	cam.fov=40
	cam.global_position=world.DUMMY_POS+Vector3(2.2,1.35,0.9)
	cam.look_at(world.DUMMY_POS+Vector3(0,0.95,0))
	await frames(3)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/v46/dummy-scars.png")
	print("shot dummy-scars")
	quit()
