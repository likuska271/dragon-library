extends Node3D
var f
var fish=[]
var dust=MultiMeshInstance3D.new()
var plant=ShaderMaterial.new()
var scales=ShaderMaterial.new()
var rng=RandomNumberGenerator.new()
func rr(a,b):return rng.randf_range(a,b)

func strip(p,d,height,reach,width,col,tip,steps,phase,sway):
	var prev=[]
	var side=d.cross(Vector3.UP)
	for i in steps+1:
		var t=float(i)/steps
		var bend=sin(t*PI)
		var center=p+Vector3.UP*(t*height+.14*reach*bend)+d*(reach*t*t+.09*sin(t*TAU+phase)*bend)
		var across=side.rotated(Vector3.UP,sin(phase+t*4.)*.88)
		var radius=width*(.13*(1.-t)+pow(maxf(bend,0.),.74))
		var c=col.lerp(tip,smoothstep(.45,1.,t))*(.62+.49*t)
		var row=[]
		for j in [-1,1]:
			var v=center+across*radius*j+Vector3.UP*(width*j*sin(t*7.+phase)*.36)
			row.append([v,Vector2(.5+.5*j,sway+t*(.12+height*.065)),c])
		if i:
			for q in [prev[0],prev[1],row[1],prev[0],row[1],row[0]]:
				f.st.set_color(q[2])
				f.st.set_uv(q[1])
				f.st.set_normal((Vector3.UP+d).normalized())
				f.st.add_vertex(q[0])
		prev=row

func gardens():
	for j in 3:
		f.start()
		for i in 16:
			var d=Vector3.RIGHT.rotated(Vector3.UP,rr(0.,TAU))
			var c=Color(["708b22","147448","177658"][j])*rr(.72,1.3)
			var tip=Color(["cced46","3cd7ac","58a9e3"][j])
			if i%6==0:tip=Color(["ffe055","ff5186","f9933a"][j])
			strip(d*rr(.01,.37)-Vector3.UP*.14,d,rr(.42,1.),rr(.1,.45),rr(.035,.088),c,tip,4,rr(0.,TAU),0.)
		f.finish("sea"+str(j),plant)
	for j in 3:
		f.start()
		var height=rr(4.6,7.1)
		var angle=rr(0.,TAU)
		var prev=Vector3.DOWN*.25
		for i in 29:
			var t=i/28.
			var p=Vector3(.34*sin(t*6.+angle)*t,height*t,.26*sin(t*7.)*t)
			if i:
				var d=Vector3.RIGHT.rotated(Vector3.UP,angle+i*2.83)
				var normal=d.cross(Vector3.UP)
				for s in [normal,d]:
					var radius=s*.042*(1.-t*.71)
					for a in [prev-radius,prev+radius,p+radius,prev-radius,p+radius,p-radius]:
						f.pt(a,Color("487830"),Vector3.UP,maxf(0.,a.y)*.083)
				var c=Color(["146238","13524b","5b7626"][j])
				var tip=Color(["56bc57","51ccad","bbd751"][j])
				strip(p,d,rr(.42,1.43),rr(.68,1.44)*(1.08-t*.55),rr(.115,.258),c,tip,10,i*.81,p.y*.083)
			prev=p
		f.finish("frond"+str(j),plant)
	for j in 3:
		f.start()
		var a=Color(["d98d22","2cc5a8","c2475f"][j])
		for i in 14:
			var d=Vector3.RIGHT.rotated(Vector3.UP,i*2.4)
			var p=d*(1.-i*.052)+Vector3.UP*(.127*i)
			f.clump(p,Vector3(.96,.18,.84)*rr(.63,1.12),a*rr(.72,1.23),12,4,.21)
		f.finish("shelf"+str(j),plant)

func species(kind):
	f.start()
	var back=Color(["143267","ae3632","244b3a"][kind])
	var stripe=Color(["32ecff","ffc33d","bdda42"][kind])
	var fin=Color(["69bcec","ec6127","ff7849"][kind])
	var belly=Color("f6e8cd")
	var prev=[]
	for i in 19:
		var t=i/18.
		var r=pow(maxf(0.,sin(PI*t)),.61)*(.58+.62*t)+.06*(1.-t)
		var row=[]
		for j in 14:
			var a=j*TAU/14.
			var y=cos(a)
			var c=back.lerp(belly,smoothstep(.12,.77,-y))
			if j in [3,11]:c=stripe*1.24
			if kind==2 and i%5<2 and i<13:c*=.39
			var p=Vector3(t*.92-.47,y*.19*r,sin(a)*.126*r)
			row.append([p,Vector3(t-.59,y,sin(a)).normalized(),c])
		if i:
			for j in 14:
				for v in [prev[j-1],prev[j],row[j],prev[j-1],row[j],row[j-1]]:f.pt(v[0],v[2],v[1])
		prev=row
	for sign_y in [-1,1]:
		f.tri(Vector3(-.39,.054*sign_y,0),Vector3(-.78,.24*sign_y,0),Vector3(-.64,0,0),fin)
		f.tri(Vector3(-.39,.054*sign_y,0),Vector3(-.64,0,0),Vector3(-.39,-.06*sign_y,0),fin)
		f.tri(Vector3(.17,-.03,.115*sign_y),Vector3(-.14,-.146,.21*sign_y),Vector3(.02,.012,.12*sign_y),stripe)
		var eye=Vector3(.282,.034,.104*sign_y)
		f.clump(eye,Vector3.ONE*.045,Color("ffd060"),7,4,.01)
		f.clump(eye+Vector3(0,0,.022*sign_y),Vector3.ONE*.034,Color("071120"),7,4,.01)
	f.tri(Vector3(.14,.15,0),Vector3(-.13,.31,0),Vector3(-.27,.09,0),fin)
	f.finish("shoal"+str(kind),scales)

func create(flora):
	f=flora
	rng.seed=1234
	plant.shader=preload("res://reef.gdshader")
	scales.shader=preload("res://swim.gdshader")
	gardens()
	for j in 3:species(j)
	for i in 112:
		var ob=MeshInstance3D.new()
		var g=i/16
		ob.mesh=f.bank["shoal"+str(g%3)]
		ob.scale=Vector3.ONE*rr(.34,.79)
		add_child(ob)
		fish.append([ob,Vector3(rr(-2.2,2.2),rr(-.71,.71),rr(-1.,1.)),g])
	var mm=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.use_custom_data=true
	mm.mesh=QuadMesh.new()
	mm.mesh.size=Vector2.ONE
	mm.mesh.material=ShaderMaterial.new()
	mm.mesh.material.shader=preload("res://plankton.gdshader")
	mm.instance_count=2350
	for i in mm.instance_count:
		mm.set_instance_transform(i,Transform3D(Basis.IDENTITY,Vector3(rr(-15,15),rr(-15,15),rr(-15,15))))
		mm.set_instance_custom_data(i,Color(rng.randf(),rng.randf(),0))
	dust.multimesh=mm
	dust.extra_cull_margin=38000.
	dust.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(dust)
	jelly()

func update(clock,wet):
	dust.visible=wet
	for i in medusas.size():
		var base=[Vector3(198.52,-27.69,-8.6),Vector3(189,-20,-16),Vector3(205,-20,-22)][i]
		medusas[i].position=base+Vector3(1.46*sin(clock*.26+i),.64*sin(clock*.79+i),1.2*cos(clock*.28+i))
	for item in fish:
		var ob=item[0]
		var offset=item[1]
		var g=item[2]
		var center=[Vector3(196,-30.7,-8),Vector3(201,-31.6,-5),Vector3(190,-27,-14),Vector3(198,-22,-9),Vector3(204,-24,-17),Vector3(199,-26,-30),Vector3(210,-29,-10)][g]
		var a=clock*(.27+g*.013)+offset.x*.12
		if g%2:a+=PI
		ob.position=center+Vector3(6.*sin(a),.51*sin(2.*a+offset.z),2.6*cos(a))+offset
		ob.rotation.y=atan2(2.6*sin(a),6.*cos(a))
		ob.rotation.z=.12*cos(2.*a+offset.z)

var medusas=[]
func jelly():
	var mat=ShaderMaterial.new()
	mat.shader=preload("res://bell.gdshader")
	f.start()
	var prev=[]
	for i in 23:
		var t=float(i)/22.
		var row=[]
		for j in 80:
			var a=TAU*j/80.
			var d=Vector3(cos(a),0,sin(a))
			var r=sin(t*1.93)*(1.72+.091*cos(16.*a)*t)
			var y=cos(t*1.93)*1.57+.15*sin(8.*a)*pow(t,5.)
			var c=Color("2d5a89").lerp(Color("65e9ef"),pow(t,5.))
			if i==22:c=Color("88ffbf")
			row.append([d*r+Vector3.UP*y,(d*sin(t*1.93)+Vector3.UP*cos(t*1.93)).normalized(),c])
		if i:
			for j in 80:
				for v in [prev[j-1],prev[j],row[j],prev[j-1],row[j],row[j-1]]:f.pt(v[0],v[2],v[1])
		prev=row
	for i in 21:
		var d=Vector3.RIGHT.rotated(Vector3.UP,i*2.399)
		var r=rr(.48,1.41)
		var a=d*r
		var length_t=rr(3.4,6.1)
		var width=rr(.036,.16)
		for j in range(1,21):
			var t=j/20.
			var b=d*(r+.18*sin(8.*t+i))+Vector3.DOWN*t*length_t
			f.rod(a,b,width*(1.07-t),width*(1.02-t),Color("315d77").lerp(Color("63ede2"),t*t),6)
			a=b
	f.finish("medusa",mat)
	for i in 3:
		var ob=MeshInstance3D.new()
		ob.mesh=f.bank.medusa
		ob.scale=Vector3.ONE*[.77,.37,.46][i]
		add_child(ob)
		medusas.append(ob)
