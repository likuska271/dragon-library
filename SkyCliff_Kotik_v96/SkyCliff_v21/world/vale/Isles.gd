extends Node3D
# Centre, altitude, centre Z and mean radius.
const DATA=[
	Vector4(264,233,-85,47),Vector4(408,302,-131,59),
	Vector4(191,318,-235,33),Vector4(321,370,-321,48),
	Vector4(511,226,-266,32),Vector4(77,274,-114,25),
	Vector4(425,417,-354,22),Vector4(354,253,26,20),
	Vector4(159,216,-35,12),Vector4(322,298,-194,14),
	Vector4(483,352,-57,16),Vector4(100,393,-267,18)]
var rng=RandomNumberGenerator.new()
var falls=ShaderMaterial.new()
var terrain
var flora
var trunks=[]
func center(i):
	var p=DATA[i]
	return Vector3(p.x,p.y,p.z)
func edge(i,a):
	return DATA[i].w*(1.+.083*sin(3.*a+i)+.055*cos(7.*a-.61*i)+.036*sin(13.*a+2.*i))
func fraction(i,p):
	var d=p-center(i)
	return Vector2(d.x,d.z).length()/edge(i,atan2(d.z,d.x))
func springs(i):
	if DATA[i].w<25.:return []
	return [1.71+sin(i)*.69,2.92] if DATA[i].w>38. else [1.71+sin(i)*.69]
func basin(i,d):
	var dist=999.
	for a in springs(i):
		dist=minf(dist,d.distance_to(Vector3(cos(a),0,sin(a))*(edge(i,a)-4.5)))
	return dist
func top(i,p):
	var d=p-center(i)
	var r=basin(i,Vector3(d.x,0,d.z))
	return DATA[i].y+lerpf(-.82+1.52*smoothstep(4.5,6.6,r),1.32*sin(d.x*.16)*sin(d.z*.13)+.52*sin(d.z*.3+d.x*.11),smoothstep(7.,10.,r))
func active_at(p,margin=0.):
	for i in DATA.size():
		var d=p-center(i)
		if absf(d.x)>DATA[i].w*1.25+margin or absf(d.z)>DATA[i].w*1.25+margin:continue
		if Vector2(d.x,d.z).length()<edge(i,atan2(d.z,d.x))+margin:return i
	return -1
func flight_ok(p):
	for s in DATA:
		if p.y>s.y-2.1*s.w-17. and p.y<s.y+32. and Vector2(p.x-s.x,p.z-s.z).length()<s.w*1.22+25.:return false
	return true

func setup(world):
	flora=world.flora
	terrain=world.land
	falls.shader=preload("res://world/vale/cascade.gdshader")
	falls.set_shader_parameter("grain",preload("res://world/vale/grain.png"))
	rng.seed=1804
	for i in DATA.size():build(i)

func build(i):
	var c=center(i)
	var radius=DATA[i].w
	var parent=Node3D.new()
	parent.name="Isle_%02d"%(i+1)
	parent.position=c
	add_child(parent)
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var prev=[]
	var height=radius*(1.06+.75*absf(sin(i*1.78+1.1)))
	for ring in range(-48,61):
		var row=[]
		for j in 160:
			var a=TAU*j/160.
			var dir=Vector3(cos(a),0,sin(a))
			var p=dir*edge(i,a)
			var col=Color("719347")
			if ring<=0:
				p*=(ring+48.)/48.
				p.y=top(i,c+p)-c.y
				col=col.lerp(Color("bdc75d"),.37+.34*sin(p.x*.44+p.z*.42))
			else:
				var t=ring/60.
				var a1=a+.055*t+.021*sin(t*8.+i)
				var seam=pow(1.-absf(sin(a1*9.+.8*sin(a1*4.+i)+i)),4.)
				var facet=absf(cos(6.*a1+i))-.53
				var layer=t+.023*sin(a*2.+i)+.012*cos(a*5.-3.*t)
				var terrace=0.
				for k in 6:
					var v=.145*k+.09+.045*sin(i+k*7.)
					terrace+=(.055+.025*cos(k+i))*smoothstep(v,v+.032,layer)
				var ribs=.14*facet+.074*sin(a1*4.+i)-.134*seam+.024*cos(26.*a1+4.*layer)
				var width=1.-.33*t-terrace+ribs*smoothstep(0.,.09,t)
				width*=pow(maxf(0.,1.-pow(t,3.8)),.72)
				p*=width
				p.y=(top(i,c+dir*edge(i,a))-c.y)*(1.-t)-height*(t+.044*sin(a*3.+i)*sin(PI*t))
				p.x+=radius*.23*t*t*cos(i*2.7)
				p.z+=radius*.21*t*sin(i)
				col=Color("4b4850").lerp(Color("ac9276"),clampf(.62-.35*t+.11*sin(layer*117.)+.31*facet-.35*seam,0.,1.))
				if ring<6:col=col.lerp(Color("48763b"),.7*(1.-ring/6.))
			row.append([p,col.srgb_to_linear()])
		if prev.size():
			for j in 160:
				for v in [prev[j-1],row[j-1],row[j],prev[j-1],row[j],prev[j]]:
					st.set_color(v[1])
					st.add_vertex(v[0])
		prev=row
	st.index()
	st.generate_normals()
	var ob=MeshInstance3D.new()
	ob.mesh=st.commit()
	ob.material_override=terrain
	parent.add_child(ob)
	var batch={}
	var wood=Color("493b2c")
	flora.start()
	for j in int(radius*1.35):
		var a=rng.randf()*TAU
		var d=Vector3(cos(a),0,sin(a))
		var p=d*(edge(i,a)*.92)
		p.y=top(i,c+p)-c.y-.4
		var length_r=rng.randf_range(.27,1.53)*radius
		var path=[p]
		var sizes=[.54]
		for k in range(1,8):
			var t=k/7.
			path.append(p+d*(2.45+1.43*sin(t*5.+a))+Vector3(sin(7.*t+a)*1.6,-length_r*t,cos(6.*t+a)))
			sizes.append(.41*(1.-t)+.015)
			if k<5 and j%2==0:put(batch,"crown"+str(j%4),path.back(),rng.randf_range(.62,2.1))
		flora.limb(path,sizes,wood,5)
	var roots=MeshInstance3D.new()
	flora.st.set_material(flora.solid)
	roots.mesh=flora.st.commit()
	parent.add_child(roots)
	for j in int(radius*.69):
		var a=rng.randf()*TAU
		var d=Vector3(cos(a),0,sin(a))
		var p=d*edge(i,a)*rng.randf_range(.42,.85)
		if basin(i,p)<7.:continue
		p.y=top(i,c+p)-c.y-.22
		var size=rng.randf_range(.66,1.74)
		if j==0 and radius>26.:size=2.4
		put(batch,"oak"+str([0,1,1,2,3,4][j%6])+"_"+str(j%5),p,size)
		trunks.append([c+p,.51*size])
	for j in int(radius*radius*3.65):
		var a=rng.randf()*TAU
		var p=Vector3(cos(a),0,sin(a))*edge(i,a)*sqrt(rng.randf())*.99
		if basin(i,p)<7.:continue
		p.y=top(i,c+p)-c.y-.04
		var key="meadow"
		if j%55==0:key="bellflower"
		elif j%7==0:key="blue" if sin(p.x*.3+p.z*.27)>.1 else "gold"
		put(batch,key,p,rng.randf_range(.61,1.39))
	for j in int(radius*1.52):
		var a=rng.randf()*TAU
		var p=Vector3(cos(a),0,sin(a))*edge(i,a)*.984
		if basin(i,p)<7.:continue
		p.y=top(i,c+p)-c.y-.89
		put(batch,"stone"+str(j%4),p,rng.randf_range(.7,2.45))
	for key in batch:
		var inst=MultiMeshInstance3D.new()
		var mm=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.mesh=flora.bank[key]
		mm.instance_count=batch[key].size()
		for j in mm.instance_count:mm.set_instance_transform(j,batch[key][j])
		inst.multimesh=mm
		if key in ["meadow","gold","blue","bellflower"]:
			inst.visibility_range_end=144.
			inst.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(inst)
	if radius>=25.:
		fall(parent,i,1.71+sin(i)*.69,height)
		if radius>38.:fall(parent,i,2.92,height*.83)
func put(batch,key,p,s):
	if not batch.has(key):batch[key]=[]
	batch[key].append(Transform3D(Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3.ONE*s),p))
func fall(parent,i,a,h):
	var dir=Vector3(cos(a),0,sin(a))
	var base=dir*edge(i,a)
	base.y=.08
	var pool=MeshInstance3D.new()
	pool.mesh=CylinderMesh.new()
	pool.mesh.top_radius=5.96
	pool.mesh.bottom_radius=5.96
	pool.mesh.height=.12
	pool.position=dir*(edge(i,a)-4.5)
	pool.material_override=ShaderMaterial.new()
	pool.material_override.shader=preload("res://world/vale/water.gdshader")
	pool.material_override.set_shader_parameter("grain",preload("res://world/vale/grain.png"))
	parent.add_child(pool)
	for j in range(4,33):
		var rock=MeshInstance3D.new()
		rock.mesh=flora.bank["stone"+str(j%4)]
		rock.position=pool.position+dir.rotated(Vector3.UP,j*TAU/36.)*rng.randf_range(5.55,6.34)
		rock.scale=Vector3(1.05,rng.randf_range(.41,1.04),.85)
		rock.rotation.y=rng.randf()*TAU
		parent.add_child(rock)
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var prev=[]
	for j in 49:
		var t=j/48.
		var p=base+dir*(sqrt(t)*14.-.7)-Vector3.UP*(t*(h+94.))
		var row=[]
		for k in 9:
			var u=k/8.
			row.append([p+dir.cross(Vector3.UP)*(u-.5)*(6.1+9.*t)+dir*.52*cos(u*18.),Vector2(u,t)])
		if j:
			for k in range(1,9):
				for v in [prev[k-1],prev[k],row[k],prev[k-1],row[k],row[k-1]]:
					st.set_uv(v[1])
					st.add_vertex(v[0])
		prev=row
	var ob=MeshInstance3D.new()
	ob.mesh=st.commit()
	ob.material_override=falls
	ob.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(ob)
