extends RefCounted
# Подбор предмета одной (правой) рукой: глубокий присед и наклон вперёд,
# пауза внизу, подъём обратно в стойку одним клипом — без второго приседа.
# Координаты персонажа: +Z вперёд, -X его правая сторона.
const NAME:="Pickup"
const LENGTH:=1.15
const GRAB_TIME:=0.58
const POSE=preload("res://player/animation/PoseMath.gd")
# время, таз (y,z), наклон спины+груди (град), правая кисть, левая кисть
const KEYS:=[
 [0.00,Vector2(.885,-.024), 0.0,Vector3(-.25,.93,.06), Vector3(.25,.93,.06)],
 [0.20,Vector2(.76,-.07),  16.0,Vector3(-.28,.70,.24), Vector3(.29,.83,.14)],
 [0.42,Vector2(.56,-.10),  52.0,Vector3(-.29,.42,.42), Vector3(.32,.68,.28)],
 [0.58,Vector2(.53,-.11),  58.0,Vector3(-.29,.34,.46), Vector3(.32,.63,.32)],
 [0.72,Vector2(.55,-.10),  54.0,Vector3(-.29,.40,.44), Vector3(.32,.68,.28)],
 [0.95,Vector2(.78,-.06),  14.0,Vector3(-.27,.72,.22), Vector3(.28,.88,.00)],
 [1.15,Vector2(.885,-.024), 0.0,Vector3(-.25,.93,.06), Vector3(.25,.93,.06)]]

static func sample(t:float,c:int):
 var i:=0
 while i<KEYS.size()-2 and t>KEYS[i+1][0]:i+=1
 var a=KEYS[i]; var b=KEYS[i+1]
 var u:=clampf((t-a[0])/(b[0]-a[0]),0.0,1.0)
 var s:=u*u*(3.0-2.0*u)
 return a[c].lerp(b[c],s) if a[c] is Vector2 or a[c] is Vector3 else lerpf(a[c],b[c],s)

static func build(ap:AnimationPlayer,sk:Skeleton3D)->Animation:
 var clip:Animation=ap.get_animation("Idle").duplicate()
 var base:={}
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
 var used:=["Hips","Spine","Chest","Neck","Head","UpperArm.R","Forearm.R","Hand.R","UpperArm.L","Forearm.L","Hand.L","Thigh.L","Shin.L","Foot.L","Thigh.R","Shin.R","Foot.R"]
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
 var foot_l:=POSE.gp(sk,"Foot.L"); var foot_r:=POSE.gp(sk,"Foot.R")
 var knee:={}
 for side in ["L","R"]:knee[side]=POSE.gp(sk,"Shin."+side).origin-(POSE.gp(sk,"Thigh."+side).origin+POSE.gp(sk,"Foot."+side).origin)*.5
 var prev:={}
 var steps:=int(LENGTH*60)
 for s in steps+1:
  var t:=LENGTH*s/steps
  reset.call()
  var hips_yz:Vector2=sample(t,1)
  var hips:=Vector3(hips_pos.x,hips_yz.x,hips_yz.y)
  sk.set_bone_pose_position(sk.find_bone("Hips"),hips)
  var lean:float=sample(t,2)
  POSE.turn(sk,"Hips",0.0,lean*.35)
  POSE.turn(sk,"Spine",0.0,lean*.35)
  POSE.turn(sk,"Chest",0.0,lean*.30)
  POSE.turn(sk,"Neck",0.0,-lean*.35)
  POSE.turn(sk,"Head",0.0,-lean*.25)
  POSE.ik(sk,"Thigh.L","Shin.L","Foot.L",foot_l.origin,knee.L+Vector3(.02,0,.02))
  POSE.set_basis(sk,"Foot.L",foot_l.basis)
  POSE.ik(sk,"Thigh.R","Shin.R","Foot.R",foot_r.origin,knee.R+Vector3(-.03,0,0))
  POSE.set_basis(sk,"Foot.R",foot_r.basis)
  POSE.ik(sk,"UpperArm.R","Forearm.R","Hand.R",sample(t,3),Vector3(-1,-.5,-.4))
  POSE.ik(sk,"UpperArm.L","Forearm.L","Hand.L",sample(t,4),Vector3(.52,-1,-.5))
  for n in used:
   var goal:Quaternion=sk.get_bone_pose_rotation(sk.find_bone(n))
   if goal.dot(prev.get(n,base[n]))<0:goal=-goal
   prev[n]=goal
   clip.rotation_track_insert_key(tracks[n],t,goal)
  clip.position_track_insert_key(hips_track,t,hips)
 for i in sk.get_bone_count():
  sk.set_bone_pose_position(i,saved[i][0]); sk.set_bone_pose_rotation(i,saved[i][1])
 return clip
