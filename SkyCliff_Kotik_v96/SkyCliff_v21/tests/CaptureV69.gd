extends SceneTree
# v69: звёздочки оглушения кабана поменьше, кружат по кругу с тонкой
# полосочкой-кольцом; камни читаемые (крупные грани, не каша).
var failures:int=0
func check(cond:bool,label:String)->void:
 print("OK " if cond else "FAIL ",label)
 if not cond:failures+=1
func shot(name:String)->void:
 await RenderingServer.frame_post_draw
 await RenderingServer.frame_post_draw
 DirAccess.make_dir_recursive_absolute("/tmp/v69")
 root.get_texture().get_image().save_png("/tmp/v69/"+name+".png")
 print("shot ",name)
func _initialize()->void:call_deferred("go")
func go()->void:
 Engine.time_scale=4.0
 var world:Node=load("res://world/Mountain.tscn").instantiate()
 root.add_child(world)
 var p:Node3D=world.get_node("Climber")
 p.override_input=true
 var cam:=Camera3D.new(); cam.far=300.0; root.add_child(cam); cam.current=true
 for i in 20:await physics_frame
 var ed:Node=world.get_node_or_null("EditorUI")
 if ed:ed.close_editor()
 for ch in world.get_children():
  if ch is CanvasLayer:ch.visible=false
 world.cycle.speed=0.0; world.cycle.elapsed=0.0; world.cycle.apply()
 var glade:Node3D=world.forest.get_node("WildflowerGlade")
 var rock:Node3D=glade.get_node("BoarRock1")
 var rp:Vector3=rock.global_position
 # камень: крупные грани — меш не больше 80 треугольников
 var arrays:Array=rock.mesh.surface_get_arrays(0)
 var vcount:int=(arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
 print("ROCK verts ",vcount," tris ",vcount/3)
 check(vcount/3<=80,"rock large facets tris %d"%(vcount/3))
 var boar:Node3D=null
 for f in world.forest.foes:
  if f.get("blood_kind")=="red":boar=f;break
 check(boar!=null,"boar found")
 for f in world.forest.foes:
  if f!=boar and f.get("blood_kind")=="red":
   f.global_position=Vector3(40,world.forest.ground_h(40,10)+0.2,10)
 boar.global_position=Vector3(rp.x-4.6,world.forest.ground_h(rp.x-4.6,rp.z)+0.15,rp.z)
 boar.rotation.y=PI/2
 boar.home=boar.global_position
 boar.speed=0.0; boar.hp=90
 p.global_position=Vector3(rp.x+3.4,world.forest.ground_h(rp.x+3.4,rp.z)+0.1,rp.z)
 p.hp=100.0; p.hit_cd=0.0
 boar.enter("wind")
 var dazed:=false
 for i in 300:
  await physics_frame
  if boar.state=="dazed":dazed=true;break
 check(dazed,"boar dazed on rock")
 check(boar.stars.size()==3 and boar.stars[0].visible,"small stars visible")
 check(boar.stars[0].pixel_size<=0.003,"stars smaller pixel %.4f"%boar.stars[0].pixel_size)
 check(boar.star_ring!=null and boar.star_ring.visible,"star ring stripe visible")
 # звёздочки ровно на кольце: расстояние от центра круга = радиус
 for i in 6:await physics_frame
 var c:Vector3=boar.STAR_CENTER
 for s in boar.stars:
  var d:float=(s.position-c).length()
  check(absf(d-boar.STAR_RING_R)<0.01,"star on ring circle r %.3f"%d)
 # кадр: кабан со звёздочками и полосочкой крупно, камень рядом
 cam.fov=42.0
 cam.global_position=boar.global_position+Vector3(2.6,1.8,3.4)
 cam.look_at(boar.global_position+Vector3(0,1.0,0))
 for i in 4:await physics_frame
 await shot("boar-stars")
 # кадр: камень крупно
 cam.global_position=rp+Vector3(3.4,2.2,4.2)
 cam.look_at(rp+Vector3(0,0.2,0))
 for i in 4:await physics_frame
 await shot("rock")
 # кадр: полянка шире — все камни
 cam.fov=55.0
 cam.global_position=glade.global_position+Vector3(-9,6.5,11)
 cam.look_at(glade.global_position+Vector3(1,0.5,0))
 for i in 4:await physics_frame
 await shot("glade")
 # спринт: фазы бега сбоку
 check(absf(p.ap.get_animation("Run").length-0.7333)<0.01,"sprint run length %.3f"%p.ap.get_animation("Run").length)
 var sy:float=world.forest.ground_h(world.forest.path_x(10.0),10.0)
 p.global_position=Vector3(world.forest.path_x(10.0),sy+0.05,10.0)
 p.model.rotation.y=PI
 cam.fov=40.0
 cam.global_position=p.global_position+Vector3(3.4,1.3,0.4)
 cam.look_at(p.global_position+Vector3(0,0.9,0))
 p.set_physics_process(false)
 for ph in 4:
  p.ap.play("Run"); p.ap.seek(0.7333*float(ph)/4.0,true); p.ap.pause()
  for i in 3:await physics_frame
  await shot("sprint%d"%ph)
 p.ap.play("Idle"); p.set_physics_process(true)
 # кадр как референс: тропа в лес, стволы, кроны, светлячки, туман
 cam.fov=55.0
 var tz:=14.0
 cam.global_position=Vector3(world.forest.path_x(tz),world.forest.ground_h(world.forest.path_x(tz),tz)+2.0,tz)
 cam.look_at(Vector3(world.forest.path_x(-6.0),world.forest.ground_h(world.forest.path_x(-6.0),-6.0)+2.6,-6.0))
 for i in 30:await physics_frame
 await shot("trail")
 # ствол крупно
 var tx:float=world.forest.path_x(6.0)+4.5
 cam.global_position=Vector3(tx-3.2,world.forest.ground_h(tx,6.0)+1.6,9.5)
 cam.look_at(Vector3(tx,world.forest.ground_h(tx,6.0)+2.2,6.0))
 for i in 6:await physics_frame
 await shot("trunk")
 check(world.forest.points.size()==260,"fireflies 260 got %d"%world.forest.points.size())
 check(world.forest.mote_halo_mm!=null,"firefly halo present")
 print("FAILURES ",failures)
 quit(failures)
