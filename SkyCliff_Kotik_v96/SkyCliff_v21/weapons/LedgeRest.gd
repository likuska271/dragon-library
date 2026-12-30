extends RefCounted
# The grip is pinned in world space even as the root, hips and elbow move.
var anchor=Transform3D.IDENTITY
var weight=0.
var placing=0.
var lifting=0.
var origin=Transform3D.IDENTITY
func begin(actor):
 var side=actor.hand_sign()
 var lateral=Vector3.UP.cross(actor.facing)*side
 var axis=(-lateral*.8660254-actor.facing*.5).normalized()
 var profile=actor.weapon_profile
 var offset=clampf(profile.butt*.55,.08,.17)
 var handle=actor.edge_point-lateral*.305+actor.facing*offset
 var hit=actor.ray(handle+Vector3.UP*.15,handle-Vector3.UP*.17)
 if hit and hit.normal.y>.84:handle.y=hit.position.y
 anchor=Transform3D(Basis(axis.cross(Vector3.UP),axis,Vector3.UP),handle+Vector3.UP*(profile.depth+.006))
 origin=actor.held_weapon.global_transform
 update(actor)
func update(actor):
 # Меч всё время в руке: на уступ не кладём и обратно не «телепортируем»,
 # когда персонаж встаёт. weight=0 отключает и руку-к-уступу в Balance.
 placing=0.
 lifting=0.
 weight=0.
func transform_for(gripped):
 return gripped
