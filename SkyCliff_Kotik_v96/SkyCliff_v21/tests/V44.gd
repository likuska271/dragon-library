extends SceneTree
var fails=0
func check(c,m):
	print(("OK " if c else "FAIL ")+m)
	if not c:fails+=1
func _initialize():call_deferred("go")
func go():
	var world=load("res://world/Mountain.tscn").instantiate();root.add_child(world)
	for i in 60:await physics_frame
	world.get_node("EditorUI").close_editor()
	var p=world.get_node("Climber")
	check(p.weapon_profile.mesh!=null,"sword profile mesh restored")
	check(p.held_weapon.get_child(0).mesh!=null,"held sword mesh")
	for nm in ["WorldWeapon","WorldWeapon2","WorldWeapon3"]:
		var s=world.get_node_or_null(nm)
		check(s!=null and s.get_child(0).mesh!=null and s.global_position.distance_to(p.global_position)<3.0,nm+" visible near spawn "+str(s.global_position if s else null))
	var bridge=world.get_node_or_null("Bridge")
	check(bridge!=null,"bridge built")
	var space=root.world_3d.direct_space_state
	for z in [34.0,37.2,40.5]:
		var q=PhysicsRayQueryParameters3D.create(Vector3(0,5,z),Vector3(0,-5,z))
		q.collision_mask=1
		var hit=space.intersect_ray(q)
		check(hit and hit.position.y>0.15,"deck collision z="+str(z)+" y="+str(hit.position.y if hit else -99))
	# чар встаёт на мостик и не проваливается
	p.global_position=Vector3(0,1.2,37.2);p.velocity=Vector3.ZERO
	for i in 90:await physics_frame
	check(p.is_on_floor() and p.global_position.y>0.3,"stands on bridge y="+str(p.global_position.y))
	print("V44 FAILED=",fails)
	quit(fails)
