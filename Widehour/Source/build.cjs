const fs=require('fs'), rd=f=>fs.readFileSync(f,'utf8'), b64=f=>fs.readFileSync(f).toString('base64');
let html=rd('layout.html').replace('/* LICENSE */','/* '+rd('OFL.txt')+' */').replace('base64,FONT','base64,'+b64('DMMono_400Regular.ttf')).replace('base64,MARKDATA','base64,'+b64('../Identity/WidehourMark.imageset/WidehourMark@3x.png')).replace('/* RENDERER */',()=>rd('clock.js')).replace('/* INTERACTIONS */',()=>rd('app.js'));
fs.writeFileSync('../Widehour.html',html)
