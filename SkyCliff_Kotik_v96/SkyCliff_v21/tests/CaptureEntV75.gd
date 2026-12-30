extends SceneTree
# v75: показать энта-монстра крупно, проверить спавн
var cam:Camera3D
func shot(name:String)->void:
 for i in 3:await physics_frame
 await RenderingServer.frame_post_draw
 await RenderingServer.frame_post_draw
 DirAccess.make_dir_recursive_absolute("/tmp/ent75")
 root.get_texture().get_image().save_png("/tmp/ent75/"+name+".png")
 print("shot ",name)
func _initialize()->void:call_deferred("go")
func go()->void:
 var world=load("res://world/Mountain.tscn").instantiate()
 root.add_child(world)
 for i in 30:await physics_frame
 for ch in world.get_children():
  if ch is CanvasLayer:ch.visible=false
 world.cycle.speed=0.0; world.cycle.elapsed=0.0; world.cycle.apply()
 var p=world.get_node("Climber")
 p.override_input=true
 print("hero start ",p.global_position)
 var ents:Array=[]
 for f in world.forest.foes:
  if f.has_method("awaken") and f.get("variant")!=null:ents.append(f)
 print("ENTS ",ents.size())
 for e in ents:
  var meshes:=0
  var stack:Array=[e]
  while not stack.is_empty():
   var n=stack.pop_back()
   if n is MeshInstance3D and n.mesh!=null and n.visible:meshes+=1
   for c in n.get_children():stack.append(c)
  print("ent variant=",e.variant," pos=",e.global_position," awake=",e.awake," use_baked=",e.use_baked," visible_meshes=",meshes," dist_from_hero_start=",snappedf(e.global_position.distance_to(p.global_position),0.1))
 if ents.is_empty():
  print("FAIL no ents"); quit(1); return
 var ent=ents[0]
 # героя далеко, чтобы энт спал деревом на первом кадре
 p.global_position=ent.global_position+Vector3(60,2,60)
 p.velocity=Vector3.ZERO
 cam=Camera3D.new(); cam.fov=45.0; cam.far=400.0; root.add_child(cam); cam.current=true
 for i in 20:await physics_frame
 var c:Vector3=ent.global_position
 cam.global_position=c+Vector3(3.2,2.6,9.5); cam.look_at(c+Vector3(0,2.5,0))
 await shot("ent-sleeping")
 ent.awaken()
 for i in 100:await physics_frame
 print("after awaken awake=",ent.awake," raise=",ent.raise)
 cam.global_position=c+Vector3(2.6,2.4,8.0); cam.look_at(c+Vector3(0,2.4,0))
 await shot("ent-awake")
 cam.global_position=c+Vector3(0.7,3.7,3.4); cam.look_at(c+Vector3(0,3.35,0.15))
 await shot("ent-face")
 cam.global_position=c+Vector3(-5.5,3.4,6.5); cam.look_at(c+Vector3(0,2.2,0))
 await shot("ent-side")
 # удар: пик замаха, замер когтей относительно тела энта
 ent.attack()
 var peak_fwd:=0.0; var peak_pos:=Vector3.ZERO
 for i in 30:
  await physics_frame
  for a in ent.arms:
   var s:float=a[1]
   var claw:Vector3=ent.global_transform.affine_inverse()*(a[0].global_transform*Vector3(s*1.8,-2.38,0.46))
   if claw.z>peak_fwd:peak_fwd=claw.z; peak_pos=claw
  if i==24:
   cam.global_position=c+Vector3(2.6,2.4,8.0); cam.look_at(c+Vector3(0,2.4,0))
   await shot("ent-attack")
   cam.global_position=c+Vector3(8.0,2.2,0.6); cam.look_at(c+Vector3(0,2.0,0.4))
   await shot("ent-attack-side")
 print("attack claw peak local pos=",peak_pos," forward=",snappedf(peak_fwd,0.01)," reach=",ent.reach)
 print("DONE")
 quit(0)
