// Рисует всю картинку «Противовеса» тем же canvas-кодом, что и схемы: пол и один атлас.
// node art/weight/bake.js  ->  assets/weight/floor.webp, floor2.webp, floor3.webp, floor4.webp, floor5.webp, atlas.webp (портреты: faces.py; свои черновики - с папкой в аргументе)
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

// ---------- пол 15x9: литейная, котельная и цех ----------
const P = 128, hall = (steam, brick) => { seed = 7; const F = mk(15 * P, 9 * P); g = F.getContext('2d'); g.scale(P, P); g.lineCap = 'round'; g.lineJoin = 'round';
g.fillStyle = steam ? '#12191b' : '#1b181b'; g.fillRect(0, 0, 15, 9);
if (brick) { // цех: старый кирпич ёлочкой, поперёк цепные пути
	g.fillStyle = '#171010'; g.fillRect(0, 0, 15, 9);
	for (let y = 0; y < 27; y++) for (let x = -1; x < 30; x++) { const k = rr(-1, 1), a = x * .5 + (y % 2) * .25, b = y / 3, c = [63, 44, 40].map((v, i) => floor(v + k * 5 + (i ? 0 : rr(-3, 4))));
		g.fillStyle = `rgb(${c})`; g.beginPath(); g.roundRect(a + .014, b + .014, .472, .305, .02); g.fill(); line([[a + .025, b + .3], [a + .025, b + .025], [a + .47, b + .025]], '#ffffff12', .012); line([[a + .03, b + .312], [a + .478, b + .312]], '#00000040', .016);
		if (rnd() < .16) { const u = a + rr(.1, .4), v = b + rr(.08, .25); disc(u, v, rr(.015, .04), '#120b0b66') } }
	for (let i = 0; i < 26; i++) { const a = rr(0, 15), b = rr(0, 9), q = rr(.4, 1); disc(a, b, q, rad(a, b, q, [0, '#0d08083d'], [1, '#0d080800'])) }
	for (const y of [2.5, 6.5]) { line([[0, y - .13], [15, y - .13]], '#0f0a0b', .05); line([[0, y + .13], [15, y + .13]], '#0f0a0b', .05); line([[0, y - .14], [15, y - .14]], '#7a6c6a55', .018); line([[0, y + .12], [15, y + .12]], '#7a6c6a55', .018); for (let x = .2; x < 15; x += .5) line([[x, y - .2], [x, y + .2]], '#1b1213aa', .06) }
	g.save(); g.translate(7.5, 4.5); disc(0, .02, 1.36, '#00000055'); disc(0, 0, 1.3, '#120c0d'); disc(0, 0, 1.22, lin(-1, -1, 1, 1, '#5b4a45', '#3a2d2b', '#221a1a')); // шестерня
	for (let i = 0; i < 16; i++) { g.save(); g.rotate(i * TAU / 16); g.fillStyle = '#120c0d'; g.fillRect(1.0, -.1, .2, .2); g.restore() } disc(0, 0, .92, '#120c0d'); disc(0, 0, .88, lin(-1, -1, 1, 1, '#4b3b38', '#2a201f'));
	for (let i = 0; i < 6; i++) { const a = i * TAU / 6; disc(.55 * cos(a), .55 * sin(a), .17, '#120c0d') } disc(0, 0, .22, '#120c0d'); disc(0, 0, .17, '#6e5a4a'); arc(0, 0, .8, 3.4, 5, '#ffe6d022', .03); g.restore();
	return F }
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
const F = hall(false), F2 = hall(true), F3 = hall(false, true);
// ---------- док: мокрый настил над тёмной водой ----------
const pier = () => { seed = 11; const F = mk(15 * P, 9 * P); g = F.getContext('2d'); g.scale(P, P); g.lineCap = 'round'; g.lineJoin = 'round';
	g.fillStyle = '#071216'; g.fillRect(0, 0, 15, 9);
	for (let y = 0; y < 27; y++) for (let x = -floor(rr(0, 3)); x < 15;) { const l = 2 + floor(rr(0, 3)), k = rr(-1, 1), b = y / 3, c = [40, 58, 61].map((v, i) => floor(v + k * 6 + (i ? 0 : rr(-3, 5)))), a = x + .012;
		g.save(); g.beginPath(); g.roundRect(a, b + .016, l - .024, .301, .025); g.clip(); g.fillStyle = lin(0, b, 0, b + .33, `rgb(${c.map(v => v + 5)})`, `rgb(${c})`, `rgb(${c.map(v => v - 7)})`); g.fillRect(a, b, l, .34);
		for (let i = 0; i < l * 5; i++) { const u = a + rr(0, l), v = b + rr(.03, .3), w = rr(.2, .9); g.strokeStyle = rnd() < .4 ? '#ffffff0b' : '#04090b38'; g.lineWidth = rr(.004, .012); g.beginPath(); g.moveTo(u, v); g.quadraticCurveTo(u + w / 2, v + rr(-.025, .025), u + w, v); g.stroke() }
		if (rnd() < .3) { const u = a + rr(.3, l - .3), v = b + rr(.1, .22); ell(u, v, .05, .028, '#060c0e99'); arc(u, v, .075, 0, TAU, '#060c0e55', .01) }
		line([[a + .02, b + .026], [a + l - .05, b + .026]], '#ffffff14', .012); g.restore();
		for (const u of [a + .07, a + l - .1]) for (const v of [b + .09, b + .25]) { disc(u + .008, v + .01, .018, '#04080a'); disc(u, v, .014, '#7f8a88'); } x += l }
	for (let x = 1; x < 15; x++) line([[x, 0], [x, 9]], '#04090b3a', .03);      // клетки видно и на досках
	for (let y = 1; y < 9; y++) line([[0, y], [15, y]], '#04090b55', .03);
	for (let i = 0; i < 16; i++) { const a = rr(0, 15), b = rr(0, 9), q = rr(.3, .8); g.save(); g.translate(a, b); g.scale(1.7, .8); disc(0, 0, q, rad(0, 0, q, [0, '#8fd0d816'], [.7, '#8fd0d80c'], [1, '#8fd0d800'])); g.restore() }      // лужи
	g.save(); g.translate(7.5, 4.5); g.globalAlpha = .5; const rope = (r, w) => { arc(0, 0, r, 0, TAU, '#050a0c', w + .05); arc(0, 0, r, 0, TAU, '#8f8263', w); g.setLineDash([.05, .07]); arc(0, 0, r, 0, TAU, '#4d4532', w); g.setLineDash([]) };
	rope(1.3, .1); const anchor = (c, w) => { line([[0, -.7], [0, .8]], c, w); line([[-.36, -.42], [.36, -.42]], c, w); arc(0, .1, .7, .35, PI - .35, c, w); arc(0, -.86, .14, 0, TAU, c, w * .7); for (const s of [-1, 1]) poly([[s * .84, .1], [s * .84, .52], [s * .48, .32]], c) }; anchor('#050a0c', .19); anchor('#7c8b88', .12); g.restore();
	return F };
const F4 = pier();
// ---------- ледяная кузня: сланцевые плиты в инее, посередине остывшая наковальня ----------
const frost = () => { seed = 29; const F = mk(15 * P, 9 * P); g = F.getContext('2d'); g.scale(P, P); g.lineCap = 'round'; g.lineJoin = 'round';
	g.fillStyle = '#10151f'; g.fillRect(0, 0, 15, 9);
	for (let y = 0; y < 9; y++) for (let x = 0; x < 15; x++) { const k = rr(-1, 1), c = [47, 57, 79].map(v => floor(v + k * 5));
		g.save(); g.beginPath(); g.roundRect(x + .018, y + .018, .964, .964, .04); g.clip(); g.fillStyle = lin(x, y, x + 1, y + 1, `rgb(${c.map(v => v + 8)})`, `rgb(${c})`, `rgb(${c.map(v => v - 8)})`); g.fillRect(x, y, 1, 1);
		for (let i = 0; i < 5; i++) { const a = x + rr(0, 1), b = y + rr(0, 1); ell(a, b, rr(.1, .4), rr(.05, .2), rnd() < .5 ? '#ffffff07' : '#04081018', rr(0, 3)) }
		if (rnd() < .22) { let a = x + rr(.1, .9), b = y + rr(.1, .9); const p = [[a, b]]; for (let i = 0; i < 4; i++) p.push([a += rr(-.22, .22), b += rr(-.22, .22)]); line(p, '#0a0f18aa', .014); line(p.map(v => [v[0] + .012, v[1] + .012]), '#a8c4e022', .008) }
		line([[x + .03, y + .97], [x + .03, y + .03], [x + .97, y + .03]], '#b9d0ee1c', .016); g.restore() }
	for (let i = 0; i < 46; i++) { const a = rnd() < .5 ? rr(0, 15) : [rr(-.2, .5), rr(14.5, 15.2)][floor(rr(0, 2))], b = a > .5 && a < 14.5 ? [rr(-.2, .5), rr(8.5, 9.2)][floor(rr(0, 2))] : rr(0, 9), q = rr(.3, .9); disc(a, b, q, rad(a, b, q, [0, '#dcecff2c'], [.6, '#dcecff12'], [1, '#dcecff00'])) }      // иней по краям
	g.save(); g.translate(7.5, 4.5); g.globalAlpha = .55; arc(0, 0, 1.32, 0, TAU, '#0a0f18', .12); arc(0, 0, 1.32, 0, TAU, '#8fa9c9', .06);
	const anv = (c, e) => { g.save(); g.scale(e, e); poly([[-.72, -.42], [.5, -.42], [.92, -.3], [.5, -.06], [.24, .02], [.2, .3], [.46, .5], [.46, .62], [-.46, .62], [-.46, .5], [-.2, .3], [-.24, .02], [-.6, -.1]], c); g.restore() }; anv('#0a0f18', 1.08); anv('#7f97b5', 1); g.restore();
	return F };
const F5 = frost();

// ---------- атлас: клетки 320 px, 200 px на клетку поля ----------
const C = 320, A = mk(C * 7, C * 11), at = (i, f) => { const G = mk(C, C); g = G.getContext('2d'); g.translate(C / 2, C / 2); g.scale(200, 200); g.lineCap = 'round'; g.lineJoin = 'round'; f(); A.getContext('2d').drawImage(G, (i % 7) * C, floor(i / 7) * C) };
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
const brass = (x, y, r) => rad(x - r * .35, y - r * .4, r * 1.6, [0, '#e2c586'], [.4, '#a98848'], [.85, '#5e4824'], [1, '#3b2c16']);
at(42, helm(() => { // вентиль: колесо на макушке
	disc(0, 0, .19, steel(0, 0, .19)); for (let i = 0; i < 4; i++) { const a = i * TAU / 4 + .5; line([[0, 0], [.2 * cos(a), .2 * sin(a)]], '#141115', .062); line([[0, 0], [.2 * cos(a), .2 * sin(a)]], '#a98848', .036) }
	arc(0, 0, .215, 0, TAU, '#141115', .075); arc(0, 0, .215, 0, TAU, '#a98848', .048); arc(0, 0, .222, 3.3, 5.1, '#f4dfae', .014); disc(0, 0, .052, '#141115'); disc(0, 0, .036, '#e2c586') }));
at(43, helm(() => { // шип
	for (let i = 0; i < 7; i++) { const a = PI + (i - 3) * .62; poly([[.15 * cos(a - .22), .15 * sin(a - .22)], [.36 * cos(a), .36 * sin(a)], [.15 * cos(a + .22), .15 * sin(a + .22)]], '#141115'); poly([[.15 * cos(a - .15), .15 * sin(a - .15)], [.32 * cos(a), .32 * sin(a)], [.15 * cos(a + .15), .15 * sin(a + .15)]], i % 2 ? '#8d8690' : '#b5adb8') }
	disc(0, 0, .19, steel(0, 0, .19)); poly([[-.02, -.05], [.1, 0], [-.02, .05], [-.07, 0]], '#141115'); poly([[-.02, -.032], [.07, 0], [-.02, .0]], '#d9d0d9') }));
at(44, helm(() => { // шестерня
	for (let i = 0; i < 9; i++) { g.save(); g.rotate(i * TAU / 9 + TAU / 18); g.fillStyle = '#141115'; g.beginPath(); g.roundRect(.16, -.062, .125, .124, .015); g.fill(); g.fillStyle = '#6d6670'; g.beginPath(); g.roundRect(.17, -.042, .095, .084, .01); g.fill(); g.restore() }
	disc(0, 0, .218, '#141115'); disc(0, 0, .2, steel(0, 0, .2)); disc(0, 0, .11, '#141115'); disc(0, 0, .092, lin(-.08, -.08, .08, .08, '#a98848', '#5e4824')); disc(0, 0, .035, '#141115') }));
at(45, helm(() => { // наковальня: плоская плита с рогом вперёд
	poly([[-.27, -.2], [.1, -.2], [.18, -.1], [.36, 0], [.18, .1], [.1, .2], [-.27, .2]], '#141115'); poly([[-.245, -.175], [.09, -.175], [.165, -.085], [.32, 0], [.165, .085], [.09, .175], [-.245, .175]], lin(-.2, -.2, .15, .2, '#a39ca6', '#6d6670', '#3f3a42'));
	line([[-.235, .16], [-.235, -.165], [.085, -.165]], '#e9e2ea77', .014); line([[.1, -.17], [.1, .17]], '#141115aa', .018); g.fillStyle = '#141115'; g.fillRect(-.19, -.05, .1, .1); rivet(.03, -.12, .016); rivet(.03, .12, .016) }));
at(46, helm(() => { // якорь
	disc(0, 0, .19, steel(0, 0, .19)); g.save(); g.translate(-.02, 0); g.rotate(PI);
	for (const [c, w] of [['#141115', .075], ['#c9baa5', .044]]) { line([[-.17, 0], [.17, 0]], c, w); line([[-.08, -.085], [-.08, .085]], c, w); arc(.02, 0, .16, -1.15, 1.15, c, w); arc(-.2, 0, .04, 0, TAU, c, w * .6) } g.restore() }));
const ball = f => () => { disc(0, 0, .32, '#0f0c0e'); f(); ell(-.1, -.12, .07, .045, '#cfc5cc88', -.7) }, cast = (r = .3) => rad(-.1, -.12, .5, [0, '#6f666d'], [.45, '#3a343a'], [1, '#1b171b']);
at(47, ball(() => { // ребристое
	disc(0, 0, .3, cast()); g.save(); g.beginPath(); g.arc(0, 0, .3, 0, TAU); g.clip(); for (const x of [-.2, -.07, .07, .2]) { g.lineWidth = .036; g.strokeStyle = '#0f0c0e'; g.beginPath(); g.ellipse(0, 0, abs(x) + .001, .32, 0, x < 0 ? PI / 2 : -PI / 2, x < 0 ? PI * 1.5 : PI / 2); g.stroke(); g.lineWidth = .012; g.strokeStyle = '#ffffff33'; g.beginPath(); g.ellipse(-.018, 0, abs(x) + .001, .32, 0, x < 0 ? PI / 2 : -PI / 2, x < 0 ? PI * 1.5 : PI / 2); g.stroke() } g.restore() }));
at(48, () => { // шипастое
	for (let i = 0; i < 10; i++) { const a = i * TAU / 10; poly([[.2 * cos(a - .26), .2 * sin(a - .26)], [.4 * cos(a), .4 * sin(a)], [.2 * cos(a + .26), .2 * sin(a + .26)]], '#0f0c0e'); poly([[.2 * cos(a - .18), .2 * sin(a - .18)], [.36 * cos(a), .36 * sin(a)], [.2 * cos(a + .18), .2 * sin(a + .18)]], cos(a + 2.2) > 0 ? '#a59da6' : '#5c555c') }
	disc(0, 0, .26, '#0f0c0e'); disc(0, 0, .24, cast()); for (const [x, y] of [[0, 0], [.12, .06], [-.07, .13], [.03, -.13]]) { poly([[x - .035, y + .03], [x, y - .05], [x + .035, y + .03]], '#0f0c0e'); poly([[x - .02, y + .02], [x, y - .035], [x + .005, y + .02]], '#b5adb6') } });
at(49, ball(() => { // жернов
	disc(0, 0, .3, lin(-.25, -.25, .25, .25, '#8c8580', '#5a5450', '#35302e')); for (let i = 0; i < 12; i++) { const a = i * TAU / 12; line([[.12 * cos(a), .12 * sin(a)], [.27 * cos(a + .35), .27 * sin(a + .35)]], '#171314bb', .02) } arc(0, 0, .285, 0, TAU, '#17131466', .02); disc(0, 0, .1, '#0f0c0e'); g.fillStyle = '#5e4824'; g.fillRect(-.05, -.05, .1, .1); g.fillStyle = '#a98848'; g.fillRect(-.04, -.04, .07, .07) }));
at(50, () => { // гранёное
	const p = [...Array(8)].map((_, i) => [cos(i * TAU / 8 + PI / 8), sin(i * TAU / 8 + PI / 8)]); poly(p.map(q => q.map(v => v * .335)), '#0f0c0e');
	for (let i = 0; i < 8; i++) { const a = p[i], b = p[(i + 1) % 8], n = i * TAU / 8 + PI / 4, k = floor(70 + 62 * cos(n + 2.3)); poly([a.map(v => v * .31), b.map(v => v * .31), b.map(v => v * .17), a.map(v => v * .17)], `rgb(${k + 6},${k},${k + 5})`); line([a.map(v => v * .31), a.map(v => v * .17)], '#0f0c0e', .012) }
	poly(p.map(q => q.map(v => v * .165)), lin(-.15, -.15, .15, .15, '#958c94', '#4a434a')); });
at(51, () => { // запертый ящик: тот же кованый, поверх стальная решётка и замок с красным глазком
	seed = 91; box(.485, '#0b0a0c', .05); box(.462, lin(-.45, -.45, .45, .45, '#535a60', '#383d43', '#1f2327'), .035); for (let i = -4; i < 9; i++) { g.save(); g.beginPath(); g.rect(-.45, -.45, .9, .9); g.clip(); line([[-.5 + i * .2 - .5, .5], [-.5 + i * .2 + .5, -.5]], i % 2 ? '#12131533' : '#ffffff0c', .07); g.restore() }
	for (const [c, w] of [['#0b0a0c', .2], ['#7b838a', .155]]) { g.lineCap = 'butt'; line([[-.46, 0], [.46, 0]], c, w); line([[0, -.46], [0, .46]], c, w); g.lineCap = 'round' } line([[-.45, -.066], [.45, -.066]], '#e6eef255', .014); line([[-.066, -.45], [-.066, .45]], '#e6eef255', .014);
	for (const a of [-.38, .38]) { rivet(a, 0, .036); rivet(0, a, .036); for (const b of [-.38, .38]) rivet(a, b, .03) }
	disc(0, .01, .2, '#0b0a0c'); disc(0, 0, .178, lin(-.15, -.15, .15, .15, '#8e969c', '#4d545a', '#2a2f33')); disc(0, 0, .1, '#0b0a0c'); disc(0, 0, .078, rad(0, 0, .09, [0, '#ffb09a'], [.4, '#d63a22'], [1, '#6a140c'])); });
at(52, () => { // сундук: чугунный, в латунной оковке
	const slab = (x, y, w, h, f, q = .04) => { g.fillStyle = f; g.beginPath(); g.roundRect(x, y, w, h, q); g.fill() };
	slab(-.49, -.42, .98, .86, '#0b090a', .07); slab(-.465, -.395, .93, .81, lin(-.4, -.4, .4, .4, '#5a4a4c', '#3c3032', '#231b1d'), .055);
	for (let i = 0; i < 6; i++) { const y = -.33 + i * .135; line([[-.44, y], [.44, y]], '#120d0e99', .016); line([[-.44, y + .014], [.44, y + .014]], '#ffffff14', .01) }
	const gold = lin(-.4, -.4, .4, .4, '#f0d596', '#b18f4b', '#6d5327');
	for (const x of [-.33, .33]) { slab(x - .085, -.425, .17, .87, '#0b090a', .02); slab(x - .066, -.415, .132, .85, gold, .015); line([[x - .055, .42], [x - .055, -.405]], '#fff2cc77', .012); for (const y of [-.34, -.12, .14, .36]) rivet(x, y, .028) }
	g.strokeStyle = '#0b090a'; g.lineWidth = .1; g.strokeRect(-.44, -.37, .88, .76); g.strokeStyle = gold; g.lineWidth = .066; g.strokeRect(-.44, -.37, .88, .76); line([[-.465, .38], [-.465, -.395], [.45, -.395]], '#fff2ccaa', .014);
	slab(-.15, .08, .3, .32, '#0b090a', .05); slab(-.128, .1, .256, .28, gold, .04); disc(0, .21, .05, '#0b090a'); poly([[-.022, .22], [.022, .22], [.034, .33], [-.034, .33]], '#0b090a'); arc(0, .1, .1, PI, TAU, '#0b090a', .06); arc(0, .1, .1, PI, TAU, '#d9d0d9', .03) });

at(53, () => { // швартовая тумба: чугунная плита, бухта каната, шляпка
	const box = (r, f, q) => { g.fillStyle = f; g.beginPath(); g.roundRect(-r, -r, 2 * r, 2 * r, q); g.fill() };
	box(.475, '#0a0d0f', .1); box(.45, lin(-.4, -.4, .4, .4, '#6d7a7e', '#465156', '#2b3338'), .09); box(.40, '#1a2125', .08);
	for (const [a, b] of [[-.385, -.385], [.385, -.385], [-.385, .385], [.385, .385]]) rivet(a, b, .035);
	for (const r of [.345, .265, .185]) { arc(0, 0, r, 0, TAU, '#1d160b', .098); arc(0, 0, r, 0, TAU, '#c9b27c', .076); arc(0, 0, r + .012, .4, 2.6, '#7d6a41', .04); arc(0, 0, r - .012, 3.5, 5.6, '#efdfb0', .022);
		const n = Math.round(r * 62); for (let i = 0; i < n; i++) { const a = i * TAU / n; line([[(r - .036) * cos(a), (r - .036) * sin(a)], [(r + .036) * cos(a + .1), (r + .036) * sin(a + .1)]], '#5b4a27', .013) } }
	disc(0, 0, .165, '#0a0d0f'); disc(0, 0, .145, steel(-.02, -.02, .15)); arc(0, 0, .09, 3.6, 5.2, '#ffffff66', .02) });
at(54, () => { // вода у дока, стыкуется плиткой 1.52 клетки
	const w = .76; g.fillStyle = '#0c3b45'; g.fillRect(-.8, -.8, 1.6, 1.6);
	seed = 19; for (const [c, l, n] of [['#0a313b', .07, 7], ['#14525c', .035, 8], ['#2f8087', .014, 5]]) for (let i = 0; i < n; i++) { const x = rr(-w, w), y = rr(-w, w), a = rr(.14, .34), t = rr(-.05, .05); for (const dx of [-2 * w, 0, 2 * w]) for (const dy of [-2 * w, 0, 2 * w]) { g.strokeStyle = c; g.lineWidth = l; g.beginPath(); g.moveTo(x + dx - a, y + dy + t); g.quadraticCurveTo(x + dx - a / 2, y + dy - .09, x + dx, y + dy); g.quadraticCurveTo(x + dx + a / 2, y + dy + .09, x + dx + a, y + dy - t); g.stroke() } } });
const shoulder = (s, hurt) => { g.save(); g.scale(1, s);
	ell(-.01, .33, .245, .185, '#171418', .12); ell(-.015, .33, .222, .163, steel(-.02, .28, .22), .12);
	g.save(); g.beginPath(); g.ellipse(-.015, .33, .222, .163, .12, 0, TAU); g.clip();
	arc(-.3, .33, .26, -1, 1, '#17141899', .022); arc(-.3, .33, .37, -1, 1, '#17141899', .022); arc(-.285, .33, .37, -1, 1, '#c9c1ca44', .012);
	if (hurt) { const z = [[-.2, .24], [-.1, .3], [-.07, .27], [.02, .36], [.06, .33], [.17, .44]]; line(z, '#0a080a', .05); line(z.map(v => [v[0] + .012, v[1] + .014]), '#ff8a3c', .012); line([[-.03, .32], [-.06, .42], [-.02, .5]], '#0a080a', .03); disc(.05, .27, .045, '#1b171b'); arc(.05, .27, .045, .3, 2.4, '#d8d0d899', .014) } g.restore();
	arc(-.015, .33, .19, 3.5, 5.2, '#d8d0d855', .02); rivet(.1, .36, .022); rivet(-.12, .4, .02); g.restore() };
const spine = () => { ell(-.1, 0, .21, .3, '#1c191d'); ell(-.12, 0, .17, .26, lin(-.3, 0, .1, 0, '#2d292f', '#4b454d')); arc(-.12, 0, .2, 2.2, 4.1, '#8b838d66', .02) };
const bare = s => { g.save(); g.scale(1, s); ell(-.02, .29, .15, .125, '#120f12'); ell(-.025, .285, .125, .1, '#37313a'); for (let i = 0; i < 4; i++) for (let j = 0; j < 3; j++) arc(-.1 + i * .05, .23 + j * .05, .024, 0, PI, '#8a828c77', .01); arc(-.02, .3, .12, .3, 1.9, '#ff7a30aa', .018); line([[.05, .36], [.12, .42]], '#0a080a', .03); g.restore() };      // под сорванным наплечником кольчуга и жар
at(55, () => { spine(); shoulder(-1, false); shoulder(1, true) });         // броня треснула
at(56, () => { spine(); shoulder(-1, true); bare(1) });                    // наплечник сорван
at(57, () => { g.translate(.015, -.33); shoulder(1, true) });              // сам наплечник, летит и остаётся на полу
at(58, () => { // вмятина в полу: сетка трещин, тоньше к краям, и сколотые плиты
	seed = 71; g.filter = 'blur(9px)'; disc(0, 0, .26, '#05040599'); g.filter = 'none';
	const ray = []; for (let i = 0; i < 17; i++) { let a = i * TAU / 17 + rr(-.13, .13); const r = rr(.34, .74), p = [[.05 * cos(a), .05 * sin(a)]]; for (let k = 1; k < 7; k++) { a += rr(-.09, .09); p.push([r * k / 6 * cos(a), r * k / 6 * sin(a)]) } ray.push(p);
		for (let k = 1; k < 7; k++) { const w = .026 * (1 - k / 7.2); line([p[k - 1], p[k]], '#060507', w); line([p[k - 1], p[k]].map(v => [v[0] + w * .6, v[1] + w * .6]), '#ffffff24', w * .3) } }
	for (let i = 0; i < 17; i++) for (const k of [2, 3, 4]) if (rnd() < .5) line([ray[i][k], ray[(i + 1) % 17][k]], '#060507cc', .02 - k * .003);
	for (let i = 0; i < 11; i++) { const a = rr(0, TAU), r = rr(.12, .34), x = r * cos(a), y = r * sin(a), t = rr(.03, .075), n = 5, z = []; for (let k = 0; k < n; k++) { const u = k * TAU / n + a; z.push([x + t * rr(.65, 1.2) * cos(u), y + t * rr(.65, 1.2) * sin(u)]) } const m = floor(rr(70, 112)); poly(z.map(v => [v[0] + .014, v[1] + .018]), '#050405cc'); poly(z, `rgb(${m},${m - 3},${m + 3})`) } });
at(59, () => { // лёд: клетка без шва, края рисует игра
	seed = 37; g.save(); g.beginPath(); g.rect(-.505, -.505, 1.01, 1.01); g.clip(); g.fillStyle = '#6292b4'; g.globalAlpha = .74; g.fillRect(-.6, -.6, 1.2, 1.2); g.globalAlpha = 1;
	for (let i = 0; i < 6; i++) { const a = rr(-.5, .5), b = rr(-.5, .5), q = rr(.15, .4); disc(a, b, q, rad(a, b, q, [0, rnd() < .5 ? '#d9f1ff26' : '#1d466a30'], [1, '#d9f1ff00'])) }
	for (const [a, w] of [[-.34, .05], [-.2, .02], [.22, .07], [.36, .02]]) { g.strokeStyle = '#eefaff20'; g.lineWidth = w; g.beginPath(); g.moveTo(a - .3, .6); g.lineTo(a + .3, -.6); g.stroke() }
	g.restore() });
at(60, () => { // снег на ящике или колонне
	seed = 43; const cap = (x, y, r, k) => { g.beginPath(); for (let i = 0; i <= 48; i++) { const a = i * TAU / 48, q = r * (1 + .13 * Math.sin(a * 3 + k) + .07 * Math.sin(a * 5 + k * 2)); i ? g.lineTo(x + q * cos(a) * 1.25, y + q * sin(a) * .8) : g.moveTo(x + q * cos(a) * 1.25, y + q * sin(a) * .8) } g.closePath() };
	for (const [x, y, r, k] of [[-.3, -.37, .15, 1], [.33, -.35, .12, 4], [-.38, .3, .09, 2], [.12, -.43, .08, 6]]) { cap(x + .015, y + .025, r, k); g.fillStyle = '#0a121f88'; g.fill(); cap(x, y, r, k); g.fillStyle = lin(x, y - r, x, y + r, '#f3faff', '#a9c6e2'); g.fill() } });
at(61, () => { // колонна кузни: ледяной кристалл в чугунной оправе
	const box = (e, f, r) => { g.fillStyle = f; g.beginPath(); g.roundRect(-e, -e, 2 * e, 2 * e, r); g.fill() };
	box(.49, '#0d1017', .1); box(.465, lin(-.45, -.45, .45, .45, '#76819a', '#48526a', '#2b3244'), .085); box(.37, '#141a26', .07); for (const a of [-.39, .39]) for (const b of [-.39, .39]) rivet(a, b, .032);
	const o = [0, 1, 2, 3, 4, 5].map(i => [.34 * cos(i * TAU / 6 + .3), .34 * sin(i * TAU / 6 + .3)]), c = [-.03, -.04], t = ['#5fa8d8', '#3f86bd', '#2f6da4', '#3a7cb2', '#7cc4ea', '#a9e2fa'];
	poly(o.map(v => [v[0] * 1.06, v[1] * 1.06]), '#0a1424'); o.forEach((v, i) => poly([v, o[(i + 1) % 6], c], t[i])); o.forEach(v => line([v, c], '#dff5ff66', .012)); poly([[-.12, -.1], [.02, -.17], [.05, -.05], [-.05, .02]], '#ffffff8c') });
at(62, () => { // вспышка удара: рваная звезда, вправо длиннее
	seed = 83; g.filter = 'blur(2px)'; const z = (r, k) => { const p = []; for (let i = 0; i < 26; i++) { const a = i * TAU / 26, far = (i % 2 ? .3 : 1) * rr(.75, 1.05), e = 1 + .5 * cos(a); p.push([r * far * e * .52 * cos(a), r * far * e * .52 * sin(a)]) } poly(p, k) }; z(1, '#ffffff66'); z(.78, '#ffffffcc'); z(.5, '#fff'); g.filter = 'none' });

// ---------- портреты: шлемы спереди, 0 - твой ----------
// ---------- заготовки для кнопок и делений: круг и дуги готовой картинкой, чтобы видеокарта не строила их заново каждый кадр ----------
at(63, () => disc(0, 0, .75, '#fff'));
at(64, () => arc(0, 0, .735, 0, TAU, '#fff', .025));
at(65, () => arc(0, 0, .72, 0, TAU, '#fff', .06));
at(66, () => { g.lineCap = 'butt'; for (let n = 0; n < 3; n++) { const a = -PI / 2 + (n - 1.5) * .62 + .05; arc(0, 0, .82 * .8, a, a + .52, '#fff', .17 * .8) } });
at(67, () => { g.lineCap = 'butt'; for (let n = 0; n < 3; n++) { const a = -PI / 2 + n * TAU / 3 + .06; arc(0, 0, .69, a, a + TAU / 3 - .12, '#fff', .09) } });
for (const [k, sd] of [[68, 41], [69, 97]]) at(k, () => { // брызги: летят в сторону +X, по краям капли
	seed = sd; const drop = (x, y, r, a, l) => { g.save(); g.translate(x, y); g.rotate(a); g.fillStyle = '#fff'; g.beginPath(); g.ellipse(0, 0, r * l, r, 0, 0, TAU); g.fill(); g.restore() };
	for (let i = 0; i < 9; i++) drop(rr(-.30, .02), rr(-.13, .13), rr(.05, .13), rr(-.6, .6), rr(1, 1.5));
	for (let i = 0; i < 46; i++) { const q = rnd() ** 1.4, a = rr(-1.05, 1.05) * (1.15 - q * .5), d = -.18 + q * .88; drop(-.1 + d * cos(a), d * sin(a) * 1.05, rr(.008, .045) * (1.25 - q), a, rr(1.2, 3.4)) }
	for (let i = 0; i < 5; i++) { const a = rr(-.5, .5), x = rr(.1, .3); g.strokeStyle = '#fff'; g.lineWidth = rr(.012, .03); g.beginPath(); g.moveTo(-.05, 0); g.lineTo((x + .3) * cos(a), (x + .3) * sin(a)); g.stroke() } });
const E = 320, B = mk(E * 3, E * 3), face = (i, f) => { const G = mk(E, E); g = G.getContext('2d'); g.translate(E / 2, E / 2); g.scale(200, 200); g.lineCap = 'round'; g.lineJoin = 'round'; bust(); f(); B.getContext('2d').drawImage(G, (i % 3) * E, floor(i / 3) * E) };
const K = '#110e11', shine = '#f4ecf4';
const path = (p, f, o = .035) => { g.beginPath(); p(); g.closePath(); g.strokeStyle = K; g.lineWidth = o * 2; g.stroke(); g.fillStyle = f; g.fill() };
const plate = (...c) => lin(-.4, -.4, .42, .3, ...(c.length ? c : ['#b3abb6', '#837b86', '#4e4852', '#2c282e']));
const bust = () => { // нагрудник и плечи
	path(() => { g.moveTo(-.34, .8); g.lineTo(-.4, .46); g.quadraticCurveTo(0, .3, .4, .46); g.lineTo(.34, .8) }, lin(0, .35, 0, .8, '#5b545d', '#2a262c'));
	for (const s of [-1, 1]) { g.save(); g.scale(s, 1); path(() => { g.moveTo(.2, .8); g.quadraticCurveTo(.24, .42, .52, .42); g.quadraticCurveTo(.78, .46, .78, .8) }, s < 0 ? lin(.25, .4, .75, .8, '#8f8792', '#c1b9c4', '#5c555f') : lin(.25, .4, .75, .8, '#6d6670', '#4b454e', '#242026'));
		for (const [a, w] of [[.6, .022], [.7, .022]]) { g.strokeStyle = K + 'cc'; g.lineWidth = w; g.beginPath(); g.moveTo(.27, a + .06); g.quadraticCurveTo(.5, a - .1, .76, a + .06); g.stroke() } g.restore(); rivet(s * .5, .5, .026) }
	ell(0, .5, .27, .1, '#0c0a0ccc') };
const glow = (p, c = '#fff0d8', h = '#ff9a5a') => { g.save(); g.filter = 'blur(9px)'; poly(p, h); g.filter = 'blur(3px)'; poly(p, c); g.filter = 'none'; poly(p, '#ffffff'); g.restore() };
const slot = (p, q) => { g.beginPath(); p.forEach((v, i) => i ? g.lineTo(...v) : g.moveTo(...v)); g.closePath(); g.fillStyle = '#0a080a'; g.fill(); g.strokeStyle = K; g.lineWidth = .02; g.stroke(); g.save(); g.clip(); glow(q); g.restore(); g.globalAlpha = .4; g.save(); g.filter = 'blur(14px)'; poly(q, '#ffb27a'); g.filter = 'none'; g.restore(); g.globalAlpha = 1 };
const dome = (w = .37, top = -.5, jaw = .44) => path(() => { g.moveTo(-w, .02); g.bezierCurveTo(-w, top, w, top, w, .02); g.lineTo(w * .92, .24); g.quadraticCurveTo(w * .7, jaw, 0, jaw + .05); g.quadraticCurveTo(-w * .7, jaw, -w * .92, .24) }, plate());
const lit_ = (w = .37) => { g.strokeStyle = shine + '88'; g.lineWidth = .022; g.beginPath(); g.moveTo(-w * .84, .0); g.bezierCurveTo(-w * .82, -.26, -w * .4, -.35, -.06, -.36); g.stroke() };
const eyes = () => slot([[-.27, .0], [.27, .0], [.25, .1], [.07, .11], [0, .15], [-.07, .11], [-.25, .1]], [[-.22, .035], [.22, .035], [.21, .07], [-.21, .07]]);
const holes = () => { for (const s of [-1, 1]) for (let i = 0; i < 6; i++) disc(s * (.1 + (i % 3) * .06), .24 + floor(i / 3) * .07, .015, K) };
face(0, () => { for (const s of [-1, 1]) { g.save(); g.scale(s, 1); path(() => { g.moveTo(.3, -.2); g.bezierCurveTo(.56, -.14, .66, -.4, .6, -.72); g.bezierCurveTo(.52, -.5, .42, -.42, .24, -.36) }, s < 0 ? lin(.3, -.2, .6, -.7, '#a4937c', '#efe3cc') : lin(.3, -.2, .6, -.7, '#6f6252', '#c9baa5')); line([[.4, -.3], [.52, -.42]], '#5b4f42', .014); line([[.46, -.24], [.58, -.44]], '#5b4f42', .012); g.restore() }
	dome(); lit_(); line([[0, -.36], [0, -.02]], K, .06); line([[-.012, -.35], [-.012, -.03]], '#a39ca6', .026); eyes(); holes(); for (const s of [-1, 1]) rivet(s * .3, -.09, .024) });
face(1, () => { dome(.38); lit_(.38); slot([[-.3, -.1], [.3, -.1], [.3, .2], [.18, .36], [-.18, .36], [-.3, .2]], [[-.24, .0], [-.06, .03], [-.08, .1], [-.22, .08]]); g.save(); g.beginPath(); g.rect(0, -.1, .3, .4); g.clip(); glow([[.24, .0], [.06, .03], [.08, .1], [.22, .08]]); g.restore();
	for (let i = 0; i < 6; i++) { const x = -.25 + i * .1; line([[x, -.12], [x, .36]], K, .058); line([[x, -.11], [x, .35]], '#8b838e', .034); line([[x - .008, -.1], [x - .008, .33]], '#e6dee655', .01) } line([[-.33, -.11], [.33, -.11]], K, .075); line([[-.32, -.115], [.32, -.115]], '#968e99', .045); line([[-.28, .17], [.28, .17]], K, .05); line([[-.28, .167], [.28, .167]], '#7a727d', .028); for (const x of [-.29, 0, .29]) rivet(x, -.115, .02) });
face(2, () => { path(() => { g.moveTo(-.2, -.42); g.quadraticCurveTo(0, -.56, .2, -.42); g.bezierCurveTo(.3, -.2, .28, .1, .46, .34); g.quadraticCurveTo(0, .5, -.46, .34); g.bezierCurveTo(-.28, .1, -.3, -.2, -.2, -.42) }, plate()); arc(0, -.56, .085, 0, TAU, K, .085); arc(0, -.56, .085, 0, TAU, '#a98848', .046);
	g.lineWidth = .1; g.strokeStyle = K; g.beginPath(); g.moveTo(-.43, .33); g.quadraticCurveTo(0, .48, .43, .33); g.stroke(); g.lineWidth = .064; g.strokeStyle = '#a98848'; g.stroke(); for (let i = -3; i < 4; i++) rivet(i * .125, .405 - abs(i) * abs(i) * .0075, .02);
	g.strokeStyle = shine + '77'; g.lineWidth = .022; g.beginPath(); g.moveTo(-.16, -.4); g.bezierCurveTo(-.24, -.2, -.23, 0, -.34, .22); g.stroke(); slot([[-.2, -.06], [.2, -.06], [.2, .03], [.05, .05], [.045, .3], [-.045, .3], [-.05, .05], [-.2, .03]], [[-.16, -.035], [.16, -.035], [.16, .01], [-.16, .01]]) });
face(3, () => { path(() => { g.moveTo(0, -.68); g.lineTo(.38, -.06); g.lineTo(.3, .28); g.lineTo(0, .56); g.lineTo(-.3, .28); g.lineTo(-.38, -.06) }, '#3f3942'); poly([[0, -.68], [0, .56], [-.3, .28], [-.38, -.06]], lin(-.38, -.3, 0, .2, '#d0c8d2', '#8f8892')); poly([[0, -.68], [0, .56], [.3, .28], [.38, -.06]], lin(0, -.3, .38, .2, '#6b646e', '#312c33')); line([[0, -.66], [0, .54]], '#f4ecf4', .014);
	slot([[-.33, -.12], [0, .05], [.33, -.12], [.3, -.01], [0, .16], [-.3, -.01]], [[-.28, -.065], [0, .085], [.28, -.065], [.27, -.03], [0, .125], [-.27, -.03]]); for (const s of [-1, 1]) { line([[s * .24, .14], [s * .06, .3]], K + 'aa', .018); line([[s * .24, .2], [s * .08, .35]], K + 'aa', .018) } });
face(4, () => { path(() => { g.roundRect(-.34, -.36, .68, .8, .09) }, plate()); for (const y of [-.29, .37]) { line([[-.36, y], [.36, y]], K, .1); line([[-.355, y], [.355, y]], lin(-.36, 0, .36, 0, '#c9c1cc', '#7a727d', '#3c363f'), .062); for (let i = -3; i < 4; i++) rivet(i * .105, y, .018) }
	for (const s of [-1, 1]) { disc(s * .16, .06, .135, K); disc(s * .16, .06, .115, brass(s * .16, .06, .12)); disc(s * .16, .06, .082, '#0a080a'); g.save(); g.beginPath(); g.arc(s * .16, .06, .08, 0, TAU); g.clip(); glow([...Array(12)].map((_, i) => [s * .16 + .05 * cos(i * TAU / 12), .06 + .05 * sin(i * TAU / 12)])); g.restore() }
	line([[0, -.36], [0, -.5]], K, .1); line([[0, -.36], [0, -.5]], '#837b86', .05); g.save(); g.translate(0, -.56); g.scale(1, .36); arc(0, 0, .3, 0, TAU, K, .13); arc(0, 0, .3, 0, TAU, '#b8964f', .075); for (let i = 0; i < 3; i++) { const a = i * TAU / 3 + .4; line([[0, 0], [.3 * cos(a), .3 * sin(a)]], '#b8964f', .06) } disc(0, 0, .08, '#e2c586'); g.restore(); for (let i = -2; i < 3; i++) line([[i * .06, .24], [i * .06, .3]], K, .022) });
face(5, () => { for (let i = 0; i < 7; i++) { const a = -PI / 2 + (i - 3) * .47, x = .3 * cos(a), y = -.06 + .33 * sin(a), n = [-sin(a), cos(a)], k = .085; const t = [x + .36 * cos(a), y + .36 * sin(a)]; path(() => { g.moveTo(x - n[0] * k, y - n[1] * k); g.lineTo(...t); g.lineTo(x + n[0] * k, y + n[1] * k) }, lin(x - n[0] * k, y - n[1] * k, x + n[0] * k, y + n[1] * k, i < 4 ? '#e4dce6' : '#8f8792', '#3f3942'), .028) }
	dome(.36, -.48); lit_(.36); slot([[-.3, .02], [-.05, .08], [.05, .08], [.3, .02], [.24, .13], [.05, .15], [-.05, .15], [-.24, .13]], [[-.25, .05], [-.07, .095], [.07, .095], [.25, .05], [.21, .09], [.05, .125], [-.05, .125], [-.21, .09]]); for (let i = -2; i < 3; i++) { line([[i * .075, .26], [i * .06, .4]], K, .028) } });
face(6, () => { g.save(); g.translate(0, -.02); for (let i = 0; i < 12; i++) { g.save(); g.rotate(i * TAU / 12); path(() => g.roundRect(.36, -.075, .15, .15, .02), i > 5 && i < 11 ? '#a39ca6' : '#5a535d', .026); g.restore() } path(() => g.arc(0, 0, .41, 0, TAU), plate()); arc(0, 0, .33, 0, TAU, K + '99', .02); for (let i = 0; i < 8; i++) { const a = i * TAU / 8 + .2; rivet(.37 * cos(a), .37 * sin(a), .02) }
	disc(0, 0, .22, K); disc(0, 0, .195, brass(0, 0, .2)); disc(0, 0, .14, '#0a080a'); g.save(); g.beginPath(); g.arc(0, 0, .138, 0, TAU); g.clip(); glow([...Array(16)].map((_, i) => [.085 * cos(i * TAU / 16), .085 * sin(i * TAU / 16)])); g.restore(); arc(-.02, -.02, .37, 3.4, 4.6, shine + '77', .02); g.restore(); path(() => { g.moveTo(-.2, .4); g.lineTo(.2, .4); g.lineTo(.15, .52); g.lineTo(-.15, .52) }, '#5a535d', .025); for (let i = -2; i < 3; i++) line([[i * .06, .43], [i * .05, .49]], K, .02) });
face(7, () => { dome(.31, -.36, .42); path(() => { g.moveTo(-.4, -.5); g.lineTo(.3, -.5); g.quadraticCurveTo(.44, -.48, .68, -.4); g.quadraticCurveTo(.46, -.26, .3, -.24); g.lineTo(.24, -.12); g.lineTo(-.28, -.12); g.lineTo(-.32, -.24); g.lineTo(-.4, -.27) }, lin(0, -.5, 0, -.1, '#c4bcc6', '#7e7681', '#37323a')); line([[-.39, -.49], [.29, -.49]], shine + 'aa', .02); g.fillStyle = K; g.fillRect(-.31, -.45, .09, .06); line([[-.3, -.245], [.3, -.245]], K + '99', .018);
	slot([[-.28, .0], [.28, .0], [.26, .11], [-.26, .11]], [[-.23, .035], [-.05, .035], [-.05, .075], [-.22, .075]]); g.save(); g.beginPath(); g.rect(.02, 0, .24, .11); g.clip(); glow([[.23, .035], [.05, .035], [.05, .075], [.22, .075]]); g.restore(); path(() => { g.moveTo(-.2, .22); g.lineTo(.2, .22); g.lineTo(.16, .44); g.lineTo(-.16, .44) }, lin(-.2, .2, .2, .44, '#8f8792', '#443e47'), .022); for (let i = -1; i < 2; i++) line([[i * .09, .27], [i * .08, .39]], K, .026) });
face(8, () => { dome(.38); lit_(.38); eyes(); for (const [c, w] of [[K, .13], ['#c9baa5', .075]]) { line([[0, -.36], [0, .4]], c, w); line([[-.17, -.2], [.17, -.2]], c, w); arc(0, .14, .3, .35, PI - .35, c, w); arc(0, -.45, .07, 0, TAU, c, w * .62) } for (const s of [-1, 1]) path(() => { g.moveTo(s * .34, .12); g.lineTo(s * .37, .31); g.lineTo(s * .2, .26) }, '#c9baa5', .022); line([[-.02, -.34], [-.02, .4]], '#fff6e4aa', .014); for (const s of [-1, 1]) rivet(s * .3, -.1, .024) });
// ---------- «Выбей с арены»: оружие и край плиты ----------
// оружие - шестигранная латунная гайка: с усилением (круглый значок) не спутать
const hexa = r => [0, 1, 2, 3, 4, 5].map(k => [cos(k * TAU / 6 + PI / 6) * r, sin(k * TAU / 6 + PI / 6) * r]);
const tool = (c, d, f) => () => {
	g.save(); g.translate(.035, .055); poly(hexa(.47), '#0a0809aa'); g.restore();
	poly(hexa(.465), '#120e10'); poly(hexa(.44), lin(-.3, -.4, .3, .4, '#f0d08a', '#a87b34', '#5a3d16')); poly(hexa(.345), '#171215'); poly(hexa(.325), lin(0, -.3, 0, .3, d, '#1b1518'));
	line([[-.36, -.17], [0, -.375], [.19, -.27]], '#fff3cf99', .018); f(c) };
at(70, tool('#d7fff3', '#1f5a50', c => { // Таран: клин и следы разгона
	poly([[-.03, -.17], [.22, 0], [-.03, .17], [.03, 0]], c); poly([[.0, -.13], [.19, 0], [.03, 0]], '#8fe0d0'); for (const [y, x] of [[-.1, -.12], [0, -.08], [.1, -.12]]) line([[x - .1, y], [x, y]], c, .042) }));
at(71, tool('#ffe7c2', '#8a3314', c => { // Взрыв: рваная звезда вокруг ядра
	const p = []; for (let k = 0; k < 16; k++) { const a = k * TAU / 16, r = k % 2 ? .115 : (k % 4 ? .2 : .25); p.push([cos(a) * r, sin(a) * r]) } poly(p, '#ff9a4d'); disc(0, 0, .095, '#2a1a16'); disc(0, 0, .075, c) }));
at(72, tool('#ffeec0', '#6a4c14', c => { // Рикошет: ломаная от двух стен
	line([[-.2, -.18], [-.2, .18]], '#a87b34', .05); line([[.2, -.18], [.2, .18]], '#a87b34', .05); line([[-.05, -.19], [.14, -.07], [-.14, .06], [.03, .15]], c, .05); poly([[.12, .2], [-.03, .21], [.045, .08]], c) }));
at(73, () => { // всплеск за краем: корона из капель
	for (let k = 0; k < 22; k++) { const a = k * TAU / 22 + rr(-.1, .1), r = rr(.40, .60), w = rr(.03, .07); g.save(); g.rotate(a); ell(r, 0, w * 2.1, w, '#fff'); g.restore() }
	arc(0, 0, .36, 0, TAU, '#ffffffcc', .07); arc(0, 0, .22, 0, TAU, '#ffffff66', .05) });
at(74, () => { // тень рывка: силуэт бойца
	g.globalAlpha = .9; disc(0, 0, .26, '#fff'); ell(-.02, -.33, .2, .15, '#fff'); ell(-.02, .33, .2, .15, '#fff') });
at(75, () => { // трещины на плите, которая сейчас упадёт
	for (let k = 0; k < 6; k++) { let a = k * TAU / 6 + rr(-.3, .3), x = rr(-.05, .05), y = rr(-.05, .05); const p = [[x, y]]; while (max(abs(x), abs(y)) < .46) { x += cos(a) * .12; y += sin(a) * .12; a += rr(-.6, .6); p.push([max(-.49, min(.49, x)), max(-.49, min(.49, y))]) } line(p, '#fff', .035); if (k % 2) line([p[1], [p[1][0] + cos(a + 1.4) * .16, p[1][1] + sin(a + 1.4) * .16]], '#fff', .022) } });
at(76, () => { // куда улетит: жирный угол
	line([[-.16, -.3], [.14, 0], [-.16, .3]], '#fff', .13) });
return [F.toDataURL('image/webp', .86), A.toDataURL('image/webp', .92), F.toDataURL('image/png'), A.toDataURL('image/png'), F2.toDataURL('image/webp', .86), F2.toDataURL('image/png'), F3.toDataURL('image/webp', .84), B.toDataURL('image/webp', .92), F3.toDataURL('image/png'), B.toDataURL('image/png'), F4.toDataURL('image/webp', .86), F4.toDataURL('image/png'), F5.toDataURL('image/webp', .86), F5.toDataURL('image/png')];
};
(async () => {
	const b = await chromium.launch(), p = await b.newPage(); p.on('pageerror', e => console.log(e.message));
	const r = (await p.evaluate(draw)).map(s => Buffer.from(s.split(',')[1], 'base64'));
	fs.mkdirSync(out, { recursive: true }); fs.writeFileSync(out + 'floor.webp', r[0]); fs.writeFileSync(out + 'atlas.webp', r[1]); fs.writeFileSync(out + 'floor2.webp', r[4]); fs.writeFileSync(out + 'floor3.webp', r[6]); fs.writeFileSync(out + 'floor4.webp', r[10]); fs.writeFileSync(out + 'floor5.webp', r[12]);
	if (process.argv[2]) { fs.writeFileSync(process.argv[2] + 'floor.png', r[2]); fs.writeFileSync(process.argv[2] + 'atlas.png', r[3]); fs.writeFileSync(process.argv[2] + 'floor2.png', r[5]); fs.writeFileSync(process.argv[2] + 'floor3.png', r[8]); fs.writeFileSync(process.argv[2] + 'faces.png', r[9]); fs.writeFileSync(process.argv[2] + 'floor4.png', r[11]); fs.writeFileSync(process.argv[2] + 'floor5.png', r[13]) }
	console.log('пол', r[0].length >> 10, 'КБ, атлас', r[1].length >> 10, 'КБ'); await b.close();
})();
