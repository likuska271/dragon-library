extends SceneTree
func _initialize():
	var file=FileAccess.open("res://world/vale/Tools/parts.tmp",FileAccess.READ)
	var root=Node3D.new()
	for i in file.get_32():
		var ob=MeshInstance3D.new()
		ob.mesh=piece(file)
		root.add_child(ob)
		ob.owner=root
	var ps=PackedScene.new()
	ps.pack(root)
	print(root.get_child_count()," pieces ",ResourceSaver.save(ps,"res://world/vale/Heartwood.scn",ResourceSaver.FLAG_COMPRESS))
	root.free()
	quit()

func piece(file):
	var n=file.get_32()
	var k=file.get_32()
	var arrays=[]
	arrays.resize(Mesh.ARRAY_MAX)
	var coords=PackedVector3Array()
	var normals=PackedVector3Array()
	coords.resize(n)
	normals.resize(n)
	for stream in [coords,normals]:
		var data=file.get_buffer(12*n).to_float32_array()
		for i in n:stream[i]=Vector3(data[3*i],data[3*i+1],data[3*i+2])
	arrays[Mesh.ARRAY_VERTEX]=coords
	arrays[Mesh.ARRAY_NORMAL]=normals
	arrays[Mesh.ARRAY_INDEX]=file.get_buffer(k*4).to_int32_array()
	var mesh=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return mesh
