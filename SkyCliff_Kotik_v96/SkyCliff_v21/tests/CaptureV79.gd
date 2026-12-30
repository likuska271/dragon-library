extends SceneTree
# v79: расширение по Light No Fire — осенняя долина+маяк, бирюзовое озеро,
# золотая степь+менгиры, каменный шар, снежные пики, внешнее кольцо леса.
var failures:int=0
var cam:Camera3D
func check(cond:bool,label:String)->void:
 print("OK " if cond else "FAIL ",label)
 if not cond:failures+=1
func shot(name:String)->void:
 for i in 3:await physics_frame
 await RenderingServer.frame_post_draw
 await RenderingServer.frame_post_draw
 DirAccess.make_dir_recursive_absolute("/tmp/v79")
 root.get_texture().get_image().save_png("/tmp/v79/"+name+".png")
 print("shot ",name)
func _initialize()->void:call_deferred("go")
func go()->void:
 var world=load("res://world/Mountain.tscn").instantiate()
 root.add_child(world)
 for i in 25:await physics_frame
 for ch in world.get_children():
  if ch is CanvasLayer:ch.visible=false
 world.cycle.speed=0.0; world.cycle.elapsed=0.0; world.cycle.apply()
 cam=Camera3D.new(); cam.fov=52.0; cam.far=600.0; root.add_child(cam); cam.current=true
 var f=world.forest
 print("LNF counts ",f.lnf_counts)
 check(f.get_node_or_null("LnfBeacon")!=null,"beacon built")
 check(f.get_node_or_null("LnfLake")!=null,"lake built")
 check(f.get_node_or_null("LnfOrb")!=null,"orb built")
 check(int(f.lnf_counts.get("autumn_oaks",0))>=30,"autumn oaks")
 check(int(f.lnf_counts.get("outer_pines",0))>=50,"outer pines")
 check(int(f.lnf_counts.get("peaks",0))==10,"peaks")
 # высоты зон проходимы, не ямы и не стены
 for pt in [[80.0,20.0],[-42.0,54.0],[16.0,78.0],[-74.0,-46.0]]:
  var h:float=f.surface_h(pt[0],pt[1])
  print("zone h ",pt," ",h)
  check(h>-1.0 and h<14.0,"zone height sane")
 # вид со старта на север: пики в тумане за лесом
 var sp:=Vector3(0.0,f.surface_h(0.0,16.0)+3.2,16.0)
 cam.global_position=sp; cam.look_at(Vector3(-6.0,10.0,-80.0))
 await shot("v79-start-peaks")
 # осенняя долина и маяк
 var ac:=Vector3(f.AUTUMN_X,f.surface_h(f.AUTUMN_X,f.AUTUMN_Z)+2.0,f.AUTUMN_Z)
 cam.global_position=ac+Vector3(-30.0,17.0,20.0); cam.look_at(ac+Vector3(0,2.5,0))
 await shot("v79-autumn")
 cam.global_position=ac+Vector3(-13.0,5.5,10.0); cam.look_at(ac+Vector3(-2,4.5,-3))
 await shot("v79-beacon")
 # озеро
 var lc:=Vector3(f.LAKE_X,f.surface_h(f.LAKE_X,f.LAKE_Z)+1.5,f.LAKE_Z)
 cam.global_position=lc+Vector3(24.0,15.0,19.0); cam.look_at(lc)
 await shot("v79-lake")
 # степь и менгиры
 var pc:=Vector3(f.PLAIN_X,f.surface_h(f.PLAIN_X,f.PLAIN_Z)+1.8,f.PLAIN_Z)
 cam.global_position=pc+Vector3(-19.0,11.0,16.0); cam.look_at(pc+Vector3(0,1.2,0))
 await shot("v79-plain")
 # каменный шар
 var oc:=Vector3(f.ORB_X,f.surface_h(f.ORB_X,f.ORB_Z)+2.5,f.ORB_Z)
 cam.global_position=oc+Vector3(19.0,11.0,15.0); cam.look_at(oc+Vector3(0,1.5,0))
 await shot("v79-orb")
 # панорама сверху: весь расширенный мир
 cam.global_position=Vector3(0.0,95.0,105.0); cam.look_at(Vector3(0.0,0.0,-15.0))
 await shot("v79-panorama")
 print("FAILURES ",failures)
 quit(failures)
