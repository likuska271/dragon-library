shader_type spatial;
render_mode cull_disabled;
varying vec3 w;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
void vertex(){w=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
void fragment(){
vec2 p=w.xz+vec2(.34,.71)*w.y;
float a=texture(grain,p/38.).r;
float b=texture(grain,p/5.).r;
float c=texture(grain,p/1.3).r;
ALBEDO=COLOR.rgb*(.28+.58*a+.64*b+.35*c);
if(w.y<0.){
float pat=sin(w.z*3.+TIME+sin(w.x*2.7+TIME*.83)*2.1)+sin(w.x*2.6+w.y*3.+sin(w.z*3.+TIME));
ALBEDO+=vec3(.17,.33,.15)*exp(-abs(pat)*5.5);}
ROUGHNESS=.94;
NORMAL=normalize(NORMAL+vec3(dFdx(b+c),dFdy(b+c),0.)*.65);
}
