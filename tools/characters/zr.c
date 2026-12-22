#include <math.h>
#include <stdlib.h>
// tiny z-buffer preview: verts in camera space (x right, y up, z away), per vertex shade colour
void draw(int nf,const int*f,const float*v,const float*c,float fl,int W,int H,float*zb,unsigned char*im){
 for(int i=0;i<nf;i++){const float*a=v+f[i*3]*3,*b=v+f[i*3+1]*3,*d=v+f[i*3+2]*3;if(a[2]<.1f||b[2]<.1f||d[2]<.1f)continue;
  float X[3]={W*.5f+fl*a[0]/a[2],W*.5f+fl*b[0]/b[2],W*.5f+fl*d[0]/d[2]},Y[3]={H*.5f-fl*a[1]/a[2],H*.5f-fl*b[1]/b[2],H*.5f-fl*d[1]/d[2]},Z[3]={a[2],b[2],d[2]};
  float A=(X[1]-X[0])*(Y[2]-Y[0])-(X[2]-X[0])*(Y[1]-Y[0]);if(fabsf(A)<1e-6f)continue;
  int x0=fmaxf(0,floorf(fminf(X[0],fminf(X[1],X[2])))),x1=fminf(W-1,ceilf(fmaxf(X[0],fmaxf(X[1],X[2])))),y0=fmaxf(0,floorf(fminf(Y[0],fminf(Y[1],Y[2])))),y1=fminf(H-1,ceilf(fmaxf(Y[0],fmaxf(Y[1],Y[2]))));
  const float*C[3]={c+f[i*3]*3,c+f[i*3+1]*3,c+f[i*3+2]*3};
  for(int y=y0;y<=y1;y++)for(int x=x0;x<=x1;x++){float px=x+.5f,py=y+.5f,u=((px-X[0])*(Y[2]-Y[0])-(X[2]-X[0])*(py-Y[0]))/A,w=((X[1]-X[0])*(py-Y[0])-(px-X[0])*(Y[1]-Y[0]))/A,t=1-u-w;if(u<0||w<0||t<0)continue;
   float z=t*Z[0]+u*Z[1]+w*Z[2];long k=y*(long)W+x;if(z>=zb[k])continue;zb[k]=z;for(int q=0;q<3;q++){float s=t*C[0][q]+u*C[1][q]+w*C[2][q];im[k*3+q]=s>255?255:s<0?0:s;}}}}
