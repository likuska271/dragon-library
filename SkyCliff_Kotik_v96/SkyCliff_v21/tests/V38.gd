extends SceneTree
var failed=0
func check(c,label):
	if not c:failed+=1
	print("OK " if c else "FAIL ",label)
func frames(n):
	for i in n:await physics_frame
func _initialize():call_deferred("go")
func go():
	var world=load("res://world/Mountain.tscn").instantiate();root.add_child(world)
	var p=world.get_node("Climber");p.override_input=true
	await frames(30)
	var editor=world.get_node("EditorUI")
	editor.state.gender=2;editor.apply_all();await frames(10)
	check(editor.body.mesh==editor.hunyuan_mesh,"hunyuan body mesh applied")
	check(not editor.outfit.visible and not editor.eyes_node.visible and not editor.hair_node.visible,"outfit/eyes/hair hidden for hunyuan")
	var a=editor.body.mesh.surface_get_arrays(0)
	var v:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
	var idx:PackedInt32Array=a[Mesh.ARRAY_INDEX]
	var maxx=0.0;var minx=0.0;var maxy=0.0
	for vert in v:
		maxx=maxf(maxx,vert.x);minx=minf(minx,vert.x);maxy=maxf(maxy,vert.y)
	print("hunyuan verts=",v.size()," tris=",idx.size()/3," x ",minx,"..",maxx," height=",maxy)
	check(idx.size()/3<8000,"retopo light mesh")
	check(maxx>=0.66 and minx<=-0.66,"boy hands with 4 fingers grafted, tips reach")
	check(maxy>1.80 and maxy<1.98,"height matches boy skeleton")
	var skin=editor.body.skin
	var names=[]
	for i in skin.get_bind_count():names.append(skin.get_bind_name(i))
	check("Hand.R" in names and "Index.01.R" in names and "Thumb.01.L" in names,"finger bones bound")
	var skel=p.get_node("Boy/Char/Skeleton3D")
	var bi=skel.find_bone("Thigh.L")
	p.ap.play("Walk");p.ap.seek(0.3,true);await frames(2)
	var posed=skel.get_bone_global_pose(bi).origin
	p.ap.play("Idle");p.ap.seek(0.0,true);await frames(2)
	var idle=skel.get_bone_global_pose(bi).origin
	print("thigh walk=",posed," idle=",idle)
	check(p.ap.has_animation("Walk") and posed.distance_to(idle)>0.01,"walk animation poses hunyuan skeleton")
	editor.state.gender=0;editor.apply_all();await frames(10)
	check(editor.outfit.visible and editor.body.mesh==editor.boy_meshes.body,"back to boy restores outfit/body")
	editor.state.gender=1;editor.apply_all();await frames(10)
	check(editor.body.mesh==editor.girl_meshes.body,"girl still works")
	print("V38 FAILED=",failed)
	quit(1 if failed else 0)
