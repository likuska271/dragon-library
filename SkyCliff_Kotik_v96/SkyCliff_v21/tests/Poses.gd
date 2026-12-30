extends SceneTree
var p
var sk
var name_now
var low
var mindist
var tip
var count=0
var bad=0
func _initialize():call_deferred("go")
func capture():
 if name_now==null:return
 var hand=p.SWORD.gp(sk,"Hand.R")
 var grip=hand*Vector3(0,.098,-.039)
 var chest=p.SWORD.gp(sk,"Chest").origin
 var hips=p.SWORD.gp(sk,"Hips").origin
 low=min(low,grip.y,hand.origin.y)
 mindist=min(mindist,grip.distance_to(Geometry3D.get_closest_point_to_segment(grip,hips,chest)))
 tip=min(tip,(hand*Vector3(-1.067,.098,-.039)).y)
 count+=1
func go():
 var scene=load("res://world/Mountain.tscn").instantiate()
 root.add_child(scene)
 p=scene.get_node("Climber")
 sk=p.model.get_node("Char/Skeleton3D")
 p.weapon_taken=true
 p.equip_weapon(true)
 p.set_physics_process(false)
 p.ap.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
 sk.skeleton_updated.connect(capture)
 for clip in p.ap.get_animation_list():
  if clip=="RESET":continue
  name_now=clip
  low=100.
  mindist=100.
  tip=100.
  p.ap.play(clip,0)
  var length=p.ap.get_animation(clip).length
  var n=ceili(length*30)
  for i in n+1:
   p.ap.seek(length*i/n,true)
   await physics_frame
  print(clip," ",snappedf(low,.001)," ",snappedf(mindist,.001)," ",snappedf(tip,.001))
  if low<.04 or mindist<.13 or tip<0:bad+=1
 print("samples ",count," flagged ",bad)
 quit(bad)
