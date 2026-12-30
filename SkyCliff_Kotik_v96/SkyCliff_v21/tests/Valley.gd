extends SceneTree
# Долина: пешком спавн→дворик→дом через дверь→город→лес; суточный цикл и облака.
var failures:int=0
func check(cond:bool,label:String)->void:
 print("OK " if cond else "FAIL ",label)
 if not cond:failures+=1

func _initialize()->void:call_deferred("go")

func walk_to(p:Node3D,target:Vector3,label:String,timeout:int=1600,radius:float=1.5)->bool:
 p.fast=true
 for i in timeout:
  await physics_frame
  var to:Vector3=target-p.global_position; to.y=0.0
  if to.length()<radius:
   p.drive=Vector3.ZERO
   print("ARRIVE ",label," ",p.global_position)
   return true
  p.drive=to.normalized()
 p.drive=Vector3.ZERO
 print("STUCK ",label," at ",p.global_position," target ",target)
 return false

func go()->void:
 Engine.time_scale=4.0
 var scene:Node=load("res://world/Mountain.tscn").instantiate()
 root.add_child(scene)
 var p:Node3D=scene.get_node("Climber")
 p.override_input=true
 for i in 20:await physics_frame
 check(scene.valley!=null and scene.valley.built,"valley built")
 check(scene.valley.dragon!=null,"dragon in yard")
 # стартовый свет = v46 (отматываем цикл ровно на старт)
 scene.cycle.elapsed=0.0; scene.cycle.cloud_offset=Vector2.ZERO; scene.cycle.apply()
 check(absf(scene.sun.light_energy-.84)<.02,"start sun energy .84 got %.3f"%scene.sun.light_energy)
 check(scene.sun.light_color.is_equal_approx(Color("ffd9a0")),"start sun color")
 check(absf(scene.env.fog_density-.006)<.0005,"start fog density")
 check(scene.cycle.cloud_alpha<.05,"clouds fade in, start frame unchanged")
 var cloud0:Vector2=scene.cycle.cloud_offset
 var sun_dir0:Vector3=scene.cycle.sun_dir
 # пеший маршрут
 check(await walk_to(p,Vector3(-16,0,5.5),"pass"),"walk to pass")
 check(await walk_to(p,Vector3(-32,0,6),"yard"),"walk into yard")
 var door_front:Vector3=scene.valley.door_pos+Vector3(sin(1.15),0,cos(1.15))*1.6
 door_front.y=0.0
 check(await walk_to(p,door_front,"door",1600,.7),"walk to house door")
 var ev:=InputEventKey.new(); ev.pressed=true; ev.physical_keycode=KEY_E
 scene.valley._unhandled_input(ev)
 check(scene.valley.door_open,"door opens on E")
 for i in 70:await physics_frame
 check(absf(scene.valley.door_angle)>1.5,"door swung on hinges %.2f"%scene.valley.door_angle)
 check(await walk_to(p,Vector3(-41.3,0,-.2),"inside"),"enter house")
 check(p.global_position.distance_to(Vector3(-41,0,0))<2.2,"inside house")
 check(await walk_to(p,door_front,"out"),"exit house")
 scene.valley._unhandled_input(ev)
 check(not scene.valley.door_open,"door closes on E")
 check(await walk_to(p,Vector3(-32,0,6),"yard again"),"back to yard")
 check(await walk_to(p,Vector3(-44,0,6.5),"north yard"),"around house")
 check(await walk_to(p,Vector3(-52,0,2.8),"west gate"),"through west fence gate")
 check(await walk_to(p,Vector3(-58,0,.5),"meadow road"),"walk road")
 check(await walk_to(p,Vector3(-82,0,-5),"city gate"),"walk to city gate")
 check(await walk_to(p,Vector3(-90,0,-6),"plaza"),"walk to plaza fountain")
 check(await walk_to(p,Vector3(-94,0,-11.5),"around fountain"),"around fountain")
 check(await walk_to(p,Vector3(-106,0,-4),"west gate"),"walk through city")
 check(await walk_to(p,Vector3(-127,0,4.5),"forest"),"walk into forest")
 check(await walk_to(p,Vector3(-150,0,2),"clearing"),"walk to forest clearing")
 # цикл: время идёт, солнце гуляет, ночь наступает, облака дрейфуют
 scene.cycle.elapsed=0.0; scene.cycle.cloud_offset=Vector2.ZERO; scene.cycle.apply()
 scene.cycle.tick(60.0)
 check(scene.cycle.cloud_offset.distance_to(cloud0)>.5,"clouds drift %s"%str(scene.cycle.cloud_offset))
 check(scene.cycle.cloud_alpha>.3,"cloud layer visible")
 check(scene.cycle.sun_dir.distance_to(sun_dir0)>.2,"sun moved along arc")
 var day_energy:float=scene.sun.light_energy
 scene.cycle.tick(110.0) # ~ночь
 print("NIGHT phase %.2f night %.2f sun_e %.2f color %s"%[scene.cycle.phase,scene.cycle.night_factor,scene.sun.light_energy,str(scene.sun.light_color)])
 check(scene.cycle.night_factor>.7,"night falls")
 check(scene.sun.light_energy<day_energy,"moonlight quieter than sun")
 scene.cycle.tick(310.0) # полный круг обратно к старту
 print("CYCLE phase %.3f sun_e %.3f"%[scene.cycle.phase,scene.sun.light_energy])
 check(absf(scene.sun.light_energy-.84)<.05,"cycle returns to start light")
 # F7/F8 множитель поверх цикла
 scene.level=.5; scene.lighting()
 check(absf(scene.sun.light_energy-.42)<.03,"F7 level multiplier works")
 scene.level=1.0; scene.lighting()
 print("FAILURES ",failures)
 quit(failures)
