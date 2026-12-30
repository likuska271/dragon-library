extends SceneTree
class Pilot extends "res://world/vale/World.gd":
	var controls={}
	func key(k):return float(controls.get(k,0))
var w
var failed=0
func verify(ok,caption):
	if not ok:
		failed+=1
		print("FAIL ",caption," ",w.eye.position)
func _initialize():run.call_deferred()
func tick():
	w.move(1./60.)
func steer(goal):
	var r=w.rider
	for j in 4000:
		var delta=goal-r.position
		var distance=delta.length()
		var lateral=Vector2(delta.x,delta.z).length()
		if distance<1.4 and r.velocity.length()<3.:return
		if lateral>.02:w.eye.rotation.y=atan2(-delta.x,-delta.z)
		w.controls={KEY_SHIFT:1}
		if lateral>maxf(.32,r.velocity.slide(Vector3.UP).length()*.18):w.controls[KEY_W]=1
		if absf(delta.y)>maxf(.36,absf(r.velocity.y)*.18):w.controls[KEY_SPACE if delta.y>0 else KEY_CTRL]=1
		tick()
	verify(false,"course")
func run():
	w=Pilot.new()
	root.add_child(w)
	w.set_process(false)
	var r=w.rider
	w.visit(3)
	r.toggle(w)
	verify(r.flying,"takeoff")
	for i in w.isles.DATA.size():
		var c=w.isles.center(i)
		steer(Vector3(r.position.x,474,r.position.z))
		steer(c+Vector3.UP*(474.-c.y))
		steer(c+Vector3.UP*7)
		r.toggle(w)
		verify(r.on_isle==i and not r.flying,"land")
		w.controls={KEY_W:1}
		for k in 8:tick()
		verify(absf(w.eye.position.y-w.isles.top(i,w.eye.position)-1.73)<.15,"ground")
		r.toggle(w)
		verify(r.flying,"return")
		print("checked ",i+1)
	steer(Vector3(r.position.x,474,r.position.z))
	steer(Vector3(r.nest.x,474,r.nest.z))
	steer(r.nest+Vector3.UP*7.)
	r.toggle(w)
	verify(not r.flying and r.parked==-1,"home")
	for i in w.isles.DATA.size():
		var c=w.isles.center(i)
		w.fly=true
		w.eye.position=c+Vector3.UP*48.
		w.controls={KEY_CTRL:1}
		for k in 160:tick()
		verify(w.eye.position.y>=c.y+32. and r.on_isle<0,"restricted")
	print("flight errors ",failed)
	quit(1 if failed>0 else 0)
