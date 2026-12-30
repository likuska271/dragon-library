extends SceneTree
# v78: стены склепа были «прозрачные» — winding _scaled_box_mesh против
# Godot (clockwise), внешние грани отсекал cull, видна была скорлупа изнутри.
# Рендеры склепа крупно со всех сторон + кладбище/ворота/надгробия.
var failures:int=0
var cam:Camera3D
func check(cond:bool,label:String)->void:
 print("OK " if cond else "FAIL ",label)
 if not cond:failures+=1
func shot(name:String)->void:
 for i in 3:await physics_frame
 await RenderingServer.frame_post_draw
 await RenderingServer.frame_post_draw
 DirAccess.make_dir_recursive_absolute("/tmp/v78")
 root.get_texture().get_image().save_png("/tmp/v78/"+name+".png")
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
 check(f.get_node_or_null("Graveyard")!=null,"graveyard built")
 # центр склепа: кладбище (-38,-7), склеп локально x=-8.4, фасад на восток
 var cc:=Vector3(f.GRAVEYARD_X-8.4,f.ground_h(f.GRAVEYARD_X-8.4,f.GRAVEYARD_Z)+2.6,f.GRAVEYARD_Z)
 cam.global_position=cc+Vector3(11.0,3.2,7.5); cam.look_at(cc+Vector3(0,0.6,0))
 await shot("v78-crypt-se")
 cam.global_position=cc+Vector3(12.5,1.6,-1.5); cam.look_at(cc+Vector3(0,0.8,0))
 await shot("v78-crypt-front")
 cam.global_position=cc+Vector3(6.0,3.4,-11.0); cam.look_at(cc+Vector3(0,0.4,0))
 await shot("v78-crypt-ne")
 cam.global_position=cc+Vector3(-11.5,3.6,6.5); cam.look_at(cc+Vector3(0,0.4,0))
 await shot("v78-crypt-back")
 var gc:=Vector3(f.GRAVEYARD_X,f.ground_h(f.GRAVEYARD_X,f.GRAVEYARD_Z)+2.2,f.GRAVEYARD_Z)
 cam.global_position=gc+Vector3(24.0,5.0,7.0); cam.look_at(gc+Vector3(-3,1.5,0))
 await shot("v78-graveyard")
 cam.global_position=gc+Vector3(13.0,2.2,-6.0); cam.look_at(gc+Vector3(0,1.2,0))
 await shot("v78-graveyard-inside")
 print("FAILURES ",failures)
 quit(failures)
