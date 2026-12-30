extends SceneTree
var p
var sk
var move=""
var rows=[]
var failures=0
func _initialize():call_deferred("run")
func pose(bone):return sk.get_bone_global_pose(sk.find_bone(bone))
func record():
 if move=="" or p.attack_t<=0:return
 var pos=pose("Hips").origin
 var axis=pose("Thigh.L").origin-pose("Thigh.R").origin
 var shoulders=pose("UpperArm.L").origin-pose("UpperArm.R").origin
 var hand=pose("Hand."+move.right(1)).origin
 var l=pose("Foot.L").origin
 var r=pose("Foot.R").origin
 var toe=pose("Toe.R").origin
 rows.append([p.attack_length-p.attack_t,pos.x,pos.y,pos.z,rad_to_deg(atan2(-axis.z,axis.x)),rad_to_deg(atan2(-shoulders.z,shoulders.x)),hand.z,l.z,r.z,l.y,r.y,toe.y])
func run():
 var scene=load("res://world/Mountain.tscn").instantiate()
 root.add_child(scene)
 p=scene.get_node("Climber")
 sk=p.model.get_node("Char/Skeleton3D")
 p.override_input=true
 sk.skeleton_updated.connect(record)
 for j in 35:await physics_frame
 for name in ["PunchL","PunchR"]:
  p.try_attack()
  p.attack_name=name
  move=name
  rows.clear()
  for j in 40:await physics_frame
  print(name)
  for i in range(0,rows.size(),3):
   var row=rows[i].duplicate()
   for k in row.size():row[k]=snappedf(row[k],.001)
   print(row)
  if rows.size()<20:failures+=1
  else:
   var impact=rows[12]
   var yaw=impact[4]
   if (yaw> -10. if name=="PunchL" else yaw<10.) or impact[6]<.6 or impact[7]-impact[8]<.24 or impact[3]<.055:failures+=1
  move=""
 print("FAILURES ",failures)
 quit(failures)
