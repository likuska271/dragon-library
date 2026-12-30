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
	var g=w.grove
	var end=g.down.duplicate()
	end.reverse()
	var route=g.up+g.main_route+end
	w.visit(6)
	var length=0.
	var peak=0.
	var errors=0
	var last_y=w.eye.position.y
	for i in range(1,route.size()):
		var b=route[i]
		var count=0
		while true:
			var diff=b-w.eye.position
			diff.y=0
			if diff.length()<.1:break
			w.eye.look_at(w.eye.position+diff)
			w.move(1./60.)
			count+=1
			length+=5./60.
			var pos=w.eye.position
			peak=maxf(peak,pos.y)
			if pos.y<b.y+3.1 or absf(pos.y-last_y)>.8:
				if errors<6:print(i," ",b," ",pos)
				errors+=1
			if count>150:
				print("blocked ",i," ",pos)
				quit(1)
				return
			last_y=pos.y
	print("distance ",length," peak ",peak," end ",last_y," errors ",errors)
	quit()
