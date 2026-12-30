extends RefCounted
var bank = {}
var rng = RandomNumberGenerator.new()
var st: SurfaceTool
var solid = StandardMaterial3D.new()
var leaves=ShaderMaterial.new()
var breeze = ShaderMaterial.new()

func start():
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

func finish(key, mat):
	st.set_material(mat)
	bank[key] = st.commit()

func pt(p,c,n,u=0.0):
	st.set_color(c)
	st.set_normal(n)
	st.set_uv(Vector2(0,u))
	st.add_vertex(p)

func tri(a,b,c,tint):
	var n = (c-a).cross(b-a).normalized()
	pt(a,tint,n)
	pt(b,tint,n)
	pt(c,tint,n)

func rod(a,b,r,s,tint,steps=6):
	var d = (b-a).normalized()
	var x = d.cross(Vector3.FORWARD if abs(d.z)<0.9 else Vector3.RIGHT).normalized()
	for i in steps:
		var u = x.rotated(d,TAU*i/steps)
		var v = x.rotated(d,TAU*(i+1)/steps)
		tri(a+r*u,b+s*u,b+s*v,tint)
		tri(a+r*u,b+s*v,a+r*v,tint)

func randf2(a,b):
	return rng.randf_range(a,b)

func clump(o,size,col,k=6,rings=4,rag=.21,bend=0.):
	var prev=[]
	for j in range(rings+1):
		var row=[]
		var lat=PI*(float(j)/rings-.5)
		for i in k:
			var a=TAU*(i+.35*(j%2))/k
			var d=Vector3(cos(a)*cos(lat),sin(lat),sin(a)*cos(lat))
			var p=o+d*size*(randf2(1.-rag,1.+rag) if j>0 and j<rings else 1.)
			row.append([p,(d/size).normalized(),col*randf2(.79,1.14)*(.82+.18*d.y)])
		if j>0:
			for i in k:
				for v in [prev[i-1],prev[i],row[i],prev[i-1],row[i],row[i-1]]:
					pt(v[0],v[2],v[1],bend)
		prev=row

# A tapered Catmull-Rom sweep, with a frame transported along the limb.
func limb(points,radii,c,k=7):
	var back=[]
	var axis=Vector3.RIGHT
	var count=points.size()-1
	for j in range(3*count+1):
		var i=mini(j/3,count-1)
		var t=float(j-i*3)/3.
		var a=points[maxi(i-1,0)]
		var b=points[i]
		var d=points[i+1]
		var e=points[mini(i+2,count)]
		var center=b.cubic_interpolate(d,a,e,t)
		var tangent=(b.cubic_interpolate(d,a,e,t+.01)-b.cubic_interpolate(d,a,e,t-.01)).normalized()
		if absf(axis.dot(tangent))>.97:axis=Vector3.UP if absf(tangent.y)<.8 else Vector3.FORWARD
		axis=axis.slide(tangent).normalized()
		var row=[]
		for m in k:
			var normal=axis.rotated(tangent,TAU*m/k)
			row.append([center+normal*lerpf(radii[i],radii[i+1],t),normal,c*(.92+.11*cos(m*3.1))])
		if j>0:
			for m in k:
				for v in [back[m-1],row[m-1],row[m],back[m-1],row[m],back[m]]:
					pt(v[0],v[2],v[1])
		back=row

func spray(o,scale_v,c):
	var v=Vector3(randf2(-1,1),randf2(.22,1.),randf2(-1,1)).normalized()
	var side=v.cross(Vector3.UP).normalized()
	var up=side.cross(v)
	var corners=[-side-up,side-up,side+up,-side+up]
	for k in 4:
		for i in [k,(k+1)%4,4]:
			var uv=[Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN,Vector2(.5,.5)][i]
			var edge=corners[i] if i<4 else Vector3.ZERO
			st.set_color(c*(.88+.24*uv.y))
			st.set_normal((v+.44*edge).normalized())
			st.set_uv(Vector2(2.,0.)+uv)
			st.add_vertex(o+(edge-v*.31*edge.length())*scale_v)

func canopy():
	for q in 4:
		start()
		for j in 17:
			var d=Vector3.RIGHT.rotated(Vector3.UP,j*2.399)
			var p=d*randf2(.21,1.04)+Vector3.UP*randf2(-.34,.62)
			var c=Color("22513a").lerp(Color("94b854"),randf2(.06,.68)+p.y*.35)
			limb([Vector3.ZERO,p*.52+Vector3.UP*.1,p],[.043,.025,.005],Color("46372a"),5)
			for k in 6:
				spray(p+Vector3(randf2(-.22,.22),randf2(-.17,.17),randf2(-.25,.25)),Vector3(.58,.52,.62)*randf2(.84,1.3),c*randf2(.85,1.2))
		finish("crown"+str(q),leaves)

func blossom():
	start()
	limb([Vector3(0,-.29,0),Vector3(-.055,.33,0),Vector3(0,.69,0)],[.035,.029,.017],Color("296342"),6)
	for whorl in 2:
		for i in 6:
			var d=Vector3.RIGHT.rotated(Vector3.UP,i*TAU/6.+whorl*.52)
			var side=d.cross(Vector3.UP)
			var prev=[]
			for j in 8:
				var t=j/7.
				var r=(.48-.15*whorl)*t
				var center=Vector3.UP*(.68+(.31+.36*whorl)*t-.32*t*t)+d*r
				var row=[]
				for k in range(-2,3):
					var p=center+side*(k*.081*pow(maxf(0.,sin(PI*t)),.69))+Vector3.UP*(k*k*.013*sin(t*PI))
					var c=Color("18369e").lerp(Color("26ceff"),smoothstep(.0,.68,t)).lerp(Color("bfffff"),smoothstep(.68,1.,t))
					row.append([p,c*(1.-abs(k)*.11)])
				if j:
					for k in range(1,5):
						for v in [prev[k-1],prev[k],row[k],prev[k-1],row[k],row[k-1]]:pt(v[0],v[1],(Vector3.UP-d*.42).normalized())
				prev=row
	for i in 9:
		var p=Vector3.UP*(.91+.06*cos(i))+Vector3.RIGHT.rotated(Vector3.UP,i*2.4)*.105
		rod(Vector3.UP*.7,p,.011,.007,Color("ffb64c"),4)
		clump(p,Vector3(.024,.049,.024),Color("fff595"),5,3,.04)
	var mat=ShaderMaterial.new()
	mat.shader=preload("res://world/vale/bloom.gdshader")
	finish("bellflower",mat)

func tree(key,col,far,form,seed_id):
	start()
	rng.seed=seed_id
	var wood=Color(["4a332a","8b8271","543728","48342c","573725"][form])
	var height=randf2(.88,1.22)*[8.,12.,7.,10.,10.][form]
	var width=randf2(.84,1.18)*[3.5,1.75,4.35,2.4,3.][form]
	var lean=randf2(-.24,.24)*height
	var rad=[.54,.29,.62,.35,.42][form]
	var spine=[Vector3(0,-.8,0),Vector3.ZERO]
	var radii=[rad*1.52,rad*1.27]
	for i in range(1,6):
		var t=i*.2
		spine.append(Vector3(lean*t*t+.36*sin(t*5.),height*t,.36*sin(t*7.)))
		radii.append(rad*(1.-t*.96))
	limb(spine,radii,wood,5 if far else 9)
	if not far:
		for i in 6:
			var dir=Vector3.RIGHT.rotated(Vector3.UP,i*1.047)
			var along=dir.cross(Vector3.UP)
			var size=rad*(2.5+3.8*pow(.5+.5*sin(i*3.71+seed_id),2.))
			limb([spine[2]*.56,dir*rad+Vector3.UP*.24,dir*size*.61+along*size*.17,dir*size-Vector3.UP*.61],[rad*.66,rad*.48,rad*.26,.018],wood,7)
	var count=16 if form==3 else 10
	for i in count:
		var t=float(i)/count
		var u=(.19+.72*t)*5.
		var root=spine[int(u)+1].lerp(spine[int(u)+2],fmod(u,1.))
		var dir=Vector3.RIGHT.rotated(Vector3.UP,i*2.39+randf2(-.29,.29))
		var side=dir.cross(Vector3.UP)
		var span=width*(1.-pow(t,1.65)*.7)*randf2(.77,1.17)
		var rise=height*[.32,.29,.27,.078,.26][form]*randf2(.74,1.28)
		var tip=root+dir*span+Vector3.UP*rise
		var elbow=root.lerp(tip,.42)-Vector3.UP*rise*.19+side*randf2(-.4,.4)
		var fork=root.lerp(tip,.72)+side*randf2(-.36,.36)
		var base=rad*(.44-.23*t)
		if far:limb([root,elbow,tip],[base,.076,.022],wood,4)
		else:limb([root,elbow,fork,tip],[base*1.28,base*.74,base*.42,.026],wood,6)
		var size=Vector3(1.34,1.17,1.34)*randf2(.8,1.17)
		if form==1:size=Vector3(.88,1.74,.94)
		if form==2:size.y=.81
		if form==3:size=Vector3(1.27,.71,1.24)*(1.33-t*.62)
		if form==4:size=Vector3(1.15,1.74,1.03)
		for j in (1 if far else 3):
			var dest=tip
			if j:
				var origin=elbow if j==1 else fork
				dest=origin+(dir*.48+side*(1. if j==1 else -1.))*span*.45+Vector3.UP*randf2(.46,1.45)
				if form==4:dest.y-=1.7
				limb([origin,origin.lerp(dest,.48)+dir*.28,dest],[base*.61,.052,.013],wood,4)
			var c=col*randf2(.76,1.15)
			for leaf_layer in 3:spray(dest,size*1.21,c*.86)
			for m in (5 if far else 9):
				var v=Vector3(randf2(-1,1),randf2(-1,1),randf2(-1,1)).normalized()
				spray(dest+v*size*.59,size*(1.09 if far else .89),c*randf2(.89,1.21))
	# Foliage around the tip avoids an exposed central stem.
	for i in 7:spray(spine.back(),Vector3(1.42,1.53,1.42),col)
	finish(key,leaves)

func meadow():
	# v88 оптимизация: 15 травинок вместо 28, но шире и чуть выше —
	# покрытие то же, треугольников пучка 45 вместо 84
	start()
	for i in 15:
		var v=Vector3.RIGHT.rotated(Vector3.UP,i*2.4)
		var a=v*randf2(.01,.50)-Vector3.UP*.07
		var length_b=randf2(.30,.72)
		var mid=a+Vector3.UP*length_b*.6+v*.039
		var tip=a+Vector3.UP*length_b+v*randf2(.07,.30)
		var t=v.cross(Vector3.UP)*randf2(.026,.048)
		var tint=Color("94ae52")*randf2(.7,1.17)
		for p in [a-t,a+t,mid+t*.62,a-t,mid+t*.62,mid-t*.62,mid-t*.62,mid+t*.62,tip]:
			var u=clampf((p.y-a.y)/length_b,0.,1.)
			pt(p,tint*(.42+.86*u),Vector3.UP,u)
	finish("meadow",breeze)

func tuft(key,tint,h):
	start()
	for i in 32:
		var v=Vector3.RIGHT.rotated(Vector3.UP,randf2(0,TAU))
		var p=v*randf2(0,.52)-Vector3.UP*.09
		var t=v.cross(Vector3.UP)*randf2(.018,.049)*sqrt(h)
		var b=p+Vector3.UP*randf2(.24,.62)*h+v*.25
		var c=tint*randf2(.63,1.15)
		pt(p-t,c*.37,Vector3.UP)
		pt(p+t,c*.37,Vector3.UP)
		pt(b,c*1.37,Vector3.UP,h)
		if key in ["blue","gold"] and i%5==0:
			var col=Color("4793ef") if key=="blue" else Color("ffad21")
			clump(b,Vector3(.043,.061,.043),col*.95,4,2,.21,h)
	finish(key,breeze)

func _init():
	rng.seed=5027
	leaves.shader=preload("res://world/vale/leaves.gdshader")
	leaves.set_shader_parameter("sprig",preload("res://world/vale/spray.svg"))
	leaves.set_shader_parameter("grain",preload("res://world/vale/grain.png"))
	solid.vertex_color_use_as_albedo=true
	solid.vertex_color_is_srgb=true
	solid.cull_mode=BaseMaterial3D.CULL_DISABLED
	solid.roughness=.92
	breeze.shader=preload("res://world/vale/wind.gdshader")
	for i in 5:
		var c=Color(["678539","345c39","d2491f","ec9025","982934"][i])
		for variant in 5:
			var form=[0,1,2,3,4][variant]
			var hue=c if form!=3 else Color("305a44").lerp(Color("61813c"),.15*i)
			for far in [false,true]:
				tree(("far" if far else "oak")+str(i)+"_"+str(variant),hue,far,form,237+i*107+variant)
	canopy()
	blossom()
	meadow()
	tuft("grass",Color("83983e"),1.)
	tuft("blue",Color("327398"),1.2)
	tuft("gold",Color("d4a529"),.91)
	tuft("kelp",Color("249578"),4.6)
	for i in 4:
		start()
		clump(Vector3.ZERO,Vector3(1.4,.93,1.),Color(["736f68","928271","554f4c","7a7a78"][i]),8,5,.31)
		finish("stone"+str(i),solid)
	for i in 2:
		start()
		var c=Color("f55e56" if i==0 else "ffab41")
		for j in 9:
			var p=Vector3(randf2(-.7,.7),randf2(.4,1.5),randf2(-.38,.38))
			rod(Vector3.ZERO,p,.105,.055,c)
			for k in 4:
				var a=p*randf2(.5,1.)
				var b=a+Vector3(randf2(-.4,.4),randf2(.2,.52),randf2(-.13,.13))
				rod(a,b,.055,.025,c)
				clump(b,Vector3.ONE*.064,c*1.6,4,2)
		finish("coral"+str(i),solid)
	start()
	clump(Vector3.ZERO,Vector3(.38,.141,.09),Color("49dedd"),8)
	tri(Vector3(-.25,0,0),Vector3(-.54,.18,0),Vector3(-.54,-.18,0),Color.ORANGE)
	clump(Vector3(.23,.042,0),Vector3(.044,.045,.099),Color.BLACK,5,3)
	finish("fish",solid)
