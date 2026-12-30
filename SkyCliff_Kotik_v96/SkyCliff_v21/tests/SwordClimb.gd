extends SceneTree
func _initialize():call_deferred("go")
func go():
 var scene=load("res://world/Mountain.tscn").instantiate()
 root.add_child(scene)
 await physics_frame
 var p=scene.get_node("Climber")
 p.weapon_taken=true
 p.equip_weapon(true)
 var sk=p.model.get_node("Char/Skeleton3D")
 var worst=0.
 for t in [0.,.3,.8,1.2,1.5,1.7,1.91,2.]:
  p.climbing=true
  p.timer=t
  p.start_time=0.
  p.ledge_rest.update(p)
  p.attach_weapon()
  var grip=sk.global_transform*sk.get_bone_global_pose(sk.find_bone("Hand.R"))*p.grip_mount
  worst=maxf(worst,p.held_weapon.global_transform.origin.distance_to(grip.origin))
  print("t=",t,"weight=",p.ledge_rest.weight,"dist=",p.held_weapon.global_transform.origin.distance_to(grip.origin))
 print("FAILURES ",0 if worst<.001 and p.held_weapon.visible else 1)
 quit()
