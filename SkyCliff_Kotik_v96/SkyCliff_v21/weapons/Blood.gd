extends Node3D
# Капли с физикой (v60, лёгкая версия): один MultiMesh = один draw call
# вместо 42 MeshInstance3D, общий меш/материал на все всплески, 24 капли.
# kind: "red" — красная кровь кабанов, "amber" — янтарная жижа энтов.
# Скелеты сюда не попадают (blood_kind="none" отсекается в Mountain.blood_fx).
const COUNT:=24
static var shared_mesh:SphereMesh
static var mats:={}
var mm:MultiMesh
var drops:Array=[]
var floor_y:=0.0
var age:=0.0
static func _mesh()->SphereMesh:
	if shared_mesh==null:
		shared_mesh=SphereMesh.new();shared_mesh.radius=1;shared_mesh.height=2
		shared_mesh.radial_segments=7;shared_mesh.rings=4
	return shared_mesh
static func _mat(kind:String)->StandardMaterial3D:
	if not mats.has(kind):
		var m:=StandardMaterial3D.new()
		# красная, заметная на шерсти кабана, но не алая; янтарь — тёплый, полупрозрачный
		m.albedo_color=Color("d98a12e6") if kind=="amber" else Color("b80d18")
		if kind=="amber":m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		m.roughness=.14
		m.vertex_color_use_as_albedo=true # instance color = второй оттенок
		m.metallic=.0
		m.disable_fog=true
		mats[kind]=m
	return mats[kind]
func burst(at:Vector3,dir:Vector3,ground_y:float,kind:="red"):
	global_position=at
	floor_y=ground_y
	mm=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.use_colors=true
	mm.mesh=_mesh()
	mm.instance_count=COUNT
	var mi:=MultiMeshInstance3D.new()
	mi.multimesh=mm
	mi.material_override=_mat(kind)
	mi.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	var spray:=dir.normalized() if dir.length()>.01 else Vector3.UP
	var side:=spray.cross(Vector3.UP)
	side=side.normalized() if side.length()>.1 else Vector3.RIGHT
	var up2:=side.cross(spray).normalized()
	var rng:=RandomNumberGenerator.new();rng.randomize()
	# вторая тональность через instance color, без второго материала
	var tint_b:=Color(1.25,1.05,.75) if kind=="amber" else Color(1.35,.72,.72)
	for i in COUNT:
		var big:=i<7
		var r:=rng.randf_range(.016,.032) if big else rng.randf_range(.007,.016)
		var cone:=rng.randf_range(-.55,.55)
		var v:=spray*rng.randf_range(1.2,4.4)+side*cone*rng.randf_range(.4,1.9)+up2*rng.randf_range(-.4,1.5)+Vector3.UP*rng.randf_range(.2,1.3)
		drops.append({"p":Vector3.ZERO,"v":v,"r":r,"splat":0.0,"spin":rng.randf_range(-6,6)})
		mm.set_instance_color(i,tint_b if i%3==0 else Color.WHITE)
		mm.set_instance_transform(i,Transform3D(Basis().scaled(Vector3.ONE*r),Vector3.ZERO))
func _process(dt):
	age+=dt
	var alive:=false
	for i in drops.size():
		var d:Dictionary=drops[i]
		if d.splat>0:
			d.splat+=dt
			var k:=clampf(d.splat/.7,0,1)
			var pos:=Vector3(d.p.x,floor_y-global_position.y+d.r*.2,d.p.z)
			mm.set_instance_transform(i,Transform3D(Basis(Vector3.UP,d.spin*2.7).scaled(Vector3(d.r*3.2*(1+k),d.r*.18,d.r*2.4*(1+k*.7))),pos))
			if k<1:alive=true
			continue
		alive=true
		d.v.y-=9.8*dt
		d.v*=exp(-.55*dt)
		d.p+=d.v*dt
		var sp:float=d.v.length()
		var stretch:=1.0+clampf(sp*.55,0,2.6)
		var basis:Basis
		if sp>.05:
			var f:Vector3=d.v/sp
			var up:=Vector3.UP if absf(f.y)<.92 else Vector3.RIGHT
			basis=Basis.looking_at(f,up).scaled(Vector3(d.r,d.r,d.r*stretch))
		else:
			basis=Basis().scaled(Vector3(d.r,d.r,d.r*stretch))
		if global_position.y+d.p.y<=floor_y+d.r*.4 and d.v.y<0:
			d.splat=.001
			d.p.y=floor_y-global_position.y
		mm.set_instance_transform(i,Transform3D(basis,d.p))
	if age>1.6 or not alive:queue_free()
