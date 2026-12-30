extends SceneTree
var world; var p; var cam:Camera3D
func frames(n):
 for i in n: await physics_frame
func shot(name):
 await RenderingServer.frame_post_draw
 await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png("/tmp/valley_shots/"+name+".png")
 print("shot ",name)
func place(pos,target,fov=55.0):
 cam.fov=fov; cam.global_position=pos; cam.look_at(target)
func _initialize():call_deferred("go")
func go():
 DirAccess.make_dir_recursive_absolute("/tmp/valley_shots")
 world=load("res://world/Mountain.tscn").instantiate(); root.add_child(world)
 p=world.get_node("Climber"); p.override_input=true
 cam=Camera3D.new(); cam.far=600; root.add_child(cam); cam.current=true
 await frames(25)
 world.get_node("EditorUI").close_editor()
 world.cycle.elapsed=0.0; world.cycle.apply()
 place(Vector3(6,2.2,10),Vector3(-20,1.5,4)); await frames(4); await shot("01-spawn-west")
 place(Vector3(-24,3.2,16),Vector3(-38,1.2,2)); await frames(4); await shot("02-yard")
 place(Vector3(-27.5,1.8,15.5),Vector3(-31,1.0,11.6),42); await frames(4); await shot("03-dragon")
 place(Vector3(-34.5,1.9,4.5),Vector3(-40,1.4,0.5),50); await frames(4); await shot("04-house-door")
 world.valley.toggle_door(); await frames(50)
 place(Vector3(-37.6,2.0,2.6),Vector3(-43,1.2,-1.5),58); await frames(4); await shot("05-interior")
 world.valley.toggle_door()
 place(Vector3(-82,4.5,-5),Vector3(-96,2.0,-7)); await frames(4); await shot("06-city")
 place(Vector3(-88,2.2,-1),Vector3(-95,1.6,-8),50); await frames(4); await shot("07-fountain")
 world.cycle.elapsed=384.0; world.cycle.apply(); await frames(6)
 place(Vector3(-124,3.0,8),Vector3(-145,2.5,2)); await frames(4); await shot("08-forest-day")
 place(Vector3(-144,2.6,9),Vector3(-155,2.2,-4),50); await frames(4); await shot("09-clearing")
 world.cycle.elapsed=175.0; world.cycle.apply(); await frames(30)
 place(Vector3(-84,3.6,-2),Vector3(-95,2.0,-8)); await frames(4); await shot("10-city-night")
 world.cycle.elapsed=30.0; world.cycle.apply(); await frames(10)
 place(Vector3(-30,2.6,14),Vector3(-38,1.5,3)); await frames(4); await shot("11-yard-sunset")
 # герой с мечом крупно (ткань/руны)
 p.weapon_taken=true; p.equip_weapon(true)
 p.global_position=Vector3(-32,0.5,9); p.model.rotation.y=2.6; p.reset_physics_interpolation()
 await frames(20)
 place(Vector3(-30.2,1.7,11.6),Vector3(-32,1.25,9),38); await frames(4); await shot("12-hero-sword")
 quit(0)
