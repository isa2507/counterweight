// node tools/browser.cjs папка [сессия в localStorage] : игра из build/weight как у игрока: меню, бой, телефон. Сначала python3 -m http.server 8932 -d build/weight
const {chromium,devices}=require('playwright');const out=process.argv[2];(async()=>{
const b=await chromium.launch({args:['--use-gl=swiftshader','--enable-unsafe-swiftshader']});
const c=await b.newContext({viewport:{width:1280,height:720}});if(process.argv[3])await c.addInitScript(t=>localStorage.setItem('ladder',t),process.argv[3]);
const p=await c.newPage(),log=[];let got=0,menu=0;
p.on('console',m=>{const t=m.text();if(/ERROR|rror:/.test(t))log.push(t.slice(0,200))});p.on('pageerror',e=>log.push('PAGE '+e));
p.on('response',async r=>{got+=+(r.headers()['content-length']||0);if(r.status()>=400)log.push(r.status()+' '+r.url())});
await p.route(/rich\/(hero|tint)_/,async r=>{await new Promise(k=>setTimeout(k,1500));r.continue()});      // медленная связь
await p.goto('http://127.0.0.1:8932/index.html');
await p.waitForFunction(()=>!document.getElementById('load'),null,{timeout:60000});menu=got;
const left=await p.evaluate(()=>window.cwLeft);await p.waitForTimeout(2500);await p.screenshot({path:out+'/1_menu.png'});
await p.mouse.click(900,660);await p.waitForTimeout(1500);await p.screenshot({path:out+'/2_wait.png'});
await p.waitForFunction(()=>window.cwLeft===0,null,{timeout:60000});await p.waitForTimeout(4000);await p.keyboard.press('Space');await p.waitForTimeout(5000);await p.screenshot({path:out+'/3_fight.png'});
console.log('до меню МБ',(menu/1e6).toFixed(1),'не докачано',left,'всего МБ',(got/1e6).toFixed(1));console.log([...new Set(log)].slice(0,10).join('\n')||'ошибок нет');
const m=await(await b.newContext({...devices['Pixel 7']})).newPage();await m.goto('http://127.0.0.1:8932/index.html');await m.waitForTimeout(2500);await m.screenshot({path:out+'/4_phone.png'});
await b.close()})()
