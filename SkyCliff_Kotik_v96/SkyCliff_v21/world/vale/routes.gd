extends SceneTree
class Walker extends "res://world/vale/World.gd":
	func key(k):
		return 1. if k==KEY_W else 0.
func _initialize():run.call_deferred()
func run():
	var w=Walker.new()
	root.add_child(w)
	w.set_process(false)
	var errors=0
	var count=0
	var towns=w.towns
	var centers=[Vector3.ZERO,towns.CITY]
	for site in towns.sites.values():centers.append(site[0])
	for center in centers:
		w.eye.position=center
		towns.update(w,.05)
		for a in towns.active:
			var home=a[0]
			count+=1
			var ground=w.ground(home.position.x,home.position.z)
			if absf(ground-home.position.y)>.15:
				print("grade ",home.position,ground)
				errors+=1
			var p=home.to_global(Vector3(0,1.73,6.45))
			for dir in [-1,1]:
				for i in 72:
					var proposed=p+home.basis.z*.09*dir
					w.eye.position=p
					towns.update(w,.018)
					p=towns.collide(proposed,p)
				if absf(home.to_local(p).z-(0. if dir==-1 else 6.45))>.14:
					print("door ",home.position)
					errors+=1
			home.queue_free()
		towns.active.clear()
	print("tested ",count," houses with ",errors," errors")
	for j in 2:
		var c=w.caves.MOUTHS[j]
		for direction in [1,-1]:
			if direction==1:w.eye.position=c+Vector3(0,1.78,11.)
			for k in range(-10,343):
				var t=k if direction==1 else 332-k
				var goal=c+Vector3(w.caves.line_x(t,j),0,-t)
				for m in 42:
					var d=goal-w.eye.position
					d.y=0
					if d.length()<.09:break
					w.eye.look_at(w.eye.position+d)
					w.move(1./60.)
				if Vector2(goal.x-w.eye.position.x,goal.z-w.eye.position.z).length()>.18 or absf(w.eye.position.y-(c.y+1.8-maxf(t,0)*.34))>.53:
					print("cave error ",j,t,w.eye.position)
					errors+=1
					break
			print("reached ",w.eye.position)
	quit(1 if errors>0 else 0)
