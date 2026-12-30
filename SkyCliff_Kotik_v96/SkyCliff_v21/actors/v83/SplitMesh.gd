extends RefCounted
# v90: статичный Meshy-меш одним куском (без скелета) режем шейдером
# на тело и ноги: каждая нога — тот же меш, но discard всего, кроме
# её куска ниже среза, на своём пивоте в бедре. Так ноги реально
# шагают, а не качается всё тело целиком («картонная» анимация).
# Срез ноги чуть выше среза тела — перекрытие прячется внутри тела,
# дырки на стыке нет.

const SHADER_CODE:="""
shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform int mode = 0;
uniform float cut = -0.3;
uniform float x_sign = 1.0;
uniform float z_split = 0.0;
uniform float z_sign = 0.0;
varying vec3 local_pos;
void vertex() { local_pos = VERTEX; }
void fragment() {
	if (mode == 0) {
		if (local_pos.y < cut) discard;
	} else {
		if (local_pos.y > cut) discard;
		if (local_pos.x * x_sign < 0.0) discard;
		if (z_sign != 0.0 && (local_pos.z - z_split) * z_sign < 0.0) discard;
	}
	ALBEDO = texture(albedo_tex, UV).rgb;
	ROUGHNESS = 0.92;
	SPECULAR = 0.25;
}
"""

# parts: [{pivot:Vector3, mode:int, cut:float, x_sign:float,
#          z_split:float, z_sign:float}]
# Возвращает Array[Node3D] пивотов в том же порядке, что parts.
static func build(parent:Node3D, glb_path:String, model_scale:float, model_pos:Vector3, parts:Array)->Array:
	var scene:Node3D=load(glb_path).instantiate()
	var src:MeshInstance3D=scene.find_children("*","MeshInstance3D",true,false)[0]
	var mesh:Mesh=src.mesh
	var tex:Texture2D=null
	var mat:Material=mesh.surface_get_material(0)
	if mat is StandardMaterial3D:
		tex=(mat as StandardMaterial3D).albedo_texture
	var shader:=Shader.new()
	shader.code=SHADER_CODE
	var pivots:Array=[]
	for part in parts:
		var pivot:=Node3D.new()
		pivot.position=part.pivot
		parent.add_child(pivot)
		var mi:=MeshInstance3D.new()
		mi.mesh=mesh
		mi.scale=Vector3.ONE*model_scale
		mi.position=model_pos-part.pivot
		var sm:=ShaderMaterial.new()
		sm.shader=shader
		sm.set_shader_parameter("albedo_tex",tex)
		sm.set_shader_parameter("mode",int(part.mode))
		sm.set_shader_parameter("cut",float(part.cut))
		sm.set_shader_parameter("x_sign",float(part.get("x_sign",1.0)))
		sm.set_shader_parameter("z_split",float(part.get("z_split",0.0)))
		sm.set_shader_parameter("z_sign",float(part.get("z_sign",0.0)))
		mi.material_override=sm
		pivot.add_child(mi)
		pivots.append(pivot)
	scene.free()
	return pivots
