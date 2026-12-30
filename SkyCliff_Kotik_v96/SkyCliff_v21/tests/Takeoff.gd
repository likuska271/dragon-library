extends SceneTree
var p
var sk
var failures=0
var heights=[]
var legs=[]
var capturing=false
func _initialize():call_deferred("go")
func frames(n):
 for i in n:await physics_frame
func check(cond,label):
 print("OK " if cond else "FAIL ",label)
 if not cond:failures+=1
func capture():
 if not capturing:return
 var s=p.SWORD
 if p.is_on_floor() and not p.in_jump:heights.append(s.gp(sk,"Hips").origin.y)
 if p.in_jump and p.airtime>.27 and p.airtime<.36:
  for side in ["L","R"]:
   var hip=s.gp(sk,"Thigh."+side).origin
   var knee=s.gp(sk,"Shin."+side).origin
   var ankle=s.gp(sk,"Foot."+side).origin
   legs.append(rad_to_deg((knee-hip).angle_to(ankle-knee)))
func go():
 var scene=load("res://world/Mountain.tscn").instantiate()
 root.add_child(scene)
 p=scene.get_node("Climber")
 sk=p.model.get_node("Char/Skeleton3D")
 p.override_input=true
 p.weapon_taken=true
 p.equip_weapon(true)
 sk.skeleton_updated.connect(capture)
 check(p.styles.run_id==2 and p.styles.jump_id==1,"sprint and tuck defaults")
 for speed in 3:
  p.reset(true)
  p.position=Vector3(0,.01,37)
  p.fast=speed==2
  p.drive=Vector3.ZERO if speed==0 else Vector3.FORWARD
  await frames(135)
  heights.clear()
  legs.clear()
  capturing=true
  await frames(2)
  p.jump_buf=.19
  var delay=0
  while not p.in_jump and delay<16:
   await physics_frame
   delay+=1
  var dip=heights[0]-heights.min()
  check(delay>=3 and delay<10 and dip>.035,"preload "+str(speed)+" frames "+str(delay)+" dip "+str(dip))
  check(p.in_jump and p.styles.airborne_id==1 and p.fast_jump==(speed==2),"launch")
  await frames(43)
  capturing=false
  check(p.is_on_floor() and not legs.is_empty(),"land, knee bend "+str(legs.min())+" to "+str(legs.max()))
 print("FAILURES ",failures)
 quit(failures)
