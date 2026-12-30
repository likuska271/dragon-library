extends SceneTree
var failures:int=0
func check(c:bool,l:String)->void:
	print("OK " if c else "FAIL ",l)
	if not c:failures+=1
func _initialize()->void:call_deferred("go")
func go()->void:
	var w=load("res://world/vale/Vale.tscn").instantiate()
	w.get_node("Vale").sight=2
	root.add_child(w)
	var hero=w.get_node("Climber")
	hero.override_input=true
	for i in 20:await physics_frame
	var life=w.life
	check(life!=null,"life present")
	# v8 map: grove perches on big trees, third cave mouth, trails
	check(w.vale.grove.perches.size()>0,"grove perches from v8: %d"%w.vale.grove.perches.size())
	check(w.vale.caves.MOUTHS.size()==3,"three cave mouths v8")
	check(w.vale.trail(0,54)<999.,"trail func v8")
	# vetkohvats only on grove big trees, 10 light + 10 dark
	var leaf:=0; var spined:=0; var near_grove:=0
	for c in life.creatures:
		if c.kind=="vetkohvat":
			if c.variant==0:leaf+=1
			else:spined+=1
			if Vector2(c.global_position.x-w.vale.grove.CENTER.x,c.global_position.z-w.vale.grove.CENTER.z).length()<420.:near_grove+=1
	check(leaf==10 and spined==10,"vetkohvats 10+10 leaf=%d spined=%d"%[leaf,spined])
	check(near_grove==20,"vetkohvats only grove big trees near=%d"%near_grove)
	# ready fauna models: sheep/deer/wolf/bear/chicken/npc present with meshes
	var kinds:={}
	for c in life.creatures:kinds[c.kind]=int(kinds.get(c.kind,0))+1
	print("KINDS ",kinds)
	check(int(kinds.get("sheep",0))==6 and int(kinds.get("deer",0))==6 and int(kinds.get("wolf",0))==6 and int(kinds.get("bear",0))==3,"fauna animals counts")
	check(int(kinds.get("npc",0))>=11,"npc glb count=%d"%int(kinds.get("npc",0)))
	var npc_mesh:=false
	for c in life.creatures:
		if c.kind=="npc" and c.body.find_children("*","MeshInstance3D",true,false).size()>0:npc_mesh=true
	check(npc_mesh,"npc has glb meshes")
	# fantasy flowers pack
	check(int(life.counts.get("fantasy_flowers",0))>40,"fantasy flowers=%d"%int(life.counts.get("fantasy_flowers",0)))
	check(life.flower_pivots.size()>40,"flower pivots sway")
	# boar crashes into wall/tree obstacle -> dazed
	var boar=null
	for foe in w.forest.foes:
		if foe.get_script() and foe.get_script().resource_path.ends_with("Boar.gd") and foe.hp>0:
			boar=foe; break
	check(boar!=null,"boar present")
	if boar:
		# wall in front of charge path
		var wall:=StaticBody3D.new(); wall.set_meta("boar_obstacle",true)
		var bp:Vector3=boar.global_position
		wall.position=bp+Vector3(0,1.0,4.2)
		var cs:=CollisionShape3D.new(); var bs:=BoxShape3D.new()
		bs.size=Vector3(6,3,1); cs.shape=bs; wall.add_child(cs); w.add_child(wall)
		boar.rotation.y=0.0
		boar.charge_dir=Vector3(0,0,1)
		boar.enter("charge")
		boar.speed=8.0
		hero.global_position=bp+Vector3(30,2,30)
		for i in 90:await physics_frame
		check(boar.state=="dazed","boar dazed after wall crash state=%s"%boar.state)
	print("FAILURES ",failures)
	quit(failures)
