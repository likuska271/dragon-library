extends Node3D
const MOUTHS=[Vector3(54,58,-296),Vector3(-504,46,-56)]
var current=-1
var tracks=[[],[]]
var lamp=OmniLight3D.new()
var roots=[]
func line_x(t,j):
	if t<15.:return 0.
	return (1. if j==0 else -1.)*(14.*sin((t-15.)*.055)+8.*sin((t-15.)*.099))*minf(1.,(t-15.)/25.)

func add_path(path,j):
	for i in range(1,path.size()):
		var a=path[i-1]
		var b=path[i]
		var d=Vector2(b.x-a.x,b.y-a.y)
		tracks[j].append([Vector2(a.x,a.y),d,1./d.length_squared(),a.z,b.z])

func setup(w):
	lamp.light_color=Color("ffcf90")
	lamp.light_energy=2.
	lamp.omni_range=11.
	add_child(lamp)
	var rng=RandomNumberGenerator.new()
	rng.seed=1772
	for j in 2:
		var root=Node3D.new()
		root.position=MOUTHS[j]
		roots.append(root)
		add_child(root)
		var wall=MeshInstance3D.new()
		wall.mesh=load("res://Hollow%d.res"%j)
		wall.material_override=ShaderMaterial.new()
		wall.material_override.shader=preload("res://cave.gdshader")
		wall.material_override.set_shader_parameter("grain",preload("res://grain.png"))
		var hue=Color("2ac6e8" if j==0 else "ec8760")
		wall.material_override.set_shader_parameter("glow",hue)
		root.add_child(wall)
		var mat=StandardMaterial3D.new()
		mat.albedo_color=hue.darkened(.44)
		mat.emission_enabled=true
		mat.emission=hue
		mat.emission_energy_multiplier=.3
		var drips=SurfaceTool.new()
		drips.begin(Mesh.PRIMITIVE_TRIANGLES)
		var main=[]
		for t in range(0,346,3):
			var r=7.6 if t<=15 else 6.7+1.3*sin(t*.21)
			if t>15:
				for a in [76,181,275,341]:r+=11.*exp(-pow((t-a)/16.,2))
			var x=line_x(t,j)
			main.append(Vector3(x,t,r))
			if t>11:
				for side in [-1,1]:
					for k in 5:
						var dist=r*rng.randf_range(.15,.87)
						var y=4.+sqrt(r*r-dist*dist)
						var p=Vector3(x+dist*side,y-.34*t,-t+rng.randf_range(-1.1,1.1))
						var size=rng.randf_range(.25,1.48)
						spire(drips,p,Vector3.DOWN,minf(y-3.3,size*rng.randf_range(1.7,4.8)),size,rng)
					if r>9.:
						spire(drips,Vector3(x+side*(r*.69),-.34*t,-t),Vector3.UP,rng.randf_range(1.,4.5),1.41,rng)
			if t%12==0:
				var p=Vector3(x+(r-2.7)*(-1 if t%24 else 1),-.34*t,-t)
				for k in 6:
					var crystal=MeshInstance3D.new()
					var shape=CylinderMesh.new()
					shape.radial_segments=5
					shape.top_radius=.064
					shape.bottom_radius=rng.randf_range(.12,.43)
					shape.height=rng.randf_range(.8,2.7)
					crystal.mesh=shape
					crystal.material_override=mat
					crystal.position=p+Vector3(rng.randf_range(-.8,.8),shape.height*.36,rng.randf_range(-.79,.79))
					crystal.rotation.z=rng.randf_range(-.58,.58)
					root.add_child(crystal)
				var light=OmniLight3D.new()
				light.position=p+Vector3.UP*1.6
				light.light_color=hue
				light.omni_range=10.
				light.light_energy=1.6
				light.distance_fade_enabled=true
				light.distance_fade_begin=42.
				root.add_child(light)
		var limestone=MeshInstance3D.new()
		limestone.mesh=drips.commit()
		limestone.material_override=wall.material_override
		root.add_child(limestone)
		add_path(main,j)
		for i in 3:
			var t=[75,180,276][i]
			var x=main[t/3].x
			var s=1 if (i+j)%2==0 else -1
			add_path([Vector3(x,t,7),Vector3(x+s*24,t+6,6),Vector3(x+s*44,t-3,7),Vector3(x+s*67,t+12,12),Vector3(x+s*66,t+33,7),Vector3(x+s*53,t+56,6),Vector3(x+s*29,t+52,7),Vector3(main[(t+63)/3].x,t+63,7)],j)
		for k in 31:
			var a=PI*k/30.
			var rock=MeshInstance3D.new()
			rock.mesh=w.flora.bank["stone"+str(k%4)]
			rock.position=Vector3(cos(a)*10.4,sin(a)*13.6,-.54)
			rock.scale=Vector3(2.2,2.52,2.6)
			rock.rotation.z=a
			root.add_child(rock)

func terrain(x,z,h):
	for c in MOUTHS:
		var d=c.z-z
		var a=absf(x-c.x)
		if a>126 or d< -52 or d>410:continue
		if d>=4.:
			h=maxf(h,c.y+19.-.22*d+8.*sin(x*.071)*sin(z*.12)-maxf(0.,a-82.)*2.-maxf(0.,d-364.)*2.)
		if a<44 and d<23:
			var y=c.y+maxf(smoothstep(0.,4.,d),smoothstep(5.,15.,a))*17.
			h=lerpf(y,h,max(smoothstep(18.,44.,a),smoothstep(18.,52.,-d),smoothstep(5.,23.,d)))
	return h

func hole(x,z,step):
	for c in MOUTHS:
		if absf(x-step*.5-c.x)<8. and z<=c.z and z>c.z-4.:return true
	return false

func floor_at(p,old,base):
	if current>=0:
		var d=p-MOUTHS[current]
		if d.z>0. or d.y>8. or absf(d.x)>121. or d.z< -376.:current=-1
	if current<0:
		for i in 2:
			var d=p-MOUTHS[i]
			if d.z<=0 and d.z> -4.1 and absf(d.x)<5.4 and d.y<7.:
				current=i
	if current<0:return Vector3(p.x,base,p.z)
	var origin=MOUTHS[current]
	var pt=Vector2(p.x-origin.x,origin.z-p.z)
	var allowed=false
	for segment in tracks[current]:
		if absf(pt.y-segment[0].y)>48.:continue
		var t=clampf((pt-segment[0]).dot(segment[1])*segment[2],0.,1.)
		var r=lerpf(segment[3],segment[4],t)
		if pt.distance_squared_to(segment[0]+segment[1]*t)<r*r-16.:
			allowed=true
			break
	if not allowed:p=old
	return Vector3(p.x,origin.y+(p.z-origin.z)*.34+1.8,p.z)

func update(w):
	for i in 2:roots[i].visible=w.eye.position.distance_to(MOUTHS[i])<650.
	lamp.visible=current>=0
	lamp.position=w.eye.position
	w.ocean.visible=current<0
	if current>=0:
		w.env.fog_density=.024
		w.env.fog_light_color=Color("132237")
		w.env.ambient_light_energy=.39

func spire(tool,p,d,h,r,rng):
	var prev=[]
	var phase=rng.randf()*6.
	for j in 8:
		var t=j/7.
		var row=[]
		var center=p+d*lerpf(-3.,h,t)+Vector3.RIGHT*sin(phase+t*4.)*.23
		for i in 9:
			var n=Vector3.RIGHT.rotated(Vector3.UP,TAU*i/9.)
			row.append(center+n*(r*pow(1.-t,1.53)*rng.randf_range(.81,1.23)+.033))
		if j:
			for i in 9:
				for v in [prev[i-1],prev[i],row[i],prev[i-1],row[i],row[i-1]]:tool.add_vertex(v)
		prev=row
