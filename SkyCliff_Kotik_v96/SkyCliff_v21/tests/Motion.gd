extends SceneTree
var p
var sk
var log_file
func _initialize():call_deferred("go")
func capture():
 var row=[p.ap.current_animation,p.stage,p.timer,p.position.y,p.climbing,p.edge_point.y,p.balance.burst]
 for n in ["Hand.R","Forearm.R","Foot.L","Toe.L","Foot.R","Toe.R","Hips","Shin.L","Thigh.L"]:
  var id=sk.find_bone(n)
  if id<0:continue
  var tf=sk.get_bone_global_pose(id)
  row.append_array([tf.origin.x,tf.origin.y,tf.origin.z])
  if n=="Hand.R":
   for v in [tf.basis.x,tf.basis.y,tf.basis.z]:row.append_array([v.x,v.y,v.z])
 for n in ["Foot.L","Toe.L","Foot.R","Toe.R","Shin.L","Shin.R"]:
  var tf=sk.global_transform*sk.get_bone_global_pose(sk.find_bone(n))
  for v in [tf.origin,tf.basis.x,tf.basis.y,tf.basis.z]:row.append_array([v.x,v.y,v.z])
 log_file.store_csv_line(PackedStringArray(row))
func go():
 var scene=load("res://world/Mountain.tscn").instantiate()
 root.add_child(scene)
 p=scene.get_node("Climber")
 sk=p.model.get_node("Char/Skeleton3D")
 for i in sk.get_bone_count():
  if "Toe" in sk.get_bone_name(i):print(sk.get_bone_name(i))
 log_file=FileAccess.open("user://motion.csv",FileAccess.WRITE)
 print(ProjectSettings.globalize_path("user://motion.csv"))
 p.override_input=true
 p.weapon_taken=true
 p.equip_weapon(true)
 sk.skeleton_updated.connect(capture)
 p.position=Vector3(0,.1,37)
 for j in 290:
  p.drive=Vector3.FORWARD
  p.fast=j>145
  await physics_frame
 p.force_duck=true
 await physics_frame
 p.force_duck=false
 for i in 105:await physics_frame
 p.reset(true)
 for i in 2000:
  await physics_frame
  if p.stage==8:break
  var r=scene.route[p.stage+1]
  var off=Vector3(r[0]-p.position.x,0,r[2]-p.position.z)
  p.drive=Vector3(clamp(off.x,-1.,1.),0,-1).normalized()
  if not p.climbing and p.is_on_floor() and abs(off.z)<(2.42 if p.stage==3 else .87):p.jump_buf=.17
 print("end ",p.stage)
 sk.skeleton_updated.disconnect(capture)
 log_file.close()
 quit()
