extends RefCounted
# Бег от Клода. Цикл: фаза 0 — касание левой, 0.5 — правой. +Z вперёд.
# В SkyCliff берётся только верх корпуса выше таза и руки (merge ниже):
# ноги, таз, скорость и переходы остаются от v20. Фаза совпадает с
# существующим Run: на фазе 0 левая нога впереди, левая рука сзади.
const K=preload("res://weapons/sunsteel/SwordAttack.gd")
const LENGTH:=0.60
# стопа: [фаза, вперёд, подъём, наклон стопы (град, носок вниз)]
const FOOT:=[[0.00,.27,.015,-8],[0.10,.10,.0,0],[0.22,-.10,.0,4],[0.34,-.30,.05,35],[0.48,-.40,.25,60],[0.62,-.14,.34,35],[0.76,.20,.24,5],[0.90,.34,.10,-12]]

static func curve(p:float,c:int)->float:
 var n:=FOOT.size()
 var i:=n-1
 for k in n:
  if p>=FOOT[k][0]:i=k
 var at:=func(k:int)->Array:
  var row:Array=FOOT[posmod(k,n)].duplicate()
  row[0]+=floorf(float(k)/n)
  return row
 var a:Array=at.call(i-1); var b:Array=at.call(i); var d:Array=at.call(i+1); var e:Array=at.call(i+2)
 var h:float=d[0]-b[0]; var u:float=(p-b[0])/h
 var m0:float=(d[c]-a[c])/(d[0]-a[0])*h; var m1:float=(e[c]-b[c])/(e[0]-b[0])*h
 var u2:=u*u; var u3:=u2*u
 return b[c]*(2*u3-3*u2+1)+m0*(u3-2*u2+u)+d[c]*(-2*u3+3*u2)+m1*(u3-u2)

static func build(ap:AnimationPlayer,sk:Skeleton3D)->Animation:
 var idle:=ap.get_animation("Idle")
 var base:={}
 var hips_id:=sk.find_bone("Hips")
 var hips0:=sk.get_bone_pose_position(hips_id)
 for i in sk.get_bone_count():
  var n:=sk.get_bone_name(i)
  var q:=sk.get_bone_rest(i).basis.get_rotation_quaternion()
  var tr:=idle.find_track(NodePath("Char/Skeleton3D:"+n),Animation.TYPE_ROTATION_3D)
  if tr>=0:q=idle.rotation_track_interpolate(tr,0.0)
  base[n]=q
 var tp:=idle.find_track(NodePath("Char/Skeleton3D:Hips"),Animation.TYPE_POSITION_3D)
 if tp>=0:hips0=idle.position_track_interpolate(tp,0.0)
 var saved:=[]
 for i in sk.get_bone_count():saved.append([sk.get_bone_pose_position(i),sk.get_bone_pose_rotation(i)])
 var reset:=func():
  for n in base:sk.set_bone_pose_rotation(sk.find_bone(n),base[n])
  sk.set_bone_pose_position(hips_id,hips0)
 reset.call()
 var foot:={"L":K.gp(sk,"Foot.L"),"R":K.gp(sk,"Foot.R")}
 var clip:=Animation.new(); clip.length=LENGTH; clip.loop_mode=Animation.LOOP_LINEAR
 var tracks:={}
 for n in base:
  var tr:=clip.add_track(Animation.TYPE_ROTATION_3D)
  clip.track_set_path(tr,NodePath("Char/Skeleton3D:"+n)); tracks[n]=tr
 var pos_track:=clip.add_track(Animation.TYPE_POSITION_3D)
 clip.track_set_path(pos_track,NodePath("Char/Skeleton3D:Hips"))
 var steps:=36
 for s in steps:
  var p:=float(s)/steps
  reset.call()
  # таз ниже всего на опоре и выше всего в полёте
  var hips:=hips0+Vector3(.012*sin(TAU*(p+.07)),-.055-.03*cos(2*TAU*(p-.18)),.02)
  sk.set_bone_pose_position(hips_id,hips)
  var twist:=cos(TAU*p)  # левая впереди — таз довёрнут правым боком назад
  K.turn(sk,"Hips",-6*twist,5.0)
  K.turn(sk,"Spine",4*twist,5.0)
  K.turn(sk,"Chest",9*twist,4.0)
  K.turn(sk,"Neck",-4*twist,-6.0)
  K.turn(sk,"Head",-3*twist,-5.0)
  for side in ["L","R"]:
   var q:=fposmod(p+(0.0 if side=="L" else .5),1.0)
   var goal:Vector3=foot[side].origin+Vector3(0,curve(q,2),curve(q,1))
   goal.x*=.75
   K.ik(sk,"Thigh."+side,"Shin."+side,"Foot."+side,goal,Vector3(.04 if side=="L" else -.04,0,1))
   K.set_basis(sk,"Foot."+side,Basis(Vector3.RIGHT,deg_to_rad(curve(q,3)))*foot[side].basis)
   # рука идёт против своей ноги, локоть согнут
   var x:=1.0 if side=="L" else -1.0
   var a:=deg_to_rad(-8.0-38.0*cos(TAU*(q-.04)))
   var bend:=a+deg_to_rad(82.0+14.0*sin(a))
   K.aim(sk,"UpperArm."+side,"Forearm."+side,Vector3(x*.2,-cos(a),sin(a)))
   K.aim(sk,"Forearm."+side,"Hand."+side,Vector3(x*.02,-cos(bend),sin(bend)))
  for n in base:clip.rotation_track_insert_key(tracks[n],p*LENGTH,sk.get_bone_pose_rotation(sk.find_bone(n)))
  clip.position_track_insert_key(pos_track,p*LENGTH,hips)
 for i in sk.get_bone_count():
  sk.set_bone_pose_position(i,saved[i][0]); sk.set_bone_pose_rotation(i,saved[i][1])
 return clip

# Кости верха корпуса и рук, которые заменяются бегом Клода.
const UPPER=["Spine","Chest","Neck","Head",
 "Shoulder.L","UpperArm.L","Forearm.L","Hand.L",
 "Shoulder.R","UpperArm.R","Forearm.R","Hand.R"]

# Ремейк микса верхом — только быстрый бег: отдельный клип RunBurst.
# Обычный Run остаётся нашим v20 без изменений.
static func merge(ap:AnimationPlayer,sk:Skeleton3D)->void:
 if ap.has_animation("RunBurst"):return
 var run:Animation=ap.get_animation("Run").duplicate()
 var upper:=build(ap,sk)
 var steps:=36
 for bone in UPPER:
  var path:=NodePath("Char/Skeleton3D:"+bone)
  var src:=upper.find_track(path,Animation.TYPE_ROTATION_3D)
  if src<0:continue
  var dst:=run.find_track(path,Animation.TYPE_ROTATION_3D)
  if dst>=0:run.remove_track(dst)
  dst=run.add_track(Animation.TYPE_ROTATION_3D)
  run.track_set_path(dst,path)
  for s in steps:
   var p:=float(s)/steps
   run.rotation_track_insert_key(dst,p*run.length,upper.rotation_track_interpolate(src,p*LENGTH))

 ap.get_animation_library("").add_animation("RunBurst",run)
