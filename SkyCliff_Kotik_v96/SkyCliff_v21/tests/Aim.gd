extends SceneTree
var failures=0
var p
var b
var sk
var height=0.
var closest=1.
var deviation=0.
func _initialize():call_deferred("go")
func check(cond,label):
 print("OK " if cond else "FAIL ",label)
 if not cond:failures+=1
func frames(n):
 for i in n:await physics_frame
func capture():
 if p.attack_t<=0.:return
 deviation=maxf(deviation,p.facing.angle_to(p.mouse_forward()))
 var offset=absf(p.attack_length-p.attack_t-(.57 if p.weapon_equipped else .23))
 if offset>=closest:return
 closest=offset
 if p.weapon_equipped:
  height=(p.held_weapon.global_transform*(Vector3.UP*p.weapon_profile.tip)).y
 else:
  var h=sk.get_bone_global_pose(sk.find_bone("Hand."+p.attack_name.right(1)))
  height=(sk.global_transform*h*Vector3(0,.12,0)).y
func trial(clip,angle,offset):
 p.position=Vector3(20,.04,24)
 b.position=p.position+offset
 b.rotation.y=0.
 p.stamina=100.
 p.pitch=angle
 p.yaw=0.
 p.velocity=Vector3.ZERO
 b.hp=90
 p.equip_weapon(clip.begins_with("Sword"))
 await frames(10)
 closest=1.
 deviation=0.
 var start=cuts(b)
 p.try_attack()
 p.attack_name=clip
 await frames(69)
 check(cuts(b)-start==(1 if p.weapon_equipped and b.hp<90 else 0),"scar "+clip)
 print(clip," pitch ",angle," height ",height," dmg ",90-b.hp," yaw error ",deviation)
 check(deviation<.002,"no turn to enemy")
 return 90-b.hp
func go():
 var scene=load("res://world/Mountain.tscn").instantiate()
 root.add_child(scene)
 p=scene.get_node("Climber")
 sk=p.model.get_node("Char/Skeleton3D")
 b=scene.yard.beasts[0]
 p.override_input=true
 p.weapon_taken=true
 p.choose_hand("--left" in OS.get_cmdline_user_args())
 sk.skeleton_updated.connect(capture)
 b.set_physics_process(false)
 p.position=Vector3(20,.04,24)
 b.position=Vector3(20,.04,22)
 b.rotation.y=0.
 await frames(20)
 p.drive=Vector3.FORWARD
 await frames(40)
 var distance=p.position.z-b.position.z
 check(distance>1.41 and distance<1.6,"snout contact "+str(distance))
 p.drive=Vector3.ZERO
 for clip in ["SwordAttack","SwordAttackLeft","SwordAttackRight","PunchL","PunchR"]:
  var armed=clip.begins_with("Sword")
  var target=Vector3(0.,0.,-1.52)
  var low=await trial(clip,-.47 if armed else -.75,target)
  var y=height
  var high=await trial(clip,.58,target)
  check(low==(34 if armed else 14) and high==0 and height>y+.42,"aim and damage "+clip)
 var missed=await trial("SwordAttack",-.31,Vector3(1.02,0,-1.69))
 check(missed==0,"off center miss")
 p.position=Vector3(12.37,.04,23)
 b.position=Vector3(13.97,.04,23)
 b.rotation.y=-PI/2.
 p.yaw=-PI*.5
 p.pitch=-.48
 p.model.rotation.y=-PI*.5
 await frames(8)
 p.try_attack()
 await frames(66)
 check(b.hp==90,"closed gate")
 for m in [b.body]+b.body.get_children():
  if m.has_meta("origins"):
   var c=m.get_meta("origins")[0]
   var local=Vector3(c.x,c.y,c.z)
   var before=m.to_global(local)
   b.position.z+=.45
   check(absf(m.to_global(local).z-before.z-.45)<.001 and m.get_aabb().grow(.001).has_point(local),"scar follows boar")
   b.position.z-=.45
 var gate=scene.yard.gate
 var scars=p.melee.scars
 scars.begin()
 var count=cuts(gate)
 scars.scenery(p,Vector3(12,1.11,24),Vector3(14,1.11,24))
 check(cuts(gate)==count,"gap")
 scars.scenery(p,Vector3(12,1.34,24),Vector3(14,1.34,24))
 check(cuts(gate)==count+1,"gate plank")
 for m in gate.get_children():
  if m.has_meta("origins"):
   var local=Vector3(m.get_meta("origins")[0].x,m.get_meta("origins")[0].y,m.get_meta("origins")[0].z)
   var before=m.to_global(local)
   gate.rotation.y+=.21
   check(before.distance_to(m.to_global(local))>.02 and m.get_aabb().grow(.001).has_point(local),"scar follows gate")
   gate.rotation.y-=.21
 b.hurt(999)
 await frames(2)
 check(b.muzzle.disabled and not b.get_node("Hull").disabled,"corpse")
 print("FAILURES ",failures)
 quit(failures)

func cuts(node):
 var n=node.get_meta("cut_count",0)
 for c in node.get_children():n+=cuts(c)
 return n
