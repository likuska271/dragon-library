shader_type spatial;
render_mode cull_disabled,world_vertex_coords;
uniform vec3 trail[5];
uniform float gust=1.;
void vertex(){
vec3 p=VERTEX;
float k=UV.y;
float cam_d=distance(CAMERA_POSITION_WORLD,p);
float g=sin(dot(p.xz,vec2(.31,.17))-TIME*2.7);
vec2 b=vec2(.076+.074*g,.046*sin(p.z*.71+TIME*2.))*gust;
if(cam_d<26.){b.x+=.028*sin(dot(p.xz,vec2(1.7,-.85))-TIME*4.8)*gust;}
if(cam_d<8.){
 vec2 push=vec2(0.);
 float peak=0.;
 for(int i=0;i<5;i++){
 vec3 d=p-trail[i];
 float w=(1.-smoothstep(.09,1.08,length(d.xz)))*(1.-smoothstep(1.,2.,abs(d.y)))*(1.-float(i)*.19);
 if(w>peak){peak=w;push=d.xz/max(length(d.xz),.12)*w;}}
 b+=push*.43;
}
float scale_y=clamp(length(MODEL_MATRIX[1].xyz),.26,1.78);
VERTEX.xz+=b*k*scale_y;
VERTEX.y-=min(.25,dot(b,b))*.85*k*scale_y;
NORMAL=vec3(0.,1.,0.);}
void fragment(){ALBEDO=COLOR.rgb*COLOR.rgb*.9;ROUGHNESS=1.;}
