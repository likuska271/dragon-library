extends CharacterBody3D
var hp=90
var blood_kind="red" # красная кровь кабанов
var girth=.45
var hero
var yard
var body
var snout
var muzzle=CollisionShape3D.new()
var feet=[]
var state="graze"
var clock=0.
var phase=0.
var speed=0.
var home
var bar=Label3D.new()
var stun=0.
var turn_rate=0.
# v68: чарж по прямой в камень -> оглушение со звёздочками, уязвимое окно;
# без оглушения вблизи кабан рвёт и мечет (быстрый боданок, высокий урон)
var charge_dir=Vector3.FORWARD # направление чаржа фиксируется на старте
var dazed_t=0. # оставшееся оглушение после удара о камень
var gore_cd=0. # кулдаун яростного боданка вблизи
var eyes=[] # светящиеся глаза (v91, позиция исправлена в v92)
var tamed=false # v96: приручённый — следует за героем в своём же процессе
var ground_fn:Callable # v96: высота земли долины (берег: в глубокую воду не идёт)
var stars=[] # звёздочки над головой в оглушении
var star_ring # тонкая полосочка-кольцо, по которой кружат звёздочки
const STAR_RING_R=.30 # радиус круга звёздочек
const STAR_RING_TILT=.30 # наклон круга, как в мультиках
const STAR_CENTER=Vector3(0,1.42,.95) # центр круга над головой
const DAZE_TIME=3.6
const DAZE_DAMAGE_MULT=2.0 # по оглушённому урон проходит усиленный
func piece(parent,mesh,pos):
 var m=MeshInstance3D.new()
 m.mesh=mesh
 m.position=pos
 parent.add_child(m)
 return m
func _ready():
 home=position
 collision_layer=4
 collision_mask=7
 floor_snap_length=.25
 var shape=CollisionShape3D.new()
 shape.name="Hull"
 shape.shape=CapsuleShape3D.new()
 shape.shape.radius=.42
 shape.shape.height=1.1
 shape.position.y=.55
 add_child(shape)
 # v87: кабан — её Meshy-модель целиком (статичная, без скелета):
 # движение продаём покачиванием/наклоном тела целиком, механика
 # чаржа/оглушения о камень-стену-дерево прежняя.
 body=Node3D.new(); add_child(body)
 # v90: кабан больше не картонный — Meshy-меш разрезан шейдером
 # (SplitMesh) на тело и 4 ноги на пивотах в бёдрах: ноги реально
 # шагают рысью, в чарже — галопом (передняя пара вместе с задней),
 # в wind передняя нога роет землю. Раньше feet были пустыми узлами.
 var SplitMesh=preload("res://actors/v83/SplitMesh.gd")
 var parts=[{"pivot":Vector3.ZERO,"mode":0,"cut":-0.30}]
 for zsign in [-1.0,1.0]: # задние, потом передние (как feet раньше)
  for sx in [-1.0,1.0]:
   var pz:float=-.78 if zsign<0.0 else .10
   parts.append({"pivot":Vector3(sx*.15,.25,pz),"mode":1,"cut":-0.24,"x_sign":sx,"z_split":-0.34,"z_sign":zsign})
 var pivots=SplitMesh.build(body,"res://actors/boar/MeshyBoar.glb",1.05,Vector3(0,.54,0),parts)
 feet=[pivots[1],pivots[2],pivots[3],pivots[4]]
 # v91: глаза светятся янтарным; v92: сферы стояли в ушах
 # (±.19,.72,.62 — рендер крупно показал), настоящие глаза модели
 # ниже и впереди: (±.12,.615,.75), проверено рендером спереди/сбоку
 var eye_mat=StandardMaterial3D.new()
 eye_mat.albedo_color=Color("ffe2b0"); eye_mat.emission_enabled=true
 eye_mat.emission=Color("ff8a1e"); eye_mat.emission_energy_multiplier=6.0
 eye_mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED; eye_mat.disable_fog=true
 for sx in [-1.0,1.0]:
  var eye=MeshInstance3D.new(); var sm=SphereMesh.new()
  sm.radius=.03; sm.height=.06; sm.radial_segments=12; sm.rings=8
  eye.mesh=sm; eye.material_override=eye_mat
  eye.name="GlowingEye"; eye.position=Vector3(sx*.12,.615,.75); eye.scale=Vector3(.6,1,1)
  var glow=OmniLight3D.new()
  glow.light_color=Color("ff8a1e"); glow.light_energy=.12
  glow.omni_range=.7; glow.omni_attenuation=1.6; glow.shadow_enabled=false
  eye.add_child(glow); body.add_child(eye); eyes.append(eye)
 # v75: голова жёстко встроена в тело. Этот трансформ задаётся один раз
 # и больше НИКОГДА не меняется ни в одном состоянии: раньше snout
 # поворачивался отдельно (кивок до .35, взгляд до ±.44, в wind .39),
 # задний край головы выходил из силуэта тела и открывался клин/шов на
 # шее — кабан выглядел сломанным, голова отходила от тела. Вся
 # выразительность теперь только телом целиком (наклон/крен/доворот),
 # ногами и звёздочками; уши и хвост — часть мешей, отдельных нет.
 snout=Node3D.new(); snout.position=Vector3(0,.7,.55); body.add_child(snout)
 muzzle.name="Muzzle"
 muzzle.shape=CapsuleShape3D.new()
 muzzle.shape.radius=.235
 muzzle.shape.height=.84 # v70: кончик капсулы чуть впереди видимого рыла
 add_child(muzzle)
 update_muzzle()
 add_child(bar)
 bar.position.y=1.65
 bar.billboard=BaseMaterial3D.BILLBOARD_ENABLED
 bar.font_size=24
 bar.modulate=Color("ff9766")
 bar.visible=false
 phase=randf()*6.
 # полосочка: тонкое полупрозрачное кольцо по орбите звёздочек
 star_ring=MeshInstance3D.new()
 var torus=TorusMesh.new()
 torus.inner_radius=STAR_RING_R-.012; torus.outer_radius=STAR_RING_R+.012
 torus.rings=48; torus.ring_segments=6
 star_ring.mesh=torus
 var ring_mat=StandardMaterial3D.new()
 ring_mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
 ring_mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
 ring_mat.albedo_color=Color(1.,.85,.35,.45)
 ring_mat.no_depth_test=false
 star_ring.material_override=ring_mat
 star_ring.position=STAR_CENTER
 star_ring.rotation.x=STAR_RING_TILT
 star_ring.visible=false
 add_child(star_ring)
 for i in 3:
  var star=Label3D.new(); star.text="★"; star.font_size=64
  star.pixel_size=.0027; star.billboard=BaseMaterial3D.BILLBOARD_ENABLED
  star.modulate=Color("ffd94a"); star.outline_size=10
  star.outline_modulate=Color("7a4a00"); star.visible=false
  add_child(star); stars.append(star)
func update_muzzle():
 var local=body.transform*snout.transform
 muzzle.transform=local*Transform3D(Basis(Vector3.RIGHT,PI*.5),Vector3(0,-.078,.355))
func enter(s):
 state=s
 clock=0.
func hurt(amount):
 if hp<=0:return
 if state=="dazed" and not tamed:amount*=DAZE_DAMAGE_MULT # уязвимое окно: бить сейчас
 hp=max(0,hp-amount)
 stun=.21
 if hp==0:
  die()
 elif tamed:
  pass # v96: приручённый не агрится и не уходит в recover от удара
 elif state=="dazed":
  pass # удары не выводят из оглушения раньше времени
 else:
  enter("recover")
func die():
  # v73: смерть одним путём. Раньше кабан, добившийся об камень,
  # оставался стоять оглушённым с hp=0: crash_into_rock звал
  # hurt(0), а hurt сразу возвращался по hp<=0.
  if state=="dead":return
  hp=0; speed=0.; velocity=Vector3.ZERO; stun=0.
  enter("dead")
  if yard and yard.has_method("on_death"):yard.on_death(home)
  muzzle.set_deferred("disabled",true)
  var hull=get_node("Hull") as CollisionShape3D
  hull.shape.height=1.86
  hull.rotation.x=PI*.5
  hull.position=Vector3(0,.42,.08)
  bar.visible=false
  set_stars_visible(false)
  var t=create_tween().set_parallel()
  t.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
  t.tween_property(body,"rotation:z",1.56,.5)
  # v75: остаточный наклон/доворот тела от состояния (graze/charge/stun)
  # не должен оставаться на трупе — сводим в ноль тем же переворотом
  t.tween_property(body,"rotation:x",0.,.5)
  t.tween_property(body,"rotation:y",0.,.5)
  t.tween_property(body,"position",Vector3(.62,.36,0),.5)
  # v72: не табуреткой — верхние ноги (сторона +x, после переворота
  # сверху) складываем ближе к земле, нижние поджимаем, морду к земле
  var start_bases=[]
  var target_bases=[]
  for i in 4:
   start_bases.append(feet[i].basis)
   var upper=i%2==1
   var front=i>=2
   var fold=-1.18 if upper else 0.30
   var bend=(0.38 if front else -0.34) if upper else (-0.22 if front else 0.20)
   target_bases.append(Basis.from_euler(Vector3(bend,0,fold)))
  var start_pos=[]
  for i in 4:start_pos.append(feet[i].position)
  t.tween_method(func(u:float):
   for i in 4:
    feet[i].basis=start_bases[i].slerp(target_bases[i],u)
    var rest=start_pos[i]; rest.y=.25 # не зависать на подъёме шага
    feet[i].position=start_pos[i].lerp(rest,u),0.0,1.0,.62)
  # v75: морда к земле только переворотом тела целиком (rotation.z и
  # position выше), голова относительно тела не двигается вообще —
  # раньше тут ещё твинились snout rotation/position и голова в смерти
  # дополнительно отходила от тела
func t_daze():return clock
func set_stars_visible(v):
 for star in stars:star.visible=v
 if star_ring:star_ring.visible=v
func crash_into_rock():
 # врезался на чарже в большой камень: звёздочки, не ку-ку, окно для ударов
 hp=max(0,hp-10)
 speed=0.
 velocity=Vector3.ZERO
 # v70: отскок назад от камня — рыло не остаётся внутри/впритык к мешу,
 # оглушённый стоит с видимым зазором перед камнем
 position-=charge_dir.slide(Vector3.UP).normalized()*.12
 dazed_t=DAZE_TIME
 enter("dazed")
 set_stars_visible(true)
 if hp==0:die() # добился об камень — обычная смерть
func tame():
 # v96: раньше приручение выключало _physics_process целиком и кабан
 # ехал за героем статуэткой с замороженными ногами (а оглушённый —
 # со звёздочками навсегда). Теперь состояние follow внутри процесса:
 # ноги шагают по скорости, тело качается, звёздочки/HP прячутся.
 tamed=true
 set_meta("tamed",true)
 dazed_t=0.
 stun=0.
 speed=0.
 velocity=Vector3.ZERO
 set_stars_visible(false)
 bar.visible=false
 enter("follow")
func follow_step(dt):
 clock+=dt
 stun=max(0.,stun-dt)
 bar.visible=false
 set_stars_visible(false)
 var delta=(hero.position-position).slide(Vector3.UP)
 var dist=delta.length()
 var desired=0.
 if dist>2.8:
  var error=wrapf(atan2(delta.x,delta.z)-rotation.y,-PI,PI)
  turn_rate=move_toward(turn_rate,clampf(error*10.,-5.,5.),dt*39.)
  desired=minf(4.2,dist*1.3)*smoothstep(-.15,.84,basis.z.dot(delta.normalized()))
 else:
  turn_rate=move_toward(turn_rate,0.,dt*39.)
 # берег: как раньше при телепорте — в глубокую воду не заходит, ждёт
 if desired>0. and ground_fn.is_valid():
  var ahead=position+basis.z*maxf(speed,desired)*dt
  if float(ground_fn.call(ahead.x,ahead.z))+.15<=-.8:desired=0.
 rotation.y+=turn_rate*dt
 speed=move_toward(speed,desired,dt*(19. if desired>0 else 31.))
 velocity=basis.z*speed+Vector3.DOWN*2.
 move_and_slide()
 # та же анимация, что у дикого: рысь диагональными парами по скорости,
 # в покое амплитуда в ноль — ноги нейтральны под телом
 phase+=dt*(2.+abs(speed)*2.65+abs(turn_rate)*2.35)
 var gait=min(1.,abs(speed)*.6+abs(turn_rate)*.14)
 var offsets=[0,PI,PI,0]
 for i in 4:
  var a=phase+offsets[i]
  feet[i].basis=Basis(Vector3.RIGHT,sin(a)*.59*minf(1.,abs(speed)*.6))
  feet[i].position.y=.25+max(0.,cos(a))*.086*gait
 body.position.y=.018*sin(phase)+gait*(.035+.045*abs(sin(phase)))
 var pitch=-stun*1.35+gait*.04*sin(phase)
 body.rotation.x=lerpf(body.rotation.x,pitch,min(1.,dt*14))
 body.rotation.z=lerpf(body.rotation.z,-turn_rate*.018,1.-exp(-dt*9.))
 turn_steps(dt,false)
 update_muzzle()
func _physics_process(dt):
 if hp<=0:return
 if tamed:
  follow_step(dt)
  return
 clock+=dt
 stun=max(0.,stun-dt)
 var delta=(hero.position-position).slide(Vector3.UP)
 var dist=delta.length()
 var blocked=yard!=null and not yard.open and (hero.position.x-13)*(position.x-13)<0
 var aggro=not blocked and dist<9.5 and (yard==null or hero.position.x>8) and not hero.climbing
 var target=delta if aggro else (home-position).slide(Vector3.UP)
 bar.visible=aggro or state=="dazed" or (hp<90 and dist<12)
 bar.position.y=2.08 if state=="dazed" else 1.65
 bar.text="★ оглушён ★" if state=="dazed" else ("♥  "+str(hp)+("  !" if state=="wind" else "")) # wind — телеграф чаржа
 var limit=6.9 if aggro else 3.4
 if state=="wind":
  limit=4.8*(1.-smoothstep(.54,.87,clock))
  target+=hero.velocity.slide(Vector3.UP).limit_length(4.)*.115
 if state=="charge" or state=="dazed":limit=0. # чарж строго по прямой, оглушённый не крутится
 if state=="recover":limit=5.3*smoothstep(.17,.43,clock)
 var error=wrapf(atan2(target.x,target.z)-rotation.y,-PI,PI) if target.length()>.12 else 0.
 turn_rate=move_toward(turn_rate,clampf(error*10.,-limit,limit),dt*39.)
 turn_rate=clampf(turn_rate,-limit,limit)
 rotation.y+=turn_rate*dt
 var desired=0.
 match state:
  "graze":
   if aggro:enter("chase")
   elif target.length()>.5:desired=1.5
  "chase":
   if not aggro:enter("graze")
   elif dist<4.9 and basis.z.dot(delta.normalized())>.93:enter("wind")
   else:desired=3.35*smoothstep(-.15,.84,basis.z.dot(delta.normalized()))
  "wind":
   if not aggro:enter("graze")
   elif clock>.76 and basis.z.dot(delta.normalized())<.24:enter("chase")
   elif clock>.95:
    charge_dir=basis.z.slide(Vector3.UP).normalized() # прямая чаржа зафиксирована: уворачивайся за камень
    enter("charge")
   elif clock<.4:desired=-.48
  "charge":
   desired=8.6
   if dist<1.56 and abs(hero.position.y-position.y)<.8 and delta.dot(charge_dir)>0 and not blocked:
    hero.shove(charge_dir,5.7,26.) # боднул на скорости — большой отлёт и больно
    speed=0.
    enter("recover")
   elif clock>1.18 or (clock>.35 and delta.dot(charge_dir)<-2.2) or blocked:enter("recover")
  "dazed":
   desired=0.
   dazed_t=max(0.,DAZE_TIME-clock)
   if clock>=DAZE_TIME:
    set_stars_visible(false)
    enter("recover") # пришёл в себя — дальше снова опасен
  "recover":
   if clock>1.72:enter("graze")
 if state=="recover" or state=="dazed":desired=0.
 # вблизи без оглушения кабан рвёт и мечет: быстрый боданок, высокий урон —
 # подходить бить можно только в окно оглушения или с дистанции чаржа
 gore_cd=max(0.,gore_cd-dt)
 if aggro and state in ["chase","graze","recover","wind"] and dist<2.05 and gore_cd<=0. and basis.z.dot(delta.normalized())>.55:
  gore_cd=1.25
  hero.shove(basis.z,3.4,34.)
 speed=move_toward(speed,desired,dt*(19. if desired>0 else 31.))
 # Pivot around the hindquarters. Let move_and_slide handle the swept arc.
 var pivot=(1.-smoothstep(.6,3.,absf(speed)))*turn_rate*smoothstep(.15,.64,target.length())
 var run_dir=charge_dir if state=="charge" else basis.z
 velocity=run_dir*(speed+.064*absf(pivot))+basis.x*(.195*pivot)+Vector3.DOWN*2.
 if blocked and yard and yard.blocked and yard.panel_distance(position,yard.hinge.rotation.y)<.8:
  var away=(position-yard.hinge.position).slide(Vector3.UP).normalized()
  velocity=away*3.4+Vector3.DOWN*2.
 move_and_slide()
 if state=="charge" and speed>4.:
  # v70: камень теперь коллайдером по мешу, его грань может быть пологим
  # клином (не "стена" для move_and_slide) — удар ловим по любому контакту
  # с камнем, чья нормаль навстречу чаржу, а не только is_on_wall
  for i in get_slide_collision_count():
   var hit=get_slide_collision(i)
   var col=hit.get_collider()
   if col and (col.has_meta("boar_rock") or col.has_meta("boar_obstacle")) and hit.get_normal().dot(charge_dir)<-.35:
    crash_into_rock(); break # v86: камень, стена дома или дерево — оглушение
  if state=="charge" and is_on_wall():
   var wn=get_wall_normal()
   if wn.dot(charge_dir)<-.35:crash_into_rock() # v86: стена лоб в лоб
   else:enter("recover")
 phase+=dt*(2.+abs(speed)*2.65+abs(turn_rate)*2.35)
 var paw=state=="wind"
 var gait=min(1.,abs(speed)*.6+abs(turn_rate)*.14)
 # v90: рысь диагональными парами, в чарже галоп — задняя пара
 # вместе, передняя вместе, тело качается в такт галопу
 var offsets=[0,0,PI,PI] if state=="charge" else [0,PI,PI,0]
 for i in 4:
  var a=phase+offsets[i]
  var amp=.78 if state=="charge" else .59
  feet[i].basis=Basis(Vector3.RIGHT,sin(a)*amp*minf(1.,abs(speed)*.6))
  feet[i].position.y=.25+max(0.,cos(a))*(.11 if state=="charge" else .086)*gait
  if paw and i==2:
   feet[i].rotation.x=.55*sin(clock*21)
   feet[i].position.y+=.09*max(0.,cos(clock*21))
 body.position.y=.018*sin(phase)+gait*(.035+.045*abs(sin(phase)))
 # v75: голова неподвижна относительно тела (см. _ready). Кивок на
 # пастбище, опущенная морда в wind, таранная поза в charge и отшатывание
 # от удара — наклон ВСЕГО тела; взгляд на цель — доворот тела в
 # turn_steps (body.rotation.y), как у настоящего кабана с жёсткой шеей.
 var pitch=-stun*1.35
 if paw:pitch+=.1
 elif state=="graze":pitch+=(.05+.03*sin(phase)+.13*pow(maxf(0.,sin(clock*.7+phase)),3.))*(1.-gait*.7) # роет землю рылом
 elif state=="charge":pitch+=.045+gait*.11*sin(phase) # галоп: нос вверх-вниз
 elif state=="chase":pitch+=gait*.04*sin(phase)
 body.rotation.x=lerpf(body.rotation.x,pitch,min(1.,dt*14))
 body.rotation.z=lerpf(body.rotation.z,-turn_rate*.018+(.025*sin(clock*19) if paw else 0.),1.-exp(-dt*9.))

 if state=="dazed":
  var ring_basis=Basis(Vector3.RIGHT,STAR_RING_TILT)
  for i in stars.size():
   var a=t_daze()*3.4+float(i)*TAU/3.
   stars[i].position=STAR_CENTER+ring_basis*Vector3(cos(a)*STAR_RING_R,0,sin(a)*STAR_RING_R)
  body.rotation.z=sin(clock*7.)*.06 # качается всем телом, голова с ним
  body.rotation.x=sin(clock*5.1)*.035
 turn_steps(dt,paw)
 update_muzzle()

var plants=[null,null,null,null]
var turning=0.
var stride_angle=0.
func turn_steps(dt,paw):
 var rate=absf(turn_rate)
 var weight=smoothstep(.22,2.4,rate)*(1.-smoothstep(1.7,4.,absf(speed)))
 turning=move_toward(turning,weight,dt*9.)
 body.rotation.y=lerpf(body.rotation.y,clampf(turn_rate*.026,-.14,.14),1.-exp(-12.*dt))
 if turning<=.001:
  plants.fill(null)
  return
 stride_angle+=dt*(6.+rate*3.65)
 for i in 4:
  var leg=feet[i]
  var rest=leg.position
  rest.y=0.
  var floor_point=body.to_global(rest)
  floor_point.y=global_position.y
  var cycle=fposmod(stride_angle+([0.,PI,PI,0.][i]),TAU)
  if plants[i]==null:plants[i]=floor_point
  if paw and i==2:
   plants[i]=floor_point
   continue
  var lift=0.
  if cycle<PI:
   # The landing leads the body. The opposite diagonal stays planted in world space.
   var lead=.84/(6.+3.65*rate)
   var goal=global_position+basis*rest.rotated(Vector3.UP,turn_rate*lead)+velocity.slide(Vector3.UP)*lead
   var advance=dt*(6.+3.65*rate)
   plants[i]=plants[i].lerp(goal,minf(1.,advance/maxf(.001,PI-cycle)))
   lift=sin(cycle)*(.119 if i>=2 else .091)
  var offset=(plants[i]-floor_point).limit_length(.31)
  var target=body.to_local(floor_point+offset+Vector3.UP*lift)
  var delta=target-leg.position
  var planted=Basis(Quaternion(Vector3.DOWN,delta.normalized()))
  leg.basis=leg.basis.slerp(planted,turning).scaled_local(Vector3(1.,lerpf(1.,clampf(delta.length()/.28,.85,1.11),turning),1.))
