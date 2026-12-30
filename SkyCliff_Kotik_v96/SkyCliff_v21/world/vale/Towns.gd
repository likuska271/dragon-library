extends Node3D
const CITY=Vector3(-1520,46,242)
var sites={}
var active=[]
var plots=[]
var mats={}
var models={}
var doors=[]
var group={}
var cube=BoxMesh.new()
var clock=0.
var total=0
var city_count=0
var custom=[]
var loaded=[]
var region=Vector2i(999,999)
var glass=StandardMaterial3D.new()

func setup(w):
	glass.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color=Color(.47,.81,.95,.18)
	glass.roughness=.12
	glass.cull_mode=BaseMaterial3D.CULL_DISABLED
	for x in range(-7,8):
		for z in range(-7,8):
			if x==0 and z==0:continue
			var key=Vector2i(x,z)
			var r=RandomNumberGenerator.new()
			r.seed=hash(Vector3i(x,z,w.world_seed))
			var c=Vector2(x,z)*4096.
			for i in 12:
				var p=c+Vector2(r.randf_range(-1270,1270),r.randf_range(-1270,1270))
				var h=w.height(p.x,p.y)
				if h>10. and h<126.:
					var num=1 if r.randf()<.44 else r.randi_range(4,10)
					sites[key]=[Vector3(p.x,h,p.y),num]
					total+=num
					break
	for i in range(-4,5):
		for j in range(-4,5):
			if i==0 or j==0 or (abs(i)<=1 and abs(j)<=1):continue
			var dir=PI*.5*sign(-i) if abs(i)<=abs(j) else (0. if j<0 else PI)
			plots.append([CITY+Vector3(i*16,0,j*16),dir,(i*7+j+80)%5])
	plots.append([CITY+Vector3(0,0,-29),0.,5])
	plots.append([CITY+Vector3(0,0,-60),0.,6])
	city_count=plots.size()
	total+=city_count+w.houses.size()
	print("Houses ",total," city ",city_count," other sites ",sites.size())

func level(x,z,h):
	if absf(x+1520)<190. and absf(z-242)<190.:
		return lerpf(46.,h,smoothstep(87.,183.,maxf(absf(x+1520),absf(z-242))))
	if absf(x)<56. and absf(z)<56.:
		for a in home_bases:
			var d=Vector2(x-a.x,z-a.z).length_squared()
			if d<91.:return lerpf(a.y,h,smoothstep(6.7,9.5,sqrt(d)))
	if absf(x)<2000 and absf(z)<2000:return h
	var key=Vector2i(roundi(x/4096.),roundi(z/4096.))
	if not sites.has(key):return h
	var c=sites[key][0]
	var r=14. if sites[key][1]==1 else 48.
	return lerpf(c.y,h,smoothstep(r,r+62.,maxf(absf(x-c.x),absf(z-c.z))))

var home_bases=[]
func paved(x,z):
	if absf(x+1520)<80. and absf(z-242)<80.:return true
	if absf(x)<55. and absf(z)<55.:
		for a in home_bases:
			if Vector2(x-a.x,z-a.z).length_squared()<41.:return true
	if absf(x)<2000 and absf(z)<2000:return false
	var site=sites.get(Vector2i(roundi(x/4096.),roundi(z/4096.)))
	return site!=null and absf(x-site[0].x)<(8. if site[1]==1 else 42.) and absf(z-site[0].z)<17.

func material(key):
	if key=="glass":return glass
	if not mats.has(key):
		var m=ShaderMaterial.new()
		m.shader=preload("res://world/vale/timber.gdshader")
		m.set_shader_parameter("tint",Color(key.substr(1)))
		m.set_shader_parameter("kind",int(key.left(1)))
		m.set_shader_parameter("grain",preload("res://world/vale/grain.png"))
		mats[key]=m
	return mats[key]

func part(x,y,z,a,b,c,mat,roll=0.):
	if not group.has(mat):group[mat]=[]
	group[mat].append(Transform3D(Basis(Vector3(0,0,1),roll)*Basis.from_scale(Vector3(a,b,c)),Vector3(x,y,z)))

func collect(id):
	var result=[]
	for mat in group:
		var mm=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.mesh=cube
		mm.instance_count=group[mat].size()
		for i in mm.instance_count:mm.set_instance_transform(i,group[mat][i])
		result.append([mm,material(mat)])
	models[id]=result
	group.clear()

func design(id):
	var dark="3432b20"
	var wood="08f5733"
	var wall=["1c5af89","0bc8953","1ad9984","0a46743","1b3a68a","1d3ac74","1979085"][id]
	var roof=["2564941","27e392d","2355256","263452c","2395241","2883926","234484a"][id]
	part(0,-1.,0,8.35,2.35,7.36,"16d655b")
	part(0,.22,0,8.12,.12,7.08,wood)
	for s in [-1,1]:
		part(s*3.93,2.,0,.28,3.55,7.,wall)
		for z in [-3.5,0.,3.5]:part(s*4.,2.,z,.32,3.64,.34,dark)
		for j in [-1,1]:
			var x=s*2.35
			var z=3.45*j
			part(s*1.275,2.,z,.55,3.54,.27,wall)
			part(s*3.55,2.,z,.8,3.54,.27,wall)
			part(x,.78,z,1.6,1.08,.27,wall)
			part(x,3.3,z,1.6,.94,.27,wall)
			part(x,2.075,z,1.6,1.51,.045,"glass")
			for a in [-1,0,1]:
				part(x+a*.79,2.075,z,.085,1.63,.32,dark)
				part(x,2.075+a*.765,z,1.71,.085,.32,dark)
			part(x,1.25,z,1.92,.15,.65,wood)
			part(s*1.045,2.,z,.175,3.67,.41,dark)
			part(s*2.07,4.98,j*3.59,5.05,.24,.31,dark,-s*.59)
		part(s*2.24,4.96,0,5.64,.24,8.81,roof,-s*.59)
		for z in [-4.33,4.33]:part(s*2.29,4.89,z,5.62,.29,.2,dark,-s*.59)
		part(s*1.27,1.65,4.96,.21,3.3,.21,dark)
		part(s*.74,3.28,4.45,1.88,.18,1.86,roof,-s*.39)
		part(s*1.88,1.21,-1.49,1.52,.14,1.16,wood)
		for u in [-1,1]:
			for v in [-1,1]:part(s*1.88+u*.58,.74,-1.49+v*.45,.12,.98,.12,dark)
		part(s*1.88,.68,-.58,1.41,.2,.39,wood)
		for u in [-1,1]:part(s*1.88+u*.48,.46,-.58,.15,.42,.29,dark)
		for y in [1.,1.65,2.3]:part(s*3.58,y,.92,.44,.12,2.4,wood)
		for k in 6:part(s*3.57,1.92,.16+k*.18,.25,.44+.12*sin(k),.15,["0476349","0944836","0354c68"][k%3])
	part(0,2.,-3.45,2.,3.54,.27,wall)
	part(0,3.25,3.45,2.,.99,.27,wall)
	part(0,3.68,0,8.6,.27,7.6,dark)
	for i in 15:part(0,3.85+.17*i,0,7.76-.51*i,.18,7.03,wood)
	part(0,6.54,0,.35,.28,9.,dark)
	part(-2.39,5.52,-2.,.91,3.59,1.06,"1796859")
	part(-2.39,7.32,-2.,1.22,.22,1.33,"1534d43")
	for i in 3:part(0,.19-.12*i,3.79+.41*i,2.56,.18,.46,"1867360")
	part(0,.302,.52,1.57,.026,4.62,"08b322c")
	if id==6:
		for y in [6.,10.,14.,18.]:
			part(0,y,0,4.6,4.,4.6,wall)
			part(0,y+1.91,0,5.3,.35,5.3,dark)
			for s in [-1,1]:
				part(s*2.,y,2.36,.34,4.,.27,dark)
				part(s*.69,y,2.36,.75,2.,.12,"0352924")
		for i in 16:part(0,20.+i*.41,0,6.35-i*.39,.45,6.35-i*.39,roof)
	if id==5:
		part(0,4.79,3.73,3.65,1.04,.22,dark)
		part(0,1.,-2.85,6.85,1.45,.65,wood)
		part(0,1.79,-2.85,7.,.16,.85,dark)
	collect(id)

func build(p,rotation_y,id):
	if not models.has(id):design(id)
	var home=Node3D.new()
	home.position=p
	home.rotation.y=rotation_y
	add_child(home)
	for item in models[id]:
		var ob=MultiMeshInstance3D.new()
		ob.multimesh=item[0]
		ob.material_override=item[1]
		home.add_child(ob)
	var hinge=Node3D.new()
	hinge.position=Vector3(-.96,.28,3.62)
	home.add_child(hinge)
	for j in 4:
		var ob=MeshInstance3D.new()
		ob.mesh=cube
		ob.scale=[Vector3(1.92,2.48,.13),Vector3(1.88,.16,.17),Vector3(1.88,.16,.17),Vector3(.13,.13,.26)][j]
		ob.position=[Vector3(.96,1.24,0),Vector3(.96,.41,0),Vector3(.96,2.06,0),Vector3(1.67,1.2,0)][j]
		ob.material_override=material(["3694328","03a241f","03a241f","0e0a440"][j])
		hinge.add_child(ob)
	if id==5:
		var text=Label3D.new()
		text.text="ЛУННЫЙ ЛИС"
		text.position=Vector3(0,4.78,3.86)
		text.font_size=90
		text.modulate=Color("ffd89b")
		home.add_child(text)
	active.append([home,hinge,id])

func update(w,dt):
	var eye=w.eye.position
	var r=Vector2i(floori(eye.x/128.),floori(eye.z/128.))
	if region!=r:
		region=r
		var wanted=[]
		if eye.distance_to(CITY)<930.:wanted.append(CITY)
		if eye.length()<980.:wanted.append(Vector3.ZERO)
		for site in sites.values():
			if site[0].distance_to(eye)<880.:wanted.append(site[0])
		if wanted!=loaded:
			loaded=wanted
			for obj in active:obj[0].queue_free()
			active.clear()
			for a in custom:build(a[0],a[1],a[2])
			if eye.distance_to(CITY)<930.:
				for a in plots:build(a[0],a[1],a[2])
			if eye.length()<980.:
				for i in home_bases.size():build(home_bases[i],w.houses[i].z,i%5)
			for site in sites.values():
				if site[0].distance_to(eye)>880.:continue
				for i in site[1]:
					var offset=Vector3((i/2-(site[1]-1)/4.)*15.,0.,8. if i%2 else -8.)
					build(site[0]+offset,PI if i%2 else 0.,i%5)
	for obj in active:
		if obj[0].position.distance_squared_to(eye)>130.:continue
		var p=obj[0].to_local(eye)
		var open=absf(p.x)<2. and absf(p.z-3.53)<3.15
		obj[1].rotation.y=move_toward(obj[1].rotation.y,1.64 if open else 0.,dt*8.)

func collide(p,old):
	var local=p-CITY
	if absf(absf(local.x)-8.)<1.46 and absf(local.y)<3.:
		for i in 6:
			if absf(local.z+17.-6.5*i)<2.06:
				p.x=old.x
				p.z=old.z
	for obj in active:
		var home=obj[0]
		if home.position.distance_squared_to(p)>140.:continue
		var q=home.to_local(p)
		if q.y>6.:continue
		var x=absf(q.x)
		if x<4.38 and absf(q.z)<3.88:
			var blocked=x>3.49 or q.z< -3.08 or (q.z>3.05 and (x>.74 or obj[1].rotation.y<1.38))
			if x> .91 and x<2.86 and q.z> -2.35 and q.z< -.15:blocked=true
			if obj[2]==5 and q.z< -2.17:blocked=true
			if blocked:
				p.x=old.x
				p.z=old.z
				q=home.to_local(p)
			if absf(q.x)<4.15 and absf(q.z)<3.73:
				p.y=clampf(p.y,2.01+home.position.y,home.position.y+3.33)
	return p

func market():
	var plaza=Node3D.new()
	plaza.position=CITY
	add_child(plaza)
	part(0,.004,0,156.,.04,156.,"1938779")
	for i in 12:
		var s=-1 if i%2 else 1
		var x=s*8.
		var z=-17.+(i/2)*6.5
		for a in [-1,1]:
			for b in [-1,1]:part(x+a*1.49,1.52,z+b*2.,.13,3.,.13,"3463025")
		part(x,.53,z,2.4,1.05,3.8,"0824c2b")
		for j in 9:
			part(x,3.04,z-2.+j*.50,3.9,.13,.51,"0dbbd84" if j%2==0 else ["0913634","026685c","0345881"][i%3],.21*s)
			part(x-s*1.92,2.48,z-2.+j*.50,.09,.38,.51,"0dbbd84" if j%2==0 else ["0913634","026685c","0345881"][i%3])
		for j in 5:part(x,1.23,z-1.42+j*.71,1.88,.42,.58,["09e4931","06b9035","0cc8b38"][(i+j)%3])
	collect(20)
	for item in models[20]:
		var ob=MultiMeshInstance3D.new()
		ob.multimesh=item[0]
		ob.material_override=item[1]
		plaza.add_child(ob)
