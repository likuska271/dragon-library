extends SceneTree
var fails=0
func check(c,m):
	print(("OK " if c else "FAIL ")+m)
	if not c:fails+=1
func _initialize():call_deferred("go")
func box(pos,size):
	var b=StaticBody3D.new();b.position=pos
	var cs=CollisionShape3D.new();var s=BoxShape3D.new();s.size=size;cs.shape=s
	b.add_child(cs);root.add_child(b);return b
func go():
	var world=load("res://world/Mountain.tscn").instantiate();root.add_child(world)
	for i in 60:await physics_frame
	world.get_node("EditorUI").close_editor()
	var p=world.get_node("Climber")
	p.override_input=true;p.fast=false
	# подход к мостику с севера и переход через реку
	p.global_position=Vector3(0,0.6,30.5);p.velocity=Vector3.ZERO
	for i in 60:await physics_frame
	var y0=p.global_position.y
	p.drive=Vector3(0,0,1)
	var maxy=y0;var crossed=false
	for i in 900:
		await physics_frame
		maxy=maxf(maxy,p.global_position.y)
		if p.global_position.z>42.5:crossed=true;break
	p.drive=Vector3.ZERO
	check(crossed,"crosses bridge z="+str(p.global_position.z)+" y0="+str(y0)+" maxy="+str(maxy))
	# невысокий уступ 0.35 на ровном месте
	box(Vector3(6,0.175,10),Vector3(3,0.35,3))
	p.global_position=Vector3(6,0.6,6.5);p.velocity=Vector3.ZERO
	for i in 60:await physics_frame
	p.drive=Vector3(0,0,1)
	var on=false
	for i in 600:
		await physics_frame
		if p.global_position.z>9.0 and p.global_position.y>0.25:on=true;break
	p.drive=Vector3.ZERO
	check(on,"steps up 0.35 ledge pos="+str(p.global_position))
	# высокая стена 1.0 не проходится
	box(Vector3(-6,0.5,10),Vector3(3,1.0,3))
	p.global_position=Vector3(-6,0.6,6.5);p.velocity=Vector3.ZERO
	for i in 60:await physics_frame
	p.drive=Vector3(0,0,1)
	for i in 360:await physics_frame
	p.drive=Vector3.ZERO
	check(p.global_position.z<8.8 and p.global_position.y<0.5,"wall 1.0 blocks pos="+str(p.global_position))
	# ствол дерева в лесу Клода не пускает внутрь
	var space=root.world_3d.direct_space_state
	var trunk=Vector3.ZERO
	for gx in range(-24,25,2):
		for gz in range(58,96,2):
			var q=PhysicsRayQueryParameters3D.create(Vector3(gx,9,gz),Vector3(gx,-2,gz))
			q.collision_mask=1
			var hit=space.intersect_ray(q)
			if hit and hit.position.y>3.5:
				trunk=hit.position;break
		if trunk!=Vector3.ZERO:break
	check(trunk!=Vector3.ZERO,"found trunk "+str(trunk))
	if trunk!=Vector3.ZERO:
		var ground=Vector3(trunk.x,0,trunk.z)
		p.global_position=ground+Vector3(0,2.5,4.5);p.velocity=Vector3.ZERO
		for i in 90:await physics_frame
		var start=p.global_position
		p.drive=(ground-start).slide(Vector3.UP).normalized()
		for i in 300:await physics_frame
		p.drive=Vector3.ZERO
		var dist=p.global_position.slide(Vector3.UP).distance_to(ground)
		check(dist>1.15,"tree trunk blocks, dist="+str(dist)+" pos="+str(p.global_position))
	print("V45 FAILED=",fails)
	quit(fails)
