extends SceneTree
# Топик девочки: замеры кромки по углам, blend Joy не возвращает ткань
# внутрь груди, рендеры крупно спереди/сбоку/сзади/3-4 в позах.
# Минимальная сцена без Mountain (ForestMap параллельно правят).
# Запуск: xvfb-run godot --path . --fixed-fps 60 -s tests/CaptureTopV75.gd
var failures:int=0
var cam:Camera3D
var ap:AnimationPlayer
var body:MeshInstance3D
var sk:Skeleton3D
func chest_c()->Vector3:
	sk.force_update_all_bone_transforms()
	var bi=sk.find_bone("Chest")
	var origin=(sk.global_transform*sk.get_bone_global_pose(bi)).origin
	return origin+Vector3(0,0.02,0)
func check(cond:bool,label:String)->void:
	print("OK " if cond else "FAIL ",label)
	if not cond:failures+=1
func shot(name:String)->void:
	for i in 3:await physics_frame
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("/tmp/topv75")
	root.get_texture().get_image().save_png("/tmp/topv75/"+name+".png")
	print("shot ",name)
func _initialize()->void:call_deferred("go")
func pose(anim:String,frac:float)->void:
	if ap.has_animation(anim):
		ap.play(anim)
		ap.seek(ap.get_animation(anim).length*frac,true)
		ap.pause()
	for i in 6:await physics_frame
func frame(c:Vector3,off:Vector3)->void:
	cam.global_position=c+off
	cam.look_at(c)
func go()->void:
	var scene=Node3D.new()
	root.add_child(scene)
	var we=WorldEnvironment.new()
	var env=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color(0.62,0.74,0.82)
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color(0.85,0.88,0.95)
	env.ambient_light_energy=0.75
	env.tonemap_mode=Environment.TONE_MAPPER_FILMIC
	we.environment=env
	scene.add_child(we)
	var sun=DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-48,-32,0)
	sun.light_energy=1.25
	scene.add_child(sun)
	var ground=MeshInstance3D.new()
	var plane=PlaneMesh.new();plane.size=Vector2(30,30);ground.mesh=plane
	var gm=StandardMaterial3D.new();gm.albedo_color=Color(0.45,0.58,0.38)
	ground.material_override=gm
	scene.add_child(ground)
	var boy=load("res://player/Boy.glb").instantiate()
	scene.add_child(boy)
	var girl=load("res://player/Girl.glb").instantiate()
	var gsk=girl.get_node("Char/Skeleton3D")
	var ed=load("res://ui/Editor.gd").new()
	var girl_body:Mesh=ed.make_girl_top(gsk.get_node("mesh_0_007").mesh,gsk.get_node("mesh_0_007").skin)
	var girl_hair:Mesh=ed.shrink_hair(gsk.get_node("Hair").mesh,0.87)
	var girl_outfit:Mesh=gsk.get_node("Outfit").mesh
	var girl_eyes:Mesh=gsk.get_node("Starlight_008").mesh
	sk=boy.get_node("Char/Skeleton3D")
	body=sk.get_node("mesh_0_007")
	body.mesh=girl_body
	sk.get_node("Hair").mesh=girl_hair
	sk.get_node("Outfit").mesh=girl_outfit
	sk.get_node("Starlight_008").mesh=girl_eyes
	girl.free()
	ap=boy.get_node("AnimationPlayer")
	cam=Camera3D.new();cam.fov=34.0;cam.far=100.0;scene.add_child(cam);cam.current=true
	for i in 10:await physics_frame
	# --- замеры меша топика ---
	check(girl_body.get_blend_shape_count()>0,"girl body blend shapes preserved %d"%girl_body.get_blend_shape_count())
	for si in girl_body.get_surface_count():
		var mat=girl_body.surface_get_material(si)
		if mat==null or mat.resource_name!="Flax":continue
		var arr=girl_body.surface_get_arrays(si)
		var verts:PackedVector3Array=arr[Mesh.ARRAY_VERTEX]
		var blends=girl_body.surface_get_blend_shape_arrays(si)
		var maxdiff=0.0
		if blends.size()>0:
			var bv:PackedVector3Array=blends[0][Mesh.ARRAY_VERTEX]
			for i in mini(bv.size(),verts.size()):
				if verts[i].y>1.05:maxdiff=maxf(maxdiff,(bv[i]-verts[i]).length())
		print("TOP blend-vs-base maxdiff (top verts)=",maxdiff)
		check(maxdiff<0.001,"Joy blend top == base top (no pull inside breast)")
		for a0 in range(0,180,15):
			var lo=9.0;var hi=-9.0;var n=0
			for v in verts:
				if v.y<1.05:continue
				var a=rad_to_deg(atan2(absf(v.x),v.z+0.01))
				if a>=a0 and a<a0+15:
					lo=minf(lo,v.y);hi=maxf(hi,v.y);n+=1
			print("TOPEDGE ang ",a0,"-",a0+15," n=",n," low=",snappedf(lo,0.001)," high=",snappedf(hi,0.001))
		var maxz=-9.0
		for v in verts:
			if v.y>1.15 and v.y<1.4:maxz=maxf(maxz,v.z)
		print("TOP maxz torso=",maxz," (skin breast maxz=0.1263)")
		check(maxz>0.132,"top shell outside breast peak")
	# --- рендеры поз ---
	await pose("Idle",0.5)
	var c=chest_c()
	frame(c,Vector3(0.18,0.06,1.15));await shot("top-idle-front")
	frame(c,Vector3(1.05,0.06,0.35));await shot("top-idle-side")
	frame(c,Vector3(-0.18,0.06,-1.15));await shot("top-idle-back")
	frame(c,Vector3(0.78,0.10,0.78));await shot("top-idle-34")
	if body.get_blend_shape_count()>0:
		body.set_blend_shape_value(0,1.0)
	frame(c,Vector3(0.18,0.06,1.15));await shot("top-joy1-front")
	frame(c,Vector3(1.05,0.06,0.35));await shot("top-joy1-side")
	for anim in ["Walk","Run","ClimbUp","Feed","Pet","Slash","Crouch","Jump"]:
		await pose(anim,0.45)
		c=chest_c()
		frame(c,Vector3(0.35,0.08,1.10));await shot("top-"+anim.to_lower()+"-front")
		frame(c,Vector3(1.08,0.08,0.30));await shot("top-"+anim.to_lower()+"-side")
		if anim=="ClimbUp":
			frame(c,Vector3(-0.30,0.08,-1.10));await shot("top-climbup-back")
	print("FAILURES ",failures)
	quit(failures)
