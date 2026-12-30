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
	editor.state.gender=1;editor.state.skin="c97b84";editor.state.hair="6b4226";editor.state.shorts="8a3324"
	editor.apply_all()
	for c in world.get_children():
		if c!=p and c is Node3D:c.visible=false
	var base=p.global_position
	p.ap.play("Idle");await frames(20)
	view(base+Vector3(-0.32,0.95,0),Vector3(-0.45,0.3,-1.15),36);await shot("girl-hand-idle")
	view(base+Vector3(0.32,0.95,0),Vector3(0.45,0.3,-1.15),36);await shot("girl-hand-left")
	p.weapon_taken=true;p.weapon_equipped=true;p.bag_ground=false;p.sync_weapon()
	p.ap.play("Idle");await frames(25)
	view(base+Vector3(-0.3,1.05,0),Vector3(-0.7,0.4,-1.4),40);await shot("girl-hand-sword")
	for i in 6:
		var t=[0.3,0.47,0.57,0.64,0.74,0.9][i]
		p.attack_name="SwordAttackLeft";p.attack_length=1.25;p.attack_t=1.25-t
		p.ap.play("SwordAttackLeft");p.ap.seek(t,true)
		await frames(4)
		view(base+Vector3(0,1.1,0),Vector3(0.5,1.5,3.4),42)
		await shot("swing-left-%d"%i)
	p.attack_t=0.0;p.weapon_equipped=false;p.sync_weapon()
	p.ap.play("Idle");await frames(20)
	view(base+Vector3(0,1.25,0),Vector3(0.8,0.5,2.6),42);await shot("hair-idle-back")
	p.velocity=Vector3(0,0,-6);p.ap.play("Run");await frames(18)
	view(p.global_position+Vector3(0,1.25,0),Vector3(1.4,0.5,2.4),42);await shot("hair-run-back")
	p.model.rotation.y=PI+2.2;await frames(8)
	view(p.global_position+Vector3(0,1.25,0),Vector3(1.2,0.5,2.4),42);await shot("hair-turn")
	p.model.rotation.y=PI;p.velocity=Vector3(0,4,0);p.ap.play("Jump");await frames(10)
	view(p.global_position+Vector3(0,1.25,0),Vector3(1.2,0.4,2.4),42);await shot("hair-jump")
	p.velocity=Vector3.ZERO;p.global_position=base
	p.ap.play("RockIdle");p.ap.seek(0.8,true);await frames(12)
	view(base+Vector3(0,0.92,0),Vector3(0.5,0.35,-1.6),38);await shot("rope-rockidle")
	p.ap.seek(1.6,true);await frames(12)
	view(base+Vector3(0,0.92,0),Vector3(0.5,0.35,-1.6),38);await shot("rope-rockidle2")
	p.ap.play("Idle");await frames(16)
	view(base+Vector3(0,0.82,0),Vector3(0.25,0.3,1.6),38);await shot("butt-idle-back")
	p.velocity=Vector3(0,0,-6);p.ap.play("Run");await frames(14)
	view(p.global_position+Vector3(0,0.82,0),Vector3(0.35,0.35,1.6),38);await shot("butt-run-back")
	p.velocity=Vector3.ZERO;p.global_position=base;p.ap.play("Idle");await frames(16)
	view(base+Vector3(0,1.28,0),Vector3(0.2,0.25,-1.8),38);await shot("top-front")
	view(base+Vector3(0,1.28,0),Vector3(-1.8,0.25,-0.3),38);await shot("top-side")
	# сидение пацана заново после уменьшения коленей
	editor.state.gender=0;editor.apply_all()
	p.sitting=true;p.bag_open=false
	p.ap.play("Seated");p.ap.seek(0.5,true);await frames(16)
	view(base+Vector3(0,0.55,0),Vector3(0,0.9,-3.2),42);await shot("sit-boy-front")
	view(base+Vector3(0,0.55,0),Vector3(0,0.9,3.2),42);await shot("sit-boy-back")
	p.sitting=false
	# костёр руки + чат
	for c in world.get_children():
		if c is Node3D:c.visible=true
	editor.state.gender=1;editor.apply_all()
	world.craft_time=3.0
	world.craft_campfire(p)
	await frames(70)
	var mid=(p.craft_hand_l+p.craft_hand_r)*0.5
	view(mid,Vector3(0.55,0.45,-1.2),38);await shot("craft-hands-front")
	view(mid,Vector3(-1.3,0.35,-0.25),38);await shot("craft-hands-side")
	view(mid,Vector3(0,1.4,-0.55),38);await shot("craft-hands-top")
	view(p.global_position+Vector3(0,0.5,-0.8),Vector3(1.6,1.4,-2.2),42);await shot("campfire-teepee")
	p.crafting=false
	var chat=world.get_node("ChatUI")
	chat._on_submit("привет всем")
	chat._on_submit("/wood")
	chat.open_chat()
	chat.input.text="/stone"
	cam.current=false;p.cam.current=true
	await frames(10);await shot("chat")
	chat.close_chat()
	print("CAPTURE V32B DONE")
	quit()
