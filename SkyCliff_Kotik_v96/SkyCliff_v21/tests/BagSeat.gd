extends SceneTree
var p
var sk
var file
var mode=""
func _initialize():call_deferred("go")
func frames(n):
 for i in n:await physics_frame
func capture():
 if mode=="":return
 var row=[mode,p.ap.current_animation_position,p.action_t]
 for i in sk.get_bone_count():
  var t=sk.get_bone_global_pose(i)
  for v in [t.origin,t.basis.x,t.basis.y,t.basis.z]:row.append_array([v.x,v.y,v.z])
 file.store_line(JSON.stringify(row))
func go():
 var scene=load("res://world/Mountain.tscn").instantiate()
 root.add_child(scene)
 p=scene.get_node("Climber")
 sk=p.model.get_node("Char/Skeleton3D")
 file=FileAccess.open("user://bagseat.jsonl",FileAccess.WRITE)
 print(ProjectSettings.globalize_path("user://bagseat.jsonl"))
 var names=[]
 for i in sk.get_bone_count():names.append(sk.get_bone_name(i))
 file.store_line(JSON.stringify(names))
 p.override_input=true
 p.weapon_taken=true
 sk.skeleton_updated.connect(capture)
 await frames(15)
 for i in 3:
  p.choose_hand(i==2)
  p.equip_weapon(i!=0)
  mode="sit"+str(i)
  p.toggle_bag()
  await frames(98)
  mode="up"+str(i)
  p.toggle_bag()
  await frames(110)
  mode=""
  await frames(15)
 file.close()
 quit()
