extends RefCounted
const S=preload("res://player/animation/PoseMath.gd")
# Work in the same source frame as the weapon rig, before reflecting the pose.
static func pose(b,sk,anim,t):
 var up=anim=="StandUp"
 var down=anim=="SitDown"
 var bag=b.actor.bag_open or b.actor.bag_closing
 var u=t if down else 1.15
 var fade=1.-smoothstep(.0,.175,t) if up else 1.
 var sit=smoothstep(.71,1.10,u)*fade
 var crouch=smoothstep(.13,.63,u)*(1.-smoothstep(.72,1.08,u))*fade
 var lean=smoothstep(.61,.91,u)*(1.-smoothstep(.93,1.14,u))*fade
 var load=smoothstep(.12,.42,u)*fade
 if load<.0001:return
 var feet=[S.gp(sk,"Foot.L"),S.gp(sk,"Foot.R")]
 var hips=sk.find_bone("Hips")
 var hip=sk.get_bone_pose_position(hips)
 var sink=.098
 var at=b.frame*Vector3(0,0,-.36)
 var floor_hit=b.actor.ray(at+Vector3.UP*.135,at-Vector3.UP*.125)
 if floor_hit and floor_hit.normal.y>.84:sink-=clampf((b.frame.affine_inverse()*floor_hit.position).y,-.032,.065)
 hip.y-=sink*sit+.068*crouch+.103*lean
 hip.z+=.048*crouch
 hip.x+=.033*lean
 sk.set_bone_pose_position(hips,hip)
 for side in ["L","R"]:
  var left=side=="L"
  var signx=1. if left else -1.
  var foot=feet[0 if left else 1]
  var leg="Thigh."+side
  var shin="Shin."+side
  var pole=S.gp(sk,shin).origin-(S.gp(sk,leg).origin+foot.origin)*.5
  var step=smoothstep(.54,.91,u) if left else smoothstep(.775,1.11,u)
  var target=Vector3(signx*lerpf(.147,.50,step),.092+.002*step+.112*sin(PI*step),lerpf(-.041,.31,step))
  var goal=foot.origin.lerp(target,load)
  pole=pole.lerp(Vector3(signx*.14,.55,.13),.50*step*load)
  S.ik(sk,leg,shin,"Foot."+side,goal,pole)
  S.set_basis(sk,"Foot."+side,foot.basis)
 var relax=1.-smoothstep(0.,.22,t) if anim=="Rummage" else 1.
 if up and bag:relax=0.
 var rest=sit*relax
 var recline=0. if bag else smoothstep(.60,1.11,u)*fade*(1.-smoothstep(.0,.30,t) if up else 1.)
 if not bag:rest=0.
 if recline>0.:
  b.tilt(sk,"Spine",Vector3.RIGHT,-.55*recline)
  b.tilt(sk,"Chest",Vector3.RIGHT,.063*recline)
  b.tilt(sk,"Neck",Vector3.RIGHT,.388*recline)
  for side in ["L","R"]:
   var signx=1. if side=="L" else -1.
   b.tilt(sk,"Shoulder."+side,Vector3.BACK,-signx*.247*recline)
 b.tilt(sk,"Spine",Vector3.RIGHT,.40*crouch+.708*rest)
 b.tilt(sk,"Chest",Vector3.RIGHT,.20*rest)
 b.tilt(sk,"Neck",Vector3.RIGHT,-.31*crouch-.74*rest)
 b.tilt(sk,"Spine",Vector3.BACK,-.39*lean)
 b.tilt(sk,"Neck",Vector3.BACK,.29*lean)
 for side in ["L","R"]:
  var left=side=="L"
  if not left and b.actor.weapon_equipped:
   if not bag:b.arm(sk,side,Vector3(-.398,.265,-.366),recline,Vector3(-.6,-.3,-1.))
   continue
  var s=1. if left else -1.
  var press=smoothstep(.67,.96,u) if left else smoothstep(.82,1.106,u)
  var point=Vector3(s*.332,.077,-.139)
  if not bag:point=Vector3(s*.326,.077,-.626)
  var loc=b.frame*point
  var hit=b.actor.ray(loc+Vector3.UP*.15,loc-Vector3.UP*.20)
  if hit and hit.normal.y>.84:point.y=(b.frame.affine_inverse()*hit.position).y+.077
  if not bag and (not left or b.actor.mirrored()):point.y+=.011
  var reach=Vector3(s*.32,.71-.28*lean,.238-.22*lean)
  if not bag:reach.z-=.34*smoothstep(.43,.88,u)
  var weight=load*relax
  var target=reach.lerp(point,press)
  b.arm(sk,side,target,weight,Vector3(s*.65,.22,-1.))
  var hand=S.gp(sk,"Hand."+side)
  var along=(hand.origin-S.gp(sk,"Forearm."+side).origin).normalized()
  var normal=Vector3(s,.15,-.15).slide(along).normalized()
  var neutral=Basis(along.cross(normal),along,normal)
  var fingers=Vector3(s*.47,-.082,.88).normalized()
  var across=fingers.cross(Vector3.UP).normalized()
  var palm=Basis(across,fingers,across.cross(fingers))
  var result=hand.basis.orthonormalized().slerp(neutral.slerp(palm,press),weight)
  b.share_twist(sk,side,result,weight)
  S.set_basis(sk,"Hand."+side,result)
