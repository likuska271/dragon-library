extends RefCounted
static func grip(sk:Skeleton3D)->Transform3D:
 var hid:=sk.find_bone("Hand.R")
 var fore:=sk.get_bone_global_rest(sk.find_bone("Forearm.R"))
 var along:=(sk.get_bone_global_rest(hid).origin-fore.origin).normalized()
 var blade:=Vector3(-.12,-.3,1).normalized()
 var y:=(along-blade*along.dot(blade)).normalized()
 var rel:=(fore.basis.orthonormalized().inverse()*Basis(-blade,y,(-blade).cross(y))).orthonormalized()
 return Transform3D(rel,sk.get_bone_rest(hid).origin)

static func gp(sk:Skeleton3D,n:String)->Transform3D:
 return sk.get_bone_global_pose(sk.find_bone(n))

static func set_basis(sk:Skeleton3D,n:String,basis:Basis):
 var id:=sk.find_bone(n)
 var parent:=Basis.IDENTITY
 var pid:=sk.get_bone_parent(id)
 if pid>=0:parent=sk.get_bone_global_pose(pid).basis.orthonormalized()
 sk.set_bone_pose_rotation(id,(parent.inverse()*basis.orthonormalized()).get_rotation_quaternion())

static func turn(sk:Skeleton3D,n:String,yaw:float,lean:float):
 set_basis(sk,n,Basis(Vector3.UP,deg_to_rad(yaw))*Basis(Vector3.RIGHT,deg_to_rad(lean))*gp(sk,n).basis.orthonormalized())

static func aim(sk:Skeleton3D,n:String,child:String,dir:Vector3):
 var cur:=(gp(sk,child).origin-gp(sk,n).origin).normalized()
 set_basis(sk,n,Basis(Quaternion(cur,dir.normalized()))*gp(sk,n).basis.orthonormalized())

# двухкостная IK: pole — куда смотрит локоть или колено
static func ik(sk:Skeleton3D,a:String,b:String,c:String,goal:Vector3,pole:Vector3):
 var root:=gp(sk,a).origin
 var l1:=root.distance_to(gp(sk,b).origin)
 var l2:=gp(sk,b).origin.distance_to(gp(sk,c).origin)
 var to:=goal-root
 var d:=clampf(to.length(),absf(l1-l2)+.01,l1+l2-.004)
 var axis:=to.normalized()
 var side:=(pole-axis*pole.dot(axis)).normalized()
 var x:=(l1*l1-l2*l2+d*d)/(2*d)
 var joint:=root+axis*x+side*sqrt(maxf(0.0,l1*l1-x*x))
 aim(sk,a,b,joint-root)
 aim(sk,b,c,root+axis*d-gp(sk,b).origin)

