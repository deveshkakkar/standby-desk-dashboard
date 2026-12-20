// A local visual reference for the native app. Time samples, calendar and weather can be previewed offline.
const $=id=>document.getElementById(id), ev=(id,f)=>$(id).onclick=f;
const paths={
 hide:'M8 4H4v4m12-4h4v4M4 16v4h4m12-4v4h-4M9 9 4 4m11 5 5-5M9 15l-5 5m11-5 5 5',
 save:'M6 3.5Q6 3 7 3h10q1 0 1 1v17l-6-4-6 4Z',
 tune:'M3 6h4m4 0h10M3 12h10m4 0h4M3 18h3m4 0h11M7 4v4m10 2v4M6 16v4M7 6h4m2 6h4M6 18h4',
 focus:'M5 14a7.5 7.5 0 1 0 15 0 7.5 7.5 0 1 0-15 0M10 2.5h5M12.5 6V3M18 8l2-2M12.5 14l3-4',
 light:'M7.5 12a4.5 4.5 0 1 0 9 0 4.5 4.5 0 1 0-9 0M12 2v2m0 16v2M2 12h2m16 0h2M5 5l1.5 1.5m11 11L19 19M19 5l-1.5 1.5m-11 11L5 19',
 tabClock:'M2.5 12a9.5 9.5 0 1 0 19 0 9.5 9.5 0 1 0-19 0M12 6v6l4 2',
 screens:'M2 8h17v12H2zM5 4h17v12',
 widgets:'M3 3h7v7H3zM14 3h7v7h-7zM3 14h7v7H3zM14 14h7v7h-7z',
 connections:'M9 15l6-6m-5.5-1 3.7-3.7a4.7 4.7 0 0 1 6.6 6.7l-3.6 3.6m-8.4-5.2L4.2 13a4.7 4.7 0 0 0 6.6 6.7l3.7-3.7',
 left:'M14.5 5 7.5 12l7 7',next:'m9 5 7 7-7 7',yes:'M4 12l5 5L20 6',play:'M6 3 20 12 6 21Z',pause:'M7 4v16h2V4zM15 4v16h2V4z',
 sky:'M6 19a4 4 0 1 1 1-7.85 5.4 5.4 0 0 1 10.3 1.1A3.5 3.5 0 1 1 18 19ZM3 9a4 4 0 0 1 7-3M5 3l-.5-1M2 5l-1-.7M9 2l.4-1',
 note:'M4 3h16v13l-5 5H4zM15 21v-5h5M8 8h8M8 12h6',event:'M3 5h18v16H3zM8 3v4m8-4v4M3 10h18m-13 5h3',
 more:'M4 12h.5m7.25 0h.5m7.25 0h.5'
};
const icon=k=>'<svg viewBox="0 0 24 24" aria-hidden="true" stroke="currentColor" stroke-width="'+(k==='more'?3.3:1.85)+'" stroke-linejoin="round" stroke-linecap="round" fill="'+(['play','pause'].includes(k)?'currentColor':'none')+'"><path d="'+paths[k]+'"/></svg>';
for(let [k,v] of Object.entries({custom:'Customize',light:'Display',tabClock:'Clock',screens:'Screens',widgets:'Widgets',connections:'Integrations'})){
 $(k).innerHTML=icon(k==='custom'?'tune':k)+v;
}
const storeKey='widehour.demo.v2', read=()=>{try{return JSON.parse(localStorage.getItem(storeKey))||{}}catch{return {}}};
const keep=()=>{try{localStorage.setItem(storeKey,JSON.stringify({look:overlay?JSON.parse(overlay).look:look,visible:overlay?JSON.parse(overlay).visible:visible,library}));return true}catch{return false}};
const esc=x=>String(x).replaceAll('&','&amp;').replaceAll('<','&lt;').replaceAll('>','&gt;').replaceAll('"','&quot;');
const qs=new URLSearchParams(location.search), mem=read();
let look=mem.look||{f:0,p:[0,0,0],extra:0,h24:false,date:true,seconds:false}, library=mem.library||[],visible=mem.visible??true;
let dim=100, current='',overlay='',activeID=null,rollback=null,edit=null,drag=null,toast,fade,historyPanel='',previewID=null;
let demo=qs.has('demo')?21:null, reentry='', lastMinute=-1, lastTick=-1, focusMode=false;
let timer={state:'idle',left:1500,end:0,round:1};
if(qs.has('paused'))timer={state:'paused',left:1486,end:0,round:1};
const shown=()=>edit||look;
const now=()=>demo===null?new Date():new Date(2026,11,18,10,demo,0);
const settingName=o=>faceNames[o.f]+' · '+labels[o.f][o.p[o.f]];
const extraNames=['Date only','Weather','Next event','Desk Note'];
const secLeft=()=>timer.state==='running'?Math.max(0,Math.ceil((timer.end-Date.now())/1000)):timer.left;
const timerString=()=>{let n=secLeft();return z(Math.floor(n/60))+':'+z(n%60)};
const clockCanvas=$('face'),g=clockCanvas.getContext('2d');
const dims=()=>$('display').getBoundingClientRect();
const say=t=>{clearTimeout(toast);$('flash').textContent=t;$('flash').hidden=!t;if(t)toast=setTimeout(()=>say(''),1600)};
function dateLine(d,o){
 let meta=info(d,o.h24);
 const words=[];
 if(o.extra===1)words.push('<span>'+icon('sky')+'52°F</span>');
 if(o.extra===2)words.push('<span>'+icon('event')+'REVIEW '+(o.h24?'11:30':'11:30a')+'</span>');
 if(o.extra===3)words.push('<span>'+icon('note')+'SEND DRAFT</span>');
 if(o.date&&o.extra<2)words.push(meta.date);
 if(o.seconds)words.push(':'+z(d.getSeconds()));
 if(meta.ampm)words.push(meta.ampm);
 return words.join('<i>/</i>');
}
function line(){
 const o=shown(),d=now(),w=dims().width,h=dims().height,port=h>w*1.18;
 const l=$('clockline');
 l.hidden=o.f!==0&&!focusMode;
 if(l.hidden)return;
 const header=focusMode?'FOCUS '+timer.round+' OF 4 <i>/</i> <b>'+({idle:'READY',paused:'PAUSED',running:'RUNNING',done:'COMPLETE'})[timer.state]+'</b>':dateLine(d,o);
 l.innerHTML=header;
 const y=port?.697*h-Math.min(w*.505,h*.246)*2.105-.054*h:Math.max(.077*h,(.674*h-Math.min(w/940,h/440)*227)*.473);
 l.style.top=y+'px';
 l.style.fontSize='';
 if(!header)return;
 const room=(!port&&!current&&visible)?Math.max(100,w-2*Math.max($('hide').offsetWidth,$('save').offsetWidth)-2*parseFloat(getComputedStyle($('top')).left)-18):w-18;
 
 const spacer=document.createRange();spacer.selectNodeContents(l);
 const size=spacer.getBoundingClientRect().width;
 if(size>room)l.style.fontSize=Math.max(10,parseFloat(getComputedStyle(l).fontSize)*room/size-.4)+'px';
}
function draw(){
 const o=shown(),d=now(),k=focusMode?0:o.f,p=focusMode?0:o.p[k],b=dims();
 const ratio=Math.min(2.5,window.devicePixelRatio||1,2200/Math.max(1,b.width,b.height));
 const w=Math.max(8,Math.round(b.width*ratio)),h=Math.max(8,Math.round(b.height*ratio));
 if(clockCanvas.width!==w)clockCanvas.width=w;
 if(clockCanvas.height!==h)clockCanvas.height=h;
 const palette=k===0?inks[p]:null;
 const ground=palette?.sky||'#071126';
 const st=$('display').style;
 st.setProperty('--paper',palette&&p===2?'#132634':palette&&p===3?'#ff9364':'#e4f3ff');
 st.setProperty('--sky',ground);st.setProperty('--meta',palette&&p===3?'#ff926b':palette?.sub||'#abc5ff');st.setProperty('--warm',palette?.warm||'#ffda78');
 $('brand').style.background=p===2?'#06143c':'';$('brand').style.borderRadius=p===2?'6px':'';
 const fg=focusMode?timerString():null;
 faces[k](g,w,h,d,p,o.h24,'all',{focus:fg,externalHeader:true});
 const m=info(d,o.h24);
 clockCanvas.setAttribute('aria-label',focusMode?'Focus '+timer.state+' '+fg:settingName(o)+' '+m.hour+':'+m.minute+' '+m.ampm);
 lastMinute=Math.floor(+d/60000);lastTick=secLeft();
 line()
}
function actions(){
 $('top').hidden=!visible||!!current;
 $('tray').hidden=!visible||focusMode||!!current;
 $('tabs').hidden=$('custom').hidden=previewID!==null;
 $('tray').classList.toggle('savedMode',previewID!==null);
 $('focusActions').hidden=!focusMode||!visible||!!current;
 $('brand').hidden=focusMode;
 $('tap').setAttribute('aria-label',current?'Close sheet':visible?'Hide controls':'Show controls');
 $('hide').innerHTML=focusMode?icon('left')+'Clock':previewID!==null?icon('left')+'Exit':icon('hide')+'Hide controls';
 $('save').innerHTML=focusMode?icon('more')+'Options':previewID!==null?icon('hide')+'Hide controls':icon('save')+'Save';
 $('save').setAttribute('aria-label',focusMode?'Focus options':previewID!==null?'Hide controls':'Save as screen');
 const state=timer.state;
 let shortcut=$('focus');shortcut.className=state==='idle'?'':'paused';
 shortcut.innerHTML=state==='idle'?icon('focus')+'Focus':'<span>Focus</span><small>'+(state==='paused'?'Paused · '+timerString():state==='done'?'Complete':timerString()+' left')+'</small>';
 $('run').innerHTML=icon(state==='running'?'pause':'play')+({paused:'Resume Focus',idle:'Start Focus',running:'Pause Focus',done:'Next round'})[state];
}
function refresh(){actions();draw()}
function reveal(v,remember=true){visible=v;if(remember&&!focusMode&&previewID===null)keep();actions();line()}
function toggle(){say('');if(current){close();return}reveal(!visible)}
function focusEnter(){say('');
 reentry=visible;focusMode=true;visible=true;refresh()
}
function focusExit(){focusMode=false;visible=reentry;refresh()}
ev('focus',focusEnter);
ev('run',()=>{
 if(timer.state==='running'){timer.left=secLeft();timer.state='paused'}
 else{
  if(timer.state==='done'){timer.left=1500;timer.round=1+timer.round%4}
  timer.state='running';timer.end=Date.now()+timer.left*1000
 }
 refresh()
});
ev('hide',()=>{if(focusMode)focusExit();else if(previewID!==null)exitPreview();else reveal(false)});
ev('save',()=>{if(focusMode)show('timer');else if(previewID!==null)reveal(false,false);else saveSheet()});
for(let [id,n] of Object.entries({custom:'custom',screens:'screens',widgets:'widgets',connections:'connections',light:'light'}))ev(id,()=>show(n));
ev('tabClock',()=>{if(previewID!==null)exitPreview();else reveal(false)});
function shift(){
 let size=0;
 if(['custom','extra','light','timing','save','widgets','screens','connections','discard','timer'].includes(current)){
  const b=$('sheet').getBoundingClientRect();
  size=innerWidth>innerHeight?b.width:Math.max(0,b.height);
 }
 $('app').classList.toggle('editing',!!size);
 $('app').style.setProperty('--shift',size+'px')
}
function mini(c,o){
 c.width=478;c.height=221;c.setAttribute('aria-hidden','true');
 faces[o.f](c.getContext('2d'),478,221,now(),o.p[o.f],o.h24)
}
function controls(s){return '<div class="heading">'+s+'</div>'}
function row(id,name,desc='',sym='next'){
 return '<button class="entry" id="'+id+'"><span>'+name+'</span><span class="flex">'+desc+(sym?icon(sym):'')+'</span></button>'
}
function box(id,text,checked){return '<label class="entry" for="'+id+'">'+text+'<input type="checkbox" id="'+id+'" '+(checked?'checked':'')+'></label>'}
function discard(){edit=null;activeID=null;rollback=null}
function leave(reset=true){
 if(reset)discard();
 current='';$('sheet').hidden=true;$('inner').replaceChildren();shift();$('tap').focus({preventScroll:true});refresh();
 if(!edit&&previewID===null&&!focusMode)keep()
}
function close(){
 if(current==='extra'){show(historyPanel||'custom');return}
 if(current==='timing'){show('light');return}
 if(current==='discard'){show('save');return}
 if(edit){
  if(current==='save')edit.name=$('name').value;
  if(JSON.stringify(edit)!==rollback){show('discard');return}
 }
 leave()
}
function previewFrom(i){
 if(previewID===null)overlay=JSON.stringify({look,visible,dim});previewID=i;look=structuredClone(library[i]);visible=false;leave(false);
}
function exitPreview(){const saved=JSON.parse(overlay);look=saved.look;visible=saved.visible;previewID=null;overlay='';dimTo(saved.dim);leave()}
function saveSheet(i=null){
 activeID=i;
 if(i===null){
  let name=settingName(look),n=1;while(library.some(x=>x.name===name))name=settingName(look)+' '+(++n);
  edit={...structuredClone(look),name}
 }else edit=structuredClone(library[i]);
 rollback=JSON.stringify(edit);show('save')
}
function commit(){
 const title=$('name').value.trim();if(!title)return;
 edit.name=title;
 if(activeID===null)library.unshift(edit);else library[activeID]=edit;
 const prior=activeID;
 if(prior===previewID&&prior!==null)look=structuredClone(edit);
 const res=keep();discard();if(prior!==null)show('screens');else leave();
 say(title+(res?' saved':' saved for this session'));
}
function selectLook(){
 const o=shown(),f=o.f;
 $('palette').innerHTML=labels[f].map((s,i)=>'<button class="pick" id="pal'+i+'" aria-pressed="'+(i===o.p[f])+'"><canvas></canvas>'+(i===o.p[f]?icon('yes'):'')+s+'</button>').join('');
 for(let i=0;i<4;i++){
  let opts=structuredClone(o);opts.p[f]=i;mini($('pal'+i).firstChild,opts);
  ev('pal'+i,()=>{o.p[f]=i;selectLook();if(!edit)keep();draw()});
 }
 faceNames.forEach((s,i)=>{
  const b=$('look'+i);b.setAttribute('aria-pressed',i===f);b.onclick=()=>{o.f=i;selectLook();if(!edit)keep();draw()}
 });
 if($('extra')){$('extra').hidden=f!==0}
 if($('mini'))mini($('mini'),o);shift();draw();
}
function show(n){
 let prev=current;current=n;say('');
 $('sheet').hidden=false;$('sheet').scrollTop=0;
 const o=shown();
 let title={custom:'Customize',save:activeID===null?'Save screen':'Edit screen',extra:'Above the time',screens:'Screens',light:'Display',timing:'Preview time',connections:'Integrations',widgets:'Widgets',timer:'Focus options',discard:'Discard changes?'}[n];
 let titleHTML='<h1 id="tit">'+title+'</h1>';
 let top=controls(titleHTML+'<button id="done" class="done">Done</button>'),body='';
 if(n==='custom'||n==='save'){
  if(n==='save'){
   top=controls('<button id="cancel">Cancel</button>'+titleHTML+'<button id="commit" class="done">Save</button>');
   body='<div class="previewName"><canvas id="mini"></canvas><input type="text" maxlength="40" autocomplete="off" aria-label="Screen name" id="name" value="'+esc(o.name)+'"></div>'
  }
  if(n==='custom'||activeID!==null)body+='<div class="switches">'+faceNames.map((s,i)=>'<button id="look'+i+'">'+s+'</button>').join('')+'</div><div id="palette"></div>'+row('extra','Above the time',extraNames[o.extra]);
 }
 if(n==='discard'){
  body='<p class="note">The saved screen will stay as it was.</p>'+row('lose','Discard changes','','')+row('stay','Keep editing','','');
  top=controls(titleHTML)
 }
 if(n==='extra'){
  if(prev!=='extra')historyPanel=prev;
  body=extraNames.map((s,i)=>row('pick'+i,s,['','52°F','Review 11:30 AM','Send draft'][i],o.extra===i?'yes':'')).join('')+'<p class="note">Sample data for this preview. Private details only appear when you choose them.</p>'
 }
 if(n==='screens'){
  body=library.length?'<div id="bookmarks">'+library.map((x,i)=>'<div class="saved"><button class="launch" id="launch'+i+'" aria-label="Open '+esc(x.name)+'"><canvas></canvas></button><div class="flex"><button class="name" id="label'+i+'">'+esc(x.name)+'</button><button class="gold" id="modify'+i+'" aria-label="Edit '+esc(x.name)+'">Edit</button></div></div>').join('')+'</div>':'<p class="note">Save the clock you like. Open it here whenever you want to use it.</p>'+row('make','Save this screen');
 }
 if(n==='light'){
  body='<div class="formats"><label for="lum" aria-label="Brightness">'+icon('light')+'</label><input type="range" min="12" max="100" id="lum" aria-label="Brightness" value="'+dim+'"><output id="level">'+dim+'%</output><button id="reset">Reset</button></div>'+box('mil','24-hour time',o.h24)+(o.f===0?box('date','Show date',o.date)+box('sec','Show seconds',o.seconds):'')+row('timing','Preview time',demo===null?'Live':'10:'+z(demo))+'<p class="note">Swipe down on the clock to dim it or up to brighten it. Tap the clock to bring back controls.</p>';
 }
 if(n==='timing'){
  body='<div class="formats"><button id="fixture">10:21</button><input type="range" id="minute" aria-label="Minute" min="0" max="59" value="'+now().getMinutes()+'"><output id="at">10:'+z(now().getMinutes())+'</output><button id="live">Live</button></div><p class="note">Move through one sample hour or return to local time. This control is for the prototype.</p>';
 }
 if(n==='connections'){
  body='<p class="note">Optional sources for the clock. This preview uses examples and requests no permissions.</p>'+row('weather','Weather','52°F')+row('calendar','Calendar','Review 11:30 AM')+row('deskNote','Desk Note','Send draft')+'<p class="note">Choose one detail to try above the time on Crossing. Change it in Customize.</p>'
 }
 if(n==='timer')body=row('restart','Reset this round','25:00','')+row('skip','Skip to next round','','')+'<p class="note">This demo previews the timer controls. Native session lengths and breaks stay in the app.</p>';
 if(n==='widgets'){
  const tile=(c,k,v,mid,end,title,sub)=>'<div class="widget"><div class="tile" style="--tile:'+c+';--print:'+k+'"><div class="flex">'+v+'</div><strong>'+mid+'</strong><i>'+end+'</i></div><div><h2>'+title+'</h2><p class="note">'+sub+'</p></div></div>';
  body='<p class="note">These previews are for iOS StandBy. Add widgets in the system picker. They stay separate from your clock face.</p>'+tile('#174cac','#f2f7ff','Focus'+icon('focus'),timerString(),'Round '+timer.round+' of 4','Pomodoro','See your session and pause or resume it from the widget.')+tile('#f3ca6e','#31210d','Next'+icon('event'),'3 days','Train to Paris','Countdown','Keep an upcoming date in view.')+tile('#dbebfa','#092446','Today'+icon('yes'),'5 / 7','Read a chapter','Habit Check-in','Check off a habit without opening the app.')+tile('#17365e','#e9f6ff','Note'+icon('note'),'<span style="font-size:20px">Send draft</span>','Desk Note','Desk Note','Leave a short reminder on the stand.');
 }
 $('inner').innerHTML=top+body;
 $('inner').querySelectorAll('button').forEach(b=>b.type='button');
 if($('done'))ev('done',()=>{if(n==='extra'||n==='timing')close();else leave()});
 if(n==='save'){ev('cancel',close);ev('commit',commit);$('name').oninput=()=>{edit.name=$('name').value;$('commit').disabled=!edit.name.trim()};mini($('mini'),o)}
 if($('palette')){selectLook();ev('extra',()=>show('extra'))}
 if(n==='discard'){ev('stay',()=>show('save'));ev('lose',()=>leave())}
 if(n==='extra')extraNames.forEach((s,i)=>{ev('pick'+i,()=>{o.extra=i;if(i===0)o.date=true;show('extra')});$('pick'+i).setAttribute('aria-pressed',i===o.extra)});
 if(n==='connections')['weather','calendar','deskNote'].forEach((id,i)=>ev(id,()=>{o.f=0;o.extra=i+1;leave()}));
 if(n==='screens'){
  if(!library.length)ev('make',()=>saveSheet());
  library.forEach((x,i)=>{mini($('launch'+i).firstChild,x);ev('launch'+i,()=>previewFrom(i));ev('label'+i,()=>previewFrom(i));ev('modify'+i,()=>saveSheet(i))})
 }
 if(n==='light'){
  $('lum').oninput=()=>dimTo(+$('lum').value);ev('reset',()=>dimTo(100));
  for(let [id,k] of [['mil','h24'],['sec','seconds'],['date','date']])if($(id))$(id).onchange=()=>{o[k]=$(id).checked;draw()};
  ev('timing',()=>show('timing'))
 }
 if(n==='timing'){
  ev('fixture',()=>{demo=21;leave()});ev('live',()=>{demo=null;leave()});
  $('minute').oninput=()=>{demo=+$('minute').value;$('at').textContent='10:'+z(demo);draw()}
 }
 if(n==='timer'){
  ev('restart',()=>{timer.state='idle';timer.left=1500;leave()});
  ev('skip',()=>{timer.state='idle';timer.left=1500;timer.round=timer.round%4+1;leave()})
 }
 shift();refresh();$('inner').querySelector('button')?.focus({preventScroll:true})
}
function dimTo(value,hud=false){
 dim=Math.round(Math.max(12,Math.min(100,value)));
 $('display').style.filter='brightness('+dim+'%)';
 if($('level')){$('lum').value=dim;$('level').textContent=dim+'%'}
 if(hud){
  clearTimeout(fade);$('clockline').style.visibility='hidden';$('signal').innerHTML=icon('light')+dim+'%';$('signal').hidden=false;
  fade=setTimeout(()=>{$('signal').hidden=true;$('clockline').style.visibility='visible'},740)
 }
}
const tap=$('tap');
tap.onpointerdown=e=>{
 if(!e.isPrimary||e.button||e.clientX<12||e.clientX>innerWidth-12)return;
 drag={id:e.pointerId,x:e.clientX,y:e.clientY,dim,swipe:false};tap.setPointerCapture(e.pointerId)
};
tap.onpointermove=e=>{
 if(!drag||drag.id!==e.pointerId||current)return;
 const dy=drag.y-e.clientY;
 if(Math.abs(dy)>8&&Math.abs(dy)>Math.abs(e.clientX-drag.x)*1.2)drag.swipe=true;
 if(drag.swipe)dimTo(drag.dim+dy/innerHeight*130,true)
};
tap.onpointerup=e=>{
 if(!drag||drag.id!==e.pointerId)return;
 const use=!drag.swipe&&Math.hypot(drag.x-e.clientX,drag.y-e.clientY)<10;drag=null;if(use)toggle()
};
tap.onpointercancel=()=>drag=null;
tap.onclick=e=>{if(e.detail===0)toggle()};
document.addEventListener('keydown',e=>{if(e.key==='Escape')toggle()});
function tick(){
 if(!document.hidden){
  if(timer.state==='running'&&secLeft()===0){timer.state='done';timer.left=0;actions()}
  const sec=secLeft();
  if(lastMinute!==Math.floor(+now()/60000)||(sec!==lastTick&&focusMode))draw();
  else if(shown().seconds&&!focusMode)line();
  if(sec!==lastTick){lastTick=sec;actions()}
 }
 setTimeout(tick,timer.state==='running'?250:shown().seconds?500:1000);
}
window.addEventListener('resize',()=>{shift();draw()});document.addEventListener('visibilitychange',()=>{if(!document.hidden)refresh()});
refresh();document.fonts.ready.then(draw);tick()
