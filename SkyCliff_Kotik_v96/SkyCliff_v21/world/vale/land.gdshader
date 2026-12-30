shader_type spatial;
render_mode cull_disabled;
varying vec3 w;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
void vertex(){w=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
void fragment(){
vec3 wt=pow(abs(normalize(cross(dFdx(w),dFdy(w)))),vec3(3.));
wt/=max(.001,wt.x+wt.y+wt.z);
float a=dot(wt,vec3(texture(grain,w.zy/38.).r,texture(grain,w.xz/38.).r,texture(grain,w.xy/38.).r));
float b=dot(wt,vec3(texture(grain,w.zy/5.).r,texture(grain,w.xz/5.).r,texture(grain,w.xy/5.).r));
float c=dot(wt,vec3(texture(grain,w.zy/1.3).r,texture(grain,w.xz/1.3).r,texture(grain,w.xy/1.3).r));
ALBEDO=COLOR.rgb*(.28+.58*a+.64*b+.35*c);
if(w.y<0.){
float pat=sin(w.z*3.+TIME+sin(w.x*2.7+TIME*.83)*2.1)+sin(w.x*2.6+w.y*3.+sin(w.z*3.+TIME));
ALBEDO+=vec3(.17,.33,.15)*exp(-abs(pat)*5.5);}
ROUGHNESS=.94;
NORMAL=normalize(NORMAL+vec3(dFdx(b+c),dFdy(b+c),0.)*.65);
}
