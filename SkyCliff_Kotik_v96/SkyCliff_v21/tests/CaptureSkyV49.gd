extends SceneTree
func _initialize()->void:call_deferred("go")
func shot(name:String)->void:
 await RenderingServer.frame_post_draw
 await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png("/tmp/sky49/"+name+".png")
 print("shot ",name)
func go()->void:
 DirAccess.make_dir_recursive_absolute("/tmp/sky49")
 var world:Node=load("res://world/Mountain.tscn").instantiate()
 root.add_child(world)
 var p:Node3D=world.get_node("Climber")
 p.override_input=true
 var cam:=Camera3D.new()
 cam.fov=55.0
 cam.far=600.0
 root.add_child(cam)
 cam.current=true
 for i in 15:await physics_frame
 var ed:Node=world.get_node_or_null("EditorUI")
 if ed:ed.close_editor()
 cam.global_position=Vector3(-32.0,3.0,6.0)
 # вечерняя белая ночь: планета и красная луна в одном кадре
 world.cycle.elapsed=.25*1440.0
 world.cycle.apply()
 var mid:Vector3=(world.cycle.planet_dir+world.cycle.moon_dir).normalized()
 cam.look_at(cam.global_position+mid*100.0)
 for i in 5:await physics_frame
 await shot("planet-red-moon")
 # полночь: планета крупно
 world.cycle.elapsed=.45*1440.0
 world.cycle.apply()
 cam.look_at(cam.global_position+world.cycle.planet_dir*100.0)
 for i in 5:await physics_frame
 await shot("planet-midnight")
 quit(0)
