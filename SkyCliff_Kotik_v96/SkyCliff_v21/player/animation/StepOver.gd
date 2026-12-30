extends RefCounted
const S=preload("res://player/animation/PoseMath.gd")
const MAX_RISE=.45
var active=false
var phase=0.
var duration=.5
var height=0.
var lead="L"
var count=0
var lift_max=0.
var previous_floor=0.
var root_offset=0.
var visual_active=false
var visual_start=0.
var visual_end=0.
var lift_t=0.
var lift_duration=.45
var sample_floor=false
var support_t=0.
var support_y=0.
var support_dir=Vector3.ZERO
var support_face=Vector3.ZERO
func cancel():
 active=false
 phase=0.
 sample_floor=false
 root_offset=0.
 visual_active=false
 support_t=0.
func visual_y():
 var u=clampf(lift_t/lift_duration,0.,1.)
 return lerpf(visual_start,visual_end,smoothstep(0.,1.,u))
func tick(actor,dt):
 support_t=maxf(0.,support_t-dt)
 # Визуальный подъём тела/камеры: физика поднимает капсулу сразу, а высота
 # тела/цели камеры идёт абсолютным smoothstep-ом от старой земли к верху
 # уступа за время шага (производная 0 на старте/финише). root_offset —
 # разница с капсулой, поэтому оседание на 0.012 и подъём по углу капсулы
 # не добавляют рывков к визуальной высоте.
 if visual_active:
  lift_t+=dt
  root_offset=visual_y()-actor.global_position.y
  if lift_t>=lift_duration:
   # капсула на медленной скорости ещё катится по углу уступа ниже верха:
   # держим визуальную высоту, пока она не выйдет наверх, без сброса offset
   if actor.global_position.y>=visual_end-.008 or actor.global_position.y<visual_end-.12 or lift_t>=lift_duration+.7:
    visual_active=false
    if absf(root_offset)<=.01:root_offset=0.
 elif root_offset!=0.:
  # прыжок/подкат посреди подъёма: offset плавно сходит на нет
  root_offset*=exp(-dt*8.)
  if absf(root_offset)<.001:root_offset=0.
 if active:
  phase+=dt/duration
  if phase>=1.:
   active=false
   phase=1.
func probe(actor,v,dt):
 var up=Vector3.UP
 var dir=v.normalized()
 var origin=actor.global_position
 var reach=.42+clampf(v.length()*.13,.22,.71)
 # лучи на нескольких высотах: настил мостика висит над землёй,
 # низкий луч проходил под ним и чар упирался капсулой в край
 var rise=0.
 var face=Vector3.ZERO
 var found=false
 for h in [.05,.14,.20,.26,.34,.42]:
  var line=origin+up*h
  var front=actor.ray(line,line+dir*reach)
  if front.is_empty() or front.normal.dot(dir)>-.57:continue
  var sample=front.position+dir*.10
  var top=actor.ray(sample+up*(MAX_RISE+.05),sample-up*.04)
  if top.is_empty() or top.normal.y<.80:continue
  var r=top.position.y-origin.y
  if r<.032 or r>MAX_RISE:continue
  if not actor.free_at(top.position+dir*.09):continue
  rise=r;face=front.position;found=true;break
 if not found:return
 if not active:
  var sk=actor.model.get_node("Char/Skeleton3D")
  var l=S.gp(sk,"Foot.L").origin
  var r=S.gp(sk,"Foot.R").origin
  lead="L" if l.y>r.y or (abs(l.y-r.y)<.018 and l.z>r.z) else "R"
  previous_floor=actor.global_position.y
  sample_floor=true
  duration=clampf(1.13/v.length(),.32,.56)
  height=rise
  active=true
  phase=0.
  count+=1
 var motion=v*dt
 if not actor.test_move(actor.global_transform,motion):return
 var high=actor.global_transform.translated(up*(rise+.012))
 if actor.test_move(actor.global_transform,up*(rise+.012)) or actor.test_move(high,motion):return
 actor.global_position.y+=rise+.012
 # иначе физическая интерполяция ещё кадр тянет модель/камеру от старой
 # высоты, а root_offset уже гасит скачок — получается провал вниз
 actor.reset_physics_interpolation()
 actor.floor_snap_length=.325
 # Подъём мгновенный, а центр капсулы ещё не над уступом: без поддержки
 # чар становится airborne, гравитация роняет его на угол раньше, чем
 # медленная скорость донесёт капсулу через край (на беге успевал).
 # Держим высоту, пока пол не поймается наверху; отмена — прыжок/разворот.
 support_y=actor.global_position.y
 support_dir=dir
 support_face=face
 support_t=.6
func hold(actor):
 if support_t<=0.:return false
 if actor.in_jump or actor.climbing or actor.sliding:
  support_t=0.
  return false
 if actor.velocity.slide(Vector3.UP).dot(support_dir)<=.02:return false
 # Как только верх уступа оказался под передней частью капсулы — отпускаем:
 # чар оседает на 0.012 и пол ловится как раньше, без долгого зависания
 # на беге. Прошёл грань на 0.25, а верха под капсулой нет (узкий уступ) —
 # тоже отпускаем, дальше обычное падение за край.
 var ahead=actor.global_position+support_dir*.18
 ahead.y=support_y
 var top=actor.ray(ahead+Vector3.UP*.06,ahead-Vector3.UP*.10)
 if (not top.is_empty() and top.normal.y>.80 and top.position.y>support_y-.06) or (actor.global_position-support_face).dot(support_dir)>.25:
  support_t=0.
  return false
 actor.floor_snap_length=.325
 if actor.global_position.y<support_y:actor.global_position.y=support_y
 return true
func after_move(actor,dt):
 if not sample_floor:return
 if actor.in_jump or actor.climbing or actor.sliding:
  # позу шага прекращаем; root_offset камеры сойдёт на нет в tick
  active=false
  sample_floor=false
  support_t=0.
  visual_active=false
  return
 var dy=actor.global_position.y-previous_floor
 var visual_before=previous_floor+root_offset
 previous_floor=actor.global_position.y
 if actor.is_on_floor():support_t=0.
 if dy>.025:
  visual_start=visual_before
  visual_end=actor.global_position.y-.012
  lift_t=0.
  lift_duration=clampf(duration*.95,.34,.54)
  visual_active=true
 if visual_active:
  if actor.is_on_floor():visual_end=maxf(visual_end,actor.global_position.y)
  root_offset=visual_y()-actor.global_position.y
 if not active and not visual_active and absf(root_offset)<.001:cancel()
func pose(sk):
 var hips=sk.find_bone("Hips")
 var pos=sk.get_bone_pose_position(hips)
 var roll=sin(PI*phase)
 pos.y+=root_offset-roll*.032
 pos.x+=(.025 if lead=="R" else -.025)*sin(TAU*phase)
 sk.set_bone_pose_position(hips,pos)
 for side in ["L","R"]:
  var first=side==lead
  var t=clampf((phase-(0. if first else .405))/.595,0.,1.)
  if t<=0. or t>=1.:continue
  var ease=pow(sin(PI*t),2)
  var foot="Foot."+side
  var ankle=S.gp(sk,foot)
  var goal=ankle.origin
  goal.y=lerpf(goal.y,maxf(goal.y,.081+height+.083+minf(0.,root_offset)),ease)
  goal.z+=ease*lerpf(.045,.127,t)
  lift_max=maxf(lift_max,goal.y-ankle.origin.y)
  S.ik(sk,"Thigh."+side,"Shin."+side,foot,goal,Vector3(.12 if side=="L" else -.12,0,1))
  S.set_basis(sk,foot,Basis(Vector3.RIGHT,-.16*ease)*ankle.basis)

