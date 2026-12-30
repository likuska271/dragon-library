extends SceneTree
# v72: сбуленная кора энтов/деревьев, плавный энт, волосы меньше,
# топик девочки, мёртвый кабан (ноги/морда к земле), лут на E,
# труп кабана режется с кровью.
var failures:int=0
var cam:Camera3D
func check(cond:bool,label:String)->void:
 print("OK " if cond else "FAIL ",label)
 if not cond:failures+=1
func shot(name:String)->void:
 for i in 3:await physics_frame
 await RenderingServer.frame_post_draw
 await RenderingServer.frame_post_draw
 DirAccess.make_dir_recursive_absolute("/tmp/v72")
 root.get_texture().get_image().save_png("/tmp/v72/"+name+".png")
 print("shot ",name)
func _initialize()->void:call_deferred("go")
func go()->void:
 var world=load("res://world/Mountain.tscn").instantiate()
 root.add_child(world)
 for i in 20:await physics_frame
 var ed=world.get_node_or_null("EditorUI")
 if ed:
  ed.state.gender=1
  ed.apply_all()
  ed.close_editor()
 for ch in world.get_children():
  if ch is CanvasLayer:ch.visible=false
 world.cycle.speed=0.0; world.cycle.elapsed=0.0; world.cycle.apply()
 var p=world.get_node("Climber")
 p.override_input=true
 check(world.forest.tree_count>=70,"trees placed %d"%world.forest.tree_count)
 check(world.forest.leaf_cluster_count>3000,"leaf clusters %d"%world.forest.leaf_cluster_count)
 var AncientOak=load("res://world/forest/AncientOak.gd")
 check(AncientOak.baked_mesh("tree0")!=null,"baked tree bark mesh")
 check(AncientOak.baked_mesh("ent0_body")!=null,"baked ent body mesh")
 var gy:float=world.forest.ground_h(0.0,12.0)
 p.global_position=Vector3(0,gy+0.1,12)
 p.model.rotation.y=0.0
 p.velocity=Vector3.ZERO
 cam=Camera3D.new(); cam.fov=40.0; cam.far=300.0; root.add_child(cam); cam.current=true
 for i in 30:await physics_frame
 var c:Vector3=p.global_position+Vector3(0,1.45,0)
 cam.global_position=c+Vector3(0,0.15,2.2); cam.look_at(c)
 await shot("v72-girl-front")
 cam.global_position=c+Vector3(2.2,0.15,0); cam.look_at(c)
 await shot("v72-girl-side")
 cam.global_position=c+Vector3(0,0.15,-2.2); cam.look_at(c)
 await shot("v72-girl-back")
 cam.global_position=c+Vector3(0.9,0.35,1.5); cam.look_at(c+Vector3(0,0.25,0))
 await shot("v72-girl-head")
 if ed:
  ed.state.gender=0
  ed.apply_all()
  ed.close_editor()
  for i in 20:await physics_frame
  cam.global_position=c+Vector3(0.9,0.35,1.5); cam.look_at(c+Vector3(0,0.25,0))
  await shot("v72-boy-head")
  ed.state.gender=1
  ed.apply_all()
  ed.close_editor()
 # энт: плавность подъёма рук
 var ent=null
 for f in world.forest.foes:
  if f.get("variant")!=null and f.has_method("awaken"):ent=f;break
 check(ent!=null and ent.use_baked,"ent uses baked bark")
 if ent:
  ent.awaken()
  var prev:float=ent.arms[0][0].rotation.z
  var max_step:=0.0
  var prev_t:=Time.get_ticks_msec()
  for i in 90:
   await physics_frame
   var cur:float=ent.arms[0][0].rotation.z
   var now_t:=Time.get_ticks_msec()
   var dtf:=maxf(0.001,float(now_t-prev_t)/1000.0)
   max_step=maxf(max_step,absf(cur-prev)/dtf); prev=cur; prev_t=now_t
  print("ent arm max angular velocity rad/s ",max_step)
  check(max_step<2.6,"ent arm raise smooth, max %.2f rad/s"%max_step)
  check(ent.raise>0.99,"ent fully raised")
  var ec:Vector3=ent.global_position+Vector3(0,2.2,0)
  cam.global_position=ec+Vector3(4.5,1.2,6.5); cam.look_at(ec)
  await shot("v72-ent")
  cam.global_position=ec+Vector3(2.6,0.7,4.6); cam.look_at(ec+Vector3(0,0.5,0))
  await shot("v72-ent-close")
  cam.global_position=ec+Vector3(-3.4,-0.9,3.4); cam.look_at(ent.global_position+Vector3(0,0.7,0))
  await shot("v72-ent-legs")
 # дерево крупно: ствол, корни, сук
 var tx:float=world.forest.path_x(8.5)-5.4
 var ty:float=world.forest.ground_h(tx,8.5)
 cam.global_position=Vector3(tx+4.5,ty+4.2,8.5+6.0)
 cam.look_at(Vector3(tx,ty+3.6,8.5))
 await shot("v72-tree")
 cam.global_position=Vector3(tx+2.6,ty+1.7,8.5+3.4)
 cam.look_at(Vector3(tx,ty+1.1,8.5))
 await shot("v72-tree-roots")
 cam.global_position=Vector3(tx+3.2,ty+6.4,8.5+4.2)
 cam.look_at(Vector3(tx,ty+5.6,8.5))
 await shot("v72-tree-branch")
 # мёртвый кабан: ноги и морда к земле, не табуретка
 var boar=null
 for f in world.forest.foes:
  if f.get("blood_kind")=="red":boar=f;break
 check(boar!=null,"boar found")
 if boar:
  var bx:=3.0; var bz:=16.0
  boar.global_position=Vector3(bx,world.forest.ground_h(bx,bz)+0.15,bz)
  boar.rotation.y=0.6
  boar.home=boar.global_position
  boar.hurt(999)
  for i in 70:await physics_frame
  check(boar.hp<=0,"boar dead")
  var bc:Vector3=boar.global_position+Vector3(0,0.45,0)
  cam.global_position=bc+Vector3(2.4,1.1,2.8); cam.look_at(bc)
  await shot("v72-boar-dead")
  cam.global_position=bc+Vector3(-2.8,0.7,1.6); cam.look_at(bc)
  await shot("v72-boar-dead-side")
  cam.global_position=bc+Vector3(0.4,3.4,0.9); cam.look_at(bc)
  await shot("v72-boar-dead-top")
  # труп режется: кровь и шрам
  p.weapon_equipped=true
  p.global_position=boar.global_position+Vector3(1.2,0.6,0)
  var blood_before:int=0
  for ch in world.get_children():
   if ch.name.begins_with("Blood"):blood_before+=1
  p.melee.begin()
  var a:Vector3=boar.global_position+Vector3(-0.2,1.15,-0.7)
  var b:Vector3=boar.global_position+Vector3(0.5,0.25,0.7)
  p.melee.contact(p,a,b,0.05,true)
  for i in 6:await physics_frame
  var blood_after:int=0
  for ch in world.get_children():
   if ch.name.begins_with("Blood"):blood_after+=1
  check(blood_after>blood_before,"corpse cut bleeds (%d->%d)"%[blood_before,blood_after])
  cam.global_position=bc+Vector3(2.0,1.0,2.4); cam.look_at(bc)
  await shot("v72-boar-cut")
  # лут на E: +2 бивня, туша исчезает
  var tusks_before:int=world.bag_ui.amount[4]
  p.global_position=boar.global_position+Vector3(1.5,0.15,0)
  p.velocity=Vector3.ZERO
  for i in 180:
   await physics_frame
   if p.is_on_floor():break
  print("loot: on_floor ",p.is_on_floor()," busy ",p.busy()," dist ",p.position.distance_to(boar.position))
  p.try_pickup()
  check(p.pickup_food.get("id","")=="corpse","E targets corpse")
  for i in 220:await physics_frame
  check(world.bag_ui.amount[4]==tusks_before+2,"loot +2 tusks (%d->%d)"%[tusks_before,world.bag_ui.amount[4]])
  check(not is_instance_valid(boar),"corpse removed after loot")
 print("FAILURES ",failures)
 quit(failures)
