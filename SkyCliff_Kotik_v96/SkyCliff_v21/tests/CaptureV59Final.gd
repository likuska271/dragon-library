extends SceneTree
var world;var p;var cam:Camera3D
func frames(n):
	for i in n:await physics_frame
func shot(name):
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("/tmp/v59final")
	root.get_texture().get_image().save_png("/tmp/v59final/"+name+".png")
	print("shot ",name)
func view(t,o,fov=40.):
	cam.current=true;cam.fov=fov;cam.global_position=t+o;cam.look_at(t)
func _initialize():call_deferred("go")
func go():
	world=load("res://world/Mountain.tscn").instantiate();root.add_child(world)
	p=world.get_node("Climber");p.override_input=true
	cam=Camera3D.new();cam.far=500;root.add_child(cam)
	await frames(40)
	var ed=world.get_node("EditorUI");ed.close_editor()
	for n in ["ChatUI","BagUI","SkillsUI"]:
		var ui=world.get_node_or_null(n)
		if ui:ui.visible=false
	ed.state.gender=0;ed.state.skin="8a6d8f";ed.state.hair_style=3;ed.apply_all()
	p.weapon_equipped=false;p.sync_weapon()
	# лицо мальчика крупно: рот
	for mode in ["idle","crouch"]:
		p.global_position=Vector3(0,.03,2);p.model.rotation.y=PI;p.velocity=Vector3.ZERO;p.drive=Vector3.ZERO
		p.force_duck=mode=="crouch"
		await frames(55)
		var hy=1.58 if mode=="idle" else 1.30
		view(p.global_position+Vector3(0,hy,0),Vector3(.14,.05,-.72),34);await shot("boy-"+mode+"-mouth")
		view(p.global_position+Vector3(0,hy,0),Vector3(-.62,.05,-.36),34);await shot("boy-"+mode+"-mouth-side")
	p.force_duck=false
	# царапины на манекене тем же механизмом, что удар мечом
	var scars=load("res://weapons/Scars.gd").new()
	var torso=world.dummy_swing.get_child(0)
	for k in 3:
		scars.motion=Vector3(.3,-1,.15).normalized()
		var c=torso.global_position+Vector3(.35,.12-.16*k,.1-.08*k)
		scars.target(world.dummy_swing.get_children(),c+Vector3(.6,.25,0),c-Vector3(.6,.25,0),c,torso.global_position,false)
	print("torso cuts ",torso.get_meta("cut_count",0))
	view(world.DUMMY_POS+Vector3(0,.95,0),Vector3(1.5,.5,1.1),40);await frames(3);await shot("dummy-scars")
	# трава долины новым масштабом + эффект сумки
	p.global_position=Vector3(-34,1,6);p.velocity=Vector3.ZERO
	await frames(30)
	view(Vector3(-34,.4,6),Vector3(2.6,3.2,3.4),46);await frames(3);await shot("valley-grass")
	world.bag_fx(Vector3(-34,.45,6))
	await frames(8)
	view(Vector3(-34,.45,6),Vector3(1.4,.9,1.8),42);await shot("bag-fx")
	world.blood_fx(Vector3(-34,.8,6),Vector3(.7,.25,-.4))
	await frames(7)
	view(Vector3(-34,.75,6),Vector3(1.2,.55,1.6),42);await shot("blood")
	# скелет: пропорции, ходьба, удар мечом
	var skel=load("res://actors/skeleton/Skeleton.gd").new()
	skel.kind="Warrior";skel.hero=p;world.add_child(skel)
	skel.global_position=world.valley.ground(-31.5,6) if world.get("valley") else Vector3(-31.5,0,6)
	skel.awake=true;skel.rise=1.0;skel.walking=true
	await frames(20)
	view(skel.global_position+Vector3(0,.75,0),Vector3(1.6,.55,2.2),42);await shot("skeleton-walk")
	skel.walking=false;skel.swing_kind=1;skel.swing=.32
	await frames(3)
	view(skel.global_position+Vector3(0,.75,0),Vector3(1.6,.55,2.2),42);await shot("skeleton-swing")
	print("CAPTURE V59 FINAL DONE")
	quit()
