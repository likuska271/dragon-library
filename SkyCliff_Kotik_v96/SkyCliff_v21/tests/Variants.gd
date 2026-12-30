extends SceneTree
var p
var sk
var failures=0
var armed=false
var sample=false
var peak=0.
var previous
var current=[]
var grip_error=0.
var min_gap=100.
func _initialize():call_deferred("go")
func frames(n):
 for i in n:await physics_frame
func check(cond,label):
 print("OK " if cond else "FAIL ",label)
 if not cond:failures+=1
func key(code):
 var k=InputEventKey.new()
 k.physical_keycode=code
 k.pressed=true
 p._unhandled_input(k)
func capture():
 if not sample:return
 var s=p.SWORD
 var row=[]
 for bone in ["Hand.L","Hand.R","Foot.L","Foot.R","Head"]:
  row.append(s.gp(sk,bone).origin)
 current.append(row)
 if armed:
  var h=s.gp(sk,"Hand.L" if p.left_handed else "Hand.R")
  var expected=sk.global_transform*h*p.grip_mount
  grip_error=maxf(grip_error,expected.origin.distance_to(p.held_weapon.global_position))
  var blade=p.held_weapon.global_basis.y
  if previous!=null and p.ap.current_animation=="Run":peak=maxf(peak,rad_to_deg(blade.angle_to(previous)))
  previous=blade
 if p.ap.current_animation=="Run":
  for i in 2:
   var near=Geometry3D.get_closest_point_to_segment(row[i],s.gp(sk,"Hips").origin,s.gp(sk,"Chest").origin)
   min_gap=minf(min_gap,near.distance_to(row[i]))
func compare(clips):
 var diff=100.
 for a in 3:
  for b in a:
   var peak_diff=0.
   for i in mini(clips[a].size(),clips[b].size()):
    for j in 5:peak_diff=maxf(peak_diff,clips[a][i][j].distance_to(clips[b][i][j]))
   diff=minf(diff,peak_diff)
 return diff
func go():
 var scene=load("res://world/Mountain.tscn").instantiate()
 root.add_child(scene)
 p=scene.get_node("Climber")
 sk=p.model.get_node("Char/Skeleton3D")
 p.override_input=true
 p.weapon_taken=true
 p.choose_hand("--left" in OS.get_cmdline_user_args())
 sk.skeleton_updated.connect(capture)
 for armed_now in [false,true]:
  armed=armed_now
  var runs=[]
  var jumps=[]
  for i in 3:
   p.reset(true)
   p.stamina=100.
   p.equip_weapon(armed)
   p.position=Vector3(0,.01,37)
   p.drive=Vector3.ZERO
   p.fast=false
   key(KEY_1+i)
   key(KEY_4+i)
   await frames(25)
   p.drive=Vector3.FORWARD
   p.fast=true
   await frames(128)
   previous=null
   current=[]
   sample=true
   await frames(36)
   runs.append(current)
   current=[]
   key(KEY_SPACE)
   await frames(17)
   check(p.in_jump and p.fast_jump and p.styles.airborne_id==i,"fast jump "+str(i))
   await frames(13)
   jumps.append(current)
   sample=false
   await frames(37)
   check(p.is_on_floor() and p.ap.current_animation=="Run","return to run")
  check(compare(runs)>.044,"run variation "+str(compare(runs)))
  check(compare(jumps)>.1,"jump variation "+str(compare(jumps)))
 check(grip_error<.001,"grip "+str(grip_error))
 check(min_gap>.225,"wrist distance to torso axis "+str(min_gap))
 check(peak<8.,"peak blade turn per running frame "+str(peak))
 print("FAILURES ",failures)
 quit(failures)
