// Generated from the approved browser preview: the snow, the pile physics and the plow.
// The app shows this page in a see-through, click-through layer above the Dock.
enum SnowPage {
    static let html = ##"""
<!DOCTYPE html><html><head><meta charset="utf-8"><style>html,body{margin:0;height:100%;overflow:hidden;background:transparent}canvas{position:fixed;inset:0;width:100vw;height:100vh;display:block}</style></head><body><canvas id="cv"></canvas><script>
{
// Desktop Snow engine. Coordinates are screen points with the origin at the top-left.
const cv=document.getElementById('cv'),ctx=cv.getContext('2d');
let W=innerWidth,H=innerHeight;
const rand=(a,b)=>a+Math.random()*(b-a),clamp=(v,a,b)=>Math.max(a,Math.min(b,v));
const S={rate:'medium',thr:14,wind:0,speed:1,paused:false,pile:true,layer:'both'};   // layer: 'back' = pile and plow (behind windows), 'front' = falling flakes
const RATES={off:0,light:1.5,medium:4,heavy:9};
const DEP=0.35;
const BLADE=20;
// ---------- Snow pile (height field) ----------
const P={dx:2,x0:0,n:4,base:H,h:new Float32Array(4),t:new Float32Array(4),edge:[0,0],fwd:true,wall:null,res:0.7};
// Fit the pile to the Dock; existing snow is stretched onto the new width.
function setPile(minX,maxX,top){
  const n=Math.max(4,Math.round((maxX-minX)/P.dx));
  if(n!==P.n){const o=P.h,h=new Float32Array(n);for(let i=0;i<n;i++){const s=i*(o.length-1)/(n-1),j=Math.floor(s),f=s-j;h[i]=o[j]+(o[Math.min(j+1,o.length-1)]-o[j])*f}P.h=h;P.t=new Float32Array(n);P.n=n}
  P.x0=minX;P.base=top;
}
const maxX=()=>P.x0+P.n*P.dx;
function depth(x){const u=(x-P.x0)/P.dx-.5,i=Math.floor(u),f=u-i,a=P.h[clamp(i,0,P.n-1)],b=P.h[clamp(i+1,0,P.n-1)];return a+(b-a)*f}
// a landed flake spreads into a soft, wide dab (gaussian over ~13 columns) instead of a spike
const K=(()=>{const a=[];let t=0;for(let k=-6;k<=6;k++){const w=Math.exp(-k*k/(2*3.2*3.2));a.push(w);t+=w}return a.map(w=>w/t)})();
// the snow piles up exactly where each flake lands; faster pile-up adds a few extra dabs close by instead of one big spike
function landFlake(f){const v=f.t===1?5*f.r:3*f.r;for(let k=0;k<S.speed;k++)deposit(f.x+(k?rand(-40,40):0),v)}
function deposit(x,v){const c=Math.floor((x-P.x0)/P.dx);for(let k=0;k<13;k++){const i=c+k-6;if(i>=0&&i<P.n)P.h[i]+=v*K[k]/P.dx}}
function scrape(a,b){const lo=Math.max(0,Math.ceil((Math.min(a,b)-P.x0)/P.dx-.5)),hi=Math.min(P.n-1,Math.floor((Math.max(a,b)-P.x0)/P.dx-.5));let r=0;for(let i=lo;i<=hi;i++)if(P.h[i]>P.res){r+=(P.h[i]-P.res)*P.dx;P.h[i]=P.res}return r}
function ahead(f,d){const u=(f-P.x0)/P.dx-.5;return d>0?Math.floor(u)+1:Math.ceil(u)-1}
// pushed snow fills a wedge in front of the blade (never cutting into untouched snow); what doesn't fit rolls off to the side
function push(v,f,d){const s=ahead(f,d);let left=v;for(let j=0;j<40&&left>0;j++){const i=s+d*j;if(i<0||i>=P.n)return{spill:left,extra:0};const cap=BLADE*.75*Math.cos(Math.min(1,j*P.dx/34)*Math.PI/2);if(cap<.3)break;const room=Math.max(0,cap-P.h[i])*P.dx,add=Math.min(room,left);P.h[i]+=add/P.dx;left-=add}return{spill:0,extra:left}}
function aheadVol(f,d,c){const s=ahead(f,d);let v=0;for(let j=0;j<c;j++){const i=s+d*j;if(i>=0&&i<P.n)v+=P.h[i]}return v*P.dx}
function meanDepth(){let m=0;for(let i=0;i<P.n;i++)m+=P.h[i];return m/P.n}
function maxDepth(){let m=0;for(let i=0;i<P.n;i++)if(P.h[i]>m)m=P.h[i];return m}

function stepPile(dt){
  const n=P.n,h=P.h,t=P.t,w=P.wall;
  // fluffy rounding: gentle diffusion, never through the plow blade
  const k=Math.min(.24,1.6*dt/(P.dx*P.dx));
  for(let i=1;i<n-1;i++){let l=0;if(w!==i-1)l+=h[i-1]-h[i];if(w!==i)l+=h[i+1]-h[i];t[i]=h[i]+k*l}
  t[0]=h[0];t[n-1]=h[n-1];P.h=t;P.t=h;
  const g=P.h,lim=1.15*P.dx,rate=Math.min(.5,2*dt);
  // heavy, cohesive snow: steep sides allowed, slow slumps past ~49 degrees
  for(let s=0;s<n-1;s++){const i=P.fwd?s:n-2-s;if(w===i)continue;const d=g[i]-g[i+1];
    if(d>lim){const m=(d-lim)*rate;g[i]-=m;g[i+1]+=m}else if(d<-lim){const m=(-d-lim)*rate;g[i+1]-=m;g[i]+=m}}
  P.fwd=!P.fwd;
  // settling under its own weight
  for(let i=0;i<n;i++){const d=g[i];if(d>0)g[i]=Math.max(0,d-d*(.0012+.00005*d)*dt)}
  // the ends: a small cornice holds, then breaks off as a clump
  for(let side=0;side<2;side++){const i=side?n-1:0,blocked=(side===0&&w===-1)||(side===1&&w===n-1);
    if(g[i]>4.5&&!blocked){const m=(g[i]-4.5)*Math.min(1,4*dt);g[i]-=m;P.edge[side]+=m*P.dx}
    if(P.edge[side]>26){addClump(side?maxX()-1:P.x0+1,P.base-g[i],P.edge[side],side?1:-1,0);P.edge[side]=0}}
}

// ---------- Flakes ----------
const flakes=[];
// three depth layers: 0 far (tiny, faint), 1 mid (these settle on the Dock), 2 near (big fluffy flakes that pass in front of the Dock)
function flake(y){const u=Math.random(),t=u<.42?0:u<.9?1:2;
  const r=t===0?rand(.6,1.3):t===1?rand(1.3,2.6):rand(3.4,5.6);
  return{x:rand(-140,W+140),y:y??rand(-30,-6),r,t,vt:t===0?9+r*6:t===1?16+r*6+rand(-2,2):30+r*5+rand(-3,3),
    a:t===0?rand(.18,.32):t===1?rand(.42,.62):rand(.5,.72),amp:rand(2,7)*(t===0?.5:t===1?1:1.6),fr:rand(.08,.22)*6.283,ph:rand(0,6.283),
    wf:t===0?.6:t===1?.9:1.3,rot:rand(0,6.283),spin:rand(-.6,.6),v:Math.floor(Math.random()*3)}}
for(let i=0;i<170;i++)flakes.push(flake(rand(-20,H)));
let spawnAcc=0,T=0;
function wind(){return S.wind*30+5*Math.sin(.04*T)+2.5*Math.sin(.11*T+1)}

// ---------- Particles: clumps, tossed snow, puffs, sparkles ----------
const parts=[],sparks=[];
// cohesive chunks of snow: lumpy, tumbling, and they split into smaller chunks as they fall
function chunk(x,y,v,vx,vy){const sh=[];for(let k=0;k<7;k++)sh.push(rand(.72,1.12));parts.push({k:'c',x,y,vx,vy,v,r:clamp(Math.sqrt(v/Math.PI)*1.2,1.6,11),sh,rot:rand(0,6.283),spin:rand(-4,4)})}
function addClump(x,y,v,out,vy){chunk(x,y,v,out*rand(12,40),vy)}
function puff(x,y,n){for(let i=0;i<n;i++)parts.push({k:'p',x:x+rand(-3,3),y,vx:rand(-25,25),vy:-rand(5,30),r:rand(1.2,2.6),life:.5,max:.5})}

// ---------- Plow ----------
const plow={on:false,dir:-1,front:0,len:56,wheel:0,alpha:0,drop:0,tilt:0,cool:2,req:false,bank:0,av:0};
function startPlow(){plow.on=true;plow.dir*=-1;plow.front=plow.dir>0?P.x0-4:maxX()+4;plow.req=false;plow.bank=0}
function spill(v,d){const x=d>0?maxX():P.x0;while(v>0){const c=Math.min(v,rand(10,28));addClump(x,P.base-rand(3,12),c,d,-rand(0,50));v-=c}}
function stepPlow(dt){
  plow.cool-=dt;
  if(!plow.on){P.wall=null;if(S.pile&&plow.cool<=0&&(meanDepth()>S.thr||plow.req))startPlow();else return}
  if(!S.pile){plow.on=false;P.wall=null;return}
  const d=plow.dir;plow.av=aheadVol(plow.front,d,14);
  const sp=Math.max(26,78-plow.av*.03);plow.sp=sp;           // heavier berm, slower plow
  const prev=plow.front;plow.front+=d*sp*dt;plow.wheel+=sp*dt/6.5;
  const load=scrape(prev,plow.front);
  if(load>0){const r=push(load,plow.front,d);if(r.spill>0)spill(r.spill,d);plow.bank+=r.extra}
  const a=ahead(plow.front,d);P.wall=d>0?a-1:a;
  // excess snow: some curls over the blade and lands ahead, most rolls off the front of the Dock in soft puffs
  while(plow.bank>3){if(Math.random()<.35)parts.push({k:'t',x:plow.front+d*2,y:P.base-BLADE*.75-1,vx:d*(sp+rand(40,90)),vy:-rand(60,150),r:rand(1.4,2.6),v:3});
    else{const x=plow.front+d*rand(2,20);addClump(x,P.base-depth(x)*.6,3*rand(2,4),d*.4,-rand(10,60))}plow.bank-=3}
  const into=d>0?plow.front-P.x0:maxX()-plow.front,past=d>0?plow.front-maxX():P.x0-plow.front;
  const inA=clamp((into+4)/40,0,1);
  plow.alpha=inA*clamp(1-past/(plow.len*.9),0,1);plow.drop=0;plow.tilt=0;   /* fades in and out level with the snow, no hop or tip */
  if(past>plow.len){plow.on=false;P.wall=null;plow.cool=40}
}

// ---------- Simulation step ----------
function step(dt){
  T+=dt;const wd=wind();
  spawnAcc+=RATES[S.rate]*W/1440*dt;
  while(spawnAcc>=1){spawnAcc--;if(flakes.length<1500)flakes.push(flake())}
  const mx=maxX();
  for(let i=flakes.length-1;i>=0;i--){const f=flakes[i];
    f.y+=f.vt*dt;f.x+=(wd*f.wf+Math.sin(T*f.fr+f.ph)*f.amp)*dt;
    let gone=f.y>H+10;
    if(!gone&&S.pile&&f.t<2&&f.x>=P.x0&&f.x<mx&&f.y+f.r*.4>=P.base-depth(f.x)){if(S.layer!=='front')landFlake(f);gone=true}
    if(gone){flakes[i]=flakes[flakes.length-1];flakes.pop()}}
  for(let i=parts.length-1;i>=0;i--){const p=parts[i];let gone=false;
    if(p.k==='c'){p.vy+=900*dt;p.x+=p.vx*dt;p.y+=p.vy*dt;p.rot+=p.spin*dt;
      if(p.y>H+p.r*4)gone=true; /* falls straight past the bottom edge, nothing collects */}
    else if(p.k==='t'){p.vy+=700*dt;p.x+=p.vx*dt;p.y+=p.vy*dt;
      if(p.vy>0&&p.x>=P.x0&&p.x<mx&&p.y>=P.base-depth(p.x)){
        // never let thrown snow land on the freshly plowed strip: it lands in the berm ahead
        const bx=plow.on&&(p.x-plow.front)*plow.dir<6?plow.front+plow.dir*8:p.x;deposit(bx,p.v);gone=true}else if(p.y>H)gone=true}
    else{p.vy+=260*dt;p.x+=p.vx*dt;p.y+=p.vy*dt;p.life-=dt;gone=p.life<=0}
    if(gone){parts[i]=parts[parts.length-1];parts.pop()}}
  if(S.layer==='front')return;   // the front layer only shows flakes; its pile shape comes from the back layer
  stepPile(dt*S.speed);stepPlow(dt);   // time-lapse only speeds up the piling, never the flakes or the plow
  if(Math.random()<dt*14){const i=Math.floor(Math.random()*P.n);if(P.h[i]>2)sparks.push({x:P.x0+(i+.5)*P.dx,y:P.base-P.h[i]+rand(.8,3),life:.6})}
  for(let i=sparks.length-1;i>=0;i--){sparks[i].life-=dt;if(sparks[i].life<=0)sparks.splice(i,1)}
}


// falling flakes have just a tinge of grey so they stay visible over white pages
function softDot(c0,c1){const c=document.createElement('canvas');c.width=c.height=32;const g=c.getContext('2d'),r=g.createRadialGradient(16,16,0,16,16,16);
  r.addColorStop(0,`rgba(${c0},1)`);r.addColorStop(.45,`rgba(${c0},.9)`);r.addColorStop(1,`rgba(${c1},0)`);g.fillStyle=r;g.fillRect(0,0,32,32);return c}
const spr=softDot('255,255,255','255,255,255'),sprF=softDot('234,237,242','222,226,233');
// soft, irregular sprites for the big near flakes
const FLUFF=[];
for(let n=0;n<3;n++){const blobs=[];for(let k=0;k<6;k++){const a=Math.random()*6.283,d=k?rand(4,13):0;blobs.push([32+Math.cos(a)*d,32+Math.sin(a)*d,rand(9,15)])}
  for(const[list,col]of[[FLUFF,'234,237,242']]){const c=document.createElement('canvas');c.width=c.height=64;const g=c.getContext('2d');
    for(const[x,y,r]of blobs){const gr=g.createRadialGradient(x,y,0,x,y,r);gr.addColorStop(0,`rgba(${col},.75)`);gr.addColorStop(.5,`rgba(${col},.42)`);gr.addColorStop(1,`rgba(${col},0)`);g.fillStyle=gr;g.beginPath();g.arc(x,y,r,0,7);g.fill()}
    list.push(c)}}
function rr(c,x,y,w,h,r){c.beginPath();c.moveTo(x+r,y);c.arcTo(x+w,y,x+w,y+h,r);c.arcTo(x+w,y+h,x,y+h,r);c.arcTo(x,y+h,x,y,r);c.arcTo(x,y,x+w,y,r);c.closePath()}

function drawPile(md){
  if(md<.3)return;const b=P.base,h=P.h;
  ctx.beginPath();ctx.moveTo(P.x0,b);let px=P.x0,py=b-h[0]*.6;ctx.lineTo(px,py);
  for(let i=0;i<P.n;i+=2){const x=P.x0+(i+.5)*P.dx,y=b-h[i];ctx.quadraticCurveTo(px,py,(px+x)/2,(py+y)/2);px=x;py=y}
  ctx.quadraticCurveTo(px,py,maxX(),b-h[P.n-1]*.6);ctx.lineTo(maxX(),b);ctx.closePath();
  ctx.globalAlpha=1;ctx.save();ctx.translate(0,1.4);ctx.fillStyle='#9eb0cf';ctx.fill();ctx.restore();
  const g=ctx.createLinearGradient(0,b-md,0,b);g.addColorStop(0,'#eaedf2');g.addColorStop(1,'#e1e6ee');   /* same faint grey as the falling flakes */
  ctx.fillStyle=g;ctx.fill();
  ctx.strokeStyle='#c3d1e6';ctx.lineWidth=.8;ctx.stroke();
  for(const s of sparks){const a=Math.sin(s.life/.6*Math.PI);ctx.strokeStyle=`rgba(255,255,255,${a})`;ctx.lineWidth=.8;ctx.beginPath();ctx.moveTo(s.x-2.5,s.y);ctx.lineTo(s.x+2.5,s.y);ctx.moveTo(s.x,s.y-2.5);ctx.lineTo(s.x,s.y+2.5);ctx.stroke()}
}

function drawPlow(){
  if(!plow.on||plow.alpha<=0)return;const c=ctx,d=plow.dir,Z=.9;
  const lin=(x0,y0,x1,y1,st)=>{const g=c.createLinearGradient(x0,y0,x1,y1);st.forEach(([o,col])=>g.addColorStop(o,col));return g};
  const rim='rgba(255,255,255,.22)';
  c.save();c.globalAlpha=plow.alpha;c.translate(plow.front,P.base-P.res-plow.drop);c.scale(d*Z,-Z);c.rotate(-plow.tilt);
  c.lineJoin='round';c.lineCap='round';
  // ground shadow
  const sg=c.createRadialGradient(-27,0,2,-27,0,34);sg.addColorStop(0,'rgba(0,0,0,.35)');sg.addColorStop(1,'rgba(0,0,0,0)');
  c.save();c.scale(1,.12);c.fillStyle=sg;c.beginPath();c.arc(-27,0,34,0,7);c.fill();c.restore();
  const bob=Math.sin(T*22)*(plow.av>40?.35:.15);
  c.save();c.translate(0,bob);
  // frame and push arms
  c.fillStyle='#0b0c0f';rr(c,-58,7,48,6,2);c.fill();
  c.fillStyle=lin(0,7,0,11,[[0,'#2a2d34'],[1,'#0c0d10']]);c.beginPath();c.moveTo(-12,7);c.lineTo(-4.5,8);c.lineTo(-4.5,11);c.lineTo(-12,11.5);c.fill();
  c.strokeStyle='#8d939e';c.lineWidth=1.1;c.beginPath();c.moveTo(-15,16);c.lineTo(-5,12.5);c.stroke();
  // fenders
  c.fillStyle='#101114';for(const wx of[-46,-19]){c.beginPath();c.arc(wx,8,9.2,0,Math.PI);c.lineTo(wx-9.2,8);c.fill()}
  // hood
  c.beginPath();c.moveTo(-35,11);c.lineTo(-11,11);c.lineTo(-11,19);c.quadraticCurveTo(-11.5,21.5,-15,21.8);c.lineTo(-35,23);c.closePath();
  c.fillStyle=lin(0,23,0,11,[[0,'#3b3f48'],[.35,'#17191d'],[1,'#08090b']]);c.fill();c.strokeStyle=rim;c.lineWidth=.6;c.stroke();
  c.strokeStyle='#2c2f36';c.lineWidth=.7;for(let y=13;y<=19;y+=2){c.beginPath();c.moveTo(-11.8,y);c.lineTo(-13.4,y);c.stroke()}
  // headlight with a faint beam
  const hb=c.createRadialGradient(-11,17.5,0,-11,17.5,14);hb.addColorStop(0,'rgba(255,240,190,.35)');hb.addColorStop(1,'rgba(255,240,190,0)');c.fillStyle=hb;c.beginPath();c.moveTo(-11,17.5);c.lineTo(4,24);c.lineTo(4,11);c.fill();
  c.fillStyle='#fff6d2';c.beginPath();c.ellipse(-11.2,17.5,.9,1.6,0,0,7);c.fill();
  // exhaust stack
  c.fillStyle=lin(-33,0,-30,0,[[0,'#5c616b'],[.5,'#b9bec8'],[1,'#4a4e56']]);c.fillRect(-33,21,2.2,11);c.fillStyle='#1b1c20';c.fillRect(-33.4,31.5,3,1.2);
  // cab
  c.beginPath();c.moveTo(-58,11);c.lineTo(-35,11);c.lineTo(-35,33);c.quadraticCurveTo(-35,36,-38,36);c.lineTo(-55,36);c.quadraticCurveTo(-58,36,-58,33);c.closePath();
  c.fillStyle=lin(-58,0,-35,0,[[0,'#0a0b0d'],[.55,'#1d1f24'],[.8,'#2b2e35'],[1,'#121317']]);c.fill();c.strokeStyle=rim;c.lineWidth=.6;c.stroke();
  // door seam and handle
  c.strokeStyle='#30333a';c.lineWidth=.5;c.beginPath();c.moveTo(-50,13);c.lineTo(-50,31);c.stroke();c.fillStyle='#6d727c';c.fillRect(-48.5,21,2.4,.8);
  // window with reflection
  rr(c,-54,23,16,10,1.6);c.fillStyle=lin(0,33,0,23,[[0,'#1d2a3d'],[.6,'#46617f'],[1,'#7f9bbb']]);c.fill();
  c.save();rr(c,-54,23,16,10,1.6);c.clip();c.fillStyle='rgba(255,255,255,.28)';c.beginPath();c.moveTo(-50,23);c.lineTo(-46,23);c.lineTo(-51,33);c.lineTo(-55,33);c.fill();c.restore();
  // mirror
  c.strokeStyle='#15161a';c.lineWidth=.8;c.beginPath();c.moveTo(-35,29);c.lineTo(-32.5,30.5);c.stroke();c.fillStyle='#202227';rr(c,-33,29.5,1.8,3.2,.6);c.fill();
  // roof light bar and beacon
  c.fillStyle='#16171b';rr(c,-55,36,16,1.6,.6);c.fill();
  const ph=(T*2.2)%1,on=ph<.55,br=on?Math.sin(ph/.55*Math.PI):0;
  if(br>0){const gg=c.createRadialGradient(-47,39.4,0,-47,39.4,13);gg.addColorStop(0,`rgba(255,150,40,${.7*br})`);gg.addColorStop(1,'rgba(255,150,40,0)');c.fillStyle=gg;c.beginPath();c.arc(-47,39.4,13,0,7);c.fill()}
  c.beginPath();c.moveTo(-49.6,37.6);c.quadraticCurveTo(-49.6,41.6,-47,41.6);c.quadraticCurveTo(-44.4,41.6,-44.4,37.6);c.closePath();
  c.fillStyle=lin(0,41.6,0,37.6,[[0,br>0?'#ffd08a':'#c06a1c'],[1,br>0?'#ff7a12':'#6d3608']]);c.fill();
  c.restore();
  // wheels
  for(const wx of[-46,-19]){c.save();c.translate(wx,7);
    c.fillStyle='#0a0a0c';c.beginPath();c.arc(0,0,7,0,7);c.fill();
    c.strokeStyle='#23252a';c.lineWidth=1.3;c.setLineDash([1.4,1.2]);c.beginPath();c.arc(0,0,6.3,0,7);c.stroke();c.setLineDash([]);
    const rg=c.createRadialGradient(-.8,.8,.3,0,0,3.8);rg.addColorStop(0,'#c5cad3');rg.addColorStop(1,'#3c4048');c.fillStyle=rg;c.beginPath();c.arc(0,0,3.8,0,7);c.fill();
    c.rotate(-plow.wheel);c.fillStyle='#24262b';for(let a=0;a<5;a++){c.rotate(Math.PI*2/5);c.beginPath();c.arc(0,2.5,.6,0,7);c.fill()}
    c.fillStyle='#1a1b1f';c.beginPath();c.arc(0,0,1.1,0,7);c.fill();c.restore()}
  // blade: curved moldboard with a steel cutting edge
  c.beginPath();c.moveTo(0,1.4);c.quadraticCurveTo(-8,11,3.5,22);c.lineTo(-.8,23.2);c.quadraticCurveTo(-12.5,11.5,-6.5,1.4);c.closePath();
  c.fillStyle=lin(-7,0,3.5,0,[[0,'#08090b'],[.45,'#363a43'],[.7,'#1a1c21'],[1,'#0b0c0f']]);c.fill();c.strokeStyle=rim;c.lineWidth=.6;c.stroke();
  c.strokeStyle='rgba(255,255,255,.4)';c.lineWidth=.8;c.beginPath();c.moveTo(3.5,22);c.lineTo(-.8,23.2);c.stroke();
  c.fillStyle=lin(0,0,0,1.6,[[0,'#6f757f'],[1,'#c4c9d2']]);c.beginPath();c.moveTo(.4,0);c.lineTo(-6.9,0);c.lineTo(-6.6,1.6);c.lineTo(0,1.6);c.fill();
  c.restore();
}

function drawParts(){
  for(const p of parts){
    // plowed-off snow: soft, see-through puffs rather than hard circles
    if(p.k==='c'){for(const[ox,oy,sc2]of BLOB){const z=p.r*3.6*sc2;ctx.globalAlpha=.3;ctx.drawImage(sprF,p.x+ox*p.r-z/2,p.y+oy*p.r-z/2,z,z)}ctx.globalAlpha=1}
    else if(p.k==='t'){const s=p.r*4.2;ctx.globalAlpha=.35;ctx.drawImage(sprF,p.x-s/2,p.y-s/2,s,s);ctx.globalAlpha=1}
    else{ctx.globalAlpha=Math.max(0,p.life/p.max)*.3;ctx.drawImage(spr,p.x-p.r*2,p.y-p.r*2,p.r*4,p.r*4);ctx.globalAlpha=1}}
}
const BLOB=[[0,0,1],[-.7,.3,.8],[.7,.25,.75],[.1,-.6,.7]];
function blob(x,y,r){ctx.beginPath();ctx.arc(x,y,r,0,7);ctx.arc(x-r*.55,y+r*.25,r*.7,0,7);ctx.arc(x+r*.6,y+r*.2,r*.65,0,7);ctx.fill()}
function drawFlakes(near){for(const f of flakes){if((f.t===2)!==near)continue;ctx.globalAlpha=f.a;
  if(f.t===2){const z=f.r*4.4;ctx.save();ctx.translate(f.x,f.y);ctx.rotate(f.rot+T*f.spin);ctx.drawImage(FLUFF[f.v],-z/2,-z/2,z,z);ctx.restore()}
  else{const z=f.r*3.2;ctx.drawImage(sprF,f.x-z/2,f.y-z/2,z,z)}}ctx.globalAlpha=1}
function drawChunk(p){const n=p.sh.length,pt=k=>{const a=k/n*6.283,q=p.r*p.sh[k%n];return[Math.cos(a)*q,Math.sin(a)*q]};
  ctx.save();ctx.translate(p.x,p.y);ctx.rotate(p.rot);ctx.beginPath();
  let[a0,b0]=pt(0),[a1,b1]=pt(1);ctx.moveTo((a0+a1)/2,(b0+b1)/2);
  for(let k=1;k<=n;k++){const[ax,ay]=pt(k),[bx,by]=pt(k+1);ctx.quadraticCurveTo(ax,ay,(ax+bx)/2,(ay+by)/2)}
  ctx.closePath();ctx.rotate(-p.rot);
  const g=ctx.createRadialGradient(-p.r*.35,-p.r*.4,p.r*.1,0,0,p.r*1.15);g.addColorStop(0,'#eaedf2');g.addColorStop(.7,'#e1e6ee');g.addColorStop(1,'#c3d0e4');
  ctx.shadowColor='rgba(255,255,255,.5)';ctx.shadowBlur=p.r*.7*sc;ctx.fillStyle=g;ctx.fill();ctx.restore()}


let md=0,sc=1;
function draw(){
  ctx.setTransform(1,0,0,1,0,0);ctx.clearRect(0,0,cv.width,cv.height);ctx.setTransform(sc,0,0,sc,0,0);
  const L=S.layer;
  if(L!=='back')drawFlakes(false);
  if(L!=='front'){drawPile(md);drawPlow();drawParts()}
  if(L!=='back')drawFlakes(true);
}
function resize(){W=innerWidth;H=innerHeight;const dpr=devicePixelRatio||1;cv.width=Math.round(W*dpr);cv.height=Math.round(H*dpr);sc=dpr}
addEventListener('resize',resize);resize();

// ---------- Called from the Mac app ----------
// dock: {minX,maxX,surfaceY} in points, surfaceY measured up from the bottom of the screen
window.setDock=d=>{resize();setPile(d.minX+4,d.maxX-4,H-d.surfaceY)};
window.setSettings=o=>{Object.assign(S,o);if(!S.pile){P.h.fill(0);P.t.fill(0);P.edge=[0,0]}};
window.sendPlow=()=>{if(!plow.on){plow.req=true;plow.cool=0}};
window.clearSnow=()=>{P.h.fill(0);P.t.fill(0);P.edge=[0,0]};
window.setHeights=a=>{if(a.length===P.n)P.h.set(a)};
let lastPost=0;

let last=0;
function frame(now){const dt=last?Math.min((now-last)/1000,.05):1/60;last=now;
  if(!S.paused){let left=dt;while(left>1e-6){const h=Math.min(left,1/60);step(h);left-=h}md=maxDepth();draw()
    // the back layer shares the pile's shape so front-layer flakes land on it
    if(S.layer==='back'&&now-lastPost>250){lastPost=now;try{webkit.messageHandlers.heights.postMessage(JSON.stringify(Array.from(P.h,v=>Math.round(v*10)/10)))}catch(e){}}}
  requestAnimationFrame(frame)}
requestAnimationFrame(frame);
}
</script></body></html>

"""##
}
