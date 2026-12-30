extends SceneTree
# v80: по её шести кадрам Light No Fire — красные деревья, синяя трава,
# шар, руины, деревня, горы в облаках. Камеры вне листвы, субъект в кадре.
var failures:int=0
var cam:Camera3D
func check(cond:bool,label:String)->void:
 print("OK " if cond else "FAIL ",label)
 if not cond:failures+=1
func shot(name:String)->void:
 for i in 3:await physics_frame
 await RenderingServer.frame_post_draw
 await RenderingServer.frame_post_draw
 DirAccess.make_dir_recursive_absolute("/tmp/v80")
 root.get_texture().get_image().save_png("/tmp/v80/"+name+".png")
 print("shot ",name)
func _initialize()->void:call_deferred("go")
func go()->void:
 var world=load("res://world/Mountain.tscn").instantiate()
 root.add_child(world)
 for i in 25:await physics_frame
 for ch in world.get_children():
  if ch is CanvasLayer:ch.visible=false
 world.cycle.speed=0.0; world.cycle.elapsed=0.0; world.cycle.apply()
 cam=Camera3D.new(); cam.fov=52.0; cam.far=700.0; root.add_child(cam); cam.current=true
 var f=world.forest
 print("LNF counts ",f.lnf_counts)
 check(f.get_node_or_null("LnfVillage")!=null,"village built")
 check(f.get_node_or_null("LnfRuins")!=null,"ruins built")
 check(f.get_node_or_null("LnfOrb")!=null,"orb built")
 check(f.get_node_or_null("LnfFarOrb")!=null,"far orb built")
 check(int(f.lnf_counts.get("autumn_oaks",0))>=40,"red autumn oaks")
 check(int(f.lnf_counts.get("blue_grass",0))>=4000,"blue/yellow grass")
 check(int(f.lnf_counts.get("village_cabins",0))==4,"cabins")
 check(int(f.lnf_counts.get("cloud_puffs",0))>=50,"cloud bands")
 for pt in [[80.0,20.0],[54.0,52.0],[-52.0,-72.0],[-74.0,-46.0]]:
  var h:float=f.surface_h(pt[0],pt[1])
  print("zone h ",pt," ",h)
  check(h>-1.0 and h<14.0,"zone height sane")
 # 1 красная долина + шар на горизонте: камера на юго-западе, смотрит на СВ
 cam.global_position=Vector3(54.0,f.surface_h(54.0,56.0)+27.0,56.0)
 cam.look_at(Vector3(98.0,8.0,-12.0))
 await shot("v80-red-valley")
 # 2 деревня: синяя и жёлтая трава на переднем плане, домики, горы сзади
 cam.global_position=Vector3(40.0,f.surface_h(40.0,74.0)+5.5,74.0)
 cam.look_at(Vector3(58.0,5.0,44.0))
 await shot("v80-village")
 # 3 деревня крупно: домики, башня, окна
 cam.global_position=Vector3(38.0,f.surface_h(38.0,64.0)+6.0,64.0)
 cam.look_at(Vector3(55.0,4.5,50.0))
 await shot("v80-cabins")
 # 4 руины арок на золотой земле
 cam.global_position=Vector3(-41.0,f.surface_h(-41.0,-57.0)+7.5,-57.0)
 cam.look_at(Vector3(-52.0,12.5,-72.0))
 await shot("v80-ruins")
 # 5 большой шар на холме, синяя трава внизу
 cam.global_position=Vector3(-62.0,f.surface_h(-62.0,-35.0)+7.5,-35.0)
 cam.look_at(Vector3(-74.0,10.0,-46.0))
 await shot("v80-orb")
 # 6 горы в облаках со старта на север
 cam.global_position=Vector3(2.0,f.surface_h(2.0,36.0)+24.0,36.0)
 cam.look_at(Vector3(-18.0,18.0,-120.0))
 await shot("v80-peaks")
 print("FAILURES ",failures)
 quit(failures)
