shader_type spatial;
render_mode cull_disabled;
uniform float beat;
uniform float fold;
void vertex(){
 float s=sign(VERTEX.x);
 float x=abs(VERTEX.x);
 float k=smoothstep(.35,6.8,x);
 float a=sin(beat-.87*k)*.65+.08;
 float reach=max(0.,x-.37);
 vec3 open=vec3(s*(.37+reach*cos(a)),VERTEX.y+reach*sin(a),VERTEX.z+.43*k*cos(beat));
 vec3 rest=vec3(s*(.37+reach*.22),VERTEX.y+sin(k*3.14)*.72-.88*k,VERTEX.z*.61+reach*.64);
 VERTEX=mix(open,rest,fold);
 NORMAL=normalize(vec3(-s*sin(a),cos(a),.16));
}
void fragment(){
 ALBEDO=COLOR.rgb*COLOR.rgb;
 ROUGHNESS=.52;
 EMISSION=ALBEDO*.09;}
