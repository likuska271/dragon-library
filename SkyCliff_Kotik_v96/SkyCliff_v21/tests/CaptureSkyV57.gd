extends SceneTree
# v57: кадры неба — живые облака (два кадра с дрейфом), восход планеты,
# затмение с короной и тёмной картой, красная ночь.
var failures:int=0
func check(cond:bool,label:String)->void:
 print("OK " if cond else "FAIL ",label)
 if not cond:failures+=1
func _initialize()->void:call_deferred("go")
func shot(name:String)->void:
 await RenderingServer.frame_post_draw
 await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png("/tmp/v57/"+name+".png")
 print("shot ",name)
func at(world:Node,theta_deg:float)->void:
 world.cycle.elapsed=(deg_to_rad(theta_deg)-world.cycle.THETA0)/TAU*world.cycle.PERIOD
 world.cycle.apply()
func go()->void:
 DirAccess.make_dir_recursive_absolute("/tmp/v57")
 var world:Node=load("res://world/Mountain.tscn").instantiate()
 root.add_child(world)
 var p:Node3D=world.get_node("Climber")
 p.override_input=true
 var cam:=Camera3D.new()
 cam.fov=55.0
 cam.far=600.0
 root.add_child(cam)
 cam.current=true
 for i in 20:await physics_frame
 var ed:Node=world.get_node_or_null("EditorUI")
 if ed:ed.close_editor()
 cam.global_position=Vector3(-32.0,3.0,6.0)
 # живые облака утром: два кадра, между ними дрейф offset
 at(world,25.7)
 cam.look_at(cam.global_position+Vector3(-.4,.35,-.85).normalized()*100.0)
 for i in 5:await physics_frame
 await shot("clouds-a")
 var img_a:Image=root.get_texture().get_image()
 world.cycle.cloud_offset+=Vector2(.45,.16)
 world.cycle.apply()
 for i in 5:await physics_frame
 await shot("clouds-b")
 var img_b:Image=root.get_texture().get_image()
 var diff:=0.0; var n:=0
 for y in range(0,img_a.get_height()/2,7):
  for x in range(0,img_a.get_width(),7):
   diff+=absf(img_a.get_pixel(x,y).r-img_b.get_pixel(x,y).r)
   n+=1
 print("cloud drift diff ",diff/maxf(n,1))
 check(diff/maxf(n,1)>.004,"clouds visibly drift between frames")
 # планета восходит утром, далеко от солнца
 at(world,42.0)
 cam.look_at(cam.global_position+world.cycle.planet_dir*100.0)
 for i in 5:await physics_frame
 await shot("planet-rise")
 check(world.cycle.planet_alpha_factor>.95 and world.cycle.planet_sep_deg>20.0,"planet risen, far from sun")
 # затмение на пике: корона, тёмная карта
 at(world,90.0)
 cam.look_at(cam.global_position+world.cycle.planet_dir*100.0)
 for i in 5:await physics_frame
 await shot("eclipse")
 check(world.cycle.eclipse_factor>.95 and world.cycle.ambient_energy<.07,"eclipse dark")
 # красная ночь
 at(world,258.0)
 cam.look_at(cam.global_position+world.cycle.moon_dir*100.0)
 for i in 5:await physics_frame
 await shot("red-night")
 print("FAILURES ",failures)
 quit(failures)
