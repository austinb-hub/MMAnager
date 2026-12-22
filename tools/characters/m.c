#include <stdio.h>
#include <stdlib.h>
#include <math.h>
#include <string.h>
#include <pthread.h>
typedef struct{float x,y,z;}V;
#define I static inline
I V v(float x,float y,float z){V a={x,y,z};return a;}
I V add(V a,V b){return v(a.x+b.x,a.y+b.y,a.z+b.z);} I V sub(V a,V b){return v(a.x-b.x,a.y-b.y,a.z-b.z);}
I V mul(V a,float s){return v(a.x*s,a.y*s,a.z*s);} I V mv(V a,V b){return v(a.x*b.x,a.y*b.y,a.z*b.z);}
I float dot(V a,V b){return a.x*b.x+a.y*b.y+a.z*b.z;} I V cross(V a,V b){return v(a.y*b.z-a.z*b.y,a.z*b.x-a.x*b.z,a.x*b.y-a.y*b.x);}
I float len(V a){return sqrtf(dot(a,a));} I V nrm(V a){return mul(a,1.f/(len(a)+1e-9f));}
I V mix(V a,V b,float t){return add(mul(a,1-t),mul(b,t));}
I float cl(float x,float a,float b){return x<a?a:x>b?b:x;} I float sst(float a,float b,float x){float t=cl((x-a)/(b-a),0,1);return t*t*(3-2*t);}
I float smin(float a,float b,float k){float h=k-fabsf(a-b);if(h<=0)return a<b?a:b;return (a<b?a:b)-h*h/(4*k);}
I float smax(float a,float b,float k){return -smin(-a,-b,k);}
typedef struct{V o,r,u,f;}Fr; // right(lateral), up, forward
I V tl(Fr*F,V p){V d=sub(p,F->o);return v(dot(d,F->r),dot(d,F->u),dot(d,F->f));}
I V tw(Fr*F,V p){return add(F->o,add(mul(F->r,p.x),add(mul(F->u,p.y),mul(F->f,p.z))));}
I V tdir(Fr*F,V p){return add(mul(F->r,p.x),add(mul(F->u,p.y),mul(F->f,p.z)));}
static Fr frame(V o,V f,V u){Fr F;F.o=o;F.u=nrm(u);F.r=nrm(cross(f,F.u));F.f=cross(F.u,F.r);return F;}
enum{CONE,ELL,BOX};
enum{SKIN,GLOVE,SHORTS,HAIR,CLOTH,TAPE,EYE,LIP,STEEL,BLACKPAD,WOOD,PANTS,SHOE,WHITE,NM};
typedef struct{int t,m,sub;V a,b;float ra,rb,k;Fr F;V R;}Pr;
typedef struct{Pr p[48];int n;V c;float r;}Part;
typedef struct{Part q[12];int n;V c;float r;Fr head,pel,ch;V skin,glove,shorts,trim,hair,cloth,pants;float beard,hairline,cut;int clothed;}Per;
static Per P[4];static int NP;static int CAGE=1,PORT=0,MASK=0;static float MV[6];static float LEGCUT=0;static float CR=4.1f;
static Part props;
I float dcone(V p,V a,V b,float r1,float r2){V ba=sub(b,a);float l2=dot(ba,ba),rr=r1-r2,a2=l2-rr*rr,il2=1.f/l2;V pa=sub(p,a);float y=dot(pa,ba),z=y-l2;V q=sub(mul(pa,l2),mul(ba,y));float x2=dot(q,q),y2=y*y*l2,z2=z*z*l2;float k=(rr>0?1:rr<0?-1:0)*rr*rr*x2;
 if((z>0?1:-1)*a2*z2>k)return sqrtf(x2+z2)*il2-r2;if((y>0?1:-1)*a2*y2<k)return sqrtf(x2+y2)*il2-r1;return (sqrtf(x2*a2*il2)+y*rr)*il2-r1;}
I float dell(V p,V R){float k0=len(v(p.x/R.x,p.y/R.y,p.z/R.z)),k1=len(v(p.x/(R.x*R.x),p.y/(R.y*R.y),p.z/(R.z*R.z)));return k0*(k0-1.f)/(k1+1e-6f);}
I float dbox(V p,V R,float r){V q=v(fabsf(p.x)-R.x+r,fabsf(p.y)-R.y+r,fabsf(p.z)-R.z+r);V m=v(fmaxf(q.x,0),fmaxf(q.y,0),fmaxf(q.z,0));return len(m)+fminf(fmaxf(q.x,fmaxf(q.y,q.z)),0)-r;}
I float dprim(Pr*q,V p){if(q->t==CONE)return dcone(p,q->a,q->b,q->ra,q->rb);V l=tl(&q->F,p);return q->t==ELL?dell(l,q->R):dbox(l,q->R,q->ra);}
static float dper(Per*A,V p,float best,int*mat){
 float bd=len(sub(p,A->c))-A->r;if(bd>0.15f)return bd;
 float d[NM];for(int i=0;i<NM;i++)d[i]=1e3;float lb=1e3;
 for(int i=0;i<A->n;i++){Part*q=&A->q[i];float b=len(sub(p,q->c))-q->r;if(b>0.09f){if(b<lb)lb=b;continue;}
  for(int j=0;j<q->n;j++){Pr*r=&q->p[j];float e=dprim(r,p);if(r->sub)d[r->m]=smax(d[r->m],-e,r->k);else d[r->m]=r->k>0?smin(d[r->m],e,r->k):fminf(d[r->m],e);}}
 int m=0;float o=d[0];for(int i=1;i<NM;i++)if(d[i]<o){o=d[i];m=i;}
 if(lb<o){if(mat)*mat=m;return lb;}if(mat)*mat=m;return o;}
static float cage(V p){float r=sqrtf(p.x*p.x+p.z*p.z);if(r<CR-.45f)return CR-r-.25f;float a=atan2f(p.z,p.x),s=6.2831853f/10;float k=roundf(a/s)*s;// face centre
 float cx=p.x*cosf(k)+p.z*sinf(k),cz=-p.x*sinf(k)+p.z*cosf(k);float hw=CR*tanf(s/2);
 float d=len(v(cx-CR,fmaxf(fabsf(p.y-.92f)-.92f,0),fabsf(cz)-hw))-.075f;d=fminf(d,len(v(cx-CR,p.y-1.8f,0))-.055f);d=fminf(d,dbox(v(cx-CR,p.y-.06f,0),v(.05f,.1f,9),.03f));return d;}
static float map(V p,int*who,int*mat){float best=1e3;int w=-1,m=0;
 for(int i=0;i<NP;i++){int mm;float d=dper(&P[i],p,best,&mm);if(d<best){best=d;w=i;m=mm;}}
 if(props.n){float b=len(sub(p,props.c))-props.r;if(b>.1f){if(b<best){best=b;w=90;}}else for(int j=0;j<props.n;j++){float e=dprim(&props.p[j],p);if(e<best){best=e;w=90;m=props.p[j].m;}}}
 if(CAGE){float c=cage(p);if(c<best){best=c;w=91;m=BLACKPAD;}}
 if(who){*who=w;*mat=m;}return best;}
/* build */
static Part*cp;
static void co(int m,V a,V b,float ra,float rb,float k){Pr*q=&cp->p[cp->n++];memset(q,0,sizeof*q);q->t=CONE;q->m=m;q->a=a;q->b=b;q->ra=ra;q->rb=rb;q->k=k;}
static void el(int m,Fr F,V c,V R,float k){Pr*q=&cp->p[cp->n++];memset(q,0,sizeof*q);q->t=ELL;q->m=m;q->F=F;q->F.o=tw(&F,c);q->R=R;q->k=k;}
static void bx(int m,Fr F,V c,V R,float r,float k){el(m,F,c,R,k);cp->p[cp->n-1].t=BOX;cp->p[cp->n-1].ra=r;}
static void sb(void){cp->p[cp->n-1].sub=1;}
static void bound(Part*q){V lo=v(9,9,9),hi=v(-9,-9,-9);for(int pass=0;pass<1;pass++)for(int j=0;j<q->n;j++){Pr*r=&q->p[j];if(r->sub)continue;V pts[2];float R[2];if(r->t==CONE){pts[0]=r->a;pts[1]=r->b;R[0]=r->ra;R[1]=r->rb;}else{pts[0]=pts[1]=r->F.o;R[0]=R[1]=r->t==ELL?fmaxf(r->R.x,fmaxf(r->R.y,r->R.z)):len(r->R);}
 for(int e=0;e<2;e++){lo=v(fminf(lo.x,pts[e].x-R[e]),fminf(lo.y,pts[e].y-R[e]),fminf(lo.z,pts[e].z-R[e]));hi=v(fmaxf(hi.x,pts[e].x+R[e]),fmaxf(hi.y,pts[e].y+R[e]),fmaxf(hi.z,pts[e].z+R[e]));}}
 q->c=mul(add(lo,hi),.5f);q->r=0;for(int j=0;j<q->n;j++){Pr*r=&q->p[j];if(r->sub)continue;if(r->t==CONE){q->r=fmaxf(q->r,fmaxf(len(sub(r->a,q->c))+r->ra,len(sub(r->b,q->c))+r->rb));}else q->r=fmaxf(q->r,len(sub(r->F.o,q->c))+(r->t==ELL?fmaxf(r->R.x,fmaxf(r->R.y,r->R.z)):len(r->R)));}q->r+=.01f;}
static V ik(V a,V*b,float l1,float l2,V pole){V d=sub(*b,a);float L=len(d),mx=(l1+l2)*.995f;if(L>mx){*b=add(a,mul(d,mx/L));L=mx;d=sub(*b,a);}V n=mul(d,1/L);float x=(l1*l1-l2*l2+L*L)/(2*L);float h=sqrtf(fmaxf(l1*l1-x*x,0));V q=sub(pole,mul(n,dot(pole,n)));return add(a,add(mul(n,x),mul(nrm(q),h)));}
typedef struct{V pel,pf,pu,cf,cu,hf,hu;float spine;V h[2],hp[2],hup[2];V ft[2],kp[2],fd[2],fu[2];float toe[2];}Pose; // 0=right 1=left
static void person(Per*A,Pose*Q){
 A->n=0;float B=1.0f;
 Fr pel=frame(Q->pel,Q->pf,Q->pu);V mid=tw(&pel,v(0,.10f,0));V cu=nrm(Q->cu);V chc=add(mid,mul(cu,.27f));Fr ch=frame(chc,Q->cf,cu);A->pel=pel;A->ch=ch;int C=A->clothed;int M=C?CLOTH:SKIN;
 // torso
 cp=&A->q[A->n++];cp->n=0;
 el(M,ch,v(0,.0f,-.005f),v(.158f,.215f,.112f),.05f);
 el(M,ch,v(0,.12f,-.015f),v(.190f,.105f,.100f),.05f);
 co(M,tw(&ch,v(0,-.16f,0)),tw(&pel,v(0,.03f,0)),.108f,.112f,.07f);
 co(M,tw(&ch,v(-.075f,-.14f,.0f)),tw(&pel,v(-.08f,.03f,0)),.075f,.085f,.05f);co(M,tw(&ch,v(.075f,-.14f,.0f)),tw(&pel,v(.08f,.03f,0)),.075f,.085f,.05f);
 for(int s=-1;s<=1;s+=2){
  Fr pf=ch;V rr=nrm(add(ch.r,mul(ch.f,-.28f*s)));pf.r=rr;pf.f=cross(pf.u,pf.r);if(dot(pf.f,ch.f)<0)pf.f=mul(pf.f,-1);
  if(!C){el(SKIN,pf,v(.086f*s,.088f,.074f),v(.094f,.070f,.042f),.014f);
  el(SKIN,ch,v(.142f*s,.015f,-.040f),v(.062f,.155f,.072f),.035f);
  for(int i=0;i<4;i++){el(SKIN,ch,v(.036f*s,-.035f-i*.058f,.097f-(i>1?.004f*i:0)),v(.0345f,.0285f,.023f),.013f);}
  for(int i=0;i<4;i++)el(SKIN,ch,v((.118f-.004f*i)*s,-.02f-i*.042f,.058f-.004f*i),v(.017f,.018f,.030f),.022f);
  el(SKIN,ch,v(.10f*s,-.19f,.035f),v(.038f,.08f,.05f),.03f);
  el(SKIN,ch,v(.06f*s,.10f,-.082f),v(.075f,.085f,.03f),.03f);
  el(SKIN,ch,v(.04f*s,-.08f,-.092f),v(.028f,.15f,.022f),.02f);
  co(SKIN,tw(&ch,v(.02f*s,.176f,.062f)),tw(&ch,v(.165f*s,.19f,.02f)),.0095f,.012f,.022f);}
  co(M,tw(&ch,v(.04f*s,.225f,-.045f)),tw(&ch,v(.165f*s,.165f,-.02f)),.056f,.050f,.05f);
 }
 V nb=tw(&ch,v(0,.19f,-.02f));Fr hd=frame(v(0,0,0),Q->hf,Q->hu);hd.o=add(tw(&ch,v(0,.275f,-.002f)),add(mul(hd.u,.078f),mul(hd.f,.030f)));A->head=hd;
 co(SKIN,nb,tw(&hd,v(0,-.045f,-.022f)),.074f,.063f,.035f);
 for(int s=-1;s<=1;s+=2)co(SKIN,tw(&ch,v(.02f*s,.19f,.055f)),tw(&hd,v(.062f*s,-.03f,-.025f)),.013f,.017f,.02f);
 if(C)co(CLOTH,tw(&ch,v(0,.18f,-.01f)),tw(&ch,v(0,.225f,-.012f)),.09f,.08f,.03f);
 bound(cp);
 // head
 cp=&A->q[A->n++];cp->n=0;float z=1.10f;
 #define H(a,b,c) v((a)*z,(b)*z,(c)*z)
 el(SKIN,hd,H(0,.032f,-.012f),H(.076f,.092f,.098f),.02f);
 el(SKIN,hd,H(0,-.045f,.030f),H(.058f,.058f,.062f),.035f);
 el(SKIN,hd,H(0,-.088f,.062f),H(.026f,.020f,.022f),.03f);
 for(int s=-1;s<=1;s+=2){el(SKIN,hd,H(.052f*s,-.058f,.012f),H(.016f,.03f,.03f),.03f);el(SKIN,hd,H(.046f*s,-.008f,.063f),H(.02f,.014f,.022f),.022f);
  el(SKIN,hd,H(.030f*s,.013f,.098f),H(.019f,.012f,.018f),.014f);sb();}
 el(SKIN,hd,H(0,.036f,.078f),H(.048f,.012f,.018f),.018f);
 co(SKIN,tw(&hd,H(0,.022f,.086f)),tw(&hd,H(0,-.018f,.106f)),.0095f,.0125f,.014f);
 for(int s=-1;s<=1;s+=2){el(SKIN,hd,H(.012f*s,-.022f,.094f),H(.008f,.008f,.010f),.009f);
  el(EYE,hd,H(.030f*s,.011f,.0735f),H(.0145f,.0125f,.0145f),0);
  el(SKIN,hd,H(.030f*s,.0205f,.080f),H(.019f,.0085f,.0135f),.006f);el(SKIN,hd,H(.030f*s,.0015f,.078f),H(.017f,.0058f,.0118f),.006f);
  Fr ef=hd;ef.r=nrm(add(hd.r,mul(hd.f,-.35f*s)));ef.f=cross(ef.u,ef.r);el(SKIN,ef,H(.079f*s,.002f,.018f*1.4f*-1+.03f),H(.008f,.031f,.019f),.010f);}
 el(SKIN,hd,H(0,-.044f,.082f),H(.028f,.018f,.014f),.016f);
 el(LIP,hd,H(0,-.0405f,.0945f),H(.0225f,.0050f,.0080f),0);el(LIP,hd,H(0,-.0500f,.0935f),H(.0195f,.0060f,.0080f),.002f);
 bound(cp);
 // arms
 for(int i=0;i<2;i++){float s=i?-1:1;cp=&A->q[A->n++];cp->n=0;
  V sh=tw(&ch,v(.200f*s,.135f,-.012f));V hdn=Q->h[i];V dirh=nrm(sub(hdn,sh));sh=add(sh,mul(dirh,.022f));
  V e=ik(sh,&hdn,.285f,.265f,Q->hp[i]);V ua=nrm(sub(e,sh)),fa=nrm(sub(hdn,e));
  co(M,sh,e,C?.068f:.054f,C?.056f:.040f,.03f);
  Fr af=frame(add(sh,mul(ua,.03f)),Q->hp[i],ua);el(M,af,v(0,-.0f,0),v(.070f,.090f,.072f),.012f);
  V bd0=nrm(sub(hdn,sh));V bend=mul(nrm(sub(Q->hp[i],mul(bd0,dot(Q->hp[i],bd0)))),-1);Fr uf=frame(add(sh,mul(ua,.155f)),bend,ua);
  if(!C){el(SKIN,uf,v(0,0,.024f),v(.039f,.085f,.036f),.009f);el(SKIN,uf,v(0,-.02f,-.028f),v(.046f,.098f,.034f),.010f);}
  int FM=C?SKIN:SKIN;
  co(FM,e,hdn,.037f,.026f,.02f);Fr ff=frame(add(e,mul(fa,.075f)),bend,fa);el(FM,ff,v(.012f,0,.004f),v(.046f,.090f,.041f),.014f);
  Fr hf=frame(hdn,fa,Q->hup[i]);// f = along forearm, u = back of hand
  if(!C){
   co(GLOVE,add(hdn,mul(fa,-.075f)),add(hdn,mul(fa,-.015f)),.0345f,.0355f,.0f);
   co(TAPE,add(hdn,mul(fa,-.088f)),add(hdn,mul(fa,-.080f)),.0325f,.0325f,0);
   bx(GLOVE,hf,v(0,.006f,.040f),v(.046f,.030f,.050f),.022f,.02f);
   bx(GLOVE,hf,v(0,.014f,.078f),v(.049f,.031f,.026f),.021f,.012f);
   for(int k=0;k<4;k++){float x=-.0345f+k*.023f;co(SKIN,tw(&hf,v(x,-.010f,.088f)),tw(&hf,v(x,-.036f,.070f)),.0135f,.0125f,.004f);co(SKIN,tw(&hf,v(x,-.036f,.070f)),tw(&hf,v(x,-.034f,.040f)),.0125f,.0115f,.004f);}
   co(SKIN,tw(&hf,v(-.046f*s,-.008f,.03f)),tw(&hf,v(-.034f*s,-.040f,.062f)),.0145f,.0125f,.006f);co(SKIN,tw(&hf,v(-.034f*s,-.040f,.062f)),tw(&hf,v(-.006f*s,-.046f,.074f)),.0125f,.011f,.006f);
  }else{
   bx(SKIN,hf,v(0,0,.045f),v(.040f,.014f,.046f),.012f,.012f);
   for(int k=0;k<4;k++){float x=-.030f+k*.020f;co(SKIN,tw(&hf,v(x,0,.085f)),tw(&hf,v(x*1.15f,-.010f,.150f-.012f*fabsf(k-1.4f))),.0105f,.0085f,.006f);}
   co(SKIN,tw(&hf,v(-.036f*s,0,.03f)),tw(&hf,v(-.066f*s,-.010f,.085f)),.013f,.0095f,.01f);
  }
  bound(cp);}
 // legs
 for(int i=0;i<2;i++){float s=i?-1:1;cp=&A->q[A->n++];cp->n=0;
  V hp=tw(&pel,v(.092f*s,-.04f,0));V an=Q->ft[i];V k=ik(hp,&an,.435f,.42f,Q->kp[i]);V th=nrm(sub(k,hp)),sh=nrm(sub(an,k));V bd1=nrm(sub(an,hp));V bend=nrm(sub(Q->kp[i],mul(bd1,dot(Q->kp[i],bd1))));
  Fr tf=frame(add(hp,mul(th,.2f)),bend,th),sf=frame(add(k,mul(sh,.13f)),bend,sh);
  int L=C?PANTS:SKIN;float g=C?.012f:0;
  co(L,hp,k,.088f+g,.052f+g,.04f);
  el(L,tf,v(0,.02f,.030f),v(.066f+g,.17f,.056f+g),.03f);
  if(!C){el(SKIN,tf,v(.032f*s,.10f,.034f),v(.028f,.065f,.028f),.012f);el(SKIN,tf,v(-.036f*s,.115f,.026f),v(.028f,.05f,.028f),.012f);el(SKIN,tf,v(0,0,-.036f),v(.056f,.17f,.045f),.03f);}
  el(L,sf,v(0,-.13f,.016f),v(.036f+g,.040f+g,.034f+g),.022f);
  co(L,k,an,.047f+g,.031f+g*1.5f,.03f);
  el(L,sf,v(-.018f*s,-.02f,-.032f),v(.037f+g,.095f,.042f+g),.010f);el(L,sf,v(.022f*s,-.025f,-.028f),v(.034f+g,.085f,.040f+g),.010f);
  V fd=nrm(Q->fd[i]);float t=Q->toe[i];V up=Q->fu[i];if(len(up)<.01f)up=v(0,1,0);up=nrm(up);V dn=nrm(add(fd,mul(up,-t)));Fr fo=frame(an,dn,add(up,mul(fd,t)));
  int S=C?SHOE:SKIN;float w=C?.010f:0;
  el(S,fo,v(0,-.030f,-.034f),v(.031f+w,.032f+w,.036f+w),.02f);
  co(S,tw(&fo,v(0,-.012f,.012f)),tw(&fo,v(0,-.044f,.115f)),.034f+w,.022f+w,.03f);
  bx(S,fo,v(0,-.048f,.105f),v(.043f+w,.016f+w,.055f),.015f,.02f);
  if(!C){float tt=t*.9f;Fr ft=frame(tw(&fo,v(0,-.048f,.15f)),nrm(add(dn,mul(fo.u,tt))),add(fo.u,mul(dn,-tt)));for(int q=0;q<5;q++){float x=(-.036f+q*.018f)*s;co(SKIN,tw(&ft,v(x,0,0)),tw(&ft,v(x*1.05f,-.004f,.030f-.005f*q)),q?.0095f:.0135f,q?.0085f:.0125f,.008f);}}
  else bx(S,fo,v(0,-.052f,.13f),v(.045f,.022f,.05f),.02f,.02f);
  if(!C){ // shorts leg
   V se=add(hp,mul(th,.255f));co(SHORTS,hp,add(se,mul(th,.05f)),.110f,.112f,.03f);el(SHORTS,tf,v(0,.02f,.03f),v(.090f,.11f,.078f),.03f);el(SHORTS,tf,v(0,.055f+.17f,0),v(.17f,.17f,.17f),.004f);sb();}
  bound(cp);}
 cp=&A->q[A->n++];cp->n=0;{int S=C?PANTS:SHORTS;
  el(S,pel,v(0,.010f,.004f),v(.160f,.110f,.146f),.03f);el(S,pel,v(0,-.055f,-.025f),v(.155f,.09f,.125f),.05f);
  if(!C)co(SHORTS,tw(&pel,v(-.045f,.075f,0)),tw(&pel,v(.045f,.075f,0)),.119f,.119f,.02f),el(SHORTS,pel,v(0,.20f,0),v(.3f,.092f,.3f),.004f),sb();}
 bound(cp);
 V lo=v(9,9,9),hi=v(-9,-9,-9);for(int i=0;i<A->n;i++){Part*q=&A->q[i];lo=v(fminf(lo.x,q->c.x-q->r),fminf(lo.y,q->c.y-q->r),fminf(lo.z,q->c.z-q->r));hi=v(fmaxf(hi.x,q->c.x+q->r),fmaxf(hi.y,q->c.y+q->r),fmaxf(hi.z,q->c.z+q->r));}
 A->c=mul(add(lo,hi),.5f);A->r=0;for(int i=0;i<A->n;i++)A->r=fmaxf(A->r,len(sub(A->q[i].c,A->c))+A->q[i].r);}
/* noise */
I float h3(int x,int y,int z){unsigned n=x*374761393u+y*668265263u+z*2147483647u*3u;n=(n^(n>>13))*1274126177u;return ((n^(n>>16))&0xffffff)/16777215.f;}
static float ns(V p){float fx=floorf(p.x),fy=floorf(p.y),fz=floorf(p.z);int x=fx,y=fy,z=fz;float a=p.x-fx,b=p.y-fy,c=p.z-fz;a=a*a*(3-2*a);b=b*b*(3-2*b);c=c*c*(3-2*c);
#define L(a,b,t) ((a)+((b)-(a))*(t))
 return L(L(L(h3(x,y,z),h3(x+1,y,z),a),L(h3(x,y+1,z),h3(x+1,y+1,z),a),b),L(L(h3(x,y,z+1),h3(x+1,y,z+1),a),L(h3(x,y+1,z+1),h3(x+1,y+1,z+1),a),b),c);}
I float fbm(V p){return .5f*ns(p)+.25f*ns(mul(p,2.1f))+.125f*ns(mul(p,4.3f))+.0625f*ns(mul(p,8.7f));}
static unsigned char*FT;static int FN=2048;static unsigned char*BG;static int BW=4096,BH=1024;
I V texs(unsigned char*T,int W,int Hh,float u,float w){u=cl(u,0,W-1.01f);w=cl(w,0,Hh-1.01f);int x=u,y=w;float a=u-x,b=w-y;unsigned char*p=T+3*(y*W+x),*q=p+3*W;V r;float*o=&r.x;for(int i=0;i<3;i++){float c=(p[i]*(1-a)+p[i+3]*a)*(1-b)+(q[i]*(1-a)+q[i+3]*a)*b;c/=255.f;o[i]=c*c;}return r;}
typedef struct{V p,c;float k;}Li;static Li LT[6];static int NL;static V AMB;
static float shadow(V p,V l,float md,float k){if(k<=0)return 1;float r=1,t=.012f;for(int i=0;i<(PORT?140:70)&&t<md;i++){float d=map(add(p,mul(l,t)),0,0);if(d<.0006f)return 0;r=fminf(r,k*d/t);t+=cl(d*(PORT?.6f:.9f),.008f,.35f);}return r*r*(3-2*r);}
static float ao(V p,V n){float o=0,w=1;for(int i=1;i<=5;i++){float h=.014f*i*i*.55f+.006f;float d=map(add(p,mul(n,h)),0,0);o+=(h-d)*w;w*=.72f;}return cl(1-3.0f*o,0,1);}
static V shade(V p,V n,V rd,V alb,float ro,float sp,float sss){V c=v(0,0,0);float a=ao(p,n);V w=mul(rd,-1);
 for(int i=0;i<NL;i++){V l=sub(LT[i].p,p);float D=len(l);l=mul(l,1/D);float nl=dot(n,l);float wr=sss?.22f:0;float df=cl((nl+wr)/(1+wr),0,1);if(df<=0)continue;float s=shadow(add(p,mul(n,.004f)),l,D,LT[i].k);
  V h=nrm(add(l,w));float nh=cl(dot(n,h),0,1),nv=cl(dot(n,w),.05f,1),vh=cl(dot(w,h),0,1);float a2=ro*ro*ro*ro;float q=nh*nh*(a2-1)+1;float Dg=a2/(3.14159f*q*q);float F=sp+(1-sp)*powf(1-vh,5);float nlc=cl(nl,0,1);float G=1/(4*nv*fmaxf(nlc,.1f)+.1f);
  V dc=mul(alb,df*s);if(sss){float e=cl(1-fabsf(nl-.05f)*3.2f,0,1)*s;dc=add(dc,mv(alb,v(.20f*e,.045f*e,.02f*e)));}
  float spc=Dg*F*G*nlc*s*3.0f;c=add(c,mv(LT[i].c,add(dc,v(spc,spc,spc))));}
 float up=.5f+.5f*n.y;V amb=mv(AMB,add(mul(v(1.15f,1.15f,1.2f),up),mul(v(.62f,.58f,.55f),1-up)));c=add(c,mul(mv(alb,amb),a));
 float fr=powf(1-cl(dot(n,w),0,1),4);c=add(c,mul(AMB,fr*a*.7f));return c;}
static V bg(V rd){if(PORT)return v(-1,0,0);float az=atan2f(rd.x,-rd.z)/6.2831853f+.5f,elv=asinf(cl(rd.y,-1,1));return texs(BG,BW,BH,az*(BW-1),(.87f-elv)/(1.13f)*BH);}
static V trace(V ro,V rd,float*alpha){float t=0,tm=30;int w=-1,m=0;*alpha=1;float tf=rd.y<-1e-4f?-ro.y/rd.y:1e9;
 if(PORT)tm=fminf(tm,8);float lim=fminf(tm,tf);int hit=0;for(int i=0;i<170&&t<lim;i++){V p=add(ro,mul(rd,t));float d=map(p,&w,&m);if(d<.0004f*(1+t*.3f)){hit=1;break;}t+=d*.9f;}
 V col;
 if(hit){V p=add(ro,mul(rd,t));float e=.0008f;V n=v(0,0,0);static const float K[4][3]={{1,-1,-1},{-1,-1,1},{-1,1,-1},{1,1,1}};for(int i=0;i<4;i++){V k=v(K[i][0],K[i][1],K[i][2]);n=add(n,mul(k,map(add(p,mul(k,e)),0,0)));}n=nrm(n);
  V al=v(.5,.5,.5);float ru=.5f,sp=.04f,sss=0;V A0=w<90?P[w].skin:v(1,1,1);
  if(w<90){Per*A=&P[w];V hl=tl(&A->head,p);
   if(m==SKIN){al=A->skin;float f=fbm(mul(p,22));al=mul(al,.86f+.28f*f);float red=fbm(add(mul(p,9),v(4,2,7)));al=mv(al,v(1+.10f*(red-.45f),1-.10f*(red-.45f),1-.12f*(red-.45f)));sss=1;ru=.33f+.16f*fbm(mul(p,40));
    V b=v(ns(mul(p,130))-.5f,ns(add(mul(p,130),v(9,9,9)))-.5f,ns(add(mul(p,130),v(3,8,1)))-.5f);n=nrm(add(n,mul(b,.10f)));
    float hh=1.1f;if(len(hl)<.17f*hh){float x=fabsf(hl.x)/hh,y=hl.y/hh,zz=hl.z/hh;
      float hr=sst(-.004f,.012f,y-(A->hairline-.0f+.0f)-(zz<.045f?-(.045f-zz)*1.05f:(zz-.045f)*.10f)+.012f*(ns(mul(hl,160))-.5f)+(x>.055f&&zz>.02f?-.0f:0));if(zz<-.0f&&y>-.075f)hr=fmaxf(hr,sst(.015f,-.005f,zz+.02f)*sst(-.075f,-.055f,y));
      if(x>.079f)hr*=.0f;
      float jl=-.026f-.030f*sst(.030f,.060f,x)*0+.030f*sst(.045f,.070f,x);float mth=sst(1.0f,1.35f,len(v(x/.027f,(y+.046f)/.0125f,0)));float low=sst(jl,jl-.016f,y)*sst(-.015f,.02f,zz)*(y>-.112f);float mst=sst(.0095f,.004f,fabsf(y+.030f))*sst(.040f,.028f,x)*(zz>.07f);float bd=A->beard*fmaxf(low,mst)*(zz>.07f?mth:1)*sst(.150f,.128f,len(v(x,y,zz)))*sst(-.112f,-.094f,y+.25f*fmaxf(0,.05f-zz));float mou=0;
      float brow=(x>.012f&&x<.050f)*sst(.0055f,.0025f,fabsf(y-(.034f+(x-.012f)*.14f-(x>.036f?(x-.036f)*.5f:0))))*(zz>.05f);
      float hm=fmaxf(hr*.95f,fmaxf(fmaxf(bd,mou)*.85f,brow*.9f));if(MASK){MV[1]=fmaxf(hr,brow*.95f);MV[2]=bd;}V hc=mul(A->hair,.7f+.7f*ns(mul(hl,260)));al=mix(al,hc,cl(hm,0,1));ru=L(ru,.85f,hm);sp=L(sp,.008f,hm);if(hm>.3f){sss=0;V bb=v(ns(mul(hl,420))-.5f,ns(add(mul(hl,420),v(5,5,5)))-.5f,ns(add(mul(hl,420),v(7,1,5)))-.5f);n=nrm(add(n,mul(bb,.55f*hm)));}
      if(A->cut>0){float q=len(v((hl.x/hh+.043f)*.55f,(y+.016f-.25f*(hl.x/hh+.043f))*2.2f,0));if(zz>.03f){al=mix(al,v(.30f,.018f,.012f),A->cut*sst(.012f,.007f,q+.004f*ns(mul(hl,300))));al=mix(al,mv(al,v(.85f,.42f,.42f)),.8f*A->cut*sst(.034f,.008f,len(v(hl.x/hh+.040f,y+.004f,0))));float dr=fabsf(hl.x/hh+.047f+.004f*sinf(y*90));if(y<-.016f&&y>-.075f)al=mix(al,v(.30f,.018f,.012f),A->cut*.9f*sst(.0042f,.0022f,dr));}}
      al=mv(al,mix(v(1,1,1),v(1.12f,.84f,.80f),sst(.03f,.0f,len(v(x-.045f,y+.018f,zz-.075f)))));}
    V cl2=tl(&A->ch,p);if(!A->clothed){for(int s=-1;s<=1;s+=2){float dn=len(v(cl2.x-.098f*s,cl2.y-.068f,cl2.z-.09f));if(dn<.05f)al=mix(al,mv(al,v(.62f,.42f,.38f)),sst(.0145f,.011f,len(v(cl2.x-.098f*s,cl2.y-.068f,0)))*(cl2.z>.03f));}
      V pl=tl(&A->pel,p);al=mix(al,mul(al,.35f),sst(.012f,.006f,len(v(pl.x,(pl.y-.185f)*.7f,0)))*(pl.z>.05f));}
   }else if(m==GLOVE){al=A->glove;ru=.38f;sp=.05f;n=nrm(add(n,mul(v(ns(mul(p,300))-.5f,ns(add(mul(p,300),v(4,4,4)))-.5f,0),.10f)));}
   else if(m==SHORTS){V pl=tl(&A->pel,p);al=A->shorts;if(pl.y>.062f)al=A->trim;else if(fabsf(pl.z+.01f)<.028f+.10f*fmaxf(0,-pl.y)*.35f&&fabsf(pl.x)>.12f)al=A->trim;ru=.62f;V q=v(pl.x*17,pl.y*5,pl.z*17);float e2=.15f;float f0=fbm(q);V g=v(fbm(add(q,v(e2,0,0)))-f0,fbm(add(q,v(0,e2,0)))-f0,fbm(add(q,v(0,0,e2)))-f0);n=nrm(sub(n,mul(tdir(&A->pel,g),1.0f)));}
   else if(m==CLOTH||m==PANTS){al=m==CLOTH?A->cloth:A->pants;ru=.8f;sp=.03f;V q=v(p.x*13,p.y*7,p.z*13);float e2=.15f,f0=fbm(q);V g=v(fbm(add(q,v(e2,0,0)))-f0,fbm(add(q,v(0,e2,0)))-f0,fbm(add(q,v(0,0,e2)))-f0);n=nrm(sub(n,mul(g,1.3f)));V c2=tl(&A->ch,p);if(m==CLOTH&&c2.z<-.03f&&fabsf(c2.y-.07f)<.012f&&fabsf(c2.x)<.10f)al=v(.8f,.8f,.78f);}
   else if(m==TAPE){al=v(.82f,.80f,.76f);ru=.8f;}
   else if(m==EYE){float x=fabsf(hl.x)/1.1f-.030f,y=hl.y/1.1f-.011f;float r=sqrtf(x*x+y*y);al=r<.0032f?v(.01f,.01f,.01f):r<.0068f?v(.10f,.07f,.05f):v(.62f,.58f,.55f);ru=.12f;}
   else if(m==LIP){al=mv(A->skin,v(.88f,.66f,.62f));ru=.4f;sss=1;}
   else if(m==SHOE){al=v(.05f,.05f,.06f);}
  }else if(w==90){al=m==STEEL?v(.55f,.56f,.58f):m==WOOD?v(.06f,.06f,.07f):m==WHITE?v(.82f,.83f,.84f):v(.45f,.06f,.05f);ru=m==STEEL?.3f:.7f;if(m==STEEL)sp=.5f;}
  else{al=v(.035f,.037f,.045f);ru=.45f;float a=atan2f(p.z,p.x)/(6.2831853f/10);float fr=fabsf(a-roundf(a));if(fr>.485f&&p.y<1.7f&&p.y>.1f)al=((int)floorf(a+10.5f)&1)?v(.35f,.04f,.035f):v(.03f,.10f,.27f);}
  if(MASK){float base=(A0.x+A0.y+A0.z);MV[0]=(al.x+al.y+al.z)/(base+1e-6f);MV[3]=m;return al;}
  col=shade(p,n,rd,al,ru,sp,sss);
 }else if(tf<tm){V p=add(ro,mul(rd,tf));if(PORT){V n=v(0,1,0);float a=ao(p,n);*alpha=0;return v(0,0,0);}
  float r=sqrtf(p.x*p.x+p.z*p.z);if(r<CR+.1f){V al=texs(FT,FN,FN,(p.x/8.4f+.5f)*FN,(p.z/8.4f+.5f)*FN);al=mul(al,.93f+.14f*ns(mul(p,240)));V n=v(0,1,0);n=nrm(add(n,mul(v(ns(mul(p,14))-.5f,0,ns(add(mul(p,14),v(7,0,3)))-.5f),.05f)));t=tf;col=shade(p,n,rd,al,.55f,.035f,0);}else{t=tf;col=v(.006f,.007f,.010f);}
 }else{t=tm;col=bg(rd);}
 if(CAGE){float s=6.2831853f/10;for(int i=0;i<10;i++){float k=i*s;V fn=v(cosf(k),0,sinf(k));float dn=dot(rd,fn);if(fabsf(dn)<1e-4f)continue;float tt=(CR-dot(ro,fn))/dn;if(tt<.05f||tt>t)continue;V p=add(ro,mul(rd,tt));if(p.y<.1f||p.y>1.8f)continue;float cz=-p.x*sinf(k)+p.z*cosf(k);if(fabsf(cz)>CR*tanf(s/2))continue;
   if(dn<0&&dot(ro,fn)>CR&&0)continue;float a=(cz+p.y)/.066f,b=(cz-p.y)/.066f;a=fabsf(a-roundf(a));b=fabsf(b-roundf(b));float wd=.042f+.012f*tt*.4f;float c=fmaxf(sst(wd+.03f,wd,a),sst(wd+.03f,wd,b))*.85f;V wc=mul(v(.10f,.105f,.12f),.6f+.5f*p.y);col=mix(col,wc,c);}}
 if(!PORT){float hz=1-expf(-fmaxf(t-3,0)*.012f);col=add(mul(col,1-hz*.4f),mul(v(.16f,.18f,.24f),hz*.22f));}
 return col;}
static int W,Hh,S;static V RO,CX,CY,CZ;static float FOV;static float*OUT;static int nexty;static pthread_mutex_t mu=PTHREAD_MUTEX_INITIALIZER;
static void*work(void*_){for(;;){pthread_mutex_lock(&mu);int y=nexty++;pthread_mutex_unlock(&mu);if(y>=Hh)return 0;for(int x=0;x<W;x++){V c=v(0,0,0);float A=0;for(int j=0;j<S;j++)for(int i=0;i<S;i++){float ox=(i+.5f+(j-(S-1)*.5f)*.35f/S)/S,oy=(j+.5f-(i-(S-1)*.5f)*.35f/S)/S;float u=((x+ox)-W*.5f)/Hh*2*FOV,w=-((y+oy)-Hh*.5f)/Hh*2*FOV;V rd=nrm(add(CZ,add(mul(CX,u),mul(CY,w))));float a;V q=trace(RO,rd,&a);if(q.x<0){a=0;q=v(0,0,0);}q=v(q.x/(1+q.x*.15f),q.y/(1+q.y*.15f),q.z/(1+q.z*.15f));c=add(c,q);A+=a;}
  float*o=OUT+4*(y*W+x);float n=1.f/(S*S);o[0]=c.x*n;o[1]=c.y*n;o[2]=c.z*n;o[3]=A*n;}}}
static void cam(V ro,V ta,float fov){RO=ro;CZ=nrm(sub(ta,ro));CX=nrm(cross(CZ,v(0,1,0)));CY=cross(CX,CZ);FOV=tanf(fov*.5f*3.14159f/180);}
static Per CAL={.skin={.56f,.335f,.225f},.glove={.030f,.031f,.036f},.shorts={.50f,.035f,.028f},.trim={.80f,.78f,.74f},.hair={.030f,.020f,.015f},.beard=.35f,.hairline=.066f};
static Per STR={.skin={.68f,.455f,.345f},.glove={.030f,.031f,.036f},.shorts={.020f,.085f,.30f},.trim={.80f,.78f,.74f},.hair={.20f,.105f,.045f},.beard=1.0f,.hairline=.070f};
static Per TOL={.skin={.36f,.205f,.135f},.cloth={.045f,.05f,.06f},.pants={.075f,.08f,.095f},.hair={.42f,.41f,.40f},.beard=.7f,.hairline=.082f,.clothed=1};
#include "poses.h"

static float gmap(V p){return map(p,0,0);}
int main(int c,char**a){ // g file h y0 y1 out | c file verts out
 FT=calloc(FN*FN,3);BG=calloc(BW*BH,3);char nm[300];snprintf(nm,300,"f:%s",a[2]);scene(nm);NP=1;CAGE=0;props.n=0;Per*A=&P[0];
 if(a[1][0]=='g'){V lo=v(9,9,9),hi=v(-9,-9,-9);for(int i=0;i<A->n;i++){Part*q=&A->q[i];lo=v(fminf(lo.x,q->c.x-q->r),fminf(lo.y,q->c.y-q->r),fminf(lo.z,q->c.z-q->r));hi=v(fmaxf(hi.x,q->c.x+q->r),fmaxf(hi.y,q->c.y+q->r),fmaxf(hi.z,q->c.z+q->r));}
  float h=atof(a[3]);lo.y=fmaxf(lo.y,atof(a[4]));hi.y=fminf(hi.y,atof(a[5]));if(atof(a[4])>1){lo.x=fmaxf(lo.x,A->head.o.x-.40f);hi.x=fminf(hi.x,A->head.o.x+.40f);lo.z=fmaxf(lo.z,A->head.o.z-.40f);hi.z=fminf(hi.z,A->head.o.z+.40f);}
  int nx=(hi.x-lo.x)/h+2,ny=(hi.y-lo.y)/h+2,nz=(hi.z-lo.z)/h+2;FILE*f=fopen(a[6],"wb");float hd[7]={nx,ny,nz,lo.x,lo.y,lo.z,h};fwrite(hd,4,7,f);float*r=malloc(4L*nz);for(int i=0;i<nx;i++)for(int j=0;j<ny;j++){for(int k=0;k<nz;k++)r[k]=cl(gmap(v(lo.x+i*h,lo.y+j*h,lo.z+k*h)),-.05f,.05f);fwrite(r,4,nz,f);}fclose(f);}
 else{MASK=1;FILE*f=fopen(a[3],"rb"),*o=fopen(a[4],"wb");V p;while(fread(&p,12,1,f)==1){float al,e=.0015f;V n=nrm(v(gmap(add(p,v(e,0,0)))-gmap(sub(p,v(e,0,0))),gmap(add(p,v(0,e,0)))-gmap(sub(p,v(0,e,0))),gmap(add(p,v(0,0,e)))-gmap(sub(p,v(0,0,e)))));memset(MV,0,sizeof MV);MV[0]=1;MV[3]=-1;V q=trace(add(p,mul(n,.012f)),mul(n,-1),&al);float w[10]={n.x,n.y,n.z,MV[0],MV[1],MV[2],MV[3],q.x,q.y,q.z};fwrite(w,4,10,o);}fclose(o);fclose(f);}
 return 0;}
