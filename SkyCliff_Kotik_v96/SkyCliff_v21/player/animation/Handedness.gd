extends RefCounted
# In source space all attacks are right handed. Reflect the deformation
# relative to the bind pose, keeping the bone frames right handed.
const FLIP=Transform3D(Basis.FLIP_X,Vector3.ZERO)
var sources=[]
var targets=[]
var offsets=[]
var poses=[]
func prepare(sk):
 for i in sk.get_bone_count():
  var name=String(sk.get_bone_name(i))
  var other=name
  if name.ends_with(".L"):other=name.trim_suffix(".L")+".R"
  elif name.ends_with(".R"):other=name.trim_suffix(".R")+".L"
  elif name not in ["Hips","Spine","Chest","Neck","Head"]:continue
  var j=sk.find_bone(other)
  if j<0:continue
  sources.append(j)
  targets.append(i)
  offsets.append(sk.get_bone_global_rest(j).affine_inverse()*FLIP*sk.get_bone_global_rest(i))
 poses.resize(targets.size())
func apply(sk):
 if sources.is_empty():prepare(sk)
 for k in targets.size():
  poses[k]=FLIP*sk.get_bone_global_pose(sources[k])*offsets[k]
 for k in targets.size():sk.set_bone_global_pose(targets[k],poses[k])
static func mount(sk,profile):
 var l=sk.get_bone_global_rest(sk.find_bone("Hand.L"))
 var r=sk.get_bone_global_rest(sk.find_bone("Hand.R"))
 return l.affine_inverse()*FLIP*r*profile.attachment()*FLIP
