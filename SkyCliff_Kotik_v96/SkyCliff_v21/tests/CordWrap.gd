extends SceneTree
# Верёвка/полотенчики на носочках (RockIdle): кости Cord/Wrap и вершины
# Outfit относительно таза по фазам клипов + скачок на переходе
# Idle<->RockIdle. Печатает замеры; падает, если на RockIdle кости/верх
# полотенца уезжают от позы Idle или дёргаются на переходе.
var p
var sk
var outfit
var surfaces=[] # {verts,bones,weights,bind_bone[],bind_pose[],name}
var idle_rel={} # bone name -> origin rel Hips in Idle
var failures=[]

func _initialize():call_deferred("go")

func rel_hips(bone:String)->Vector3:
	var hips=sk.get_bone_global_pose(sk.find_bone("Hips"))
	return hips.affine_inverse()*sk.get_bone_global_pose(sk.find_bone(bone)).origin

func skin_vertex(s:int,vi:int,poses:Array)->Vector3:
	var sf=surfaces[s]
	var v:Vector3=sf.verts[vi]
	var out=Vector3.ZERO
	var per=sf.per
	for j in per:
		var w:float=sf.weights[vi*per+j]
		if w<0.0001:continue
		var bi:int=sf.bones[vi*per+j]
		out+=w*(poses[sf.bind_bone[bi]]*sf.bind_pose[bi]*v)
	return out

func go():
	var scene=load("res://world/Mountain.tscn").instantiate()
	root.add_child(scene)
	p=scene.get_node("Climber")
	sk=p.model.get_node("Char/Skeleton3D")
	outfit=sk.get_node("Outfit")
	var ed=scene.get_node_or_null("EditorUI")
	if ed:
		ed.state.gender=1
		ed.apply_all()
	p.set_gender(1)
	p.set_physics_process(false)
	p.ap.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	# поверхности и их surface_id в шейдере ткани
	var skin=outfit.skin
	for s in outfit.mesh.get_surface_count():
		var arr=outfit.mesh.surface_get_arrays(s)
		var mat=outfit.mesh.surface_get_material(s)
		var om=outfit.get_surface_override_material(s)
		var sid=-1.0
		if om is ShaderMaterial:sid=om.get_shader_parameter("surface_id")
		var verts:PackedVector3Array=arr[Mesh.ARRAY_VERTEX]
		var bones=arr[Mesh.ARRAY_BONES]
		var weights=arr[Mesh.ARRAY_WEIGHTS]
		var per=bones.size()/verts.size()
		var bind_bone=[];var bind_pose=[]
		for bi in skin.get_bind_count():
			var bn=skin.get_bind_name(bi)
			bind_bone.append(sk.find_bone(bn) if bn!="" else skin.get_bind_bone(bi))
			bind_pose.append(skin.get_bind_pose(bi))
		surfaces.append({"verts":verts,"bones":bones,"weights":weights,"per":per,
			"bind_bone":bind_bone,"bind_pose":bind_pose,
			"name":mat.resource_name if mat else "?","sid":sid})
		print("surface ",s," material=",surfaces[s].name," surface_id=",sid," verts=",verts.size())
	var bone_names=["Cord0","Cord1","Cord2"]
	for wi in 24:bone_names.append("Wrap%02d"%wi)
	# --- фазы клипов ---
	for clip in ["Idle","RockIdle","Crouch","Run","Walk"]:
		var a=p.ap.get_animation(clip)
		p.ap.play(clip,0)
		# steady-state: пришпилка уже наросла (переход меряется ниже)
		p.balance.cord_pin=1.0 if clip=="RockIdle" else 0.0
		var n=40
		var rel_min={};var rel_max={};var dev_idle=0.;var dev_bone=""
		var hips_y=[9.,-9.]
		# вершины: диапазон rel-hips по фазам (все), отдельно верх сзади
		var v_min=[];var v_max=[]
		for s in surfaces.size():
			v_min.append([]);v_max.append([])
			for vi in surfaces[s].verts.size():
				v_min[s].append(Vector3(9,9,9));v_max[s].append(Vector3(-9,-9,-9))
		for i in n+1:
			p.ap.seek(a.length*i/n,true)
			p.balance._process_modification() # manual seek не запускает modifier stack
			await physics_frame
			var hips=sk.get_bone_global_pose(sk.find_bone("Hips"))
			hips_y=[min(hips_y[0],hips.origin.y),max(hips_y[1],hips.origin.y)]
			for bn in bone_names:
				var r=rel_hips(bn)
				if clip=="Idle" and i==0:idle_rel[bn]=r
				if not rel_min.has(bn):rel_min[bn]=r;rel_max[bn]=r
				rel_min[bn]=rel_min[bn].min(r);rel_max[bn]=rel_max[bn].max(r)
				if idle_rel.has(bn):
					var d=r.distance_to(idle_rel[bn])
					if d>dev_idle:dev_idle=d;dev_bone=bn
			var poses=[]
			for bi in sk.get_bone_count():poses.append(sk.get_bone_global_pose(bi))
			var hinv=hips.affine_inverse()
			for s in surfaces.size():
				for vi in surfaces[s].verts.size():
					var r=hinv*skin_vertex(s,vi,poses)
					v_min[s][vi]=v_min[s][vi].min(r);v_max[s][vi]=v_max[s][vi].max(r)
		var bone_range=0.;var range_bone=""
		for bn in bone_names:
			var rg=(rel_max[bn]-rel_min[bn]).length()
			if rg>bone_range:bone_range=rg;range_bone=bn
		print(clip," hips_y=",snappedf(hips_y[0],.001),"..",snappedf(hips_y[1],.001),
			" bone_dev_vs_idle_max=",snappedf(dev_idle,.0001)," (",dev_bone,")",
			" bone_rel_range_max=",snappedf(bone_range,.0001)," (",range_bone,")")
		for s in surfaces.size():
			var vmax=0.;var back_top=0.
			for vi in surfaces[s].verts.size():
				var rg=(v_max[s][vi]-v_min[s][vi]).length()
				vmax=max(vmax,rg)
				var bv:Vector3=surfaces[s].verts[vi]
				if bv.z<-0.10 and bv.y>0.85:back_top=max(back_top,rg)
			print("  surf",s," ",surfaces[s].name," vert_rel_range_max=",snappedf(vmax,.0001),
				" back_top_range_max=",snappedf(back_top,.0001))
		if clip=="RockIdle":
			if dev_idle>0.004:failures.append("RockIdle bone dev vs Idle "+str(dev_idle))
			# шейдер: гейт заднего полотенца не должен зависеть от hips_y
			# (иначе вершины переключаются за цикл носочков), а surface_id
			# обязан соответствовать материалу, а не индексу поверхности
			var expect={"Mauve":0.0,"Hemp":1.0,"Brass":2.0,"Flax":3.0,"Underwrap":4.0,"Edge":5.0}
			for s2 in surfaces.size():
				if expect.has(surfaces[s2].name) and surfaces[s2].sid!=expect[surfaces[s2].name]:
					failures.append("surface_id "+surfaces[s2].name+"="+str(surfaces[s2].sid))
			var om=outfit.get_surface_override_material(0)
			if om is ShaderMaterial and "uniform float hips_y" in om.shader.code:
				failures.append("cloth shader still gates on hips_y")
			print("  shader gate: bind-space ry, surface_id by material name")
	# --- переходы Idle<->RockIdle с блендом как в игре (.28) ---
	for pair in [["Idle","RockIdle"],["RockIdle","Idle"]]:
		p.balance.cord_pin=1.0 if pair[0]=="RockIdle" else 0.0
		p.ap.play(pair[0],0)
		p.ap.seek(0.5,true)
		p.balance._process_modification()
		await physics_frame
		var prev={}
		for bn in bone_names:prev[bn]=rel_hips(bn)
		p.ap.play(pair[1],.28)
		var jump=0.;var jump_bone=""
		for i in 36: # 0.6 c при 60 fps
			p.ap.advance(1.0/60.0)
			p.balance._process_modification()
			await physics_frame
			for bn in bone_names:
				var r=rel_hips(bn)
				var d=r.distance_to(prev[bn])
				if d>jump:jump=d;jump_bone=bn
				prev[bn]=r
		print("transition ",pair[0],"->",pair[1]," max per-frame bone jump rel hips=",
			snappedf(jump,.0001)," (",jump_bone,")")
		if jump>0.002:failures.append("transition jump "+pair[0]+"->"+pair[1]+" "+str(jump))
	if failures.is_empty():
		print("CordWrap OK")
		quit(0)
	else:
		print("CordWrap FAIL: ",failures)
		quit(1)
