// Run from this folder with Node 20+ and @napi-rs/canvas after node build.cjs.
// Exercises the packaged script, not CSS layout, operating-system APIs or native iOS.
const fs = require('node:fs'), path = require('node:path'), vm = require('node:vm');
const assert = require('node:assert/strict');
const {createCanvas,Path2D,GlobalFonts} = require('@napi-rs/canvas');
const html = fs.readFileSync(path.resolve(__dirname,'../Widehour.html'),'utf8');
const script = html.match(/<script>([\s\S]*?)<\/script>/)[1];
GlobalFonts.registerFromPath(path.resolve(__dirname,'DMMono_400Regular.ttf'),'DM Mono');
for (const f of ['clock.js','app.js']) {
  assert.ok(script.includes(fs.readFileSync(path.resolve(__dirname,f),'utf8')), 'Rebuild the HTML with node build.cjs');
}
const pad = n=>String(n).padStart(2,'0');
function boot(storage = {}, search = '?demo'){
  let time = new Date(2026,11,18,10,21).getTime();
  class WallDate extends Date {
    constructor(...args){super(...(args.length?args:[time]))}
    static now(){return time}
  }
  const els={},events={};
  const read = k=>els[k] || null;
  class Element {
    constructor(){
      this.attributes={};this.style={setProperty(k,v){this[k]=v}};
      this.offsetWidth=80;this.hidden=false;this.value='';
      this.classList={toggle(){}};
      this.children=[];
    }
    setAttribute(k,v){this.attributes[k]=String(v)}
    getBoundingClientRect(){return {width:lib.innerWidth,height:lib.innerHeight}}
    replaceChildren(){
      for(const node of this.children){
        node.replaceChildren?.();
        if(node.id)delete els[node.id]
      }
      this.children=[];
    }
    get firstChild(){return this.children[0]}
    set innerHTML(value){this.replaceChildren();this.html=value;parse(value,this)}
    get innerHTML(){return this.html}
    focus(){} setPointerCapture(){} querySelector(){return null}
    querySelectorAll(){return []}
  }
  function parse(source,parent){
    const stack=[parent];
    for(const [,end,tag,spec] of source.matchAll(/<(\/?)([A-Za-z0-9]+)([^>]*)>/g)){
      if(end){if(stack.length>1)stack.pop();continue}
      const el=tag==='canvas'?createCanvas(1,1):new Element();
      if(tag==='canvas')Object.assign(el,{attributes:{},setAttribute:Element.prototype.setAttribute});
      const id=spec.match(/\bid="([^"]+)"/)?.[1];
      if(id)els[id]=el;
      el.id=id;
      el.hidden=/\shidden\b/.test(spec);
      el.checked=/\schecked\b/.test(spec);
      el.value=spec.match(/\bvalue="([^"]*)"/)?.[1] || '';
      stack.at(-1).children?.push(el);
      if(!['img','input','br','hr','path'].includes(tag)&&!spec.endsWith('/'))stack.push(el)
    }
  }
  const lib=vm.createContext({
    Path2D,console,Date:WallDate,URLSearchParams,structuredClone,location:{search},
    innerWidth:390,innerHeight:844,devicePixelRatio:1,
    document:{
      getElementById:read,addEventListener(k,v){events[k]=v},hidden:false,
      fonts:{ready:{then(f){f()}}},
      createRange(){return {selectNodeContents(){},getBoundingClientRect(){return {width:140}}}}
    },
    getComputedStyle(){return {left:'18px',fontSize:'14px'}},
    localStorage:{getItem:k=>storage[k],setItem(k,v){storage[k]=v}},
    setTimeout(){},clearTimeout(){},addEventListener(k,v){events[k]=v}
  });
  lib.window=lib;
  parse(html.split('<body>')[1].split('<script>')[0],new Element());
  const evaluate=source=>vm.runInContext(source,lib);
  evaluate(script);
  function click(id){
    const el=read(id);
    assert.ok(el&&!el.hidden&&!el.disabled&&el.onclick,'missing or disabled '+id);
    el.onclick({detail:0})
  }
  function drag(x,a,b){
    const e=y=>({isPrimary:true,button:0,pointerId:4,clientX:x,clientY:y});
    read('tap').onpointerdown(e(a));read('tap').onpointermove(e(b));read('tap').onpointerup(e(b));
  }
  return {lib,evaluate,click,read,drag,storage,events,
    advance(ms){time+=ms;lib.tick()},
    resize(w,h){lib.innerWidth=w;lib.innerHeight=h;events.resize()}
  }
}
const a=boot(),{lib,click,read,drag,evaluate}=a;
const label=()=>read('face').attributes['aria-label'];
assert.match(label(),/Crossing · Cobalt 10:21 AM/);
assert.equal(evaluate('library.length'),0);
assert.equal(read('tray').hidden,false);
for(let i=0;i<1440;i++){
  const d=new Date(2026,11,18,Math.floor(i/60),i%60);
  const t=lib.info(d), u=lib.info(d,true), next=lib.info(new Date(+d+60000));
  assert.equal(t.hour,String(d.getHours()%12||12));
  assert.equal(u.hour,pad(d.getHours()));
  assert.equal(t.ampm,i<720?'AM':'PM');assert.equal(u.ampm,'');
  assert.equal(t.minute,pad(i%60));assert.equal(t.minute,u.minute);
  assert.ok(t.progress>=0&&t.progress<=1);
  assert.ok(Math.abs(Math.abs(next.progress-t.progress)-1/60)<1e-9);
  assert.equal(t.dir!==next.dir,i%60===59);
  assert.equal(t.date!==next.date,i===1439)
}
for(const [hr,m,x] of [[10,0,.115],[10,21,.3845],[10,59,.8721666667],[11,0,.885],[11,1,.8721666667]]){
  const p=lib.info(new Date(2026,11,18,hr,m)).progress;
  assert.ok(Math.abs(.115+.77*p-x)<1e-7)
}
console.log('Passed all 1,440 minute transitions, both time formats and five ferry anchors.');
for(const f of ['crossing','flip','rolling'])for(let pal=0;pal<4;pal++){
  for(const [w,h] of [[320,568],[844,390]])for(const [hr,min] of [[0,0],[1,11],[8,8],[10,59],[11,0],[12,0],[23,59]]){
    const c=createCanvas(w,h);
    lib[f](c.getContext('2d'),w,h,new Date(2026,11,18,hr,min),pal,hr%2===0);
    assert.ok(c.toBuffer('image/png').length>1400)
  }
}
console.log('Rendered 168 nonempty canvas frames across 12 looks, both orientations and seven times.');
click('hide');assert.equal(read('tray').hidden,true);
drag(2,50,800);assert.equal(evaluate('dim'),100);
drag(150,100,810);assert.equal(evaluate('dim'),12);assert.equal(read('tray').hidden,true);
a.resize(844,390);assert.equal(read('face').width,844);
assert.equal(read('display').style.filter,'brightness(12%)');
drag(200,330,15);assert.equal(evaluate('dim'),100);
click('tap');click('light');
read('lum').value=62;read('lum').oninput();assert.equal(read('level').textContent,'62%');
click('reset');assert.equal(read('level').textContent,'100%');
read('date').checked=false;read('date').onchange();assert.equal(read('clockline').innerHTML,'AM');
read('mil').checked=true;read('mil').onchange();assert.ok(!label().includes('AM'));
click('timing');read('minute').value=59;read('minute').oninput();assert.match(label(),/10:59/);
click('live');assert.equal(evaluate('demo'),null);
click('light');click('timing');click('fixture');a.resize(390,844);
click('custom');click('extra');
for(let i of [1,2,3,0]){
  click('pick'+i);assert.equal(evaluate('look.extra'),i);
}
click('done');click('done');
click('connections');click('weather');assert.match(read('clockline').innerHTML,/52°F/);
click('widgets');assert.match(read('inner').innerHTML,/Pomodoro/);click('done');
console.log('Passed gesture direction, edge exclusion, rotation, brightness reset, date, samples and widget previews.');
for(let f=0;f<3;f++) for(let p=0;p<4;p++){
  click('custom');click('look'+f);click('pal'+p);click('done');
  click('save');click('commit');
  assert.equal(evaluate('library.length'),f*4+p+1);
  assert.equal(evaluate('library[0].f'),f);
  assert.equal(evaluate('library[0].p['+f+']'),p)
}
const quick=evaluate('settingName(look)');
assert.equal(quick,'Rolling · Night');
click('screens');click('modify11');click('pal1');click('cancel');
assert.equal(evaluate('current'),'discard');click('stay');click('cancel');click('lose');
assert.equal(evaluate('library[11].p[0]'),0);
click('screens');click('modify11');click('pal2');click('commit');click('done');
assert.equal(evaluate('library[11].p[0]'),2);assert.equal(evaluate('library.length'),12);
click('screens');click('launch11');assert.match(label(),/Crossing · Fog/);
click('tap');click('hide');assert.equal(evaluate('settingName(look)'),quick);
const again=boot(a.storage);
assert.equal(again.evaluate('library.length'),12);assert.equal(again.evaluate('settingName(look)'),quick);
assert.equal(again.evaluate('library[11].p[0]'),2);
console.log('Passed save and reopen, dirty cancellation, editing in place, quick-look restoration and reload.');
click('focus');assert.equal(evaluate('timer.state'),'idle');
click('run');a.advance(14000);click('run');assert.match(label(),/paused 24:46/);
click('hide');assert.match(read('focus').innerHTML,/Paused · 24:46/);
a.advance(61000);click('focus');assert.match(label(),/paused 24:46/);
click('run');a.advance(1000);assert.match(label(),/running 24:45/);
click('hide');a.advance(4000);assert.match(read('focus').innerHTML,/24:41/);
click('focus');a.advance(1481000);assert.match(label(),/done 00:00/);
click('run');assert.equal(evaluate('timer.round'),2);
click('save');click('restart');assert.equal(evaluate('timer.state'),'idle');
click('save');click('skip');assert.equal(evaluate('timer.round'),3);click('hide');
assert.equal(evaluate('settingName(look)'),quick);
console.log('Passed start, exact 24:46 pause, re-entry, explicit resume, elapsed time, completion, reset and skip.');
click('light');read('lum').value=63;read('lum').oninput();click('done');
click('screens');click('launch11');click('tap');
assert.ok(read('custom').hidden&&read('tabs').hidden);
click('light');click('reset');click('done');assert.equal(evaluate('dim'),100);
click('focus');click('save');click('done');click('hide');
assert.equal(evaluate('settingName(look)'),'Crossing · Fog');
click('hide');assert.equal(evaluate('settingName(look)'),quick);
assert.equal(evaluate('dim'),63);assert.equal(read('tray').hidden,false);
click('hide');const hidden=boot(a.storage);
assert.equal(hidden.read('tray').hidden,true);assert.equal(hidden.evaluate('dim'),100);
assert.equal(hidden.evaluate('settingName(look)'),quick);
console.log('Passed nested saved-display exit, dim rollback, hidden controls on relaunch and session-only dimming.');
console.log('Native runtime and browser layout remain separate checks.');
