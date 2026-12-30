extends SceneTree
var world;var cam:Camera3D
func shot(name,pos,target):
	cam.global_position=pos;cam.look_at(target)
	await process_frame
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/v44/"+name+".png")
	print("shot ",name)
func _initialize():call_deferred("go")
func go():
	DirAccess.make_dir_recursive_absolute("/tmp/v44")
	world=load("res://world/Mountain.tscn").instantiate();root.add_child(world)
	var p=world.get_node("Climber");p.override_input=true
	cam=Camera3D.new();cam.fov=55;cam.far=500;world.add_child(cam);cam.current=true
	for i in 30:await physics_frame
	world.get_node("EditorUI").close_editor()
	await shot("spawn_swords",Vector3(0,3.6,7.5),Vector3(0,0,0.8))
	p.global_position=Vector3(0,0.62,37.2);p.velocity=Vector3.ZERO
	for i in 20:await physics_frame
	await shot("bridge",Vector3(6.5,3.4,30.5),Vector3(0,0.2,37.5))
	await shot("bridge_path",Vector3(0,2.6,29.5),Vector3(0,0.3,40))
	quit(0)
