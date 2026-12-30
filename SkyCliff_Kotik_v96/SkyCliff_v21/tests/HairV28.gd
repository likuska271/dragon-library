extends SceneTree
var failed=0
var p
var editor
var cam:Camera3D
var spawn:Vector3
func check(c,label):
	if not c:failed+=1
	print("OK " if c else "FAIL ",label)
func frames(n):
	for i in n:await physics_frame
func shot(name,side=1.0,back=0.35,height=1.75):
	await process_frame
	var f=p.model.global_transform.basis.z;f.y=0;f=f.normalized()
	var r=Vector3.UP.cross(f).normalized()
	var sk=p.model.get_node("Char/Skeleton3D")
	var target=sk.global_transform*sk.get_bone_global_pose(sk.find_bone("Head")).origin+Vector3.UP*.12
	cam.global_position=target+r*side*2.3-f*back+Vector3.UP*(height-1.75)
	cam.look_at(target)
	await RenderingServer.frame_post_draw
	var img=root.get_texture().get_image()
	img.save_png("/tmp/hairv28/"+name+".png")
	print("shot ",name," sway=",p.hair_sway," tip=",p.hair_tip," turn=",p.hair_turn," vel=",p.velocity," anim=",p.ap.current_animation)
func reset():
	p.drive=Vector3.ZERO;p.fast=false;p.sitting=false;p.velocity=Vector3.ZERO
	p.global_position=spawn;p.model.rotation.y=0;p.yaw=0
	p.hair_sway=Vector3.ZERO;p.hair_vel=Vector3.ZERO;p.hair_tip=Vector3.ZERO;p.hair_tip_vel=Vector3.ZERO
	p.hair_turn=0;p.hair_turn_vel=0;p.hair_prev_yaw=0
	await frames(20)
func hide_deep(n):
	if n is MeshInstance3D or n is GPUParticles3D or n is CanvasLayer or n is Label3D:n.visible=false
	for c in n.get_children():hide_deep(c)
func _initialize():call_deferred("go")
func go():
	DirAccess.make_dir_recursive_absolute("/tmp/hairv28")
	var world=load("res://world/Mountain.tscn").instantiate()
	root.add_child(world)
	p=world.get_node("Climber")
	editor=world.get_node("EditorUI")
	p.override_input=true
	cam=Camera3D.new();cam.fov=42;world.add_child(cam);cam.current=true
	# лёгкий фон для кадров: прячем окружение, коллизии остаются
	for c in world.get_children():
		if c.name in ["Climber","Camera"]:continue
		hide_deep(c)
	var sun=DirectionalLight3D.new();sun.rotation_degrees=Vector3(-50,-35,0);world.add_child(sun)
	await frames(30)
	spawn=p.global_position
	print("spawn=",spawn)
	for g in [0,1]:
		var tag="boy" if g==0 else "girl"
		editor.state.gender=g;editor.apply_all()
		await reset()
		await shot(tag+"_idle_side")
		await shot(tag+"_idle_back",0.15,2.6)
		check(p.hair_tip.length()<.01,tag+" idle hair settles")
		# ходьба
		p.drive=Vector3(0,0,1);p.fast=false
		await frames(45)
		await shot(tag+"_walk_side")
		var walk_tip=p.hair_tip.length()
		check(walk_tip>.004 and walk_tip<.045,tag+" walk tip gentle "+str(walk_tip))
		# бег
		await reset();p.drive=Vector3(0,0,1);p.fast=true
		await frames(70)
		await shot(tag+"_run_side")
		var run_tip=p.hair_tip.length()
		check(run_tip>walk_tip and run_tip<.06,tag+" run tip stronger bounded "+str(run_tip))
		# резкий разворот
		p.drive=Vector3(0,0,-1);p.fast=false
		await frames(16)
		await shot(tag+"_turn_side")
		check(absf(p.hair_turn)>.01,tag+" turn lag active "+str(p.hair_turn))
		await frames(45)
		# прыжок
		await reset();p.drive=Vector3(0,0,1);p.fast=false
		await frames(40);p.jump_buf=.15
		await frames(22)
		await shot(tag+"_jump_side")
		check(p.hair_tip.y!=0,tag+" jump vertical sway")
		await frames(80)
		# сидение
		await reset()
		p.sitting=true;p.play_action("SitDown","Seated")
		await frames(70)
		await shot(tag+"_sit_side")
		await shot(tag+"_sit_back",0.15,2.6,1.35)
		check(p.hair_tip.length()<.02,tag+" sit hair calm")
	print("HAIRV28 failed=",failed)
	quit(1 if failed else 0)
