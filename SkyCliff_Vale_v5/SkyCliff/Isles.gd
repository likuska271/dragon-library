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
func top(i,p):
	var d=p-center(i)
	return DATA[i].y+1.32*sin(d.x*.16)*sin(d.z*.13)+.52*sin(d.z*.3+d.x*.11)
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
	falls.shader=preload("res://cascade.gdshader")
	falls.set_shader_parameter("grain",preload("res://grain.png"))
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
	for ring in range(-24,22):
		var row=[]
		for j in 96:
			var a=TAU*j/96.
			var dir=Vector3(cos(a),0,sin(a))
			var p=dir*edge(i,a)
			var col=Color("719347")
			if ring<=0:
				p*=(ring+24.)/24.
				p.y=top(i,c+p)-c.y
				col=col.lerp(Color("bdc75d"),.37+.34*sin(p.x*.44+p.z*.42))
			else:
				var t=ring/21.
				var rib=sin(a*16.+i+t*2.)*.069+.041*cos(29.*a-3.*t)
				var shelf=.92-.12*smoothstep(.34,.42,t)+.12*sin(7.*a+i)*sin(PI*t)
				var scale_r=(1.-pow(t,1.21+.46*cos(i)))*(shelf+.078*cos(16.*t+a*3.)+rib)
				p*=scale_r
				p.y=(top(i,c+dir*edge(i,a))-c.y)*(1.-t)-height*t*(1.+(.16*sin(5.*a+i)+rib)*sin(PI*t))
				p.x+=radius*.29*t*t*cos(i*2.7)
				p.z+=radius*.21*t*sin(i)
				col=Color("484752").lerp(Color("ac9580"),.44+.25*sin(12.*a)+.15*cos(t*16.))
				if ring<3:col=col.lerp(Color("48763b"),.77)
			row.append([p,col.srgb_to_linear()])
		if prev.size():
			for j in 96:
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
	# Buttresses interrupt the long vertical faces and leave broken rock spurs below.
	for j in 29:
		var a=TAU*j/29.+i
		var d=Vector3(cos(a),0,sin(a))
		var t=.24+.37*absf(sin(1.7*j+i))
		var p=d*edge(i,a)*(.93-.67*t)
		p.y=-height*t
		var k=radius*(.076+.067*absf(sin(8.*a)))
		var pose=Basis(Vector3.UP,a)*Basis(Vector3.BACK,-.24+.12*sin(j))
		var key="stone"+str(j%4)
		if not batch.has(key):batch[key]=[]
		batch[key].append(Transform3D(pose*Basis.from_scale(Vector3(k,height*(.18+.16*absf(cos(j))),k*1.37)),p))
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
		p.y=top(i,c+p)-c.y-.22
		var size=rng.randf_range(.66,1.74)
		if j==0 and radius>26.:size=2.4
		put(batch,"oak"+str([0,1,1,2,3,4][j%6])+"_"+str(j%5),p,size)
		trunks.append([c+p,.51*size])
	for j in int(radius*radius*3.65):
		var a=rng.randf()*TAU
		var p=Vector3(cos(a),0,sin(a))*edge(i,a)*sqrt(rng.randf())*.99
		p.y=top(i,c+p)-c.y-.04
		var key="meadow"
		if j%55==0:key="bellflower"
		elif j%7==0:key="blue" if sin(p.x*.3+p.z*.27)>.1 else "gold"
		put(batch,key,p,rng.randf_range(.61,1.39))
	for j in int(radius*1.52):
		var a=rng.randf()*TAU
		var p=Vector3(cos(a),0,sin(a))*edge(i,a)*.984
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
	base.y=top(i,center(i)+base)-DATA[i].y+.45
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
