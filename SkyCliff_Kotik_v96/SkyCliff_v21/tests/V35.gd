extends SceneTree
var failed=0
func check(c,label):
	if not c:failed+=1
	print("OK " if c else "FAIL ",label)
func frames(n):
	for i in n:await physics_frame
func band_tris(mesh,surf,lo,hi):
	var a=mesh.surface_get_arrays(surf)
	var v:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
	var idx:PackedInt32Array=a[Mesh.ARRAY_INDEX]
	var n=0
	for t in range(0,idx.size(),3):
		var c=(v[idx[t]]+v[idx[t+1]]+v[idx[t+2]])/3.0
		if c.y>=lo and c.y<=hi and absf(c.x)<0.24:n+=1
	return n
func _initialize():call_deferred("go")
func go():
	var world=load("res://world/Mountain.tscn").instantiate();root.add_child(world)
	var p=world.get_node("Climber");p.override_input=true
	await frames(30)
	var editor=world.get_node("EditorUI")
	editor.state.gender=1;editor.apply_all();await frames(10)
	var mesh=editor.body.mesh
	# тело целое: кожа есть под топиком, на животе и спине/груди выше полосы
	var skin_belly=band_tris(mesh,0,1.02,1.18)
	var skin_top=band_tris(mesh,0,1.20,1.36)
	var skin_above=band_tris(mesh,0,1.37,1.45)
	print("skin belly=",skin_belly," under top=",skin_top," above=",skin_above)
	check(skin_belly>800 and skin_top>800 and skin_above>200,"girl body whole under top/rope, belly and chest")
	# топик только ровной полосой 1.20-1.36, живот открыт
	var cloth=mesh.surface_get_arrays(1)
	var cv:PackedVector3Array=cloth[Mesh.ARRAY_VERTEX]
	var ci:PackedInt32Array=cloth[Mesh.ARRAY_INDEX]
	var bad=0;var top=0
	for t in range(0,ci.size(),3):
		var c=(cv[ci[t]]+cv[ci[t+1]]+cv[ci[t+2]])/3.0
		if c.y>1.05 and not (c.y>=1.195 and c.y<=1.365):bad+=1
		if c.y>=1.20 and c.y<=1.36:top+=1
	print("cloth bad=",bad," top=",top)
	check(bad==0 and top>800,"top even band only, belly open")
	# полотенчики не тянутся за бёдрами (веса Thigh убраны у обоих)
	for g in [1,0]:
		editor.state.gender=g;editor.apply_all();await frames(5)
		var sk=p.model.get_node("Char/Skeleton3D")
		var outfit=sk.get_node("Outfit")
		var thigh_ids=[sk.find_bone("Thigh.L"),sk.find_bone("Thigh.R")]
		var bad_w=0.0
		for surf in [3,4]:
			var a=outfit.mesh.surface_get_arrays(surf)
			var bones=a[Mesh.ARRAY_BONES]
			var weights=a[Mesh.ARRAY_WEIGHTS]
			for i in weights.size():
				if bones[i] in thigh_ids:bad_w+=weights[i]
		print("gender=",g," towel thigh weight=",bad_w)
		check(bad_w<0.01,"towels not pulled by thighs gender=%d"%g)
	# присядка играет у обоих, поза не ломается
	for g in [1,0]:
		editor.state.gender=g;editor.apply_all()
		p.global_position=Vector3(0,0.03,2);p.velocity=Vector3.ZERO
		p.drive=Vector3.ZERO;p.force_duck=true;await frames(40)
		check(p.ap.current_animation=="Crouch" and p.crouched,"crouch plays gender=%d"%g)
		p.drive=Vector3(0,0,-1);await frames(30)
		check(p.ap.current_animation=="Sneak","sneak plays gender=%d"%g)
	p.force_duck=false;p.drive=Vector3.ZERO
	print("V35 FAILED=",failed)
	quit(1 if failed else 0)
