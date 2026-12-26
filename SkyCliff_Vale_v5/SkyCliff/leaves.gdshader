shader_type spatial;
render_mode cull_disabled;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
varying vec3 w;
uniform sampler2D sprig : filter_linear_mipmap;
uniform float gust=1.;
void vertex(){w=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;float h=max(smoothstep(.35,10.,VERTEX.y),.46*step(1.,UV.x));float g=sin(dot(w.xz,vec2(.31,.17))-TIME*2.7);vec3 d=vec3(.11+.135*g+.04*sin(w.y*2.+TIME*4.),0.,.11*sin(TIME*1.78+w.x*.41));VERTEX+=transpose(mat3(MODEL_MATRIX))*d*h*gust/max(.45,dot(MODEL_MATRIX[0].xyz,MODEL_MATRIX[0].xyz));}
void fragment(){
vec2 p=w.xz+vec2(.52,.91)*w.y;
float g=texture(grain,p/1.7).r;
float s=texture(grain,p/6.).g;

ALBEDO=COLOR.rgb*COLOR.rgb*(.25+.64*g+.64*s);
if(UV.x>1.){
 vec4 leaf=texture(sprig,UV-vec2(2.,0.));
 if(leaf.a<.43) discard;
 ALBEDO=COLOR.rgb*COLOR.rgb*(.33+leaf.r*.66);
 EMISSION=ALBEDO*.13;}
ROUGHNESS=1.;}
