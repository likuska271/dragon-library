extends RefCounted
# Sample after skeleton modifiers, hand mirroring and the gear attachment.
var scars=preload("res://weapons/Scars.gd").new()
var struck={}
var previous=Transform3D.IDENTITY
var primed=false
var frame_id=-1
func begin():
 scars.begin()
 struck.clear()
 primed=false
 frame_id=-1
func sample(hero,sk):
 if frame_id==Engine.get_physics_frames():return
 frame_id=Engine.get_physics_frames()
 var armed=hero.weapon_equipped
 var offset=hero.attack_length-hero.attack_t-(hero.weapon_profile.hit_time if armed else .23)
 if offset<(-.082 if armed else -.09) or offset>(.121 if armed else .086):return
 var now=hero.held_weapon.global_transform
 if not armed:
  var hand=sk.get_bone_global_pose(sk.find_bone("Hand."+hero.attack_name.right(1)))
  now=sk.global_transform*hand
 if not primed:previous=now
 primed=true
 var end=hero.weapon_profile.tip if armed else .135
 var start=minf(.21,end*.3) if armed else .064
 var radius=clampf(hero.weapon_profile.depth*.69,.022,.069) if armed else .071
 var travel=previous.origin.distance_to(now.origin)+end*previous.basis.y.angle_to(now.basis.y)
 var count=clampi(ceili(travel/(radius*1.1)),1,40)
 if armed:
  scars.motion=now*Vector3.UP*end-previous*Vector3.UP*end
  var solver=hero.balance.solver
  if solver.touching:scars.scenery(hero,solver.probe_from,solver.probe_to)
 for i in count:
  var pose=previous.interpolate_with(now,float(i+1)/count)
  var a=pose.origin+pose.basis.y*start
  var b=pose.origin+pose.basis.y*end
  if armed:scars.scenery(hero,a,b)
  contact(hero,a,b,radius,armed)
 previous=now
func contact(hero,a,b,radius,armed):
 var world=hero.get_parent()
 var shoulder=hero.global_position+Vector3.UP*1.18
 for foe in (world.forest.foes if world.get("forest") and world.forest.built else []):
  # v72: труп кабана тоже можно резать — шрамы и кровь как по живому,
  # только без урона и смерти второй раз
  var corpse=foe.hp<=0 and foe.get("blood_kind")=="red"
  if (foe.hp<=0 and not corpse) or struck.has(foe):continue
  var c=foe.global_position+Vector3.UP*(.45 if corpse else 1.1)
  if c.distance_squared_to(a)>pow(a.distance_to(b)+2.5,2):continue
  var half=.38 if corpse else .8
  var pair=Geometry3D.get_closest_points_between_segments(a,b,c-Vector3.UP*half,c+Vector3.UP*half)
  if pair[0].distance_to(pair[1])>radius+foe.girth+.25:continue
  if not hero.ray(shoulder,pair[0]).is_empty():continue
  if armed:scars.target(meshes_of(foe),a,b,pair[0],pair[1],true);world.blood_fx(pair[0],scars.motion,foe.get("blood_kind") if foe.get("blood_kind") else "none")
  struck[foe]=true
  if not corpse:foe.hurt(hero.weapon_profile.damage if armed else 14)
  hero.play_sound(hero.THUD,-6)
 if struck.has(world.dummy) or a.distance_to(world.dummy.global_position)>a.distance_to(b)+2.5:return
 for piece in world.dummy_swing.get_children():
  var local=piece.global_transform.affine_inverse()
  var extent=piece.global_basis.get_scale().abs()
  var pad=Vector3.ONE*radius/extent
  var box=AABB(-Vector3.ONE*.5-pad,Vector3.ONE+pad*2.)
  var hit=box.intersects_segment(local*a,local*b)
  if hit==null:continue
  if not hero.ray(shoulder,a).is_empty() or not hero.ray(a,piece.global_transform*hit).is_empty():continue
  if armed:scars.target(world.dummy_swing.get_children(),a,b,piece.global_transform*hit,piece.global_position,false) # царапина на ближайшей детали, мишень не прячет след
  struck[world.dummy]=true
  world.hit_dummy(hero.hit_power)
  hero.play_sound(hero.THUD,-8)
  break

func meshes_of(node):
 var out=[]
 for c in node.get_children():
  if c is MeshInstance3D:out.append(c)
  out+=meshes_of(c)
 return out
