extends RefCounted
# v87: точный порт fantasy_flowers_pack (fantasyFlowers.ts, Three.js)
# в Godot: те же 6 видов, пропорции, цвета, скульптурные лепестки
# buildSculptedBladeGeo, lathe-колокольчик/фонарик с рёбрами,
# градиентные текстуры с жилками, гало-спрайты, маятниковая физика
# цветков и парящие искры из updateFantasyFlowers.
static var mesh_cache:={}
static var mat_cache:={}
static var tex_cache:={}

static func gradient_tex(key:String,base:Color,mid:Color,tip:Color,vein:Color)->ImageTexture:
	if tex_cache.has(key):return tex_cache[key]
	var img=Image.create(128,256,false,Image.FORMAT_RGBA8)
	for y in 256:
		var t:float=1.0-float(y)/255.0
		var c:Color=base.lerp(mid,clampf(t*1.6,0.,1.)).lerp(tip,clampf((t-.45)*1.8,0.,1.))
		for x in 128:
			var u:float=absf(float(x)/127.0-.5)*2.0
			var cc:Color=c
			# центральная жилка и диагональные жилки как в паке
			if u<.035:cc=cc.lerp(vein,.55)
			var diag:float=absf(fposmod(t*7.0-u*1.4,1.0)-.5)
			if diag>.46 and u>.06:cc=cc.lerp(vein,.28)
			cc=cc.lerp(Color.WHITE,.10*(1.0-u)*t)
			img.set_pixel(x,y,cc)
	var tex=ImageTexture.create_from_image(img)
	tex_cache[key]=tex
	return tex

static func radial_tex(key:String,inner:Color,mid:Color,edge:Color)->ImageTexture:
	if tex_cache.has(key):return tex_cache[key]
	var img=Image.create(128,128,false,Image.FORMAT_RGBA8)
	for y in 128:
		for x in 128:
			var d:float=Vector2(x-64,y-64).length()/62.0
			var c:Color
			if d<.45:c=inner.lerp(mid,d/.45)
			else:c=mid.lerp(edge,clampf((d-.45)/.55,0.,1.))
			c.a*=clampf(1.0-d,0.,1.)
			img.set_pixel(x,y,c)
	var tex=ImageTexture.create_from_image(img)
	tex_cache[key]=tex
	return tex

static func mat(key:String,col:Color,rough:float=.6,emission:Color=Color.BLACK,emission_e:float=0.,tex:Texture2D=null,alpha:float=1.0)->StandardMaterial3D:
	if mat_cache.has(key):return mat_cache[key]
	var m=StandardMaterial3D.new()
	m.albedo_color=Color(col,alpha)
	if tex:m.albedo_texture=tex
	m.roughness=rough
	m.cull_mode=BaseMaterial3D.CULL_DISABLED
	if emission_e>0.:
		m.emission_enabled=true
		m.emission=emission
		m.emission_energy_multiplier=emission_e
	if alpha<1.0:
		m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_cache[key]=m
	return m

static func basic_mat(key:String,col:Color,alpha:float=1.0)->StandardMaterial3D:
	if mat_cache.has(key):return mat_cache[key]
	var m=StandardMaterial3D.new()
	m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color=Color(col,alpha)
	m.disable_fog=true
	m.cull_mode=BaseMaterial3D.CULL_DISABLED
	if alpha<1.0:m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_cache[key]=m
	return m

static func blade_mesh(len_v:float,max_w:float,peak:float,drop:float,cup:float=.032)->ArrayMesh:
	var key="blade%.3f_%.3f_%.3f_%.3f_%.3f"%[len_v,max_w,peak,drop,cup]
	if mesh_cache.has(key):return mesh_cache[key]
	var seg_x:=4; var seg_y:=12
	var verts:=PackedVector3Array(); var uvs:=PackedVector2Array(); var idx:=PackedInt32Array()
	for j in seg_y+1:
		var t:float=float(j)/seg_y
		var blade:float=sin(pow(t,.68)*PI)
		var width_profile:float=(.18+(t/.08)*.22) if t<.08 else maxf(.02,blade)
		for i in seg_x+1:
			var px:float=(float(i)/seg_x-.5)*max_w
			var u_norm:float=absf(px/(max_w*.5))
			var nx:float=px*width_profile
			var z_out:float=pow(t,.92)*len_v
			var arch_y:float=sin(t*PI)*peak-t*t*drop
			var crease:float=u_norm*cup*max_w*blade
			verts.append(Vector3(nx,arch_y+crease,z_out))
			uvs.append(Vector2(float(i)/seg_x,t))
	for j in seg_y:
		for i in seg_x:
			var a:int=j*(seg_x+1)+i; var b:int=a+1; var c:int=a+seg_x+1; var d:int=c+1
			idx.append_array([a,c,b,b,c,d])
	var arrays:Array=[]; arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=verts; arrays[Mesh.ARRAY_TEX_UV]=uvs; arrays[Mesh.ARRAY_INDEX]=idx
	var mesh=ArrayMesh.new(); mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	# нормали через SurfaceTool
	var st=SurfaceTool.new(); st.create_from(mesh,0); st.generate_normals()
	mesh=st.commit()
	mesh_cache[key]=mesh
	return mesh

static func lathe_mesh(pts:Array,segments:int,mode:String="")->ArrayMesh:
	var key="lathe"+mode+str(pts.hash())
	if mesh_cache.has(key):return mesh_cache[key]
	var verts:=PackedVector3Array(); var uvs:=PackedVector2Array(); var idx:=PackedInt32Array()
	for j in pts.size():
		var p:Vector2=pts[j]
		for i in segments+1:
			var a:float=TAU*float(i)/segments
			var r:float=p.x; var y:float=p.y
			if mode=="bell" and r>.14:
				var flare:float=clampf((-y-.17)/.28,0.,1.)
				y+=cos(a*6.0)*.042*flare
				r*=1.0+cos(a*6.0)*.11*flare
			elif mode=="lantern":
				r*=1.0+cos(a*5.0)*.11
			verts.append(Vector3(cos(a)*r,y,sin(a)*r))
			uvs.append(Vector2(float(i)/segments,float(j)/maxf(1.,pts.size()-1)))
	for j in pts.size()-1:
		for i in segments:
			var a:int=j*(segments+1)+i; var b:int=a+1; var c:int=a+segments+1; var d:int=c+1
			idx.append_array([a,b,c,b,d,c])
	var arrays:Array=[]; arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=verts; arrays[Mesh.ARRAY_TEX_UV]=uvs; arrays[Mesh.ARRAY_INDEX]=idx
	var mesh=ArrayMesh.new(); mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var st=SurfaceTool.new(); st.create_from(mesh,0); st.generate_normals()
	mesh=st.commit()
	mesh_cache[key]=mesh
	return mesh

static func cup_mesh(stem_r:float,cup_r:float,s:float)->ArrayMesh:
	var pts=[Vector2(0,.065*s),Vector2(stem_r*.98,.065*s),Vector2(stem_r*1.18,.03*s),Vector2(stem_r*1.95,-.005*s),Vector2(cup_r*.85,-.036*s),Vector2(cup_r,-.06*s),Vector2(cup_r*.65,-.075*s)]
	return lathe_mesh(pts,18)

static func tube_mesh(points:Array,radius:float,sides:int=10)->ArrayMesh:
	var key="tube"+str(points.hash())+"_"+str(radius)
	if mesh_cache.has(key):return mesh_cache[key]
	var curve=Curve3D.new()
	for p in points:curve.add_point(p)
	curve.bake_interval=.04
	var baked:PackedVector3Array=curve.get_baked_points()
	var verts:=PackedVector3Array(); var uvs:=PackedVector2Array(); var idx:=PackedInt32Array()
	var axis:=Vector3.RIGHT
	for j in baked.size():
		var center:Vector3=baked[j]
		var tangent:Vector3=(baked[mini(j+1,baked.size()-1)]-baked[maxi(j-1,0)]).normalized()
		if absf(axis.dot(tangent))>.97:axis=Vector3.UP if absf(tangent.y)<.8 else Vector3.FORWARD
		axis=axis.slide(tangent).normalized()
		for i in sides+1:
			var n:Vector3=axis.rotated(tangent,TAU*float(i)/sides)
			verts.append(center+n*radius)
			uvs.append(Vector2(float(i)/sides,float(j)/maxf(1.,baked.size()-1)))
	for j in baked.size()-1:
		for i in sides:
			var a:int=j*(sides+1)+i; var b:int=a+1; var c:int=a+sides+1; var d:int=c+1
			idx.append_array([a,c,b,b,c,d])
	var arrays:Array=[]; arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=verts; arrays[Mesh.ARRAY_TEX_UV]=uvs; arrays[Mesh.ARRAY_INDEX]=idx
	var mesh=ArrayMesh.new(); mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var st=SurfaceTool.new(); st.create_from(mesh,0); st.generate_normals()
	mesh=st.commit()
	mesh_cache[key]=mesh
	return mesh

static func curve_point(points:Array,t:float)->Vector3:
	var curve=Curve3D.new()
	for p in points:curve.add_point(p)
	return curve.sample_baked(t*curve.get_baked_length())

static func curve_tangent(points:Array,t:float)->Vector3:
	var a:Vector3=curve_point(points,maxf(0.,t-.02))
	var b:Vector3=curve_point(points,minf(1.,t+.02))
	return (b-a).normalized()

static func mi(parent:Node3D,mesh:Mesh,material:Material,pos:Vector3=Vector3.ZERO)->MeshInstance3D:
	var m=MeshInstance3D.new()
	m.mesh=mesh; m.material_override=material; m.position=pos
	m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(m)
	return m

static func sphere(parent:Node3D,r:float,material:Material,pos:Vector3)->MeshInstance3D:
	var key="sph%.3f"%r
	if not mesh_cache.has(key):
		var sm=SphereMesh.new(); sm.radius=r; sm.height=r*2.; sm.radial_segments=14; sm.rings=10
		mesh_cache[key]=sm
	return mi(parent,mesh_cache[key],material,pos)

static func rosette(parent:Node3D,leaf_mat:Material,outer_n:int,outer_len:float,outer_w:float,outer_peak:float,outer_drop:float,inner_n:int,inner_len:float,inner_w:float,inner_peak:float,inner_drop:float,s:float,phase_shift:float=.18)->void:
	var outer=blade_mesh(outer_len*s,outer_w*s,outer_peak*s,outer_drop*s)
	for i in outer_n:
		var leaf=mi(parent,outer,leaf_mat,Vector3(0,.03*s,0))
		leaf.rotation.y=float(i)/outer_n*TAU+phase_shift
	if inner_n>0:
		var inner=blade_mesh(inner_len*s,inner_w*s,inner_peak*s,inner_drop*s)
		for i in inner_n:
			var leaf2=mi(parent,inner,leaf_mat,Vector3(0,.05*s,0))
			leaf2.rotation.y=float(i)/inner_n*TAU+phase_shift+.42

static func halo(parent:Node3D,rig:Dictionary,y_off:float,halo_scale:float,tint:Color,opacity:float,speed:float,phase:float)->void:
	var spr=Sprite3D.new()
	spr.texture=radial_tex("halo"+str(tint),Color(1,1,1,.92),Color(tint,.5),Color(tint,.1))
	spr.modulate=Color(tint,opacity)
	spr.pixel_size=halo_scale/128.0
	spr.position.y=y_off
	spr.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	spr.shaded=false
	spr.no_depth_test=false
	spr.render_priority=2
	parent.add_child(spr)
	rig.halos.append({"sprite":spr,"base":opacity,"speed":speed,"phase":phase,"tint":tint})

static func blossom_register(rig:Dictionary,pivot:Node3D,stiffness:float,damping:float,coupling:float,max_tilt:float,phase_off:float)->void:
	rig.blossoms.append({"pivot":pivot,"base":pivot.quaternion,"stiffness":stiffness,"damping":damping,"coupling":coupling,"max_tilt":max_tilt,"phase_off":phase_off,"ax":0.,"az":0.,"vx":0.,"vz":0.})

static func make_rig(kind:int,s:float,seed_value:int,amp:float,freq:float)->Dictionary:
	var rng=RandomNumberGenerator.new(); rng.seed=seed_value
	var group=Node3D.new()
	var stem=Node3D.new(); group.add_child(stem)
	return {"kind":kind,"group":group,"stem":stem,"blossoms":[],"halos":[],"motes":[],"phase":rng.randf()*TAU,"amp":amp,"freq":freq,"prev_x":0.,"prev_z":0.,"prev_vx":0.,"prev_vz":0.,"rng":rng,"scale":s}

static func build(kind:int,s:float,seed_value:int)->Dictionary:
	match kind:
		0:return bellflower(s,seed_value)
		1:return star_lotus(s,seed_value)
		2:return lantern_lily(s,seed_value)
		3:return crystal_bloom(s,seed_value)
		4:return spiral_orchid(s,seed_value)
		_:return wish_dandelion(s,seed_value)

static func bellflower(s:float,seed_value:int)->Dictionary:
	var rig=make_rig(0,s,seed_value,.068,1.55)
	var stem_mat=mat("bell_stem",Color("3b7542"),.65)
	var leaf_mat=mat("bell_leaf",Color.WHITE,.58,Color.BLACK,0.,gradient_tex("bell_leaf",Color("274f30"),Color("46824b"),Color("79ba6d"),Color("b6e8a2")))
	var bell_mat=mat("bell",Color("6ec8ff"),.26,Color("2ca6ff"),.98,null,.94)
	rosette(rig.group,leaf_mat,6,.74,.24,.26,.14,4,.5,.18,.3,.04,s)
	var pts=[Vector3(0,-.32*s,0),Vector3(.01*s,.1*s,0),Vector3(.06*s,.62*s,0),Vector3(.24*s,1.08*s,0),Vector3(.5*s,1.24*s,0),Vector3(.68*s,1.15*s,0),Vector3(.72*s,1.02*s,0)]
	mi(rig.stem,tube_mesh(pts,.026*s,12),stem_mat)
	var blossom=Node3D.new()
	blossom.position=curve_point(pts,1.0)
	blossom.quaternion=Quaternion(Vector3.DOWN,curve_tangent(pts,1.0))
	rig.stem.add_child(blossom)
	mi(blossom,cup_mesh(.026*s,.118*s,s),stem_mat)
	var sepal=blade_mesh(.2*s,.068*s,.038*s,.09*s)
	for i in 6:
		var a:float=float(i)/6.*TAU
		var sep=mi(blossom,sepal,stem_mat,Vector3(cos(a)*.042*s,-.028*s,sin(a)*.042*s))
		sep.rotation.y=atan2(cos(a),sin(a))
		sep.rotation.x=.42
	var bell_pts=[Vector2(0,-.015*s),Vector2(.068*s,-.03*s),Vector2(.105*s,-.06*s),Vector2(.148*s,-.15*s),Vector2(.184*s,-.27*s),Vector2(.258*s,-.38*s),Vector2(.338*s,-.45*s)]
	# scallop в паке считается в абсолютных единицах scale=1; масштабируем меш
	var bell_scaled:Array=[]
	for p in bell_pts:bell_scaled.append(p/s)
	var bell=mi(blossom,lathe_mesh(bell_scaled,24,"bell"),bell_mat)
	bell.scale=Vector3.ONE*s
	sphere(blossom,.068*s,basic_mat("bell_core",Color("e6fcff")),Vector3(0,-.31*s,0))
	sphere(blossom,.03*s,basic_mat("dew",Color.WHITE),Vector3(0,-.43*s,0))
	halo(blossom,rig,-.27*s,1.55*s,Color("6ec8ff"),.56,1.65,rig.phase)
	blossom_register(rig,blossom,24.,3.2,.92,.34,0.)
	return rig

static func star_lotus(s:float,seed_value:int)->Dictionary:
	var rig=make_rig(1,s,seed_value,.055,1.32)
	var stem_mat=mat("lotus_stem",Color("2e6b54"),.62)
	var leaf_mat=mat("lotus_leaf",Color.WHITE,.56,Color.BLACK,0.,gradient_tex("lotus_leaf",Color("1e463e"),Color("326d5c"),Color("5fa68c"),Color("94e0ce")))
	var outer_mat=mat("lotus_outer",Color.WHITE,.32,Color("6e58d6"),.62,gradient_tex("lotus_outer",Color("6956c8"),Color("9f8cff"),Color("e7dcff"),Color.WHITE),.94)
	var inner_mat=mat("lotus_inner",Color.WHITE,.28,Color("67d8f0"),.72,gradient_tex("lotus_inner",Color("5eb6d9"),Color("b8f0ff"),Color("fff9ff"),Color.WHITE),.92)
	rosette(rig.group,leaf_mat,5,.68,.34,.16,.12,3,.46,.24,.22,.05,s,.3)
	var pts=[Vector3(0,-.3*s,0),Vector3(.02*s,.2*s,0),Vector3(.1*s,.6*s,0),Vector3(.05*s,.92*s,0)]
	mi(rig.stem,tube_mesh(pts,.026*s,10),stem_mat)
	var blossom=Node3D.new()
	blossom.position=curve_point(pts,1.0)
	blossom.quaternion=Quaternion(Vector3.UP,curve_tangent(pts,1.0))
	rig.stem.add_child(blossom)
	var cup=mi(blossom,cup_mesh(.026*s,.12*s,s),stem_mat)
	cup.rotation.x=PI
	var outer=blade_mesh(.42*s,.19*s,.14*s,.02*s,.08)
	for i in 6:
		var p=mi(blossom,outer,outer_mat,Vector3(0,.04*s,0))
		p.rotation.y=float(i)/6.*TAU
	var inner=blade_mesh(.32*s,.14*s,.22*s,-.04*s,.1)
	for i in 6:
		var p2=mi(blossom,inner,inner_mat,Vector3(0,.06*s,0))
		p2.rotation.y=float(i)/6.*TAU+PI/6.
	sphere(blossom,.075*s,basic_mat("lotus_core",Color("fff5cc")),Vector3(0,.12*s,0))
	for i in 6:
		var a:float=float(i)/6.*TAU
		sphere(blossom,.018*s,basic_mat("lotus_stam",Color("bff8ff")),Vector3(cos(a)*.11*s,.2*s,sin(a)*.11*s))
	halo(blossom,rig,.18*s,1.5*s,Color("b8a8ff"),.5,1.4,rig.phase+.8)
	blossom_register(rig,blossom,28.,3.8,.72,.26,.4)
	return rig

static func lantern_lily(s:float,seed_value:int)->Dictionary:
	var rig=make_rig(2,s,seed_value,.062,1.44)
	var stem_mat=mat("lantern_stem",Color("466c32"),.65)
	var leaf_mat=mat("lantern_leaf",Color.WHITE,.58,Color.BLACK,0.,gradient_tex("lantern_leaf",Color("2e4f28"),Color("52803e"),Color("8db35b"),Color("d2ec98")))
	var petal_mat=mat("lantern",Color.WHITE,.3,Color("ff8a34"),.92,gradient_tex("lantern",Color("d45b38"),Color("f59c4d"),Color("ffe1a8"),Color("fff0c8")),.92)
	rosette(rig.group,leaf_mat,5,.78,.2,.32,.18,3,.52,.16,.36,.06,s,.1)
	var pts=[Vector3(0,-.32*s,0),Vector3(.02*s,.14*s,0),Vector3(.1*s,.74*s,0),Vector3(.32*s,1.24*s,0),Vector3(.62*s,1.36*s,0),Vector3(.8*s,1.22*s,0),Vector3(.82*s,1.06*s,0)]
	mi(rig.stem,tube_mesh(pts,.025*s,12),stem_mat)
	var blossom=Node3D.new()
	blossom.position=curve_point(pts,1.0)
	blossom.quaternion=Quaternion(Vector3.DOWN,curve_tangent(pts,1.0))
	rig.stem.add_child(blossom)
	mi(blossom,cup_mesh(.025*s,.105*s,s),stem_mat)
	var lantern_pts=[Vector2(0,-.01*s),Vector2(.08*s,-.04*s),Vector2(.18*s,-.14*s),Vector2(.22*s,-.27*s),Vector2(.17*s,-.39*s),Vector2(.11*s,-.46*s),Vector2(.16*s,-.52*s)]
	mi(blossom,lathe_mesh(lantern_pts,20,"lantern"),petal_mat)
	sphere(blossom,.08*s,basic_mat("lantern_flame",Color("fff3b8")),Vector3(0,-.26*s,0))
	halo(blossom,rig,-.27*s,1.62*s,Color("ffae52"),.58,2.1,rig.phase+1.2)
	blossom_register(rig,blossom,22.,2.9,1.0,.36,.25)
	return rig

static func crystal_bloom(s:float,seed_value:int)->Dictionary:
	var rig=make_rig(3,s,seed_value,.036,1.15)
	var leaf_mat=mat("crystal_leaf",Color.WHITE,.48,Color.BLACK,0.,gradient_tex("crystal_leaf",Color("18363a"),Color("245d5e"),Color("4aa89f"),Color("82f0e8")))
	var crystal_mat=mat("crystal",Color("6df5ea"),.12,Color("1cc8d4"),.68,null,.86)
	var stem_mat=mat("crystal_stem",Color("275955"),.55)
	rosette(rig.group,leaf_mat,6,.62,.22,.22,.08,3,.42,.17,.24,.04,s,.22)
	var stem_key="crystal_stem_mesh%.3f"%s
	if not mesh_cache.has(stem_key):
		var cm=CylinderMesh.new(); cm.top_radius=.032*s; cm.bottom_radius=.048*s; cm.height=.58*s; cm.radial_segments=6
		mesh_cache[stem_key]=cm
	mi(rig.stem,mesh_cache[stem_key],stem_mat,Vector3(0,.2*s,0))
	var blossom=Node3D.new(); blossom.position.y=.48*s
	rig.stem.add_child(blossom)
	var spire_key="spire%.3f"%s
	if not mesh_cache.has(spire_key):
		var pm=PrismMesh.new(); pm.size=Vector3(.20*s,.52*s,.20*s)
		mesh_cache[spire_key]=pm
	mi(blossom,mesh_cache[spire_key],crystal_mat,Vector3(0,.18*s,0))
	var shard_key="shard%.3f"%s
	if not mesh_cache.has(shard_key):
		var cm2=CylinderMesh.new(); cm2.top_radius=0.; cm2.bottom_radius=.092*s; cm2.height=.36*s; cm2.radial_segments=5
		mesh_cache[shard_key]=cm2
	for i in 6:
		var a:float=float(i)/6.*TAU
		var shard=mi(blossom,mesh_cache[shard_key],crystal_mat,Vector3(cos(a)*.07*s,.20*s,sin(a)*.07*s))
		shard.rotation.y=a+PI*.5
		shard.rotation.x=.56+float(i%2)*.12
	var rng:RandomNumberGenerator=rig.rng
	for m in 4:
		var ma:float=float(m)/4.*TAU
		var base=Vector3(cos(ma)*.28*s,(.26+m*.06)*s,sin(ma)*.28*s)
		var mote=sphere(blossom,.022*s,basic_mat("crystal_mote",Color("d8ffff")),base)
		rig.motes.append({"node":mote,"base":base,"speed":1.5+rng.randf()*.9,"amp_y":.07*s,"amp_r":.045*s,"phase":ma+rig.phase})
	halo(blossom,rig,.2*s,1.45*s,Color("66f2ea"),.52,1.35,rig.phase+2.0)
	blossom_register(rig,blossom,36.,4.4,.5,.2,.8)
	return rig

static func spiral_orchid(s:float,seed_value:int)->Dictionary:
	var rig=make_rig(4,s,seed_value,.072,1.48)
	var stem_mat=mat("orchid_stem",Color("3f6e3a"),.64)
	var leaf_mat=mat("orchid_leaf",Color.WHITE,.58,Color.BLACK,0.,gradient_tex("orchid_leaf",Color("244a2e"),Color("437949"),Color("77ad68"),Color("b6e29e")))
	var petal_mat=mat("orchid",Color.WHITE,.3,Color("d64fa6"),.72,gradient_tex("orchid",Color("912c70"),Color("de65ad"),Color("ffd6f0"),Color("ffebf8")),.94)
	rosette(rig.group,leaf_mat,4,.68,.24,.28,.14,2,.46,.19,.34,.04,s,.35)
	var pts=[Vector3(0,-.32*s,0),Vector3(.02*s,.16*s,0),Vector3(.08*s,.62*s,.04*s),Vector3(.26*s,1.08*s,-.04*s),Vector3(.5*s,1.38*s,.02*s)]
	mi(rig.stem,tube_mesh(pts,.024*s,10),stem_mat)
	var petal=blade_mesh(.24*s,.12*s,.08*s,.02*s,.08)
	var stops=[[.58,.7,.95],[.79,-1.15,.85],[1.0,.25,.72]]
	for idx in stops.size():
		var st:Array=stops[idx]
		var blossom=Node3D.new()
		blossom.position=curve_point(pts,st[0])
		blossom.rotation=Vector3(.32,st[1],-.25)
		rig.stem.add_child(blossom)
		var cup=mi(blossom,cup_mesh(.024*s*.8,.075*s*st[2],s*st[2]),stem_mat)
		cup.rotation.x=PI*.5
		for p in 5:
			var pet=mi(blossom,petal,petal_mat,Vector3(0,0,.03*s*st[2]))
			pet.scale=Vector3.ONE*st[2]
			pet.rotation.z=float(p)/5.*TAU
		sphere(blossom,.042*s*st[2],basic_mat("orchid_heart",Color("fff2a8")),Vector3(0,0,.07*s*st[2]))
		halo(blossom,rig,0.,1.08*s*st[2],Color("ff80d2"),.46,1.85,rig.phase+idx*.9)
		blossom_register(rig,blossom,26.-idx*2,3.1,.88+idx*.1,.3,idx*.65)
	return rig

static func wire_sphere_mesh(r:float)->ArrayMesh:
	var key="wire%.3f"%r
	if mesh_cache.has(key):return mesh_cache[key]
	# ажурная сфера одуванчика: икосаэдр с подразбиением, рёбра линиями
	var t:float=(1.0+sqrt(5.0))*.5
	var verts:Array=[]
	for v in [Vector3(-1,t,0),Vector3(1,t,0),Vector3(-1,-t,0),Vector3(1,-t,0),Vector3(0,-1,t),Vector3(0,1,t),Vector3(0,-1,-t),Vector3(0,1,-t),Vector3(t,0,-1),Vector3(t,0,1),Vector3(-t,0,-1),Vector3(-t,0,1)]:
		verts.append(v.normalized()*r)
	var faces=[[0,11,5],[0,5,1],[0,1,7],[0,7,10],[0,10,11],[1,5,9],[5,11,4],[11,10,2],[10,7,6],[7,1,8],[3,9,4],[3,4,2],[3,2,6],[3,6,8],[3,8,9],[4,9,5],[2,4,11],[6,2,10],[8,6,7],[9,8,1]]
	var edges:={}
	for f in faces:
		for e in [[f[0],f[1]],[f[1],f[2]],[f[2],f[0]]]:
			var a:Vector3=verts[e[0]]; var b:Vector3=verts[e[1]]
			var mid:Vector3=((a+b)*.5).normalized()*r
			edges[str(a)+str(mid)]=[a,mid]
			edges[str(mid)+str(b)]=[mid,b]
			var mid2:Vector3=((verts[f[0]]+verts[f[1]]+verts[f[2]])/3.).normalized()*r
			edges[str(mid)+str(mid2)]=[mid,mid2]
	var line_verts:=PackedVector3Array()
	for k in edges:
		line_verts.append(edges[k][0]); line_verts.append(edges[k][1])
	var arrays:Array=[]; arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=line_verts
	var mesh=ArrayMesh.new(); mesh.add_surface_from_arrays(Mesh.PRIMITIVE_LINES,arrays)
	mesh_cache[key]=mesh
	return mesh

static func wish_dandelion(s:float,seed_value:int)->Dictionary:
	var rig=make_rig(5,s,seed_value,.078,1.62)
	var stem_mat=mat("dandelion_stem",Color("537e3c"),.7)
	var leaf_mat=mat("dandelion_leaf",Color.WHITE,.62,Color.BLACK,0.,gradient_tex("dandelion_leaf",Color("2e5226"),Color("4d7c38"),Color("89b456"),Color("cde892")))
	rosette(rig.group,leaf_mat,6,.64,.19,.18,.1,0,0,0,0,0,s,.08)
	var pts=[Vector3(0,-.3*s,0),Vector3(.02*s,.25*s,0),Vector3(.09*s,.8*s,0),Vector3(.14*s,1.18*s,0)]
	mi(rig.stem,tube_mesh(pts,.022*s,10),stem_mat)
	var blossom=Node3D.new()
	blossom.position=curve_point(pts,1.0)
	blossom.quaternion=Quaternion(Vector3.UP,curve_tangent(pts,1.0))
	rig.stem.add_child(blossom)
	sphere(blossom,.068*s,basic_mat("dandelion_core",Color("fff6c2")),Vector3.ZERO)
	mi(blossom,wire_sphere_mesh(.24*s),basic_mat("dandelion_wire",Color("fff9de"),.42))
	var golden:float=PI*(3.0-sqrt(5.0))
	for i in 22:
		var yy:float=1.0-float(i)/21.*2.
		var rad:float=sqrt(maxf(0.,1.-yy*yy))
		var theta:float=golden*i
		sphere(blossom,.018*s,basic_mat("dandelion_tip",Color("fffce8")),Vector3(cos(theta)*rad*.25*s,yy*.25*s,sin(theta)*rad*.25*s))
	var rng:RandomNumberGenerator=rig.rng
	for m in 3:
		var base=Vector3((rng.randf()-.5)*.42*s,(.32+m*.14)*s,(rng.randf()-.5)*.42*s)
		var spark=sphere(blossom,.02*s,basic_mat("dandelion_tip",Color("fffce8")),base)
		rig.motes.append({"node":spark,"base":base,"speed":1.0+rng.randf()*.65,"amp_y":.11*s,"amp_r":.08*s,"phase":rig.phase+m*2.1})
	halo(blossom,rig,0.,1.5*s,Color("ffe99c"),.48,1.25,rig.phase+.5)
	blossom_register(rig,blossom,20.,2.7,1.05,.32,.15)
	return rig

static func update_rig(rig:Dictionary,dt:float,elapsed:float)->void:
	# updateFantasyFlowers из пака: ветер, маятник, гало, искры
	var group:Node3D=rig.group
	var spatial:float=group.global_position.x*.24+group.global_position.z*.19
	var gust:float=sin(elapsed*.72+spatial)*.55+.45
	var gain:float=.65+gust*.65
	var target_z:float=(sin(elapsed*rig.freq+rig.phase+spatial*.4)*rig.amp+sin(elapsed*rig.freq*2.+rig.phase*1.7)*rig.amp*.36)*gain
	var target_x:float=(cos(elapsed*rig.freq*.76+rig.phase*.8+spatial*.3)*rig.amp*.72+sin(elapsed*rig.freq*1.58+rig.phase)*rig.amp*.28)*gain
	rig.stem.rotation.z=target_z
	rig.stem.rotation.x=target_x
	var safe_dt:float=clampf(dt,0.,.04)
	if safe_dt>.0005:
		var vel_x:float=(target_x-rig.prev_x)/safe_dt
		var vel_z:float=(target_z-rig.prev_z)/safe_dt
		var acc_x:float=clampf((vel_x-rig.prev_vx)/safe_dt,-6.,6.)
		var acc_z:float=clampf((vel_z-rig.prev_vz)/safe_dt,-6.,6.)
		rig.prev_x=target_x; rig.prev_z=target_z; rig.prev_vx=vel_x; rig.prev_vz=vel_z
		for b in rig.blossoms:
			var b_phase:float=rig.phase+b.phase_off
			var breeze_z:float=sin(elapsed*2.3+b_phase*1.3+spatial)*1.35*gust
			var breeze_x:float=cos(elapsed*1.9+b_phase+spatial)*.95*gust
			var az:float=-b.stiffness*b.az-b.damping*b.vz-acc_z*b.coupling+breeze_z
			var ax:float=-b.stiffness*b.ax-b.damping*b.vx-acc_x*b.coupling+breeze_x
			b.vz=clampf(b.vz+az*safe_dt,-3.5,3.5)
			b.vx=clampf(b.vx+ax*safe_dt,-3.5,3.5)
			b.az=clampf(b.az+b.vz*safe_dt,-b.max_tilt,b.max_tilt)
			b.ax=clampf(b.ax+b.vx*safe_dt,-b.max_tilt*.85,b.max_tilt*.85)
			b.pivot.quaternion=b.base*Quaternion.from_euler(Vector3(b.ax,0,b.az))
	for h in rig.halos:
		var opacity:float=maxf(.18,h.base+.14*sin(elapsed*h.speed+h.phase))
		h.sprite.modulate=Color(h.tint,opacity)
	for m in rig.motes:
		var ang:float=elapsed*m.speed+m.phase
		m.node.position=Vector3(m.base.x+cos(ang)*m.amp_r,m.base.y+sin(ang*1.3)*m.amp_y,m.base.z+sin(ang)*m.amp_r)
