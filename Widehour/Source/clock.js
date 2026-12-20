// Widehour. Geometry is in normalized drawing units. No animation clock is needed.
const shapes = [
'M32 0 C54 0 64 12 64 33 L64 67 C64 88 54 100 32 100 C10 100 0 88 0 67 L0 33 C0 12 10 0 32 0 Z M32 16 C23.5 16 20 21.6 20 33 L20 67 C20 78.4 23.5 84 32 84 C40.5 84 44 78.4 44 67 L44 33 C44 21.6 40.5 16 32 16 Z',
'M3 17 L28 1 L45 1 L45 99 L24 99 L24 24 L3 37 Z',
'M1 33 C1 12 12 0 32 0 C52 0 63 11 63 28 C63 44 54 54 41 66 L24 82 L64 82 L64 99 L1 99 L1 84 C7 75 17 65 27 55 C39 44 43 37 43 29 C43 21 39 16 31.5 16 C24 16 20 22 20 33 Z',
'M1 30 C1 11 13 0 32 0 C52 0 63 11 63 27 C63 38 58 45 49 48 C59 51 65 58 65 71 C65 89 53 100 32 100 C12 100 0 89 0 69 L20 69 C20 79 24 84 32 84 C41 84 45 78 45 70 C45 62 40 57 30 57 L24 57 L24 41 L30 41 C38 41 43 36 43 29 C43 21 39 16 32 16 C24 16 20 21 20 30 Z',
'M36 1 L58 1 L58 62 L67 62 L67 78 L58 78 L58 99 L39 99 L39 78 L0 78 L0 63 Z M39 27 L20 62 L39 62 Z',
'M6 1 L60 1 L60 18 L22 18 L20 39 C24 35 30 33 37 33 C54 33 64 45 64 65 C64 86 52 100 32 100 C12 100 0 88 0 71 L20 71 C21 79 24 84 32 84 C40 84 44 76 44 66 C44 55 40 49 32 49 C26 49 22 52 20 57 L2 55 Z',
'M63 27 L44 27 C43 20 39 16 33 16 C23 16 19 24 19 44 C23 39 29 36 38 36 C55 36 65 47 65 67 C65 87 52 100 33 100 C12 100 0 86 0 56 L0 45 C0 16 11 0 33 0 C51 0 61 10 63 27 Z M33 51 C24 51 20 57 20 67 C20 77 24 84 33 84 C41 84 45 77 45 67 C45 57 41 51 33 51 Z',
'M0 1 L64 1 L64 17 C45 47 37 71 36 99 L14 99 C16 69 26 42 43 19 L0 19 Z',
'M32 0 C52 0 63 11 63 27 C63 37 58 44 51 48 C60 52 65 60 65 72 C65 90 52 100 32 100 C12 100 0 90 0 72 C0 60 5 52 14 48 C7 44 2 37 2 27 C2 11 13 0 32 0 Z M32 15 C25 15 21 21 21 28 C21 36 25 41 32 41 C40 41 44 36 44 28 C44 21 40 15 32 15 Z M32 56 C25 56 20 61 20 70 C20 79 25 85 32 85 C40 85 45 79 45 70 C45 61 40 56 32 56 Z',
'M2 73 L21 73 C22 80 26 84 32 84 C42 84 46 76 46 56 C42 61 36 64 27 64 C10 64 0 53 0 33 C0 13 13 0 32 0 C53 0 65 14 65 44 L65 55 C65 84 54 100 32 100 C14 100 4 90 2 73 Z M32 49 C41 49 45 43 45 33 C45 23 41 16 32 16 C24 16 20 23 20 33 C20 43 24 49 32 49 Z'
];
const glyphs = shapes.map(s=>new Path2D(s));
const widths=[64,42,63,65,67,64,65,64,65,65];
const rng=seed=>()=>{seed=(Math.imul(seed,1664525)+1013904223)>>>0;return seed/4294967296};
const z=n=>String(n).padStart(2,'0');
function info(d,mil=false){
 const hr=d.getHours(), m=d.getMinutes();
 const hour=mil?z(hr):String(hr%12||12);
 const date=d.toLocaleDateString('en-US',{weekday:'short',month:'short',day:'numeric'}).replaceAll(',','').toUpperCase();
 return {hour,minute:z(m),ampm:mil?'':hr<12?'AM':'PM',date,progress:(hr%2===0?m:60-m)/60,dir:hr%2===0?1:-1};
}
const mono='"DM Mono", monospace';
function label(g,s,x,y,sz,ink,tracking=0,align='center',font=mono){
 g.save();g.fillStyle=ink;g.font=sz+'px '+font;g.textBaseline='middle';g.textAlign='left';
 const a=Array.from(s);let w=a.reduce((p,c)=>p+g.measureText(c).width,0)+Math.max(0,a.length-1)*tracking;
 if(align==='right')x-=w;if(align==='center')x-=w*.5;
 for(let c of a){g.fillText(c,x,y);x+=g.measureText(c).width+tracking}
 g.restore()
}
function digit(g,d,cx,cy,w,h,col){
 g.save();g.translate(cx,cy);g.scale(w/64,h/100);g.translate(-widths[Number(d)]*.5-(d==1?3:d==2?1:0),-50);
 g.fillStyle=col;g.fill(glyphs[+d],'evenodd');g.restore()
}
function dot(g,x,y,r,c){g.fillStyle=c;g.beginPath();g.arc(x,y,r,0,Math.PI*2);g.fill()}
function fill(g,x,y,w,h,c){g.fillStyle=c;g.fillRect(x,y,w,h)}
function path(g,coords,c,stroke=0){
 g.beginPath();g.moveTo(...coords[0]);for(const p of coords.slice(1))g.lineTo(...p);
 if(stroke){g.lineWidth=stroke;g.strokeStyle=c;g.stroke()}else{g.closePath();g.fillStyle=c;g.fill()}
}
function pair(g,str,mx,cy,wd,h,gap,c){
 if(str.length===1){digit(g,str,mx,cy,wd,h,c);return}
 const space=(wd+gap)*.5;
 digit(g,str[0],mx-space+(str[0]=='1'?.06*wd:0),cy,wd,h,c);
 digit(g,str[1],mx+space-(str[1]=='1'?.08*wd:0),cy,wd,h,c)
}
const inks=[
 {name:'Cobalt',sky:'#081741',num:'#DAF2FF',sub:'#9FC9FF',sea:'#041134',literal:'#CCE9FF',far:'#274FB6',mid:'#172E7C',near:'#02091E',shine:'#3677EF',splash:'#87CEFF',warm:'#FFE69A',star:'#8DB8FF'},
 {name:'Ember',sky:'#321319',num:'#FFD5AC',sub:'#FFA879',sea:'#2D1018',literal:'#FFE3AE',far:'#A93B2D',mid:'#661C24',near:'#160910',shine:'#FB502B',splash:'#FF8B45',warm:'#FFEBBF',star:'#FFB99C'},
 {name:'Fog',sky:'#B1C9CC',num:'#142C38',sub:'#213640',sea:'#94B4B9',literal:'#10293A',far:'#698F9A',mid:'#426573',near:'#102735',shine:'#6F959E',splash:'#DDF8EE',warm:'#F8FFE8',star:'#426773'},
 {name:'After dark',sky:'#000000',num:'#BA472E',sub:'#AE472E',sea:'#000000',literal:'#AD4324',far:'#491713',mid:'#2F0D0B',near:'#070101',shine:'#581D12',splash:'#AC3C19',warm:'#E86D36',star:'#922D17'}
];
function tree(g,x,base,h,color,r){
 const w=h*(.093+.048*r());
 fill(g,x-.035*w,base-h,w*.08,h,color);
 const pts=[[x,base-h]];
 for(let i=0;i<11;i++){let f=(i+1)/11;pts.push([x-w*f*(.67+.55*r()),base-h+f*h*.85],[x-w*f*.47,base-h+f*h*.84]);}
 pts.push([x,base]);
 for(let i=10;i>=0;i--){let f=(i+1)/11;pts.push([x+w*f*(.68+.52*r()),base-h+f*h*.89],[x+w*f*.41,base-h+f*h*.8]);}
 path(g,pts,color);
}
function coast(g,w,h,line,p,portrait) {
 const r=rng(34);const v=Math.min(h,w*(portrait?.8:.48)),S=portrait?.74:1;
 function ridge(points,color,rough,forest=0){
  const ps=[],trees=[];
  for(let i=1;i<points.length;i++){
   const [a,b]=points[i-1],[c,d]=points[i];
   let n=Math.ceil((c-a)*w/1.2);
   for(let j=0;j<n;j++){
    let x=(a+(c-a)*j/n)*w;
    let y=line-v*((b+(d-b)*j/n)*S+rough*(r()-.47+.5*Math.sin(x*.19)+.88*Math.sin(x*.085)));
    ps.push([x,y]); if(forest&&r()>.48)trees.push([x,y+1,v*forest*(.12+r()*.7+.45*Math.cos(.04*x))]);
   }
  }
  path(g,[...ps,[points.at(-1)[0]*w,line+1],[points[0][0]*w,line+1]],color);
  for(let [x,y,t] of trees)if(t>0)tree(g,x,y,t,color,r)
 }
 ridge([[0,.265],[.048,.23],[.087,.165],[.11,.14],[.133,.15],[.18,.099],[.28,.046],[.39,.025],[.51,.045],[.57,.034],[.6,.055],[.62,.046],[.67,.068],[.695,.053],[.77,.092],[.817,.063],[.86,.104],[.902,.095],[.959,.215],[1,.268]],p.far,.008);
 ridge([[0,.22],[.028,.182],[.08,.131],[.14,.115],[.185,.062],[.25,.044],[.27,.035],[.36,.013],[.4,.007],[.55,.013],[.62,.025],[.67,.019],[.77,.05],[.81,.041],[.85,.064],[.905,.062],[1,.144]],p.mid,.006,.007);
 ridge([[0,.145],[.05,.113],[.104,.054],[.17,.033],[.21,.015],[.33,0]],p.near,.004,.023);
 ridge([[.71,0],[.82,.013],[.883,.045],[.916,.033],[1,.102]],p.near,.005,.022);
 for(let i=0;i<50;i++){
  const side=r()>.45;let a=r()**2*.116,x=(side?a:1-a)*w;
  tree(g,x,line-v*(.05-.28*a),(.045+r()**2*.19)*(1-a*7)*v,p.near,r)
 }
}
function ferry(g,x,y,k,dir,p){
 g.save();g.translate(x,y);g.scale(k*dir,k);
 const light=p.warm, body=p.literal, hole=p.near;
 // two pilot houses, car deck, wheelhouse windows and signal mast
 path(g,[[-51,-5],[52,-5],[45,1],[-43,1]],hole);
 path(g,[[-52,-6],[53,-6],[49,-3],[-48,-3]],body);
 fill(g,-39,-12,79,6,hole);fill(g,-43,-14,87,3,body);
 fill(g,-37,-19,75,5,body);fill(g,-32,-22,11,3,body);fill(g,20,-22,11,3,body);
 fill(g,-32,-23,12,1,hole);fill(g,19,-23,13,1,hole);
 for(let a=-34;a<=34;a+=4.3)fill(g,a,-18,2.5,2.7,hole);
 for(let a=-36;a<=36;a+=6.3)fill(g,a,-10,3.9,3,light);
 for(let a of [-30,22]){fill(g,a,-22,7,2,hole);fill(g,a+3,-28,.85,6,body)}
 fill(g,-4,-24,9,5,body);fill(g,-4,-24,9,2,hole);
 fill(g,8,-31,1,12,body);fill(g,4,-27,9,.9,body);dot(g,8.5,-31,1.35,light);
 g.restore()
}
function crossing(g,w,h,d,pal=0,mil=false,output='all',options={}){
 const t=info(d,mil),p=inks[pal],port=h>w*1.18,line=Math.round(h*(port?.697:.674));
 const k=Math.min(w,h),r=rng(107),full=output==='all';
 if(options.focus){
  t.hour=options.focus.slice(0,2);t.minute=options.focus.slice(-2);
 }
 let s=port?w/420:Math.min(w/940,h/440);
 function layer(s){return output===s||full}
 if(layer('sky')){
  fill(g,0,0,w,h,p.sky);
  const a=rng(147);
  for(let i=0;i<85;i++){
   let x=a()*w,y=a()*line,sz=(.35+a()**3*1.4)*s;
   g.globalAlpha=.27+a()*.54;dot(g,x,y,sz,p.star);
   if(i%12===2){fill(g,x-s*.31,y-s*4,s*.62,s*8,p.star);fill(g,x-s*3,y-s*.4,6*s,s*.8,p.star)}
  }g.globalAlpha=1;
 }
 if(layer('digits')){
 const hh=t.hour,mm=t.minute,minuteInk=options.focus?p.warm:p.num;
 if(port){
  const width=Math.min(w*.355,h*.196),height=Math.min(w*.505,h*.246);
  const gap=width*.081;
  pair(g,hh,w*.5,line-1.605*height,width,height,gap,p.num);
  pair(g,mm,w*.5,line-.55*height,width,height,gap,minuteInk);
 } else{
  let wd=s*157,ht=s*210,sep=wd*.275,space=wd*.073,cy=line-ht*.541;
  const ht0=hh.length*wd+space*(hh.length-1),ht1=2*wd+space;
  const col=w*.5+(ht0-ht1)*.5;
  pair(g,hh,col-sep-ht0*.5,cy,wd,ht,space,p.num);
  pair(g,mm,col+sep+ht1*.5,cy,wd,ht,space,minuteInk);
  for(let sign of [-1,1])dot(g,col,cy+sign*ht*.193,wd*.081,p.num);
 }
 }
 if(layer('date')&&!options.externalHeader){
 const header=t.date+(mil?'':'   /   '+t.ampm);
 label(g,header,w*.5,port?line-Math.min(w*.505,h*.246)*2.105-.054*h:Math.max(.077*h,(line-s*227)*.473),port?15*s:Math.min(17*s,h*.051),p.sub,2.7*s)
 }
 if(layer('ridge'))coast(g,w,h,line,p,port);
 // Each horizontal band samples the current clock and shore before painting the moving water.
 const waterH=h-line;
 if(layer('water')){
 fill(g,0,line,w,waterH,p.sea);
 let src=g.canvas;
 for(let y=0;y<waterH;){
  let f=y/waterH;
  let thick=(.65+r()**2*(2+5*f))*s;
  let yy=line-y*(port?.83:1.32)-thick*1.3;
  let jitter=s*(2+f*30)*(r()-.5+Math.sin(y*.27/s)*.31+Math.cos(y*.098/s)*.61);
  g.globalAlpha=Math.pow(1-f,1.45)*(.54+r()*.42);
  if(yy>0)g.drawImage(src,0,yy,w,thick*1.27,jitter,line+y,w,thick);
  g.globalAlpha=1;
  y+=thick+(.06+f*r()*3.6)*s
 }
 for(let i=0;i<Math.round(1640*w/960/s);i++){
  let f=r()**1.5, x=r()*w,y=line+f*waterH;
  let col=r();g.globalAlpha=(.26+r()*.7)*(1-.8*f);
  fill(g,x,y,(1+Math.pow(r(),3)*(25+80*f))*s,(.31+r()*(.55+f*2))*s,col<.6?p.sea:col<.91?p.shine:col<.985?p.splash:p.literal)
 }
 g.globalAlpha=1;
 }
 if(layer('ferry')){
 const fx=w*(.115+.77*t.progress),fy=line+waterH*(port?.195:.256),scale=s*(port?.455:.61);
 const wake=rng(126);
 for(let i=0;i<78;i++){
   let a=wake(),width=(1+wake()**3*24)*scale;
   g.globalAlpha=.21+wake()*.58;
   fill(g,fx-((64+96*a)*t.dir)*scale-width*.5,fy+scale*(a*(wake()-.36)*11),width,.78*scale,p.splash)
 }
 for(let i=0;i<140;i++){
  const u=wake(),dx=(wake()-.5)*98*scale;
  g.globalAlpha=.7*(1-u);
  fill(g,fx+dx,fy+scale*(1+u*27),(1+wake()*9)*scale,scale*(.4+wake()),i%4==0?p.warm:p.near)
 }
 g.globalAlpha=1;
 ferry(g,fx,fy,scale,t.dir,p);
 }
 if(layer('bank')){
  const r=rng(209);
  const k1=port?w:h;
  for(let i=0;i<22;i++){
   let a=r()**1.5,x=a*w*(port?.25:.11),y=h-k1*.096*(1-a);
   tree(g,x,y,k1*(.05+.455*r()**1.4)*(1-a),p.near,r)
  }
  path(g,[[0,h-.17*k1],[.04*w,h-.111*k1],[.102*w,h-.06*k1],[.175*w,h-.035*k1],[.21*w,h-.011*k1],[.26*w,h],[0,h]],p.near)
 }
}
// Enamel plates. Two leaves share a single numeral silhouette.
const mechanical=[
 {ground:'#080A0F',plate:'#1F2329',plate2:'#292D33',hour:'#E9EAE3',min:'#FF602E',sub:'#EAEAE3',flap:'#4C4F54',mark:'#080A0F'},
 {ground:'#11110F',plate:'#EBE4D5',plate2:'#F7F1E4',hour:'#161713',min:'#161713',sub:'#F6F2E7',flap:'#FFFDF4',mark:'#100F0C'},
 {ground:'#070C10',plate:'#153147',plate2:'#19384E',hour:'#79EDFF',min:'#79EDFF',sub:'#BDF8FF',flap:'#36607C',mark:'#020B14'},
 {ground:'#010101',plate:'#160D0D',plate2:'#20100F',hour:'#C3533A',min:'#C3533A',sub:'#C3533A',flap:'#381212',mark:'#010101'}
];
function flip(g,w,h,d,pal=0,mil=false){
 const t=info(d,mil),p=mechanical[pal],port=h>w*1.18;
 const k=port?Math.min(w/430,h/830):Math.min(w/955,h/440);
 fill(g,0,0,w,h,p.ground);
 const pw=port?384*k:400*k,ph=(port?239:277)*k;
 const top=h*.5-(port?ph+5*k:ph*.5),gap=12*k;
 const l=port?w*.5-pw*.5:w*.5-pw-6*k;
 function plate(x,y,str,numcolor){
  function block(y0,ink,ht){
   g.fillStyle=ink;g.beginPath();g.roundRect(x,y0,pw,ht,15*k);g.fill()
  }
  block(y,p.flap,ph);block(y+1.1*k,p.plate,ph-1.1*k);
  block(y+ph*.5,p.plate2,ph*.5);fill(g,x,y+ph*.5,pw,ph*.24,p.plate2);
  let height=ph*.79;
  pair(g,str,x+pw*.5,y+ph*.5,pw*.395,height,pw*.026,numcolor);
  let center=y+ph*.5;
  fill(g,x,center-2*k,pw,4*k,p.mark);fill(g,x+9*k,center+2*k,pw-18*k,k,'rgba(255,255,255,.12)');
  for(let edge of [x+8*k,x+pw-15*k]){
   fill(g,edge,center-10*k,7*k,20*k,p.ground);
   fill(g,edge+k,center-7*k,5*k,14*k,'#50565E');
   fill(g,edge+k,center-3*k,5*k,7*k,'#24272B')
  }
 }
 plate(l,top,t.hour,p.hour);
 plate(port?l:l+pw+gap,port?top+ph+gap:top,t.minute,p.min);
 const rgt=w-l,sy=top-33*k;
 label(g,t.date,l+4*k,sy,17*k,p.sub,2.2*k,'left');
 if(t.ampm)label(g,t.ampm,rgt-3*k,sy,17*k,p.sub,2*k,'right');
}
const rollPalette=[
 ['#080F16','#F5F7F8','#A2F474','#3D5651','#1A2A2E'],
 ['#16090B','#FFE8D7','#FF6841','#733425','#41211E'],
 ['#001644','#F3F8FF','#82EBFF','#365899','#102F67'],
 ['#020202','#C2543C','#C2543C','#542118','#301310']
];
function rolling(g,w,h,d,pal=0,mil=false){
 const t=info(d,mil),[bg,fg,lime,near,far]=rollPalette[pal];
 const k=Math.min(w/920,h/408),narrow=h>w*1.18;
 fill(g,0,0,w,h,bg);
 let dv=k*148,th=k*214,space=k*15,offset=k*196,cy=h*.5;
 if(narrow){th=k*264;dv=k*162;offset=k*207}
 const mx=w/2+offset, hx=w/2-offset,edge=mx+dv+space*.5+32*k;
 pair(g,t.hour,hx,cy,dv,th,space,fg);
 for(let i of [-1,1])dot(g,w/2,cy+th*.19*i,k*10,fg);
 const n=narrow?3:1;
 for(let i=-n;i<=n;i++){
  let a=Math.abs(i);
  let y=cy+Math.sign(i)*th*[0,.985,1.745,2.261][a];
  let sy=[1,.738,.482,.246][a];
  let col=a===0?lime:a===1?near:far;
  pair(g,z((d.getMinutes()+60+i)%60),mx,y,dv,th*sy,space,col)
 }
 let fSize=k*(narrow?27:17), by=cy+th*.678;
 label(g,t.date,hx,by,fSize,fg,k*1.7,'center');
 if(t.ampm)label(g,t.ampm,hx,cy-th*.683,fSize,fg,3*k);
 for(let i=-n*12;i<=n*12;i++){
  const y=cy+i*th/11;
  const width=(i%11===0?27:i%5===0?15:8)*k;
  if(!i){path(g,[[edge-3*k,y],[edge+26*k,y+13*k],[edge+26*k,y-13*k]],lime);continue}
  fill(g,edge+26*k-width,y,width,1.8*k,Math.abs(i)<11?near:far);
 }
}
const faces=[crossing,flip,rolling];
const faceNames=['Crossing','Flip','Rolling'];
const labels=[inks.map(p=>p.name),['Flare','Porcelain','Marine','Night'],['Lichen','Signal','Blue','Night']];
