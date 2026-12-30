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
	var target=p.global_position+f*0.2+Vector3.UP*target_h
	cam.global_position=target+r*side+f*front+Vector3.UP*height
	cam.look_at(target)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/v31/"+name+".png")
	print("shot ",name," dodge_t=",p.dodge_t," hp=",p.hp)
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
	cam=Camera3D.new();cam.fov=40;world.add_child(cam);cam.current=true
	await frames(30)
	for c in world.get_children():
		if c.name in ["Climber","Camera"]:continue
		hide_deep(c)
	var ground=MeshInstance3D.new()
	var pm=PlaneMesh.new();pm.size=Vector2(30,30);ground.mesh=pm
	var gm=StandardMaterial3D.new();gm.albedo_color=Color("b8a06a");ground.material_override=gm
	ground.position=Vector3(p.global_position.x,-0.01,p.global_position.z);world.add_child(ground)
	var editor=world.get_node("EditorUI")
	var sk=world.get_node("Skills")
	# свиток скиллов с древним шрифтом и ловкостью
	sk.values["agility"]=12.4;sk.values["sword"]=34.5;sk.values["toughness"]=8.2
	sk.toggle()
	await frames(5)
	await process_frame
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/v31/skills_scroll.png")
	print("shot skills_scroll")
	sk.toggle()
	# отскок оба аватара, сбоку и спереди, середина и приземление
	for g in [1,0]:
		var tag="girl" if g==1 else "boy"
		editor.state.gender=g;editor.apply_all()
		p.hp=100.0;p.hit_cd=0.0;p.dodge_roll=0.0
		sk.values["agility"]=80.0
		p.global_position=Vector3(0,0.03,2);p.model.rotation.y=PI;p.velocity=Vector3.ZERO
		p.facing=Vector3(0,0,-1)
		await frames(20)
		p.shove(Vector3(0,0,1))
		Engine.time_scale=0.12
		await frames(7)
		await shot("dodge_"+tag+"_mid_side",3.0,0.3,0.7)
		await shot("dodge_"+tag+"_mid_front",0.0,3.2,0.8)
		Engine.time_scale=1.0
		await frames(10)
		await shot("dodge_"+tag+"_land_side",3.0,0.3,0.7)
		await frames(40)
	p.dodge_roll=-1.0
	# кисть: шея/грудь/плечи, штрих слева — зеркало справа, оба аватара
	for g in [1,0]:
		var tag="girl" if g==1 else "boy"
		editor.state.gender=g;editor.apply_all()
		editor.state.brush="ffffff"
		editor.marks_img.fill(Color(0,0,0,0));editor.asymmetric=false;editor.erase=false
		# вертикальный штрих по шее-груди слева от оси и дуга по плечу
		var prev=Vector2(editor.face_axis_x(330.0)-38,330)
		for y in range(350,501,18):
			var pt=Vector2(editor.face_axis_x(float(y))-38+6*sin(y*0.05),float(y))
			editor.stroke_segment(prev,pt);prev=pt
		editor.stroke_segment(Vector2(editor.face_axis_x(420.0)-120,400),Vector2(editor.face_axis_x(450.0)-150,445))
		editor.stroke_segment(Vector2(editor.face_axis_x(450.0)-150,445),Vector2(editor.face_axis_x(480.0)-130,485))
		editor.upload_marks()
		p.sitting=false;p.global_position=Vector3(0,0.03,2);p.model.rotation.y=PI;p.velocity=Vector3.ZERO
		p.ap.play("Idle");p.ap.seek(0.0,true);p.ap.pause()
		await frames(15)
		await shot("brush_body_"+tag,0.0,1.7,0.35,1.28)
		editor.marks_img.fill(Color(0,0,0,0));editor.upload_marks()
		p.ap.play("Idle")
	# волосы: idle сзади крупно (кончики) и бег сзади серия
	editor.state.gender=1;editor.apply_all()
	p.global_position=Vector3(0,0.03,2);p.model.rotation.y=PI;p.velocity=Vector3.ZERO
	await frames(20)
	await shot("hair_idle_back",0.0,-1.6,0.45,1.62)
	await shot("hair_idle_below",0.7,-1.5,-0.25,1.55)
	p.drive=Vector3(0,0,-1);p.fast=true
	for i in 4:
		await frames(22)
		await shot("hair_run_back_"+str(i),0.0,-2.6,0.55,1.15)
	p.drive=Vector3.ZERO;p.fast=false
	# костёр крупно: ладони по обе стороны палки, меч рядом на земле
	p.weapon_taken=true;p.weapon_equipped=true;p.bag_ground=false;p.sync_weapon()
	p.global_position=Vector3(0,0.03,2);p.model.rotation.y=PI;p.velocity=Vector3.ZERO;p.sitting=false
	await frames(20)
	world.craft_time=30.0
	world.craft_campfire(p)
	await frames(90)
	await shot("craft_hands_close",1.15,1.15,0.55,0.62)
	await shot("craft_hands_front",0.0,1.9,0.75,0.62)
	await shot("craft_sword_side",2.6,0.4,0.9,0.45)
	world.craft_time=0.01
	await frames(90)
	# смерть девочки по фазам: колени, перекат, труп, свечение, исчезновение
	editor.state.gender=1;editor.apply_all()
	p.sitting=false;p.craft_weapon_ground=false;p.bag_ground=false;p.sync_weapon()
	p.global_position=Vector3(0,0.03,2);p.model.rotation.y=PI;p.model.rotation.z=0;p.model.position=Vector3.ZERO;p.velocity=Vector3.ZERO;p.hp=100.0
	await frames(20)
	p.die()
	await frames(40)
	await shot("death_girl_knees",2.8,0.8,0.8,0.55)
	await frames(45)
	await shot("death_girl_roll",2.8,0.8,0.9,0.4)
	await frames(60)
	await shot("death_girl_corpse",2.8,0.8,1.0,0.3)
	await frames(110)
	await shot("death_girl_glow",2.8,0.8,1.0,0.3)
	await frames(130)
	await shot("death_girl_fade",2.8,0.8,1.0,0.3)
	print("death_t=",p.death_t," dead=",p.dead)
	quit(0)
