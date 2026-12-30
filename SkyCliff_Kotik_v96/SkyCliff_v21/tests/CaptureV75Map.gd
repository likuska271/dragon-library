extends SceneTree
# v75: карта буквально по mountain_forest_scene_2 — проверки и рендеры
# кладбища/склепа, лужи у кабанов, моста и ручья.
var failures:int=0
var cam:Camera3D
func check(cond:bool,label:String)->void:
 print("OK " if cond else "FAIL ",label)
 if not cond:failures+=1
func shot(name:String)->void:
 for i in 3:await physics_frame
 await RenderingServer.frame_post_draw
 await RenderingServer.frame_post_draw
 DirAccess.make_dir_recursive_absolute("/tmp/v75")
 root.get_texture().get_image().save_png("/tmp/v75/"+name+".png")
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
 # mulberry32 поток совпадает с JS/Python
 var r=f.Mulberry.new(202612)
 var vals:Array=[]
 for i in 5:vals.append(snappedf(r.next(),0.000001))
 var expect:Array=[0.371541,0.554995,0.058901,0.829974,0.481804]
 var stream_ok:=true
 for i in 5:
  if absf(vals[i]-expect[i])>0.000001:stream_ok=false
 check(stream_ok,"mulberry32 stream %s"%str(vals))
 check(f.tree_count>=180,"trees 12 hero + ~176 placed = %d"%f.tree_count)
 check(f.bell_rigs.size()==14,"bellflowers %d"%f.bell_rigs.size())
 check(f.get_node_or_null("Graveyard")!=null,"graveyard built")
 check(f.get_node_or_null("WildflowerGlade/BoarPuddle")!=null,"boar puddle wavy oval built")
 check(f.get_node_or_null("Footbridge")!=null,"footbridge built")
 check(f.get_node_or_null("Stream")!=null,"stream plane built")
 var gc:=Vector3(f.GRAVEYARD_X,f.ground_h(f.GRAVEYARD_X,f.GRAVEYARD_Z)+2.2,f.GRAVEYARD_Z)
 cam.global_position=gc+Vector3(24.0,5.0,7.0); cam.look_at(gc+Vector3(-3,1.5,0))
 await shot("v75-graveyard")
 cam.global_position=gc+Vector3(7.0,2.6,8.5); cam.look_at(gc+Vector3(-8,2.8,0))
 await shot("v75-crypt")
 cam.global_position=gc+Vector3(13.0,2.2,-6.0); cam.look_at(gc+Vector3(0,1.2,0))
 await shot("v75-graveyard-inside")
 var pc:=Vector3(f.GLADE_X+3.2,f.ground_h(f.GLADE_X+3.2,f.GLADE_Z-2.2)+0.6,f.GLADE_Z-2.2)
 cam.global_position=pc+Vector3(-6.5,3.2,5.5); cam.look_at(pc)
 await shot("v75-boar-puddle")
 var lc:=Vector3(f.GLADE_X,f.ground_h(f.GLADE_X,f.GLADE_Z)+1.6,f.GLADE_Z)
 cam.global_position=lc+Vector3(-15.0,4.0,9.0); cam.look_at(lc)
 await shot("v75-glade")
 var bc:=Vector3(-10.3,f.ground_h(-10.3,-2.6)+1.0,-2.6)
 cam.global_position=bc+Vector3(6.0,3.0,7.0); cam.look_at(bc)
 await shot("v75-bridge-stream")
 print("FAILURES ",failures)
 quit(failures)
