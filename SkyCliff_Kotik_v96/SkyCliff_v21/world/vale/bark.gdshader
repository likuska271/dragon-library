shader_type spatial;
render_mode cull_disabled;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
varying vec3 w;
varying float top;
void vertex(){top=NORMAL.y;w=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
void fragment(){
vec2 p=vec2(w.x+.71*w.z,w.y*.26+.15*w.z)+.094*sin(w.y*.65+w.xz);
float a=texture(grain,p/9.).r;
float b=texture(grain,p/2.5).g;
float c=texture(grain,w.xz/7.).b;
float moss=smoothstep(.48,.84,top+.38*(c-.5));
vec3 bark=mix(vec3(.048,.019,.016),vec3(.29,.114,.046),smoothstep(.26,.86,.54*a+.46*b));
ALBEDO=mix(bark,vec3(.17,.34,.058)*(.3+c*1.38),moss)*(.64+.7*b);
EMISSION=ALBEDO*(.135+.23*moss);
ROUGHNESS=.94;
NORMAL=normalize(NORMAL+vec3(dFdx(a+b),dFdy(a+b),0.)*.6);
}
