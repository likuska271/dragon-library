extends SceneTree
# v56: папоротники с альфа-маской — кадр крупно в лесу + проверка материала/меша.
var failures:int=0
func check(cond:bool,label:String)->void:
	print("OK " if cond else "FAIL ",label)
	if not cond:failures+=1
func _initialize()->void:call_deferred("go")
func go()->void:
	var world:Node=load("res://world/Mountain.tscn").instantiate()
	root.add_child(world)
	var p:Node3D=world.get_node("Climber")
	p.override_input=true
	for i in 25:await physics_frame
	var ed:Node=world.get_node_or_null("EditorUI")
	if ed:ed.close_editor()
	world.cycle.elapsed=0.0; world.cycle.apply()
	# найти MultiMesh папоротников по текстуре маски
	var fern_mm:MultiMeshInstance3D=null
	for n in world.valley.get_children():
		if n is MultiMeshInstance3D:
			var m:Material=n.material_override
			if m is StandardMaterial3D and m.albedo_texture!=null and m.albedo_texture.resource_path.ends_with("fern.png"):
				fern_mm=n; break
	check(fern_mm!=null,"fern multimesh with alpha mask found")
	if fern_mm==null:
		print("FAILURES ",failures); quit(failures); return
	var mat:StandardMaterial3D=fern_mm.material_override
	check(mat.transparency==BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR,"alpha scissor transparency on")
	check(fern_mm.multimesh.instance_count>=400,"fern instances %d"%fern_mm.multimesh.instance_count)
	var arrays:Array=fern_mm.multimesh.mesh.surface_get_arrays(0)
	var uvs:PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV]
	check(uvs.size()>0,"fern mesh has UVs %d"%uvs.size())
	# ближайший к лесной тропе куст — камера крупно на него
	var best:Vector3=Vector3.ZERO; var best_d:float=1e9
	for i in fern_mm.multimesh.instance_count:
		var t:Transform3D=fern_mm.multimesh.get_instance_transform(i)
		var pos:Vector3=fern_mm.global_transform*t.origin
		var d:float=pos.distance_to(Vector3(-132,2,0))
		if d<best_d:best_d=d; best=pos
	print("fern at ",best)
	var cam:=Camera3D.new(); cam.far=300; cam.fov=45; root.add_child(cam); cam.current=true
	cam.global_position=best+Vector3(1.7,1.15,2.1)
	cam.look_at(best+Vector3(0,.32,0))
	for i in 6:await physics_frame
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("/tmp/v56")
	root.get_texture().get_image().save_png("/tmp/v56/fern-alpha.png")
	print("shot fern-alpha")
	# земля ландшафта: стартовый луг, тропа долины, лес
	cam.global_position=Vector3(3.5,2.6,9.5); cam.look_at(Vector3(-2,0,2))
	for i in 5:await physics_frame
	await RenderingServer.frame_post_draw; await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/v56/ground-meadow.png"); print("shot ground-meadow")
	cam.global_position=Vector3(-58,3.4,7.5); cam.look_at(Vector3(-70,.8,-1))
	for i in 5:await physics_frame
	await RenderingServer.frame_post_draw; await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/v56/ground-valley.png"); print("shot ground-valley")
	print("FAILURES ",failures)
	quit(failures)
