extends SceneTree
var failures:int=0
func check(c:bool,l:String)->void:
	print("OK " if c else "FAIL ",l)
	if not c:failures+=1
func _initialize()->void:call_deferred("go")
func go()->void:
	var w=load("res://world/vale/Vale.tscn").instantiate()
	w.get_node("Vale").sight=2
	root.add_child(w)
	var hero=w.get_node("Climber")
	hero.override_input=true
	for i in 16:await physics_frame
	# --- пинок трупа с анимацией (SkyCliff_Kick_v8) ---
	var pipe=null
	for foe in w.forest.foes:
		if foe.get_script() and foe.get_script().resource_path.ends_with("Boar.gd"):
			pipe=foe; break
	pipe.hp=0
	var pp:Vector3=pipe.global_position
	hero.global_position=Vector3(pp.x,pp.y+0.1,pp.z+1.15)
	hero.velocity=Vector3.ZERO
	hero.facing=Vector3(0,0,-1)
	hero.yaw=0.0
	hero.model.rotation.y=PI
	check(hero.start_kick(),"kick animation starts")
	check(hero.kick_t>=0.0,"kick_t running")
	for i in 200:await physics_frame
	var moved:float=pipe.global_position.distance_to(pp)
	check(moved>1.2,"corpse kicked away moved=%.2f"%moved)
	check(hero.kick_struck,"kick struck at mid-animation")
	# --- коллизии монстров: герой внутри скелета/кабана выталкивается ---
	for foe in w.forest.foes:
		if foe.get_script() and foe.get_script().resource_path.ends_with("Skeleton.gd"):
			hero.global_position=foe.global_position+Vector3(0,0.15,0)
			hero.velocity=Vector3.ZERO
			for i in 6:await physics_frame
			var d=Vector2(hero.global_position.x-foe.global_position.x,hero.global_position.z-foe.global_position.z).length()
			check(d>=0.62,"skeleton solid, hero pushed out d=%.2f"%d)
			break
	for foe in w.forest.foes:
		if foe.get_script() and foe.get_script().resource_path.ends_with("Boar.gd") and foe.hp>0:
			hero.global_position=foe.global_position+Vector3(0,0.15,0)
			hero.velocity=Vector3.ZERO
			for i in 6:await physics_frame
			var d2=Vector2(hero.global_position.x-foe.global_position.x,hero.global_position.z-foe.global_position.z).length()
			check(d2>=1.0,"boar solid, hero pushed out d=%.2f"%d2)
			break
	# --- починенный топик девочки на месте ---
	var editor=w.get_node("EditorUI")
	editor.state.gender=1
	editor.apply_gender()
	check(hero.gender==1,"girl selected")
	var body=hero.model.get_node("Char/Skeleton3D/mesh_0_007")
	var flax=-1
	for si in body.mesh.get_surface_count():
		var m=body.mesh.surface_get_material(si)
		if m and m.resource_name=="Flax":flax=si
	check(flax>=0,"flax top surface present")
	if flax>=0:
		var verts:PackedVector3Array=body.mesh.surface_get_arrays(flax)[Mesh.ARRAY_VERTEX]
		var top_y=0.0; var low_y=9.0
		for v in verts:
			if v.y>1.05:
				top_y=maxf(top_y,v.y); low_y=minf(low_y,v.y)
		# починенный: верх спереди 1.353, низ ровная линия ~1.163-1.171
		check(top_y>1.34 and top_y<1.37,"fixed top upper edge y=%.3f"%top_y)
		check(low_y>1.15 and low_y<1.18,"fixed top lower edge even y=%.3f"%low_y)
	print("FAILURES ",failures)
	quit(failures)
