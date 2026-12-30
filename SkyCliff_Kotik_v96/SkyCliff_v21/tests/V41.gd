extends SceneTree
var fails=0
func check(c,m):
 print(("OK " if c else "FAIL ")+m)
 if not c:fails+=1
func _initialize():call_deferred("go")
func go():
 var world=load("res://world/Mountain.tscn").instantiate();root.add_child(world)
 for i in 60:await physics_frame
 world.get_node("EditorUI").close_editor()
 check(world.get_node_or_null("EnvironmentDecor")==null,"old v19 forest removed")
 check(world.wilds.built,"claude wilds built")
 check(world.wilds.foes.size()==15,"9 skeletons + 6 ents, got "+str(world.wilds.foes.size()))
 check(world.wilds.potions.size()==3,"3 cave potions")
 var swords=0
 for nm in ["WorldWeapon","WorldWeapon2","WorldWeapon3"]:
  if world.get_node_or_null(nm):swords+=1
 check(swords==3,"three swords kept")
 world.go_wild()
 for i in 10:await physics_frame
 var p=world.get_node("Climber")
 check(p.global_position.z>44,"U entry into forest z="+str(p.global_position.z))
 var foe=world.wilds.foes[0]; var hp0=foe.hp
 foe.hurt(10)
 check(foe.hp==hp0-10,"skeleton hurt works")
 print("V41 FAILED=",fails)
 quit(fails)
