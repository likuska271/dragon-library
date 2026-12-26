extends RefCounted
const S=preload("res://player/animation/PoseMath.gd")
# Contact is solved on the arm chain. The mesh remains rigidly attached to Hand.R.
var flex=Vector3.ZERO
var pull=Vector3.ZERO
var flex_rate=Vector3.ZERO
var pull_rate=Vector3.ZERO
var touching=false
var probe_from=Vector3.ZERO
var probe_to=Vector3.ZERO
var correction=0.
var sweep=SphereShape3D.new()
var query=PhysicsShapeQueryParameters3D.new()
func reset_contact():
 flex=Vector3.ZERO
 pull=Vector3.ZERO
 flex_rate=Vector3.ZERO
 pull_rate=Vector3.ZERO
 touching=false
 correction=0.
func contact(sk,dir,rot,profile,dt,arm,climbing,frame):
 var wrist=S.gp(sk,"Hand.R").origin
 var center=wrist+rot*profile.palm_offset
 probe_from=frame*(center+dir*minf(.19,profile.tip*.3))
 probe_to=frame*(center+dir*profile.tip)
 var space=sk.get_world_3d().direct_space_state
 var wrist_limit=deg_to_rad(profile.wrist_degrees)
 var elbow_limit=deg_to_rad(profile.elbow_degrees)
 var bend=Vector3.ZERO
 var withdraw=Vector3.ZERO
 var largest=0.
 touching=false
 query.shape=sweep
 query.collision_mask=profile.collision_mask
 query.margin=.004
 for section in profile.spans:
  var sign_y=signf(section.y)
  var axis_dir=dir*sign_y
  
  var reach=absf(section.y)+minf(profile.anticipation,absf(section.y)*.23)
  sweep.radius=section.z
  # Start at this section so a wide axe head does not widen the handle.
  var offset=maxf(0.,absf(section.x)-sweep.radius)
  query.transform=Transform3D(Basis.IDENTITY,frame*(center+axis_dir*offset))
  query.motion=frame.basis*axis_dir*(reach-offset)
  var fraction=space.cast_motion(query)
  if fraction.size()!=2:continue
  var ratio=(offset+(reach-offset)*fraction[0])/reach
  if fraction[0]>=1.:
   query.motion=Vector3.ZERO
   if space.intersect_shape(query,1).is_empty():continue
   ratio=offset/reach
  var impact=center+axis_dir*reach*ratio
  query.transform.origin=frame*(impact+axis_dir*.009)
  query.motion=Vector3.ZERO
  var info=space.get_rest_info(query)
  if info.is_empty():
   var ray=PhysicsRayQueryParameters3D.create(frame*(center),frame*(center+axis_dir*reach),profile.collision_mask)
   info=space.intersect_ray(ray)
  if info.is_empty():continue
  var n=(frame.basis.inverse()*info.normal).normalized()
  var tangent=n.slide(axis_dir)
  if tangent.length()<.13:tangent=(Vector3.LEFT+Vector3.UP*.43).slide(axis_dir)
  if axis_dir.dot(n)>=-.015 or tangent.length()<.001:continue
  var intrusion=maxf(0.,(reach-reach*ratio)*(-axis_dir.dot(n)))
  if intrusion<=largest:continue
  largest=intrusion
  var turn=axis_dir.cross(tangent.normalized()).normalized()
  var needed=acos(clampf(axis_dir.dot(n),-1.,1.))-acos(clampf(axis_dir.dot(n)*ratio,-1.,1.))
  bend=turn*clampf(needed,0.,wrist_limit+elbow_limit)
  withdraw=n*min(profile.give,intrusion*.39)
  touching=true
 # Analytical critically damped return, with extra damping at the joint stop.
 var freq=48. if touching else 19.
 var decay=exp(-freq*dt)
 var a=flex-bend
 var b=flex_rate+freq*a
 flex=bend+(a+b*dt)*decay
 flex_rate=(flex_rate-b*freq*dt)*decay
 a=pull-withdraw
 b=pull_rate+freq*a
 pull=withdraw+(a+b*dt)*decay
 pull_rate=(pull_rate-b*freq*dt)*decay
 if touching and flex.dot(bend)<bend.length_squared()*.82:
  flex=flex.lerp(bend,.91)
  pull=pull.lerp(withdraw,.86)
 var axis=flex.normalized()
 var total=minf(flex.length(),elbow_limit+wrist_limit)
 correction=minf(total,wrist_limit)
 if total<.0005:return dir
 var elbow=S.gp(sk,"Forearm.R").origin
 var swing=total-correction
 var target=elbow+(wrist-elbow).rotated(axis,swing)+pull
 target.y=max(.155,target.y)
 var core=Geometry3D.get_closest_point_to_segment(target,S.gp(sk,"Hips").origin,S.gp(sk,"Chest").origin)
 if target.distance_to(core)<.227:target=core+(target-core).normalized()*.227
 if not climbing and target.distance_to(wrist)>.002:arm.call(sk,"R",target)
 return dir.rotated(axis,total)
