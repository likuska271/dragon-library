extends SceneTree
var world;var p;var cam:Camera3D;var editor
func frames(n):
	for i in n:await physics_frame
func shot(name):
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/v32-"+name+".png")
	print("shot ",name)
func view(target:Vector3,offset:Vector3,fov=42.0):
	cam.current=true;cam.fov=fov
	cam.global_position=target+offset
	cam.look_at(target)
func _initialize():call_deferred("go")
func go():
	world=load("res://world/Mountain.tscn").instantiate()
	root.add_child(world)
	p=world.get_node("Climber");editor=world.get_node("EditorUI")
	p.override_input=true
	cam=Camera3D.new();root.add_child(cam)
	await frames(40)
	p.global_position=Vector3(0,0.03,2);p.model.rotation.y=PI;p.velocity=Vector3.ZERO
	editor.state.gender=1;editor.apply_all()
	for c in world.get_children():
		if c!=p and c is Node3D:c.visible=false
	var base=p.global_position
	p.ap.play("Idle");await frames(20)
	view(base+Vector3(0,1.25,0),Vector3(0.3,0.2,-2.2),40);await shot("top-front")
	p.weapon_taken=true;p.weapon_equipped=true;p.bag_ground=false;p.sync_weapon()
	p.ap.play("Idle");await frames(25)
	view(base+Vector3(0,1.0,0),Vector3(-1.1,0.5,-1.9),42);await shot("girl-hand-sword")
	for i in 6:
		var t=[0.3,0.47,0.57,0.64,0.74,0.9][i]
		p.attack_name="SwordAttackLeft";p.attack_length=1.25;p.attack_t=1.25-t
		p.ap.play("SwordAttackLeft");p.ap.seek(t,true)
		await frames(4)
		view(base+Vector3(0,1.15,0),Vector3(-1.6,0.9,-2.6),42)
		await shot("swing-left-%d"%i)
	print("CAPTURE V32C DONE")
	quit()
