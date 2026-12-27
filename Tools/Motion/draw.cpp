#include <cmath>
#include <algorithm>
#include <cstdio>
#include <cstdint>
#include <vector>
using namespace std;
struct V{
 float x,y,z;
 V operator+(V b)const{return {x+b.x,y+b.y,z+b.z};}
 V operator-(V b)const{return {x-b.x,y-b.y,z-b.z};}
 V operator*(float k)const{return {x*k,y*k,z*k};}
};
inline float dot(V a,V b){return a.x*b.x+a.y*b.y+a.z*b.z;}
inline V cross(V a,V b){return {a.y*b.z-a.z*b.y,a.z*b.x-a.x*b.z,a.x*b.y-a.y*b.x};}
inline float len(V a){return sqrtf(dot(a,a));}
inline V norm(V a){return a*(1.f/(len(a)+1.e-16f));}
inline V reciprocal(V a){return a*(1.f/(dot(a,a)+1e-16f));}
struct Part{float shape,color;V pos,a,b,c;};
struct Pixel{float z; uint32_t color;};int W,H;Pixel* buffer;
inline int channel(float x){return (int)min(255.f,max(0.f,x));}
inline uint32_t shade(V n,V base,float metal){
 float d=clamp(-.46f*n.x-.76f*n.y+.45f*n.z,-1.f,1.f);
 float spec=max(0.f,-.277f*n.x-.437f*n.y+.856f*n.z);
 float spec2=spec*spec;spec2*=spec2;spec2*=spec2;spec2*=spec2;
 float lit=.78f+.25f*d+.05f*max(0.f,d)+.04f*n.z;
 float e=(1-n.z),rim=e*e*e;
 float shine=spec2*(metal+9.f)+rim*16.f;
 return channel(base.x*lit+shine+1)<<16|channel(base.y*lit+shine+2)<<8|channel(base.z*lit+shine+4);
}
void draw(Part q){
 const V P=q.pos;
 int color=(int)q.color;
 V C={(float)(color>>16),(float)(color>>8&255),(float)(color&255)};
 int kind=(int)q.shape;
 bool orb=kind==0,box=kind==2,shadow=kind==3;
 V A=reciprocal(q.a),B=reciprocal(q.b),D=reciprocal(q.c);
 float X=fabsf(q.a.x)+fabsf(q.b.x)+fabsf(q.c.x), Y=fabsf(q.a.y)+fabsf(q.b.y)+fabsf(q.c.y);
 if(orb||shadow){X=sqrtf(q.a.x*q.a.x+q.b.x*q.b.x+q.c.x*q.c.x);Y=sqrtf(q.a.y*q.a.y+q.b.y*q.b.y+q.c.y*q.c.y);}
 int xmin=max(0,int(P.x-X)),xmax=min(W-1,int(P.x+X)+1),ymin=max(0,int(P.y-Y)),ymax=min(H-1,int(P.y+Y)+1);
 float glow=(C.z<165.f?20:3);
 V sq0=A*A.x+B*B.x,sq1=A*A.y+B*B.y,sq2=A*A.z+B*B.z;
 if(orb||shadow){sq0=sq0+D*D.x;sq1=sq1+D*D.y;sq2=sq2+D*D.z;}
 float inv=1.f/max(1e-15f,sq2.z);
 for(int y=ymin;y<=ymax;++y){
  float dy=(y+.5f)-P.y;
  for(int x=xmin;x<=xmax;++x){
   float dx=x+.5f-P.x;Pixel &px=buffer[y*W+x];float z=0;V n={};
   if(!box){
    V g=sq0*dx+sq1*dy;
    float mid=-g.z*inv, s=1.f-dx*g.x-dy*g.y-mid*g.z;
    if(s<0)continue;
    if(shadow){
     float v=s*s*(float)color;unsigned c=px.color;
     if(px.z<-1e6f)px.color=(channel((c>>16)-v)<<16)|(channel((c>>8&255)-v*.93f)<<8)|channel((c&255)-v*.8f);
     continue;
    }
    float dz=sqrtf(s*inv);
    z=mid+dz;
    if(!orb){
      float k=dx*D.x+dy*D.y, h=k+z*D.z;
      if(fabsf(h)>1){
       if(fabsf(D.z)<1e-8f)continue;
       float cap=((D.z>0?1.f:-1.f)-k)/D.z;
       if(cap>z||cap<mid-dz)continue;
       z=cap;n=D*(D.z>0?1.f:-1.f);
      }
    }
    if(z+P.z<=px.z)continue;
    if(n.z==0)n=g+sq2*z;
   }else{
    float lo=-1e8f,hi=1e8f;
    for(V v:{A,B,D}){
     float k=dx*v.x+dy*v.y;
     if(fabsf(v.z)<1e-7f){if(fabsf(k)>1){hi=-1e10f;break;}continue;}
     float m=-k/v.z, r=fabsf(1/v.z);
     if(m+r<hi){hi=m+r;n=v*(v.z>0?1.f:-1.f);}
     lo=max(lo,m-r);
    }
    if(hi<lo||hi+P.z<=px.z)continue;
    z=hi;
   }
   px.z=P.z+z;px.color=shade(norm(n),C,glow);
  }
 }
}
int main(){
 int cfg[4];if(!fread(cfg,sizeof cfg,1,stdin))return 1;
 int frames=cfg[0],w=cfg[1],h=cfg[2],aa=cfg[3];W=w*aa;H=h*aa;
 vector<Pixel> buf(W*H);buffer=buf.data();
 vector<uint8_t> rgb(w*h*3);
 for(int frame=0;frame<frames;frame++){
  int count=0;if(fread(&count,4,1,stdin)!=1||count>8000)return 2;
  vector<Part> parts(count); if(fread(parts.data(),sizeof(Part),count,stdin)!=count)return 3;
  for(int k=0;k<W*H;k++)buffer[k]={-1e8f,0xf6f7f9};
  for(auto part:parts)draw(part);
  for(int y=0;y<h;y++)for(int x=0;x<w;x++){
   int r=0,g=0,b=0;
   for(int yy=0;yy<aa;yy++)for(int xx=0;xx<aa;xx++){
    Pixel &px=buffer[(y*aa+yy)*W+x*aa+xx];auto c=px.color;
    float f=1;
    if(px.z>-1e5f){
     int index=(y*aa+yy)*W+x*aa+xx;
     if(x>0&&x+1<w&&y>0&&y+1<h){
      float n=min({buffer[index-1].z,buffer[index+1].z,buffer[index-W].z,buffer[index+W].z});
      if(n<px.z-8.f*aa)f=.84f;
     }
    }
    r+=(c>>16)*f;g+=(c>>8&255)*f;b+=(c&255)*f;
   }
   int i=(y*w+x)*3;rgb[i]=r/(aa*aa);rgb[i+1]=g/(aa*aa);rgb[i+2]=b/(aa*aa);
  }
  fwrite(rgb.data(),rgb.size(),1,stdout);
 }
}
