extends MeshInstance3D
# Короткий шлейф за клинком, виден только во время самого рубящего движения.
var climber
var points:=[]  # [возраст, основание, остриё]
const LIFE:=0.044
func _ready():
 top_level=true
 mesh=ImmediateMesh.new()
 cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 var m:=StandardMaterial3D.new()
 m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
 m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
 m.cull_mode=BaseMaterial3D.CULL_DISABLED
 m.vertex_color_use_as_albedo=true
 material_override=m
 physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
func _process(dt):
 global_transform=Transform3D.IDENTITY
 for p in points:p[0]+=dt
 points=points.filter(func(p):return p[0]<LIFE)
 var t=climber.attack_length-climber.attack_t
 if climber.attack_t>0 and climber.weapon_equipped:
  if abs(t-climber.weapon_profile.hit_time)<.085 and climber.weapon_profile.show_trail:
   var s:Transform3D=climber.held_weapon.get_global_transform_interpolated()
   var end=s*(Vector3.UP*climber.weapon_profile.tip*.985)
   if not points.is_empty() and end.distance_to(points[-1][2])>.72:points.clear()
   points.append([0.0,s*(Vector3.UP*climber.weapon_profile.tip*.6),end])
 mesh.clear_surfaces()
 if points.size()<2:return
 mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
 for p in points:
  var a:float=.27*(1.0-p[0]/LIFE)
  mesh.surface_set_color(Color(1,1,1,0)); mesh.surface_add_vertex(p[1])
  mesh.surface_set_color(Color(.92,.96,1,a)); mesh.surface_add_vertex(p[2])
 mesh.surface_end()
