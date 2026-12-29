// Рисует всю картинку «Противовеса» тем же canvas-кодом, что и схемы: пол и один атлас.
// node art/weight/bake.js  ->  assets/weight/floor.webp, atlas.webp
const { chromium } = require('playwright'), fs = require('fs'), path = require('path');
const out = path.join(__dirname, '../../assets/weight/');
const draw = () => {
const TAU = Math.PI * 2, { sin, cos, PI, max, min, abs, floor } = Math;
let seed = 7; const rnd = () => (seed = (seed * 16807) % 2147483647) / 2147483647, rr = (a, b) => a + (b - a) * rnd();
const mk = (w, h) => { const c = document.createElement('canvas'); c.width = w; c.height = h; return c };
let g;
const ell = (x, y, a, b, f, r = 0) => { g.fillStyle = f; g.beginPath(); g.ellipse(x, y, a, b, r, 0, TAU); g.fill() };
const disc = (x, y, r, f) => ell(x, y, r, r, f);
const poly = (p, f) => { g.fillStyle = f; g.beginPath(); p.forEach((q, i) => i ? g.lineTo(...q) : g.moveTo(...q)); g.closePath(); g.fill() };
const lin = (x0, y0, x1, y1, ...s) => { const q = g.createLinearGradient(x0, y0, x1, y1); s.forEach((c, i) => q.addColorStop(i / (s.length - 1), c)); return q };
const rad = (x, y, r, ...s) => { const q = g.createRadialGradient(x, y, 0, x, y, r); s.forEach(([t, c]) => q.addColorStop(t, c)); return q };
const line = (p, c, w) => { g.strokeStyle = c; g.lineWidth = w; g.beginPath(); p.forEach((q, i) => i ? g.lineTo(...q) : g.moveTo(...q)); g.stroke() };
const arc = (x, y, r, a, b, c, w) => { g.strokeStyle = c; g.lineWidth = w; g.beginPath(); g.arc(x, y, r, a, b); g.stroke() };
const rivet = (x, y, r) => { disc(x + r * .35, y + r * .45, r, '#0d0b0d99'); disc(x, y, r, '#5a5156'); disc(x - r * .28, y - r * .3, r * .45, '#8d8286') };

// ---------- пол 15x9: литейная и котельная ----------
const P = 128, hall = steam => { seed = 7; const F = mk(15 * P, 9 * P); g = F.getContext('2d'); g.scale(P, P); g.lineCap = 'round'; g.lineJoin = 'round';
g.fillStyle = steam ? '#12191b' : '#1b181b'; g.fillRect(0, 0, 15, 9);
for (let y = 0; y < 9; y++) for (let x = 0; x < 15; x++) {
	const k = rr(-1, 1), odd = (x + y) % 2, base = steam ? (odd ? [43, 56, 60] : [37, 49, 53]) : (odd ? [62, 56, 61] : [56, 50, 55]), c = base.map(v => floor(v + k * 2.4));
	g.save(); g.translate(x, y);
	g.fillStyle = lin(0, 0, 1, 1, `rgb(${c.map(v => v + 4)})`, `rgb(${c})`, `rgb(${c.map(v => v - 5)})`); g.beginPath(); g.roundRect(.025, .025, .95, .95, .05); g.fill();
	g.beginPath(); g.roundRect(.025, .025, .95, .95, .05); g.clip();
	line([[.04, .97], [.04, .04], [.97, .04]], '#ffffff12', .022); line([[.04, .965], [.965, .965], [.965, .04]], '#00000038', .03);
	for (let i = 0; i < 16; i++) { const a = rr(0, 1), b = rr(0, 1), l = rr(.05, .3), t = rr(-.5, .5); line([[a, b], [a + l * cos(t), b + l * sin(t)]], rnd() < .5 ? '#ffffff0a' : '#00000018', rr(.004, .012)) }
	if (steam) for (let i = 0; i < 9; i++) for (let j = 0; j < 9; j++) if ((i + j) % 2) { const a = .14 + i * .09, b = .14 + j * .09, t = i % 2 ? .022 : -.022; line([[a - .022, b - t], [a + .022, b + t]], '#ffffff0b', .012); line([[a - .02, b - t + .01], [a + .024, b + t + .01]], '#0000002b', .008) } // рифлёный лист
	if (rnd() < .3) { const a = rr(.2, .8), b = rr(.2, .8), r = rr(.25, .5); disc(a, b, r, rad(a, b, r, [0, '#0f0c0e3a'], [1, '#0f0c0e00'])) }
	if (rnd() < .12) { const a = rr(.2, .7), b = rr(.2, .7); let p = [[a, b]]; for (let i = 0; i < 5; i++) p.push([p[i][0] + rr(-.16, .2), p[i][1] + rr(-.14, .18)]); line(p, '#120f1199', .016); line(p.map(q => [q[0] + .012, q[1] + .014]), '#ffffff10', .01) }
	for (const [a, b] of [[.12, .12], [.88, .12], [.12, .88], [.88, .88]]) rivet(a, b, .032);
	g.restore();
}
if (!steam) {
// литейный знак в середине: кольцо, на котором держится вся механика
g.save(); g.translate(7.5, 4.5);
for (const [r, w] of [[1.38, .1], [1.12, .03]]) { arc(0, .012, r, 0, TAU, '#ffffff14', w); arc(0, 0, r, 0, TAU, '#19151899', w * .8) }
for (let i = 0; i < 24; i++) { const a = i * TAU / 24; line([[1.17 * cos(a), 1.17 * sin(a)], [(i % 6 ? 1.25 : 1.31) * cos(a), (i % 6 ? 1.25 : 1.31) * sin(a)]], '#17131688', i % 6 ? .025 : .06) }
disc(0, 0, .3, '#1a161988'); arc(0, 0, .3, 0, TAU, '#ffffff12', .02); arc(0, 0, .72, -.5, 2.1, '#19151888', .05); disc(.72 * cos(2.1), .72 * sin(2.1), .11, '#191518aa'); g.restore();
// желоба, где тлеет жар
for (const x of [2.5, 12.5]) for (const y of [3, 6]) { g.save(); g.translate(x, y); g.fillStyle = '#141013'; g.beginPath(); g.roundRect(-.36, -.09, .72, .18, .05); g.fill();
	for (let i = 0; i < 6; i++) { g.fillStyle = '#c04a22'; g.globalAlpha = .55; g.beginPath(); g.roundRect(-.31 + i * .107, -.055, .06, .11, .02); g.fill(); g.globalAlpha = 1 } ell(0, 0, .75, .4, rad(0, 0, .75, [0, '#ff7a3a22'], [1, '#ff7a3a00'])); g.restore() }
} else {
	// трубы под полом сходятся к главному манометру
	const pipe = (p, w) => { line(p, '#0b1012', w + .05); line(p, '#4e4434', w); line(p.map(q => [q[0] - .02, q[1] - .02]), '#9a835c55', w * .28) };
	for (const [sx, sy] of [[1, 1], [-1, 1], [1, -1], [-1, -1]]) { const q = (x, y) => [7.5 + sx * x, 4.5 + sy * y]; g.globalAlpha = .75;
		pipe([q(1.3, .5), q(3, .5), q(3, 2.5), q(5, 2.5), q(5, 4)], .13); pipe([q(.5, 1.3), q(.5, 3.5), q(2, 3.5)], .1);
		for (const [x, y] of [[3, .5], [3, 2.5], [5, 2.5], [.5, 3.5]]) { const [a, b] = q(x, y); disc(a, b, .13, '#0b1012'); disc(a, b, .1, '#5c5140'); disc(a - .02, b - .03, .04, '#a8916a88') } g.globalAlpha = 1 }
	g.save(); g.translate(7.5, 4.5); disc(0, .02, 1.36, '#00000055'); disc(0, 0, 1.32, '#0c1214'); disc(0, 0, 1.24, lin(-1, -1, 1, 1, '#54503f', '#2f2f29', '#1c2020')); disc(0, 0, 1.08, '#10181a'); disc(0, 0, 1.04, lin(-1, -1, 1, 1, '#24343a', '#1a272b'));
	for (let i = 0; i < 12; i++) rivet(1.16 * cos(i * TAU / 12), 1.16 * sin(i * TAU / 12), .035);
	for (let i = 0; i <= 24; i++) { const a = PI * .75 + i * PI * 1.5 / 24; line([[(i % 6 ? .86 : .78) * cos(a), (i % 6 ? .86 : .78) * sin(a)], [.95 * cos(a), .95 * sin(a)]], '#a9c4c855', i % 6 ? .018 : .04) }
	arc(0, 0, .68, PI * .75, PI * 1.72, '#a9c4c822', .05); line([[-.12, .1], [.5, -.42]], '#0a0f10', .08); line([[-.12, .1], [.5, -.42]], '#8fa3a688', .04); disc(0, 0, .13, '#0a0f10'); disc(0, 0, .1, '#5c5140'); g.restore();
}
return F };
const F = hall(false), F2 = hall(true);

// ---------- атлас: клетки 320 px, 200 px на клетку поля ----------
const C = 320, A = mk(C * 7, C * 6), at = (i, f) => { const G = mk(C, C); g = G.getContext('2d'); g.translate(C / 2, C / 2); g.scale(200, 200); g.lineCap = 'round'; g.lineJoin = 'round'; f(); A.getContext('2d').drawImage(G, (i % 7) * C, floor(i / 7) * C) };
const steel = (x, y, r) => rad(x - r * .35, y - r * .4, r * 1.6, [0, '#a39ca6'], [.35, '#77707a'], [.8, '#3f3a42'], [1, '#2a262c']);
// бойцы смотрят вправо
at(0, () => { g.filter = 'blur(10px)'; ell(.02, .02, .42, .46, '#080608c0'); g.filter = 'none' });
at(1, () => { // плечи и спина
	ell(-.1, 0, .21, .3, '#1c191d'); ell(-.12, 0, .17, .26, lin(-.3, 0, .1, 0, '#2d292f', '#4b454d'));
	for (const s of [-1, 1]) { g.save(); g.scale(1, s);
		ell(-.01, .33, .245, .185, '#171418', .12); ell(-.015, .33, .222, .163, steel(-.02, .28, .22), .12);
		g.save(); g.beginPath(); g.ellipse(-.015, .33, .222, .163, .12, 0, TAU); g.clip();
		arc(-.3, .33, .26, -1, 1, '#17141899', .022); arc(-.3, .33, .37, -1, 1, '#17141899', .022); arc(-.285, .33, .37, -1, 1, '#c9c1ca44', .012); g.restore();
		arc(-.015, .33, .19, 3.5, 5.2, '#d8d0d855', .02); rivet(.1, .36, .022); rivet(-.12, .4, .02); g.restore() }
	arc(-.12, 0, .2, 2.2, 4.1, '#8b838d66', .02) });
at(2, () => { // перчатка
	ell(-.03, 0, .13, .105, '#171418'); ell(-.035, 0, .112, .088, steel(-.05, -.02, .1)); disc(.055, 0, .092, '#171418'); disc(.05, 0, .078, steel(.04, -.02, .08));
	for (const y of [-.045, -.015, .015, .045]) line([[.075, y], [.115, y * 1.1]], '#171418cc', .012); line([[-.06, -.08], [-.06, .08]], '#171418aa', .016); arc(.05, 0, .06, 3.5, 5, '#e6dee655', .014) });
const helm = f => () => { disc(0, 0, .215, '#141115'); f(); arc(-.01, -.01, .165, 3.4, 4.9, '#f2eaf055', .02) };
at(3, helm(() => { // рога
	for (const s of [-1, 1]) { g.save(); g.scale(1, s); poly([[-.06, .15], [.06, .17], [.2, .3], [.29, .27], [.3, .3], [.19, .37], [.03, .31], [-.1, .2]], '#141115'); poly([[-.04, .165], [.06, .185], [.19, .325], [.27, .295], [.18, .35], [.04, .29], [-.07, .2]], '#c9baa5'); line([[.0, .2], [.12, .3]], '#7c6f5f', .014); g.restore() }
	disc(0, 0, .19, steel(0, 0, .19)); line([[-.18, 0], [.1, 0]], '#1a171bbb', .035); line([[-.18, -.012], [.08, -.012]], '#d9d0d955', .012) }));
at(4, helm(() => { // решётка
	disc(0, 0, .19, steel(0, 0, .19)); g.save(); g.beginPath(); g.arc(0, 0, .19, 0, TAU); g.clip(); for (const y of [-.12, -.06, 0, .06, .12]) { line([[-.2, y], [.2, y]], '#1a171bcc', .02); line([[-.2, y - .014], [.2, y - .014]], '#d9d0d933', .008) } g.restore(); arc(0, 0, .19, 0, TAU, '#2b272d', .02) }));
at(5, helm(() => { // колокол
	disc(0, 0, .235, '#141115'); disc(0, 0, .215, steel(0, 0, .215)); arc(0, 0, .15, 0, TAU, '#1a171baa', .02); disc(0, 0, .13, steel(0, 0, .14)); disc(-.01, 0, .045, '#2b272d'); disc(-.016, -.006, .03, '#a9a1ab'); for (let i = 0; i < 8; i++) rivet(.183 * cos(i * TAU / 8 + .4), .183 * sin(i * TAU / 8 + .4), .013) }));
at(6, helm(() => { // клин
	poly([[.32, 0], [.05, .2], [-.18, .15], [-.26, 0], [-.18, -.15], [.05, -.2]], '#141115'); poly([[.285, 0], [.04, .175], [-.165, .128], [-.235, 0]], '#4a444d'); poly([[.285, 0], [.04, -.175], [-.165, -.128], [-.235, 0]], '#8f8892'); line([[-.23, 0], [.28, 0]], '#d9d0d9aa', .014) }));
at(7, () => { g.filter = 'blur(3px)'; g.fillStyle = '#ffffff99'; g.beginPath(); g.roundRect(.075, -.125, .075, .25, .03); g.fill(); g.filter = 'none'; g.fillStyle = '#fff'; g.beginPath(); g.roundRect(.09, -.11, .045, .22, .02); g.fill() }); // прорезь
at(8, () => { const a = .42; arc(0, 0, .56, -a, a, '#0c0a0ccc', .125); arc(0, 0, .56, -a, a, '#c8c8c8', .09); arc(0, 0, .583, -a, a, '#ffffff', .03) }); // пластина
at(9, () => { const a = .42; g.setLineDash([.05, .13]); arc(0, 0, .56, -a, a, '#8a7d80aa', .035); g.setLineDash([]) }); // её место
at(10, () => { disc(0, 0, .32, '#0f0c0e'); disc(0, 0, .3, rad(-.1, -.12, .5, [0, '#6f666d'], [.45, '#3a343a'], [1, '#1b171b'])); arc(0, 0, .2, .2, 1.4, '#15111488', .03); arc(0, 0, .2, 2.4, 3.6, '#15111488', .03); arc(0, 0, .2, 4.4, 5.6, '#15111488', .03); ell(-.1, -.12, .075, .05, '#cfc5cc99', -.7); for (let i = 0; i < 9; i++) disc(rr(-.2, .2), rr(-.2, .2), rr(.006, .016), '#0f0c0e77') }); // ядро
at(11, () => { // трещины накала, белым
	seed = 41; const crack = w => { seed = 41; for (let i = 0; i < 7; i++) { let a = i * TAU / 7 + rr(-.3, .3), p = [[0, 0]], x = 0, y = 0; for (let k = 0; k < 4; k++) { a += rr(-.7, .7); x += .068 * cos(a); y += .068 * sin(a); p.push([x, y]) } line(p, g.strokeStyle0, w * rr(.7, 1.2)) } };
	g.save(); g.beginPath(); g.arc(0, 0, .295, 0, TAU); g.clip(); g.filter = 'blur(6px)'; g.strokeStyle0 = '#ffffffaa'; crack(.075); g.filter = 'none'; g.strokeStyle0 = '#fff'; crack(.03); disc(0, 0, .3, rad(0, 0, .3, [0, '#ffffff66'], [.6, '#ffffff22'], [1, '#ffffff00'])); g.restore() });
at(12, () => { arc(0, 0, .335, 0, TAU, '#ffffff', .055) }); // обод
at(13, () => { disc(0, 0, .79, rad(0, 0, .79, [0, '#ffffffff'], [.18, '#ffffffa0'], [.45, '#ffffff3a'], [.75, '#ffffff0c'], [1, '#ffffff00'])) }); // свет
at(14, () => { g.filter = 'blur(2px)'; poly([[-.75, 0], [.45, -.05], [.6, 0], [.45, .05]], '#fff'); g.filter = 'none' }); // искра
at(15, () => { arc(0, 0, .7, 0, TAU, '#ffffff', .05); arc(0, 0, .66, 0, TAU, '#ffffff55', .05) }); // кольцо
at(16, () => { seed = 5; for (let i = 0; i < 16; i++) { const a = rr(0, TAU), d = rr(0, .36), r = rr(.2, .38); const x = d * cos(a), y = d * sin(a); disc(x, y, r, rad(x, y, r, [0, '#ffffff38'], [1, '#ffffff00'])) } }); // дым
at(17, () => { poly([[-.3, -.1], [.1, -.22], [.34, .02], [.05, .2], [-.24, .12]], '#0f0c0e'); poly([[-.26, -.08], [.1, -.18], [.29, .02], [.05, .16], [-.21, .1]], '#cfcfcf'); line([[-.24, -.07], [.1, -.165]], '#ffffff', .03) }); // осколок
at(18, () => { seed = 23; for (let i = 0; i < 9; i++) { let a = i * TAU / 9 + rr(-.3, .3), p = [[.05 * cos(a), .05 * sin(a)]], n = 3 + floor(rr(0, 4)); for (let k = 0; k < n; k++) { a += rr(-.6, .6); const q = p[p.length - 1]; p.push([q[0] + .13 * cos(a), q[1] + .13 * sin(a)]) } line(p.map(q => [q[0] + .012, q[1] + .014]), '#ffffff22', .014); line(p, '#0a0809', .026 - i * .001) } disc(0, 0, .16, rad(0, 0, .16, [0, '#0a0809cc'], [1, '#0a080900'])) }); // трещина в полу
const medal = (c, d, f) => () => { disc(.03, .05, .4, '#0a080988'); disc(0, 0, .39, '#141115'); disc(0, 0, .37, lin(-.3, -.3, .3, .3, '#8a8088', '#4a434a', '#2e292e')); disc(0, 0, .29, '#1b171b'); disc(0, 0, .275, lin(0, -.27, 0, .27, d, '#1b171b')); arc(0, 0, .335, 3.3, 5.2, '#f2eaf066', .02); g.strokeStyle = c; g.fillStyle = c; g.lineWidth = .06; f(c); };
at(19, medal('#8fe0d0', '#2c5a52', c => { for (const x of [-.13, 0, .13]) line([[x - .05, -.12], [x + .06, 0], [x - .05, .12]], c, .055) })); // ход
at(20, medal('#ff9a4d', '#7a2f16', c => { g.beginPath(); g.moveTo(0, -.21); g.bezierCurveTo(.03, -.08, .17, -.04, .155, .08); g.bezierCurveTo(.145, .19, .06, .2, 0, .2); g.bezierCurveTo(-.08, .2, -.16, .16, -.155, .05); g.bezierCurveTo(-.15, -.03, -.09, -.05, -.08, -.12); g.bezierCurveTo(-.04, -.09, -.02, -.13, 0, -.21); g.fill(); ell(0, .11, .055, .075, '#ffe3b0') })); // жар
at(21, medal('#efe6d8', '#5b5348', c => { poly([[-.17, -.15], [0, -.2], [.17, -.15], [.15, .06], [0, .2], [-.15, .06]], c); line([[0, -.1], [0, .09]], '#3a332d', .05); line([[-.09, 0], [.09, 0]], '#3a332d', .05) })); // пластина
at(22, () => { arc(0, .01, .5, 0, TAU, '#ffffff1c', .06); arc(0, 0, .5, 0, TAU, '#121012cc', .05); for (let i = 0; i < 8; i++) { const a = i * TAU / 8 + TAU / 16; rivet(.5 * cos(a), .5 * sin(a), .025) } disc(0, 0, .43, '#12101266') }); // гнездо
at(23, () => { // плита пресса, тянется клеткой
	g.fillStyle = '#262125'; g.fillRect(-.8, -.8, 1.6, 1.6); for (let i = -4; i < 5; i++) { g.fillStyle = i % 2 ? '#2f2a2e' : '#231f22'; g.fillRect(-.8, i * .2 - .1, 1.6, .2); line([[-.8, i * .2 - .1], [.8, i * .2 - .1]], '#ffffff0d', .01) } });
at(24, () => { g.filter = 'blur(5px)'; disc(0, 0, .3, '#ffffffcc'); disc(0, 0, .2, '#fff'); g.filter = 'none' }); // пламя
at(25, () => { for (let i = 0; i < 3; i++) line([[-.2 + i * .2, -.2], [0 + i * .2, 0], [-.2 + i * .2, .2]], '#ffffff', .07) }); // стрелки
at(26, () => { g.fillStyle = '#fff'; g.fillRect(-.8, -.8, 1.6, 1.6) }); // сплошной
// тень любого блока: вправо вниз
at(27, () => { g.filter = 'blur(4px)'; poly([[-.42, .42], [.42, -.42], [.72, -.1], [.72, .72], [-.1, .72]], '#080608a8'); g.filter = 'none' });
const box = (e, f, r = .06) => { g.fillStyle = f; g.beginPath(); g.roundRect(-e, -e, e * 2, e * 2, r); g.fill() };
at(28, () => { // колонна: чугунная тумба
	box(.49, '#151215'); box(.47, lin(-.4, -.4, .4, .4, '#7d7374', '#4c4447', '#332d30')); box(.37, '#28232699'); box(.35, lin(-.34, -.34, .34, .34, '#a69a94', '#80746f', '#5a5152'));
	line([[-.34, .31], [-.34, -.34], [.31, -.34]], '#d6c9bf99', .022); line([[-.31, .34], [.34, .34], [.34, -.31]], '#00000066', .028);
	disc(0, 0, .21, '#2c272a'); arc(0, 0, .21, PI, PI * 1.5, '#00000088', .03); arc(0, 0, .21, 0, PI * .5, '#cbbdb466', .025); disc(0, 0, .115, lin(-.1, -.1, .1, .1, '#a0938e', '#4b4445'));
	for (const a of [-.28, .28]) for (const b of [-.28, .28]) rivet(a, b, .036);
	seed = 11; for (let i = 0; i < 6; i++) line([[rr(-.3, .3), rr(-.3, .3)], [rr(-.3, .3), rr(-.3, .3)]], '#0000001f', .012) });
const crate = (k, tone, mark) => () => { // ящик: морёный дуб в кованой раме
	seed = k; box(.475, '#120d0c', .05); box(.45, lin(-.45, -.45, .45, .45, ...tone), .035);
	for (let i = 0; i < 5; i++) { const y = -.45 + i * .18; g.save(); g.beginPath(); g.rect(-.44, y + .008, .88, .164); g.clip(); g.fillStyle = `rgba(${rnd() < .5 ? '255,220,180' : '20,8,4'},${rr(.03, .13)})`; g.fillRect(-.44, y, .88, .18);
		for (let n = 0; n < 7; n++) { const a = y + rr(.02, .16); g.strokeStyle = rnd() < .6 ? '#1c0f0a55' : '#ffd9ae1f'; g.lineWidth = rr(.004, .011); g.beginPath(); g.moveTo(-.44, a); g.bezierCurveTo(-.15, a + rr(-.03, .03), .15, a + rr(-.03, .03), .44, a + rr(-.01, .01)); g.stroke() } g.restore();
		if (i) { line([[-.44, y], [.44, y]], '#140b08', .018); line([[-.44, y + .013], [.44, y + .013]], '#ffdcb022', .008) } }
	const iron = lin(-.45, -.45, .45, .45, '#7f767a', '#565055', '#353034'); // рама
	g.strokeStyle = '#120f11'; g.lineWidth = .118; g.strokeRect(-.402, -.402, .804, .804); g.strokeStyle = iron; g.lineWidth = .088; g.strokeRect(-.402, -.402, .804, .804);
	line([[-.44, .43], [-.44, -.44], [.43, -.44]], '#cfc5c988', .014); line([[-.355, .35], [.355, .35], [.355, -.35]], '#cfc5c933', .01); line([[-.43, .443], [.443, .443], [.443, -.43]], '#00000077', .018);
	mark(); for (const a of [-.4, .4]) for (const b of [-.4, .4]) rivet(a, b, .034) };
const band = (x0, y0, x1, y1) => { line([[x0, y0], [x1, y1]], '#120f11', .125); line([[x0, y0], [x1, y1]], '#5d565b', .092); const n = Math.hypot(x1 - x0, y1 - y0), a = (y1 - y0) / n * .036, b = -(x1 - x0) / n * .036; line([[x0 + a, y0 + b], [x1 + a, y1 + b]], '#b9afb466', .012) };
at(29, crate(31, ['#a06a42', '#7f4f30', '#5c3622'], () => { g.lineCap = 'butt'; band(-.36, .36, .36, -.36); g.lineCap = 'round'; rivet(0, 0, .036) }));
at(30, crate(57, ['#8f6446', '#704a33', '#4f3223'], () => { g.lineCap = 'butt'; band(0, -.36, 0, .36); band(-.36, 0, .36, 0); g.lineCap = 'round'; disc(0, 0, .1, '#120f11'); disc(0, 0, .08, '#6b6368'); disc(-.015, -.02, .035, '#b9afb4') }));
at(31, () => { // кованый ящик: стальная броня с латунными углами, дерево видно только в прорезях
	seed = 77; box(.475, '#0d0c0e', .05); box(.45, lin(-.45, -.45, .45, .45, '#6b442c', '#4f3221', '#342015'), .035);
	for (let i = 0; i < 5; i++) line([[-.4, -.36 + i * .18], [.4, -.36 + i * .18]], '#160c08', .02);
	const st = lin(-.45, -.45, .45, .45, '#636a70', '#444a50', '#282c31'), slab = (x, y, w, h) => { g.fillStyle = '#0d0c0e'; g.beginPath(); g.roundRect(x - .018, y - .018, w + .036, h + .036, .02); g.fill(); g.fillStyle = st; g.beginPath(); g.roundRect(x, y, w, h, .015); g.fill(); line([[x + .012, y + h - .02], [x + .012, y + .012], [x + w - .02, y + .012]], '#e6eef233', .012); line([[x + .02, y + h - .01], [x + w - .01, y + h - .01], [x + w - .01, y + .02]], '#00000066', .014) };
	slab(-.44, -.44, .88, .2); slab(-.44, .24, .88, .2); slab(-.44, -.12, .88, .24); slab(-.44, -.44, .17, .88); slab(.27, -.44, .17, .88);
	for (const x of [-1, 1]) for (const y of [-1, 1]) { g.save(); g.scale(x, y); poly([[.45, .45], [.2, .45], [.2, .38], [.38, .2], [.45, .2]], '#0d0c0e'); poly([[.44, .44], [.225, .44], [.225, .392], [.392, .225], [.44, .225]], x + y < 0 ? '#8d7345' : '#6b5531'); g.restore(); rivet(x * .375, y * .375, .034) }
	disc(0, 0, .155, '#0d0c0e'); disc(0, 0, .135, lin(-.12, -.12, .12, .12, '#b0914f', '#7a5e2f', '#4a371b')); disc(0, 0, .082, '#0d0c0e'); disc(0, 0, .066, lin(-.06, -.06, .06, .06, '#7d848b', '#3c4248')); line([[-.03, 0], [.03, 0]], '#0d0c0e', .022);
	for (const x of [-.355, .355]) for (const y of [-.0]) rivet(x, y, .03) });
at(32, () => { // паровой котёл сверху: медный купол, обод с заклёпками, вентиль
	disc(0, 0, .475, '#120d0c'); disc(0, 0, .452, lin(-.4, -.4, .4, .4, '#8b5a3a', '#5f3a27', '#37211a')); for (let i = 0; i < 12; i++) rivet(.405 * cos(i * TAU / 12), .405 * sin(i * TAU / 12), .024);
	disc(0, 0, .345, '#1a100d'); disc(0, 0, .33, rad(-.12, -.15, .56, [0, '#f0b184'], [.3, '#c57a4c'], [.72, '#80472e'], [1, '#4d2a1e'])); arc(0, 0, .25, 0, TAU, '#2a160f77', .014);
	for (let i = 0; i < 4; i++) { const a = i * TAU / 4 + TAU / 8; line([[.12 * cos(a), .12 * sin(a)], [.31 * cos(a), .31 * sin(a)]], '#2a160f66', .016) }
	disc(.02, .03, .165, '#0d080766'); arc(0, 0, .135, 0, TAU, '#1c1214', .062); arc(0, 0, .135, 0, TAU, '#a3322a', .042); arc(0, 0, .143, 3.4, 5, '#f39a85aa', .012); for (let i = 0; i < 3; i++) { const a = i * TAU / 3 + .3; line([[0, 0], [.13 * cos(a), .13 * sin(a)]], '#1c1214', .05); line([[0, 0], [.13 * cos(a), .13 * sin(a)]], '#a3322a', .03) } disc(0, 0, .045, '#1c1214'); disc(-.006, -.006, .03, '#d8a48a');
	arc(-.02, -.02, .29, 3.5, 4.7, '#ffe0c266', .03) });
at(33, () => { seed = 3; g.filter = 'blur(5px)'; const c = w => { seed = 3; for (let i = 0; i < 8; i++) { let a = i * TAU / 8 + rr(-.2, .2), p = [[.16 * cos(a), .16 * sin(a)]]; for (let k = 0; k < 3; k++) { a += rr(-.6, .6); const q = p[p.length - 1]; p.push([q[0] + .095 * cos(a), q[1] + .095 * sin(a)]) } line(p, '#fff', w) } arc(0, 0, .345, 0, TAU, '#fff', w * .6) }; c(.055); g.filter = 'none'; c(.024) }); // котёл раскалён, белым
at(34, medal('#e8c27a', '#5c4417', c => { for (const [x, y] of [[-.13, -.12], [0, 0], [.13, .12]]) { g.save(); g.translate(x, y); g.rotate(PI / 4); g.strokeStyle = c; g.lineWidth = .042; g.beginPath(); g.roundRect(-.105, -.058, .21, .116, .058); g.stroke(); g.restore() } })); // цепь
at(35, medal('#cfd8ff', '#2d3560', c => { poly([[-.17, -.15], [0, -.21], [.17, -.15], [.15, .06], [0, .21], [-.15, .06]], c); poly([[0, -.16], [.125, -.115], [.11, .04], [0, .15]], '#8794d8') })); // щит
const slots = (c, w) => { for (let i = 0; i < 5; i++) line([[-.27, -.26 + i * .13], [.27, -.26 + i * .13]], c, w) };
at(36, () => { // паровая решётка в полу
	box(.47, '#0a0c0d', .07); box(.445, lin(-.45, -.45, .45, .45, '#76705f', '#4b4a42', '#2b2f2f'), .06); box(.36, '#0a0c0d', .05); box(.345, lin(-.3, -.3, .3, .3, '#4c5357', '#343b3f'), .04); slots('#050607', .075); g.lineWidth = 1;
	for (let i = 0; i < 5; i++) line([[-.27, -.295 + i * .13], [.27, -.295 + i * .13]], '#ffffff1f', .01); for (const x of [-.402, .402]) for (const y of [-.402, .402]) rivet(x, y, .03) });
at(37, () => { poly([[-.42, -.07], [.3, -.11], [.44, -.03], [.36, .08], [-.38, .09]], '#120c0a'); poly([[-.39, -.05], [.3, -.085], [.4, -.03], [.33, .055], [-.35, .065]], '#c98d5c'); line([[-.36, -.01], [.34, -.03]], '#6e4327', .012); line([[-.37, -.045], [.3, -.08]], '#ffe0b8aa', .012) }); // щепка
at(38, () => { g.filter = 'blur(7px)'; for (const [w, c] of [[.34, '#ffffff66'], [.2, '#ffffffbb'], [.09, '#ffffff']]) { g.fillStyle = c; g.fillRect(-.8, -w, 1.6, w * 2) } g.filter = 'none' }); // струя, тянется вдоль
at(39, () => { arc(0, 0, .6, 0, TAU, '#ffffff', .045); for (let i = 0; i < 6; i++) { const a = i * TAU / 6; arc(0, 0, .6, a + .12, a + TAU / 6 - .12, '#ffffff', .085) } disc(0, 0, .6, rad(0, 0, .6, [0, '#ffffff00'], [.6, '#ffffff0c'], [1, '#ffffff44'])) }); // купол щита
at(40, () => { // колонна котельной: насос с латунным фланцем
	box(.49, '#0b1012'); box(.47, lin(-.4, -.4, .4, .4, '#76868a', '#465458', '#2a3538'), .08); box(.4, '#1a242799', .06);
	line([[-.44, .4], [-.44, -.44], [.4, -.44]], '#dbe8ea77', .022); line([[-.4, .44], [.44, .44], [.44, -.4]], '#00000066', .028);
	for (const a of [-.37, .37]) for (const b of [-.37, .37]) rivet(a, b, .036); disc(.02, .03, .36, '#00000066'); disc(0, 0, .345, '#0b1012'); disc(0, 0, .325, lin(-.3, -.3, .3, .3, '#c9ab72', '#86693a', '#4d3b20'));
	for (let i = 0; i < 8; i++) { const a = i * TAU / 8 + .2; disc(.262 * cos(a), .262 * sin(a), .036, '#0b1012'); disc(.262 * cos(a), .262 * sin(a), .026, '#9ba6a8') }
	disc(0, 0, .2, '#0b1012'); disc(0, 0, .185, rad(-.07, -.08, .3, [0, '#a4b4b7'], [.6, '#4f5e62'], [1, '#273134'])); arc(0, 0, .12, 0, TAU, '#0b101299', .02); disc(0, 0, .05, '#141c1e'); arc(-.01, -.01, .155, 3.5, 4.8, '#f2fbfb66', .02) });
at(41, () => { g.filter = 'blur(6px)'; slots('#ffffffaa', .09); g.filter = 'none'; slots('#fff', .05) }); // свет в прорезях решётки
return [F.toDataURL('image/webp', .86), A.toDataURL('image/webp', .92), F.toDataURL('image/png'), A.toDataURL('image/png'), F2.toDataURL('image/webp', .86), F2.toDataURL('image/png')];
};
(async () => {
	const b = await chromium.launch(), p = await b.newPage(); p.on('pageerror', e => console.log(e.message));
	const r = (await p.evaluate(draw)).map(s => Buffer.from(s.split(',')[1], 'base64'));
	fs.mkdirSync(out, { recursive: true }); fs.writeFileSync(out + 'floor.webp', r[0]); fs.writeFileSync(out + 'atlas.webp', r[1]); fs.writeFileSync(out + 'floor2.webp', r[4]);
	if (process.argv[2]) { fs.writeFileSync(process.argv[2] + 'floor.png', r[2]); fs.writeFileSync(process.argv[2] + 'atlas.png', r[3]); fs.writeFileSync(process.argv[2] + 'floor2.png', r[5]) }
	console.log('пол', r[0].length >> 10, 'КБ, атлас', r[1].length >> 10, 'КБ'); await b.close();
})();
