extends SceneTree
var p
var sk
var failures=0
var hands
func _initialize():call_deferred("run")
func frames(n):
 for i in n:await physics_frame
func check(cond,label):
 print("OK " if cond else "FAIL ",label)
 if not cond:failures+=1
func mouse(down):
 var e=InputEventMouseButton.new()
 e.button_index=MOUSE_BUTTON_RIGHT
 e.pressed=down
 Input.parse_input_event(e)
func measure():
 hands=Vector2(sk.get_bone_global_pose(sk.find_bone("Hand.L")).origin.y,sk.get_bone_global_pose(sk.find_bone("Hand.R")).origin.y)
func run():
 var scene=load("res://world/Mountain.tscn").instantiate()
 root.add_child(scene)
 p=scene.get_node("Climber")
 sk=p.model.get_node("Char/Skeleton3D")
 sk.skeleton_updated.connect(measure)
 p.override_input=true
 p.weapon_taken=true
 await frames(30)
 for armed in [false,true]:
  p.equip_weapon(armed)
  mouse(true)
  await frames(26)
  check(p.balance.stance>.98 and hands.x>1.08 and hands.y>1.08,"RMB "+str(armed)+" "+str(hands))
  mouse(false)
  await frames(15)
  check(p.balance.stance>.1 and p.balance.stance<.9,"gradual release")
  await frames(20)
  p.try_attack()
  await frames(10)
  check(p.balance.stance>.95,"first hit")
  while p.attack_t>0:await physics_frame
  await frames(90)
  check(p.balance.stance>.98,"hold")
  p.try_attack()
  await frames(16)
  while p.attack_t>0:await physics_frame
  await frames(114)
  check(p.balance.stance>.98,"refresh")
  await frames(42)
  check(p.balance.stance<.01,"relax")
 p.equip_weapon(false)
 var prop=StaticBody3D.new()
 var shape=CollisionShape3D.new()
 shape.shape=BoxShape3D.new()
 shape.shape.size=Vector3(3,.19,.84)
 prop.add_child(shape)
 scene.add_child(prop)
 prop.position=Vector3(0,.095,29.)
 for fast in [false,true]:
  p.reset(true)
  p.position=Vector3(0,.04,32)
  p.drive=Vector3.ZERO
  p.fast=fast
  await frames(12)
  var before=p.step_over.count
  p.drive=Vector3.FORWARD
  var peak=0.
  var impacts=p.impacts
  for i in 200:
   await physics_frame
   peak=max(peak,p.position.y)
   if p.position.z<27.9:break
  print("step ",p.step_over.count-before," ",p.step_over.lift_max," ",peak," ",p.position)
  check(p.step_over.count>before and peak>.18 and p.position.z<27.9 and p.impacts==impacts,"step over "+str(fast))
 p.drive=Vector3.ZERO
 var b=scene.yard.beasts[0]
 p.position=Vector3(22,.08,23)
 b.position=Vector3(20,.04,23)
 b.rotation.y=-PI/2
 b.enter("chase")
 await frames(34)
 check(b.basis.z.dot(Vector3.RIGHT)>.9,"boar 180")
 b.enter("recover")
 p.position=Vector3(20,.08,26)
 await frames(47)
 check(b.basis.z.dot((p.position-b.position).normalized())>.89,"recovery tracking")
 print("FAILURES ",failures)
 quit(failures)
