extends Node3D
var ropes=SurfaceTool.new()
var foliage=SurfaceTool.new()
var ivy=ShaderMaterial.new()
var rng=RandomNumberGenerator.new()
var nets=[]
var preview
const X=38
const Z=21

func _init():
	rng.seed=401
	ropes.begin(Mesh.PRIMITIVE_TRIANGLES)
	foliage.begin(Mesh.PRIMITIVE_TRIANGLES)
	ivy.shader=preload("res://world/vale/ivy.gdshader")
	ivy.set_shader_parameter("leaf",preload("res://world/vale/leaf.svg"))

func leaf(p,direction,size):
	var d=direction.normalized()*size
	var across=d.cross(Vector3.UP).normalized()*size*.34
	var up=across.cross(d).normalized()
	var color=Color("82b86f").lerp(Color("fff7a4"),rng.randf())
	var points=[p-across,p+across,p+d+across,p+d-across]
	for i in [0,1,2,0,2,3]:
		foliage.set_uv([Vector2(0,1),Vector2(1,1),Vector2(1,0),Vector2(0,0)][i])
		foliage.set_color(color)
		foliage.set_normal(up)
		foliage.add_vertex(points[i])

func strand(line,r,twist,phase):
	var prev=[]
	for i in line.size():
		var p=line[i]
		var d=(line[mini(i+1,line.size()-1)]-line[maxi(0,i-1)]).normalized()
		var lateral=d.cross(Vector3.UP).normalized()
		var rot=lateral.rotated(d,i*.99+phase)
		var center=p+rot*twist
		var row=[]
		for j in 6:
			var n=lateral.rotated(d,j*TAU/6.)
			row.append([center+n*r*(.98+.11*sin(i*.86+j*1.1)),n])
		if i:
			for j in 6:
				for v in [prev[j-1],row[j-1],row[j],prev[j-1],row[j],prev[j]]:
					ropes.set_normal(v[1])
					ropes.set_color(Color("92a244") if phase>2. else Color("69762b"))
					ropes.add_vertex(v[0])
		if phase==0. and rng.randf()<.29:
			var side=lateral*(1. if rng.randf()<.5 else -1.)
			var origin=p+Vector3.UP*r
			for m in 3:
				leaf(origin,side+d*(m-1.)+Vector3.UP*rng.randf_range(-.87,.56),rng.randf_range(.27,.69))
		prev=row

func braid(line,edge):
	var r=.128 if edge else .069
	strand(line,r,r*.62,0.)
	strand(line,r*.81,r*.73,PI)

func point(net,u,v):
	var i=mini(15,floori(u*16.))
	var t=u*16.-i
	var p=net[0][i].lerp(net[0][i+1],t)
	var q=net[1][i].lerp(net[1][i+1],t)
	return p.lerp(q,v)-Vector3.UP*(sin(PI*v)*(2.2+2.25*sin(PI*u)))

func weave(front,back):
	var net=[front,back]
	nets.append(net)
	for j in Z+1:
		var line=[]
		for i in X*3+1:
			var p=point(net,i/(3.*X),float(j)/Z)
			p.y+=.078*cos(PI*(i/3.+j))
			line.append(p)
		braid(line,j==0 or j==Z)
	for i in X+1:
		var line=[]
		for j in Z*3+1:
			var p=point(net,float(i)/X,j/(3.*Z))
			p.y-=.078*cos(PI*(j/3.+i))
			line.append(p)
		braid(line,i==0 or i==X)
	if nets.size()==2:preview=point(net,.42,.247)+Vector3.UP*1.91

func support(x,z,feet,base):
	if feet<52.:return base
	for net in nets:
		var a=net[0][0]
		var b=net[0][16]
		if x<a.x-1. or x>b.x+1. or absf(z-a.z)>45.:continue
		var u=clampf((x-a.x)/(b.x-a.x),0.,1.)
		var v=0.
		for iter in 4:
			var front=point(net,u,0.)
			var back=point(net,u,1.)
			v=(z-front.z)/(back.z-front.z)
			u+=(x-lerpf(front.x,back.x,v))/(b.x-a.x)
			u=clampf(u,0.,1.)
		if v<-.013 or v>1.013:continue
		var hit=point(net,u,v)
		if absf(x-hit.x)>.27:continue
		if hit.y+.15<=feet+1.04:base=maxf(base,hit.y+.15)
	return base

func finish():
	var mat=StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	mat.vertex_color_is_srgb=true
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	mat.roughness=.97
	ropes.set_material(mat)
	foliage.set_material(ivy)
	for surface in [ropes,foliage]:
		var ob=MeshInstance3D.new()
		ob.mesh=surface.commit()
		ob.visibility_range_end=530.
		add_child(ob)
