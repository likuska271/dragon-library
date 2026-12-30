extends SceneTree
# Замер ориентации левой ладони в стойке и трёх ударах мечом (меч в правой).
# Нормаль ладони = -basis.z кисти (см. Balance.gd, отдых у костра),
# пальцы = basis.y. Корпус: left = плечо L - плечо R, up = Chest - Hips,
# fwd = left x up (+Z вперёд). Palm.fwd < 0 — ладошка развёрнута к спине.
var p
var sk
var rows=[]
var recording=""

func _initialize():call_deferred("go")
func frames(n):
 for i in n:await physics_frame
func gp(n):return sk.get_bone_global_pose(sk.find_bone(n))
func snap(label,t):
 var hand=gp("Hand.L")
 var palm=-hand.basis.orthonormalized().z
 var fingers=hand.basis.orthonormalized().y
 var along=(hand.origin-gp("Forearm.L").origin).normalized()
 var left=(gp("UpperArm.L").origin-gp("UpperArm.R").origin).normalized()
 var up=(gp("Chest").origin-gp("Hips").origin).normalized()
 var fwd=left.cross(up).normalized()
 up=fwd.cross(left).normalized()
 var thumb=(gp("Thumb.01.L").origin-hand.origin)
 var middle=(gp("Middle.01.L").origin-hand.origin)
 rows.append({"label":label,"t":t,"hand":hand.origin,"elbow":gp("Forearm.L").origin,
  "palm":palm,"pf":palm.dot(fwd),"pl":palm.dot(left),"pu":palm.dot(up),
  "ff":fingers.dot(fwd),"fl":fingers.dot(left),"fu":fingers.dot(up),
  "bend":rad_to_deg(along.angle_to(fingers)),"along":along,
  "thumb":thumb,"middle":middle})
func capture():
 if recording!="":snap(recording,p.attack_length-p.attack_t)
func show(label):
 print("== ",label)
 print(" t    hand(x,y,z)          elbow(x,y,z)         palm.fwd palm.left palm.up  fing.fwd fing.left fing.up  bend°")
 for target in [0.0,0.24,0.37,0.47,0.57,0.64,0.74,0.86,1.10]:
  var best=null
  for r in rows:
   if r.label==label and (best==null or absf(r.t-target)<absf(best.t-target)):best=r
  if best==null:continue
  print("%5.2f (%5.2f,%5.2f,%5.2f) (%5.2f,%5.2f,%5.2f)  %7.2f %8.2f %7.2f  %7.2f %8.2f %7.2f  %5.1f"%[
   best.t,best.hand.x,best.hand.y,best.hand.z,best.elbow.x,best.elbow.y,best.elbow.z,
   best.pf,best.pl,best.pu,best.ff,best.fl,best.fu,best.bend])
func go():
 var scene=load("res://world/Mountain.tscn").instantiate()
 root.add_child(scene)
 p=scene.get_node("Climber")
 sk=p.model.get_node("Char/Skeleton3D")
 p.override_input=true
 p.weapon_taken=true
 sk.skeleton_updated.connect(capture)
 p.reset(true)
 p.equip_weapon(true)
 p.position=Vector3(0,.1,37)
 p.drive=Vector3.ZERO
 p.fast=false
 p.guard_time=2.
 await frames(40)
 snap("Stance",0.)
 var s=rows[-1]
 print("stance thumb offset ",s.thumb," middle offset ",s.middle," palm ",s.palm)
 show("Stance")
 for clip in ["SwordAttackRight","SwordAttackLeft","SwordAttack"]:
  p.stamina=100.
  p.guard_time=2.
  await frames(20)
  p.try_attack()
  p.attack_name=clip
  recording=clip
  await frames(70)
  recording=""
  show(clip)
 # Сам клип без Balance: в игре Balance перекрывает левую руку, но клип
 # должен нести верную ориентацию кисти сам (превью/редактор).
 p.balance.active=false
 p.ap.stop()
 for clip in ["SwordAttackLeft","SwordAttackRight"]:
  var anim=p.ap.get_animation(clip)
  for target in [0.0,0.24,0.37,0.47,0.57,0.64,0.74,0.86,1.10]:
   for i in anim.get_track_count():
    var bone=String(anim.track_get_path(i).get_subname(0))
    var id=sk.find_bone(bone)
    if id<0:continue
    if anim.track_get_type(i)==Animation.TYPE_ROTATION_3D:
     sk.set_bone_pose_rotation(id,anim.rotation_track_interpolate(i,target))
    elif anim.track_get_type(i)==Animation.TYPE_POSITION_3D:
     sk.set_bone_pose_position(id,anim.position_track_interpolate(i,target))
   sk.force_update_all_bone_transforms()
   snap("Clip"+clip,target)
  show("Clip"+clip)
 # Критерий вывернутости в ударе слева направо: на проводке пальцы не
 # смотрят наружу вбок (fing.left ~ +0.94 до правки) и ладошка не
 # развёрнута целиком вперёд-вниз (palm.fwd ~ +0.96, palm.up ~ -0.66);
 # на замахе ладошка внутрь к бедру (palm.fwd до -0.49 при повёрнутом
 # корпусе) — норма, порог -0.55. Запястье не вывернуто.
 var bad=0
 var worst=1.
 var best=-1.
 var worst_fl=-1.
 var worst_bend=0.
 for r in rows:
  if r.label=="SwordAttackLeft" and r.t>=0.15 and r.t<=0.95:
   worst=minf(worst,r.pf)
   best=maxf(best,r.pf)
   worst_fl=maxf(worst_fl,r.fl)
   worst_bend=maxf(worst_bend,r.bend)
   if r.pf<-0.55 or r.pf>0.6 or r.fl>0.6 or r.bend>55.:bad+=1
 print("Left palm.fwd range=[",worst,",",best,"] max fing.left=",worst_fl," worst bend°=",worst_bend," bad samples=",bad)
 quit(1 if bad>0 else 0)
