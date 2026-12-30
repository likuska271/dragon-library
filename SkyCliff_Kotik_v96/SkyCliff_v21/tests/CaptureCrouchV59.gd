extends SceneTree
var world;var p;var cam:Camera3D;var editor
var out="/tmp/crouch59"
func frames(n):
	for i in n:await physics_frame
func shot(name):
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(out)
	root.get_texture().get_image().save_png(out+"/"+name+".png")
	print("shot ",name," anim=",p.ap.current_animation," t=",p.ap.current_animation_position," mix=",p.balance.crouch_mix)
func view(target:Vector3,offset:Vector3,fov=40.0):
	cam.current=true;cam.fov=fov;cam.global_position=target+offset;cam.look_at(target)
func _initialize():call_deferred("go")
func go():
	if OS.has_feature("editor"):pass
	var args=OS.get_cmdline_user_args()
	if args.size()>0:out=args[0]
	world=load("res://world/Mountain.tscn").instantiate();root.add_child(world)
	p=world.get_node("Climber");editor=world.get_node("EditorUI");p.override_input=true
	cam=Camera3D.new();cam.far=100;root.add_child(cam)
	await frames(40)
	for c in world.get_children():
		if c!=p and c is Node3D:c.visible=false
	for n in ["ChatUI","EditorUI","BagUI","SkillsUI"]:
		var ui=world.get_node_or_null(n)
		if ui:ui.visible=false
	# нейтральный фон и свет, чтобы ткань читалась
	var we=WorldEnvironment.new();var env=Environment.new()
	env.background_mode=Environment.BG_COLOR;env.background_color=Color(.82,.78,.70)
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color(.75,.78,.85);env.ambient_light_energy=.75
	env.tonemap_mode=Environment.TONE_MAPPER_LINEAR
	we.environment=env;root.add_child(we)
	var sun=DirectionalLight3D.new();sun.rotation_degrees=Vector3(-48,28,0);sun.light_energy=1.35;sun.shadow_enabled=true;root.add_child(sun)
	var ground=MeshInstance3D.new();var pm=PlaneMesh.new();pm.size=Vector2(20,20);ground.mesh=pm
	var gm=StandardMaterial3D.new();gm.albedo_color=Color(.72,.64,.48);ground.material_override=gm
	ground.position=Vector3(0,0,2);root.add_child(ground)
	for g in [1,0]:
		var tag="girl" if g==1 else "boy"
		editor.state.gender=g;editor.state.skin="8a6d8f";editor.state.hair="ebe6db";editor.state.shorts="315a7d";editor.state.hair_style=0
		editor.apply_all();p.weapon_equipped=false;p.sync_weapon()
		for mode in ["idle","crouch","sneak"]:
			p.global_position=Vector3(0,0.03,2);p.model.rotation.y=PI;p.velocity=Vector3.ZERO
			p.drive=Vector3(0,0,-1) if mode=="sneak" else Vector3.ZERO
			p.force_duck=mode!="idle"
			await frames(55 if mode!="sneak" else 35)
			var waist=p.global_position+Vector3(0,.62,0)
			var torso=p.global_position+Vector3(0,.88,0)
			# как у пользователя: сверху-спереди 3/4
			view(p.global_position+Vector3(0,.70,0),Vector3(.85,1.15,-1.85),42);await shot(tag+"-"+mode+"-user34")
			view(waist,Vector3(.18,.22,-1.55),40);await shot(tag+"-"+mode+"-waist-front")
			view(waist,Vector3(-1.55,.22,-.18),40);await shot(tag+"-"+mode+"-waist-side")
			view(waist,Vector3(-.18,.25,1.55),40);await shot(tag+"-"+mode+"-waist-back")
			if mode!="sneak":
				view(p.global_position+Vector3(0,1.30 if mode=="idle" else 1.04,0),Vector3(.14,.10,-.62),34);await shot(tag+"-"+mode+"-face-front")
				view(p.global_position+Vector3(0,1.30 if mode=="idle" else 1.04,0),Vector3(-.55,.08,-.34),34);await shot(tag+"-"+mode+"-face-side")
			if g==1:
				view(torso,Vector3(.15,.12,-1.45),38);await shot(tag+"-"+mode+"-top-front")
				view(torso,Vector3(-1.45,.12,-.15),38);await shot(tag+"-"+mode+"-top-side")
				view(torso,Vector3(-.15,.12,1.45),38);await shot(tag+"-"+mode+"-top-back")
	p.force_duck=false;p.drive=Vector3.ZERO
	print("CAPTURE V59 DONE")
	quit()
