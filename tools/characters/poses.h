static void arena(void){NL=0;
 LT[NL++]=(Li){{1.2f,5.5f,3.2f},{.98f,.92f,.83f},9};
 LT[NL++]=(Li){{-3.6f,4.2f,-3.2f},{.85f,.98f,1.35f},14};
 LT[NL++]=(Li){{3.8f,4.0f,-2.8f},{1.15f,.98f,.78f},14};
 AMB=v(.075f,.085f,.105f);}
static Pose stance(float x,float s){ // relaxed fight stance facing +x*s
 Pose q;memset(&q,0,sizeof q);return q;}
static void scene(char*n){
 arena();Pose q;
 if(!strncmp(n,"f:",2)){FILE*f=fopen(n+2,"r");int np;float c[7];if(fscanf(f,"%d",&np)!=1)return;for(int i=0;i<7;i++)if(fscanf(f,"%f",c+i)!=1)return;NP=np;for(int k=0;k<np;k++){int who;if(fscanf(f,"%d",&who)!=1)return;P[k]=who==1?STR:who==2?TOL:CAL;float*q0=(float*)&q;for(unsigned i=0;i<sizeof(Pose)/4;i++)if(fscanf(f,"%f",q0+i)!=1)return;person(&P[k],&q);}fclose(f);cam(v(c[0],c[1],c[2]),v(c[3],c[4],c[5]),c[6]);if(c[6]<0)MASK=1;return;}
 if(!strncmp(n,"cross",5)){NP=2;P[0]=CAL;P[1]=STR;
  memset(&q,0,sizeof q);// Cal, facing +x, right side to camera
  q.pel=v(-.41f,.89f,.05f);q.pf=v(1,-.05f,-.35f);q.pu=v(.16f,1,.02f);q.cf=v(.80f,-.12f,-.62f);q.cu=v(.42f,1,.02f);q.hf=v(1,-.10f,-.05f);q.hu=v(.16f,1,-.10f);
  q.h[0]=v(.46f,1.60f,-.03f);q.hp[0]=v(-.1f,-.6f,.8f);q.hup[0]=v(0,1,.25f);
  q.h[1]=v(-.02f,1.45f,-.24f);q.hp[1]=v(.1f,-1,-.35f);q.hup[1]=v(.9f,.2f,-.4f);
  q.ft[0]=v(-.90f,.135f,.26f);q.kp[0]=v(1,.1f,-.1f);q.fd[0]=v(1,0,-.25f);q.toe[0]=.75f;
  q.ft[1]=v(-.06f,.068f,-.16f);q.kp[1]=v(1,.2f,-.1f);q.fd[1]=v(1,0,.15f);q.toe[1]=0;
  person(&P[0],&q);
  memset(&q,0,sizeof q);// Strand, facing -x, left side to camera, rocked back
  q.pel=v(0.52f,.91f,-.02f);q.pf=v(-1,0,-.10f);q.pu=v(.05f,1,0);q.cf=v(-1,.12f,-.38f);q.cu=v(.24f,1,-.05f);q.hf=v(-.72f,.42f,-.72f);q.hu=v(.52f,1,-.10f);
  q.h[1]=v(0.08f,1.12f,.36f);q.hp[1]=v(.5f,-1,.7f);q.hup[1]=v(-.3f,.6f,.7f);
  q.h[0]=v(0.22f,1.36f,-.30f);q.hp[0]=v(.2f,-1,-.7f);q.hup[0]=v(-.8f,.3f,-.5f);
  q.ft[1]=v(0.20f,.068f,.20f);q.kp[1]=v(-1,.2f,.15f);q.fd[1]=v(-1,0,.15f);
  q.ft[0]=v(0.88f,.12f,-.24f);q.kp[0]=v(-1,.1f,-.3f);q.fd[0]=v(-1,0,-.35f);q.toe[0]=.6f;
  person(&P[1],&q);
  if(n[5]=='2')cam(v(-1.9f,1.75f,2.4f),v(.25f,1.35f,-.1f),36);
  else if(n[5]=='3')cam(v(2.4f,3.3f,3.0f),v(0,.7f,-.1f),40);
  else cam(v(-.95f,1.02f,3.35f),v(.10f,1.00f,-.05f),36.5f);
 }else if(!strncmp(n,"ground",6)){NP=2;P[0]=CAL;P[1]=STR;P[0].cut=0;
  memset(&q,0,sizeof q);// Strand flat on back, head toward -x
  q.pel=v(.42f,.135f,0);q.pf=v(0,1,.05f);q.pu=v(-1,0,0);q.cf=v(.05f,1,.10f);q.cu=v(-1,.06f,0);q.hf=v(.25f,1,.55f);q.hu=v(-1,.22f,0);
  q.h[1]=v(-.30f,.50f,.18f);q.hp[1]=v(.6f,.1f,1);q.hup[1]=v(.4f,.4f,.8f);
  q.h[0]=v(-.34f,.46f,-.16f);q.hp[0]=v(.6f,.1f,-1);q.hup[0]=v(.4f,.4f,-.8f);
  q.ft[1]=v(.95f,.068f,.34f);q.kp[1]=v(-.1f,1,.35f);q.fd[1]=v(1,0,.2f);
  q.ft[0]=v(.98f,.068f,-.34f);q.kp[0]=v(-.1f,1,-.3f);q.fd[0]=v(1,0,-.2f);
  person(&P[1],&q);
  memset(&q,0,sizeof q);// Cal mounted, postured, right hand cocked
  q.pel=v(.24f,.50f,0);q.pf=v(-1,-.05f,0);q.pu=v(-.12f,1,0);q.cf=v(-.90f,-.35f,-.40f);q.cu=v(-.42f,1,.05f);q.hf=v(-.8f,-.75f,.05f);q.hu=v(-.55f,1,0);
  q.h[0]=v(.02f,1.12f,-.52f);q.hp[0]=v(.7f,.3f,-.8f);q.hup[0]=v(-.2f,.6f,-.6f);
  q.h[1]=v(-.28f,.40f,.10f);q.hp[1]=v(.2f,-.2f,1);q.hup[1]=v(-.6f,.6f,.3f);
  q.ft[0]=v(.52f,.09f,-.36f);q.kp[0]=v(-1,-.25f,-.35f);q.fd[0]=v(1,0,0);q.toe[0]=-.3f;
  q.ft[1]=v(.52f,.09f,.36f);q.kp[1]=v(-1,-.25f,.35f);q.fd[1]=v(1,0,0);q.toe[1]=-.3f;
  person(&P[0],&q);cam(v(-1.7f,1.05f,2.5f),v(.05f,.55f,0),34);
 }else if(!strncmp(n,"run",3)){NP=1;P[0]=CAL;CAGE=0;
  memset(&q,0,sizeof q);
  q.pel=v(0,.96f,0);q.pf=v(1,-.05f,.14f);q.pu=v(.14f,1,0);q.cf=v(1,-.08f,-.22f);q.cu=v(.22f,1,0);q.hf=v(1,-.02f,.02f);q.hu=v(.04f,1,0);
  q.h[0]=v(.42f,1.42f,.14f);q.hp[0]=v(-.3f,-1,.5f);q.hup[0]=v(0,.4f,.8f);
  q.h[1]=v(-.16f,1.10f,-.30f);q.hp[1]=v(-1,.1f,-.4f);q.hup[1]=v(0,.4f,-.8f);
  q.ft[0]=v(-.62f,.40f,.09f);q.kp[0]=v(1,-.15f,.1f);q.fd[0]=v(.45f,-.8f,0);q.toe[0]=.2f;
  q.ft[1]=v(.34f,.44f,-.09f);q.kp[1]=v(1,.5f,-.05f);q.fd[1]=v(1,.2f,0);
  person(&P[0],&q);cam(v(1.6f,1.2f,3.2f),v(0,.95f,0),34);
 }else if(!strncmp(n,"port",4)){NP=1;P[0]=n[4]=='s'?STR:CAL;PORT=1;
  if(n[4]=='k'){P[0]=CAL;P[0].skin=v(.60f,.40f,.27f);P[0].hair=v(.012f,.010f,.010f);P[0].hairline=.052f;P[0].beard=.8f;P[0].shorts=v(.05f,.05f,.06f);}
  if(n[4]=='o'){P[0]=CAL;P[0].skin=v(.17f,.085f,.052f);P[0].hair=v(.008f,.007f,.007f);P[0].hairline=.078f;P[0].beard=.0f;P[0].shorts=v(.05f,.05f,.06f);}CAGE=0;
  memset(&q,0,sizeof q);
  q.pel=v(0,.93f,0);q.pf=v(-.45f,0,1);q.pu=v(0,1,.03f);q.cf=v(-.38f,-.04f,1);q.cu=v(0,1,.10f);q.hf=v(.04f,-.06f,1);q.hu=v(0,1,.05f);
  q.h[0]=v(-.13f,1.40f,.30f);q.hp[0]=v(-.7f,-1,.0f);q.hup[0]=v(-.75f,-.1f,.6f);
  q.h[1]=v(.15f,1.36f,.46f);q.hp[1]=v(.75f,-1,.1f);q.hup[1]=v(.75f,-.1f,.6f);
  q.ft[1]=v(.20f,.068f,.24f);q.kp[1]=v(.25f,.1f,1);q.fd[1]=v(.10f,0,1);
  q.ft[0]=v(-.25f,.075f,-.24f);q.kp[0]=v(-.55f,.1f,1);q.fd[0]=v(-.75f,0,1);
  person(&P[0],&q);
  NL=0;LT[NL++]=(Li){{-1.1f,2.2f,5.2f},{.50f,.47f,.43f},8};LT[NL++]=(Li){{-.6f,2.0f,5.0f},{.42f,.41f,.40f},0};LT[NL++]=(Li){{3.4f,2.8f,-1.5f},{1.0f,1.08f,1.25f},10};LT[NL++]=(Li){{-3.2f,2.6f,-2.2f},{.8f,.8f,.85f},10};AMB=v(.20f,.20f,.21f);
  if(n[5]=='h')cam(v(.10f,1.62f,1.9f),v(.02f,1.50f,0),24);else cam(v(.15f,1.15f,5.2f),v(0,.90f,0),21.5f);
 }else{NP=2;P[0]=CAL;P[1]=TOL; // corner
  P[0].cut=1;
  // corner against post at +x-ish; Cal on stool, facing -x+z
  float bx0=.0f,bz=-3.35f;
  memset(&q,0,sizeof q);
  q.pel=v(bx0,.62f,bz);q.pf=v(-.12f,0,1);q.pu=v(0,1,-.10f);q.cf=v(-.10f,.02f,1);q.cu=v(0,1,.10f);q.hf=v(-.42f,.02f,1);q.hu=v(.03f,1,.0f);
  q.h[0]=v(bx0-.29f,.70f,bz+.40f);q.hp[0]=v(-1,-.1f,-.5f);q.hup[0]=v(-.2f,1,.2f);
  q.h[1]=v(bx0+.29f,.70f,bz+.42f);q.hp[1]=v(1,-.1f,-.5f);q.hup[1]=v(.2f,1,.2f);
  q.ft[0]=v(bx0-.24f,.068f,bz+.44f);q.kp[0]=v(-.2f,.7f,1);q.fd[0]=v(-.35f,0,1);
  q.ft[1]=v(bx0+.32f,.068f,bz+.54f);q.kp[1]=v(.2f,.7f,1);q.fd[1]=v(.35f,0,1);
  person(&P[0],&q);
  memset(&q,0,sizeof q);// Tolliver kneeling at camera left, facing Cal
  V t=v(bx0-.90f,.50f,bz+.98f);
  q.pel=t;q.pf=v(.80f,0,-.62f);q.pu=v(.08f,1,-.06f);q.cf=v(.84f,-.05f,-.50f);q.cu=v(.24f,1,-.16f);q.hf=v(.92f,.06f,-.50f);q.hu=v(.05f,1,-.03f);
  q.h[1]=v(bx0-.20f,.99f,bz+.50f);q.hp[1]=v(-.1f,-1,-.1f);q.hup[1]=v(-.4f,.5f,-.7f);
  q.h[0]=v(bx0-.12f,.84f,bz+.66f);q.hp[0]=v(.0f,-1,.5f);q.hup[0]=v(.1f,1,.5f);
  q.ft[1]=v(t.x+.36f,.078f,t.z-.16f);q.kp[1]=v(.7f,1,-.4f);q.fd[1]=v(.9f,0,-.25f);
  q.ft[0]=v(t.x-.36f,.10f,t.z+.42f);q.kp[0]=v(.7f,-1.2f,-.2f);q.fd[0]=v(.7f,0,-.4f);q.toe[0]=.9f;
  person(&P[1],&q);
  cp=&props;props.n=0;Fr W0=frame(v(bx0,0,bz),v(0,0,1),v(0,1,0));
  bx(WOOD,W0,v(0,.505f,0),v(.17f,.022f,.16f),.02f,0);
  for(int i=0;i<4;i++){float sx=i&1?1:-1,sz=i&2?1:-1;co(STEEL,tw(&W0,v(.12f*sx,.48f,.11f*sz)),tw(&W0,v(.17f*sx,.015f,.15f*sz)),.013f,.013f,0);}
  // bucket, bottle
  Fr B=frame(v(bx0+.80f,0,bz+.42f),v(0,0,1),v(0,1,0));for(int i=0;i<26;i++){float a=i*6.2832f/26;co(WHITE,tw(&B,v(.105f*cosf(a),.02f,.105f*sinf(a))),tw(&B,v(.135f*cosf(a),.27f,.135f*sinf(a))),.026f,.030f,0);}
  co(BLACKPAD,tw(&B,v(.32f,.03f,.12f)),tw(&B,v(.32f,.17f,.12f)),.036f,.036f,0);co(WHITE,tw(&B,v(.32f,.20f,.12f)),tw(&B,v(.32f,.235f,.12f)),.018f,.011f,0);
  bound(&props);
  NL=0;LT[NL++]=(Li){{-1.4f,4.6f,.8f},{1.0f,.93f,.82f},8};LT[NL++]=(Li){{2.6f,3.6f,-1.0f},{.65f,.70f,.85f},10};LT[NL++]=(Li){{0.3f,3.8f,-6.2f},{1.0f,1.1f,1.4f},12};AMB=v(.075f,.08f,.10f);
  cam(v(.50f,1.10f,-.05f),v(.04f,.80f,-3.1f),35);
 }
}
