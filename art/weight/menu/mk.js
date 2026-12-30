const { chromium } = require('playwright'), fs = require('fs'), D = __dirname + '/';
let em = ''; let r = 7; const rnd = () => (r = (r * 16807) % 2147483647) / 2147483647;
for (let i = 0; i < 46; i++) { const x = rnd() * 1920, y = 1080 - rnd() * rnd() * 900, s = 1.5 + rnd() * 3; em += `<i style="left:${x}px;top:${y}px;width:${s}px;height:${s * 1.6}px;opacity:${.25 + rnd() * .6}"></i>` }
const html = `<meta charset=utf8><style>@font-face{font-family:R;src:url(Rubik.ttf);font-weight:300 900}*{margin:0;box-sizing:border-box}
body{width:1920px;height:1080px;overflow:hidden;position:relative;font-family:R;color:#f1e2c8;background:radial-gradient(1200px 520px at 38% 112%,#5a1f0a 0,#2a1009 38%,transparent 72%),radial-gradient(900px 700px at 60% 42%,#221c1a 0,transparent 70%),#0d0b0a}
.a{position:absolute}.disc{left:62px;top:206px;width:536px;height:536px;border-radius:50%;background:#d3240f;filter:url(#rough)}
i{position:absolute;border-radius:50%;background:#ff8a3c;box-shadow:0 0 8px #ff5a1c}
.hero{width:420px;left:120px;top:262px;-webkit-mask:linear-gradient(#000 89%,transparent)}
.cup{width:232px;left:1024px;top:252px;filter:drop-shadow(0 14px 8px #000a) saturate(.82) brightness(.95)}
.c{text-align:center;left:800px;width:680px}.lg{top:62px;font-size:26px;font-weight:600;color:#e0ab72}.nm{top:92px;font-size:74px;font-weight:900;letter-spacing:-1px}
.go{left:880px;top:866px;width:520px;height:120px;background:#d9280f;color:#fff1d8;font-size:58px;font-weight:900;text-align:center;line-height:118px;clip-path:polygon(18px 0,100% 0,100% calc(100% - 18px),calc(100% - 18px) 100%,0 100%,0 18px)}
.rk{left:880px;top:764px;width:520px;display:flex;justify-content:space-between;align-items:baseline;font-size:30px;font-weight:700}.rk b{font-size:24px;font-weight:500;color:#9d9080}
.bar{left:880px;top:816px;width:520px;height:6px;background:#3a302a}.bar u{display:block;height:100%;width:72%;background:#ff4b22}
.nav{left:1612px;top:356px;display:flex;flex-direction:column;gap:20px;font-size:36px;font-weight:600;color:#a99c8b}.nav span{line-height:56px;position:relative}.nav .on{color:#fff1d8}.nav .on:before{content:"";position:absolute;left:-34px;top:12px;width:8px;height:34px;background:#d9280f}
.vig{inset:0;background:linear-gradient(90deg,transparent 78%,#0b0a09cc 90%)}</style>
<svg width=0 height=0 class=a><filter id=rough x=-5% y=-5% width=110% height=110%><feTurbulence baseFrequency=.9 numOctaves=2 seed=4 /><feColorMatrix values="0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 -9 6.3" result=m /><feComposite in=SourceGraphic in2=m operator=in result=a /><feTurbulence baseFrequency=.03 numOctaves=3 seed=8 result=w /><feDisplacementMap in=a in2=w scale=9 /></filter></svg>
<div class="a disc"></div>${em}<img class=a src=full.png style="left:0;top:0"><img class="a hero" src=geroy.webp><img class="a cup" src=cup-02-dok.webp><div class="a vig"></div>
<img class=a src=wordmark.webp style="width:400px;left:130px;top:64px">
<div class="a c lg">Портовая лига</div><div class="a c nm">Котельная</div>
<div class="a rk"><span>Литейщик</span><b>288 / 400</b></div><div class="a bar"><u></u></div><div class="a go">В БОЙ</div>
<div class="a nav"><span>Режимы</span><span>Доспехи</span><span>Лестница</span><span>Настройки</span></div>`;
(async () => { fs.writeFileSync(D + 'm.html', html); const b = await chromium.launch(); const p = await b.newPage({ viewport: { width: 1920, height: 1080 } }); await p.goto('file://' + D + 'm.html'); await p.waitForTimeout(700); await p.screenshot({ path: D + 'menu.png' }); await b.close() })();
