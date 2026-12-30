extends SceneTree
func _initialize():call_deferred("test")
func test():
 var scene=load("res://world/Mountain.tscn").instantiate()
 root.add_child(scene)
 var p=scene.get_node("Climber")
 p.override_input=true
 p.choose_hand("--left" in OS.get_cmdline_user_args())
 p.weapon_taken=true;p.equip_weapon(true)
 var last=0
 var max_delta=0.
 var prev=p.position
 for i in 2400:
  await physics_frame
  if p.stage>last:
   print("STAGE ",p.stage," ",p.position)
   last=p.stage
  if p.stage==8:break
  var row=scene.route[p.stage+1]
  var offset=Vector3(row[0]-p.position.x,0,row[2]-p.position.z)
  max_delta=max(max_delta,prev.distance_to(p.position))
  prev=p.position
  p.drive=Vector3(clamp(offset.x,-1.,1.),0,-1).normalized()
  if not p.climbing and p.is_on_floor() and abs(offset.z)<(2.42 if p.stage==3 else .87):p.jump_buf=.17
 print("ASSIST ",p.assist_count)
 print("END ",p.stage," ",p.position," max delta ",max_delta)
 p.drive=Vector3.ZERO
 p.reset(true)
 for i in 120:
  await physics_frame
  p.fast=true
  p.drive=Vector3.FORWARD
 print("IMPACTS ",p.impacts)
 p.position=Vector3(0,-10,0)
 await physics_frame
 await physics_frame
 print("FALL RESET ",p.position)
 scene.queue_free()
 await process_frame
 await process_frame
 quit(0 if last==8 else 1)
