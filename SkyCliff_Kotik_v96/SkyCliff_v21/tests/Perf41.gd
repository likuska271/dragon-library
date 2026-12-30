extends SceneTree
func _initialize():call_deferred("go")
func go():
 var world=load("res://world/Mountain.tscn").instantiate();root.add_child(world)
 var cam=Camera3D.new();root.add_child(cam)
 for i in 60:await physics_frame
 world.get_node("EditorUI").close_editor()
 cam.current=true
 var entry=world.wilds.to_global(world.wilds.ENTRY)
 cam.global_position=entry+Vector3(0,3.5,-9);cam.look_at(entry+Vector3(0,4,25))
 for i in 30:await process_frame
 print("PERF primitives=",Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)," draw=",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
 quit()
