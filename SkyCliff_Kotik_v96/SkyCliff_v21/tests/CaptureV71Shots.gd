extends SceneTree
func _initialize(): call_deferred("go")
func shot(cam:Camera3D,name:String)->void:
 for i in 4:await physics_frame
 await RenderingServer.frame_post_draw
 var img:=root.get_texture().get_image()
 img.save_png("/tmp/v71/"+name+".png")
 print("shot ",name)
func go()->void:
 var world=load("res://world/Mountain.tscn").instantiate()
 root.add_child(world)
 for i in 10:await physics_frame
 for ch in world.get_children():
  if ch is CanvasLayer: ch.visible=false
 var cam:=Camera3D.new(); cam.fov=55.0; world.add_child(cam); cam.current=true
 cam.global_position=Vector3(-2.0,10.0,-21.5)
 cam.look_at(Vector3(-11.5,4.8,-34.5))
 await shot(cam,"gorge-bridge")
 cam.global_position=Vector3(-8.8,8.8,-25.5)
 cam.look_at(Vector3(-10.2,3.8,-38.0))
 await shot(cam,"gorge-waterfall")
 quit(0)
