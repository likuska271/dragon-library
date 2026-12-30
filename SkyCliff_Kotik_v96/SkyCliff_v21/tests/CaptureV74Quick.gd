extends SceneTree
var cam:Camera3D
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
 for ch in world.get_children():
  if ch is CanvasLayer:ch.visible=false
 world.cycle.speed=0.0; world.cycle.elapsed=0.0; world.cycle.apply()
 cam=Camera3D.new(); cam.fov=50.0; cam.far=400.0; root.add_child(cam); cam.current=true
 var f=world.forest
 print("trees=",f.tree_count," bells=",f.bell_rigs.size())
 var lc:=Vector3(f.GLADE_X,f.ground_h(f.GLADE_X,f.GLADE_Z)+1.6,f.GLADE_Z)
 cam.global_position=lc+Vector3(-15.0,4.0,9.0); cam.look_at(lc)
 await shot("v74-glade")
 var pc:=Vector3(f.path_x(9.2)-3.0,f.ground_h(f.path_x(9.2)-3.0,9.2)+0.8,9.2)
 cam.global_position=pc+Vector3(2.6,1.0,3.2); cam.look_at(pc)
 await shot("v74-props")
 var gc:=Vector3(f.GRAVEYARD_X,f.ground_h(f.GRAVEYARD_X,f.GRAVEYARD_Z)+2.2,f.GRAVEYARD_Z)
 cam.global_position=gc+Vector3(24.0,5.0,7.0); cam.look_at(gc+Vector3(-3,1.5,0))
 await shot("v74-graveyard")
 quit(0)
