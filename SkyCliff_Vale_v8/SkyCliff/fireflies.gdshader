shader_type spatial;
render_mode unshaded,blend_add,cull_disabled,depth_draw_never,shadows_disabled,fog_disabled;
uniform float brightness=1.;
varying float light;
void vertex(){
vec3 p=MODEL_MATRIX[3].xyz;
float seed=INSTANCE_CUSTOM.x*99.;
float t=TIME*(.61+INSTANCE_CUSTOM.y*.94)+seed;
p+=vec3(1.38*sin(t)+.52*cos(2.4*t),.55*sin(t*1.36)+.18*cos(t*3.1),1.34*cos(t*.76));
float d=distance(CAMERA_POSITION_WORLD,p);
light=brightness*(.09+.91*pow(.5+.5*sin(seed+TIME*2.6),2.))*(1.-smoothstep(20.,44.,d))*smoothstep(.35,1.5,d);
vec4 v=VIEW_MATRIX*vec4(p,1.);
v.xy+=VERTEX.xy*(.37+.018*d);
POSITION=PROJECTION_MATRIX*v;
}
void fragment(){
float r=length(UV-.5)*2.;
ALBEDO=mix(vec3(.58,.98,.12),vec3(1.,.98,.45),1.-smoothstep(.05,.32,r));
ALPHA=light*(1.-smoothstep(.038,.145,r)+.43*exp(-4.9*r))*(1.-smoothstep(.75,1.,r));}
