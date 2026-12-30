extends SceneTree
# Присед/крадущаяся поза с мечом + полотенчик/шорты между ног.
# Замер по skeleton_updated (после Balance-модификатора), модельное
# пространство: +X влево, +Z вперёд, земля y~0.
# Меч: направление клинка (-basis.x кисти), угол к предплечью,
# высота острия. Ткань: скиннинг вершин Outfit (полотенца/бахрома
# по именам материалов) и шорт тела, расстояние до осей бёдер,
# растяжение рёбер шорт в промежности, расстояние между коленями.
var p
var sk
var recording=""
var samples={} # label -> Array of Dictionary (скаляры)
var cloth={} # label -> агрегированные замеры ткани
var frame_no=0
var failures=[]

func _initialize():call_deferred("go")
func frames(n):
	for i in n:await physics_frame
func gp(n):return sk.get_bone_global_pose(sk.find_bone(n))

func seg_dist(pt:Vector3,a:Vector3,b:Vector3)->float:
	return pt.distance_to(Geometry3D.get_closest_point_to_segment(pt,a,b))

func skin_surfaces(mi)->Array:
	# [{name,verts,bones,weights,per,bind_bone,bind_pose,index}]
	var out=[]
	var skin=mi.skin
	for s in mi.mesh.get_surface_count():
		var arr=mi.mesh.surface_get_arrays(s)
		var mat=mi.mesh.surface_get_material(s)
		var verts:PackedVector3Array=arr[Mesh.ARRAY_VERTEX]
		var bones=arr[Mesh.ARRAY_BONES]
		var bind_bone=[];var bind_pose=[]
		for bi in skin.get_bind_count():
			var bn=skin.get_bind_name(bi)
			bind_bone.append(sk.find_bone(bn) if bn!="" else skin.get_bind_bone(bi))
			bind_pose.append(skin.get_bind_pose(bi))
		out.append({"name":mat.resource_name if mat else "?","verts":verts,
			"bones":bones,"weights":arr[Mesh.ARRAY_WEIGHTS],
			"per":bones.size()/maxi(1,verts.size()),
			"bind_bone":bind_bone,"bind_pose":bind_pose,
			"index":arr[Mesh.ARRAY_INDEX]})
	return out

var outfit_surf=[]
var body_surf=[]

func posed_verts(sf,poses:Array,cloth_lift=false)->Array:
	var out=[]
	out.resize(sf.verts.size())
	for vi in sf.verts.size():
		var v:Vector3=sf.verts[vi]
		if cloth_lift and sf.name in ["Hemp","Flax","Underwrap","Edge","Brass","Mauve"]:
			# реплика crouch_lift v59 из Editor.make_cloth_material
			var cw=1.-smoothstep(0.66,0.97,v.y)
			cw=cw*cw*(3.-2.*cw)
			var front=smoothstep(-0.02,0.14,v.z)
			var back=1.-smoothstep(-0.14,-0.02,v.z)
			var side=clampf(absf(v.x)/0.16,0.,1.)
			v.z+=p.balance.crouch_mix*cw*(0.068*front-0.014*back)
			v.x+=signf(v.x)*p.balance.crouch_mix*cw*0.018*side*(1.-0.6*front)
			v.y+=p.balance.crouch_mix*cw*(0.068*front-0.006*back)
		var acc=Vector3.ZERO
		for j in sf.per:
			var w:float=sf.weights[vi*sf.per+j]
			if w<0.0001:continue
			var bi:int=sf.bones[vi*sf.per+j]
			acc+=w*(poses[sf.bind_bone[bi]]*sf.bind_pose[bi]*v)
		out[vi]=acc
	return out

func cloth_snapshot(label):
	var poses=[]
	for bi in sk.get_bone_count():poses.append(sk.get_bone_global_pose(bi))
	var thigh_l=[gp("Thigh.L").origin,gp("Shin.L").origin]
	var thigh_r=[gp("Thigh.R").origin,gp("Shin.R").origin]
	var hips_y=gp("Hips").origin.y
	var c=cloth.get(label,{"min_dist":9.,"inside82":0,"inside95":0,"towel_n":0,
		"between_n":0,"between_low":9.,"stretch_max":0.,"stretch_p95":0.,
		"snaps":0,"min_dist_between":9.,"by_surf":{},"worst":"","inside_absx":0.,"inside_bindz":0.,"inside_y":0.,"stretch_front_p95":0.,"stretch_front_max":0.})
	# полотенца/бахрома: Hemp(1), Flax(3), Underwrap(4) по Editor.cloth_surface_id
	for sf in outfit_surf:
		if sf.name not in ["Hemp","Flax","Underwrap","Edge"]:continue
		var pv=posed_verts(sf,poses,true)
		for vi in sf.verts.size():
			var bv:Vector3=sf.verts[vi]
			if bv.y>0.92:continue # только низы ниже пояса
			var v:Vector3=pv[vi]
			var d=minf(seg_dist(v,thigh_l[0],thigh_l[1]),seg_dist(v,thigh_r[0],thigh_r[1]))
			c.min_dist=minf(c.min_dist,d)
			c.towel_n+=1
			if d<0.082:
				c.inside82+=1
				var key=sf.name+(" front" if bv.z>=0 else " back")+" y"+str(snappedf(bv.y,.1))
				c.by_surf[key]=c.by_surf.get(key,0)+1
				c.inside_absx+=absf(bv.x);c.inside_bindz+=bv.z;c.inside_y+=v.y
			if d<0.095:c.inside95+=1
			if absf(v.x)<0.06 and v.y<hips_y:
				c.between_n+=1
				c.between_low=minf(c.between_low,v.y)
				c.min_dist_between=minf(c.min_dist_between,d)
	# шорты на теле: поверхности кроме кожи (0), промежность по bind
	var ratios=[];var ratios_front=[]
	for si in range(1,body_surf.size()):
		var sf=body_surf[si]
		var pv=posed_verts(sf,poses)
		var idx=sf.index
		if idx==null or idx.is_empty():continue
		for t in range(0,idx.size()-2,3):
			for e in [[0,1],[1,2],[2,0]]:
				var a:int=idx[t+e[0]];var b:int=idx[t+e[1]]
				var ba:Vector3=sf.verts[a];var bb:Vector3=sf.verts[b]
				if ba.y>0.90 or bb.y>0.90 or ba.y<0.55 or bb.y<0.55:continue
				if absf(ba.x)>0.16 or absf(bb.x)>0.16:continue
				var bind_len=ba.distance_to(bb)
				if bind_len<0.004:continue
				var ratio=pv[a].distance_to(pv[b])/bind_len
				ratios.append(ratio)
				if ba.z>0. and bb.z>0.:ratios_front.append(ratio)
				if ratio>c.stretch_max:
					c.worst="surf="+sf.name+" bind_a="+str(ba.snapped(Vector3.ONE*.001))+" bind_b="+str(bb.snapped(Vector3.ONE*.001))+" posed_a="+str(pv[a].snapped(Vector3.ONE*.001))+" posed_b="+str(pv[b].snapped(Vector3.ONE*.001))
	if not ratios.is_empty():
		ratios.sort()
		c.stretch_max=maxf(c.stretch_max,ratios[-1])
		c.stretch_p95=maxf(c.stretch_p95,ratios[int(ratios.size()*0.95)])
	if not ratios_front.is_empty():
		ratios_front.sort()
		c.stretch_front_max=maxf(c.stretch_front_max,ratios_front[-1])
		c.stretch_front_p95=maxf(c.stretch_front_p95,ratios_front[int(ratios_front.size()*0.95)])
	c.snaps+=1
	cloth[label]=c

func capture():
	if recording=="":return
	frame_no+=1
	var hand=gp("Hand.R")
	var elbow=gp("Forearm.R").origin
	var along=(hand.origin-elbow).normalized()
	var blade=-hand.basis.orthonormalized().x
	var fingers=hand.basis.orthonormalized().y
	var tip=hand.origin+blade*p.weapon_profile.tip
	var knee_l=gp("Shin.L").origin;var knee_r=gp("Shin.R").origin
	# мин. расстояние между осями бёдер (выборка точек)
	var thigh_gap=gp("Thigh.L").origin.lerp(knee_l,.5).distance_to(gp("Thigh.R").origin.lerp(knee_r,.5))
	var s={"anim":str(p.ap.current_animation),
		"hand":hand.origin,"elbow":elbow,"along":along,"blade":blade,
		"angle_fore":rad_to_deg(along.angle_to(blade)),
		"wrist":rad_to_deg(along.angle_to(fingers)),
		"elev":rad_to_deg(asin(clampf(blade.y,-1.,1.))),
		"tip_y":tip.y,"hips_y":gp("Hips").origin.y,
		"knee_dist":knee_l.distance_to(knee_r),"thigh_gap":thigh_gap,
		"carry":p.balance.carry,"fold":p.balance.fold,
		"swing_pitch":p.balance.swing_pitch,"carried":p.balance.carried_pos,"crouch_mix":p.balance.crouch_mix}
	if not samples.has(recording):samples[recording]=[]
	samples[recording].append(s)
	if frame_no%10==0:cloth_snapshot(recording)

func stat(label,key)->Array: # [min,mean,max]
	var arr=samples.get(label,[])
	if arr.is_empty():return [0.,0.,0.]
	var mn=1e9;var mx=-1e9;var sum=0.
	for s in arr:
		mn=minf(mn,s[key]);mx=maxf(mx,s[key]);sum+=s[key]
	return [mn,sum/arr.size(),mx]

func vec_mean(label,key)->Vector3:
	var arr=samples.get(label,[])
	var sum=Vector3.ZERO
	for s in arr:sum+=s[key]
	return sum/maxf(1.,arr.size())

func report(label):
	var arr=samples.get(label,[])
	if arr.is_empty():
		print(label," NO SAMPLES");return
	var blade=vec_mean(label,"blade").normalized()
	var along=vec_mean(label,"along").normalized()
	var hand=vec_mean(label,"hand")
	print("== ",label," anim=",arr[-1].anim," n=",arr.size())
	print("  hand=",hand.snapped(Vector3.ONE*0.001)," elbow=",vec_mean(label,"elbow").snapped(Vector3.ONE*0.001),
		" hips_y=",snappedf(stat(label,"hips_y")[1],.001))
	print("  forearm_dir=",along.snapped(Vector3.ONE*0.001)," blade_dir=",blade.snapped(Vector3.ONE*0.001))
	print("  angle blade-forearm min/mean/max=",stat(label,"angle_fore").map(func(v):return snappedf(v,.1)),
		" wrist bend mean/max=",snappedf(stat(label,"wrist")[1],.1),"/",snappedf(stat(label,"wrist")[2],.1))
	print("  blade elevation deg min/mean/max=",stat(label,"elev").map(func(v):return snappedf(v,.1)),
		" tip_y min/mean=",snappedf(stat(label,"tip_y")[0],.003),"/",snappedf(stat(label,"tip_y")[1],.003))
	print("  knee_dist min/mean=",snappedf(stat(label,"knee_dist")[0],.003),"/",snappedf(stat(label,"knee_dist")[1],.003),
		" thigh_mid_gap min=",snappedf(stat(label,"thigh_gap")[0],.003),
		" carry=",snappedf(stat(label,"carry")[1],.2)," fold max=",snappedf(stat(label,"fold")[2],.2),
		" swing_pitch mean=",snappedf(stat(label,"swing_pitch")[1],.3))
	if "Sneak" in label:
		for i in range(0,arr.size(),10):
			var s=arr[i]
			print("   f",i," hand=",s.hand.snapped(Vector3.ONE*.001)," along=",s.along.snapped(Vector3.ONE*.001)," blade=",s.blade.snapped(Vector3.ONE*.001)," pitch=",snappedf(s.swing_pitch,.2)," carried=",s.carried.snapped(Vector3.ONE*.001))
	var c=cloth.get(label,{})
	if not c.is_empty():
		print("  cloth snaps=",c.snaps," towel verts/snap~",c.towel_n/max(1,c.snaps),
			" min_dist_to_thigh_axis=",snappedf(c.min_dist,.004),
			" inside_r82/snap=",snappedf(float(c.inside82)/max(1,c.snaps),.1),
			" inside_r95/snap=",snappedf(float(c.inside95)/max(1,c.snaps),.1))
		print("  inside_by_surf/snap=",c.by_surf.keys().map(func(k):return k+":"+str(snappedf(float(c.by_surf[k])/max(1,c.snaps),.1))))
		if c.inside82>0:print("  inside mean |bind_x|=",snappedf(c.inside_absx/c.inside82,.003)," bind_z=",snappedf(c.inside_bindz/c.inside82,.003)," posed_y=",snappedf(c.inside_y/c.inside82,.003))
		print("  worst_stretch_edge ",c.worst)
		print("  between_legs(|x|<.06,y<hips)/snap=",snappedf(float(c.between_n)/max(1,c.snaps),.1),
			" lowest_y=",snappedf(c.between_low,.003),
			" min_dist_between=",snappedf(c.min_dist_between,.004),
			" shorts_stretch p95/max=",snappedf(c.stretch_p95,.2),"/",snappedf(c.stretch_max,.2)," front p95/max=",snappedf(c.stretch_front_p95,.2),"/",snappedf(c.stretch_front_max,.2))

func phase(label,setup:Callable,settle:int,record:int):
	setup.call()
	await frames(settle)
	recording=label
	await frames(record)
	recording=""
	report(label)

func go():
	var scene=load("res://world/Mountain.tscn").instantiate()
	root.add_child(scene)
	p=scene.get_node("Climber")
	sk=p.model.get_node("Char/Skeleton3D")
	var ed=scene.get_node_or_null("EditorUI")
	if ed==null:
		# Mountain.gd мог не подняться (параллельные правки мира):
		# редактор создаём так же, как он, иначе девочка не подменится
		ed=preload("res://ui/Editor.gd").new();ed.name="EditorUI";ed.climber=p;scene.add_child(ed)
		await frames(5)
	p.override_input=true
	p.weapon_taken=true
	await frames(15)
	sk.skeleton_updated.connect(capture)
	for g in [1,0]:
		var tag="girl" if g==1 else "boy"
		if ed:
			ed.state.gender=g;ed.apply_all()
		p.set_gender(g)
		outfit_surf=skin_surfaces(sk.get_node("Outfit"))
		body_surf=skin_surfaces(sk.get_node("mesh_0_007"))
		print("##### ",tag," outfit surfaces=",outfit_surf.map(func(s):return s.name),
			" body surfaces=",body_surf.map(func(s):return s.name))
		var reset_run=func():
			p.reset(true);p.equip_weapon(true);p.draw_t=1.0;p.combat_cd=99.0;p.sync_weapon() # меч достать из ножен
			p.position=Vector3(0,.1,37);p.drive=Vector3.ZERO;p.fast=false;p.force_duck=false
		await phase(tag+" Idle",reset_run,45,30)
		await phase(tag+" Crouch",func():
			reset_run.call();p.force_duck=true,60,40)
		await phase(tag+" Sneak",func():
			reset_run.call();p.force_duck=true;p.drive=Vector3.FORWARD,55,70)
		await phase(tag+" Walk",func():
			reset_run.call();p.drive=Vector3.FORWARD,45,60)
		await phase(tag+" Run",func():
			reset_run.call();p.drive=Vector3.FORWARD;p.fast=true,60,60)
		p.force_duck=false;p.drive=Vector3.ZERO;p.fast=false
	# Критерии приседа/крадущейся позы (оба аватара):
	# клинок вперёд-вниз, не в землю и не вбок, продолжает предплечье;
	# полотенце не внутри бёдер, шорты не тянутся плёнкой, колени не скрещены.
	for tag in ["girl","boy"]:
		for ph in ["Crouch","Sneak"]:
			var label=tag+" "+ph
			if samples.get(label,[]).is_empty():
				failures.append(label+" no samples");continue
			var blade=vec_mean(label,"blade").normalized()
			if blade.z<0.55:failures.append(label+" blade not forward z="+str(snappedf(blade.z,.2)))
			if absf(blade.x)>0.45:failures.append(label+" blade sideways x="+str(snappedf(blade.x,.2)))
			if stat(label,"elev")[1]<-38. or stat(label,"elev")[1]>8.:
				failures.append(label+" elevation mean="+str(snappedf(stat(label,"elev")[1],.1)))
			if stat(label,"tip_y")[0]<0.20:failures.append(label+" tip too low "+str(snappedf(stat(label,"tip_y")[0],.3)))
			if stat(label,"angle_fore")[1]>58.:failures.append(label+" blade-forearm angle mean="+str(snappedf(stat(label,"angle_fore")[1],.1)))
			if stat(label,"wrist")[2]>78.:failures.append(label+" wrist bend max="+str(snappedf(stat(label,"wrist")[2],.1)))
			if stat(label,"knee_dist")[0]<0.17:failures.append(label+" knees too close "+str(snappedf(stat(label,"knee_dist")[0],.3)))
			var c=cloth.get(label,{})
			if not c.is_empty():
				var inside=float(c.inside82)/max(1,c.snaps)
				if inside>6.:failures.append(label+" towel inside thigh r.082/snap="+str(snappedf(inside,.1)))
				if c.stretch_p95>1.9:failures.append(label+" shorts stretch p95="+str(snappedf(c.stretch_p95,.2)))
	if failures.is_empty():
		print("CrouchCarry OK")
		quit(0)
	else:
		print("CrouchCarry FAIL: ",failures)
		quit(1)
