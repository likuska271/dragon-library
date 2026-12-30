extends SceneTree
var failed=0
func check(c,label):
	if not c:failed+=1
	print("OK " if c else "FAIL ",label)
func frames(n):
	for i in n:await physics_frame
func _initialize():call_deferred("go")
func go():
	var world=load("res://world/Mountain.tscn").instantiate()
	root.add_child(world)
	var p=world.get_node("Climber")
	p.override_input=true
	await frames(30)
	var editor=world.get_node("EditorUI")
	var bag=world.bag_ui
	# 1 редактор: квадратики, нормальные цвета, кислота притягивается
	var total_sw=0
	for k in editor.swatches:total_sw+=editor.swatches[k].size()
	print("swatches=",total_sw)
	check(total_sw==80,"editor palette squares 5x16")
	editor.state.skin="ff00ff";editor.state.hair="00ff00"
	editor.snap_state_colors()
	check(editor.state.skin in editor.PALETTES.skin and editor.state.hair in editor.PALETTES.hair,"acid colors snapped to palette")
	editor.state.skin="4a4468";editor.state.hair="ebe6db";editor.apply_all()
	# 2 палец девочки: геометрия руки как у мальчика, мизинец целый
	editor.state.gender=1;editor.apply_all()
	await frames(10)
	var arrays=editor.body.mesh.surface_get_arrays(0)
	var verts:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	var colors:PackedColorArray=editor.hair_node.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
	var maxx=0.0;var tip=0
	for v in verts:
		if v.y>0.9 and v.y<1.13:
			maxx=maxf(maxx,absf(v.x))
			if absf(v.x)>0.70:tip+=1
	print("girl hand maxx=",maxx," tip verts=",tip)
	check(maxx>0.725 and tip>10,"girl little finger geometry restored")
	# 4 волосы: вес запечён, основание 0, кончики 1
	var wmin=1.0;var wmax=0.0;var wcount=0
	for c in colors:
		wmin=minf(wmin,c.r);wmax=maxf(wmax,c.r)
		if c.r>0.5:wcount+=1
	print("hair weight min=",wmin," max=",wmax," tips=",wcount)
	check(wmin<0.01 and wmax>0.99 and wcount>100,"hair tip weight baked")
	var hm=editor.hair_node.get_surface_override_material(0)
	check(hm is ShaderMaterial and hm.get_shader_parameter("head_pos")!=null,"hair body collision uniforms live")
	# 5 верёвка: Cord/Wrap пришпилены к тазу в RockIdle
	p.ap.play("RockIdle");p.ap.seek(0.7,true)
	await frames(10)
	# модификатор пишет позу для рендера поверх анимации; в headless
	# без отрисовки get_bone_pose показывает анимацию, поэтому зовём
	# модификатор напрямую и меряем сразу после него
	p.balance._process_modification()
	var sk=p.model.get_node("Char/Skeleton3D")
	var rope_err=0.0
	for bn in ["Cord0","Cord1","Cord2","Wrap00","Wrap06","Wrap12","Wrap18"]:
		var bi=sk.find_bone(bn)
		rope_err=maxf(rope_err,sk.get_bone_pose_position(bi).distance_to(sk.get_bone_rest(bi).origin))
	print("rope pose err=",rope_err)
	check(rope_err<0.001,"rope/wrap pinned to hips in RockIdle")
	# HP точные цифры
	check(world.hp_regen_rate(true,false)==3.0,"hp fire standing 3/s")
	check(world.hp_regen_rate(false,true)==1.0,"hp sitting 1/s")
	check(world.hp_regen_rate(true,true)==4.0,"hp sitting at fire 4/s")
	check(world.hp_regen_rate(false,false)==0.25,"hp base standing 0.25/s")
	# HP интеграция: сидя у костра ~4 за секунду
	p.global_position=Vector3(0,0.03,2);p.model.rotation.y=PI;p.velocity=Vector3.ZERO
	p.hp=50.0;p.sitting=true
	var fire=world.build_campfire(p.global_position+Vector3(0,0,-1.2),true)
	await frames(60)
	print("hp after 1s sitting at fire=",p.hp)
	check(p.hp>53.4 and p.hp<54.6,"hp integration sitting at fire ~+4")
	fire.queue_free();world.campfires.erase(fire)
	p.sitting=false;p.hp=100.0
	# 6-7 чат и читы
	var chat=world.get_node("ChatUI")
	check(chat!=null and chat.panel.visible,"chat window exists")
	var ev=InputEventKey.new();ev.physical_keycode=KEY_ENTER;ev.pressed=true
	chat._unhandled_input(ev)
	check(chat.typing and chat.input.visible and p.chat_open,"chat opens on Enter")
	var sticks0=bag.amount[5]
	chat._on_submit("/wood")
	check(bag.amount[5]==sticks0+10,"cheat /wood +10 sticks in bag")
	check(not chat.typing and not p.chat_open,"chat closes after submit")
	var dropped0=world.dropped.size()
	chat._on_submit("/stone")
	print("dropped ",dropped0," -> ",world.dropped.size())
	check(world.dropped.size()==dropped0+10,"cheat /stone spawns 10 stones around")
	chat._on_submit("привет всем")
	var hist="\n".join(chat.messages)
	check("привет всем" in hist and "+10 палок" in hist and "+10 камушков" in hist,"chat history with confirmations")
	# 8 респаун камушков/палочек
	var target=null
	for d in world.dropped:
		if d.id=="stick" and d.get("home")!=null:
			target=d;break
	check(target!=null,"scattered stick has home")
	var home=target.home
	world.collect(target)
	check(world.resource_respawns.size()>=1,"collect schedules respawn")
	var before=world.dropped.size()
	world.tick_resource_respawns(59.0)
	check(world.dropped.size()==before,"no respawn before timer")
	world.tick_resource_respawns(1.5)
	var back=false
	for d in world.dropped:
		if d.id=="stick" and d.get("home")!=null and d.home.distance_to(home)<0.01:
			back=true
	check(back,"stick respawned at home after 60s")
	# сидение пацана: колени/ладони замером
	for g in [0,1]:
		editor.state.gender=g;editor.apply_all()
		p.sitting=true;p.bag_open=false
		p.ap.play("Seated");p.ap.seek(0.5,true)
		await frames(12)
		var kl=sk.get_bone_global_pose(sk.find_bone("Shin.L")).origin
		var kr=sk.get_bone_global_pose(sk.find_bone("Shin.R")).origin
		var hl=sk.get_bone_global_pose(sk.find_bone("Hand.L")).origin
		print("seat gender=",g," kneeL=",kl," kneeR=",kr," handL=",hl)
	p.sitting=false
	print("V32 FAILED=",failed)
	quit(1 if failed else 0)
