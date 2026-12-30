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
	print("shot ",name," anim=",p.ap.current_animation)
func hide_deep(n):
	if n is MeshInstance3D or n is GPUParticles3D or n is Label3D:n.visible=false
	for c in n.get_children():hide_deep(c)
func _initialize():call_deferred("go")
func go():
	DirAccess.make_dir_recursive_absolute("/tmp/v31")
	world=load("res://world/Mountain.tscn").instantiate()
	root.add_child(world)
	p=world.get_node("Climber")
	p.override_input=true
	cam=Camera3D.new();cam.fov=38;world.add_child(cam);cam.current=true
	await frames(30)
	for c in world.get_children():
		if c.name in ["Climber","Camera"]:continue
		hide_deep(c)
	var ground=MeshInstance3D.new()
	var pm=PlaneMesh.new();pm.size=Vector2(40,40);ground.mesh=pm
	var gm=StandardMaterial3D.new();gm.albedo_color=Color("b8a06a");ground.material_override=gm
	ground.position=Vector3(0,-0.01,0);world.add_child(ground)
	var editor=world.get_node("EditorUI")
	# хват девочки крупно: idle/run/удар, меч в правой руке
	editor.state.gender=1;editor.apply_all()
	p.weapon_taken=true;p.weapon_equipped=true;p.bag_ground=false;p.sync_weapon()
	p.global_position=Vector3(0,0.03,2);p.model.rotation.y=PI;p.velocity=Vector3.ZERO
	await frames(25)
	await shot("grip_girl_idle",-1.15,0.75,0.25,0.92)
	p.drive=Vector3(0,0,-1);p.fast=true
	await frames(45)
	await shot("grip_girl_run",-1.5,0.9,0.35,0.95)
	p.drive=Vector3.ZERO;p.fast=false
	await frames(30)
	p.try_attack()
	await frames(14)
	await shot("grip_girl_attack",-1.6,1.1,0.45,1.0)
	await frames(60)
	# верёвка/пояс/полотенчики оба аватара: idle(носочки), walk, run, jump, sit, удар
	for g in [1,0]:
		var tag="girl" if g==1 else "boy"
		editor.state.gender=g;editor.apply_all()
		p.global_position=Vector3(0,0.03,2);p.model.rotation.y=PI;p.velocity=Vector3.ZERO;p.sitting=false
		await frames(25)
		await shot("rope_"+tag+"_idle",0.9,1.9,0.35,0.82)
		p.drive=Vector3(0,0,-1);p.fast=false
		await frames(40)
		await shot("rope_"+tag+"_walk",0.9,1.9,0.35,0.82)
		p.fast=true
		await frames(45)
		await shot("rope_"+tag+"_run",0.9,1.9,0.35,0.82)
		p.drive=Vector3.ZERO;p.fast=false
		await frames(25)
		p.jump_buf=0.19
		await frames(16)
		await shot("rope_"+tag+"_jump",0.9,1.9,0.45,0.95)
		await frames(60)
		p.toggle_sit()
		await frames(55)
		await shot("rope_"+tag+"_sit",1.4,1.7,0.55,0.55)
		p.toggle_sit()
		await frames(55)
		p.try_attack()
		await frames(14)
		await shot("rope_"+tag+"_attack",0.9,1.9,0.4,0.85)
		await frames(60)
	# кисть спереди не дублируется сзади; сзади рисуется симметрично
	editor.state.gender=1;editor.apply_all()
	editor.state.brush="ffffff"
	editor.marks_img.fill(Color(0,0,0,0));editor.marks_back_img.fill(Color(0,0,0,0))
	editor.asymmetric=false;editor.erase=false
	editor.stroke_segment(Vector2(160,120),Vector2(175,210),1)
	editor.stroke_segment(Vector2(175,210),Vector2(160,300),1)
	editor.upload_marks()
	p.global_position=Vector3(0,0.03,2);p.model.rotation.y=PI;p.velocity=Vector3.ZERO;p.sitting=false
	p.ap.play("Idle");p.ap.seek(0.0,true);p.ap.pause()
	await frames(15)
	await shot("brush_front_only_front",0.0,1.55,0.5,1.45)
	await shot("brush_front_only_back",0.0,-1.55,0.5,1.45)
	editor.stroke_segment(Vector2(160,120),Vector2(175,210),-1)
	editor.stroke_segment(Vector2(175,210),Vector2(160,300),-1)
	editor.upload_marks()
	await frames(10)
	await shot("brush_back_drawn_back",0.0,-1.55,0.5,1.45)
	await shot("brush_back_drawn_front",0.0,1.55,0.5,1.45)
	editor.marks_img.fill(Color(0,0,0,0));editor.marks_back_img.fill(Color(0,0,0,0));editor.upload_marks()
	p.ap.play("Idle")
	quit(0)
