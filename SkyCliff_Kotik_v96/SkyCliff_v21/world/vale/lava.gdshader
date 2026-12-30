shader_type spatial;
render_mode unshaded;
uniform sampler2D grain:repeat_enable;
varying vec3 w;
void vertex(){w=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
void fragment(){
 vec2 uv=w.xz*.08;
 float x=texture(grain,uv+TIME*.008).r+.24*texture(grain,uv*3.-TIME*.018).g;
 ALBEDO=mix(vec3(.12,.014,.006),vec3(1.,.18,.01),smoothstep(.48,.62,x))+vec3(1.,.65,.18)*exp(-45.*abs(x-.67));
}
