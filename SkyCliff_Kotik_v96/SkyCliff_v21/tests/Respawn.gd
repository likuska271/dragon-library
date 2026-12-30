extends SceneTree
var failures=0
func check(cond,label):
 print("OK " if cond else "FAIL ",label)
 if not cond:failures+=1
func _initialize():call_deferred("go")
func go():
 var scene=load("res://world/Mountain.tscn").instantiate()
 root.add_child(scene)
 var p=scene.get_node("Climber")
 p.override_input=true
 var yard=scene.yard
 await physics_frame
 var initial=yard.beasts.duplicate()
 for b in initial:
  b.hurt(999)
  b.hurt(999)
 check(yard.respawns.size()==3,"one timer per defeat")
 p.position=initial[0].position+Vector3.RIGHT
 yard.take_tusks(initial[0])
 check(yard.beasts.size()==2,"loot before respawn")
 yard.tick_respawns(119.95)
 check(yard.beasts.size()==2,"no early respawn")
 yard.tick_respawns(.05)
 check(yard.beasts.size()==5 and yard.respawns.is_empty(),"three new boars, two old corpses")
 var alive=0
 for b in yard.beasts:
  if b.hp<=0:continue
  alive+=1
  check(b.hp==90 and b.position.distance_to(p.position)>=3. and b.state=="graze","safe spawn with full HP")
 check(alive==3,"three active")
 p.position=initial[1].position+Vector3.RIGHT
 yard.take_tusks(initial[1])
 yard.tick_respawns(125.)
 check(yard.beasts.size()==4 and yard.respawns.is_empty(),"old loot does not duplicate spawn")
 print("FAILURES ",failures)
 quit(failures)
