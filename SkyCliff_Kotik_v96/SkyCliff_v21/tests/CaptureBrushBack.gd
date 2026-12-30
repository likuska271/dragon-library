extends SceneTree
var p
var world
var cam:Camera3D
func frames(n):
	for i in n:await physics_frame
func shot(name,side,front,height,target_h=0.8):
	await process_frame
	var f=p.model.global_transform.basis.z;f.y=0;f=f.normalized()
	var r=Vector3.UP.cross(f).normalized()
	var target=p.global_position+f*0.15+Vector3.UP*target_h
	cam.global_position=target+r*side+f*front+Vector3.UP*height
	cam.look_at(target)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/v31/"+name+".png")
	print("shot ",name)
func hide_deep(n):
	if n is MeshInstance3D or n is GPUParticles3D or n is Label3D:n.visible=false
	for c in n.get_children():hide_deep(c)
func _initialize():call_deferred("go")
func go():
	world=load("res://world/Mountain.tscn").instantiate()
	root.add_child(world)
	p=world.get_node("Climber");p.override_input=true
	cam=Camera3D.new();cam.fov=38;world.add_child(cam);cam.current=true
	await frames(30)
	for c in world.get_children():
		if c.name in ["Climber","Camera"]:continue
		hide_deep(c)
	var editor=world.get_node("EditorUI")
	editor.state.gender=1;editor.apply_all()
	editor.state.brush="ffffff"
	editor.marks_img.fill(Color(0,0,0,0));editor.marks_back_img.fill(Color(0,0,0,0))
	editor.asymmetric=false;editor.erase=false
	# штрих сзади по шее/спине слева, зеркало справа
	editor.stroke_segment(Vector2(175,360),Vector2(165,430),-1)
	editor.stroke_segment(Vector2(165,430),Vector2(180,495),-1)
	editor.upload_marks()
	p.global_position=Vector3(0,0.03,2);p.model.rotation.y=PI;p.velocity=Vector3.ZERO
	p.ap.play("Idle");p.ap.seek(0.0,true);p.ap.pause()
	await frames(15)
	await shot("brush_back_neck_back",0.0,-1.7,0.4,1.25)
	await shot("brush_back_neck_front",0.0,1.7,0.4,1.25)
	editor.marks_back_img.fill(Color(0,0,0,0));editor.upload_marks()
	quit(0)
