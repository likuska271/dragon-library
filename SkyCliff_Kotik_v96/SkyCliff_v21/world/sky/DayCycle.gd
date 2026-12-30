extends Node
# Суточный цикл поверх освещения v46. F7/F8/F9 (world.level) — множитель
# в lighting(). Облака дрейфуют в Sunset.gdshader через cloud_offset.
#
# v57: честные траектории. Солнце, большая синяя планета и красная луна
# идут по ОДНОЙ И ТОЙ ЖЕ траектории — одной наклонной окружности неба
# (dir(theta) ниже): восходят из-за горизонта, проходят пик и заходят за
# горизонт физически, ниоткуда не появляются и влево-вправо не виляют
# (азимут монотонно растёт весь круг). Скорость каждого тела неизменна:
# угол растёт строго линейно со временем, без easing и таблиц высоты.
# Солнце — 1 круг за PERIOD (36 минут, медленно). Планета идёт по той же
# траектории в ту же сторону ровно в 2 раза быстрее, поэтому каждый круг
# догоняет солнце ровно на пике пути рассвет->закат и перекрывает его:
# белая ночь-затмение со свечением-короной вокруг тёмного диска планеты,
# а карта в это время становится намного темнее (свет/ambient/небо/туман
# гасятся почти до ночных). Планета восходит утром незадолго после
# старта, видна весь подход к солнцу и заходит днём после затмения.
# Красная луна — та же траектория, ровно в 3 раза быстрее солнца:
# восходит вскоре после заката, красная ночь, заходит до рассвета.
# Световой день ~67% круга (наклон окружности), ночи короткие, красная
# чуть дольше белой. v68: быстрого неба больше нет — скорость смены
# времён убрана совсем (ни F6, ни переключателя), всегда медленные
# сутки 36 минут, скорости тел постоянны.

const PERIOD:float=2160.0 # солнце медленное: полный круг 36 минут
const THETA0:float=0.4486 # угол солнца на старте, 25.7°: высота 30.9°, кадр v46
const PLANET_SPEED:float=2.0 # планета: та же траектория, скорость ровно x2, неизменна
const MOON_SPEED:float=3.0 # красная луна: та же траектория, скорость ровно x3, неизменна
const MOON_PHASE:float=0.6283 # фаза луны +36°: восходит вскоре после заката, пик в полночь
const PLANET_RADIUS_DEG:float=10.0 # радиус диска планеты в шейдере (0.16 рад)
const SUN_RADIUS_DEG:float=3.1 # радиус диска солнца в шейдере
# Базис общей траектории: dir(th)=SIN_D*N+COS_D*(cos th*A+sin th*B).
# A — горизонтальная ось, B наклонена на 35°, окружность сдвинута на
# 20° к оси N, поэтому пик солнца 55°, а день длиннее ночи (67%).
const ORBIT_A:=Vector3(-0.4384,0.0,-0.8988)
const ORBIT_B:=Vector3(-0.7362,0.5736,0.3591)
const ORBIT_N:=Vector3(0.5155,0.8192,-0.2514)
const SIN_D:float=0.3420 # sin(20°)
const COS_D:float=0.9397 # cos(20°)

var world:Node
var speed:float=1.0 # всегда медленное небо: сутки 36 минут; тесты могут заморозить (0.0), в игре не меняется
var elapsed:float=0.0
var phase:float=0.0
var night_factor:float=0.0
var cloud_offset:=Vector2.ZERO
var cloud_alpha:float=0.0
var sun_dir:=Vector3(-.495,.514,-.701)
var planet_dir:=Vector3(.5,-.6,.62).normalized()
var moon_dir:=Vector3(.4,-.5,.6).normalized()
var white_night_factor:float=0.0 # белая ночь: планета перекрывает солнце
var dark_factor:float=0.0 # тёмное время без планеты и луны
var first_night_factor:float=0.0 # ночь от захода солнца
var second_night_factor:float=0.0 # вторая (белая) ночь-затмение
var sun_el_deg:float=30.9
var planet_el_deg:float=-20.0
var moon_el_deg:float=-20.0
var moon_up_factor:float=0.0
var moon_alpha_factor:float=0.0
var moon_raw_el_deg:float=-20.0
var planet_arrival_factor:float=0.0
var eclipse_factor:float=0.0
var red_night_factor:float=0.0
var planet_sep_deg:float=99.0
var planet_alpha_factor:float=0.0
var sun_theta_deg:float=25.7
var planet_theta_deg:float=-38.6
var moon_theta_deg:float=-30.2
var sun_energy:float=.84
var fill_energy:float=.24
var ambient_energy:float=.215
var fog_color:=Color("e1b5c5")
var fog_density:float=.006
var ambient_color:=Color("c4ccfa")
var sky_tint:=Color.WHITE

func setup(w:Node)->void:
 world=w
 apply()

func _process(dt:float)->void:
 tick(dt)

func tick(dt:float)->void:
 elapsed+=dt*speed
 cloud_offset+=Vector2(.032,.011)*dt*speed # дрейф заметно виден, живые облака
 apply()

# Общая траектория всех тел: одна окружность, угол — единственный
# параметр, скорость изменения угла у каждого тела постоянна.
func orbit_dir(theta:float)->Vector3:
 return (ORBIT_N*SIN_D+(ORBIT_A*cos(theta)+ORBIT_B*sin(theta))*COS_D).normalized()

func apply()->void:
 phase=fmod(elapsed/PERIOD,1.0)
 var theta:float=THETA0+TAU*elapsed/PERIOD # солнце: скорость неизменна
 var planet_theta:float=PLANET_SPEED*theta-PI/2.0 # догоняет солнце на пике (theta=90°)
 var moon_theta:float=MOON_SPEED*theta+MOON_PHASE
 sun_theta_deg=rad_to_deg(theta)
 planet_theta_deg=rad_to_deg(planet_theta)
 moon_theta_deg=rad_to_deg(moon_theta)
 sun_dir=orbit_dir(theta)
 planet_dir=orbit_dir(planet_theta)
 moon_dir=orbit_dir(moon_theta)
 sun_el_deg=rad_to_deg(asin(clampf(sun_dir.y,-1.0,1.0)))
 planet_el_deg=rad_to_deg(asin(clampf(planet_dir.y,-1.0,1.0)))
 moon_el_deg=rad_to_deg(asin(clampf(moon_dir.y,-1.0,1.0)))
 moon_raw_el_deg=moon_el_deg
 planet_sep_deg=rad_to_deg(acos(clampf(sun_dir.dot(planet_dir),-1.0,1.0)))
 # затмение из геометрии дисков: полная фаза, когда диск планеты
 # целиком накрывает диск солнца, частичная — пока диски касаются
 eclipse_factor=smoothstep(PLANET_RADIUS_DEG+SUN_RADIUS_DEG,PLANET_RADIUS_DEG-SUN_RADIUS_DEG,planet_sep_deg)
 eclipse_factor*=smoothstep(-2.0,4.0,sun_el_deg)
 white_night_factor=eclipse_factor
 second_night_factor=eclipse_factor
 planet_arrival_factor=smoothstep(-3.0,3.0,planet_el_deg)
 # планета видна всегда, когда физически над горизонтом: никакого
 # проявления по близости к солнцу, только восход/заход за горизонт
 planet_alpha_factor=smoothstep(-1.5,1.5,planet_el_deg)
 # красная ночь: луна над горизонтом и солнце уже зашло
 moon_up_factor=smoothstep(-3.0,3.0,moon_el_deg)
 moon_alpha_factor=smoothstep(-1.5,1.5,moon_el_deg)
 red_night_factor=smoothstep(28.0,44.0,moon_el_deg)*smoothstep(2.0,-6.0,sun_el_deg)
 first_night_factor=smoothstep(0.0,-8.0,sun_el_deg)
 dark_factor=first_night_factor*(1.0-red_night_factor)
 night_factor=maxf(eclipse_factor,maxf(red_night_factor,dark_factor))
 # базовый свет — только от высоты солнца, без фазовых таблиц
 var day_w:float=smoothstep(-4.0,14.0,sun_el_deg)
 var high_w:float=smoothstep(14.0,52.0,sun_el_deg)
 sun_energy=lerpf(0.0,lerpf(.66,1.10,high_w),day_w) # v65: солнце теплее/контрастнее
 fill_energy=lerpf(.04,lerpf(.16,.21,high_w),day_w)
 ambient_energy=lerpf(.05,lerpf(.20,.24,high_w),day_w) # v69: hemisphere её леса, тени не чёрные
 var sun_col:Color=Color("ff9448").lerp(Color("ffd9a0"),smoothstep(0.0,26.0,sun_el_deg))
 ambient_color=Color("3d3a4a").lerp(Color("6f948c"),day_w) # v69: hemiSky #588284 её golden-пресета
 fog_color=Color("34283a").lerp(Color("466355"),day_w) # v69: тёмный лесной туман #1f2d28 референса, читаемо
 fog_density=lerpf(.008,.0052,day_w) # v69: глубина леса как в референсе
 sky_tint=Color(.30,.26,.36).lerp(Color(.80,.87,.85),day_w) # v69: небо приглушено кронами/туманом
 var cloud_tint:Color=Color(.34,.30,.42).lerp(Color("fff1dc"),day_w)
 # белая ночь-затмение: карта намного темнее. Солнечный свет почти
 # полностью перекрыт планетой, остаётся слабый сине-фиолетовый свет
 # короны; ambient/небо/туман уходят в глубокий сине-фиолетовый.
 sun_energy=lerpf(sun_energy,.035,eclipse_factor)
 fill_energy=lerpf(fill_energy,.05,eclipse_factor)
 ambient_energy=lerpf(ambient_energy,.062,eclipse_factor) # v68: белая ночь тёмная, но без чёрного провала
 sun_col=sun_col.lerp(Color("aebfff"),eclipse_factor)
 ambient_color=ambient_color.lerp(Color("3d4a86"),.85*eclipse_factor)
 fog_color=fog_color.lerp(Color("2c3560"),.85*eclipse_factor)
 sky_tint=sky_tint.lerp(Color(.10,.13,.32),.95*eclipse_factor)
 cloud_tint=cloud_tint.lerp(Color(.13,.17,.38),.88*eclipse_factor)
 # красная ночь: тёмно, красные оттенки, свет от красной луны
 sun_energy=lerpf(sun_energy,.10,red_night_factor)
 fill_energy=lerpf(fill_energy,.05,red_night_factor)
 ambient_energy=lerpf(ambient_energy,.07,red_night_factor)
 sun_col=sun_col.lerp(Color("e88a72"),red_night_factor)
 ambient_color=ambient_color.lerp(Color("6a343e"),.8*red_night_factor)
 fog_color=fog_color.lerp(Color("40262e"),.8*red_night_factor)
 sky_tint=sky_tint.lerp(Color(.42,.26,.30),.85*red_night_factor)
 cloud_tint=cloud_tint.lerp(Color(.45,.30,.32),.8*red_night_factor)
 cloud_alpha=.88*(1.0-.45*night_factor) # живые облака сразу, статичных в панораме больше нет
 if world==null:return
 # направленный свет: днём и в затмении — от солнца/короны (та же
 # точка неба), в красную ночь — от луны
 var light_dir:Vector3=sun_dir.slerp(moon_dir,red_night_factor).normalized()
 var sun:DirectionalLight3D=world.sun
 sun.basis=Basis.looking_at(-light_dir,Vector3.UP)
 sun.light_color=sun_col
 sun.light_angular_distance=lerpf(6.0,11.0,maxf(eclipse_factor,red_night_factor))
 sun.shadow_opacity=lerpf(.60,.42,maxf(eclipse_factor,red_night_factor)) # v68: тень не чёрный провал
 var fill:DirectionalLight3D=world.fill
 fill.light_color=Color("b9d8c8").lerp(Color("93a7d8"),night_factor) # v69: teal rim её леса
 world.env.ambient_light_color=ambient_color
 world.lighting()
 var sm:ShaderMaterial=world.sky_mat
 if sm!=null:
  sm.set_shader_parameter("sun_dir",sun_dir)
  # свечение солнца гаснет вместе с перекрытием диском планеты,
  # корона в шейдере рисуется вокруг диска планеты и остаётся яркой
  sm.set_shader_parameter("sun_strength",clampf(sun_energy/.84,0.0,1.25)*smoothstep(-1.5,2.5,sun_el_deg)*(1.0-.92*eclipse_factor))
  sm.set_shader_parameter("sky_tint",sky_tint)
  sm.set_shader_parameter("cloud_offset",cloud_offset)
  sm.set_shader_parameter("cloud_tint",cloud_tint)
  sm.set_shader_parameter("cloud_alpha",cloud_alpha)
  sm.set_shader_parameter("moon_dir",moon_dir)
  sm.set_shader_parameter("moon_alpha",moon_alpha_factor)
  sm.set_shader_parameter("planet_dir",planet_dir)
  sm.set_shader_parameter("planet_alpha",planet_alpha_factor)
  sm.set_shader_parameter("planet_light_dir",sun_dir)
  sm.set_shader_parameter("eclipse",eclipse_factor)
 for lamp in world.flag_lamps:
  if is_instance_valid(lamp):
   lamp.light_energy=.48*(.65+1.1*night_factor)*world.level
