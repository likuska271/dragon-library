extends SceneTree
func _initialize():call_deferred("go")
func go():
 var ok=true
 for length in [.36,1.14,1.78]:
  var scene=load("res://world/Mountain.tscn").instantiate()
  var p=scene.get_node("Climber")
  var data=preload("res://weapons/WeaponProfile.gd").new()
  var bar=BoxMesh.new()
  bar.size=Vector3(.1,length+.2,.06)
  data.mesh=bar
  data.grip_in_mesh=Vector3(0,.1-length*.5,0)
  p.weapon_profile=data
  root.add_child(scene)
  p.override_input=true
  p.choose_hand("--left" in OS.get_cmdline_user_args())
  p.weapon_taken=true
  p.equip_weapon(true)
  var wall=StaticBody3D.new()
  var shape=CollisionShape3D.new()
  shape.shape=BoxShape3D.new()
  shape.shape.size=Vector3(4.,3.,.1)
  wall.add_child(shape)
  scene.add_child(wall)
  wall.position=Vector3(0,1.5,2.-(.12+length*.72))
  var detected=false
  for i in 35:
   await physics_frame
   detected=detected or p.balance.solver.touching
  var profile=p.weapon_profile
  print("tip ",profile.tip," butt ",profile.butt," radius ",profile.spans[0].z," contact ",detected)
  ok=ok and abs(profile.tip-length)<.001 and abs(profile.butt-.2)<.001 and detected and p.held_weapon.get_child(0).mesh==bar
  scene.queue_free()
  await process_frame
  await process_frame
 print("size test ",ok)
 quit(0 if ok else 1)
