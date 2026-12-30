extends SceneTree
# v57: солнце, синяя планета и красная луна — одна траектория, скорости
# неизменны, планета физически восходит и на пике перекрывает солнце
# (белая ночь, карта намного темнее, корона светится), потом закат и
# красная ночь чуть дольше белой; день длиннее ночей. v68: быстрого
# неба нет, всегда медленные сутки 36 минут.
var failures:int=0
func check(cond:bool,label:String)->void:
 print("OK " if cond else "FAIL ",label)
 if not cond:failures+=1
func at(cycle:Node,theta_deg:float)->void:
 # elapsed, при котором угол солнца равен theta_deg
 cycle.elapsed=(deg_to_rad(theta_deg)-cycle.THETA0)/TAU*cycle.PERIOD
 cycle.apply()
func _initialize()->void:call_deferred("go")
func go()->void:
 var cycle:Node=preload("res://world/sky/DayCycle.gd").new()
 root.add_child(cycle)
 check(preload("res://world/sky/Sunset.gdshader")!=null,"sky shader loads")
 check(cycle.PERIOD>=2160.0,"sun slow, period %.0f s"%cycle.PERIOD)
 # старт утром: солнце 30.9°, планета ещё под горизонтом, ночей нет
 cycle.elapsed=0.0; cycle.apply()
 print("START sun_el %.1f planet_el %.1f sep %.1f"%[cycle.sun_el_deg,cycle.planet_el_deg,cycle.planet_sep_deg])
 check(absf(cycle.sun_el_deg-30.9)<1.0,"morning start sun %.1f"%cycle.sun_el_deg)
 check(cycle.eclipse_factor<.05 and cycle.red_night_factor<.05,"no night at start")
 check(cycle.planet_el_deg<0.0 and cycle.planet_alpha_factor<.05,"planet below horizon at start")
 # планета физически восходит: до восхода невидима, после — видна
 # целиком, хотя до солнца ещё далеко (не проявляется по близости)
 at(cycle,27.0)
 check(cycle.planet_el_deg<0.0 and cycle.planet_alpha_factor<.2,"planet not risen yet, el %.1f alpha %.2f"%[cycle.planet_el_deg,cycle.planet_alpha_factor])
 at(cycle,45.0)
 print("RISE planet_el %.1f sep %.1f alpha %.2f"%[cycle.planet_el_deg,cycle.planet_sep_deg,cycle.planet_alpha_factor])
 check(cycle.planet_el_deg>5.0 and cycle.planet_alpha_factor>.95,"planet risen physically, el %.1f"%cycle.planet_el_deg)
 check(cycle.planet_sep_deg>25.0,"planet far from sun yet visible, sep %.1f"%cycle.planet_sep_deg)
 # пик: планета ровно на солнце, белая ночь, карта намного темнее
 at(cycle,90.0)
 print("PEAK sun_el %.1f sep %.2f eclipse %.2f sun_e %.3f amb %.3f fill %.3f sky %s"%[cycle.sun_el_deg,cycle.planet_sep_deg,cycle.eclipse_factor,cycle.sun_energy,cycle.ambient_energy,cycle.fill_energy,str(cycle.sky_tint)])
 check(cycle.sun_el_deg>50.0,"sun at peak %.1f"%cycle.sun_el_deg)
 check(cycle.planet_sep_deg<1.0,"planet covers sun at peak, sep %.2f"%cycle.planet_sep_deg)
 check(cycle.eclipse_factor>.95 and cycle.white_night_factor>.95,"white night at peak")
 check(cycle.sun_energy<.06,"map much darker: sun energy %.3f"%cycle.sun_energy)
 check(cycle.ambient_energy<.07 and cycle.fill_energy<.07,"map much darker: ambient %.3f fill %.3f"%[cycle.ambient_energy,cycle.fill_energy])
 check(cycle.sky_tint.r<.25 and cycle.sky_tint.g<.3,"sky dark in eclipse %s"%str(cycle.sky_tint))
 # после затмения день продолжается, планета уходит вперёд и заходит
 at(cycle,130.0)
 check(cycle.eclipse_factor<.05 and cycle.sun_el_deg>20.0,"day resumes after eclipse, sun %.1f"%cycle.sun_el_deg)
 at(cycle,165.0)
 check(cycle.planet_el_deg<0.0 and cycle.planet_alpha_factor<.05,"planet set in afternoon, el %.1f"%cycle.planet_el_deg)
 check(cycle.sun_el_deg>5.0,"sun still up after planet set %.1f"%cycle.sun_el_deg)
 # закат, красная ночь, рассвет
 at(cycle,258.0)
 print("RED sun_el %.1f moon_el %.1f red %.2f amb %.3f"%[cycle.sun_el_deg,cycle.moon_el_deg,cycle.red_night_factor,cycle.ambient_energy])
 check(cycle.sun_el_deg<0.0,"sun set before red night")
 check(cycle.red_night_factor>.9,"red night full %.2f"%cycle.red_night_factor)
 check(cycle.moon_el_deg>25.0 and cycle.moon_alpha_factor>.9,"red moon high, el %.1f"%cycle.moon_el_deg)
 check(cycle.eclipse_factor<.05,"no eclipse in red night")
 at(cycle,340.0)
 check(cycle.red_night_factor<.05 and cycle.sun_el_deg>0.0,"dawn after red night, sun %.1f"%cycle.sun_el_deg)
 # одна траектория: все тела на одной окружности (dot с осью постоянен),
 # скорости неизменны (угловой шаг за равное время одинаков весь круг,
 # планета ровно x2, луна ровно x3), азимут монотонно растёт (без виляния)
 var plane_ok:=true; var speed_ok:=true; var az_ok:=true
 var prev_sun:=Vector3.ZERO; var prev_planet:=Vector3.ZERO; var prev_moon:=Vector3.ZERO
 var prev_az:=-999.0; var az_unwrapped:=0.0; var first:=true
 var sun_step:=0.0; var planet_step:=0.0; var moon_step:=0.0
 for i in 73:
  at(cycle,25.7+float(i)*5.0)
  for d in [cycle.sun_dir,cycle.planet_dir,cycle.moon_dir]:
   if absf(d.dot(cycle.ORBIT_N)-cycle.SIN_D)>.002:plane_ok=false
  var az:=atan2(cycle.sun_dir.x,cycle.sun_dir.z)
  if first:
   az_unwrapped=az
  else:
   var da:=wrapf(az-prev_az,-PI,PI)
   if da<-.001:az_ok=false
   az_unwrapped+=da
   var ss:=acos(clampf(prev_sun.dot(cycle.sun_dir),-1.0,1.0))
   var ps:=acos(clampf(prev_planet.dot(cycle.planet_dir),-1.0,1.0))
   var ms:=acos(clampf(prev_moon.dot(cycle.moon_dir),-1.0,1.0))
   if sun_step==0.0:
    sun_step=ss; planet_step=ps; moon_step=ms
   elif absf(ss-sun_step)>.0005 or absf(ps-planet_step)>.0005 or absf(ms-moon_step)>.0005:
    speed_ok=false
  prev_az=az; prev_sun=cycle.sun_dir; prev_planet=cycle.planet_dir; prev_moon=cycle.moon_dir
  first=false
 print("STEP sun %.4f planet %.4f moon %.4f rad per 5deg"%[sun_step,planet_step,moon_step])
 check(plane_ok,"sun/planet/moon on same trajectory circle")
 check(speed_ok,"constant speeds all cycle")
 check(absf(planet_step/sun_step-2.0)<.02,"planet speed exactly 2x sun %.2f"%(planet_step/sun_step))
 check(absf(moon_step/sun_step-3.0)<.02,"moon speed exactly 3x sun %.2f"%(moon_step/sun_step))
 check(az_ok,"azimuth monotonic, no left-right wiggle")
 # длительности: белая и красная ночи близкие, красная чуть дольше,
 # световой день длиннее обеих ночей
 var white_t:=0.0; var red_t:=0.0; var day_t:=0.0; var steps:=1440
 for i in steps:
  cycle.elapsed=float(i)/float(steps)*cycle.PERIOD; cycle.apply()
  white_t+=cycle.eclipse_factor/steps
  red_t+=cycle.red_night_factor/steps
  if cycle.night_factor<.5 and cycle.sun_el_deg>0.0:day_t+=1.0/steps
 print("DUR white %.3f red %.3f day %.3f of cycle"%[white_t,red_t,day_t])
 check(white_t>.04 and white_t<.14,"white night duration %.3f"%white_t)
 check(red_t>white_t*.8 and red_t<white_t*2.2,"red night close, a bit longer %.3f vs %.3f"%[red_t,white_t])
 check(day_t>white_t+red_t,"daylight longer than both nights %.3f"%day_t)
 # затмение повторяется на следующем пике
 at(cycle,450.0)
 check(cycle.eclipse_factor>.95,"eclipse again next peak")
 # v68: быстрого неба нет — по умолчанию медленные сутки 36 минут,
 # переключателя скорости не существует, время идёт 1:1
 var slow_cycle:Node=preload("res://world/sky/DayCycle.gd").new()
 root.add_child(slow_cycle)
 check(slow_cycle.speed==1.0,"slow sky by default, speed %.2f"%slow_cycle.speed)
 check(absf(slow_cycle.PERIOD-2160.0)<.1,"day is 36 minutes, period %.0f s"%slow_cycle.PERIOD)
 check(not slow_cycle.has_method("toggle_fast"),"no fast-sky toggle")
 slow_cycle.elapsed=0.0; slow_cycle.tick(60.0)
 check(absf(slow_cycle.elapsed-60.0)<.001,"60 s real = 60 s sky, elapsed %.3f"%slow_cycle.elapsed)
 print("FAILURES ",failures)
 quit(failures)
