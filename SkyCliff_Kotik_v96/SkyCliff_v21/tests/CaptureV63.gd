extends SceneTree
# v60: дымка ночью не чёрная, скелеты без перекоса и без крови,
# кровь красная на кабанах (лёгкий MultiMesh), янтарная жижа энтов,
# меч заткнут за верёвку пояса без ножен.
var world;var p;var cam:Camera3D
var failures:=0
func check(c:bool,label:String):
	print("OK " if c else "FAIL ",label)
	if not c:failures+=1
func frames(n):
	for i in n:await physics_frame
func shot(name):
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("/tmp/v63")
	root.get_texture().get_image().save_png("/tmp/v63/"+name+".png")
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
	# --- меч за верёвкой ---
	p.weapon_equipped=true;p.draw_t=0.0;p.sync_weapon()
	p.global_position=Vector3(0,.03,2);p.model.rotation.y=PI;p.velocity=Vector3.ZERO;p.drive=Vector3.ZERO
	await frames(30)
	check(p.scabbard.visible and p.scabbard_sword.visible,"sword tucked in rope visible")
	var sk=p.model.get_node("Char/Skeleton3D")
	var wrap_pos=(sk.global_transform*sk.get_bone_global_pose(sk.find_bone("Wrap06"))).origin
	var dist=p.scabbard.global_position.distance_to(wrap_pos)
	print("scabbard-to-rope dist ",dist)
	check(dist<.09,"sword at belt rope Wrap06")
	view(p.global_position+Vector3(0,.85,0),Vector3(-1.15,.35,-1.15),40);await shot("sword-rope")
	view(p.global_position+Vector3(-.18,.92,0),Vector3(-.75,.22,-.75),36);await shot("sword-rope-close")
	# --- AO под стопами ---
	check(p.foot_ao.size()==2,"foot AO two spots")
	view(p.global_position+Vector3(0,.12,0),Vector3(.75,.85,-.95),42);await shot("foot-ao")
	# --- магическая кисть: мягкое emission ---
	var pe=ed.skin_mat.shader.code
	check(pe.contains("pattern_emission : hint_range(0.0, 4.0) = 1.18"),"brush emission soft 1.18")
	for yy in range(150,330):
		for xx in range(246,266):
			ed.marks_img.set_pixel(xx,yy,Color(1,.85,.45,1))
	ed.marks_tex.update(ed.marks_img)
	await frames(10)
	view(p.global_position+Vector3(0,1.52,0),Vector3(.12,.04,-.78),36);await shot("brush-emission")
	# --- планета без блура: чёткий край диска ---
	var cyc=world.cycle
	var found=false
	for step in 144:
		cyc.elapsed=cyc.PERIOD*float(step)/144.0;cyc.apply()
		if cyc.planet_el_deg>18.0 and cyc.sun_el_deg>5.0 and cyc.planet_sep_deg>28.0:
			found=true;break
	check(found,"planet up sampled")
	print("planet el ",cyc.planet_el_deg," sep ",cyc.planet_sep_deg)
	cyc.speed=0.0;cyc.apply()
	cam.current=true;cam.fov=42;cam.global_position=Vector3(0,2.5,14)
	cam.look_at(cam.global_position+cyc.planet_dir*100.0)
	await frames(3);await shot("planet-sharp")
	cyc.elapsed=0.0;cyc.speed=1.0;cyc.apply()
	# --- скелет: ходьба и удар без перекоса, крови нет ---
	var skel=load("res://actors/skeleton/Skeleton.gd").new()
	skel.kind="Warrior";skel.hero=p;world.add_child(skel)
	skel.global_position=Vector3(-31.5,world.valley.ground(-31.5,6).y,6)
	skel.awake=true;skel.rise=1.0;skel.walking=true
	check(skel.blood_kind=="none","skeleton blood_kind none")
	var ent=load("res://actors/skeleton/Ent.gd").new()
	check(ent.blood_kind=="amber","ent blood_kind amber")
	ent.free()
	await frames(20)
	view(skel.global_position+Vector3(0,.75,0),Vector3(1.6,.55,2.2),42);await shot("skeleton-walk")
	for kind in [1,2]:
		skel.walking=false;skel.swing_kind=kind;skel.swing=.32
		await frames(3)
		var roll=absf(skel.j.chest.rotation.z)
		print("swing kind ",kind," chest roll ",roll," yaw ",skel.j.chest.rotation.y)
		check(roll<.12,"skeleton chest not skewed kind %d"%kind)
		view(skel.global_position+Vector3(0,.75,0),Vector3(1.6,.55,2.2),42);await shot("skeleton-swing%d"%kind)
	var before=world.get_child_count()
	world.blood_fx(skel.global_position+Vector3(0,1,0),Vector3.RIGHT,"none")
	check(world.get_child_count()==before,"no blood node for skeleton")
	# --- кровь красная / жижа янтарная, лёгкая ---
	world.blood_fx(Vector3(-34,.85,6),Vector3(.7,.25,-.4),"red")
	await frames(6)
	var blood=null
	for c in world.get_children():
		if c.name=="Blood":blood=c
	check(blood!=null,"red blood spawned")
	if blood:
		var mmis=blood.find_children("*","MultiMeshInstance3D",true,false)
		print("blood multimesh nodes ",mmis.size()," drops ",blood.drops.size())
		check(mmis.size()==1 and blood.drops.size()<=24,"blood one draw call, <=24 drops")
	view(Vector3(-34,.75,6),Vector3(1.2,.55,1.6),42);await shot("blood-red")
	await frames(28)
	world.blood_fx(Vector3(-30,.85,6),Vector3(.7,.25,-.4),"amber")
	await frames(6)
	view(Vector3(-30,.75,6),Vector3(1.2,.55,1.6),42);await shot("sap-amber")
	# --- дымка ночью не чёрная ---
	world.cycle.sun_energy=0.0;world.cycle.ambient_energy=.055
	world.cycle.ambient_color=Color("4a3a4e")
	world.puff(Vector3(-26,.15,6));world.puff(Vector3(-25.7,.15,6.2));world.puff(Vector3(-26.3,.15,5.8))
	await frames(2)
	var puff=null
	for c in world.get_children():
		if c is CPUParticles3D and c.amount==13:puff=c
	check(puff!=null,"night puff spawned")
	if puff:
		var c0:Color=puff.color_ramp.colors[0]
		print("night dust color ",c0," lum ",c0.get_luminance())
		check(c0.get_luminance()>.16,"night dust not black")
	view(Vector3(-26,.25,6),Vector3(1.3,.7,1.7),42);await shot("dust-night")
	print("CAPTURE V63 DONE FAILURES ",failures)
	quit(failures)
