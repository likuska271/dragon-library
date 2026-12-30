extends SceneTree
func shot(n:String)->void:
	for i in 8:await physics_frame
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("/tmp/v86")
	root.get_texture().get_image().save_png("/tmp/v86/"+n+".png")
	print("shot ",n)
func _initialize()->void:call_deferred("go")
func go()->void:
	var w=load("res://world/vale/Vale.tscn").instantiate()
	w.get_node("Vale").sight=6
	root.add_child(w)
	var hero=w.get_node("Climber")
	hero.override_input=true
	for i in 40:await physics_frame
	# village + flowers + npc
	hero.global_position=Vector3(0,w.vale.ground(0,54)+0.1,54)
	hero.yaw=0.4; hero.pitch=0.02; hero.distance=6.0
	hero.reset_physics_interpolation(); w.rebuild_ground(true)
	await shot("village-flowers")
	# flowers close
	var fp=w.life.flower_pivots[0].node.global_position
	w.teleport_to(fp+Vector3(2.2,0,2.2),"")
	hero.yaw=2.4; hero.pitch=0.25; hero.distance=3.2
	await shot("flowers-close")
	# sheep fauna
	w.teleport_to(Vector3(11,0,61),"")
	hero.yaw=-0.6; hero.pitch=0.05; hero.distance=6.5
	await shot("sheep-npc")
	# grove vetkohvats on big trees
	var c=w.vale.grove.CENTER
	w.teleport_to(Vector3(c.x-14,0,c.z+16),"")
	hero.yaw=0.8; hero.pitch=-0.25; hero.distance=9.0
	await shot("grove-vetkohvat")
	print("RENDER DONE")
	quit(0)
