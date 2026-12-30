extends Node3D
const CENTER=Vector3(-865,24,226)
var vines=preload("res://world/vale/Lianas.gd").new()
var trunks=[]
var grid={}
var ferns=[]
var segments={}
var rng=RandomNumberGenerator.new()
var st=SurfaceTool.new()
var leaves=[]
var lights=[]
var baking
var twigs=[]
var f
var first
var last
var main_route=[]
var perches=[]
var down=[]
var up=[]

func tube(points,radii,sides=10,walk=false):
	if radii[0]>=1.4:
		if baking:
			baking.store_line(str(points.size()))
			for j in points.size():
				var v=points[j]
				baking.store_line("%.4f %.4f %.4f %.4f"%[v.x,v.y,v.z,maxf(.32,radii[j])])
		if not walk:return
	var length_u=0.
	var prev=[]
	var axis=Vector3.UP
	var prev_n=[]
	for j in points.size():
		var p=points[j]
		var d=(points[mini(j+1,points.size()-1)]-points[maxi(j-1,0)]).normalized()
		if absf(axis.dot(d))>.97:axis=Vector3.RIGHT
		axis=(axis-d*axis.dot(d)).normalized()
		var row=[]
		var normals=[]
		for i in sides:
			var a=TAU*i/sides
			var n=axis.rotated(d,a)
			var r=radii[j]*(1.+.055*sin(5.*a+.4*j)+.034*sin(a*8.-.07*j))
			row.append(p+n*r)
			normals.append(n)
		if j>0:
			var next_u=length_u+p.distance_to(points[j-1])
			for i in (0 if walk else sides):
				for k in [0,1,2,0,2,3]:
					st.set_uv(Vector2((i+(0 if k==0 or k==3 else 1))*TAU*radii[0]/sides,length_u if k<2 else next_u))
					var idx=i-1 if k==0 or k==3 else i
					st.set_normal(prev_n[idx] if k<2 else normals[idx])
					st.add_vertex(prev[idx] if k<2 else row[idx])
			length_u=next_u
			if walk:
				var a=points[j-1]
				var data=[Vector2(a.x,a.z),Vector2(p.x-a.x,p.z-a.z),a.y,p.y,radii[j-1],radii[j]]
				for ix in range(floori((minf(p.x,a.x)-5.)/12.),floori((maxf(p.x,a.x)+5.)/12.)+1):
					for iz in range(floori((minf(p.z,a.z)-5.)/12.),floori((maxf(p.z,a.z)+5.)/12.)+1):
						var cell=Vector2i(ix,iz)
						if not segments.has(cell):segments[cell]=[]
						segments[cell].append(data)
		prev=row
		prev_n=normals

func support(x,z,feet,base):
	var p=Vector2(x,z)
	for item in segments.get(Vector2i(floori(x/12.),floori(z/12.)),[]):
		var t=clampf((p-item[0]).dot(item[1])/item[1].length_squared(),0.,1.)
		var d=p.distance_squared_to(item[0]+item[1]*t)
		var r=lerpf(item[4],item[5],t)
		if d>r*r:continue
		var h=lerpf(item[2],item[3],t)+sqrt(r*r-d)
		if h<=feet+1.04:base=maxf(h,base)
	return vines.support(x,z,feet,base)

func curve_limb(points,radii,sides=10):
	var spine=[]
	var widths=[]
	for i in points.size()-1:
		for j in 4:
			var t=j*.25
			spine.append(points[i].cubic_interpolate(points[i+1],points[maxi(i-1,0)],points[mini(i+2,points.size()-1)],t))
			widths.append(lerpf(radii[i],radii[i+1],t))
	spine.append(points.back())
	widths.append(radii.back())
	tube(spine,widths,sides)

func link(a,b,main=false,net_key=null):
	var line=[]
	var widths=[]
	var side=(b-a).cross(Vector3.UP).normalized()
	var curve=rng.randf_range(-3.,3.) if absf(a.x-b.x)>20 else -15.
	for i in 17:
		var t=i/16.
		var p=a.lerp(b,t)+(side*(curve+1.4*sin(t*TAU+a.x))-Vector3.UP*(2.7+.51*cos(t*TAU+a.z)))*sin(PI*t)
		line.append(p)
		widths.append(3.83-(.99+.19*sin(3.*PI*t+a.z))*sin(PI*t))
		if main:main_route.append(p)
		if i%4==2:
			for sign_x in [-1,1]:
				var base=p+side*sign_x*1.72
				var out=side*sign_x
				var along=(b-a).normalized()
				var tip=base+out*(5.+2.*sin(p.x))+along*2.7+Vector3.UP*(2.+sin(p.z))
				if i%8==2 and (net_key==null or out.z<0):
					var fork=base.lerp(tip,.63)-Vector3.UP*.66
					curve_limb([base,base+out*2.-Vector3.UP*.75,fork,tip],[1.56,1.08,.56,.11])
					var bud=fork+out*1.7-along*2.7+Vector3.UP*1.7
					curve_limb([fork,bud-Vector3.UP*.86,bud],[.53,.27,.04],7)
					for dest in [bud,tip]:
						for branch in 5:
							var dir=Vector3.RIGHT.rotated(Vector3.UP,p.x+branch*2.39)
							var crown=dest+dir*1.86+Vector3.UP*(.83+.47*sin(branch))
							curve_limb([dest,dest+dir*.84,crown],[.21,.13,.021],6)
							for n in 10:
								var stem=dest.lerp(crown,.34+.06*n)
								vines.leaf(stem,dir.rotated(Vector3.UP,1.05 if n%2==0 else -1.05)+Vector3.UP*sin(n),.88)
				for m in 6:
					vines.leaf(base+out*.62+Vector3.UP*1.66,out+along*(m*.47-1.)+Vector3.UP*.5,.92)
				var spot=p+side*sign_x*2.3+Vector3.UP*2.12
				lights.append(p+side*sign_x*2.3+Vector3.UP*(sqrt(maxf(.01,widths[i]*widths[i]-5.29))-.09))
				for m in 5:
					var fpos=spot+(b-a).normalized()*(m-2.)*.61+side*sign_x*(.3+.16*sin(m)) - Vector3.UP*.66
					ferns.append(Transform3D(Basis(Vector3.UP,float(m)).scaled(Vector3.ONE*1.63),fpos))
				for n in 8:
					vines.leaf(spot-Vector3.UP*.49,Vector3.RIGHT.rotated(Vector3.UP,n*2.4)+Vector3.UP*(.3+.6*cos(n)),.79)
	tube(line,widths,16,true)
	if main or a==grid[Vector2i(-1,-2)] or a==grid[Vector2i(1,2)]:
		var seats=[]
		for j in [3,5,7,9,11,13]:seats.append(line[j]+Vector3.UP*widths[j])
		perches.append(seats)
	if net_key!=null:
		var front=[]
		var back=[]
		var a2=grid[net_key+Vector2i.DOWN]-Vector3(0,0,24)
		var b2=grid[net_key+Vector2i(1,1)]-Vector3(0,0,24)
		for p in [a2,b2]:
			curve_limb([p+Vector3(0,-8,12),p+Vector3(0,-3,6),p,p+Vector3(0,.1,-.28)],[4.8,4.2,3.8,3.44])
		var beam=[]
		for i in 17:
			var t=i/16.
			var q=a2.lerp(b2,t)-Vector3.UP*2.66*sin(t*PI)
			beam.append(q)
			front.append(line[i]+Vector3.UP*(widths[i]-.16))
			back.append(q+Vector3.UP*(widths[i]-.16))
		tube(beam,widths,16,true)
		vines.weave(front,back)

func ramp(p,side):
	var line=[]
	var widths=[]
	for i in 121:
		var t=i/120.
		var angle=t*TAU*2.
		var q=p+Vector3(side*sin(angle),0,cos(angle))*(12.+5.*(1.-t))
		q.y=20.+t*48.
		line.append(q)
		widths.append(3.26+.57*t)
		if i%6==0:lights.append(q+Vector3(side*sin(angle)*2.34,sqrt(widths.back()*widths.back()-2.34*2.34)-.08,cos(angle)*2.34))
	tube(line,widths,18,true)
	return line

func create(flora):
	f=flora
	add_child(vines)
	rng.seed=666
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for z in range(-3,4):
		for x in range(-4,5):
			var p=CENTER+Vector3(x*49.+rng.randf_range(-4.,4.),44.+rng.randf_range(-2.,2.),z*49.+rng.randf_range(-4.,4.))
			if z==0 and abs(x)==4:p.y=68.
			var r=rng.randf_range(3.85,7.2)
			grid[Vector2i(x,z)]=p+Vector3(0,0,12.)
			trunks.append(Vector3(p.x,r,p.z))
			var line=[]
			var radii=[]
			for i in 15:
				var h=18.+i*(6.7+maxf(i-8.,0.)*.15*sin(3.*x+z))
				line.append(Vector3(p.x+1.56*sin(i*.68+x)+maxf(i-8.,0.)*.83*sin(2.*z+x),h,p.z+1.19*cos(i*.54+z)))
				radii.append(r*(1.65 if i==0 else (1.34 if i==1 else (1.09-.023*i)*clampf((14.3-i)/5.,.04,1.))))
			tube(line,radii,23)
			leaves.append(Transform3D(Basis.IDENTITY.scaled(Vector3(6.,4.,6.)),line.back()))
			for i in 10:
				var v=Vector3.RIGHT.rotated(Vector3.UP,i*TAU/10.+x)
				var foot=Vector3(p.x,23.,p.z)
				var side=v.cross(Vector3.UP)
				var root_len=r+5.+pow(.5+.5*cos(p.z+i*2.39),2.7)*31.
				var path=[]
				var thick=[]
				for j in 17:
					var t=j/16.
					var lateral=(2.1*sin(t*6.+p.x)+1.2*sin(t*12.+p.z))*sin(t*PI)*root_len*.065
					var h=(10.+4.*cos(i+p.x))*exp(-t*root_len*.29)+.91*sin(t*11.+i)*sin(PI*t)+1.13-2.8*pow(t,6.)
					if z==0 and abs(x)==4:h-=4.2*smoothstep(7.,12.,root_len*t)
					path.append(foot+v*root_len*t+side*lateral+Vector3.UP*h)
					thick.append(r*.64*pow(1.-t,1.8)+.22)
				tube(path,thick,10,true)
				if root_len>21.:
					var start=path[7]
					curve_limb([start,start+side*2.+v*3.,start+side*5.+v*4.+Vector3.DOWN*.86,start+side*7.+v*9.+Vector3.DOWN*2.],[1.5,1.02,.68,.2])
				var tip=p+v*rng.randf_range(13.,24.)+Vector3.UP*rng.randf_range(15.,38.)
				var fork=p.lerp(tip,.66)+side*2.+Vector3.UP*1.3
				curve_limb([line[8+i%3],line[8+i%3].lerp(fork,.49)+side*1.32,fork,fork.lerp(tip,.64)+side*1.21,tip],[3.62,2.67,1.82,.94,.33],11)
				var bud=fork+side*8.+Vector3.UP*6.+v*3.
				curve_limb([fork,fork+side*4.+Vector3.UP*1.3,bud],[1.94,1.12,.18],8)
				leaves.append(Transform3D(Basis(Vector3.UP,p.x).scaled(Vector3(5.4,3.4,5.7)),bud))
				leaves.append(Transform3D(Basis(Vector3.UP,float(i)).scaled(Vector3(7.7,4.5,7.6)),tip))
			if z%2==0 or (x%2==0 and abs(x)<4):
				curve_limb([p-Vector3.UP*7.,p+Vector3(0,-2.,7.),p+Vector3(0,0,12.)],[4.4,3.8,3.8],13)
	for z in range(-3,4):
		for x in range(-4,5):
			var k=Vector2i(x,z)
			if x<4 and z%2==0:
				var net=k in [Vector2i(-3,0),Vector2i(1,0),Vector2i(-1,-2),Vector2i(-1,2)]
				link(grid[k],grid[k+Vector2i.RIGHT],z==0,k if net else null)
			if z<3 and x%2==0 and abs(x)<4:link(grid[k],grid[k+Vector2i.DOWN])
	vines.finish()
	first=grid[Vector2i(-4,0)]
	last=grid[Vector2i(4,0)]
	up=ramp(first-Vector3(0,0,12),1.)
	down=ramp(last-Vector3(0,0,12),-1.)
	if baking:return
	var mat=ShaderMaterial.new()
	mat.shader=preload("res://world/vale/bark.gdshader")
	mat.set_shader_parameter("grain",preload("res://world/vale/grain.png"))
	st.set_material(mat)
	var body=MeshInstance3D.new()
	body.mesh=st.commit()
	add_child(body)
	var trunk=load("res://world/vale/Heartwood.scn").instantiate()
	for section in trunk.get_children():section.material_override=mat
	add_child(trunk)
	var drops=[]
	for p in lights:
		var angle=sin(p.x+p.z)*TAU
		var b=Basis(Vector3.UP,angle)*Basis(Vector3.RIGHT,.29+.23*sin(p.z))
		drops.append(Transform3D(b.scaled(Vector3.ONE*(1.12+.19*sin(p.x))),p))
	batch(f.bank.bellflower,drops)
	batch(f.bank.grass,ferns)
	for i in 4:
		var set_c=[]
		for j in range(i,leaves.size(),4):set_c.append(leaves[j])
		batch(f.bank["crown"+str(i)],set_c)

func batch(mesh,items):
	var ob=MultiMeshInstance3D.new()
	ob.multimesh=MultiMesh.new()
	ob.multimesh.transform_format=MultiMesh.TRANSFORM_3D
	ob.multimesh.mesh=mesh
	ob.multimesh.instance_count=items.size()
	for i in items.size():ob.multimesh.set_instance_transform(i,items[i])
	add_child(ob)
