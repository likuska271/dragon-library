extends SceneTree
var failures=0
func verify(test,msg):
	print("PASS " if test else "FAIL ",msg)
	if not test:failures+=1
func _initialize():call_deferred("run")
func run():
	var w=load("res://Vale.tscn").instantiate()
	root.add_child(w)
	await process_frame
	await process_frame
	w.set_process(false)
	var g=w.game
	print("Population ",g.mobs.size()," drops ",g.drops.size()," recipes ",g.data.i.size())
	var counts={}
	for m in g.mobs:counts[m.id]=counts.get(m.id,0)+1
	print("Counts ",counts," nests ",w.grove.perches.size()," fish ",w.reef.fish.size()," people ",g.npcs.size())
	var leaf=g.mobs.filter(func(m):return m.id=="leaf")[0]
	g.travel(leaf.base+Vector3.RIGHT*2.)
	leaf.wait=0.
	for j in 59:g.wander(leaf,.02,w.eye.position-Vector3.UP*1.73)
	verify(g.push.length()>10. and g.hp<100,"canopy hit and shove")
	g.push=Vector3.ZERO
	leaf.hop=null
	leaf.n.position=leaf.base
	leaf.wait=0.
	leaf.cool=0.
	for j in 59:g.wander(leaf,.02,w.eye.position-Vector3.UP*1.73+(Vector3.LEFT*7. if j>6 else Vector3.ZERO))
	verify(g.push.length()==0,"canopy dodge")
	leaf.n.position=leaf.base
	leaf.hop=null
	leaf.wait=0.
	for j in 90:g.wander(leaf,.02,leaf.base+Vector3.RIGHT*24.)
	verify(leaf.n.position.distance_to(leaf.base)>1.,"canopy patrol")
	var safe=true
	var min_d=100.
	for step in 800:
		for m in g.canopy:
			m.wait-=.05
			g.leap(m,.05,m.route[2] if step%200<100 else m.base+Vector3.UP*18.)
			if not g.home_side(m.id,m.n.position):safe=false
			for b in g.canopy:
				if b.n!=m.n:min_d=minf(min_d,b.n.position.distance_to(m.n.position))
	verify(safe and min_d>3.6,str("territories and spacing ",min_d))
	verify(g.data.s.size()==24 and g.data.i.size()==152,"catalog sizes")
	var missing=[]
	for it in g.data.i.values():
		for ing in it.ings:
			if not g.data.i.has(ing[0]) and not g.data.r.has(ing[0]):missing.append(ing[0])
	verify(missing.is_empty(),"ingredient references")
	var keys={}
	for d in g.drops:keys[d[0]]=1
	print(keys.keys())
	for h in g.heroes:
		var ap=h[1]
		var sk=h[2]
		for a in ["SwordAttack","SwordAttackLeft","SwordAttackRight","Slash","SwordSlash","Walk","Run","Jump","Fall","Idle"]:
			ap.play(a,0)
			var path=0.
			var last=Vector3.ZERO
			var ok=true
			for i in 61:
				ap.seek(ap.current_animation_length*i/60.,true)
				var pose=sk.get_bone_global_pose(sk.find_bone("Hand.R"))*g.profile.attachment()
				var tip=pose*(Vector3.UP*g.profile.tip)
				if not tip.is_finite() or absf(pose.basis.determinant()-1.)>.01:ok=false
				if i:path+=tip.distance_to(last)
				last=tip
			verify(ok and path>.001,str(h[0].name," ",a," tip path ",path))
		for a in g.profile.swing_clips:
			var heights=[]
			for pitch in [-.9,0.,.9]:
				ap.play(a,0)
				ap.seek(g.profile.hit_time,true)
				g.pose_weapon(sk,pitch,g.profile.hit_time)
				var transform=sk.get_bone_global_pose(sk.find_bone("Hand.R"))*g.profile.attachment()
				heights.append((transform*(Vector3.UP*g.profile.tip)).y)
			verify(heights[0]<heights[1] and heights[1]<heights[2],str(a," aim ",heights))
	for k in g.stations:
		g.travel(g.stations[k])
		g.tick(.016)
		g.interact()
		g.panel.hide()
	g.travel(g.stations.tamer)
	for id in ["wood_pine","leather","honey"]:g.give(id)
	g.show_menu("tamer")
	g.choice=g.options.find("taming_stick")
	g.select_item()
	verify(g.bag.has("taming_stick"),"stick recipe")
	g.panel.hide()
	g.stick=true
	g.levels.taming=100
	g.give("bait",2)
	for m in g.mobs:
		if m.id=="bird":
			g.travel(m.n.position)
			g.tame(m)
			g.cancel_offer()
			verify(g.bag.bait==1,"failed attempt")
			g.tame(m)
			g.offer_left=.01
			g.tick(.04)
			verify(m.get("pet",false) and g.bag.has("taming_stick") and not g.bag.has("bait"),"successful taming")
			break
	g.stick=false
	var tested={}
	for m in g.mobs:
		if tested.has(m.id):continue
		tested[m.id]=true
		g.travel(m.n.position+Vector3.BACK*1.1)
		for j in 35:
			w.clock+=.79
			g.wander(m,.032,m.n.position+Vector3.BACK*1.2)
		if not m.dead:g.die(m)
		m.sleep=0.
		g.impulse(m,5.)
		for j in 45:g.rag(m,.03)
		verify(m.n.position.is_finite() and m.dead,m.id+" death and impulse")
	g.travel(w.isles.center(0))
	w.rider.on_isle=0
	w.eye.position.x+=80.
	w.move(.03)
	verify(w.rider.on_isle<0 and not w.fly,"isle fall")
	for id in ["smith","carpenter","tamer","tailor","cook","alchemist","scribe","fisher","bard","thief","jeweler"]:
		g.travel(g.stations[id])
		g.show_menu(id)
		g.levels[g.profskill[id]]=100
		for key in g.options:
			if key.begins_with("tame_"):continue
			g.choice=g.options.find(key)
			for pair in g.data.i[key].ings:g.give(pair[0],int(pair[1]))
			var before=g.bag.get(key,0)
			g.select_item()
			if g.bag.get(key,0)!=before+1:verify(false,key)
		g.panel.hide()
	print("Recipe sweep complete")
	for j in 3:
		var c=w.caves.MOUTHS[j]
		for t in range(0,320):
			var p=c+Vector3(w.caves.line_x(t,j),1.8-.34*t,-t)
			w.caves.floor_at(p,p,0)
		verify(w.caves.current==j and not w.caves.pit,"cave "+str(j))
		w.caves.current=-1
	g.travel(g.garden)
	for i in 5:
		g.tick(.03)
		await process_frame
	print("END failures ",failures)
	quit(failures)
