extends SceneTree
var world;var p;var cam:Camera3D;var editor
func frames(n):
	for i in n:await physics_frame
func shot(name):
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("/tmp/v35shots")
	root.get_texture().get_image().save_png("/tmp/v35shots/"+name+".png")
	print("shot ",name," anim=",p.ap.current_animation," pos=",p.ap.current_animation_position)
func view(target:Vector3,offset:Vector3,fov=42.0):
	cam.current=true;cam.fov=fov;cam.global_position=target+offset;cam.look_at(target)
func _initialize():call_deferred("go")
func go():
	world=load("res://world/Mountain.tscn").instantiate();root.add_child(world)
	p=world.get_node("Climber");editor=world.get_node("EditorUI");p.override_input=true
	cam=Camera3D.new();root.add_child(cam)
	var sun=DirectionalLight3D.new();sun.rotation_degrees=Vector3(-50,30,0);sun.light_energy=1.6;root.add_child(sun)
	await frames(40)
	for c in world.get_children():
		if c!=p and c is Node3D:c.visible=false
	for n in ["ChatUI","EditorUI"]:
		var ui=world.get_node_or_null(n)
		if ui:ui.visible=false
	p.global_position=Vector3(0,0.03,2);p.model.rotation.y=PI;p.velocity=Vector3.ZERO
	editor.state.gender=1;editor.state.skin="b565a7";editor.state.hair="c96f2e";editor.state.shorts="c96f2e";editor.apply_all()
	p.weapon_equipped=false;p.sync_weapon()
	p.ap.play("Idle");await frames(25)
	# тело/топик крупно: спереди, сбоку, сзади (модель повёрнута PI, лицо в -Z)
	var torso=p.global_position+Vector3(0,1.18,0)
	view(torso,Vector3(0.05,0.10,-1.55),38);await shot("girl-top-front")
	view(torso,Vector3(-1.55,0.10,-0.15),38);await shot("girl-top-side")
	view(torso,Vector3(-0.05,0.10,1.55),38);await shot("girl-top-back")
	view(p.global_position+Vector3(0,0.95,0),Vector3(0.35,0.25,-2.4),42);await shot("girl-full-front")
	view(p.global_position+Vector3(0,0.82,0),Vector3(0.15,0.30,-1.45),40);await shot("girl-towels-front")
	view(p.global_position+Vector3(0,0.82,0),Vector3(-0.15,0.30,1.45),40);await shot("girl-towels-back")
	# присядка: Crouch (стоит в присяде) и Sneak (идёт в присяде), оба аватара
	for g in [1,0]:
		editor.state.gender=g;editor.apply_all();p.weapon_equipped=false;p.sync_weapon()
		var tag="girl" if g==1 else "boy"
		p.global_position=Vector3(0,0.03,2);p.model.rotation.y=PI;p.velocity=Vector3.ZERO
		p.drive=Vector3.ZERO;p.force_duck=true;await frames(45)
		view(p.global_position+Vector3(0,0.62,0),Vector3(0.25,0.35,-2.5),42);await shot(tag+"-crouch-front")
		view(p.global_position+Vector3(0,0.62,0),Vector3(-2.5,0.35,-0.25),42);await shot(tag+"-crouch-side")
		view(p.global_position+Vector3(0,0.55,0),Vector3(0.55,0.55,-1.35),40);await shot(tag+"-crouch-shorts-front")
		p.drive=Vector3(0,0,-1)
		for i in 3:
			await frames(16)
			view(p.global_position+Vector3(0,0.62,0),Vector3(-2.5,0.35,-0.25),42);await shot(tag+"-sneak-side-%d"%i)
		view(p.global_position+Vector3(0,0.62,0),Vector3(0.25,0.35,-2.5),42);await shot(tag+"-sneak-front")
	p.force_duck=false;p.drive=Vector3.ZERO
	# руки крупно, попа сзади idle/run, девочка
	editor.state.gender=1;editor.apply_all();p.weapon_equipped=false;p.sync_weapon()
	p.global_position=Vector3(0,0.03,2);p.model.rotation.y=PI;p.velocity=Vector3.ZERO;p.ap.play("Idle");await frames(25)
	view(p.global_position+Vector3(-0.55,0.95,0),Vector3(-0.55,0.25,-0.85),36);await shot("girl-hand-left")
	view(p.global_position+Vector3(0.55,0.95,0),Vector3(0.55,0.25,-0.85),36);await shot("girl-hand-right")
	view(p.global_position+Vector3(0,0.82,0),Vector3(0.1,0.35,1.5),40);await shot("girl-butt-back-idle")
	p.drive=Vector3(0,0,-1);p.fast=true;await frames(50)
	view(p.global_position+Vector3(0,0.82,0),Vector3(0.15,0.35,1.7),40);await shot("girl-butt-back-run")
	p.drive=Vector3.ZERO;p.fast=false
	print("CAPTURE V35 DONE")
	quit()
