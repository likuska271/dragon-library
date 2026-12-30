extends RefCounted
static var flora
static func tube(st,pts,radii,n,_extra):
	flora.st=st
	flora.limb(pts,radii,Color.WHITE,n)
static func organic_tube(st,pts,profile,n,_steps,flute,_a,_b,_c,_seed,_e):
	var radii=[]
	for i in pts.size():radii.append(profile.call(float(i)/(pts.size()-1))*(1.+flute*sin(i*2.7)))
	tube(st,pts,radii,n,0)
static func leaf_cluster_mesh():return flora.bank.crown1
static func baked_mesh(_id):return null
static func bark_material():
	var m=StandardMaterial3D.new()
	m.albedo_color=Color("805437")
	m.cull_mode=BaseMaterial3D.CULL_DISABLED
	m.uv1_triplanar=true
	m.albedo_texture=preload("res://world/vale/grain.png")
	return m
static func leaf_material():return flora.leaves
static func vine_leaf_material()->Material:return flora.leaves
