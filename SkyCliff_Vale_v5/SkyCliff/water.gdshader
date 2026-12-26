shader_type spatial;
render_mode cull_disabled,unshaded,depth_draw_never;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
varying vec3 w;
void vertex(){w=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
void fragment(){
vec2 p=w.xz;
float t=TIME;
vec2 r=texture(grain,p*vec2(.045,.15)+vec2(.017,.04)*t).rg+texture(grain,p*.07-t*.022).gr-1.;
vec3 v=normalize(CAMERA_POSITION_WORLD-w);
vec3 n=normalize(vec3(r.x*.24,1.,r.y*.26));
float f=pow(1.-abs(dot(v,n)),3.);
float s=max(dot(reflect(-v,n),normalize(vec3(-.48,.46,-1.))),0.);
ALBEDO=mix(vec3(.018,.54,.52),vec3(.56,.84,.96),f)+r.x*.065+pow(s,140.)*vec3(2.,1.8,1.4);
ALPHA=.74+.25*f;}
