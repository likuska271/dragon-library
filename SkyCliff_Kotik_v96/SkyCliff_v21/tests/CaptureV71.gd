extends SceneTree
# v71: предметы не проваливаются под землю. Причины были: drop_food
# доверял y вызывающего (ноги героя в метре от предмета, центр кольца
# чита), scatter/swords/dummy стояли по аналитической ground_h, которая
# между узлами сетки террейна (1.667 м) уходит под видимый меш, низ
# камушка был ниже поверхности. Теперь всё ставится по точной
# поверхности меша (surface_h) с наклоном по склону + луч на мостик/камень.
var failures:int=0
func check(cond:bool,label:String)->void:
 print("OK " if cond else "FAIL ",label)
 if not cond:failures+=1
func shot(name:String)->void:
 await RenderingServer.frame_post_draw
 await RenderingServer.frame_post_draw
 DirAccess.make_dir_recursive_absolute("/tmp/v71")
 root.get_texture().get_image().save_png("/tmp/v71/"+name+".png")
 print("shot ",name)
func _initialize()->void:call_deferred("go")
var world:Node
var p:Node3D
var cam:Camera3D
func clearance(node:Node3D)->float:
 # расстояние центра предмета от поверхности меша вдоль нормали
 var pos:Vector3=node.global_position
 var surf:=Vector3(pos.x,world.forest.surface_h(pos.x,pos.z),pos.z)
 return (pos-surf).dot(world.forest.surface_normal(pos.x,pos.z))
func go()->void:
 world=load("res://world/Mountain.tscn").instantiate()
 root.add_child(world)
 p=world.get_node("Climber")
 p.override_input=true
 cam=Camera3D.new(); cam.far=300.0; root.add_child(cam); cam.current=true
 for i in 20:await physics_frame
 var ed:Node=world.get_node_or_null("EditorUI")
 if ed:ed.close_editor()
 for ch in world.get_children():
  if ch is CanvasLayer:ch.visible=false
 world.cycle.speed=0.0; world.cycle.elapsed=0.0; world.cycle.apply()
 # насколько аналитическая ground_h уходит под видимый меш
 var max_under:=0.0; var max_over:=0.0
 for ix in range(-40,41,2):
  for iz in range(-50,36,2):
   var d:float=world.forest.ground_h(float(ix),float(iz))-world.forest.surface_h(float(ix),float(iz))
   max_under=minf(max_under,d); max_over=maxf(max_over,d)
 print("ground_h vs mesh: under %.3f over %.3f"%[max_under,max_over])
 # все разбросанные камушки/палочки лежат на поверхности, не под ней
 var buried:=0; var floating:=0; var worst:=9.0
 for d in world.dropped:
  var c:=clearance(d.node)
  worst=minf(worst,c)
  if c<0.02:buried+=1
  if c>0.22:
   # мог лечь на камень/корень: проверяем опору лучом вниз
   var np:Vector3=d.node.global_position
   var q:=PhysicsRayQueryParameters3D.create(np+Vector3.UP*0.3,np+Vector3.DOWN*2.0,1)
   var hit:Dictionary=world.get_world_3d().direct_space_state.intersect_ray(q)
   var gap:=99.0
   if not hit.is_empty():gap=np.y-hit.position.y
   print("high item ",d.id," at ",np," terrain clearance %.3f support gap %.3f"%[c,gap])
   if gap>0.25:floating+=1
 print("scattered ",world.dropped.size()," buried ",buried," floating ",floating," worst clearance %.3f"%worst)
 check(world.dropped.size()>=40,"scattered items exist")
 check(buried==0,"no scattered item under ground")
 check(floating==0,"no scattered item floating")
 # мечи у спавна и манекен
 for nm in ["WorldWeapon","WorldWeapon2","WorldWeapon3"]:
  var sw:Node3D=world.get_node(nm)
  var c:=clearance(sw)
  print(nm," clearance %.3f"%c)
  check(c>0.0 and c<0.16,nm+" on ground, clearance %.3f"%c)
 var dummy_c:float=world.dummy_pos.y-world.forest.surface_h(world.dummy_pos.x,world.dummy_pos.z)
 check(absf(dummy_c)<0.02,"dummy on surface, dy %.3f"%dummy_c)
 # крутой чистый склон: максимальный градиент, где луч бьёт в террейн
 var best:=Vector3.ZERO; var best_g:=0.0
 for ix in range(-24,25):
  for iz in range(-34,28):
   var x:=float(ix); var z:=float(iz)
   if absf(x-world.forest.path_x(z))<3.0:continue
   var g:float=(world.forest.surface_h(x+1.0,z)-world.forest.surface_h(x-1.0,z))*0.5
   var gz:float=(world.forest.surface_h(x,z+1.0)-world.forest.surface_h(x,z-1.0))*0.5
   var grad:=sqrt(g*g+gz*gz)
   if grad<0.32 or grad>0.85 or grad<=best_g:continue
   var from:=Vector3(x,world.forest.surface_h(x,z)+2.0,z)
   var q:=PhysicsRayQueryParameters3D.create(from,from+Vector3.DOWN*4.0,1)
   var hit:Dictionary=world.get_world_3d().direct_space_state.intersect_ray(q)
   if hit.is_empty() or absf(hit.position.y-world.forest.surface_h(x,z))>0.05:continue
   best_g=grad; best=Vector3(x,world.forest.surface_h(x,z),z)
 print("slope point ",best," gradient %.2f"%best_g)
 check(best_g>0.32,"steep slope found for drop test")
 var up_dir:=Vector3(world.forest.surface_h(best.x+1.0,best.z)-world.forest.surface_h(best.x-1.0,best.z),0,
  world.forest.surface_h(best.x,best.z+1.0)-world.forest.surface_h(best.x,best.z-1.0)).normalized()
 var side:=Vector3(-up_dir.z,0,up_dir.x)
 # герой ниже по склону, бросает предметы вверх по склону из сумки:
 # y предмета = высота ног героя (как раньше) — раньше тонули
 var hero_at:=best-up_dir*1.6
 p.global_position=Vector3(hero_at.x,world.forest.surface_h(hero_at.x,hero_at.z)+0.05,hero_at.z)
 p.model.rotation.y=atan2(up_dir.x,up_dir.z)
 p.velocity=Vector3.ZERO
 for i in 6:await physics_frame
 var ids:=["apple","stick","stone","meat","tusk"]
 var dropped_nodes:Array=[]
 for i in ids.size():
  var at:Vector3=best+side*(float(i)-2.0)*0.55
  at.y=p.global_position.y # как drop из сумки: высота ног, не земли под предметом
  world.drop_food(ids[i],at)
  var node:Node3D=world.dropped[world.dropped.size()-1].node
  dropped_nodes.append(node)
  var c:=clearance(node)
  print("drop ",ids[i]," clearance %.3f"%c)
  check(c>0.02 and c<0.20,"dropped "+ids[i]+" on slope surface, clearance %.3f"%c)
 cam.fov=42.0
 cam.global_position=best-side*3.4+Vector3.UP*1.5
 cam.look_at(best+Vector3.UP*0.1)
 for i in 4:await physics_frame
 await shot("slope-items")
 # выброшенный меч вверх по склону
 p.weapon_taken=true; p.weapon_equipped=true; p.sync_weapon()
 p.drop_weapon()
 var wsw:Node3D=null
 for nm in ["WorldWeapon","WorldWeapon2","WorldWeapon3"]:
  var cand:Node3D=world.get_node(nm)
  if cand.visible and Vector2(cand.global_position.x-best.x,cand.global_position.z-best.z).length()<2.5:wsw=cand
 check(wsw!=null,"dropped sword near slope")
 if wsw:
  var c:=clearance(wsw)
  print("dropped sword clearance %.3f"%c)
  check(c>0.0 and c<0.16,"dropped sword on slope, clearance %.3f"%c)
 cam.global_position=best-side*3.2+Vector3.UP*1.7
 cam.look_at(best+Vector3.UP*0.05)
 for i in 4:await physics_frame
 await shot("slope-sword")
 # костёр на склоне: кольцо камней не тонет
 var fire_at:Vector3=best+side*2.2
 fire_at.y=p.global_position.y
 var fire:Node3D=world.build_campfire(fire_at,true)
 var fc:=clearance(fire)
 print("campfire clearance %.3f"%fc)
 check(fc>-0.01 and fc<0.08,"campfire on slope surface, clearance %.3f"%fc)
 cam.global_position=fire.global_position-side*3.0+Vector3.UP*1.6
 cam.look_at(fire.global_position+Vector3.UP*0.15)
 for i in 4:await physics_frame
 await shot("slope-campfire")
 # сумка на земле и меч рядом при открытой сумке, герой на склоне
 p.bag_open=true; p.bag_ground=true; p.sync_weapon(); p.transfer_weapon()
 for i in 6:await process_frame
 var bc:=clearance(world.bag3d)
 print("bag clearance %.3f pos "%bc,world.bag3d.global_position," hero ",p.global_position," ground ",p.bag_ground," open ",p.bag_open," visible ",world.bag3d.visible)
 check(world.bag3d.visible and bc>-0.01 and bc<0.10,"bag on slope surface, clearance %.3f"%bc)
 var gc:=clearance(p.ground_weapon)
 print("ground sword clearance %.3f"%gc)
 check(gc>0.0 and gc<0.16,"sword beside bag on slope, clearance %.3f"%gc)
 cam.global_position=p.global_position-side*3.4+Vector3.UP*1.8
 cam.look_at(p.global_position+Vector3.UP*0.5)
 for i in 4:await physics_frame
 await shot("slope-bag")
 p.bag_open=false; p.bag_ground=false; p.sync_weapon()
 # мечи и манекен у спавна широким кадром
 cam.fov=50.0
 var sp:=Vector3(3.97,world.forest.surface_h(3.97,14.2),14.2)
 cam.global_position=sp+Vector3(-3.6,2.0,4.6)
 cam.look_at(sp+Vector3(-0.6,0.4,-1.2))
 for i in 4:await physics_frame
 await shot("spawn-swords")
 # ущелье водопадов по референсу
 var gorge:Node3D=world.forest.get_node_or_null("WaterfallGorge")
 check(gorge!=null,"waterfall gorge built")
 var towers:=0; var falls:=0; var birds:=0
 for ch in gorge.get_children():
  if str(ch.name).contains("GorgeTower"):towers+=1
  if str(ch.name).contains("Waterfall") and ch.name!="WaterfallGorge":falls+=1
  if str(ch.name).contains("GorgeBird"):birds+=1
 print("gorge towers ",towers," waterfalls ",falls," birds ",birds)
 check(towers==3 and falls==2 and birds==6,"gorge towers/waterfalls/birds")
 check(gorge.get_node_or_null("GorgeGazebo")!=null,"gorge gazebo")
 # мост и лестницы проходимы: луч вниз находит настил/ступени
 for probe in [Vector3(-8.65,9.0,-32.0),Vector3(-3.35,9.0,-28.5),Vector3(-14.2,9.0,-35.0)]:
  var q:=PhysicsRayQueryParameters3D.create(probe,probe+Vector3.DOWN*12.0,1)
  var hit:Dictionary=world.get_world_3d().direct_space_state.intersect_ray(q)
  print("walk probe ",probe," hit ",hit.get("position",Vector3.ZERO))
  check(not hit.is_empty() and hit.position.y>2.6,"bridge/stairs walkable at "+str(probe))
 var stream_mi:MeshInstance3D=world.forest.get_node("Stream")
 check(stream_mi.material_override is ShaderMaterial,"stream water shader")
 cam.fov=52.0
 cam.global_position=Vector3(-8.6,8.6,-14.5)
 cam.look_at(Vector3(-9.6,3.6,-36.0))
 for i in 6:await physics_frame
 await shot("gorge-wide")
 cam.global_position=Vector3(-16.5,8.6,-23.5)
 cam.look_at(Vector3(-5.5,4.8,-33.5))
 for i in 4:await physics_frame
 await shot("gorge-bridge")
 cam.global_position=Vector3(1.8,4.0,-17.6)
 cam.look_at(Vector3(-4.4,3.4,-23.6))
 for i in 4:await physics_frame
 await shot("gorge-gazebo")
 cam.global_position=Vector3(-8.6,6.9,-30.8)
 cam.look_at(Vector3(-10.2,4.2,-38.0))
 for i in 4:await physics_frame
 await shot("gorge-waterfall")
 # вода крупно у пруда
 var pond_x:float=world.forest.stream_x(8.5)
 cam.fov=46.0
 cam.global_position=Vector3(pond_x+4.6,2.4,13.5)
 cam.look_at(Vector3(pond_x,0.1,7.5))
 for i in 8:await physics_frame
 await shot("water-pond")
 print("FAILURES ",failures)
 quit(failures)
