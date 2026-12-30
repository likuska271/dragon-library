extends SceneTree
var p
var world
var failed=0
var sk
var stats={}
var grip_error=0.
func _initialize():call_deferred("go")
func frames(n):
 for i in n:await physics_frame
func check(cond,label):
 if not cond:failed+=1
 print("OK " if cond else "FAIL ",label)
func key(code):
 var k=InputEventKey.new()
 k.physical_keycode=code
 k.pressed=true
 p._unhandled_input(k)
func monitor():
 if not p.held_weapon.visible:return
 var name=p.attack_name if p.attack_t>0 else str(p.ap.current_animation)
 var h=p.SWORD.gp(sk,"Hand.L" if p.left_handed else "Hand.R")
 var grip=h*(p.Mirror.mount(sk,p.weapon_profile).origin if p.left_handed else Vector3(0,.098,-.039))
 var ground=sk.to_global(grip).y-p.position.y
 var chest=p.SWORD.gp(sk,"Chest").origin
 var hips=p.SWORD.gp(sk,"Hips").origin
 var clearance=grip.distance_to(Geometry3D.get_closest_point_to_segment(grip,hips,chest))
 var a=stats.get(name,[0,100.,100.,100.])
 a[0]+=1
 a[1]=min(a[1],ground)
 a[2]=min(a[2],clearance)
 a[3]=min(a[3],p.balance.last_tip.y)
 stats[name]=a
 grip_error=max(grip_error,sk.to_local(p.held_weapon.global_position).distance_to(grip))
func go():
 seed(42)
 world=load("res://world/Mountain.tscn").instantiate()
 root.add_child(world)
 p=world.get_node("Climber")
 sk=p.model.get_node("Char/Skeleton3D")
 p.override_input=true
 p.choose_hand("--left" in OS.get_cmdline_user_args())
 await frames(10)
 sk.skeleton_updated.connect(monitor)
 key(KEY_E)
 await frames(105)
 check(p.weapon_equipped,"pickup")
 key(KEY_B)
 await frames(92)
 check(p.bag_ground and p.ground_weapon.visible and not p.held_weapon.visible,"bag")
 var button=InputEventMouseButton.new()
 button.pressed=true
 button.button_index=MOUSE_BUTTON_RIGHT
 var original=p.left_handed
 world.bag_ui.equip_icon.gui_input.emit(button)
 await frames(2)
 check(original!=p.left_handed and world.bag_ui.portrait.flip_h==p.left_handed and p.ground_weapon.position.x*p.hand_sign()<0.,"swap in bag")
 world.bag_ui.drop_hand(world.bag_ui.hero_panel.global_position+Vector2(161 if original else 19,210))
 check(original==p.left_handed,"drag to other side")
 p.equip_weapon(false)
 check(not p.ground_weapon.visible and world.bag_ui.icons[2].visible,"remove")
 p.set_trousers(false)
 check(not sk.get_node("Outfit").visible and world.bag_ui.icons[3].visible,"pants")
 p.set_trousers(true)
 p.equip_weapon(true)
 check(p.ground_weapon.visible and not p.held_weapon.visible,"replace")
 key(KEY_B)
 key(KEY_SPACE)
 await frames(24)
 check(p.bag_closing and p.held_weapon.visible and not p.in_jump,"reach")
 await frames(83)
 check(not p.busy() and not p.in_jump,"up")
 key(KEY_B)
 await frames(6)
 key(KEY_B)
 key(KEY_SPACE)
 await frames(202)
 check(not p.busy() and not p.in_jump,"quick exit")
 var seen={}
 for j in 15:
  p.try_attack()
  seen[p.attack_name]=true
  for i in 78:
   if j<5:p.drive=Vector3.RIGHT.rotated(Vector3.UP,(i+j*78)*.034)
   await physics_frame
  p.drive=Vector3.ZERO
 check(seen.size()==3,str(seen))
 p.equip_weapon(false)
 seen.clear()
 for j in 8:
  p.try_attack()
  seen[p.attack_name]=true
  await frames(36)
 check(seen.size()==2,str(seen))
 p.equip_weapon(true)
 p.reset(true)
 p.position=Vector3(0,.08,36)
 await frames(10)
 p.drive=Vector3.FORWARD
 p.fast=true
 await frames(100)
 key(KEY_SPACE)
 await frames(17)
 check(p.fast_jump and p.velocity.slide(Vector3.UP).length()>6.,"fast leap")
 await frames(33)
 check(not p.in_jump and p.ap.current_animation=="Run","running")
 p.fast=false
 await frames(20)
 p.force_duck=true
 await frames(16)
 check(p.sliding,"coast slide")
 p.force_duck=false
 await frames(70)
 p.drive=Vector3.ZERO
 p.position=Vector3(0,.065,23)
 await frames(35)
 p.drive=Vector3.RIGHT
 p.fast=true
 p.yaw=-PI/2
 for i in 240:
  if p.position.x>11:break
  await physics_frame
 print("branch ",p.position)
 key(KEY_E)
 check(world.yard.open,"open")
 for i in 100:
  if p.position.x>16.5:break
  await physics_frame
 p.fast=false
 p.drive=Vector3.ZERO
 await frames(90)
 check(p.hp<100,"boar shove "+str(p.position))
 var b=world.yard.beasts[0]
 p.pitch=-.47 # Aim at shoulder height for a boar.
 for j in 2:
  for i in 90:
   var delta=(b.position-p.position).slide(Vector3.UP)
   p.yaw=atan2(-delta.x,-delta.z)
   p.drive=delta.normalized() if delta.length()>1.42 else Vector3.ZERO
   if delta.length()<1.6 and not p.busy():break
   await physics_frame
  print("strike ",p.position,b.position,p.hp,p.stamina)
  p.drive=Vector3.ZERO
  p.try_attack()
  await frames(78)
 check(b.hp<90,"fight "+str(b.hp))
 p.fast=true
 p.drive=Vector3.LEFT
 for i in 210:
  p.drive=(Vector3(10,0,23)-p.position).slide(Vector3.UP).normalized()
  if p.position.x<12.15:break
  await physics_frame
 key(KEY_E)
 check(not world.yard.open and p.position.x<13,"escape "+str(p.position))
 p.drive=Vector3.ZERO
 p.fast=false
 var test=world.yard.beasts[2]
 test.position=Vector3(16,.05,23)
 test.rotation.y=-PI/2
 test.speed=8.
 test.enter("charge")
 await frames(65)
 check(not p.ray(Vector3(12,1,23),Vector3(14,1,23)).is_empty(),"solid gate")
 check(test.position.x>13.4,"closed gate "+str(test.position))
 p.reset(true)
 p.position=Vector3(0,.1,33)
 p.drive=Vector3.FORWARD
 p.fast=true
 await frames(30)
 key(KEY_SPACE)
 await frames(21)
 check(p.in_jump and not p.fast_jump,"jog jump")
 await frames(19)
 check(p.land>0 and p.velocity.slide(Vector3.UP).length()<.1,"landing pause")
 await frames(48)
 check(p.ap.current_animation=="Run" and p.velocity.length()>4.,"restart")
 p.fast=false
 p.drive=Vector3.ZERO
 await frames(8)
 check(p.braking>0,"braking")
 await frames(52)
 p.drop_food("apple")
 key(KEY_E)
 await frames(42)
 check(p.ap.current_animation=="Pickup","food reach")
 await frames(78)
 check(world.dropped.is_empty(),"food collected")
 check(grip_error<.001,"grip alignment")
 print(stats)
 print("grip error ",grip_error)
 print("FAILURES ",failed)
 quit(failed)
