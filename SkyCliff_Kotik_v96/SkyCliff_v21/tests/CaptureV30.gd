extends SceneTree
var p
var world
var cam:Camera3D
func frames(n):
	for i in n:await physics_frame
func shot(name,side,front,height,target_h=0.45):
	await process_frame
	var f=p.model.global_transform.basis.z;f.y=0;f=f.normalized()
	var r=Vector3.UP.cross(f).normalized()
	var target=p.global_position+f*0.35+Vector3.UP*target_h
	cam.global_position=target+r*side+f*front+Vector3.UP*height
	cam.look_at(target)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/v30/"+name+".png")
	print("shot ",name," anim=",p.ap.current_animation," crafting=",p.crafting," phase=",p.craft_phase," hp=",p.hp)
func hide_deep(n):
	if n is MeshInstance3D or n is GPUParticles3D or n is Label3D:n.visible=false
	for c in n.get_children():hide_deep(c)
func _initialize():call_deferred("go")
func go():
	DirAccess.make_dir_recursive_absolute("/tmp/v30")
	world=load("res://world/Mountain.tscn").instantiate()
	root.add_child(world)
	p=world.get_node("Climber")
	p.override_input=true
	cam=Camera3D.new();cam.fov=40;world.add_child(cam);cam.current=true
	await frames(30)
	# лёгкий фон: окружение прячем (llvmpipe), остаются чар, костёр, UI
	for c in world.get_children():
		if c.name in ["Climber","Camera"]:continue
		hide_deep(c)
	var ground=MeshInstance3D.new()
	var pm=PlaneMesh.new();pm.size=Vector2(30,30);ground.mesh=pm
	var gm=StandardMaterial3D.new();gm.albedo_color=Color("b8a06a");ground.material_override=gm
	ground.position=Vector3(0,-0.01,0);world.add_child(ground)
	var editor=world.get_node("EditorUI")
	editor.state.gender=1;editor.apply_all()
	await frames(10)
	# костёр: крафт как в игре, меч экипирован и лежит рядом как после сумки
	p.weapon_taken=true;p.weapon_equipped=true;p.bag_ground=true;p.sync_weapon()
	world.craft_time=30.0
	world.craft_campfire(p)
	await frames(150)
	await shot("craft_side",2.6,0.2,0.9)
	await shot("craft_front",0.0,3.0,1.1)
	await shot("craft_top",0.6,1.2,3.2,0.1)
	var sk=p.model.get_node("Char/Skeleton3D")
	var hl=sk.global_transform*sk.get_bone_global_pose(sk.find_bone("Hand.L")).origin
	var hr=sk.global_transform*sk.get_bone_global_pose(sk.find_bone("Hand.R")).origin
	print("hands L=",hl," R=",hr," dist=",hl.distance_to(hr))
	if p.craft_drill:print("drill pos=",p.craft_drill.global_position," rot=",p.craft_drill.rotation_degrees)
	for fire in world.campfires:print("pile=",fire.global_position," climber=",p.global_position," dist=",p.global_position.distance_to(fire.global_position))
	world.craft_time=0.01
	await frames(120)
	print("after craft crafting=",p.crafting," sitting=",p.sitting," hp=",p.hp)
	await shot("sit_fire_side",2.8,0.2,1.0)
	# смерть оба аватара
	for g in [1,0]:
		var tag="girl" if g==1 else "boy"
		editor.state.gender=g;editor.apply_all()
		p.sitting=false;p.global_position=Vector3(0,0.03,2);p.model.rotation.y=PI;p.velocity=Vector3.ZERO
		p.hp=100.0
		await frames(20)
		if p.has_method("die"):
			p.die()
			await frames(28)
			await shot("death_"+tag+"_knees_side",3.0,0.3,1.0,0.55)
			await shot("death_"+tag+"_knees_front",0.0,3.2,1.1,0.55)
			await frames(55)
			await shot("death_"+tag+"_side_side",3.0,0.3,1.2,0.3)
			await shot("death_"+tag+"_side_front",0.0,3.4,1.4,0.3)
			await frames(100)
			await shot("death_"+tag+"_glow",2.8,1.2,1.5,0.3)
			await frames(120)
			await shot("death_"+tag+"_fade",2.8,1.2,1.5,0.3)
			await frames(160)
			print(tag," after death hp=",p.hp," pos=",p.global_position," dead=",p.get("dead"))
			await shot("respawn_"+tag,2.6,1.4,1.2,0.9)
		else:
			print("no die() yet")
	# горение по телу
	editor.state.gender=1;editor.apply_all()
	p.hp=100.0;p.global_position=Vector3(0,0.03,2);p.model.rotation.y=PI;p.velocity=Vector3.ZERO
	await frames(20)
	world.burning=4.0
	await frames(45)
	await shot("burn_front",0.0,3.0,1.0,0.7)
	await shot("burn_side",2.8,0.4,0.9,0.7)
	world.burning=0.0;p.hp=100.0
	# кисть: штрих по оси симметрии лоб-нос-подбородок-плечи, девочка и мальчик
	for g in [1,0]:
		var tag="girl" if g==1 else "boy"
		editor.state.gender=g;editor.apply_all()
		editor.state.brush="ffffff"
		editor.marks_img.fill(Color(0,0,0,0));editor.asymmetric=false;editor.erase=false
		var prev=Vector2(editor.face_axis_x(50.0),50.0)
		for y in range(70,501,20):
			var pt=Vector2(editor.face_axis_x(float(y)),float(y))
			editor.stroke_segment(prev,pt);prev=pt
		# плечи: штрих слева, зеркало справа
		editor.stroke_segment(Vector2(editor.face_axis_x(450.0)-70,430),Vector2(editor.face_axis_x(470.0)-95,475))
		editor.upload_marks()
		p.sitting=false;p.global_position=Vector3(0,0.03,2);p.model.rotation.y=PI;p.velocity=Vector3.ZERO
		p.ap.play("Idle");p.ap.seek(0.0,true);p.ap.pause()
		await frames(15)
		await shot("brush_"+tag,0.0,1.55,0.55,1.32)
		editor.marks_img.fill(Color(0,0,0,0));editor.upload_marks()
		p.ap.play("Idle")
	quit(0)
