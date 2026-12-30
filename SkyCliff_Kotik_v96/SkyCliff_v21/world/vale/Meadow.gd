extends Node3D
var pieces={}
var queue=[]
var last=Vector2i(99999,0)
var trail=PackedVector3Array()
var timer=0.
var spring=1.
var velocity=0.
var glow=ShaderMaterial.new()
var card=QuadMesh.new()
var high=false
const SIZE=16
func _init():
	glow.shader=preload("res://world/vale/fireflies.gdshader")
	card.material=glow
	card.size=Vector2.ONE

func update(w,dt,full=false):
	var p=w.eye.position
	var feet=p-Vector3.UP*1.45
	if trail.is_empty() or trail[0].distance_to(feet)>12.:
		trail.resize(5)
		trail.fill(feet)
	timer+=dt
	if timer>.094:
		timer=0.
		for i in range(4,0,-1):trail[i]=trail[i-1]
	trail[0]=feet
	var force=1.+.69*sin(w.clock*1.53)+.28*sin(w.clock*3.3)
	velocity+=((force-spring)*12.-velocity*3.6)*dt
	spring+=velocity*dt
	w.flora.breeze.set_shader_parameter("trail",trail)
	w.flora.breeze.set_shader_parameter("gust",spring)
	w.flora.leaves.set_shader_parameter("gust",spring)
	var forest=absf(p.x+865.)<250 and absf(p.z-226.)<204
	glow.set_shader_parameter("brightness",0. if w.wet else ((1.38 if forest else .47)+w.dusk*.81))
	var k=Vector2i(floori(p.x/SIZE),floori(p.z/SIZE))
	var upper=forest and p.y>48.
	if k!=last or high!=upper:
		queue.clear()
		for q in pieces.keys():
			if high!=upper or (q-k).length()>3.8:
				pieces[q].queue_free()
				pieces.erase(q)
		last=k
		high=upper
		for i in range(-3,4):
			for j in range(-3,4):
				var q=k+Vector2i(i,j)
				if not pieces.has(q) and (k-q).length()<3.7:queue.append(q)
		queue.sort_custom(func(a,b):return (a-k).length_squared()>(b-k).length_squared())
	# v88: один патч за кадр — генерация травы не фризит при ходьбе
	var budget=queue.size() if full else mini(1,queue.size())
	for i in budget:
		var q=queue.pop_back()
		var tile=w.tiles.get(Vector2i(floori(q.x/8.),floori(q.y/8.)))
		if not tile or not tile.has_meta("surface"):
			queue.push_front(q)
			continue
		patch(w,q,tile)

func patch(w,k,tile):
	var rng=RandomNumberGenerator.new()
	rng.seed=hash(Vector3i(k.x,k.y,w.world_seed+29))
	var verts=tile.get_meta("surface")
	var node=Node3D.new()
	node.position=Vector3(k.x*SIZE,0,k.y*SIZE)
	var grass=[]
	var insects=[]
	var reef={}
	for i in 460: # v88: было 828 пучков на патч
		var u=rng.randf()*15.999
		var v=rng.randf()*15.999
		var x=u+node.position.x
		var z=v+node.position.z
		var a=(x-tile.position.x)*.5
		var b=(z-tile.position.z)*.5
		var q=floori(a)+65*floori(b)
		var dx=fposmod(a,1.)
		var dz=fposmod(b,1.)
		var h=verts[q].y
		var sx=verts[q+1].y-h
		var sz=verts[q+65].y-h
		h+=(verts[q+66].y-h)*minf(dx,dz)+sx*maxf(0.,dx-dz)+sz*maxf(0.,dz-dx)
		if h< -1.6 and h> -86. and absf(sx)+absf(sz)<2.57:
			var field=w.n(x,z,8.)
			var key="sea"+str(clampi(int(1.33+field*3.+rng.randf_range(-.74,.74)),0,2))
			var s=rng.randf_range(.55,1.27)
			if i%88==0 and h< -10. and field<.18:
				key="frond"+str(i%3)
				s=rng.randf_range(.49,1.12)
			elif i%128==0 and field>.07:
				key="shelf"+str(i%3)
			elif i%2:continue
			if not reef.has(key):reef[key]=[]
			reef[key].append(Transform3D(Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3.ONE*s),Vector3(u,h-.05,v)))
			continue
		if h<.62 or h>155:continue
		if i<11:
			insects.append(Vector3(u,(70. if high else h)+rng.randf_range(.85,3.8),v))
			continue
		if absf(sx)+absf(sz)>1.94:continue
		var path=w.road(x,z)
		if path<1.38:continue
		var scale_x=rng.randf_range(.95,1.75) # шире пучок — покрытие при меньшей плотности
		var field=w.n(x,z,11.)
		var sy=rng.randf_range(.43,.88)
		if i%3==0:sy+=smoothstep(-.32,.37,field)*1.46
		sy*=smoothstep(1.32,2.52,path)*clampf((156.-h)/48.,.35,1.)
		grass.append(Transform3D(Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3(scale_x,sy,scale_x)),Vector3(u,h-.022,v)))
	for key in reef:
		var m=MultiMesh.new()
		m.transform_format=MultiMesh.TRANSFORM_3D
		m.mesh=w.flora.bank[key]
		m.instance_count=reef[key].size()
		for i in reef[key].size():m.set_instance_transform(i,reef[key][i])
		add_batch(node,m)
	if grass.size():
		var m=MultiMesh.new()
		m.transform_format=MultiMesh.TRANSFORM_3D
		m.mesh=w.flora.bank.meadow
		m.instance_count=grass.size()
		for i in grass.size():m.set_instance_transform(i,grass[i])
		add_batch(node,m)
	if insects.size():
		var m=MultiMesh.new()
		m.transform_format=MultiMesh.TRANSFORM_3D
		m.use_custom_data=true
		m.mesh=card
		m.instance_count=insects.size()
		for i in insects.size():
			m.set_instance_transform(i,Transform3D(Basis.IDENTITY,insects[i]))
			m.set_instance_custom_data(i,Color(rng.randf(),rng.randf(),0.))
		add_batch(node,m)
	add_child(node)
	pieces[k]=node

func add_batch(node,m):
	var ob=MultiMeshInstance3D.new()
	ob.multimesh=m
	ob.extra_cull_margin=3.
	ob.visibility_range_end=64. # v88: траву дальше ~64 м не рисуем
	ob.visibility_range_end_margin=10.
	ob.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(ob)
