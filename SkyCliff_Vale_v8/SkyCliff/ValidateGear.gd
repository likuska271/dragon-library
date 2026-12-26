extends SceneTree
var w
var g
var r
var errors=0
func _initialize():call_deferred("go")
func test(ok,title):
	print("PASS " if ok else "FAIL ",title)
	if not ok:errors+=1
func press(key):
	var e=InputEventKey.new()
	e.keycode=key
	e.physical_keycode=key
	e.pressed=true
	w._input(e)
func tick(count):
	for k in count:
		w.clock+=1./60.
		g.tick(1./60.)
func go():
	w=load("res://Vale.tscn").instantiate()
	root.add_child(w)
	await process_frame
	await process_frame
	w.set_process(false)
	g=w.game
	r=g.gear
	print("profile ",g.profile.tip," ",g.profile.width," ",g.profile.butt)
	g.travel(g.at(1,53))
	for i in 2:
		r.editor.state.gender=i
		r.editor.apply_all()
		tick(3)
		var h=g.heroes[i]
		var sk=h[2]
		print("belt ",sk.to_local(r.sheath.global_position)," tip ",sk.to_local(h[3].global_transform*(Vector3.UP*g.profile.tip)))
		test(sk.to_local(r.sheath.global_position).x<-.22,"right hip")
		r.model.rotation.y=0.
		var turn_origin=r.model.position
		var highest=0.
		for j in 35:
			var v=r.ground_motion(Vector3.RIGHT,1./60.)
			r.locomotion(1./60.,v/60.)
			r.animate(1./60.)
			highest=max(highest,r.Pose.gp(sk,"Foot.L").origin.y,r.Pose.gp(sk,"Foot.R").origin.y)
		test(absf(r.model.rotation.y-PI*.5)<.09 and highest>.135,"pivot steps")
		r.velocity=Vector3.ZERO
		var rot=r.model.rotation.y
		w.eye.rotation.y=rot-PI+1.3
		tick(20)
		test(absf(rot-r.model.rotation.y)<.01,"camera only "+str(i))
		r.guard=true
		tick(40)
		test(r.draw==1. and absf(wrapf(r.model.rotation.y-w.eye.rotation.y-PI,-PI,PI))<.1,"stance "+str(i))
		r.guard=false
		r.request_hit()
		tick(33)
		test(g.attack>0. and h[3].global_transform.is_equal_approx(sk.global_transform*sk.get_bone_global_pose(sk.find_bone("Hand.R"))*g.profile.attachment()),"hand "+str(i))
		tick(385)
		test(g.attack<0. and r.draw==0. and h[3].global_transform.is_equal_approx(r.sheath.global_transform),"autosheath "+str(i))
		press(KEY_B)
		tick(160)
		test(r.pouch.visible and r.bag_ground and r.ap.current_animation=="Rummage","pouch "+str(i))
		r.pouch.select_hand(true)
		press(KEY_B)
		tick(180)
		test(not r.locked() and not r.pouch.visible,"rise "+str(i))
		r.request_hit()
		tick(43)
		test(g.attack>0. and h[3].global_transform.is_equal_approx(sk.global_transform*sk.get_bone_global_pose(sk.find_bone("Hand.L"))*r.Mirror.mount(sk,g.profile)),"left "+str(i))
		r.store()
		r.pouch.select_hand(false)
		press(KEY_V)
		tick(2)
		test(r.editor_open and r.editor.panel.visible,"editor "+str(i))
		r.editor.start_ink()
		tick(3)
		test(r.face_zoom and r.editor.painting,"brush "+str(i))
		r.editor.finish_ink(false)
		press(KEY_ESCAPE)
		tick(5)
		test(not r.editor_open,"close "+str(i))
	print("END failures ",errors)
	quit(errors)
