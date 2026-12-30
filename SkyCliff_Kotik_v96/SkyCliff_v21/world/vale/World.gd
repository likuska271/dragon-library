extends Node3D
const TILE=128
const LIMIT=32000
@export var world_seed:int=82719
@export_range(6,22) var sight:int=15
var grove=preload("res://world/vale/Grove.gd").new()
var caves=preload("res://world/vale/Caverns.gd").new()
var towns=preload("res://world/vale/Towns.gd").new()
var isles=preload("res://world/vale/Isles.gd").new()
var rider=preload("res://world/vale/Skyrider.gd").new()
var flora
var meadow=preload("res://world/vale/Meadow.gd").new()
var noise=FastNoiseLite.new()
var land=ShaderMaterial.new()
var cloud_mat=ShaderMaterial.new()
var sky_mat=ShaderMaterial.new()
var ocean=MeshInstance3D.new()
var eye=Camera3D.new()
var sun=DirectionalLight3D.new()
var env=Environment.new()
var hud=Label.new()
var tiles={}
var todo=[]
var last=Vector2i(999,999)
var fly=false
var dy=0.
var dusk=0.
var target=0.
var clock=0.
var hints=8.
var wet=false
var reef=preload("res://world/vale/Reef.gd").new()
var blocks=[]
var hero_mode=false # v82: наш персонаж на карте, eye следует за героем
var host=null # ValeGame: телепорты/дракон/небо
var external_sky=false # v82: небо и две ночи даёт DayCycle хоста
var wood={}
var houses=[Vector3(-16,20,.48),Vector3(14,7,-.43),Vector3(-11,-10,.24),Vector3(21,-24,-.7),Vector3(-25,-39,.42),Vector3(43,13,-1.2)]
func _ready():
	noise.seed=world_seed
	noise.frequency=1.
	noise.fractal_octaves=4
	noise.fractal_gain=.48
	add_child(towns)
	for a in houses:towns.home_bases.append(Vector3(a.x,height(a.x,a.y),a.y))
	towns.setup(self)
	towns.market()
	flora=preload("res://world/vale/Flora.gd").new()
	add_child(caves)
	caves.setup(self)
	land.shader=preload("res://world/vale/land.gdshader")
	land.set_shader_parameter("grain",preload("res://world/vale/grain.png"))
	sky_mat.shader=preload("res://world/vale/sky.gdshader")
	env.background_mode=Environment.BG_SKY
	env.sky=Sky.new()
	env.sky.sky_material=sky_mat
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("c4dcff")
	env.ambient_light_energy=.62
	env.reflected_light_source=Environment.REFLECTION_SOURCE_DISABLED
	env.fog_enabled=true
	env.fog_sky_affect=.03
	var we=WorldEnvironment.new()
	we.environment=env
	add_child(we)
	add_child(sun)
	sun.rotation_degrees=Vector3(-37,-31,0)
	sun.shadow_enabled=true
	sun.directional_shadow_max_distance=155
	sun.shadow_bias=.06
	ocean.mesh=PlaneMesh.new()
	ocean.mesh.size=Vector2(26000,26000)
	ocean.material_override=ShaderMaterial.new()
	ocean.material_override.shader=preload("res://world/vale/water.gdshader")
	ocean.material_override.set_shader_parameter("grain",preload("res://world/vale/grain.png"))
	ocean.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ocean)
	var shared_cam=get_node_or_null("../Camera")
	if shared_cam:eye=shared_cam
	else:add_child(eye)
	eye.far=12000
	eye.near=.11
	eye.fov=67
	eye.current=true
	var clouds=MeshInstance3D.new()
	clouds.mesh=QuadMesh.new()
	clouds.mesh.size=Vector2(2.,2.)
	cloud_mat.shader=preload("res://world/vale/mist.gdshader")
	cloud_mat.set_shader_parameter("vapor",preload("res://world/vale/vapor.png"))
	cloud_mat.render_priority=12
	clouds.material_override=cloud_mat
	clouds.position.z=-1.
	clouds.extra_cull_margin=10.
	clouds.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	eye.add_child(clouds)
	add_child(grove)
	add_child(meadow)
	add_child(reef)
	reef.create(flora)
	grove.create(flora)
	landmarks()
	add_child(isles)
	isles.setup(self)
	add_child(rider)
	rider.build(self)
	visit(1)
	hud.position=Vector2(25,21)
	hud.add_theme_color_override("font_shadow_color",Color.BLACK)
	hud.add_theme_constant_override("shadow_outline_size",4)
	hud.add_theme_font_size_override("font_size",16)
	add_child(hud)
	Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	refresh()
	while todo.size()>0 and todo.back().z<2:
		build_next()

func n(x,z,s):
	return noise.get_noise_2d(x/s,z/s)

func path_x(z):
	return 4.*sin(.073*z)+.045*z

func height(x,z):
	var r=sqrt(x*x+z*z)
	var a=n(x+300,z,760.)
	var b=n(x,z,173.)
	var f=n(x,z,33.)
	var h=31.+a*180.+b*42.+f*4.
	var ridge=maxf(0.,n(x-610.,z,1020.)+.06)
	h+=ridge*590.*(1.-absf(b)*.87)
	if r<1150.:
		var local=15.+b*26.+f*2.7+6.*sin(x*.034+z*.013)
		var dist=sqrt(pow((x-258.)*.83,2)+pow(z+30.,2))
		local-=65.*(1.-smoothstep(70.,204.,dist+b*27.))
		local+=65.*(1.-smoothstep(0.,125.,Vector2(x-99,z-164).length()))
		local+=26.*(1.-smoothstep(0.,95.,Vector2(x+125,z+95).length()))
		var peaks=Vector2(x*.59,z+587.).length()
		local+=maxf(0.,1.-peaks/338.)*(330.-absf(n(x,z,310.))*192.+f*19.)
		local+=maxf(0.,1.-Vector2(x+526.,z+223.).length()/281.)*(254.-absf(b)*102.)
		h=lerpf(local,h,smoothstep(740.,1150.,r))
		h=lerpf(h,13.+.0027*z*z+.008*x+f*.75,1.-smoothstep(42.,105.,r))
		h=lerpf(h,39.+f*.7,1.-smoothstep(19.,40.,Vector2(x+125,z+95).length()))
		h=lerpf(h,-34.+f,1.-smoothstep(25.,55.,Vector2(x-198,z+25).length()))
	h=lerpf(h,85.+f*.55,1.-smoothstep(8.,39.,Vector2(x-99,z-164).length()))
	if x>=-1530 and x<=120 and z>=-300 and z<=300:
		var dist_path=trail(x,z)
		h=maxf(h,4.-smoothstep(4.,24.,dist_path)*100.)
	var forest_edge=maxf(absf(x+865.)-245.,absf(z-226.)-197.)
	return caves.terrain(x,z,towns.level(x,z,lerpf(24.+f*1.3,h,smoothstep(0.,135.,forest_edge))))

func trail(x,z):
	var d=999.
	if z>=82 and z<=241:d=minf(d,absf(x+1190.+11.*sin((z-82.)*PI/159.)))
	if z>=0 and z<=164:d=minf(d,absf(x-.604*z-9.*sin(z*PI/82.)))
	if z>=-20 and z<=80:d=minf(d,absf(x+385.-11.*sin((z+20.)*PI/100.)))
	if x>=-126 and x<=0:d=minf(d,absf(z-.76*x+5.*sin(x*PI/63.)))
	if x<=0 and x>=-1520:
		var t=-x/1520.
		d=absf(z-(242.*smoothstep(0.,.77,t)+17.*sin(t*PI*6.)))
	if z<=0 and z>=-296:d=minf(d,absf(x+z*.182+9.*sin(z*PI/74.)))
	if z<=172 and z>=-56:d=minf(d,absf(x+504.+12.*sin((z+56.)*.055)))
	if x>=-504 and x<=0:d=minf(d,absf(z+56.+36.*sin(-x*PI/252.)))
	return d

func road(x,z):
	for entrance in caves.MOUTHS:
		if absf(x-entrance.x)<13 and absf(z-entrance.z)<27:return 0.
	if towns.paved(x,z):return 0.
	var d=absf(x-path_x(z)) if absf(z)<102. and absf(x)<40. else 999.
	if x>=-1520 and x<120 and z>=-296 and z<300 and trail(x,z)<4.:d=minf(d,trail(x,z))
	return d

func refresh():
	var here=Vector2i(floori(eye.position.x/TILE),floori(eye.position.z/TILE))
	if here==last:return
	last=here
	todo.clear()
	for k in tiles.keys():
		if (k-here).length()>sight+1:
			tiles[k].queue_free()
			tiles.erase(k)
	for i in range(-sight,sight+1):
		for j in range(-sight,sight+1):
			var k=here+Vector2i(i,j)
			if k.x < -250 or k.y < -250 or k.x>=250 or k.y>=250:continue
			var d=Vector2(i,j).length()
			if d>sight:continue
			var level=0 if d<2.3 else (1 if d<5.4 else (2 if d<9. else 3))
			if not tiles.has(k) or tiles[k].get_meta("lod")!=level:
				todo.append(Vector3i(k.x,k.y,level))
	todo.sort_custom(func(a,b2):return (Vector2i(a.x,a.y)-here).length_squared()>(Vector2i(b2.x,b2.y)-here).length_squared())

func build_next():
	var job=todo.pop_back()
	var k=Vector2i(job.x,job.y)
	var level=int(job.z)
	var origin=Vector3(k.x*TILE,0,k.y*TILE)
	var node=MeshInstance3D.new()
	node.set_meta("lod",level)
	node.position=origin
	var step=2<<level
	var side=int(TILE/step)+1
	var verts=PackedVector3Array()
	var norms=PackedVector3Array()
	var cols=PackedColorArray()
	var idx=PackedInt32Array()
	for j in side:
		for i in side:
			var x=origin.x+i*step
			var z=origin.z+j*step
			var h=height(x,z)
			verts.append(Vector3(i*step,h,j*step))
			if i>0 and j>0 and not (level==0 and caves.hole(x,z,step)):
				var q=verts.size()-1
				idx.append_array(PackedInt32Array([q-side-1,q-side,q,q-side-1,q,q-1]))
	for j in side:
		for i in side:
			var q=j*side+i
			var p=verts[q]+origin
			var l=verts[q-1].y if i else height(p.x-step,p.z)
			var r=verts[q+1].y if i<side-1 else height(p.x+step,p.z)
			var u=verts[q-side].y if j else height(p.x,p.z-step)
			var v=verts[q+side].y if j<side-1 else height(p.x,p.z+step)
			var normal=Vector3(l-r,2.*step,u-v).normalized()
			norms.append(normal)
			var a=n(p.x,p.z,58.)
			var b=n(p.x,p.z,12.)
			var c=Color("324e32").lerp(Color("97a94b"),.52+a)
			if p.x< -66. and p.z<0.:c=c.lerp(Color("ba9446"),smoothstep(66.,123.,-p.x))
			c=c.lerp(Color("c19461"),1.-smoothstep(1.35,3.8,road(p.x,p.z)+b))
			if absf(p.x+1520)>85. and trail(p.x,p.z)<3.:c=c.lerp(Color("b89466"),.7*(1.-smoothstep(1.,3.,trail(p.x,p.z))))
			c=c.lerp(Color("dbc58c"),1.-smoothstep(1.,5.,p.y+b))
			c=c.lerp(Color("327879"),1.-smoothstep(-39.,-3.,p.y))
			c=c.lerp(Color("776e68"),maxf(1.-smoothstep(.56,.92,normal.y+b*.13),smoothstep(90.,164.,p.y)))
			c=c.lerp(Color("ecf5ff"),smoothstep(168.,240.,p.y+a*53.)*smoothstep(.32,.68,normal.y))
			cols.append((c*(.94+b*.32)).srgb_to_linear())
	# Vertical skirts close transitions between terrain resolutions.
	for edge in 4:
		for i in side:
			var q=[i,i*side,side*(side-1)+i,i*side+side-1][edge]
			var t=verts.size()
			verts.append(verts[q]-Vector3.UP*step*2.8)
			norms.append(norms[q])
			cols.append(cols[q])
			if i:
				var prev=q-(1 if edge%2==0 else side)
				idx.append_array(PackedInt32Array([prev,q,t,prev,t,t-1]))
	var data=[]
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX]=verts
	data[Mesh.ARRAY_NORMAL]=norms
	data[Mesh.ARRAY_COLOR]=cols
	data[Mesh.ARRAY_INDEX]=idx
	node.mesh=ArrayMesh.new()
	node.mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	node.material_override=land
	if level<2:populate(node,k,level,verts,side,step)
	if tiles.has(k):tiles[k].queue_free()
	tiles[k]=node
	add_child(node)

func populate(node,k,lod,verts,side,step):
	var rng=RandomNumberGenerator.new()
	rng.seed=hash(Vector3i(k.x,k.y,world_seed))
	var batch={}
	var trunks=[]
	for i in (5450 if lod==0 else 230):
		var x=rng.randf()*127.99
		var z=rng.randf()*127.99
		var a=x+node.position.x
		var b=z+node.position.z
		var s=rng.randf_range(.62,1.51)
		var rot=rng.randf()*TAU
		var q=floori(x/step)+floori(z/step)*side
		var dx=fmod(x/step,1.)
		var dz=fmod(z/step,1.)
		var y=verts[q].y
		var slope=maxf(absf(y-verts[q+1].y),absf(y-verts[q+side].y))/step
		y+=(verts[q+side+1].y-y)*minf(dx,dz)+(verts[q+1].y-y)*maxf(0.,dx-dz)+(verts[q+side].y-y)*maxf(0.,dz-dx)
		if y>167 or road(a,b)<2.3:continue
		if absf(a)<55 and absf(b)<56:
			var skip=false
			for house in houses:
				if Vector2(a-house.x,b-house.y).length()<6.8:skip=true
			if skip:continue
		var key=""
		var biome=n(a,b,85.)
		if absf(a+865.)<238 and absf(b-226.)<192:
			if i<230:continue
			biome=.5
		if Vector2(a-99,b-164).length()<41. and i<230:continue
		if i<126:
			if y<2 or y>92 or slope>.56 or biome<-.105 or Vector2(a+125,b+95).length()<24:continue
			if absf(a)<30 and b> -47 and b<73 and absf(a)<9.+(b+47.)*.11:continue
			var kind=clampi(int(2.4+n(a+739,b,150.)*5.+sin(rot)*.82),0,4)
			var form=absi(hash(Vector3i(k.x,k.y,i)))%5
			if y>64. and i%3!=0:form=3
			key=("oak" if lod==0 and i<64 else "far")+str(kind)+"_"+str(form)
			if lod==0:trunks.append(Vector3(a,s*.42,b))
		elif i<230:
			if slope>.56 or y>80 or i>165:continue
			key="stone"+str(i%4)
			s*=.13+pow(rot/TAU,4.)*2.35+slope
		elif y< -2.:
			if i%19!=0 or y< -69:continue
			key="coral"+str(i%2) if i%7<2 else "shelf"+str(i%3)
			s*=.61
		elif slope<.61 and y>2.3 and y<109:
			var field=n(a,b,17.)
			key="blue" if field>.28 else ("gold" if field<-.24 or (a< -72 and b<0 and field<.07) else "grass")
			s*=1.06
			if i%63==0:
				key="bellflower"
				s*=.54
		else:continue
		if not batch.has(key):batch[key]=[]
		batch[key].append(Transform3D(Basis(Vector3.UP,rot).scaled(Vector3.ONE*s),Vector3(x,y-.04,z)))
	node.set_meta("trunks",trunks)
	if lod==0:node.set_meta("surface",verts)
	for key in batch:
		var inst=MultiMeshInstance3D.new()
		var mm=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.mesh=flora.bank[key]
		mm.instance_count=batch[key].size()
		for j in mm.instance_count:mm.set_instance_transform(j,batch[key][j])
		inst.multimesh=mm
		if key in ["grass","blue","gold","kelp","bellflower"] or key.begins_with("coral"):
			inst.visibility_range_end=158
			inst.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.add_child(inst)

func box(parent,p,size,col,angle=0.):
	var ob=MeshInstance3D.new()
	ob.mesh=BoxMesh.new()
	ob.mesh.size=size
	ob.position=p
	ob.rotation.z=angle
	if not wood.has(col):
		var mat=StandardMaterial3D.new()
		mat.albedo_color=Color(col)
		if col in ["ffb457","54f4e1"]:
			mat.emission_enabled=true
			mat.emission=Color(col)
			mat.emission_energy_multiplier=1.6
		wood[col]=mat
	ob.material_override=wood[col]
	parent.add_child(ob)
	return ob

func landmarks():
	for site in [Vector3(-125,39,-95),Vector3(198,-34,-25)]:
		var ring=Node3D.new()
		add_child(ring)
		ring.position=site
		var radius=14.
		for i in 12:
			var az=TAU*i/12.
			var p=Vector3(sin(az),0,cos(az))*radius
			var high=17. if i>2 and i<11 else 2.+i*.65
			blocks.append([p+site,az,Vector2(1.1,1.1),high])
			for j in 3:
				box(ring,p+Vector3.UP*(j*.44-.52),Vector3(2.8-j*.34,.5,2.8-j*.34),"716857").rotation.y=az
			box(ring,p+Vector3.UP*(high*.5),Vector3(1.38,high,1.38),"938878").rotation.y=az
			for y in [1.,high-.6,high]:
				box(ring,p+Vector3.UP*y,Vector3(1.98,.39,1.98),"b3a78d").rotation.y=az
			box(ring,p*.947+Vector3.UP*high*.55,Vector3(.11,high*.58,.07),"54f4e1").rotation.y=az
			if i>=3 and i<10:
				var arch=Node3D.new()
				ring.add_child(arch)
				arch.rotation.y=az+PI/12.
				for j in 15:
					var t=(j+.5)*PI/15.
					box(arch,Vector3(cos(t)*3.63,16.9+sin(t)*3.63,13.52),Vector3(.79,1.27,1.6),"aa9c83" if j%2 else "908270",t-PI*.5)
				box(arch,Vector3(0,21.32,13.52),Vector3(7.5,.67,2.),"736856")
				box(arch,Vector3(-3.56,22.2,13.52),Vector3(.84,3.+i%3,1.),"928778")

func visit(i):
	if hero_mode and host and host.has_method("teleport_visit"):
		host.teleport_visit(i)
		return
	rider.reset(self)
	caves.current=-1
	var p=[Vector3(0,0,54),Vector3(-123,0,-55),rider.nest+Vector3(4.,0,2.4),Vector3(198,-23,7),Vector3(112,252,385),grove.up[0],grove.first+Vector3.UP*5.56,grove.vines.preview,Vector3(198,-31.6,1)][i-1]
	if i<=3 or i==6:p.y=height(p.x,p.z)+1.73
	eye.position=p
	eye.rotation_degrees=[Vector3(-2,0,0),Vector3(5,0,0),Vector3(-23,-34,0),Vector3(-6,0,0),Vector3(-19,-7,0),Vector3(14,-66,0),Vector3(-6,-94,0),Vector3(-23,-155,0),Vector3(6,0,0)][i-1]
	if i==3:eye.look_at(rider.nest+Vector3.UP*1.77)
	fly=i==5
	dy=0
	hints=6.
	towns.update(self,0.)

func _input(e):
	if hero_mode and not rider.flying:
		# герой управляет камерой/мышью/E сам; здесь только точки карты
		if e is InputEventKey and e.pressed and not e.echo:
			# v84: цифры — выбор оружия героя, телепорт только меню F6
			match e.keycode:
				KEY_H:hints=0. if hints>0. else 12.
		return
	if e is InputEventMouseMotion and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
		eye.rotation.y-=e.relative.x*.0023
		eye.rotation.x=clampf(eye.rotation.x-e.relative.y*.0023,-1.54,1.54)
	if e is InputEventMouseButton:Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	if e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_E:rider.toggle(self)
			KEY_F1,KEY_F2:
				rider.reset(self)
				caves.current=-1
				eye.position=caves.MOUTHS[0 if e.keycode==KEY_F1 else 1]+Vector3(0,1.73,15.)
				eye.rotation_degrees=Vector3(4,0,0)
				fly=false
				dy=0
				hints=6.
			KEY_0:
				rider.reset(self)
				caves.current=-1
				eye.position=towns.CITY+Vector3(0,1.8,20)
				eye.rotation_degrees=Vector3(6,0,0)
				fly=false
				dy=0
				hints=7.
			KEY_F10:get_tree().change_scene_to_file("res://world/Mountain.tscn")
			KEY_ESCAPE:Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
			KEY_F:
				if rider.flying or rider.on_isle>=0:
					rider.notify_player("Здесь летать можно только на драконе")
				else:
					fly=not fly
					dy=0.
			KEY_T:target=1.-target
			KEY_H:hints=0. if hints>0. else 12.
			KEY_1,KEY_2,KEY_3,KEY_4,KEY_5,KEY_6,KEY_7,KEY_8,KEY_9:visit(e.keycode-KEY_1+1)
			KEY_SPACE:
				if not fly and absf(dy)<.01:dy=6.7

func key(k):
	return float(Input.is_physical_key_pressed(k))

func ground(x,z):
	var a=floor(x*.5)*2.
	var b=floor(z*.5)*2.
	var u=(x-a)*.5
	var v=(z-b)*.5
	var y=height(a,b)
	return y+(height(a+2.,b+2.)-y)*minf(u,v)+(height(a+2.,b)-y)*maxf(0.,u-v)+(height(a,b+2.)-y)*maxf(0.,v-u)

func move(dt):
	if rider.flying:
		rider.ride(self,dt)
		return
	var p=eye.position
	var swim=caves.current<0 and p.y<.56 and ground(p.x,p.z)< -1.16
	var axis=Vector3(key(KEY_D)-key(KEY_A),0,key(KEY_S)-key(KEY_W))
	var speed=lerpf(5.,12.,key(KEY_SHIFT))
	if fly or swim:
		axis=eye.basis*axis+Vector3.UP*(key(KEY_SPACE)-key(KEY_CTRL))
		if fly:speed=lerpf(26.,135.,key(KEY_SHIFT))
		dy=0.
	else:
		axis=axis.rotated(Vector3.UP,eye.rotation.y)
		dy=maxf(-52.,dy-19.*dt)
	p+=axis.limit_length()*speed*dt
	p.y+=dy*dt
	p.x=clampf(p.x,-LIMIT+2,LIMIT-2)
	p.z=clampf(p.z,-LIMIT+2,LIMIT-2)
	if rider.on_isle>=0:
		var isle=rider.on_isle
		if isles.fraction(isle,p)>.952:
			p.x=eye.position.x
			p.z=eye.position.z
		for tree in isles.trunks:
			if p.distance_squared_to(tree[0])>36.:continue
			var diff=Vector2(p.x-tree[0].x,p.z-tree[0].z)
			if diff.length()<tree[1]+.28:
				diff=diff.normalized()*(tree[1]+.28)
				p.x=tree[0].x+diff.x
				p.z=tree[0].z+diff.y
		var surface=isles.top(isle,p)+1.73
		if p.y<surface or (dy<=0. and dy> -2. and p.y-surface<.37):
			p.y=surface
			dy=maxf(dy,0.)
		eye.position=p
		return
	if not fly and eye.position.y>180. and not isles.flight_ok(p) and isles.flight_ok(eye.position):
		fly=true
		dy=0.
	if fly and not isles.flight_ok(p):
		rider.notify_player("К островам — только на драконе. Он ждёт у утёса [3]")
		if not isles.flight_ok(Vector3(eye.position.x,p.y,eye.position.z)):p.y=eye.position.y
		p.x=eye.position.x
		p.z=eye.position.z
	if not fly:
		if swim:p.y=minf(.42,p.y)
		for obstacle in blocks:
			var rel=(p-obstacle[0]).rotated(Vector3.UP,-obstacle[1])
			if rel.y<obstacle[3]+1.6 and rel.y> -2 and absf(rel.x)<obstacle[2].x and absf(rel.z)<obstacle[2].y:
				p.x=eye.position.x
				p.z=eye.position.z
				break
		var cell=Vector2i(floori(p.x/TILE),floori(p.z/TILE))
		if tiles.has(cell):
			for t in tiles[cell].get_meta("trunks",[]):
				var d=Vector2(p.x-t.x,p.z-t.z)
				if d.length()<t.y+.22:
					d=d.normalized()*(t.y+.22)
					p.x=t.x+d.x
					p.z=t.z+d.y
	var in_forest=absf(p.x+865.)<249 and absf(p.z-226.)<201
	if in_forest and not fly:
		for t in grove.trunks:
			var diff=Vector2(p.x-t.x,p.z-t.z)
			if diff.length()<t.y+.42:
				diff=diff.normalized()*(t.y+.42)
				p.x=t.x+diff.x
				p.z=t.z+diff.y
	var floor_y=ground(p.x,p.z)+1.73
	var hit=caves.floor_at(p,eye.position,floor_y)
	p.x=hit.x
	p.z=hit.z
	floor_y=hit.y
	if caves.current>=0:p.y=minf(p.y,floor_y+1.74)
	if in_forest and not fly:
		floor_y=grove.support(p.x,p.z,eye.position.y-1.73,floor_y-1.73)+1.73
	if p.y<floor_y or (not fly and not swim and dy<=0 and dy> -2. and p.y-floor_y<.39):
		p.y=floor_y
		dy=maxf(0.,dy)
	if not fly:p=towns.collide(p,eye.position)
	eye.position=p
	wet=p.y<0. and caves.current<0
	ocean.position=Vector3(p.x,0,p.z)

func _process(delta):
	var dt=minf(delta,.08)
	clock+=dt
	towns.update(self,dt)
	if hero_mode and not rider.flying:
		if host and host.has_method("hero_eye_pos"):eye.position=host.hero_eye_pos()
		ocean.position=Vector3(eye.position.x,0,eye.position.z)
		wet=eye.position.y<0.6 and ground(eye.position.x,eye.position.z)<-1.16
	else:
		move(dt)
	rider.animate(self,dt)
	refresh()
	var start=Time.get_ticks_msec()
	while not todo.is_empty() and Time.get_ticks_msec()-start<9:
		build_next()
	meadow.update(self,dt)
	grove.vines.ivy.set_shader_parameter("gust",meadow.spring)
	if external_sky:
		grove.visible=eye.position.distance_to(grove.CENTER)<1240.
		caves.update(self)
		reef.update(clock,wet)
		hints-=dt
		hud.visible=hints>0. and not rider.flying and not hero_mode
		if hud.visible:
			hud.text="ПРИЛИВНАЯ ДОЛИНА  •  %d, %d м\n1 деревня · 3 дракон (E в седло) · 6/7 лес исполинов · 8 лианы · 9 риф · 0 город · F1/F2 пещеры · M карта · H подсказки"%[eye.position.x,eye.position.z]
		return
	dusk=move_toward(dusk,target,dt*.35)
	sky_mat.set_shader_parameter("dusk",dusk)
	cloud_mat.set_shader_parameter("drift",clock)
	cloud_mat.set_shader_parameter("dusk",dusk)
	sun.light_color=Color("fff1d2").lerp(Color("ff916b"),dusk)
	sun.light_energy=1.04-.38*dusk
	sun.rotation_degrees.x=-37.+dusk*24.
	grove.visible=eye.position.distance_to(grove.CENTER)<1240.
	env.fog_light_color=Color("007c52") if wet else Color("b0d7ef").lerp(Color("ffc1af"),dusk)
	env.fog_density=.057 if wet else .00158*13./sight
	env.fog_sky_affect=.98 if wet else .02
	env.ambient_light_color=Color("8ff7c4") if wet else Color("cfdbff").lerp(Color("f5b5c6"),dusk)
	env.ambient_light_energy=.63 if wet else .43-.12*dusk
	caves.update(self)
	reef.update(clock,wet)
	hints-=dt
	hud.visible=hints>0. and not rider.flying
	if hud.visible:
		hud.text="SKY CLIFF    /    Приливная долина     •     %d, %d м\nWASD   движение     Shift   ускорение     F   полёт     Space / Ctrl   вверх / вниз\n3   дракон · E   в седло / посадка     6 / 7   лес     8   лианы     9   риф    0   город    F1/F2   пещеры     T   закат     H   подсказки     Esc   курсор"%[eye.position.x,eye.position.z]
