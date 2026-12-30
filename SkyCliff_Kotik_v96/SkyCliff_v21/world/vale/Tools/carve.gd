extends SceneTree
func _initialize():
	for j in 2:
		var file=FileAccess.open("res://world/vale/Tools/cave%d.bin"%j,FileAccess.READ)
		var n=file.get_32()
		var k=file.get_32()
		var arrays=[]
		arrays.resize(Mesh.ARRAY_MAX)
		var coords=PackedVector3Array()
		coords.resize(n)
		var data=file.get_buffer(12*n).to_float32_array()
		var noise=FastNoiseLite.new()
		noise.frequency=.29
		for i in n:
			var p=Vector3(data[3*i],data[3*i+1],data[3*i+2])
			var rough=noise.get_noise_3dv(p)
			p.y=maxf(.17*rough,p.y+rough*1.1)+minf(p.z,0.)*.34
			coords[i]=p
		file.get_buffer(12*n)
		arrays[Mesh.ARRAY_VERTEX]=coords
		arrays[Mesh.ARRAY_INDEX]=file.get_buffer(k*4).to_int32_array()
		var tool=SurfaceTool.new()
		tool.create_from_arrays(arrays)
		tool.generate_normals()
		print(ResourceSaver.save(tool.commit(),"res://world/vale/Hollow%d.res"%j,ResourceSaver.FLAG_COMPRESS))
	quit()
