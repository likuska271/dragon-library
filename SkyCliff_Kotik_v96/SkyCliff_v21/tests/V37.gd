extends SceneTree
var failed=0
func check(c,label):
	if not c:failed+=1
	print("OK " if c else "FAIL ",label)
func frames(n):
	for i in n:await physics_frame
func band_tris(mesh,surf,lo,hi):
	var a=mesh.surface_get_arrays(surf)
	var v:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
	var idx:PackedInt32Array=a[Mesh.ARRAY_INDEX]
	var n=0
	for t in range(0,idx.size(),3):
		var c=(v[idx[t]]+v[idx[t+1]]+v[idx[t+2]])/3.0
		if c.y>=lo and c.y<=hi and absf(c.x)<0.24:n+=1
	return n
func _initialize():call_deferred("go")
func go():
	var world=load("res://world/Mountain.tscn").instantiate();root.add_child(world)
	var p=world.get_node("Climber");p.override_input=true
	await frames(30)
	var editor=world.get_node("EditorUI")
	editor.state.gender=1;editor.apply_all();await frames(10)
	var mesh=editor.body.mesh
	# мизинец целый: кончики рук доходят как у мальчика (|x|>=0.72)
	var a=mesh.surface_get_arrays(0)
	var v:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
	var maxx=0.0;var minx=0.0
	for vert in v:
		maxx=maxf(maxx,vert.x);minx=minf(minx,vert.x)
	print("hand extent x ",minx,"..",maxx)
	check(maxx>=0.72 and minx<=-0.72,"little finger tips restored both hands")
	# тело/живот целы как в v36
	var skin_belly=band_tris(mesh,0,1.02,1.18)
	var skin_top=band_tris(mesh,0,1.20,1.36)
	print("skin belly=",skin_belly," under top=",skin_top)
	check(skin_belly>800 and skin_top>800,"girl body whole, belly intact")
	print("V37 FAILED=",failed)
	quit(1 if failed else 0)
