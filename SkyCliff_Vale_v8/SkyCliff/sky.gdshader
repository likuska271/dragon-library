shader_type sky;
uniform float dusk=0.0;
float hash(vec2 p){vec3 a=fract(p.xyx*.1031);a+=dot(a,a.yzx+33.33);return fract((a.x+a.y)*a.z);}
float n(vec2 p){vec2 i=floor(p),u=fract(p);u=u*u*(3.-2.*u);return mix(mix(hash(i),hash(i+vec2(1,0)),u.x),mix(hash(i+vec2(0,1)),hash(i+1.),u.x),u.y);}
float fb(vec2 p){float f=0.;float a=.51;for(int i=0;i<6;i++){f+=a*n(p);p=mat2(vec2(1.7,1.1),vec2(-1.1,1.7))*p;a*=.5;}return f;}
void sky(){
vec3 d=EYEDIR;
float h=pow(max(0.,d.y),.52);
vec3 col=mix(mix(vec3(.86,.95,1.),vec3(.11,.47,.86),h),mix(vec3(1.,.72,.52),vec3(.34,.18,.46),h),dusk);
vec3 sun=normalize(vec3(-.48,.46-.34*dusk,-1.));
float k=max(0.,dot(d,sun));
col+=vec3(1.,.74,.44)*(.38*pow(k,14.)+1.6*pow(k,350.)+2.*smoothstep(.9994,.9996,k));
vec3 m=(d-normalize(vec3(.54,.31,-1.)))/.112;
if(length(m)<1.){
float z=sqrt(1.-dot(m,m));
float lit=clamp(.65*z-.68*m.x+.45*m.y,0.,1.);
vec3 moon=mix(vec3(.17,.24,.34),vec3(.99,.88,.72),lit)*(.6+fb(m.xy*7.));
col=mix(col,moon,.79*smoothstep(0.,.16,z));}
if(d.y>.008){
vec2 p=d.xz/(d.y+.04)*1.1+vec2(TIME*.008,0.);
float a=fb(p);
float l=fb(p+vec2(-.09,.06));
vec3 cloud=mix(vec3(.54,.65,.79),vec3(1.15,1.12,1.06),clamp(.64+(a-l)*3.,0.,1.))*mix(vec3(1.),vec3(1.,.69,.67),dusk);
col=mix(col,cloud,smoothstep(.48,.67,a)*smoothstep(.012,.13,d.y));}
COLOR=col;}
