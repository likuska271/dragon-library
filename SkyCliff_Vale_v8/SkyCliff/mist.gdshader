shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled, fog_disabled, shadows_disabled;
uniform sampler2D depth_map : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D vapor : repeat_enable, filter_linear_mipmap;
uniform float dusk;
uniform float drift;
void vertex(){POSITION=vec4(VERTEX.xy,1.,1.);}
vec2 atlas(float slice,vec2 p){
 slice=mod(slice,64.);
 return (vec2(mod(slice,8.),floor(slice/8.))*130.+1.+fract(p)*128.)/1040.;}
float cloudfield(vec3 p){
 float layer=p.y*128.;
 return mix(textureLod(vapor,atlas(floor(layer),p.xz),0.).r,
 textureLod(vapor,atlas(floor(layer)+1.,p.xz),0.).r,fract(layer));}
void fragment(){
float depth=textureLod(depth_map,SCREEN_UV,0.).x;
vec4 eye=INV_PROJECTION_MATRIX*vec4(vec3(SCREEN_UV,depth)*2.-1.,1.);
vec3 ray=(INV_VIEW_MATRIX*vec4(eye.xyz/eye.w,0.)).xyz;
float distance_max=min(length(ray),1480.);
vec3 d=normalize(ray);
vec3 o=CAMERA_POSITION_WORLD;
float alpha=0.;
vec3 col=vec3(0.);
vec3 tint=mix(vec3(1.,.992,.98),vec3(1.,.704,.64),dusk);
vec3 shade=mix(vec3(.59,.711,.847),vec3(.62,.395,.52),dusk);
float jitter=fract(52.982*fract(dot(FRAGCOORD.xy,vec2(.06711056,.00583715))));
float start=0.;
float stop=distance_max;
if(abs(d.y)>.0001){
 float a=(12.-o.y)/d.y;
 float b=(214.-o.y)/d.y;
 start=max(start,min(a,b));
 stop=min(stop,max(a,b));}
if(stop<=start || o.y<0.) discard;
float stride=clamp((stop-start)/36.,4.,38.);
vec2 wind=vec2(drift*1.52,drift*.51);
for(int i=0;i<42;i++){
 float t=start+(float(i)+jitter)*stride;
 if(t>stop || alpha>.977)break;
 vec3 p=o+t*d;
 vec2 xz=p.xz-wind;
 float large=cloudfield(vec3(xz.x,45.,xz.y)/710.);
 float level=111.+(large-.5)*67.;
 float y=(p.y-level)/51.;
 float low=abs(p.y-29.-(large-.5)*35.)/17.;
 if(abs(y)>1.3 && low>1.3) continue;
 float shape=cloudfield(vec3(xz.x,p.y*1.41,xz.y)/345.);
 float wisps=cloudfield(vec3(xz.x-wind.x*.33,p.y,xz.y)/98.);
 float m=large*.36+shape*.48+wisps*.16;
 float density=smoothstep(.525,.737,m-.26*y*y);
 float local=smoothstep(.516,.766,m-.26*low*low);
 float fog=.055*density+.016*local;
 if(fog<.0001)continue;
 float light=clamp(.63+y*.46+(wisps-.5)*.49+(shape-.5)*.39-density*.32,.01,1.);
 float cover=(1.-exp(-fog*stride))*(1.-alpha);
 col+=mix(shade,tint*1.055,light)*cover;
 alpha+=cover;
}
ALBEDO=col/max(alpha,.00001);
ALPHA=alpha;
}
