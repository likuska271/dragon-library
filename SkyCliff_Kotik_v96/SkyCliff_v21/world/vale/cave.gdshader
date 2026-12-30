shader_type spatial;
render_mode cull_disabled;
uniform sampler2D grain : repeat_enable,filter_linear_mipmap;
uniform vec3 glow : source_color;
varying vec3 p;
varying vec3 w;
void vertex(){p=VERTEX;w=(MODEL_MATRIX*vec4(p,1.)).xyz;}
void fragment(){
 if(p.z>0. || (abs(p.z+75.)<10. && abs(p.x)<30. && p.y-.34*p.z<1.))discard;
 vec3 n=normalize(cross(dFdx(w),dFdy(w)));
 vec2 uv=p.xz+vec2(.51,.91)*p.y;
 vec3 weights=pow(abs(n),vec3(3.));
 weights/=max(.001,weights.x+weights.y+weights.z);
 float g=dot(weights,vec3(texture(grain,p.zy/11.).r,texture(grain,p.xz/11.).r,texture(grain,p.xy/11.).r));
 float a=texture(grain,uv/2.5).b;
 float m=texture(grain,uv/41.).g;
 float light=1.-smoothstep(0.,19.,distance(w,CAMERA_POSITION_WORLD));
 float nl=abs(dot(n,normalize(CAMERA_POSITION_WORLD-w)));
 float ore=1.-smoothstep(.0,.018,abs(m+.12*a-.52));
 float entrance=smoothstep(-26.,0.,p.z);
 float f=.2+.68*g+.46*a;
 vec3 rock=mix(vec3(.16,.18,.23),vec3(.54,.44,.33),m);
 float pulse=pow(max(0.,cos(p.z*.523599)),2.)*.5+.5;
 float nearwall=smoothstep(.15,.83,1.-abs(n.y));
 float lightpool=exp(-abs(sin(p.z*.2618))*2.4)*smoothstep(.41,.64,m+.13*a);
 EMISSION=glow*.024*lightpool; ALBEDO=glow*(.17*lightpool+.08*nearwall)*pulse+rock*f*(.21+light*(.42+.69*nl)+entrance)+glow*(.17+.59*ore)*smoothstep(.34,.75,g)*(.67+.2*sin(TIME+p.z*.1));
}
