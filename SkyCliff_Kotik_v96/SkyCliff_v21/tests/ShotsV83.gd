extends SceneTree
var failures:int=0
func check(c:bool,l:String)->void:
	print("OK " if c else "FAIL ",l)
	if not c:failures+=1
func shot(n:String)->void:
	for i in 8:await physics_frame
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("/tmp/v83")
	root.get_texture().get_image().save_png("/tmp/v83/"+n+".png")
	print("shot ",n)
func face(hero,target:Vector3)->void:
	var d:Vector3=target-hero.global_position; d.y=0.0
	hero.yaw=atan2(-d.x,-d.z)
func _initialize()->void:call_deferred("go")
func go()->void:
	var w=load("res://world/vale/Vale.tscn").instantiate()
	w.get_node("Vale").sight=3
	root.add_child(w)
	var hero=w.get_node("Climber")
	hero.override_input=true
	for i in 16:await physics_frame
	var life=w.life
	var only:String=OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size()>0 else ""
	var vets:Array=[]
	var flyers:Array=[]
	for c in life.creatures:
		if c.kind=="vetkohvat":vets.append(c)
		elif c.kind=="flyer":flyers.append(c)

	# 1) листовидный веткохват в гнезде крупно
	var leaf_vet=null; var spined_vet=null
	for c in vets:
		if c.variant==0 and leaf_vet==null:leaf_vet=c
		if c.variant==1 and spined_vet==null:spined_vet=c
	for v in vets:v.set_physics_process(false)
	for subject in [leaf_vet,spined_vet]:
		subject.perch_i=0 if subject==leaf_vet else 5
		subject.global_position=subject.perches[subject.perch_i]
		subject.rotation.y=1.25
		hero.visible=false
		hero.set_physics_process(false)
		hero.global_position=subject.global_position+Vector3(2.3,-0.5,2.3)
		hero.distance=2.4; hero.pitch=-0.08
		face(hero,subject.global_position+Vector3.UP*.5)
		hero.reset_physics_interpolation()
		w.vale.eye.position=hero.global_position+Vector3.UP*1.7
		w.vale.refresh()
		for i in 12:await physics_frame
		await shot("v83-vet-leaf" if subject==leaf_vet else "v83-vet-spined")
	if only=="vet":print("SHOTS DONE"); quit(0); return
	# 2) прыжок между деревьями + атака на героя
	hero.visible=true
	w.teleport_to(Vector3(-24,0,44),"")
	hero.set_physics_process(true)
	for i in 12:await physics_frame
	leaf_vet.set_physics_process(false)
	leaf_vet.global_position=hero.global_position+Vector3(1.6,2.5,-2.6)
	leaf_vet.rotation.y=atan2(hero.global_position.x-leaf_vet.global_position.x,hero.global_position.z-leaf_vet.global_position.z)
	leaf_vet.body.rotation.x=.35
	hero.distance=5.4; hero.pitch=.10
	face(hero,leaf_vet.global_position)
	await shot("v83-vet-attack")
	leaf_vet.body.rotation.x=0.0
	leaf_vet.set_physics_process(true)
	leaf_vet.global_position=leaf_vet.perches[leaf_vet.perch_i]; leaf_vet.state="idle"
	# 3) магическая пещера: голем, кристаллы, мотыльки, дух
	var cave_hero:Vector3=life.cave_point(0,52.0,0,0)
	hero.set_physics_process(false)
	hero.global_position=cave_hero
	hero.distance=5.5; hero.pitch=-0.03; hero.yaw=0.0
	hero.reset_physics_interpolation()
	w.vale.eye.position=cave_hero+Vector3.UP*1.7
	w.vale.refresh()
	for i in 16:await physics_frame
	await shot("v83-cave")
	if only=="cave":print("SHOTS DONE"); quit(0); return
	# 4) кровавый остров со стражем
	var blood_c:Vector3=w.vale.isles.center(3)
	var blood_flyer=null
	for f in flyers:
		if f.variant==1:blood_flyer=f; break
	blood_flyer.set_physics_process(false)
	blood_flyer.global_position=blood_c+Vector3(-4,9.5,-9)
	blood_flyer.rotation.y=2.45
	blood_flyer.wings[0].rotation.z=-.42; blood_flyer.wings[1].rotation.z=.42
	hero.global_position=Vector3(blood_c.x+6,w.vale.isles.top(3,blood_c+Vector3(6,0,6)),blood_c.z+6)
	hero.distance=6.5; hero.pitch=-0.05
	face(hero,blood_flyer.global_position)
	hero.reset_physics_interpolation()
	w.vale.eye.position=hero.global_position+Vector3.UP*1.7
	w.vale.refresh()
	for i in 16:await physics_frame
	await shot("v83-blood-isle")
	blood_flyer.set_physics_process(true); blood_flyer.state="circle"; blood_flyer.clock=0.0
	if only=="blood":print("SHOTS DONE"); quit(0); return
	# 5) грибная роща
	hero.set_physics_process(true)
	w.teleport_to(life.grove_pos+Vector3(10,0,10),"")
	hero.distance=8.5; hero.pitch=-0.16
	face(hero,life.grove_pos+Vector3.UP*2.0)
	for i in 16:await physics_frame
	await shot("v83-mushroom-grove")
	# 6) школа магии и NPC
	w.teleport_to(Vector3(-13,0,60),"")
	hero.distance=8.0; hero.pitch=-0.14
	face(hero,life.school_pos+Vector3.UP*5.0)
	for i in 16:await physics_frame
	await shot("v83-school")
	# 7) мастерские и NPC
	w.teleport_to(Vector3(19,0,52),"")
	hero.distance=7.5; hero.pitch=-0.02
	face(hero,life.workshop_pos+Vector3.UP*1.5)
	for i in 16:await physics_frame
	await shot("v83-workshops")
	# 8) мирные животные: овцы и курицы у деревни
	w.teleport_to(Vector3(11,0,61),"")
	hero.distance=6.5; hero.pitch=-0.06
	face(hero,Vector3(16,0,66))
	for i in 16:await physics_frame
	await shot("v83-animals")
	# 9) олени
	w.teleport_to(Vector3(-48,0,12),"")
	hero.distance=7.5; hero.pitch=-0.04
	face(hero,Vector3(-58,0,6))
	for i in 16:await physics_frame
	await shot("v83-deer")
	print("SHOTS DONE")
	quit(0)
