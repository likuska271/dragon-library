shader_type spatial;
render_mode cull_disabled,unshaded,depth_draw_never;
uniform sampler2D grain : repeat_enable,filter_linear_mipmap;
void vertex(){VERTEX.x+=UV.y*(1.9*sin(TIME*.61+VERTEX.y*.15)+1.4*sin(VERTEX.y*.25));}
void fragment(){
 vec2 uv=UV*vec2(.65,.29)-vec2(.0,TIME*.145);
 float a=texture(grain,uv).r;
 float b=texture(grain,uv*vec2(2.4,1.3)).g;
 float edge=smoothstep(.0,.24,min(UV.x,1.-UV.x)+.14*(a-.5));
 ALBEDO=mix(vec3(.23,.76,.83),vec3(1.,1.,1.),clamp(a+.43*b,0.,1.));
 ALPHA=edge*(1.-smoothstep(.26,1.,UV.y))*(.28+1.05*a*b);}
