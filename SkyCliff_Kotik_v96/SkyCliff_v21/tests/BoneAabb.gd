extends SceneTree
# v51: mesh_get_aabb "bs > sbs" — bone_aabbs меша больше числа костей скелета.
# Причина была: у Boy.glb скелет 74 кости, а тело (и девочка, и мальчик)
# ссылается на кость 74 (neutral_bone, вес 0); у Girl.glb она была, у Boy нет.
# Тест: вся главная сцена, каждый скин-меш против его скелета.
var failures:int=0
func check(cond:bool,label:String)->void:
	print("OK " if cond else "FAIL ",label)
	if not cond:failures+=1

func _initialize()->void:call_deferred("go")

func go()->void:
	var scene:Node=load("res://world/Mountain.tscn").instantiate()
	root.add_child(scene)
	for i in 30:await process_frame
	var checked:=0
	var stack:Array=[scene]
	while not stack.is_empty():
		var n:Node=stack.pop_back()
		for c in n.get_children():stack.append(c)
		if n is MeshInstance3D and n.mesh:
			var mi:=n as MeshInstance3D
			var skel:Node=mi.get_node_or_null(mi.skeleton) if mi.skeleton!=NodePath("") else null
			if skel is Skeleton3D:
				var bones:int=(skel as Skeleton3D).get_bone_count()
				for s in mi.mesh.get_surface_count():
					var arr:Array=mi.mesh.surface_get_arrays(s)
					var ba=arr[Mesh.ARRAY_BONES]
					if ba==null or ba.size()==0:continue
					var mx:int=-1
					for b in ba:mx=maxi(mx,int(b))
					checked+=1
					if mx>=bones:
						check(false,"%s surf %d max_bone %d >= skeleton bones %d"%[mi.get_path(),s,mx,bones])
	print("skinned surfaces checked: ",checked)
	check(checked>0,"found skinned surfaces")
	# девочка и мальчик: скелет 75, neutral_bone на месте
	for p in ["res://player/Boy.glb","res://player/Girl.glb"]:
		var inst:Node=load(p).instantiate()
		var sk:Skeleton3D=inst.get_node("Char/Skeleton3D")
		check(sk.get_bone_count()==75,"%s skeleton 75 bones (%d)"%[p,sk.get_bone_count()])
		check(sk.find_bone("neutral_bone")==74,"%s neutral_bone at 74"%p)
		inst.free()
	print("FAILURES ",failures)
	quit(1 if failures>0 else 0)
