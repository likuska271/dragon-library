extends RefCounted
const CUT=preload("res://weapons/Cut.gdshader")
var geometry={}
var marked={}
var motion=Vector3.ZERO
func begin():
 marked.clear()
func surface(nodes,a,b):
 var best=INF
 var out=[]
 for m in nodes:
  if not m is MeshInstance3D or not m.mesh or not m.is_visible_in_tree():continue
  var x=m.to_local(a)
  var y=m.to_local(b)
  if m.get_aabb().grow(.001).intersects_segment(x,y)==null:continue
  var hit=segment_hit(m.mesh,x,y)
  if hit.is_empty():continue
  var dist=m.to_global(hit.position).distance_to(a)
  if dist<best:
   best=dist
   out=[m,hit.position,hit.normal]
 return out
func draw_cut(hit,hide=false):
 if hit.is_empty():return false
 var m=hit[0]
 if m.material_overlay and m.material_overlay.shader!=CUT:return false
 var basis=m.global_basis
 var normal=(basis.inverse().transposed()*hit[2]).normalized()
 var line=motion.slide(normal)
 if line.length()<.001:line=Vector3(.4,.8,.24).slide(normal)
 line=line.normalized()
 var axes=[hit[1],basis.transposed()*line/(.19 if hide else .26),basis.transposed()*normal.cross(line)/.027,basis.transposed()*normal/(.055 if hide else .034)]
 var fields=["origins","tangents","widths","depths"]
 if not m.material_overlay:
  var overlay=ShaderMaterial.new()
  overlay.shader=CUT
  overlay.set_shader_parameter("hide_cut",hide)
  m.material_overlay=overlay
 var idx=m.get_meta("cut_count",0)
 for j in 4:
  var values=m.get_meta(fields[j],PackedVector4Array())
  values.resize(5)
  var v=axes[j]
  values[idx%5]=Vector4(v.x,v.y,v.z,1.)
  m.set_meta(fields[j],values)
  m.material_overlay.set_shader_parameter(fields[j],values)
 m.set_meta("cut_count",idx+1)
 return true
func scenery(hero,a,b):
 var hit=hero.ray(a,b)
 if hit.is_empty() or marked.has(hit.collider):return
 var parent=hit.collider.get_parent()
 var nodes=[parent.get_node("Highlands")] if hit.collider.name=="Stone" and parent.has_node("Highlands") else parent.get_children()
 # Точка и нормаль уже есть из физического луча: не ищем треугольники
 # по огромному мешу земли/скалы, иначе построение сетки вешает игру.
 var best=null;var best_vol=INF;var best_local=Vector3.ZERO
 for m in nodes:
  if not m is MeshInstance3D or not m.mesh or not m.is_visible_in_tree():continue
  var local=m.to_local(hit.position)
  var box=m.get_aabb()
  if not box.grow(.25).has_point(local):continue
  var vol=box.size.x*box.size.y*box.size.z
  if vol<best_vol:best_vol=vol;best=m;best_local=local
 if best:
  var n=(best.global_basis.transposed()*hit.normal).normalized()
  if draw_cut([best,best_local,n]):marked[hit.collider]=true
func target(nodes,a,b,near_point,inside,hide):
 var hit=surface(nodes,a,b)
 if hit.is_empty():
  var along=near_point.direction_to(inside)
  hit=surface(nodes,near_point-along*.16,inside)
  if hit and hit[0].to_global(hit[1]).distance_to(near_point)>.18:return
 draw_cut(hit,hide)

# TriangleMesh в Godot 4.4 не отдаёт intersect_segment в GDScript,
# поэтому пересечение отрезка с треугольниками считаем сами (сетка-кэш по мешу).
func segment_hit(mesh,x,y):
 if not geometry.has(mesh):
  var faces=mesh.get_faces()
  if faces.size()>240000:
   geometry[mesh]={"faces":PackedVector3Array(),"cells":{},"cell":0.6}
   return {}
  var cells={}
  var cell=0.6
  for i in range(0,faces.size()-2,3):
   var lo=faces[i].min(faces[i+1]).min(faces[i+2])
   var hi=faces[i].max(faces[i+1]).max(faces[i+2])
   var a=Vector3i((lo/cell).floor())
   var b=Vector3i((hi/cell).floor())
   if (b.x-a.x+1)*(b.y-a.y+1)*(b.z-a.z+1)>512:continue
   for cx in range(a.x,b.x+1):
    for cy in range(a.y,b.y+1):
     for cz in range(a.z,b.z+1):
      var key=Vector3i(cx,cy,cz)
      if not cells.has(key):cells[key]=[]
      cells[key].append(i)
  geometry[mesh]={"faces":faces,"cells":cells,"cell":cell}
 var data=geometry[mesh]
 var faces=data.faces
 var dir=y-x
 var len=dir.length()
 if len<0.0001:return {}
 dir/=len
 var seen={}
 var best=len
 var out={}
 var steps=maxi(1,ceili(len/(data.cell*0.5)))
 for s in steps+1:
  var key=Vector3i(((x+dir*len*float(s)/steps)/data.cell).floor())
  for i in data.cells.get(key,[]):
   if seen.has(i):continue
   seen[i]=true
   var v0=faces[i]
   var e1=faces[i+1]-v0
   var e2=faces[i+2]-v0
   var pv=dir.cross(e2)
   var det=e1.dot(pv)
   if abs(det)<0.0000001:continue
   var inv=1.0/det
   var tv=x-v0
   var u=tv.dot(pv)*inv
   if u<-0.001 or u>1.001:continue
   var qv=tv.cross(e1)
   var v=dir.dot(qv)*inv
   if v<-0.001 or u+v>1.001:continue
   var t=e2.dot(qv)*inv
   if t<0.0 or t>best:continue
   best=t
   var n=e1.cross(e2).normalized()
   if n.dot(dir)>0.0:n=-n
   out={"position":x+dir*t,"normal":n}
 return out
