shader_type spatial;
render_mode cull_disabled,depth_prepass_alpha;
varying vec3 local;
void vertex(){
 local=VERTEX;
 float t=TIME*1.74+MODEL_MATRIX[3].x;
 VERTEX.xz*=1.+.086*sin(t-local.y*1.5);
 float w=smoothstep(.15,4.,-VERTEX.y);
 VERTEX.xz+=w*vec2(.73*sin(t*.71+VERTEX.y*1.04+VERTEX.x),.54*sin(t*.64+VERTEX.y+VERTEX.z));
 VERTEX.y+=.14*cos(t)*max(0.,VERTEX.y);
}
void fragment(){
 float rim=pow(1.-abs(dot(NORMAL,VIEW)),2.2);
 float rings=pow(abs(cos(atan(local.z,local.x+.00001)*8.)),16.);
 ALBEDO=COLOR.rgb*COLOR.rgb*.64;
 EMISSION=COLOR.rgb*(.24+.78*rim+.44*rings);
 ALPHA=.62+.24*rim+.12*rings;
 ROUGHNESS=.23;}
