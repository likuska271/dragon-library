extends SceneTree
var p
var sk
var failures=0
var last
var peak=0.
var measuring=false
func _initialize():call_deferred("go")
func frames(n):
 for i in n:await physics_frame
func check(ok,label):
 print("OK " if ok else "FAIL ",label)
 if not ok:failures+=1
func capture():
 if not measuring:return
 var sample=[]
 for name in ["Hand.L","Hand.R","Foot.L","Foot.R"]:
  sample.append(sk.get_bone_global_pose(sk.find_bone(name)).origin)
 if last!=null:
  for i in 4:peak=maxf(peak,last[i].distance_to(sample[i]))
 last=sample
func go():
 var scene=load("res://world/Mountain.tscn").instantiate()
 root.add_child(scene)
 p=scene.get_node("Climber")
 sk=p.model.get_node("Char/Skeleton3D")
 sk.skeleton_updated.connect(capture)
 p.override_input=true
 p.choose_hand("--left" in OS.get_cmdline_user_args())
 p.weapon_taken=true
 for armed in [false,true]:
  p.reset(true)
  p.equip_weapon(armed)
  p.position=Vector3(0,.01,37)
  p.drive=Vector3.FORWARD
  p.fast=true
  await frames(135)
  p.fast=false
  await frames(33)
  check(p.ap.current_animation=="Run","coast")
  peak=0.
  last=null
  measuring=true
  await frames(60)
  measuring=false
  check(p.ap.current_animation=="Walk" and peak<.19,"walk, peak limb travel "+str(peak))
 p.drive=Vector3.ZERO
 await frames(30)
 for offset in [Vector3(.34,0,.03),Vector3(-.12,0,-.7)]:
  var start=p.global_position
  scene.drop_food("apple",start+offset)
  p.try_pickup()
  var drift=0.
  for i in 110:
   await physics_frame
   drift=maxf(drift,(p.global_position-start).slide(Vector3.UP).length())
  check(scene.dropped.is_empty() and drift<.001,"pickup drift "+str(drift))
 var b=scene.yard.beasts[0]
 p.position=Vector3(22,.08,23)
 b.position=Vector3(20,.04,23)
 b.rotation.y=-PI/2
 b.enter("chase")
 var start=b.position
 var lifted=0.
 for j in 28:
  await physics_frame
  for leg in b.feet:
   lifted=maxf(lifted,leg.to_global(Vector3.DOWN*.65).y-b.global_position.y)
 check((b.position-start).slide(Vector3.UP).length()>.15 and lifted>.07,"turn arc and hoof lift "+str(lifted))
 print("FAILURES ",failures)
 quit(failures)
