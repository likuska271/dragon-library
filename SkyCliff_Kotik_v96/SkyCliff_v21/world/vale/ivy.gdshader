shader_type spatial;
render_mode cull_disabled;
uniform sampler2D leaf : source_color,filter_linear_mipmap;
uniform float gust=1.;
void vertex(){
vec3 p=VERTEX;
float k=1.-UV.y;
VERTEX.x+=k*gust*(.079*sin(.31*p.x+.17*p.z-TIME*2.7)+.035*sin(p.x*4.+TIME*5.));
VERTEX.y+=k*.041*sin(TIME*3.+p.z*2.);
}
void fragment(){
vec4 c=texture(leaf,UV);
ALPHA=c.a;
ALPHA_SCISSOR_THRESHOLD=.42;
ALBEDO=c.rgb*COLOR.rgb;
EMISSION=c.rgb*COLOR.rgb*.22;
ROUGHNESS=.72;}
