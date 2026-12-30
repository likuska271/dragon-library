extends SceneTree
# v70: рыло кабана не заходит в камень; деревья/камни не скорлупки
# (winding по Godot); планета чёткая; AO тени за ногами в боевой
# стойке, мягкие; бег прежний без Sprint. Коллайдер камня —
# выпуклая оболочка его меша (раньше сфера внутри меша, рыло уходило
# внутрь на ~0.5 м), плюс отскок назад при ударе. Проверяем чарж в
# камень с двух сторон и замеряем зазор рыло->поверхность камня лучом.
var failures:int=0
func check(cond:bool,label:String)->void:
 print("OK " if cond else "FAIL ",label)
 if not cond:failures+=1
func shot(name:String)->void:
 await RenderingServer.frame_post_draw
 await RenderingServer.frame_post_draw
 DirAccess.make_dir_recursive_absolute("/tmp/v70")
 root.get_texture().get_image().save_png("/tmp/v70/"+name+".png")
 print("shot ",name)
func _initialize()->void:call_deferred("go")
var world:Node
var p:Node3D
var boar:Node3D
var cam:Camera3D
func crash_from(rp:Vector3,from_dir:Vector3,label:String)->void:
 # кабан с from_dir от камня, герой за камнем на той же прямой
 var bp:Vector3=rp+from_dir*4.6
 boar.global_position=Vector3(bp.x,world.forest.ground_h(bp.x,bp.z)+0.15,bp.z)
 boar.rotation.y=atan2(-from_dir.x,-from_dir.z) # мордой к камню
 boar.home=boar.global_position
 boar.speed=0.0; boar.hp=90; boar.set_stars_visible(false)
 var hp_pos:Vector3=rp-from_dir*3.4
 p.global_position=Vector3(hp_pos.x,world.forest.ground_h(hp_pos.x,hp_pos.z)+0.1,hp_pos.z)
 p.hp=100.0; p.hit_cd=0.0
 boar.enter("wind")
 var dazed:=false
 for i in 300:
  await physics_frame
  if boar.state=="dazed":dazed=true;break
 check(dazed,label+": boar dazed on rock")
 check(boar.stars[0].visible,label+": stars visible")
 for i in 8:await physics_frame # осел после отскока
 # зазор: луч от центра кабана на высоте рыла по направлению чаржа;
 # поверхность камня должна быть не ближе кончика рыла (~1.10 м)
 var dir:Vector3=boar.charge_dir
 var origin:Vector3=boar.global_position+Vector3.UP*0.62
 var query:=PhysicsRayQueryParameters3D.create(origin,origin+dir*5.0)
 query.exclude=[boar.get_rid()]
 var hit:Dictionary=world.get_world_3d().direct_space_state.intersect_ray(query)
 check(not hit.is_empty(),label+": ray hits rock")
 if not hit.is_empty():
  var surf:float=(hit.position-origin).dot(dir)
  var snout_tip:=1.10
  print(label," surface at %.3f snout tip %.3f gap %.3f collider %s"%[surf,snout_tip,surf-snout_tip,hit.collider.name])
  check(surf>=snout_tip-0.02,label+": snout not inside rock, gap %.3f"%(surf-snout_tip))
  check(surf<snout_tip+0.55,label+": snout close to rock (really crashed), gap %.3f"%(surf-snout_tip))
func go()->void:
 Engine.time_scale=4.0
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
 var glade:Node3D=world.forest.get_node("WildflowerGlade")
 # коллайдеры камней — по мешу, габариты совпадают с видимыми
 for i in 3:
  var rock:Node3D=glade.get_node("BoarRock%d"%(i+1))
  var rbody:Node3D=glade.get_node("BoarRockBody%d"%(i+1))
  var shape:Shape3D=rbody.get_child(0).shape
  check(shape is ConvexPolygonShape3D,"rock%d collider is convex mesh hull"%(i+1))
  if shape is ConvexPolygonShape3D:
   var pts:PackedVector3Array=shape.points
   var lo:=Vector3.INF; var hi:=-Vector3.INF
   for v in pts:
    var w:Vector3=rbody.global_transform*v
    lo=lo.min(w); hi=hi.max(w)
   var mlo:=Vector3.INF; var mhi:=-Vector3.INF
   for v in rock.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
    var w:Vector3=rock.global_transform*v
    mlo=mlo.min(w); mhi=mhi.max(w)
   print("rock",i+1," hull ",lo,"..",hi," mesh ",mlo,"..",mhi)
   check(lo.distance_to(mlo)<0.06 and hi.distance_to(mhi)<0.06,
    "rock%d collider matches visible mesh"%(i+1))
 # winding: у закрытого меша камня RH-нормаль грани должна смотреть
 # внутрь (Godot front = CW снаружи), иначе передняя сторона отсекается
 var AncientOak=preload("res://world/forest/AncientOak.gd")
 for mesh in [AncientOak.mossy_rock_mesh(7,2)]:
  var verts:PackedVector3Array=mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
  var inward:=0; var total:=0
  for i in range(0,verts.size(),3):
   var a:Vector3=verts[i]; var b:Vector3=verts[i+1]; var c:Vector3=verts[i+2]
   var n:Vector3=(b-a).cross(c-a)
   if n.length()<0.000001:continue
   total+=1
   if n.dot((a+b+c)/3.0)<0:inward+=1
  print("ROCK winding inward ",inward,"/",total)
  check(inward==total,"rock winding Godot-front, not shell")
 # ствол-труба: то же для organic_tube (деревья, энт)
 var tst:=SurfaceTool.new(); tst.begin(Mesh.PRIMITIVE_TRIANGLES)
 AncientOak.organic_tube(tst,[Vector3.ZERO,Vector3(0,2,0),Vector3(0.3,4,0)],
  func(u:float)->float:return lerpf(0.6,0.3,u),12,8,0.1,5.0,2.0,3.0,7,0.05)
 var tmesh:ArrayMesh=tst.commit()
 var tverts:PackedVector3Array=tmesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
 var tin:=0; var ttot:=0
 for i in range(0,tverts.size(),3):
  var a:Vector3=tverts[i]; var b:Vector3=tverts[i+1]; var c:Vector3=tverts[i+2]
  var n:Vector3=(b-a).cross(c-a)
  var cen:Vector3=(a+b+c)/3.0
  var radial:=Vector3(cen.x,0,cen.z)
  if n.length()<0.000001 or radial.length()<0.05:continue
  ttot+=1
  if n.dot(radial)<0:tin+=1
 print("TUBE winding inward ",tin,"/",ttot)
 check(tin==ttot,"trunk tube winding Godot-front, not shell")
 for f in world.forest.foes:
  if f.get("blood_kind")=="red":boar=f;break
 check(boar!=null,"boar found")
 for f in world.forest.foes:
  if f!=boar and f.get("blood_kind")=="red":
   f.global_position=Vector3(40,world.forest.ground_h(40,10)+0.2,10)
 var rock1:Node3D=glade.get_node("BoarRock1")
 var rp:Vector3=rock1.global_position
 # 1) чарж с запада, как в v68/v69 (там рыло тонуло в клине камня)
 await crash_from(rp,Vector3(-1,0,0),"west")
 cam.fov=42.0
 cam.global_position=boar.global_position+Vector3(0.7,1.35,4.3)
 cam.look_at(boar.global_position+Vector3(0.9,0.65,0))
 for i in 4:await physics_frame
 await shot("boar-west")
 # 2) чарж с юга в тот же камень
 await crash_from(rp,Vector3(0,0,1),"south")
 cam.global_position=boar.global_position+Vector3(4.3,1.35,-0.7)
 cam.look_at(boar.global_position+Vector3(0,0.65,-0.9))
 for i in 4:await physics_frame
 await shot("boar-south")
 # бег прежний: Sprint_loop убран, Run не 0.7333 из sprint.json
 check(not FileAccess.file_exists("res://player/animation/sprint.json"),"sprint.json removed")
 var run_len:float=p.ap.get_animation("Run").length
 print("RUN length ",run_len," RunBurst ",p.ap.get_animation("RunBurst").length)
 check(absf(run_len-0.7333)>0.05,"previous run restored, length %.3f"%run_len)
 var sy:float=world.forest.ground_h(world.forest.path_x(10.0),10.0)
 p.global_position=Vector3(world.forest.path_x(10.0),sy+0.05,10.0)
 p.model.rotation.y=PI
 cam.fov=40.0
 cam.global_position=p.global_position+Vector3(3.4,1.3,0.4)
 cam.look_at(p.global_position+Vector3(0,0.9,0))
 p.set_physics_process(false)
 p.ap.play("Run"); p.ap.seek(run_len*0.25,true); p.ap.pause()
 for i in 3:await physics_frame
 await shot("run")
 p.ap.play("Idle"); p.set_physics_process(true)
 # 3) полянка шире
 cam.fov=55.0
 cam.global_position=glade.global_position+Vector3(-9,6.5,11)
 cam.look_at(glade.global_position+Vector3(1,0.5,0))
 for i in 4:await physics_frame
 await shot("glade")
 # 4) камень крупно
 cam.fov=42.0
 cam.global_position=rp+Vector3(3.4,2.2,4.2)
 cam.look_at(rp+Vector3(0,0.2,0))
 for i in 4:await physics_frame
 await shot("rock")
 # ствол крупно: не скорлупка, передняя сторона видна
 var tx:float=world.forest.path_x(6.0)+4.5
 cam.fov=42.0
 cam.global_position=Vector3(tx-3.0,world.forest.ground_h(tx,6.0)+1.5,9.2)
 cam.look_at(Vector3(tx,world.forest.ground_h(tx,6.0)+2.0,6.0))
 for i in 6:await physics_frame
 await shot("trunk")
 # планета: картинка чёткая под чёткий контур (до затмения)
 var cyc:Node=world.cycle
 cyc.elapsed=(deg_to_rad(62.0)-cyc.THETA0)/TAU*cyc.PERIOD; cyc.apply()
 print("PLANET el %.1f sep %.1f alpha %.2f"%[cyc.planet_el_deg,cyc.planet_sep_deg,cyc.planet_alpha_factor])
 check(cyc.planet_alpha_factor>0.95,"planet up for shot")
 cam.fov=36.0
 cam.global_position=Vector3(world.forest.path_x(10.0),world.forest.ground_h(world.forest.path_x(10.0),10.0)+2.0,10.0)
 cam.look_at(cam.global_position+cyc.planet_dir*50.0)
 for i in 10:await physics_frame
 await shot("planet")
 cyc.elapsed=0.0; cyc.apply()
 # AO в боевой стойке: ноги раздвинуты guard-ом, тени за ногами
 var gy2:float=world.forest.ground_h(world.forest.path_x(12.0),12.0)
 p.global_position=Vector3(world.forest.path_x(12.0),gy2+0.05,12.0)
 p.model.rotation.y=PI
 for i in 90:
  p.aiming=true; p.guard_time=2.0
  await physics_frame
 var sk:Node3D=p.model.get_node("Char/Skeleton3D")
 for entry in p.foot_ao:
  var mi:Node3D=entry[0]
  var bi:int=sk.find_bone("Foot."+entry[1])
  var ti:int=sk.find_bone("Toe."+entry[1])
  var fp:Vector3=(sk.global_transform*sk.get_bone_global_pose(bi)).origin
  var tp:Vector3=(sk.global_transform*sk.get_bone_global_pose(ti)).origin
  var center:Vector3=fp+(tp-fp)*0.45
  var d:float=Vector2(mi.global_position.x-center.x,mi.global_position.z-center.z).length()
  print("AO ",entry[1]," foot ",fp," toe ",tp," ao ",mi.global_position," dist %.3f strength %.2f"%[d,entry[2].get_shader_parameter("strength")])
  check(d<0.14,"AO shadow follows foot "+entry[1]+" in guard stance, dist %.3f"%d)
  check(float(entry[2].get_shader_parameter("strength"))<=0.44,"AO soft/transparent "+entry[1])
 cam.fov=40.0
 cam.global_position=p.global_position+Vector3(1.6,2.2,-3.2)
 cam.look_at(p.global_position+Vector3(0,0.35,0))
 for i in 4:
  p.aiming=true; p.guard_time=2.0
  await physics_frame
 await shot("guard-ao")
 p.aiming=false; p.guard_time=0.0
 print("FAILURES ",failures)
 quit(failures)
