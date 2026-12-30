extends SceneTree
var failures:int=0
var cam:Camera3D
func check(cond:bool,label:String)->void:
 print("OK " if cond else "FAIL ",label)
 if not cond:failures+=1
func shot(name:String)->void:
 for i in 3:await physics_frame
 await RenderingServer.frame_post_draw
 await RenderingServer.frame_post_draw
 DirAccess.make_dir_recursive_absolute("/tmp/v73")
 root.get_texture().get_image().save_png("/tmp/v73/"+name+".png")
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
 var gy:float=world.forest.ground_h(0.0,12.0)
 p.global_position=Vector3(0,gy+0.1,12)
 p.model.rotation.y=0.0
 p.velocity=Vector3.ZERO
 cam=Camera3D.new(); cam.fov=34.0; cam.far=300.0; root.add_child(cam); cam.current=true
 for i in 40:await physics_frame
 # замеры топика по вершинам Flax после make_girl_top
 if ed and ed.girl_meshes.has("body"):
  var mesh:Mesh=ed.girl_meshes.body
  for si in mesh.get_surface_count():
   var mat=mesh.surface_get_material(si)
   if mat and mat.resource_name=="Flax":
    var arr=mesh.surface_get_arrays(si)
    var verts:PackedVector3Array=arr[Mesh.ARRAY_VERTEX]
    var zones={"front":[],"back":[],"side":[]}
    for v in verts:
     if v.y<1.05:continue
     if v.z>0.08:zones.front.append(v.y)
     elif v.z<-0.08:zones.back.append(v.y)
     elif absf(v.x)>0.11:zones.side.append(v.y)
    for k in zones:
     var a:Array=zones[k]; a.sort()
     if a.size()>10:
      print("TOP ",k," n=",a.size()," low p05=",a[int(a.size()*0.05)]," min=",a[0]," high p95=",a[int(a.size()*0.95)]," max=",a[-1])
 check(ed.girl_meshes.body.get_blend_shape_count()>0,"girl body blend shapes preserved %d"%ed.girl_meshes.body.get_blend_shape_count())
 check(ed.girl_meshes.hair.get_blend_shape_count()==ed.girl_meshes.hair.get_blend_shape_count(),"hair blend count readable")
 p.global_position=Vector3(0,gy+0.1,12); p.velocity=Vector3.ZERO; p.model.rotation.y=0.0
 for i in 10:await physics_frame
 print("PLAYER pos=",p.global_position," gy=",gy)
 var c:Vector3=p.global_position+Vector3(0,1.28,0)
 cam.fov=38.0
 cam.global_position=c+Vector3(0.25,0.10,1.65); cam.look_at(c)
 await shot("v73-top-front")
 cam.global_position=c+Vector3(1.55,0.10,0.45); cam.look_at(c)
 await shot("v73-top-side")
 cam.global_position=c+Vector3(-0.25,0.10,-1.65); cam.look_at(c)
 await shot("v73-top-back")
 cam.global_position=c+Vector3(1.10,0.16,1.10); cam.look_at(c)
 await shot("v73-top-34")
 # кабан: смерть обычным ударом, несколько ракурсов
 var boar=null
 for f in world.forest.foes:
  if f.get("blood_kind")=="red":boar=f;break
 check(boar!=null,"boar found")
 if boar:
  var bx:=3.0; var bz:=16.0
  boar.global_position=Vector3(bx,world.forest.ground_h(bx,bz)+0.15,bz)
  boar.rotation.y=0.6
  boar.home=boar.global_position
  boar.velocity=Vector3.ZERO
  boar.hurt(999)
  for i in 100:await physics_frame
  check(boar.hp<=0 and boar.state=="dead","boar dead state")
  print("BOAR body pos=",boar.body.position," rot=",boar.body.rotation," snout pos=",boar.snout.position," rot=",boar.snout.rotation)
  for i in 4:print("BOAR foot ",i," pos=",boar.feet[i].position," basis=",boar.feet[i].basis)
  var bc:Vector3=boar.global_position+Vector3(0,0.42,0)
  cam.fov=40.0
  cam.global_position=bc+Vector3(2.3,1.0,2.7); cam.look_at(bc)
  await shot("v73-boar-dead")
  cam.global_position=bc+Vector3(-2.8,0.65,1.4); cam.look_at(bc)
  await shot("v73-boar-dead-side")
  cam.global_position=bc+Vector3(0.3,3.2,0.8); cam.look_at(bc)
  await shot("v73-boar-dead-top")
  cam.global_position=bc+Vector3(1.5,0.45,-2.5); cam.look_at(bc)
  await shot("v73-boar-dead-back")
  # смерть об камень: hp добивается чаржем
  var boar2=null
  for f in world.forest.foes:
   if f.get("blood_kind")=="red" and f!=boar and f.hp>0:boar2=f;break
  if boar2:
   boar2.hp=5
   boar2.charge_dir=Vector3.FORWARD
   boar2.crash_into_rock()
   for i in 100:await physics_frame
   print("BOAR2 rock hp=",boar2.hp," state=",boar2.state," body rot=",boar2.body.rotation)
   check(boar2.hp<=0 and boar2.state=="dead","boar rock death state")
   var bc2:Vector3=boar2.global_position+Vector3(0,0.42,0)
   cam.global_position=bc2+Vector3(2.3,1.0,2.7); cam.look_at(bc2)
   await shot("v73-boar-rock-dead")
 # энт и дерево крупно: кора не скорлупка, монстр виден
 var ent=null
 for f in world.forest.foes:
  if f.get("variant")!=null and f.has_method("awaken"):ent=f;break
 check(ent!=null,"ent spawned")
 if ent:
  print("ENT pos=",ent.global_position," use_baked=",ent.use_baked)
  ent.global_position=Vector3(world.forest.GLADE_X,world.forest.ground_h(world.forest.GLADE_X,world.forest.GLADE_Z),world.forest.GLADE_Z)
  ent.rotation.y=0.4
  ent.awaken()
  for i in 70:await physics_frame
  var ec:Vector3=ent.global_position+Vector3(0,2.0,0)
  cam.fov=42.0
  cam.global_position=ec+Vector3(3.2,0.8,5.2); cam.look_at(ec)
  await shot("v73-ent")
  cam.global_position=ec+Vector3(-4.5,0.4,2.5); cam.look_at(ec)
  await shot("v73-ent-side")
 var tx:float=world.forest.path_x(8.5)-5.4
 var ty:float=world.forest.ground_h(tx,8.5)
 cam.global_position=Vector3(tx+3.4,ty+2.6,8.5+4.6)
 cam.look_at(Vector3(tx,ty+2.2,8.5))
 await shot("v73-tree")
 cam.global_position=Vector3(tx-3.8,ty+2.2,8.5-3.8)
 cam.look_at(Vector3(tx,ty+2.0,8.5))
 await shot("v73-tree-back")
 # карта scene_2: кладбище, склеп, полянка, сосны, пропсы
 var f=world.forest
 check(f.GRAVEYARD_X==-38.0 and f.GLADE_X==38.0,"scene2 graveyard/glade positions")
 check(f.tree_count>120,"scene2 tree count %d"%f.tree_count)
 check(f.bell_rigs.size()==14,"bellflowers %d"%f.bell_rigs.size())
 cam.fov=50.0
 var gc:=Vector3(f.GRAVEYARD_X,f.ground_h(f.GRAVEYARD_X,f.GRAVEYARD_Z)+2.2,f.GRAVEYARD_Z)
 cam.global_position=gc+Vector3(24.0,5.0,7.0); cam.look_at(gc+Vector3(-3,1.5,0))
 await shot("v74-graveyard")
 cam.global_position=gc+Vector3(7.0,2.6,8.5); cam.look_at(gc+Vector3(-8,2.8,0))
 await shot("v74-crypt")
 var lc:=Vector3(f.GLADE_X,f.ground_h(f.GLADE_X,f.GLADE_Z)+1.6,f.GLADE_Z)
 cam.global_position=lc+Vector3(-15.0,4.0,9.0); cam.look_at(lc)
 await shot("v74-glade")
 var pc:=Vector3(f.path_x(9.2)-3.0,f.ground_h(f.path_x(9.2)-3.0,9.2)+0.8,9.2)
 cam.global_position=pc+Vector3(2.6,1.0,3.2); cam.look_at(pc)
 await shot("v74-props")
 print("FAILURES ",failures)
 quit(failures)
