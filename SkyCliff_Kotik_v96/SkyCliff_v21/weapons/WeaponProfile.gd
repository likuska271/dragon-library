class_name WeaponProfile
extends Resource
## Mesh coordinates are converted to metres in the grip's frame. Local +Y points to the tip.
@export var mesh:Mesh
@export var title="Оружие"
@export_range(.001,100.,.001,"or_greater") var model_scale=1.
@export var grip_in_mesh=Vector3.ZERO
@export var alignment_degrees=Vector3.ZERO
@export var palm_offset=Vector3(0,.098,-.039)
@export_range(0.,20.) var wrist_degrees=14.
@export_range(0.,35.) var elbow_degrees=28.
@export_range(.01,.3) var give=.176
@export_range(.0,.4) var anticipation=.17
@export var damage=34
@export var attack_cost=7.
@export var hit_time=.57
@export var swing_clips=PackedStringArray(["SwordAttack","SwordAttackRight","SwordAttackLeft"])
@export var show_trail=true
@export var reach_override=0.
@export var radius_override=0.
@export var collision_mask=1
var tip=0.
var butt=0.
var width=0.
var depth=0.
var spans=[]
func local_model():
 var basis=Basis.from_euler(alignment_degrees*PI/180.)*model_scale
 return Transform3D(basis,-(basis*grip_in_mesh))
func attachment():
 return Transform3D(Basis(Vector3.BACK,PI/2),palm_offset)
func measure():
 spans.clear()
 if mesh==null:
  tip=.01
  butt=0.
  width=0.
  depth=0.
  return
 tip=0.
 butt=0.
 width=0.
 depth=0.
 var xf=local_model()
 var vertices=xf*mesh.get_faces()
 for p in vertices:
  tip=maxf(tip,p.y)
  butt=maxf(butt,-p.y)
  width=maxf(width,absf(p.x))
  depth=maxf(depth,absf(p.z))
 tip=maxf(.01,tip)
 # Edge interpolation also handles long triangles with no vertices inside the band.
 for side in [1.,-1.]:
  var size=tip if side>0 else butt
  if size<.005:continue
  var bins=clampi(ceili(size/.23),1,9)
  for k in bins:
   var lo=size*k/bins
   var hi=size*(k+1)/bins
   var radius=.012
   for j in vertices.size():
    var v=vertices[j]
    var u=vertices[j-2 if j%3==2 else j+1]
    var start=v.y*side
    var end=u.y*side
    if maxf(start,end)<lo or minf(start,end)>hi:continue
    if start>=lo and start<=hi:radius=maxf(radius,Vector2(v.x,v.z).length())
    if absf(start-end)<.00001:continue
    for plane in [lo,hi]:
     var f=(plane-start)/(end-start)
     if f>0 and f<1:
      var corner=v.lerp(u,f)
      radius=maxf(radius,Vector2(corner.x,corner.z).length())
   if radius_override>0:radius=radius_override
   spans.append(Vector3(lo*side,hi*side,radius))
func make_model():
 var mount=Node3D.new()
 var visual=MeshInstance3D.new()
 visual.mesh=mesh
 visual.transform=local_model()
 mount.add_child(visual)
 return mount
func attack_reach():
 return reach_override if reach_override>0 else 1.11+tip
func rest_height():
 return depth+.021
func icon_size():
 return maxf(.1,(tip+butt)*.79+width*.73)
