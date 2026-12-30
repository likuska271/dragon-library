extends SceneTree
# v76: энт крупно на открытом месте + пик удара (руки ближе)
var cam:Camera3D
func shot(name:String)->void:
 for i in 2:await physics_frame
 await RenderingServer.frame_post_draw
 await RenderingServer.frame_post_draw
 DirAccess.make_dir_recursive_absolute("/tmp/ent76")
 root.get_texture().get_image().save_png("/tmp/ent76/"+name+".png")
 print("shot ",name)
func _initialize()->void:call_deferred("go")
func go()->void:
 var world=load("res://world/Mountain.tscn").instantiate()
 root.add_child(world)
 for i in 15:await physics_frame
 for ch in world.get_children():
  if ch is CanvasLayer:ch.visible=false
 world.cycle.speed=0.0; world.cycle.elapsed=0.0; world.cycle.apply()
 var p=world.get_node("Climber")
 p.override_input=true
 var ent=null
 for f in world.forest.foes:
  if f.has_method("awaken") and f.get("variant")!=null:ent=f;break
 print("ent spawn pos=",ent.global_position," reach=",ent.reach)
 # портрет на открытом стартовом месте, спавн проверен отдельно в v75
 ent.global_position=Vector3(0,world.forest.ground_h(0.0,12.0),12.0)
 ent.rotation.y=0.35
 p.global_position=ent.global_position+Vector3(60,2,60)
 p.velocity=Vector3.ZERO
 cam=Camera3D.new(); cam.fov=45.0; cam.far=400.0; root.add_child(cam); cam.current=true
 var c:Vector3=ent.global_position
 var fwd:=Vector3(sin(ent.rotation.y),0,cos(ent.rotation.y))
 var side:=Vector3(fwd.z,0,-fwd.x)
 cam.global_position=c+fwd*9.5+side*2.5+Vector3.UP*2.8; cam.look_at(c+Vector3.UP*2.5)
 ent.awaken(); ent.raise_t=1.0; ent.raise=1.0; ent.wait=0.0
 for i in 25:await physics_frame
 cam.global_position=c+fwd*8.5+side*2.2+Vector3.UP*2.6; cam.look_at(c+Vector3.UP*2.4)
 # удар сбоку на пике: видно, как далеко когти от тела
 ent.attack()
 var peak:=Vector3.ZERO
 for i in 26:
  await physics_frame
  for a in ent.arms:
   var s:float=a[1]
   var claw:Vector3=ent.global_transform.affine_inverse()*(a[0].global_transform*Vector3(s*1.8,-2.38,0.46))
   if claw.z>peak.z:peak=claw
 print("attack claw peak local=",peak)
 cam.global_position=c+side*8.5+fwd*0.8+Vector3.UP*2.4; cam.look_at(c+fwd*0.5+Vector3.UP*2.0)
 await shot("ent-attack-side")
 # второй удар спереди
 for i in 40:await physics_frame
 ent.attack()
 for i in 26:await physics_frame
 cam.global_position=c+fwd*8.5+side*1.6+Vector3.UP*2.6; cam.look_at(c+Vector3.UP*2.4)
 await shot("ent-attack-front")
 print("DONE")
 quit(0)
