extends SceneTree
var failures=0
func _initialize():call_deferred("test")
func frames(n):
 for i in n:await physics_frame
func test():
 var world=load("res://world/Mountain.tscn").instantiate()
 root.add_child(world)
 var p=world.get_node("Climber")
 p.override_input=true
 p.weapon_taken=true
 for armed in [true,false]:
  for miss in [false,true]:
   p.reset(true)
   p.equip_weapon(armed)
   p.stamina=100.
   p.position=world.DUMMY_POS+Vector3(1.33 if armed else .95,.02,0)
   p.yaw=-PI*.5 if miss else PI*.5
   p.model.rotation.y=PI*.5 if miss else -PI*.5
   p.pitch=-.1
   await frames(26)
   var n=cuts(world.dummy_swing)
   var before=world.recoil_at
   p.try_attack()
   p.attack_name="SwordAttackRight" if armed else "PunchR"
   await frames(66)
   var hit=world.recoil_at>before
   print("armed ",armed," miss ",miss," hit ",hit)
   if cuts(world.dummy_swing)-n!=(1 if armed and hit else 0):failures+=1
   if hit==miss:failures+=1
 print("FAILURES ",failures)
 quit(failures)

func cuts(node):
 var n=node.get_meta("cut_count",0)
 for c in node.get_children():n+=cuts(c)
 return n
