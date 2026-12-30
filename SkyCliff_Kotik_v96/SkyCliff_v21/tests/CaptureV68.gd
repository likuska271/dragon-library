extends SceneTree
# v68: медленное небо по умолчанию (сутки 36 минут, быстрого режима и
# F6 нет), синяя планета без блура (чёткий край, без гало, корона
# затмения не тронута), манекен на земле и мечи на земле перед спавном,
# корни древнего дуба без ломаных чёрных клиньев.
var failures:int=0
func check(cond:bool,label:String)->void:
 print("OK " if cond else "FAIL ",label)
 if not cond:failures+=1
func shot(name:String)->void:
 await RenderingServer.frame_post_draw
 await RenderingServer.frame_post_draw
 DirAccess.make_dir_recursive_absolute("/tmp/v68")
 root.get_texture().get_image().save_png("/tmp/v68/"+name+".png")
 print("shot ",name)
func at(world:Node,theta_deg:float)->void:
 world.cycle.elapsed=(deg_to_rad(theta_deg)-world.cycle.THETA0)/TAU*world.cycle.PERIOD
 world.cycle.apply()
func _initialize()->void:call_deferred("go")
func go()->void:
 var world:Node=load("res://world/Mountain.tscn").instantiate()
 root.add_child(world)
 var p:Node3D=world.get_node("Climber")
 p.override_input=true
 var cam:=Camera3D.new()
 cam.far=800.0
 root.add_child(cam)
 cam.current=true
 for i in 20:await physics_frame
 var ed:Node=world.get_node_or_null("EditorUI")
 if ed:ed.close_editor()
 for ch in world.get_children():
  if ch is CanvasLayer:ch.visible=false
 # медленное небо по умолчанию, переключателя нет
 check(world.cycle.speed==1.0,"slow sky by default speed %.2f"%world.cycle.speed)
 check(absf(world.cycle.PERIOD-2160.0)<.1,"day 36 minutes period %.0f"%world.cycle.PERIOD)
 check(not world.cycle.has_method("toggle_fast"),"no fast toggle")
 world.cycle.speed=0.0 # заморозить для кадров
 # манекен на земле, не всажен
 var dg:float=world.forest.ground_h(world.dummy_pos.x,world.dummy_pos.z)
 print("DUMMY pos ",world.dummy_pos," ground ",dg)
 check(absf(world.dummy_pos.y-dg)<0.02,"dummy stands on ground")
 check(absf(world.dummy.global_position.y-dg)<0.02,"dummy node on ground")
 # мечи на земле перед спавном, видны и подбираемы
 for nm in ["WorldWeapon","WorldWeapon2","WorldWeapon3"]:
  var sw:Node3D=world.get_node_or_null(nm)
  check(sw!=null and sw.visible,"sword exists visible "+nm)
  if sw:
   var sg:float=world.forest.ground_h(sw.global_position.x,sw.global_position.z)
   print("SWORD ",nm," y %.3f ground %.3f"%[sw.global_position.y,sg])
   check(sw.global_position.y>sg-0.02 and sw.global_position.y<sg+0.25,"sword on ground not buried "+nm)
 # кадр: манекен и мечи у спавна, герой рядом
 at(world,25.7)
 p.global_position=Vector3(3.97,world.forest.ground_h(3.97,15.2)+0.05,15.2)
 p.model.rotation.y=PI
 cam.fov=50.0
 cam.global_position=Vector3(7.6,world.forest.ground_h(7.6,18.5)+2.4,18.5)
 cam.look_at(Vector3(2.6,0.9,12.8))
 for i in 5:await physics_frame
 await shot("dummy-swords")
 cam.global_position=world.dummy_pos+Vector3(2.6,1.5,3.0)
 cam.look_at(world.dummy_pos+Vector3(0,0.95,0))
 for i in 5:await physics_frame
 await shot("dummy-close")
 # планета крупно над кронами: взошла, далеко от солнца, затмения нет
 at(world,45.0)
 check(world.cycle.planet_alpha_factor>.95 and world.cycle.eclipse_factor<.05,"planet up, no eclipse")
 cam.fov=34.0
 cam.global_position=Vector3(0.0,90.0,30.0)
 cam.look_at(cam.global_position+world.cycle.planet_dir*100.0)
 for i in 5:await physics_frame
 await shot("planet-close")
 # резкость края: максимальный градиент строки через центр диска —
 # край должен быть резким скачком в 1-3 px, а не размытой полосой
 var img:Image=root.get_texture().get_image()
 var cy:int=img.get_height()/2
 var cx:int=img.get_width()/2
 var edge_x:int=-1
 var edge_g:float=0.0
 for x in range(cx+80,img.get_width()):
  var a:Color=img.get_pixel(x-1,cy)
  var b:Color=img.get_pixel(x,cy)
  var g:float=absf(b.r-a.r)+absf(b.g-a.g)+absf(b.b-a.b)
  if g>edge_g:edge_g=g;edge_x=x
 var trans:int=0
 for x in range(edge_x-6,edge_x+7):
  var a2:Color=img.get_pixel(x-1,cy)
  var b2:Color=img.get_pixel(x,cy)
  if absf(b2.r-a2.r)+absf(b2.g-a2.g)+absf(b2.b-a2.b)>0.08:trans+=1
 print("EDGE x ",edge_x," radius ",edge_x-cx," grad %.2f"%edge_g," transition px ",trans)
 check(edge_x>cx+80,"planet disc edge found, radius %d px"%(edge_x-cx))
 check(edge_g>0.5 and trans<=4,"sharp disc edge, transition %d px"%trans)
 # затмение: корона на месте, карта тёмная
 at(world,90.0)
 cam.fov=40.0
 cam.look_at(cam.global_position+world.cycle.planet_dir*100.0)
 for i in 5:await physics_frame
 await shot("eclipse")
 check(world.cycle.eclipse_factor>.95 and world.cycle.ambient_energy<.07,"eclipse dark, corona frame")
 # основание древнего дуба у пруда (как на скрине пользователя): день и затмение
 var tx:float=world.forest.path_x(8.5)-5.4
 var tz:=8.5
 var base:=Vector3(tx,world.forest.ground_h(tx,tz),tz)
 print("TREE base ",base)
 at(world,25.7)
 cam.fov=48.0
 cam.global_position=base+Vector3(5.2,3.4,5.6)
 cam.look_at(base+Vector3(0,1.1,0))
 for i in 5:await physics_frame
 await shot("tree-base-day")
 at(world,90.0)
 for i in 5:await physics_frame
 await shot("tree-base-eclipse")
 print("FAILURES ",failures)
 quit(failures)
