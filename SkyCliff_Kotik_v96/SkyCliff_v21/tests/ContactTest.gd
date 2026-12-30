extends SceneTree
var p
var wall
var peak=0.
var gap=100.
var tests=0
var count=0
func _initialize():call_deferred("go")
func sample():
 if not p.held_weapon.visible:return
 var s=p.held_weapon.global_transform
 if p.balance.solver.touching:count+=1
 peak=max(peak,rad_to_deg(p.balance.solver.correction))
 if wall.visible:
  var tip=s*(Vector3.UP*p.weapon_profile.tip)
  gap=min(gap,tip.z-wall.position.z-.05)
func go():
 var scene=load("res://world/Mountain.tscn").instantiate()
 root.add_child(scene)
 p=scene.get_node("Climber")
 p.override_input=true
 p.choose_hand("--left" in OS.get_cmdline_user_args())
 wall=StaticBody3D.new()
 var shape=CollisionShape3D.new()
 shape.shape=BoxShape3D.new()
 shape.shape.size=Vector3(5,3,.1)
 wall.add_child(shape)
 scene.add_child(wall)
 wall.position=Vector3(0,1.5,.4)
 p.weapon_taken=true
 p.equip_weapon(true)
 p.model.get_node("Char/Skeleton3D").skeleton_updated.connect(sample)
 for i in 12:await physics_frame
 for z in [.85,1.,1.1,.8,.4]:
  var initial=wall.position.z
  for j in 35:
   wall.position.z=lerpf(initial,z,smoothstep(0.,35.,float(j+1)))
   await physics_frame
  for i in 25:await physics_frame
  print("z ",z," flex ",rad_to_deg(p.balance.solver.correction)," clearance ",gap)
 wall.visible=false
 wall.position.z=-20
 for i in 40:await physics_frame
 print("peak ",peak," touch frames ",count," remaining ",p.balance.solver.flex.length()," min gap ",gap)
 quit(0 if count>0 and peak<14.01 and p.balance.solver.flex.length()<.003 and gap>-.005 else 1)
