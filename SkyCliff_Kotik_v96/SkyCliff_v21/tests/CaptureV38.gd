extends SceneTree
func _initialize():call_deferred("go")
func go():
	var world=load("res://world/Mountain.tscn").instantiate();root.add_child(world)
	var p=world.get_node("Climber");p.override_input=true
	for i in 40:await physics_frame
	var editor=world.get_node("EditorUI")
	editor.state.gender=2;editor.apply_all()
	p.model.rotation.y=PI
	p.yaw=PI;p.pitch=0.05;p.distance=3.2
	for i in 30:await process_frame
	var img=root.get_texture().get_image()
	img.save_png("/tmp/godot_hunyuan.png")
	print("SHOT ",img.get_size())
	quit(0)
