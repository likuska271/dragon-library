extends SceneTree
# v77: выгрузка частей коры энта (тело+ноги) для Blender boolean union.
# Группы: ent{V}_body/armL/armR/legL/legR, tree{N} (кора), tree{N}_vine.
# Координаты сразу блендерные: (x, -z, y), импорт без конверсии осей.
const AncientOak=preload("res://world/forest/AncientOak.gd")
const EntScript=preload("res://actors/skeleton/Ent.gd")
var out_dir:="/tmp/v77/parts"
func _initialize()->void:call_deferred("go")
func write_obj(group:String,part:int,tris:Array)->void:
 var dir:=out_dir+"/"+group
 DirAccess.make_dir_recursive_absolute(dir)
 var f:=FileAccess.open(dir+"/part%02d.obj"%part,FileAccess.WRITE)
 var lines:=PackedStringArray()
 for i in tris.size():
  var v:Array=tris[i]
  var p:Vector3=v[0]; var n:Vector3=v[1]; var uv:Vector2=v[2]; var c:Color=v[3]
  lines.append("v %.5f %.5f %.5f %.4f %.4f %.4f"%[p.x,-p.z,p.y,c.r,c.g,c.b])
  lines.append("vn %.4f %.4f %.4f"%[n.x,-n.z,n.y])
  lines.append("vt %.4f %.4f"%[uv.x,uv.y])
 for t in tris.size()/3:
  var a:=t*3+1
  lines.append("f %d/%d/%d %d/%d/%d %d/%d/%d"%[a,a,a,a+1,a+1,a+1,a+2,a+2,a+2])
 f.store_string("\n".join(lines)+"\n")
 f.close()
func mesh_tris(mi:MeshInstance3D,xf:Transform3D)->Array:
 var tris:Array=[]
 var mesh:Mesh=mi.mesh
 for s in mesh.get_surface_count():
  var arrays:Array=mesh.surface_get_arrays(s)
  var verts:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
  var normals:PackedVector3Array=arrays[Mesh.ARRAY_NORMAL]
  var uvs:PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV] if arrays[Mesh.ARRAY_TEX_UV]!=null else PackedVector2Array()
  var colors:PackedColorArray=arrays[Mesh.ARRAY_COLOR] if arrays[Mesh.ARRAY_COLOR]!=null else PackedColorArray()
  var idx:PackedInt32Array=arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX]!=null else PackedInt32Array()
  var order:Array=[]
  if idx.size()>0:
   for i in idx:order.append(i)
  else:
   for i in verts.size():order.append(i)
  for i in order:
   var p:Vector3=xf*verts[i]
   var n:Vector3=(xf.basis* normals[i]).normalized()
   var uv:Vector2=uvs[i] if i<uvs.size() else Vector2.ZERO
   var c:Color=colors[i] if i<colors.size() else Color(0.9,0.88,0.84)
   tris.append([p,n,uv,c])
 return tris
func dump_ent(variant:int)->void:
 var e=EntScript.new()
 e.variant=variant
 root.add_child(e)
 # build() уже вызван из _ready
 var groups:Dictionary={"body":[],"armL":[],"armR":[],"legL":[],"legR":[]}
 var arm_nodes:Array=[]
 var leg_nodes:Array=[]
 for a in e.arms:arm_nodes.append(a[0])
 for l in e.legs:leg_nodes.append(l[0])
 var stack:Array=[[e.body,Transform3D.IDENTITY,"body"]]
 while not stack.is_empty():
  var item:Array=stack.pop_back()
  var node:Node=item[0]; var xf:Transform3D=item[1]; var group:String=item[2]
  for ch in node.get_children():
   var g:String=group
   var cx:Transform3D=xf
   if ch in arm_nodes:
    g="armL" if arm_nodes.find(ch)==0 else "armR"
    cx=Transform3D.IDENTITY
   elif ch in leg_nodes:
    g="legL" if leg_nodes.find(ch)==0 else "legR"
    cx=Transform3D.IDENTITY
   elif ch==e.crown:
    continue
   elif ch is Node3D:
    cx=xf*(ch as Node3D).transform
   if ch is MeshInstance3D:
    var mi:=ch as MeshInstance3D
    if mi.material_override==e.bark_m or mi.material_override==e.bark_plain:
     groups[g].append(mesh_tris(mi,cx))
   if ch.get_child_count()>0:
    stack.append([ch,cx,g])
 for g in groups:
  var parts:Array=groups[g]
  for i in parts.size():
   write_obj("ent%d_%s"%[variant,g],i,parts[i])
  print("ent",variant," ",g," parts ",parts.size())
 e.queue_free()
func dump_trees(count:int)->void:
 var meta:Dictionary={"trees":[]}
 for v in count:
  var wood:=SurfaceTool.new(); wood.begin(Mesh.PRIMITIVE_TRIANGLES)
  var vine_leaves:=SurfaceTool.new(); vine_leaves.begin(Mesh.PRIMITIVE_TRIANGLES)
  var leaf_xforms:Array=[]; var leaf_colors:Array=[]; var fungi:Array=[]
  AncientOak.collect_on=true
  AncientOak.collect_parts=[]
  AncientOak.ancient_tree(wood,vine_leaves,leaf_xforms,leaf_colors,fungi,
   0.0,0.0,1.0,300+v*73,1.0,func(x:float,z:float)->float:return 0.0)
  AncientOak.collect_on=false
  var parts:Array=AncientOak.collect_parts.duplicate()
  for i in parts.size():
   write_obj("tree%d"%v,i,parts[i])
  # лианы-листья одним мешем без булева
  var vine_mi:=MeshInstance3D.new(); vine_mi.mesh=vine_leaves.commit()
  write_obj("tree%d_vine"%v,0,mesh_tris(vine_mi,Transform3D.IDENTITY))
  var leaves:Array=[]
  for i in leaf_xforms.size():
   var xf:Transform3D=leaf_xforms[i]; var c:Color=leaf_colors[i]
   leaves.append([xf.basis.x.x,xf.basis.x.y,xf.basis.x.z,
    xf.basis.y.x,xf.basis.y.y,xf.basis.y.z,
    xf.basis.z.x,xf.basis.z.y,xf.basis.z.z,
    xf.origin.x,xf.origin.y,xf.origin.z,c.r,c.g,c.b])
  var fung:Array=[]
  for xf_v in fungi:
   var xf:Transform3D=xf_v
   fung.append([xf.basis.x.x,xf.basis.x.y,xf.basis.x.z,
    xf.basis.y.x,xf.basis.y.y,xf.basis.y.z,
    xf.basis.z.x,xf.basis.z.y,xf.basis.z.z,
    xf.origin.x,xf.origin.y,xf.origin.z])
  meta.trees.append({"leaves":leaves,"fungi":fung})
  print("tree",v," parts ",parts.size()," leaves ",leaves.size())
 var f:=FileAccess.open("/tmp/v72/bark_meta.json",FileAccess.WRITE)
 f.store_string(JSON.stringify(meta))
 f.close()
func go()->void:
 for v in 3:dump_ent(v)
 print("ENT DUMP DONE")
 quit(0)
