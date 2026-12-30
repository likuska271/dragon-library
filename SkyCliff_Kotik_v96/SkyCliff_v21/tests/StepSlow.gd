extends SceneTree
var fails=0
var p
var last_max_vy=0.
var last_max_ay=0.
var last_max_dy=0.
func check(c,m):
	print(("OK " if c else "FAIL ")+m)
	if not c:fails+=1
func _initialize():call_deferred("go")
func box(pos,size):
	var b=StaticBody3D.new();b.position=pos
	var cs=CollisionShape3D.new();var s=BoxShape3D.new();s.size=size;cs.shape=s
	b.add_child(cs);root.add_child(b);return b
func settle(pos):
	p.drive=Vector3.ZERO;p.fast=false;p.velocity=Vector3.ZERO;p.reaction=0.
	p.step_over.cancel()
	p.global_position=pos
	for i in 60:await physics_frame
	p.velocity=Vector3.ZERO;p.reaction=0.
func attempt(label,start,mag,frames,fast=false):
	await settle(start)
	var before=p.step_over.count
	var impacts=p.impacts
	p.fast=fast
	p.drive=Vector3(0,0,mag)
	var peak_v=0.
	var maxy=p.global_position.y
	# плавность подъёма: визуальная высота тела/цели камеры = actor.y+root_offset
	var dt=1./Engine.physics_ticks_per_second
	var prev_y=p.global_position.y+p.step_over.root_offset
	var prev_vy=0.
	last_max_vy=0.;last_max_ay=0.;last_max_dy=0.
	for i in frames:
		await physics_frame
		peak_v=maxf(peak_v,p.velocity.slide(Vector3.UP).length())
		maxy=maxf(maxy,p.global_position.y)
		var vy=(p.global_position.y+p.step_over.root_offset-prev_y)/dt
		last_max_dy=maxf(last_max_dy,absf(p.global_position.y+p.step_over.root_offset-prev_y))
		last_max_vy=maxf(last_max_vy,absf(vy))
		last_max_ay=maxf(last_max_ay,absf(vy-prev_vy)/dt)
		prev_y=p.global_position.y+p.step_over.root_offset;prev_vy=vy
		if p.global_position.z>32.2:break
	p.drive=Vector3.ZERO;p.fast=false
	print(label," mag=",mag," target_v=",snappedf(mag*2.14,.01)," peak_v=",snappedf(peak_v,.01)," steps=",p.step_over.count-before," impacts=",p.impacts-impacts," maxy=",snappedf(maxy,.001)," vis_max_dy=",snappedf(last_max_dy,.001)," vis_max_vy=",snappedf(last_max_vy,.01)," vis_max_ay=",snappedf(last_max_ay,.1)," pos=",p.global_position)
	return p.global_position
func go():
	var world=load("res://world/Mountain.tscn").instantiate();root.add_child(world)
	for i in 60:await physics_frame
	world.get_node("EditorUI").close_editor()
	p=world.get_node("Climber")
	p.override_input=true;p.fast=false
	# ровная платформа верх y=5.0, чтобы уступ был ровно 0.35 от земли
	# (в точке V45 земля уходит вниз и подъём там ~0.447 при лимите 0.45)
	box(Vector3(30,4.75,30),Vector3(14,0.5,14))
	# уступ 0.35: грань z=30.5, верх y=5.35
	box(Vector3(27,5.175,32),Vector3(3,0.35,3))
	# ходьба с разгона ~2.14 и медленный подход 1.5 / 1.07 / 0.64 / 0.43 м/с
	for mag in [1.0,0.7,0.5,0.3,0.2]:
		var pos=await attempt("ledge far",Vector3(27,5.6,27.5),mag,600)
		check(pos.z>31.2 and pos.y>5.25,"ledge 0.35 far mag="+str(mag)+" pos="+str(pos))
		check(last_max_vy<1.9 and last_max_ay<30.,"ledge smooth far mag="+str(mag)+" vy="+str(snappedf(last_max_vy,.01))+" ay="+str(snappedf(last_max_ay,.1)))
	# почти с места: вплотную к грани (капсула r=0.365, зазор ~0.005), полная и медленная тяга
	for mag in [1.0,0.5,0.3]:
		var pos=await attempt("ledge touching",Vector3(27,5.6,30.13),mag,360)
		check(pos.z>31.2 and pos.y>5.25,"ledge 0.35 from place mag="+str(mag)+" pos="+str(pos))
		check(last_max_vy<1.9 and last_max_ay<30.,"ledge smooth from place mag="+str(mag)+" vy="+str(snappedf(last_max_vy,.01))+" ay="+str(snappedf(last_max_ay,.1)))
	# бег по-прежнему поднимается и тоже плавно
	var rpos=await attempt("ledge run",Vector3(27,5.6,27.5),1.0,360,true)
	check(rpos.z>31.2 and rpos.y>5.25,"ledge 0.35 run pos="+str(rpos))
	check(last_max_vy<1.9 and last_max_ay<30.,"ledge smooth run vy="+str(snappedf(last_max_vy,.01))+" ay="+str(snappedf(last_max_ay,.1)))
	# стена 1.0: грань z=30.5, медленный подход и с места вплотную — блокирует
	box(Vector3(33,5.5,32),Vector3(3,1.0,3))
	for mag in [0.5,1.0]:
		var pos=await attempt("wall far",Vector3(33,5.6,27.5),mag,360)
		check(pos.z<30.8 and pos.y<5.5,"wall 1.0 blocks far mag="+str(mag)+" pos="+str(pos))
	var pos2=await attempt("wall touching",Vector3(33,5.6,30.13),1.0,360)
	check(pos2.z<30.8 and pos2.y<5.5,"wall 1.0 blocks from place pos="+str(pos2))
	print("StepSlow FAILED=",fails)
	quit(fails)
