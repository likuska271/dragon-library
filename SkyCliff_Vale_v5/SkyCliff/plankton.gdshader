shader_type spatial;
render_mode unshaded,blend_add,cull_disabled,depth_draw_never,shadows_disabled,fog_disabled;
varying float strength;
void vertex(){
 vec3 r=MODEL_MATRIX[3].xyz;
 float t=TIME*.34+r.x;
 vec3 offset=vec3(sin(t),TIME*(.27+INSTANCE_CUSTOM.x*.36),cos(t));
 vec3 p=mod(r+offset-CAMERA_POSITION_WORLD+15.,30.)-15.;
 strength=(1.-smoothstep(8.,15.,length(p)))*(.4+.56*abs(sin(t*2.)));
 vec4 h=VIEW_MATRIX*vec4(p+CAMERA_POSITION_WORLD,1.);
 h.xy+=VERTEX.xy*(.032+.21*pow(INSTANCE_CUSTOM.y,3.));
 POSITION=PROJECTION_MATRIX*h;
}
void fragment(){
 float d=length(UV-.5)*2.;
 ALBEDO=vec3(.69,1.,.79);
 ALPHA=(1.-smoothstep(.04,.59,d)+.26*exp(-d*3.))*strength;}
