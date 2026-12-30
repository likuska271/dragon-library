extends SceneTree
# v77: энт — ноги сбулены цельно, бедро в гнезде таза, пальцы не клинья.
var failures:int=0
var cam:Camera3D
func check(cond:bool,label:String)->void:
 print("OK " if cond else "FAIL ",label)
 if not cond:failures+=1
func shot(name:String)->void:
 for i in 3:await physics_frame
 await RenderingServer.frame_post_draw
 await RenderingServer.frame_post_draw
 DirAccess.make_dir_recursive_absolute("/tmp/v77")
 root.get_texture().get_image().save_png("/tmp/v77/"+name+".png")
 print("shot ",name)
func _initialize()->void:call_deferred("go")
func go()->void:
 var world=load("res://world/Mountain.tscn").instantiate()
 root.add_child(world)
 for i in 20:await physics_frame
 var ed=world.get_node_or_null("EditorUI")
 if ed:ed.close_editor()
 for ch in world.get_children():
  if ch is CanvasLayer:ch.visible=false
 world.cycle.speed=0.0; world.cycle.elapsed=0.0; world.cycle.apply()
 var p=world.get_node("Climber")
 p.override_input=true
 var AncientOak=load("res://world/forest/AncientOak.gd")
 for nm in ["ent0_body","ent0_legL","ent0_legR","ent1_legL","ent1_legR","ent2_legL","ent2_legR"]:
  check(AncientOak.baked_mesh(nm)!=null,"baked "+nm)
 var ent=null
 for f in world.forest.foes:
  if f.get("variant")!=null and f.has_method("awaken") and f.variant==0:ent=f;break
 check(ent!=null and ent.use_baked,"ent uses baked bark")
 if ent==null:
  print("FAILURES ",failures+1); quit(1); return
 # открытое место у старта, герой далеко — энт не убегает за ним
 ent.global_position=Vector3(34,world.forest.ground_h(34.0,3.0),3)
 ent.rotation.y=0.0
 print("ent at ",ent.global_position)
 p.global_position=Vector3(60,world.forest.ground_h(60.0,30.0)+0.1,30)
 p.velocity=Vector3.ZERO
 ent.awaken()
 ent.raise_t=1.0; ent.raise=1.0; ent.wait=0.0
 for a in ent.arms:a[0].rotation.z=a[1]*0.16
 cam=Camera3D.new(); cam.fov=40.0; cam.far=300.0; root.add_child(cam); cam.current=true
 for i in 10:await physics_frame
 var ec:Vector3=ent.global_position
 # спереди целиком
 cam.global_position=ec+Vector3(0.6,2.4,7.5); cam.look_at(ec+Vector3(0,2.0,0))
 await shot("v77-ent-front")
 # ноги крупно спереди
 cam.global_position=ec+Vector3(1.1,1.15,4.3); cam.look_at(ec+Vector3(0,0.6,0))
 await shot("v77-legs-front")
 # ноги сбоку: стык бедро-таз и лапа в профиль
 cam.global_position=ec+Vector3(4.3,1.1,0.9); cam.look_at(ec+Vector3(0,0.6,0))
 await shot("v77-legs-side")
 # шаг: одна нога вперёд, другая назад — стык не раскрывается углом
 ent.legs[0][0].rotation.x=0.5
 ent.legs[1][0].rotation.x=-0.5
 ent.set_physics_process(false)
 cam.global_position=ec+Vector3(2.6,1.3,3.6); cam.look_at(ec+Vector3(0,0.7,0))
 await shot("v77-legs-step")
 ent.legs[0][0].rotation.x=0.0
 ent.legs[1][0].rotation.x=0.0
 # три четверти целиком
 cam.global_position=ec+Vector3(4.6,2.8,6.2); cam.look_at(ec+Vector3(0,2.0,0))
 await shot("v77-ent-34")
 print("FAILURES ",failures)
 quit(1 if failures>0 else 0)
