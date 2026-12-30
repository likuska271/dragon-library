extends SceneTree
var failed=0
func check(c,label):
	if not c:failed+=1
	print("OK " if c else "FAIL ",label)
func frames(n):
	for i in n:await physics_frame
func _initialize():call_deferred("go")
func go():
	var world=load("res://world/Mountain.tscn").instantiate();root.add_child(world)
	var p=world.get_node("Climber");p.override_input=true
	await frames(30)
	var editor=world.get_node("EditorUI")
	editor.state.gender=1;editor.apply_all();await frames(10)
	# волосы: sway ограничен миллиметрами, posed-коллизии в шейдере нет
	p.velocity=Vector3(0,0,-7);p.model.rotation.y=PI
	for i in 90:p.hair_physics(1.0/60.0)
	print("hair tip=",p.hair_tip," turn=",p.hair_turn)
	check(p.hair_tip.length()<=0.0081,"hair tip sway <=8mm")
	check(absf(p.hair_turn)<=0.0051,"hair turn lag <=5mm")
	var hm=editor.hair_node.get_surface_override_material(0)
	check(hm is ShaderMaterial and not ("push_out" in hm.shader.code),"no posed collision push_out in hair shader")
	check("smoothstep(0.55, 1.0, w)" in hm.shader.code,"only hair tips move")
	# топик полосой и живот открыт: cloth-треугольники тела только
	# в полосе топика и шортиках, между ними кожи нет ткани
	var mesh=editor.body.mesh
	var cloth=mesh.surface_get_arrays(1)
	var verts:PackedVector3Array=cloth[Mesh.ARRAY_VERTEX]
	var idx:PackedInt32Array=cloth[Mesh.ARRAY_INDEX]
	var bad=0;var top=0
	for t in range(0,idx.size(),3):
		var c=(verts[idx[t]]+verts[idx[t+1]]+verts[idx[t+2]])/3.0
		if c.y>0.99 and not (c.y>=1.20 and c.y<=1.36):bad+=1
		if c.y>=1.20 and c.y<=1.36:top+=1
	print("cloth tris bad=",bad," top=",top)
	check(bad==0 and top>500,"top band only, belly open")
	# палец: кисть девочки полная как у мальчика (мизинец не обрезан)
	var skin=mesh.surface_get_arrays(0)
	var sv:PackedVector3Array=skin[Mesh.ARRAY_VERTEX]
	var maxx=0.0
	for v in sv:
		if v.y>0.9 and v.y<1.13:maxx=maxf(maxx,absf(v.x))
	print("girl hand maxx=",maxx)
	check(maxx>0.725,"girl finger tip restored")
	# костёр: переход в сидение без SitDown заново
	world.craft_time=0.4
	p.global_position=Vector3(0,0.03,2);p.model.rotation.y=PI;p.velocity=Vector3.ZERO
	world.craft_campfire(p)
	await frames(80)
	print("after craft anim=",p.ap.current_animation," sitting=",p.sitting," fade=",p.craft_fade)
	check(p.sitting and p.ap.current_animation=="Seated","craft ends seated, no stand/sit again")
	print("V33 FAILED=",failed)
	quit(1 if failed else 0)
