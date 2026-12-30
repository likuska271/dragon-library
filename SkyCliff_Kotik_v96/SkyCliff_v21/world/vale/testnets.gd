extends SceneTree
class Walker extends "res://world/vale/World.gd":
	func key(k):
		return 1. if k==KEY_W else 0.
func _initialize():
	call_deferred("test")
func test():
	var w=Walker.new()
	root.add_child(w)
	w.set_process(false)
	var vines=w.grove.vines
	var errors=0
	for net in vines.nets:
		for direction in [0,1]:
			var peak=0.
			for i in 121:
				var p=vines.point(net,.5 if direction==0 else .03+.94*i/120.,i/120. if direction==0 else .5)
				if i==0:w.eye.position=p+Vector3.UP*1.89
				for j in 18:
					var d=p-w.eye.position
					d.y=0
					if d.length()<.084:break
					w.eye.look_at(w.eye.position+d)
					w.move(1./60.)
				var e=w.eye.position.distance_to(p+Vector3.UP*1.88)
				peak=maxf(e,peak)
				if e>.63:errors+=1
			print("net ",vines.nets.find(net)," direction ",direction," deviation ",peak)
	print("errors ",errors)
	quit(1 if errors>0 else 0)
