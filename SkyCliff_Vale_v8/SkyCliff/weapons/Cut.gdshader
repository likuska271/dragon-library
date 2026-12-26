shader_type spatial;
render_mode unshaded, depth_draw_never, shadows_disabled;
uniform vec4 origins[5];
uniform vec4 tangents[5];
uniform vec4 widths[5];
uniform vec4 depths[5];
uniform bool hide_cut = false;
varying vec3 point;
varying vec3 face;
void vertex(){
 point=VERTEX;
 face=NORMAL;
}
void fragment(){
 float ink=0.0;
 float edge=0.0;
 for(int i=0;i<5;i++){
  if(origins[i].w<=0.0 || dot(face,normalize(depths[i].xyz))<0.24){continue;}
  vec3 d=point-origins[i].xyz;
  float x=dot(d,tangents[i].xyz);
  float z=abs(dot(d,depths[i].xyz));
  if(abs(x)>1.0 || z>1.0){continue;}
  float y=dot(d,widths[i].xyz)+0.085*sin(x*24.0)+0.04*sin(x*61.0);
  float r=abs(y)/max(0.01,1.0-x*x);
  float w=1.0-smoothstep(0.5,1.0,z);
  ink=max(ink,w*(1.0-smoothstep(0.52,1.0,r)));
  edge=max(edge,w*(1.0-smoothstep(0.9,1.5,r)));
 }
 if(edge<0.01){discard;}
 ALBEDO=mix(hide_cut?vec3(.46,.065,.037):vec3(.81,.57,.32),hide_cut?vec3(.112,.007,.004):vec3(.065,.032,.018),ink);
 ALPHA=edge*.92;
}
