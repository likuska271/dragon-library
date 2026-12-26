shader_type spatial;
uniform sampler2D grain : repeat_enable,filter_linear_mipmap;
uniform vec3 tint : source_color;
uniform int kind;
varying vec3 p;
varying vec3 n;
float hash(vec2 v){return fract(sin(dot(mod(v,91.),vec2(23.41,57.775)))*1234.5);}
void vertex(){p=VERTEX*vec3(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz),length(MODEL_MATRIX[2].xyz));n=abs(NORMAL);}
void fragment(){
 vec2 u=(n.y>.5?p.xz:(n.x>.5?p.zy:p.xy));
 float a=texture(grain,u/2.1).r;
 float b=texture(grain,u*.97).g;
 vec2 v=u;
 if(kind==1){v*=vec2(1.47,2.95);v.x+=.5*mod(floor(v.y),2.);v+=.037*(a-.5);}
 else if(kind==2){v*=vec2(2.4,3.8);v.x+=.5*mod(floor(v.y),2.);}
 else {if(kind==3)v=v.yx;v*=vec2(.34,4.55);v.x+=hash(vec2(floor(v.y)));}
 vec2 e=min(fract(v),1.-fract(v));
 float gap=min(e.x*2.,e.y);
 float bevel=smoothstep(.017,.064,gap);
 float m=hash(floor(v));
 float rings=sin(v.y*34.+a*6.+4.*sin(v.x*6.+b*.52));
 float f=(.69+.38*m+.41*(a+b-1.)+((kind==0||kind==3)?.09*rings:0.));
 ALBEDO=mix(tint*.28,tint*f,bevel);
 NORMAL=normalize(NORMAL+.43*vec3(dFdx(f+bevel),dFdy(f+bevel),0.));
 ROUGHNESS=.85;}
