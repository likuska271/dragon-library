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
 // чуть наружу, иначе след тонул в поверхности и его не было видно
 VERTEX += NORMAL * 0.004;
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
  float core=1.0-smoothstep(0.3,0.75,r);
  float rim=(1.0-smoothstep(0.75,1.3,r))*smoothstep(0.3,0.75,r);
  ink=max(ink,w*core);
  edge=max(edge,w*max(core,rim*0.6));
 }
 if(edge<0.01){discard;}
 ALBEDO=mix(hide_cut?vec3(.62,.10,.05):vec3(.92,.74,.45),hide_cut?vec3(.16,.012,.006):vec3(.045,.020,.010),ink);
 ALPHA=edge;
}
