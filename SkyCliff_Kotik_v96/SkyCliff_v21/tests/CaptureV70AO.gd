extends SceneTree
# v70b: AO тени за ногами в боевой стойке + планета крупно с открытого места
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
func go()->void:
 Engine.time_scale=4.0
 var world:Node=load("res://world/Mountain.tscn").instantiate()
 root.add_child(world)
 var p:Node3D=world.get_node("Climber")
 p.override_input=true
 var cam:=Camera3D.new(); cam.far=400.0; root.add_child(cam); cam.current=true
 for i in 20:await physics_frame
 var ed:Node=world.get_node_or_null("EditorUI")
 if ed:ed.close_editor()
 for ch in world.get_children():
  if ch is CanvasLayer:ch.visible=false
 # планета с открытого места над полянкой
 var cyc:Node=world.cycle
 cyc.speed=0.0
 cyc.elapsed=(deg_to_rad(62.0)-cyc.THETA0)/TAU*cyc.PERIOD; cyc.apply()
 print("PLANET el %.1f sep %.1f alpha %.2f dir %s"%[cyc.planet_el_deg,cyc.planet_sep_deg,cyc.planet_alpha_factor,str(cyc.planet_dir)])
 cam.fov=34.0
 cam.global_position=Vector3(28.0,world.forest.ground_h(28.0,0.0)+16.0,0.0)
 cam.look_at(cam.global_position+cyc.planet_dir*80.0)
 for i in 8:await physics_frame
 await shot("planet")
 cyc.elapsed=0.0; cyc.apply()
 # AO в боевой стойке
 var gy:float=world.forest.ground_h(world.forest.path_x(12.0),12.0)
 p.global_position=Vector3(world.forest.path_x(12.0),gy+0.05,12.0)
 p.model.rotation.y=PI
 for i in 90:
  p.aiming=true; p.guard_time=2.0
  await physics_frame
 await process_frame
 await process_frame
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
