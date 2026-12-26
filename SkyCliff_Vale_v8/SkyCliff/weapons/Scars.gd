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
  if not geometry.has(m.mesh):geometry[m.mesh]=m.mesh.generate_triangle_mesh()
  if not geometry[m.mesh]:continue
  var hit=geometry[m.mesh].intersect_segment(x,y)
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
 var axes=[hit[1],basis.transposed()*line/(.128 if hide else .173),basis.transposed()*normal.cross(line)/.008,basis.transposed()*normal/(.042 if hide else .021)]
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
 var exact=surface(nodes,a,b)
 if exact and exact[0].to_global(exact[1]).distance_to(hit.position)<.19 and draw_cut(exact):marked[hit.collider]=true
func target(nodes,a,b,near_point,inside,hide):
 var hit=surface(nodes,a,b)
 if hit.is_empty():
  var along=near_point.direction_to(inside)
  hit=surface(nodes,near_point-along*.16,inside)
  if hit and hit[0].to_global(hit[1]).distance_to(near_point)>.18:return
 draw_cut(hit,hide)
