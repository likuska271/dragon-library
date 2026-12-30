extends SceneTree
func _initialize()->void:call_deferred("go")
func go()->void:
	var w=load("res://world/vale/Vale.tscn").instantiate()
	w.get_node("Vale").sight=2
	root.add_child(w)
	for i in 10:await physics_frame
	var spots=[[0,54],[14,40],[-18,36],[22,62],[-30,58],[40,52],[-46,20],[58,44],[-64,64],[-80,40],[70,10],[-15,-35],[30,-20],[85,70],[-95,85],[120,40],[-60,-60],[95,-40],[54,-280],[54,-296],[-504,-56],[-865,226],[-816,226],[-914,177],[33,30],[-38,8],[-118,-88],[99,164]]
	for s in spots:
		print("SPOT ",s[0]," ",s[1]," ground=",w.vale.ground(s[0],s[1]))
	print("grove first ",w.vale.grove.first," up0 ",w.vale.grove.up[0]," grid00 ",w.vale.grove.grid[Vector2i(0,0)]," grid10 ",w.vale.grove.grid[Vector2i(1,0)])
	print("isles ",w.vale.isles.DATA)
	print("city ",w.vale.towns.CITY," ground=",w.vale.ground(-1520,242))
	print("hero ",w.get_node("Climber").global_position," foes ",w.forest.foes.size())
	quit(0)
