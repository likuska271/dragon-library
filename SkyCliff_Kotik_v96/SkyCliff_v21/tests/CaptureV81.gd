extends SceneTree
var failures:int=0
func check(c:bool,l:String)->void:
 print("OK " if c else "FAIL ",l)
 if not c:failures+=1
func shot(n:String)->void:
 for i in 4:await physics_frame
 await RenderingServer.frame_post_draw
 await RenderingServer.frame_post_draw
 DirAccess.make_dir_recursive_absolute("/tmp/v81")
 root.get_texture().get_image().save_png("/tmp/v81/"+n+".png")
 print("shot ",n)
func _initialize()->void:call_deferred("go")
func go()->void:
 var w=load("res://world/vale/Vale.tscn").instantiate()
 root.add_child(w)
 for i in 30:await physics_frame
 check(w.get_node_or_null("Heartwood")!=null or w.grove.get_child_count()>0,"grove built")
 print("grove children ",w.grove.get_child_count()," towns ",w.towns.get_child_count())
 w.hud.visible=false
 w.visit(1); await shot("v81-village")
 w.visit(3); await shot("v81-dragon-cliff")
 w.visit(5); await shot("v81-valley-flight")
 w.visit(6); await shot("v81-giants")
 w.eye.position=w.towns.CITY+Vector3(0,1.8,20); w.eye.rotation_degrees=Vector3(6,0,0); w.fly=false
 for i in 10:await physics_frame
 await shot("v81-city")
 print("FAILURES ",failures)
 quit(failures)
