extends SceneTree
var hero
var sk
var file
var ids=[]
var poses={}
var drift=0.
var still=0
var angle_error=0.
var contact=0
func _initialize():call_deferred("test")
func capture():
 if not hero.climbing:return
 var edge=hero.hang+Vector3.UP*1.8+hero.facing*.31
 var frame=Transform3D(Basis(Vector3.UP.cross(hero.facing),Vector3.UP,hero.facing),edge).affine_inverse()*sk.global_transform
 if hero.ledge_rest.weight>=.99999:
  var sword=hero.held_weapon.global_transform
  if not poses.has(hero.stage):poses[hero.stage]=sword
  var fixed=poses[hero.stage]
  drift=maxf(drift,sword.origin.distance_to(fixed.origin))
  angle_error=maxf(angle_error,sword.basis.y.angle_to(fixed.basis.y))
  still+=1
  var bone=sk.get_bone_global_pose(sk.find_bone("Hand.L" if hero.left_handed else "Hand.R"))
  var hand=sk.global_transform*bone
  if hand.basis.z.y>.6 and (hand*Vector3(0,.085,0)).distance_to(sword.origin)<.19:contact+=1
 var row=[hero.stage,hero.timer]
 for id in ids:
  var tf=frame*sk.get_bone_global_pose(id)
  for v in [tf.origin,tf.basis.x,tf.basis.y,tf.basis.z]:
   row.append_array([v.x,v.y,v.z])
 file.store_line(JSON.stringify(row))
func test():
 var scene=load("res://world/Mountain.tscn").instantiate()
 root.add_child(scene)
 hero=scene.get_node("Climber")
 sk=hero.get_node("Boy/Char/Skeleton3D")
 print(ProjectSettings.globalize_path(("user://left_gripdata.jsonl" if "--left" in OS.get_cmdline_user_args() else "user://gripdata.jsonl")))
 file=FileAccess.open(("user://left_gripdata.jsonl" if "--left" in OS.get_cmdline_user_args() else "user://gripdata.jsonl"),FileAccess.WRITE)
 for sign in [".L",".R"]:
  for finger in ["Index","Little","Middle","Thumb"]:
   for num in ["01","02","03"]:ids.append(sk.find_bone(finger+"."+num+sign))
  ids.append(sk.find_bone("Hand"+sign))
  ids.append(sk.find_bone("Forearm"+sign))
 sk.skeleton_updated.connect(capture)
 hero.override_input=true
 hero.choose_hand("--left" in OS.get_cmdline_user_args())
 hero.weapon_taken=true;hero.equip_weapon(true)
 for i in 2400:
  await physics_frame
  if hero.stage==8:break
  var row=scene.route[hero.stage+1]
  var offset=Vector3(row[0]-hero.position.x,0,row[2]-hero.position.z)
  hero.drive=Vector3(clamp(offset.x,-1.,1.),0,-1).normalized()
  if not hero.climbing and hero.is_on_floor() and abs(offset.z)<(2.42 if hero.stage==3 else .87):hero.jump_buf=.17
 print("stage ",hero.stage)
 file.close()
 print("held ",still," anchors ",poses.size()," drift ",drift," rotation ",angle_error," palm ",contact)
 quit(0 if hero.stage==8 and still>250 and drift<.0005 and angle_error<.001 and contact>still*.80 else 1)
