extends "res://player/animation/PoseMath.gd"
# Удар мечом: замах из-за правого плеча, диагональный рубящий вниз-влево,
# проводка и возврат в стойку. Клип собирается при запуске, Boy.glb не меняется.
# Координаты персонажа: +Z вперёд, -X его правая сторона.
const NAME:="SwordAttack"
const LENGTH:=1.25
const HIT_TIME:=0.57
# время, поворот корпуса (град), наклон, смещение таза, кисть правая, направление клинка, кисть левая, шаг левой, сквозной ключ (1) или плавный (0)
# Замах с медленной выдержкой, рубящий удар за ~0,1 с, пролёт и осадка.
const KEYS:=[
 [0.00,-15.0, 0.0,Vector3(0,0,0),        Vector3(-.40,1.30,.06), Vector3(-.2,.9,-.2),  Vector3(.27,1.05,.14), 0.0, 0],
 [0.24,-30.0,-4.0,Vector3(-.02,-.02,-.03),Vector3(-.42,1.45,-.02),Vector3(-.3,.8,-.52), Vector3(.18,1.20,.27), 0.2, 1],
 [0.37,-40.0,-7.0,Vector3(-.03,-.03,-.05),Vector3(-.40,1.56,-.09),Vector3(-.08,.62,-.78),Vector3(.14,1.22,.29),0.45,0],
 [0.47,-44.0,-9.0,Vector3(-.035,-.035,-.06),Vector3(-.40,1.58,-.12),Vector3(-.05,.52,-.85),Vector3(.13,1.23,.30),0.55,0],
 [0.52, -6.0, 6.0,Vector3(0,-.07,.02),    Vector3(-.34,1.45,.34), Vector3(-.35,.78,.52),Vector3(.30,1.18,.20), 0.95,1],
 [0.57, 22.0,17.0,Vector3(.02,-.11,.06),  Vector3(-.08,1.14,.45), Vector3(.14,-.12,.98),Vector3(.41,1.09,-.03),1.0, 1],
 [0.64, 42.0,22.0,Vector3(.035,-.12,.065), Vector3(.13,.93,.30),   Vector3(.74,-.60,.30),Vector3(.39,1.04,-.19),1.0, 0],
 [0.74, 34.0,17.0,Vector3(.03,-.10,.055),  Vector3(.10,.96,.30),   Vector3(.70,-.63,.33),Vector3(.37,1.04,-.15),1.0, 0],
 [0.86, 32.0,15.0,Vector3(.028,-.095,.05),Vector3(.09,.97,.30),  Vector3(.69,-.62,.37),Vector3(.36,1.04,-.14),1.0, 0],
 [1.25,  8.0, 3.0,Vector3(0,0,0),         Vector3(-.28,.98,.18),  Vector3(.1,-.3,.95),  Vector3(.27,1.00,.08), 0.0, 0]]

# боковой удар справа налево на уровне груди
const RIGHT:=[
 [0.00,-15.0, 0.0,Vector3(0,0,0),         Vector3(-.40,1.20,.08), Vector3(-.6,.5,.3),   Vector3(.27,1.05,.14), 0.0, 0],
 [0.24,-32.0,-2.0,Vector3(-.02,-.02,-.02),Vector3(-.47,1.26,-.02),Vector3(-.85,.25,-.4), Vector3(.16,1.18,.28), 0.2, 1],
 [0.37,-44.0,-2.0,Vector3(-.03,-.04,-.04),Vector3(-.395,1.28,.018),Vector3(-.68,.2,-.7),  Vector3(.12,1.20,.30),0.45, 0],
 [0.406,-48.0,-2.0,Vector3(-.035,-.045,-.045),Vector3(-.402,1.28,-.012),Vector3(-.6,.18,-.78),Vector3(.11,1.21,.30),0.55,0],
 [0.496, -8.0, 5.0,Vector3(0,-.07,.02),    Vector3(-.375,1.215,.264), Vector3(-.98,.05,.22), Vector3(.28,1.16,.22),0.95, 1],
 [0.57, 20.0, 9.0,Vector3(.02,-.09,.05),  Vector3(-.151,1.18,.418), Vector3(-.15,-.02,1.0),Vector3(.42,1.10,.0),  1.0, 1],
 [0.697, 44.0,10.0,Vector3(.035,-.09,.055),Vector3(.078,1.17,.313),  Vector3(.85,-.08,.5),  Vector3(.38,1.05,-.19),1.0, 0],
 [0.787, 36.0, 8.0,Vector3(.03,-.08,.05),  Vector3(.12,1.16,.30),  Vector3(.88,-.14,.4),  Vector3(.37,1.05,-.15),1.0, 0],
 [0.86, 34.0, 7.0,Vector3(.028,-.075,.045),Vector3(.11,1.15,.30), Vector3(.86,-.18,.45), Vector3(.36,1.05,-.14),1.0, 0],
 [1.25,  8.0, 3.0,Vector3(0,0,0),         Vector3(-.28,.98,.18),  Vector3(.1,-.3,.95),   Vector3(.27,1.00,.08), 0.0, 0]]

# обратный удар слева направо
const LEFT:=[
 [0.00, 10.0, 0.0,Vector3(0,0,0),         Vector3(-.10,1.15,.32), Vector3(.2,.8,.3),     Vector3(.30,1.02,.08), 0.0, 0],
 [0.24, 28.0,-1.0,Vector3(.02,-.02,-.02), Vector3(.06,1.25,.30),  Vector3(.6,.55,-.4),   Vector3(.38,1.05,.02), 0.2, 1],
 [0.37, 38.0,-2.0,Vector3(.03,-.04,-.03), Vector3(.11,1.30,.27),  Vector3(.78,.35,-.52), Vector3(.40,1.07,.0), 0.45, 0],
 [0.47, 42.0,-2.0,Vector3(.035,-.045,-.035),Vector3(.11,1.31,.26),Vector3(.8,.3,-.55),   Vector3(.40,1.08,-.01),0.55,0],
 [0.52, 10.0, 5.0,Vector3(0,-.07,.02),    Vector3(.04,1.22,.43),  Vector3(.95,.1,.3),    Vector3(.36,1.08,.08),0.95, 1],
 [0.57,-18.0, 9.0,Vector3(-.02,-.09,.05), Vector3(-.20,1.17,.46), Vector3(.1,0,1.0),     Vector3(.30,1.12,.20), 1.0, 1],
 [0.64,-44.0,10.0,Vector3(-.035,-.09,.055),Vector3(-.46,1.15,.20),Vector3(-.85,-.08,.5), Vector3(.22,1.15,.28), 1.0, 0],
 [0.74,-36.0, 8.0,Vector3(-.03,-.08,.05), Vector3(-.46,1.13,.20), Vector3(-.88,-.15,.4), Vector3(.22,1.14,.27), 1.0, 0],
 [0.86,-34.0, 7.0,Vector3(-.028,-.075,.045),Vector3(-.45,1.12,.21),Vector3(-.85,-.2,.45),Vector3(.23,1.13,.26), 1.0, 0],
 [1.25,-10.0, 3.0,Vector3(0,0,0),         Vector3(-.28,.98,.18),  Vector3(.1,-.3,.95),   Vector3(.27,1.00,.08), 0.0, 0]]

# имя клипа -> траектория
const SWINGS:={"SwordAttack":KEYS,"SwordAttackRight":RIGHT,"SwordAttackLeft":LEFT}

# Работа ног, общая для всех трёх ударов: [время, значение].
# Стойка левой вперёд, вес на правой; затем правая проходит вперёд,
# и удар приходит в момент её постановки (HIT_TIME).
const LEFT_FOOT:=[[0.0,0.0],[0.10,0.0],[0.30,0.12],[0.90,0.12],[1.14,0.0],[1.25,0.0]]
const RIGHT_FOOT:=[[0.0,0.0],[0.22,0.0],[0.36,-0.08],[0.42,-0.08],[0.58,0.30],[0.86,0.30],[1.12,0.0],[1.25,0.0]]
# перенос веса: таз назад на замахе, затем толчок вперёд
const WEIGHT_Z:=[[0.0,0.0],[0.14,0.0],[0.38,-0.07],[0.43,-0.06],[0.60,0.15],[0.86,0.14],[1.20,0.0],[1.25,0.0]]

static func line(track:Array,t:float)->float:
 for i in track.size()-1:
  if t<=track[i+1][0]:return lerpf(track[i][1],track[i+1][1],smoothstep(track[i][0],track[i+1][0],t))
 return track[-1][1]

# нога отрывается от земли только пока переставляется
static func lift(track:Array,t:float,height:float)->float:
 for i in track.size()-1:
  if t<=track[i+1][0]:
   if is_equal_approx(track[i][1],track[i+1][1]):return 0.0
   return height*sin(PI*smoothstep(track[i][0],track[i+1][0],t))
 return 0.0

# насколько поза удара заменяет стойку (0 в начале и в конце)
static func weight(t:float)->float:
 return smoothstep(0.0,.28,t)*(1.0-smoothstep(.86,LENGTH,t))

static func sample(KEYS_:Array,t:float,c:int):
 var i:=0
 while i<KEYS_.size()-2 and t>KEYS_[i+1][0]:i+=1
 var a=KEYS_[i]; var b=KEYS_[i+1]
 var h:float=b[0]-a[0]
 var u:=clampf((t-a[0])/h,0.0,1.0)
 var u2:=u*u; var u3:=u2*u
 return a[c]*(2*u3-3*u2+1)+tangent(KEYS_,i,c)*(h*(u3-2*u2+u))+b[c]*(-2*u3+3*u2)+tangent(KEYS_,i+1,c)*(h*(u3-u2))

static func tangent(KEYS_:Array,i:int,c:int):
 if i==0 or i==KEYS_.size()-1:return KEYS_[i][c]*0.0
 var p=KEYS_[i-1]; var k=KEYS_[i]; var n=KEYS_[i+1]
 if k[8]==1:return (n[c]-p[c])/float(n[0]-p[0])
 # выдержки: берём медленную сторону, чтобы поза не выпирала
 var before=(k[c]-p[c])/float(k[0]-p[0]); var after=(n[c]-k[c])/float(n[0]-k[0])
 var slow=before if _size(before)<_size(after) else after
 var same:bool=before.dot(after)>0 if before is Vector3 else before*after>0
 return slow if same else k[c]*0.0

static func _size(v)->float:
 return v.length() if v is Vector3 else absf(v)

# хват в стойке: клинок вперёд и чуть вниз (кисть относительно предплечья)
static func build(ap:AnimationPlayer,sk:Skeleton3D,keys:Array)->Animation:
 var clip:Animation=ap.get_animation("Idle").duplicate()
 var base:={}  # имя кости -> поза из первого кадра Idle
 var hips_pos:=sk.get_bone_pose_position(sk.find_bone("Hips"))
 for i in sk.get_bone_count():
  var n:=sk.get_bone_name(i)
  var q:=sk.get_bone_rest(i).basis.get_rotation_quaternion()
  var path:=NodePath("Char/Skeleton3D:"+n)
  var tr:=clip.find_track(path,Animation.TYPE_ROTATION_3D)
  if tr>=0:q=clip.rotation_track_interpolate(tr,0.0)
  base[n]=q
  if n=="Hips":
   var tp:=clip.find_track(path,Animation.TYPE_POSITION_3D)
   if tp>=0:hips_pos=clip.position_track_interpolate(tp,0.0)
 base["Hand.R"]=grip(sk).basis.get_rotation_quaternion()
 var used:=["Hips","Spine","Chest","Neck","Head","UpperArm.R","Forearm.R","Hand.R","UpperArm.L","Forearm.L","Hand.L","Thigh.L","Shin.L","Foot.L","Thigh.R","Shin.R","Foot.R"]
 # все дорожки клипа замораживаются на первом кадре Idle
 for tr in range(clip.get_track_count()-1,-1,-1):clip.remove_track(tr)
 var tracks:={}
 for n in base:
  var tr:=clip.add_track(Animation.TYPE_ROTATION_3D)
  clip.track_set_path(tr,NodePath("Char/Skeleton3D:"+n)); tracks[n]=tr
  if not n in used:clip.rotation_track_insert_key(tr,0.0,base[n])
 var hips_track:=clip.add_track(Animation.TYPE_POSITION_3D)
 clip.track_set_path(hips_track,NodePath("Char/Skeleton3D:Hips"))
 clip.length=LENGTH; clip.loop_mode=Animation.LOOP_NONE
 var saved:=[]
 for i in sk.get_bone_count():saved.append([sk.get_bone_pose_position(i),sk.get_bone_pose_rotation(i)])
 var reset:=func():
  for n in base:sk.set_bone_pose_rotation(sk.find_bone(n),base[n])
  sk.set_bone_pose_position(sk.find_bone("Hips"),hips_pos)
 reset.call()
 var foot_l:=gp(sk,"Foot.L"); var foot_r:=gp(sk,"Foot.R")
 var knee:={}
 for side in ["L","R"]:knee[side]=gp(sk,"Shin."+side).origin-(gp(sk,"Thigh."+side).origin+gp(sk,"Foot."+side).origin)*.5
 var prev:={}  # чтобы кватернионы не перескакивали на обратный путь
 var prev_hand_y:=Vector3.UP # ось кисти непрерывна: ладошка не выворачивается
 var steps:=int(LENGTH*60)
 for s in steps+1:
  var t:=LENGTH*s/steps
  var w:=weight(t)
  reset.call()
  var yaw:float=sample(keys,t+.018,1); var lean:float=sample(keys,t,2)
  var hip_yaw:float=sample(keys,t+.060,1); var spine_yaw:float=sample(keys,t+.035,1); var head_yaw:float=sample(keys,t-.033,1)
  var shift:Vector3=sample(keys,t+.04,3)*w
  shift.z=line(WEIGHT_Z,t)
  var hips:Vector3=hips_pos+shift
  sk.set_bone_pose_position(sk.find_bone("Hips"),hips)
  turn(sk,"Hips",hip_yaw*.45*w,0.0)
  turn(sk,"Spine",spine_yaw*.25*w,lean*.5*w)
  turn(sk,"Chest",yaw*.3*w,lean*.5*w)
  turn(sk,"Neck",-head_yaw*.45*w,-lean*.4*w)
  turn(sk,"Head",-head_yaw*.4*w,-lean*.3*w)
  var lz:=line(LEFT_FOOT,t); var rz:=line(RIGHT_FOOT,t)
  ik(sk,"Thigh.L","Shin.L","Foot.L",foot_l.origin+Vector3(.03*w,lift(LEFT_FOOT,t,.05),lz),knee.L+Vector3(.02,0,.02)*w)
  set_basis(sk,"Foot.L",foot_l.basis)
  ik(sk,"Thigh.R","Shin.R","Foot.R",foot_r.origin+Vector3(-.03*w,lift(RIGHT_FOOT,t,.07),rz),knee.R+Vector3(-.03,0,0)*w)
  set_basis(sk,"Foot.R",foot_r.basis)
  var pole=Vector3(-1,-.5,-.3)
  if keys==RIGHT:pole=Vector3(-.77,-.80,-.48)
  if keys==LEFT:pole=Vector3(-.6,-.85,-.35) # локоть вниз на проводке слева направо
  ik(sk,"UpperArm.R","Forearm.R","Hand.R",sample(keys,t,4),pole)
  # клинок выходит из кулака по -X кисти, под углом 45..135° к предплечью
  var blade:Vector3=sample(keys,t-.025,5).normalized()
  var along:=(gp(sk,"Hand.R").origin-gp(sk,"Forearm.R").origin).normalized()
  var angle:=along.angle_to(blade)
  var axis:=along.cross(blade)
  if axis.length()<.01:axis=along.cross(Vector3.UP)
  blade=along.rotated(axis.normalized(),clampf(angle,deg_to_rad(50),deg_to_rad(130)))
  # ось кисти: проекция предплечья, но без переворота знака между
  # кадрами (на ударе слева направо проекция проходила через ноль и
  # ладошка выворачивалась). Хват тот же: клинок по -X кисти.
  var y_raw:=along-blade*along.dot(blade)
  if y_raw.length()<.25:
   y_raw=prev_hand_y-blade*prev_hand_y.dot(blade)
  var y:=y_raw.normalized()
  # знак не переворачиваем: иначе кисть выворачивается на 180 к предплечью
  prev_hand_y=y
  var x:=-blade
  # половину разворота берёт предплечье, чтобы запястье не скручивалось
  var fore:=gp(sk,"Forearm.R").basis.orthonormalized()
  var palm:=x.cross(y)
  var now:=gp(sk,"Hand.R").basis.orthonormalized().z
  var a:=(now-along*now.dot(along)).normalized()
  var bb:=(palm-along*palm.dot(along)).normalized()
  set_basis(sk,"Forearm.R",Basis(along,a.signed_angle_to(bb,along)*.5)*fore)
  set_basis(sk,"Hand.R",Basis(x,y,x.cross(y)))
  # в обратном ударе слабый pole по -Z давал перескок локтя вперёд
  # на переходе замах->проводка, предплечье смотрело назад
  var pole_l:=Vector3(.82,-.66,-1.24) if keys==LEFT else Vector3(.82,-.66,-.42)
  ik(sk,"UpperArm.L","Forearm.L","Hand.L",sample(keys,t if keys==LEFT else t-.033,6),pole_l)
  # кисть левой: пальцы по предплечью, тыльная сторона наружу (+X),
  # ладошка внутрь — та же схема, что в Balance. Без этого Hand.L не было
  # в used, кисть оставалась в локальной позе Idle и выворачивалась
  # вслед за предплечьем (в игре Balance её перекрывает, но клип сам
  # должен нести верную ориентацию)
  var along_l:=(gp(sk,"Hand.L").origin-gp(sk,"Forearm.L").origin).normalized()
  var back_l:=Vector3(1,.14,-.12).slide(along_l)
  if back_l.length()<.05:back_l=Vector3.UP.slide(along_l)
  back_l=back_l.normalized()
  set_basis(sk,"Hand.L",Basis(along_l.cross(back_l),along_l,back_l))
  for n in used:
   var goal:Quaternion=sk.get_bone_pose_rotation(sk.find_bone(n))
   if goal.dot(prev.get(n,base[n]))<0:goal=-goal
   prev[n]=goal
   var leg:bool=n.begins_with("Thigh") or n.begins_with("Shin") or n.begins_with("Foot")
   var q:Quaternion=goal if leg else base[n].slerp(goal,w).normalized()
   clip.rotation_track_insert_key(tracks[n],t,q)
  clip.position_track_insert_key(hips_track,t,hips)
 for i in sk.get_bone_count():
  sk.set_bone_pose_position(i,saved[i][0]); sk.set_bone_pose_rotation(i,saved[i][1])
 return clip
