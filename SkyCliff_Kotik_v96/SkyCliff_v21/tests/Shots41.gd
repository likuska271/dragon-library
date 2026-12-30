extends SceneTree
var world;var cam
func frames(n):
 for i in n:await physics_frame
func shot(name):
 await RenderingServer.frame_post_draw
 DirAccess.make_dir_recursive_absolute("/home/hatch/workspace/your_files/skycliff-v41-shots")
 root.get_texture().get_image().save_png("/home/hatch/workspace/your_files/skycliff-v41-shots/"+name+".png")
 print("SHOT ",name)
func _initialize():call_deferred("go")
func go():
 world=load("res://world/Mountain.tscn").instantiate();root.add_child(world)
 cam=Camera3D.new();root.add_child(cam)
 await frames(35)
 world.get_node("EditorUI").close_editor()
 cam.current=true
 var entry=world.wilds.to_global(world.wilds.ENTRY)
 cam.global_position=entry+Vector3(0,3.5,-9);cam.look_at(entry+Vector3(0,4,25))
 await frames(8);await shot("forest-claude")
 # пещера: конец средней тропы
 var path=world.wilds.PATHS[1];var a=path[path.size()-2]
 var mouth=world.wilds.to_global(Vector3(a.x,1.5,a.y))
 cam.global_position=mouth+Vector3(0,2.5,-14);cam.look_at(mouth+Vector3(0,1,10))
 await frames(8);await shot("cave-claude")
 quit()
