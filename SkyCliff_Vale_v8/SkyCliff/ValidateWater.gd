extends SceneTree
var errors=0
func _initialize():call_deferred("test")
func check(ok,title):
	print("PASS " if ok else "FAIL ",title)
	if not ok:errors+=1
func test():
	var w=load("res://Vale.tscn").instantiate()
	root.add_child(w)
	await process_frame
	await process_frame
	w.set_process(false)
	var g=w.game
	var dt=1./60.
	for i in 2:
		var hero=g.heroes[i]
		var sk=hero[2]
		var ap=hero[1]
		for a in ["Swim","TreadWater","Submerged","Dive"]:
			ap.play(a,0.)
			var ok=true
			var path=0.
			var first
			var prev
			for j in 121:
				ap.seek(ap.current_animation_length*j/120.,true)
				var hand=sk.get_bone_global_pose(sk.find_bone("Hand.R")).origin
				var head=sk.get_bone_global_pose(sk.find_bone("Head")).origin
				var foot=sk.get_bone_global_pose(sk.find_bone("Foot.R")).origin
				if j==0:first=hand
				else:
					path+=hand.distance_to(prev)
					if hand.distance_to(prev)>.17:ok=false
				if not hand.is_finite() or not head.is_finite() or not foot.is_finite():ok=false
				if j==120 and a!="Dive" and hand.distance_to(first)>.002:ok=false
				if j==72 and a=="Dive":check(hand.y<head.y and head.y<foot.y,"head-first "+str(i))
				prev=hand
			check(ok and path>.15,str(hero[0].name," ",a," hand path ",path))
		g.who=i
		g.travel(Vector3(198,-1.52,0))
		w.move(dt)
		g.tick(dt)
		check(w.water.swimming and ap.current_animation=="TreadWater" and g.gear.draw==0. and hero[3].global_transform.is_equal_approx(g.gear.sheath.global_transform),"surface "+str(i))
		w.water.space(w)
		w.water.space(w)
		check(w.water.diving,"double Space "+str(i))
		for k in 75:
			w.move(dt)
			g.tick(dt)
		check(w.water.swimming and w.wet and w.eye.position.y< -1. and ap.current_animation=="Submerged","submerged "+str(i))
		for k in 270:w.move(dt)
		check(w.eye.position.y>.1,"resurface "+str(i))
		g.travel(Vector3(0,w.ground(0,0),0))
		w.water.space(w)
		check(w.dy>0 and not w.water.diving,"jump "+str(i))
		w.water.space(w)
		check(not w.water.diving,"dry double Space "+str(i))
	g.travel(g.at(198.,121.))
	w.water.space(w)
	for j in 10:w.move(dt)
	w.water.space(w)
	check(w.water.diving,"bay start")
	for j in 75:w.move(dt)
	check(w.wet and w.water.swimming,"bay dive to swim")
	for j in 300:w.move(dt)
	for j in 230:
		if w.water.swimming:w.water.step(w,dt,Vector3.BACK)
	check(not w.water.swimming,"walk out of bay")
	var success=0
	var tried=0
	var shore
	for a in 72:
		var dir=Vector3.BACK.rotated(Vector3.UP,a*TAU/72.)
		for j in range(10,260):
			var q=Vector3(198,0,-25)+dir*j
			var h=w.ground(q.x,q.z)
			if h>-.15:
				tried+=1
				q.y=h
				g.travel(q)
				w.eye.rotation.y=a*TAU/72.
				w.water.space(w)
				for k in 9:w.move(dt)
				w.water.space(w)
				if w.water.diving:
					success+=1
					if shore==null:shore=q
				break
	check(success>0,str("shore dives ",success,"/",tried," first ",shore))
	print("END failures ",errors)
	quit(errors)
