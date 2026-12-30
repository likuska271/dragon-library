extends SceneTree
var world;var p;var cam:Camera3D;var editor
func frames(n):
	for i in n:await physics_frame
func shot(name):
	await RenderingServer.frame_post_draw
	var img=root.get_texture().get_image()
	img.save_png("/tmp/v32-"+name+".png")
	print("shot ",name)
func view(target:Vector3,offset:Vector3,fov=42.0):
	cam.current=true;cam.fov=fov
	cam.global_position=target+offset
	cam.look_at(target)
func bone(n)->Vector3:
	var sk=p.model.get_node("Char/Skeleton3D")
	return sk.global_transform*sk.get_bone_global_pose(sk.find_bone(n)).origin
func hide_world():
	for c in world.get_children():
		if c!=p and c is Node3D:c.visible=false
func _initialize():call_deferred("go")
func go():
	world=load("res://world/Mountain.tscn").instantiate()
	root.add_child(world)
	p=world.get_node("Climber");editor=world.get_node("EditorUI")
	p.override_input=true
	cam=Camera3D.new();root.add_child(cam)
	await frames(40)
	p.global_position=Vector3(0,0.03,2);p.model.rotation.y=PI;p.velocity=Vector3.ZERO
	# редактор квадратики
	editor.open_editor()
	await frames(20);await process_frame
	cam.current=false;p.cam.current=true
	await shot("editor")
	editor.close_editor()
	# девочка рука крупно idle и с мечом
	editor.state.gender=1;editor.apply_all()
	hide_world()
	p.ap.play("Idle");await frames(20)
	var hand=bone("Hand.R")
	view(hand,Vector3(-0.55,0.25,-0.75),35)
	await frames(3);await shot("girl-hand-idle")
	hand=bone("Hand.L")
	view(hand,Vector3(0.55,0.25,-0.75),35)
	await frames(3);await shot("girl-hand-left")
	p.weapon_taken=true;p.weapon_equipped=true;p.bag_ground=false;p.sync_weapon()
	p.ap.play("Idle");await frames(25)
	hand=bone("Hand.R")
	view(hand,Vector3(-0.7,0.35,-0.9),38)
	await frames(3);await shot("girl-hand-sword")
	# удар слева направо серия сзади как на видео
	for i in 6:
		p.attack_name="SwordAttackLeft";p.attack_length=1.25
		p.attack_t=1.25-[0.3,0.47,0.57,0.64,0.74,0.9][i]
		p.ap.play("SwordAttackLeft");p.ap.seek([0.3,0.47,0.57,0.64,0.74,0.9][i],true)
		await frames(4)
		view(p.global_position+Vector3(0,1.1,0),Vector3(0.4,1.6,3.4),42)
		await shot("swing-left-%d"%i)
	p.attack_t=0.0
	# волосы серия сзади: idle/run/turn/jump/sit
	p.ap.play("Idle");await frames(20)
	view(p.global_position+Vector3(0,1.25,0),Vector3(0.8,0.5,2.6),42)
	await shot("hair-idle-back")
	p.velocity=Vector3(0,0,-6);p.ap.play("Run");await frames(18)
	view(p.global_position+Vector3(0,1.25,0),Vector3(1.4,0.5,2.4),42)
	await shot("hair-run-back")
	p.model.rotation.y=PI+2.2;await frames(8)
	view(p.global_position+Vector3(0,1.25,0),Vector3(1.2,0.5,2.4),42)
	await shot("hair-turn")
	p.model.rotation.y=PI;p.velocity=Vector3(0,4,0);p.ap.play("Jump");await frames(10)
	view(p.global_position+Vector3(0,1.25,0),Vector3(1.2,0.4,2.4),42)
	await shot("hair-jump")
	p.velocity=Vector3.ZERO;p.global_position=Vector3(0,0.03,2)
	# верёвка носочки крупно талия
	p.ap.play("RockIdle");p.ap.seek(0.8,true);await frames(12)
	var hips=bone("Hips")
	view(hips,Vector3(0.5,0.35,-1.5),38)
	await shot("rope-rockidle")
	p.ap.seek(1.6,true);await frames(12)
	hips=bone("Hips");view(hips,Vector3(0.5,0.35,-1.5),38)
	await shot("rope-rockidle2")
	# попа/шортики сзади idle/run крупно + топик спереди/сбоку
	editor.state.gender=1;editor.apply_all()
	p.ap.play("Idle");await frames(16)
	var hips2=bone("Hips")
	view(hips2+Vector3(0,-0.08,0),Vector3(0.25,0.25,1.55),38)
	await shot("butt-idle-back")
	p.velocity=Vector3(0,0,-6);p.ap.play("Run");await frames(14)
	hips2=bone("Hips")
	view(hips2+Vector3(0,-0.08,0),Vector3(0.35,0.3,1.55),38)
	await shot("butt-run-back")
	p.velocity=Vector3.ZERO;p.global_position=Vector3(0,0.03,2);p.ap.play("Idle");await frames(16)
	var chest=bone("Chest")
	view(chest,Vector3(0.2,0.25,-1.7),38)
	await shot("top-front")
	view(chest,Vector3(-1.7,0.25,-0.3),38)
	await shot("top-side")
	# сидение мальчик и девочка спереди/сзади/сверху
	for g in [0,1]:
		editor.state.gender=g;editor.apply_all()
		p.sitting=true;p.bag_open=false
		p.ap.play("Seated");p.ap.seek(0.5,true);await frames(16)
		var c=p.global_position+Vector3(0,0.55,0)
		view(c,Vector3(0,0.9,-3.2),42);await shot("sit-%s-front"%("boy" if g==0 else "girl"))
		view(c,Vector3(0,0.9,3.2),42);await shot("sit-%s-back"%("boy" if g==0 else "girl"))
		view(c,Vector3(0,3.6,-0.6),42);await shot("sit-%s-top"%("boy" if g==0 else "girl"))
	p.sitting=false
	# костёр: шалашик и руки крупно
	for c in world.get_children():
		if c is Node3D:c.visible=true
	var fire=world.build_campfire(p.global_position+Vector3(0,0,-1.4),true)
	await frames(20)
	view(fire.global_position+Vector3(0,0.15,0),Vector3(1.3,1.1,-1.9),42)
	await shot("campfire-teepee")
	world.craft_campfire(p)
	await frames(90)
	var mid=(p.craft_hand_l+p.craft_hand_r)*0.5
	view(mid,Vector3(0.55,0.45,-1.15),38)
	await shot("craft-hands-front")
	view(mid,Vector3(-1.25,0.35,-0.25),38)
	await shot("craft-hands-side")
	view(mid,Vector3(0,1.35,-0.55),38)
	await shot("craft-hands-top")
	p.crafting=false
	# чат окошко с историей и читами
	var chat=world.get_node("ChatUI")
	chat._on_submit("привет всем")
	chat._on_submit("/wood")
	chat.open_chat()
	chat.input.text="/stone"
	cam.current=false;p.cam.current=true
	await frames(10);await shot("chat")
	chat.close_chat()
	print("CAPTURE V32 DONE")
	quit()
