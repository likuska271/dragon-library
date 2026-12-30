// Sweep tapered capsules into a signed distance field. Surface nets share vertices at forks.
#include <vector>
#include <cmath>
#include <cstdio>
#include <algorithm>
using namespace std;
struct P{
 float x,y,z;
 P operator+(P b)const{return {x+b.x,y+b.y,z+b.z};}
 P operator-(P b)const{return {x-b.x,y-b.y,z-b.z};}
 P operator*(float s)const{return {x*s,y*s,z*s};}
 float dot(P b)const{return x*b.x+y*b.y+z*b.z;}
 float norm()const{return sqrtf(dot(*this));}
 P cross(P b)const{return {y*b.z-z*b.y,z*b.x-x*b.z,x*b.y-y*b.x};}
};
struct Ball{P c;float r;};
const float h=.62f;
const P base={-126,-24,-380};
const int W=410,H=92,D=670,N=W*H*D;
vector<float> field(N,6);
vector<int> id(N,-1);
vector<P> verts,normals;
vector<int> indices;
void join(vector<Ball> &v){
 float size=v[0].r;
 float blend=clamp(.26f*size,.24f,1.68f);
 vector<pair<int,float>> cells;
 for(int k=1;k<(int)v.size();k++){
  Ball a=v[k-1],b=v[k]; P dir=b.c-a.c;
  float r=max(a.r,b.r)+blend+h*1.6f;
  float inv=1.f/max(.000001f,dir.dot(dir));
  P lo=(a.c-base)*(1/h),hi=(b.c-base)*(1/h);
  int x0=max(0,int(min(lo.x,hi.x)-r/h)),x1=min(W-1,int(max(lo.x,hi.x)+r/h));
  int y0=max(0,int(min(lo.y,hi.y)-r/h)),y1=min(H-1,int(max(lo.y,hi.y)+r/h));
  int z0=max(0,int(min(lo.z,hi.z)-r/h)),z1=min(D-1,int(max(lo.z,hi.z)+r/h));
  for(int z=z0;z<=z1;z++)for(int y=y0;y<=y1;y++)for(int x=x0;x<=x1;x++){
   P p=base+P{x*h,y*h,z*h}-a.c;
   float t=clamp(p.dot(dir)*inv,0.f,1.f);
   float d=(p-dir*t).norm()-a.r-(b.r-a.r)*t;
   if(d>blend+h*1.55f)continue;
   int q=x+W*(y+H*z);
   if(id[q]<0){id[q]=cells.size();cells.emplace_back(q,d);}
   else cells[id[q]].second=min(cells[id[q]].second,d);
  }
 }
 for(auto [q,d]:cells){
  float t=max(0.f,1-abs(d-field[q])/blend);
  field[q]=min(field[q],d)-t*t*blend*.25f; id[q]=-1;
 }
}
void tri(int a,int b,int c){
 if(min({a,b,c})<0){fprintf(stderr,"broken cell\n");exit(2);}
 P n=(verts[b]-verts[a]).cross(verts[c]-verts[a]);
 for(int i:{a,b,c})normals[i]=normals[i]+n;
 for(int i:{a,c,b})indices.push_back(i);
}
int main(){
 int m;int count=0;
 while(scanf("%d",&m)==1){
  vector<Ball> v(m);
  for(auto &b:v)if(scanf("%f%f%f%f",&b.c.x,&b.c.y,&b.c.z,&b.r)!=4)return 3;
  join(v);count++;
 }
 int stride[]={1,W,W*H};
 P axis[]={{h,0,0},{0,h,0},{0,0,h}};
 int ofs[8]={0,1,W,W+1,W*H,W*H+1,W*H+W,W*H+W+1};
 for(int z=0;z<D-1;z++)for(int y=0;y<H-1;y++)for(int x=0;x<W-1;x++){
  int q=x+W*(y+H*z);
  if(abs(field[q])>1.3f)continue;
  int mask=0;
  for(int i=0;i<8;i++)if(field[q+ofs[i]]<0)mask|=1<<i;
  if(mask==0||mask==255)continue;
  P mid={};int num=0;
  for(int i=0;i<8;i++)for(int j=0;j<3;j++){
   if(i&(1<<j))continue;
   float a=field[q+ofs[i]],b=field[q+ofs[i]+stride[j]];
   if((a<0)==(b<0))continue;
   mid=mid+P{(i&1)*h,((i>>1)&1)*h,((i>>2)&1)*h}+axis[j]*(a/(a-b));num++;
  }
  P p=base+P{x*h,y*h,z*h}+mid*(1.f/num);
  id[q]=verts.size();verts.push_back(p);normals.push_back({});
  for(int j=0;j<3;j++){
   if((field[q]<0)==(field[q+stride[j]]<0))continue;
   int u=stride[(j+1)%3],v=stride[(j+2)%3];
   if(field[q]>=0)swap(u,v);
   tri(id[q],id[q-u],id[q-u-v]);tri(id[q],id[q-u-v],id[q-v]);
  }
 }
 for(auto &p:normals)p=p*(1.f/max(.000001f,p.norm()));
 int nv=verts.size(),ni=indices.size();
 fprintf(stderr,"%d sweeps %d vertices %d tris\n",count,nv,ni/3);
 fwrite(&nv,4,1,stdout);fwrite(&ni,4,1,stdout);
 fwrite(verts.data(),12,nv,stdout);fwrite(normals.data(),12,nv,stdout);fwrite(indices.data(),4,ni,stdout);
}
