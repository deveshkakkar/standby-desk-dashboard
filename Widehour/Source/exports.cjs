const {createCanvas,Path2D,GlobalFonts}=require('@napi-rs/canvas'),vm=require('vm'),fs=require('fs');
GlobalFonts.registerFromPath('DMMono_400Regular.ttf','DM Mono');
const lib={Path2D,console};vm.runInNewContext(fs.readFileSync('clock.js','utf8')+';globalThis.dat={shapes,widths,inks,mechanical,rollPalette,faces,faceNames,labels}',lib);
const {shapes,widths,inks,mechanical,rollPalette,faces,faceNames,labels}=lib.dat;
function frame(f,w,h,t,pal,layer='all',mil=false){
 const c=createCanvas(w,h);faces[f](c.getContext('2d'),w,h,t,pal,mil,layer);return c
}
function save(c,name){fs.writeFileSync(name+'.png',c.toBuffer('image/png'))}
const t=m=>new Date(2026,11,18,10,m);
if(process.argv[2]==='movie'){
 const ff=require('child_process').spawn('ffmpeg',['-loglevel','error','-y','-f','rawvideo','-vcodec','rawvideo','-pix_fmt','rgba','-s','1560x720','-r','4','-i','pipe:0','-an','-vf','fps=24,format=yuv420p','-c:v','libx264','-threads','4','-preset','fast','-crf','15','-movflags','+faststart','../Crossing-One-Hour.mp4'],{stdio:['pipe','inherit','inherit']});
 (async()=>{for(let i=0;i<=60;i++){const c=frame(0,1560,720,t(i),0);let raw=Buffer.from(c.getContext('2d').getImageData(0,0,1560,720).data.buffer);for(let j=0;j<([0,60].includes(i)?5:i===21?7:1);j++)if(!ff.stdin.write(raw))await new Promise(r=>ff.stdin.once('drain',r))}ff.stdin.end()})();return
}
const dir='../';
for(let d of ['Layers','Screens','Source'])fs.mkdirSync(dir+d,{recursive:true});
for(const [width,height,orientation] of [[1960,904,'Landscape'],[904,1960,'Portrait']]){
 for(let f=0;f<3;f++){
  let name=faceNames[f];
  save(frame(f,width,height,t(21),0),dir+'Screens/'+name+'-'+orientation);
 }
 for(const layer of ['sky','ridge','bank'])save(frame(0,width,height,t(21),0,layer),dir+'Layers/Cobalt-'+orientation+'-'+layer);
}
let boat=createCanvas(880,296);lib.ferry(boat.getContext('2d'),440,270,8,1,inks[0]);save(boat,dir+'Layers/Cobalt-Ferry');
fs.writeFileSync(dir+'Source/geometry.json',JSON.stringify({name:'Widehour',units:'100 cap height, 64 nominal width',glyphs:shapes.map((shape,index)=>({digit:index,shape,width:widths[index],left:index==1?3:index==2?1:0})),inks,mechanical,rollPalette,faceNames,labels},null,2));
function board(ratio,name) {
 const w=1560,top=720,sep=10,side=458,bottom=1018,right=w-side-sep,ht=(bottom-sep)/2;
 const c=createCanvas(w*ratio,(top+sep+bottom)*ratio),g=c.getContext('2d');g.scale(ratio,ratio);
 g.fillStyle='#08090b';g.fillRect(0,0,w,top+sep+bottom);
 g.drawImage(frame(0,w,top,t(21),0),0,0);
 g.drawImage(frame(0,side,bottom,t(21),1),0,top+sep);
 g.drawImage(frame(1,right,ht,t(21),0),side+sep,top+sep);
 g.drawImage(frame(2,right,ht,t(21),0),side+sep,top+2*sep+ht);
 save(c,name)
}
board(1,'../Widehour-Collection');
