extends SceneTree
var p
var sk
var file
var mode=""
func _initialize():call_deferred("go")
func wait_frames(n):
 for i in n:await physics_frame
func capture():
 if mode=="":return
 var row=[mode,p.attack_length-p.attack_t,p.balance.burst]
 for i in sk.get_bone_count():
  var t=sk.get_bone_global_pose(i)
  for v in [t.origin,t.basis.x,t.basis.y,t.basis.z]:row.append_array([v.x,v.y,v.z])
 file.store_line(JSON.stringify(row))
func go():
 var scene=load("res://world/Mountain.tscn").instantiate()
 root.add_child(scene)
 p=scene.get_node("Climber")
 sk=p.model.get_node("Char/Skeleton3D")
 file=FileAccess.open(("user://left_arms.jsonl" if "--left" in OS.get_cmdline_user_args() else "user://arms.jsonl"),FileAccess.WRITE)
 print(ProjectSettings.globalize_path(("user://left_arms.jsonl" if "--left" in OS.get_cmdline_user_args() else "user://arms.jsonl")))
 var names=[]
 for i in sk.get_bone_count():names.append(sk.get_bone_name(i))
 file.store_line(JSON.stringify(names))
 p.override_input=true
 p.choose_hand("--left" in OS.get_cmdline_user_args())
 p.weapon_taken=true
 sk.skeleton_updated.connect(capture)
 for armed in [false,true]:
  p.reset(true)
  p.equip_weapon(armed)
  p.position=Vector3(0,.1,37)
  p.drive=Vector3.ZERO
  p.fast=false
  await wait_frames(25)
  p.drive=Vector3.FORWARD
  await wait_frames(25)
  mode="Walk"+str(armed)
  await wait_frames(87)
  p.fast=true
  mode="Run"+str(armed)
  await wait_frames(110)
  mode="Sprint"+str(armed)
  await wait_frames(78)
  mode=""
 p.reset(true)
 p.fast=false
 p.drive=Vector3.ZERO
 await wait_frames(25)
 if "--down" in OS.get_cmdline_user_args():p.pitch=-1.02
 p.guard_time=2.
 await wait_frames(25)
 mode="guard"
 await wait_frames(25)
 for name in p.weapon_profile.swing_clips:
  p.try_attack()
  p.attack_name=name
  mode=name
  await wait_frames(61)
 mode=""
 file.close()
 quit()
