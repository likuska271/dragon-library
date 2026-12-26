extends RefCounted
const S=preload("res://player/animation/PoseMath.gd")
# Preserve both ankle contacts when the pelvis shifts toward the planted hand.
static func pose(b,sk,t):
 var brace=smoothstep(.0,.158,t)*(1.-smoothstep(.31,.525,t))
 var push=smoothstep(.28,.50,t)*(1.-smoothstep(.51,.68,t))
 var settle=smoothstep(.57,.74,t)*(1.-smoothstep(.76,1.055,t))
 var load=brace+push+settle
 if load<=.0001:return
 var contact=[S.gp(sk,"Foot.L"),S.gp(sk,"Foot.R")]
 var id=sk.find_bone("Hips")
 var hip=sk.get_bone_pose_position(id)
 hip.x+=.048*brace-.024*push
 hip.z+=.057*brace+.083*push+.019*settle
 hip.y=lerpf(hip.y,.155+.084*smoothstep(.225,.37,t),brace)+.028*push+.021*settle
 sk.set_bone_pose_position(id,hip)
 for side in ["L","R"]:
  var foot=contact[0 if side=="L" else 1]
  var thigh="Thigh."+side
  var shin="Shin."+side
  var pole=S.gp(sk,shin).origin-(S.gp(sk,thigh).origin+S.gp(sk,"Foot."+side).origin)*.5
  var pull=(1.-smoothstep(.42,.64,t))*smoothstep(.125,.36,t)
  foot.origin.z-=.19*pull if side=="R" else -.044*pull
  foot.origin.y+=.007*smoothstep(.02,.20,t)*(1.-smoothstep(.59,.87,t))
  foot.origin.y+=.067*sin(PI*smoothstep(.12,.36,t)) if side=="R" else .042*sin(PI*smoothstep(.32,.54,t))
  S.ik(sk,thigh,shin,"Foot."+side,foot.origin,pole)
  S.set_basis(sk,"Foot."+side,foot.basis)
 b.tilt(sk,"Spine",Vector3.BACK,-.50*brace+.095*push)
 b.tilt(sk,"Chest",Vector3.BACK,-.16*brace)
 b.tilt(sk,"Spine",Vector3.RIGHT,.32*brace+.49*push+.12*settle)
 b.tilt(sk,"Neck",Vector3.BACK,.34*brace)
 b.tilt(sk,"Neck",Vector3.RIGHT,-.21*push)
 var plant=smoothstep(.01,.17,t)*(1.-smoothstep(.33,.56,t))
 if plant<=0.:return
 var from_seat=not b.actor.bag_closing
 var point=Vector3(.456,.082,-.192)
 if from_seat:point=Vector3(.326,.088 if b.actor.mirrored() else .077,-.626).lerp(point,smoothstep(.025,.305,t))
 var world=b.frame*point
 var hit=b.actor.ray(world+Vector3.UP*.16,world-Vector3.UP*.25)
 if hit and hit.normal.y>.84:point.y=(b.frame.affine_inverse()*hit.position).y+point.y
 if from_seat and t<.33:plant=1.
 if not from_seat and t<.17:
  var source=S.gp(sk,"Hand.L").origin
  source.y=maxf(.335,source.y)
  var travel=source.lerp(point,plant)
  b.arm(sk,"L",travel,smoothstep(.01,.054,t),Vector3(.51,.32,-1.))
 else:
  point.y+=.073*sin(PI*plant)
  b.arm(sk,"L",point,plant,Vector3(.51,.32,-1.))
 var fingers=Vector3(.52,-.082,.85).normalized()
 var across=fingers.cross(Vector3.UP).normalized()
 var palm=Basis(across,fingers,across.cross(fingers))
 var result=S.gp(sk,"Hand.L").basis.orthonormalized().slerp(palm,smoothstep(0.,.70,plant))
 b.share_twist(sk,"L",result,plant)
 S.set_basis(sk,"Hand.L",result)
