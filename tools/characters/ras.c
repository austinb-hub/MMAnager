#include <math.h>
// rasterise uv triangles, interpolating k attributes. tri: n x 3 indices into uv and attr corner arrays (already expanded: n*3)
void ras(int n,const float*uv,const float*at,int k,int W,int H,float*out,unsigned char*mask){
 for(int i=0;i<n;i++){const float*p=uv+i*6;float x0=p[0],y0=p[1],x1=p[2],y1=p[3],x2=p[4],y2=p[5];
  float A=(x1-x0)*(y2-y0)-(x2-x0)*(y1-y0);if(fabsf(A)<1e-9f)continue;
  int lx=floorf(fminf(x0,fminf(x1,x2))-.5f),hx=ceilf(fmaxf(x0,fmaxf(x1,x2))),ly=floorf(fminf(y0,fminf(y1,y2))-.5f),hy=ceilf(fmaxf(y0,fmaxf(y1,y2)));
  if(lx<0)lx=0;if(ly<0)ly=0;if(hx>=W)hx=W-1;if(hy>=H)hy=H-1;
  for(int y=ly;y<=hy;y++)for(int x=lx;x<=hx;x++){float px=x+.5f,py=y+.5f;float b=((px-x0)*(y2-y0)-(x2-x0)*(py-y0))/A,c=((x1-x0)*(py-y0)-(px-x0)*(y1-y0))/A,a=1-b-c;
   const float e=-1e-4f;if(a<e||b<e||c<e)continue;float*o=out+(long)(y*W+x)*k;const float*q=at+(long)i*3*k;for(int j=0;j<k;j++)o[j]=a*q[j]+b*q[k+j]+c*q[2*k+j];mask[y*W+x]=1;}}}
// grow filled texels outwards r times
void grow(float*im,unsigned char*m,int k,int W,int H,int r){static const int dx[8]={1,-1,0,0,1,1,-1,-1},dy[8]={0,0,1,-1,1,-1,1,-1};
 for(int it=0;it<r;it++){for(int y=0;y<H;y++)for(int x=0;x<W;x++){long i=y*(long)W+x;if(m[i])continue;int c=0;float s[16]={0};for(int d=0;d<8;d++){int X=x+dx[d],Y=y+dy[d];if(X<0||Y<0||X>=W||Y>=H)continue;long j=Y*(long)W+X;if(m[j]==1){c++;for(int q=0;q<k;q++)s[q]+=im[j*k+q];}}
   if(c){for(int q=0;q<k;q++)im[i*k+q]=s[q]/c;m[i]=2;}}
  for(long i=0;i<(long)W*H;i++)if(m[i]==2)m[i]=1;}}
