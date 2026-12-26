shader_type spatial;
render_mode cull_disabled, world_vertex_coords;
varying vec3 w;
void vertex(){
 w=VERTEX;
 float t=TIME*1.17+w.z*.52+.39*w.x;
 VERTEX.xz+=vec2(sin(t+w.y*.72),.42*sin(t*1.24+w.y*.39))*UV.y;
 NORMAL=normalize(vec3(NORMAL.x*.53,.66+abs(NORMAL.y),NORMAL.z*.53));
}
void fragment(){
 vec3 c=COLOR.rgb;
 float line=abs(UV.x-.5);
 float glow=smoothstep(.71,.99,max(c.b,c.r));
 float pat=sin(w.z*3.+TIME+sin(w.x*2.7+TIME*.83)*2.1)+sin(w.x*2.6+w.y*3.+sin(w.z*3.+TIME));
 ALBEDO=c*c*(.83+.28*line+.25*exp(-line*28.)+.57*exp(-abs(pat)*6.));
 EMISSION=c*c*(.055+.16*glow);
 ROUGHNESS=.52;}
