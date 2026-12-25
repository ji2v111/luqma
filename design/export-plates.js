// Renders every dish drawing to App/Assets.xcassets as a 720 px transparent PNG, and the icons as template SVGs.
const{chromium}=require('playwright'),fs=require('fs'),path=require('path'),A=path.join(__dirname,'../App/Assets.xcassets');
const put=(d,f,b,extra={})=>{fs.mkdirSync(d,{recursive:true});fs.writeFileSync(path.join(d,f),b);fs.writeFileSync(path.join(d,'Contents.json'),JSON.stringify({images:[{filename:f,idiom:'universal'}],info:{author:'xcode',version:1},...extra},null,1)+'\n')};
(async()=>{const b=await chromium.launch(),p=await b.newPage();p.on('pageerror',e=>{console.error(e);process.exitCode=1});
await p.setContent('<canvas id=c></canvas>');await p.addScriptTag({path:path.join(__dirname,'plates.js')});
const kinds=[...fs.readFileSync(path.join(__dirname,'plates.js'),'utf8').matchAll(/^([a-z]+)\(\)\{/gm)].map(m=>m[1]);
for(const k of kinds){const u=await p.evaluate(k=>{const c=document.getElementById('c');plate(c,k,240);return c.toDataURL()},k);put(`${A}/dish-${k}.imageset`,`${k}.png`,Buffer.from(u.split(',')[1],'base64'))}
const IC=JSON.parse(fs.readFileSync(path.join(__dirname,'icons.js'),'utf8').slice('const IC='.length));
for(const[n,d]of Object.entries(IC))put(`${A}/icon-${n}.imageset`,`${n}.svg`,`<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 256 256" fill="#000">${d}</svg>`,{properties:{'preserves-vector-representation':true,'template-rendering-intent':'template'}});
if(process.argv[2]){await p.setViewportSize({width:1500,height:760});await p.setContent('<body style="margin:0;background:#fff;display:flex;flex-wrap:wrap">'+kinds.map(k=>`<div style="width:245px;text-align:center"><img width=235 src="data:image/png;base64,${fs.readFileSync(`${A}/dish-${k}.imageset/${k}.png`).toString('base64')}">${k}</div>`).join(''));await p.screenshot({path:process.argv[2],fullPage:true})}
console.log(kinds.length,'dishes',Object.keys(IC).length,'icons');await b.close()})()
