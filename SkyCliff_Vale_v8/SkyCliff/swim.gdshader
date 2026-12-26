shader_type spatial;
render_mode cull_disabled;
varying vec3 p;
void vertex(){
 p=VERTEX;
 float a=TIME*8.1+MODEL_MATRIX[3].x*1.7;
 VERTEX.z+=.17*sin(a+p.x*5.)*smoothstep(.0,.63,-p.x);
 VERTEX.y+=.028*sin(a*.52+p.x*3.);
}
void fragment(){
 float shine=pow(1.-abs(dot(NORMAL,VIEW)),2.);
 ALBEDO=COLOR.rgb*COLOR.rgb*(.87+.13*sin(p.x*48.+p.y*23.))+.16*shine;
 EMISSION=ALBEDO*.26; if(distance(vec3(p.xy,abs(p.z)),vec3(.282,.034,.104))<.063) EMISSION=vec3(.25,1.5,1.45);
 METALLIC=.27;
 ROUGHNESS=.25;}
