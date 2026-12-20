// Design proofs using the shared scene, original brand art and icon paths from the prototype.
// Frames use points at 2x, with no simulator shell. Run in Source.
const {createCanvas,Path2D,GlobalFonts,loadImage}=require('@napi-rs/canvas'),vm=require('vm'),fs=require('fs');
const R=2;
GlobalFonts.registerFromPath('DMMono_400Regular.ttf','DM Mono');
GlobalFonts.registerFromPath('UI/Inter_400Regular.ttf','Body');
GlobalFonts.registerFromPath('UI/Inter_700Bold.ttf','Strong');
const lib={Path2D};vm.runInNewContext(fs.readFileSync('clock.js','utf8')+'\n'+'\nthis.paths='+fs.readFileSync('app.js','utf8').split('const paths=')[1].split('const icon=')[0],lib);
const title='#E4F4FF',ice='#B4D1FB',line='#26385A',sun='#FFDA78',navy='#040E27',muted='#A4B9DB';
const sample=new Date(2026,11,18,10,21);
const path={};for(let [k,v] of Object.entries(lib.paths))path[k]=new Path2D(v);
let emblem;
function state(port,key){
 const w=port?390:844,h=port?844:390;
 const canvas=createCanvas(w*R,h*R),c=canvas.getContext('2d');
 function rec(x,y,b,a,color,r=0){c.fillStyle=color;c.beginPath();c.roundRect(x,y,b,a,r);c.fill()}
 const type=(v=15,f='Body')=>c.font=v+'px "'+f+'"';
 const len=(s,v=15,f='Body')=>{type(v,f);return c.measureText(s).width};
 function text(s,x,y,v=15,col=title,a='center',f='Body'){
  c.fillStyle=col;type(v,f);c.textAlign=a;c.textBaseline='middle';c.fillText(s,x,y);
 }
 function code(s,x,y,v=14,col=ice,spacing=1.2,a='center'){lib.label(c,s,x,y,v,col,spacing,a)}
 function pic(p,x,y,r=19,col=title){
  c.save();c.translate(x-r/2,y-r/2);c.scale(r/24,r/24);c.lineWidth=p==='more'?3.6:1.9;c.strokeStyle=col;c.lineCap=c.lineJoin='round';c.stroke(path[p]);
  if(['play','pause'].includes(p)){c.fillStyle=col;c.fill(path[p])}c.restore()
 }
 function button(k,s,x,y,col=title,v=14,r=18,a='center'){
  const w=len(s,v)+7+r;
  const start=x-(a==='center'?w/2:a==='right'?w:0);
  pic(k,start+r/2,y,r,col);text(s,start+r+7,y,v,col,'left')
 }
 function rule(x,y,to){rec(x,y,to-x,.65,line)}
 const flipEdit=key==='Flip';
 const size={Flip:216,Customize:262,Details:313,Display:322,Save:142,Widgets:575,Screens:214,Integrations:299,Edit:326}[key];
 const focus=key==='Focus'||key==='Running',paused=key==='Paused'||key==='Weather',hints=key==='Weather'||key==='Details',pending=key==='Paused';
 let fw=w,fh=h;
 if(size){
  if(port)fh-=size;else fw-=365
 }
 let pane=createCanvas(fw*R,fh*R);
 if(flipEdit)lib.flip(pane.getContext('2d'),fw*R,fh*R,sample,0,false);else lib.crossing(pane.getContext('2d'),fw*R,fh*R,sample,0,false,'all',{externalHeader:true,focus:focus?(key==='Running'?'24:47':'24:46'):null});
 c.drawImage(pane,0,0);c.scale(R,R);
 const vert=fh>fw*1.18;
 const cy=vert?fh*.697-Math.min(fw*.505,fh*.246)*2.105-.054*fh:Math.max(.077*fh,(.674*fh-Math.min(fw/940,fh/440)*227)*.473);
 const typeSize=size?12.4:port?13.5:15;
 if(flipEdit){}else if(key==='Brightness'){rec(0,0,w,h,'#00000060')}else if(focus){
  code('FOCUS 1 OF 4',fw*.5+15,cy,typeSize,ice,1.35,'right');
  code('/',fw*.5+32,cy,typeSize,muted);
  code(key==='Running'?'RUNNING':'PAUSED',fw*.5+49,cy,typeSize,sun,1.35,'left')
 }else if(hints){
  const msg='52°F  /  FRI DEC 18  /  AM';
  const a=typeSize*.6+1.15;
  pic('sky',fw/2-msg.length*a/2-4,cy,21,ice);code(msg,fw/2+12,cy,typeSize,ice,1.15)
 }else if(key==='Event'){
  pic('event',fw/2-112,cy,19,ice);code('REVIEW 11:30a  /  AM',fw/2+12,cy,typeSize,ice,1.1)
 }else code('FRI DEC 18   /   AM',fw/2,cy,typeSize,ice,1.55);
 const full=key==='Rest'||key==='Event'||key==='Running'||key==='Brightness';
 if(!full&&!size){
  const a=port?20:46,t=port?66:29;
  button(focus?'left':'hide',focus?'Clock':'Hide controls',a,t,title,14.5,19,'left');
  button(focus?'more':'save',focus?'Options':'Save',w-a,t,title,14.5,19,'right');
  if(port&&!focus)c.drawImage(emblem,w/2-15,t-15,30,30);
  if(focus){
   const ty=port?h-76:h-42;
   rec(w/2-95,ty-23,190,46,sun,13);pic('play',w/2-64,ty,15,navy);text('Resume Focus',w/2+12,ty,15,navy,'center','Strong')
  }else{
   const foot=h-(port?143:67),y=foot+(port?29:25);
   rec(0,foot,w,h-foot,'#030E26FA');rec(0,foot,w,.6,'#385279');
   const f=port?194:221;
   button('tune','Customize',port?20:48,y,title,14.5,18,'left');
   if(paused){text('Focus',f,y-8,14,sun);code('Paused · 24:46',f,y+10,11.25,sun,.06)}
   else button('focus','Focus',f,y,sun,14.5,18);
   button('light','Display',port?370:388,y,title,14.5,18,'right');
   if(port){
    rule(18,foot+57,w-18);
    for(let [x,k,s] of [[46,'tabClock','Clock'],[138,'screens','Screens'],[233,'widgets','Widgets'],[335,'connections','Integrations']]){
     let color=k==='tabClock'?title:muted;
     pic(k,x,foot+81,22,color);text(s,x,foot+103,11.25,color)
    }
   }else{
    rec(412,y-10,1,20,line);
    for(let [x,k,s] of [[480,'screens','Screens'],[611,'widgets','Widgets'],[736,'connections','Integrations']])button(k,s,x,y,ice,14,18)
   }
  }
 }
 if(key==='Brightness'){
  const yy=port?75:cy;
  rec(w/2-54,yy-19,108,38,navy,8);pic('light',w/2-28,yy,19);code('62%',w/2+10,yy,16,title,.1)
 }
 if(size){
  const l=port?0:w-365,top=port?h-size:0,xx=l+18,rx=w-18,center=(w+l)/2,yy=top+(port?27:31);
  rec(l,top,w-l,h-top,navy);if(port)rec(0,top,w,.8,'#405677');else rec(l,top,.6,h,'#405677');
  const name={Flip:'Customize',Details:'Above the time',Edit:'Edit screen',Save:'Save screen'}[key]||key;
  const edit=key==='Save'||key==='Edit';
  if(edit)text('Cancel',xx,yy,14,ice,'left');
  text(name,edit?center:xx,yy,edit?18:20,title,edit?'center':'left','Strong');
  text(edit?'Save':'Done',rx,yy,15,sun,'right','Strong');
  let y=yy+27;
  const tile=(x,y,b,j)=>{let mini=createCanvas(536,248);(flipEdit?lib.flip:lib.crossing)(mini.getContext('2d'),536,248,sample,j);c.drawImage(mini,x,y,b,b/2.16)};
  const entry=(a,b,check=false)=>{
   rule(xx,y,rx);text(a,xx,y+25,15,title,'left');text(b,rx-24,y+25,14,ice,'right');if(check!==null)pic(check?'yes':'next',rx-8,y+25,17,check?sun:ice);y+=50
  };
  if(edit){tile(xx,y+6,94,0);rec(xx+109,y+6,rx-xx-109,44,'#182848',6);text('Crossing · Cobalt',xx+119,y+28,15,title,'left');y+=63}
  if(key==='Customize'||key==='Edit'||flipEdit){
   let sel=flipEdit?1:0;
   for(let [i,s] of ['Crossing','Flip','Rolling'].entries()){text(s,xx+[0,93,143][i],y+18,15,i===sel?title:ice,'left',i===sel?'Strong':'Body')}
   rule(xx,y+40,rx);rec(xx+(flipEdit?93:0),y+38,flipEdit?29:66,2,sun);
   const b=(rx-xx-30)/4;y+=54;
   for(let i=0;i<4;i++){
    let x=xx+(b+10)*i;
    if(i===0)rec(x-2.5,y-2.5,b+5,b/2.16+5,sun,3);tile(x,y,b,i);
    if(!i)pic('yes',x+11,y+b/2.16+15,13,sun);
    text((flipEdit?['Flare','Porcelain','Marine','Night']:['Cobalt','Ember','Fog','After dark'])[i],x+b/2+(i===0?6:0),y+b/2.16+15,12.25,i===0?sun:ice)
   }
   y+=b/2.16+34;if(!flipEdit)entry('Above the time','Date only')
  }
  if(key==='Display'){
   pic('light',xx+10,y+27,20);rec(xx+34,y+25,rx-xx-160,4,line,2);rec(xx+34,y+25,(rx-xx-160),4,sun,2);lib.dot(c,xx+34+(rx-xx-160),y+27,9,sun);code('100%',rx-88,y+27,14,title,0);text('Reset',rx,y+27,14,sun,'right');y+=54;
   for(let [s,on] of [['24-hour time',false],['Show date',true],['Show seconds',false]]){
    rule(xx,y,rx);text(s,xx,y+24,15,title,'left');rec(rx-39,y+12,39,24,on?'#2569db':'#3d4b66',12);lib.dot(c,rx-(on?12:27),y+24,9,'white');y+=48
   }
   rule(xx,y,rx);text('Swipe down to dim and up to brighten.',xx,y+25,14,ice,'left');text('Reset restores this screen’s saved brightness.',xx,y+47,14,ice,'left')
  }
  if(key==='Details'){
   for(let [s,v,i] of [['Date only','',null],['Weather','52°F',true],['Next event','Review 11:30 AM',null],['Desk Note','Send draft',null]])entry(s,v,i);
   text('Sample data. Choose one detail at a time.',xx,y+15,13,ice,'left')
  }
  if(key==='Screens'){
   let b=(rx-xx-14)/2;
   for(let i=0;i<2;i++){let x=xx+i*(b+14);tile(x,y+4,b,i);text(i?'Evening':'Desk',x,y+109,14,title,'left');text('Edit',x+b,y+109,14,sun,'right')}
  }
  if(key==='Integrations'){
   text('Optional sources for the clock',xx,y+15,14,ice,'left');y+=43;entry('Weather','52°F');entry('Calendar','Review 11:30 AM');entry('Desk Note','Send draft');text('These examples use sample data.',xx,y+23,13,ice,'left')
  }
  if(key==='Widgets'){
   text('Choose a widget in the iOS StandBy picker.',xx,y+14,14,ice,'left');y+=40;
   for(let [bg,fg,k,label,value,detail,sub,sub2] of [['#174cac',title,'focus','Pomodoro','24:46','Round 1 of 4','Check the time remaining.','Pause or resume a session.'],['#f3ca6e','#31210d','event','Countdown','3 days','Train to Paris','Keep an upcoming date','in view.'],['#dbebfa','#092446','yes','Habit Check-in','5 / 7','Read a chapter','Check off a habit without','opening the app.'],['#183e6a',title,'note','Desk Note','Send draft','Today','Leave a reminder on','the stand.']]){
    if(y>h-109)break;
    rule(xx,y,rx);rec(xx,y+10,92,92,bg,17);pic(k,xx+20,y+28,18,fg);text(value,xx+9,y+57,value.length>7?14:24,fg,'left','Strong');text(detail,xx+9,y+85,9.5,fg,'left');
    text(label,xx+111,y+32,17,title,'left','Strong');text(sub,xx+111,y+58,14,ice,'left');text(sub2,xx+111,y+77,14,ice,'left');y+=111
   }
   if(!port){rule(xx,y,rx);text('More widgets',xx,y+24,14,ice,'left');pic('next',rx-10,y+24,16,ice)}
  }
 }
 return canvas
}
function png(c,f){fs.writeFileSync(f+'.png',c.toBuffer('image/png'))}
(async()=>{emblem=await loadImage('../Identity/WidehourMark.imageset/WidehourMark@3x.png');
const set={};
for(let name of ['Portrait','Landscape'])for(let id of ['Clock','Rest','Paused','Focus','Running','Flip','Customize','Details','Weather','Display','Widgets','Integrations','Save','Edit','Screens','Event','Brightness']){
 const c=state(name==='Portrait',id);set[name+id]=c;png(c,'../States/'+name+'-'+id)
}
for(let [name,keys] of [['Features',['LandscapeWeather','LandscapeFocus','PortraitCustomize']],['Review',['LandscapeClock','LandscapeDisplay','PortraitWidgets']]]){
 const img=createCanvas(1250*R,844*R); const ctx=img.getContext('2d');ctx.scale(R,R);ctx.fillStyle='#010510';ctx.fillRect(0,0,1250,844);
 ctx.drawImage(set[keys[0]],0,0,844,390);ctx.drawImage(set[keys[1]],0,406,844,390);
 ctx.drawImage(set[keys[2]],860,0,390,844);
 ctx.font='14px "DM Mono"';ctx.fillStyle='#a5badc';ctx.textAlign='left';ctx.fillText('WIDEHOUR   /   '+(name==='Features'?'CLOCK AND PAUSED FOCUS':'CLOCK AND DISPLAY SETTINGS'),18,829);ctx.textAlign='right';ctx.fillText('CROSSING',827,829);png(img,'../Widehour-'+name)
}
const iconImage=await loadImage('../Identity/AppIcon.appiconset/AppIcon.png');
const c=createCanvas(1270*R,1102*R),g=c.getContext('2d');g.scale(R,R);
g.fillStyle='#040811';g.fillRect(0,0,1270,1102);g.save();g.beginPath();g.roundRect(35,30,129,129,29);g.clip();g.drawImage(iconImage,35,30,129,129);g.restore();
g.fillStyle='#eef8ff';g.font='43px Strong';g.fillText('Widehour: Digital Desk Clock',195,91);
g.fillStyle='#b0c3dc';g.font='26px Body';g.fillText('Focus Timer & StandBy Widgets',197,133);
g.textAlign='right';g.font='16px "DM Mono"';g.fillStyle='#97b8e0';g.fillText('US STORE CONCEPT',1236,130);
for(let [i,title,art] of [[0,'Read it from across the room.','PortraitRest'],[1,'Switch to a flip clock.','PortraitFlip'],[2,'Resume where you paused.','PortraitFocus']]){
 const x=30+i*410;g.fillStyle='#0e2250';g.fillRect(x,190,390,58);g.fillStyle='#e4f5ff';g.textAlign='center';g.font='21px Strong';g.fillText(title,x+195,226);g.drawImage(set[art],x,248,390,844)
}
png(c,'../Widehour-Listing');
})();
