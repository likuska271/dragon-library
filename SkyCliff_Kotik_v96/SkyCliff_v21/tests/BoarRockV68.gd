extends SceneTree
# v68: кабан чаржит по прямой, герой за большим камнем полянки —
# кабан бьётся о камень, звёздочки, оглушение, двойной урон в окно;
# без оглушения вблизи — яростный боданок с высоким уроном.
var failures:int=0
func check(cond:bool,label:String)->void:
 print("OK " if cond else "FAIL ",label)
 if not cond:failures+=1
func frames(n:int)->void:
 for i in n:await physics_frame
func _initialize()->void:call_deferred("go")
func go()->void:
 Engine.time_scale=4.0 # программный рендер медленный, логика та же
 var world:Node=load("res://world/Mountain.tscn").instantiate()
 root.add_child(world)
 var p:Node3D=world.get_node("Climber")
 p.override_input=true
 var cam:=Camera3D.new(); cam.far=300.0; root.add_child(cam); cam.current=true
 await frames(20)
 var ed:Node=world.get_node_or_null("EditorUI")
 if ed:ed.close_editor()
 for ch in world.get_children():
  if ch is CanvasLayer:ch.visible=false
 world.cycle.speed=0.0; world.cycle.elapsed=0.0; world.cycle.apply()
 var glade:Node3D=world.forest.get_node("WildflowerGlade")
 var rocks:Array=[]
 for i in [1,2,3]:
  var r:Node3D=glade.get_node_or_null("BoarRock%d"%i)
  var b:Node3D=glade.get_node_or_null("BoarRockBody%d"%i)
  check(r!=null and b!=null,"big rock with collider %d"%i)
  if r:rocks.append(r)
 var rock:Node3D=rocks[0]
 var rp:Vector3=rock.global_position
 print("ROCK at ",rp)
 # кабан западнее камня, герой за камнем на той же прямой
 var boar:Node3D=null
 for f in world.forest.foes:
  if f.get("blood_kind")=="red":boar=f;break
 check(boar!=null,"boar found")
 for f in world.forest.foes:
  if f!=boar and f.get("blood_kind")=="red":
   f.global_position=Vector3(40,world.forest.ground_h(40,10)+0.2,10) # остальных подальше
 boar.global_position=Vector3(rp.x-4.6,world.forest.ground_h(rp.x-4.6,rp.z)+0.15,rp.z)
 boar.rotation.y=PI/2 # мордой на +X, к камню и герою за ним
 boar.home=boar.global_position
 boar.speed=0.0; boar.hp=90
 p.global_position=Vector3(rp.x+3.4,world.forest.ground_h(rp.x+3.4,rp.z)+0.1,rp.z)
 p.hp=100.0; p.hit_cd=0.0
 boar.enter("wind") # телеграф, затем чарж по прямой
 var saw_charge:=false
 var dazed:=false
 for i in 300:
  await physics_frame
  if boar.state=="charge":saw_charge=true
  if boar.state=="dazed":dazed=true;break
 print("BOAR state ",boar.state," hp ",boar.hp," pos ",boar.global_position)
 check(saw_charge,"boar charged straight")
 check(dazed,"boar crashed into rock and dazed")
 check(boar.hp==80,"crash damage 10, hp %d"%boar.hp)
 check(boar.stars.size()==3 and boar.stars[0].visible,"stars above head visible")
 check(p.hp>=99.0,"hero safe behind rock, hp %.0f"%p.hp)
 cam.fov=46.0
 cam.global_position=boar.global_position+Vector3(2.8,1.9,3.6)
 cam.look_at(boar.global_position+Vector3(0,0.9,0))
 await frames(4)
 await RenderingServer.frame_post_draw
 await RenderingServer.frame_post_draw
 DirAccess.make_dir_recursive_absolute("/tmp/v68")
 root.get_texture().get_image().save_png("/tmp/v68/boar-dazed.png")
 print("shot boar-dazed")
 # уязвимое окно: удар по оглушённому — двойной урон, стан не сбрасывается
 boar.hurt(10)
 check(boar.hp==60,"dazed takes double damage, hp %d"%boar.hp)
 check(boar.state=="dazed","hits do not end daze early")
 # оглушение проходит само
 var recovered:=false
 for i in 360:
  await physics_frame
  if boar.state!="dazed":recovered=true;break
 check(recovered,"daze expires, state "+boar.state)
 check(not boar.stars[0].visible,"stars gone after daze")
 # без оглушения вблизи: рвёт и мечет, высокий урон
 p.global_position=boar.global_position+boar.basis.z*1.6+Vector3.UP*0.1
 p.velocity=Vector3.ZERO; p.hp=100.0; p.hit_cd=0.0; p.dodge_roll=0.99 # без случайного уклона
 boar.enter("chase"); boar.gore_cd=0.0
 await frames(8)
 print("GORE hero hp ",p.hp)
 check(p.hp<=70.0,"close enrage gore high damage, hero hp %.0f"%p.hp)
 print("FAILURES ",failures)
 quit(failures)
