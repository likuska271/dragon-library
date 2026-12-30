extends SceneTree
# v96: приручённый кабан следует с шагающими ногами (не статуэткой),
# в покое ноги нейтральны, звёздочки/HP при приручении прячутся,
# дикий кабан/оглушение/двойной урон сохранены.
var failures:int=0
func check(c:bool,l:String)->void:
	print("OK " if c else "FAIL ",l)
	if not c:failures+=1
func _initialize()->void:call_deferred("go")
func make_hero(pos:Vector3)->Node3D:
	var src="extends Node3D\nvar velocity=Vector3.ZERO\nvar climbing=false\nfunc shove(d,s,dmg):pass\n"
	var gd=GDScript.new(); gd.source_code=src; gd.reload()
	var h=gd.new(); h.position=pos; root.add_child(h); return h
func go()->void:
	var floor_body=StaticBody3D.new()
	var cs=CollisionShape3D.new(); var box=BoxShape3D.new()
	box.size=Vector3(80,1,80); cs.shape=box; cs.position.y=-.5
	floor_body.add_child(cs); root.add_child(floor_body)
	var hero=make_hero(Vector3(0,0,10))
	var boar=load("res://actors/boar/Boar.gd").new()
	boar.hero=hero; boar.position=Vector3(0,.1,0)
	root.add_child(boar)
	await physics_frame; await physics_frame
	# приручаем оглушённого: звёздочки и HP должны спрятаться
	boar.enter("dazed"); boar.set_stars_visible(true); boar.bar.visible=true
	boar.tame()
	check(boar.tamed and boar.state=="follow","tamed state=%s"%boar.state)
	check(not boar.stars[0].visible and not boar.star_ring.visible,"stars hidden after tame")
	check(not boar.bar.visible,"hp bar hidden after tame")
	check(boar.is_physics_processing(),"physics process stays on")
	# следование: дистанция сокращается, ноги реально шагают
	var d0=boar.position.distance_to(hero.position)
	var leg_min=9.0; var leg_max=-9.0; var leg_y_max=-9.0
	for i in 180:
		await physics_frame
		var rx=boar.feet[0].basis.get_euler().x
		leg_min=minf(leg_min,rx); leg_max=maxf(leg_max,rx)
		leg_y_max=maxf(leg_y_max,boar.feet[0].position.y)
	var d1=boar.position.distance_to(hero.position)
	check(d1<d0-2.0,"follows hero d %.2f -> %.2f"%[d0,d1])
	check(leg_max-leg_min>.5,"legs step while following range=%.3f"%(leg_max-leg_min))
	check(leg_y_max>.30,"legs lift while following ymax=%.3f"%leg_y_max)
	check(not boar.stars[0].visible and not boar.bar.visible,"stars/bar stay hidden")
	# покой рядом с героем: ноги нейтральны под телом
	hero.position=boar.position+Vector3(0,0,2.0)
	for i in 180:await physics_frame
	check(absf(boar.speed)<.05,"idle speed=%.3f"%boar.speed)
	var leg_err=0.0
	for i in 4:
		leg_err=maxf(leg_err,absf(boar.feet[i].basis.get_euler().x))
		leg_err=maxf(leg_err,absf(boar.feet[i].position.y-.25))
	check(leg_err<.03,"idle legs neutral err=%.3f"%leg_err)
	# удар по приручённому не агрит
	var hp0=boar.hp; boar.hurt(5)
	check(boar.hp==hp0-5 and boar.state=="follow","tamed hurt no aggro hp=%d state=%s"%[boar.hp,boar.state])
	# дикий кабан: оглушение и двойной урон как раньше
	var wild=load("res://actors/boar/Boar.gd").new()
	wild.hero=hero; wild.position=Vector3(20,.1,20)
	root.add_child(wild)
	await physics_frame; await physics_frame
	wild.crash_into_rock()
	check(wild.state=="dazed" and wild.stars[0].visible,"wild dazed+stars state=%s"%wild.state)
	var whp=wild.hp; wild.hurt(10)
	check(wild.hp==whp-20,"dazed double damage hp %d -> %d"%[whp,wild.hp])
	print("FAILURES ",failures)
	quit(1 if failures>0 else 0)
