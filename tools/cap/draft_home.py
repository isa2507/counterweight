# Черновик нового главного экрана: python3 tools/cap/draft_home.py правит menu.gd и poster.gd, в игру не входит, пока автор не скажет «да»
s=open('weight/menu.gd').read()
s=s.replace('func _home() -> void:\n','''var draft := false                    # черновик нового главного экрана
const PLAY := [["Рейтинговый бой", "8 бойцов, за очки лиги"], ["Дуэль", "Один на один, до двух побед"], ["Кампания", "Четыре зала и Литейщик"],
	["Дуэль с другом", "Два компьютера в одной сети Wi-Fi"], ["Другие режимы", "Выбей с арены, свободный бой"], ["Обучение", "Все приёмы по одному"]]
func _home_new() -> void:
	pal = pal.duplicate()
	pal.paper = Color(page.PAPERS[page.paper].paper).darkened(0.52)
	ink = BONE
	page.dim = 0.52
	# полоса: четыре раздела слева, тихие настройки и выход справа
	draw_rect(Rect2(0, 0, size.x, 52), INK)
	var x := 28.0
	for n in 4:
		var s: String = ["ИГРАТЬ", "БОЕЦ", "МАГАЗИН", "ЛИГИ"][n]
		var w := _text(DELA, Vector2(x, 27), s, 17, BONE if n == 0 else Color(BONE, 0.62), 1)
		if n == 0: draw_rect(Rect2(x, 47, w, 5), RED)
		x += w + 44.0
	x = size.x - 28.0
	for s: String in ["Выход", "Настройки"]: x -= _text(SOFIA, Vector2(x, 27), s, 20, Color(BONE, 0.62), 2) + 30.0
	draw_rect(Rect2(x + 4, 16, 1, 20), Color(BONE, 0.3))
	x -= 18.0
	x -= _text(DELA, Vector2(x, 27), str(ladder.coins), 17, BONE, 2) + 32.0
	_coin(Vector2(x, 25), 26)
	# список: что можно сделать, по строке на дело
	X0 = size.x * 0.43
	X1 = size.x - 48.0
	var y := 92.0
	var h := 62.0
	for n in PLAY.size():
		var r := Rect2(X0, y + n * h, X1 - X0, h)
		var on := n == 0
		if on: draw_rect(r, BONE)
		else: draw_rect(Rect2(X0, r.end.y - 1, X1 - X0, 1), Color(BONE, 0.0 if n == PLAY.size() - 1 else 0.22))
		var c := INK if on else BONE
		_text(DELA, Vector2(X0 + 22, r.get_center().y + 1), PLAY[n][0], 23, c, 1)
		_text(SOFIA, Vector2(X1 - 22, r.get_center().y + 1), PLAY[n][1], 20, Color(c, 0.75), 2)
	y += PLAY.size() * h + 34.0
	# про выбранное: одна мысль и одна кнопка
	var n_ := WeightLadder.crest(ladder.rank)
	_crest(ladder.rank, Vector2(X0 + 46, y + 50), 96)
	_text(DELA, Vector2(X0 + 112, y + 20), "%s лига %s" % [WeightLadder.LEAGUES[n_].get_slice(" ", 0), WeightLadder.ROMAN[ladder.rank % 3]], 20, BONE, 1)
	var bar := Rect2(X0 + 112, y + 46, 268, 8)
	draw_rect(bar, Color(BONE, 0.2))
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * 0.23, 8)), RED)
	_text(SOFIA, Vector2(X0 + 112, y + 78), "565 очков, до следующей ещё 85", 20, Color(BONE, 0.75), 1)
	var go := Rect2(X1 - 260, y + 6, 260, 84)
	draw_rect(go, RED)
	_text(DELA, go.get_center() + Vector2(0, 2), "В БОЙ", 42, BONE, 0)
	_text(SOFIA, Vector2(X1, size.y - 26), "Стрелки: выбрать     Enter: начать     Esc: выход", 18, Color(BONE, 0.55), 2)

func _home() -> void:
	if draft:
		_home_new()
		return
''',1)
open('weight/menu.gd','w').write(s)
p=open('weight/poster.gd').read()
p=p.replace('func pal() -> Dictionary: return PAPERS[paper]','var dim := 0.0\nfunc pal() -> Dictionary: return PAPERS[paper]',1).replace('Rect2(Vector2.ZERO, s * 1.5), pal().paper)\n	if hero','Rect2(Vector2.ZERO, s * 1.5), Color(pal().paper).darkened(dim))\n	if hero',1)
p=p.replace('Rect2(Vector2.ZERO, s * 1.5), pal().paper)','Rect2(Vector2.ZERO, s * 1.5), Color(pal().paper).darkened(dim))')
open('weight/poster.gd','w').write(p)
c=open('tools/cap/menu.gd').read(); i=c.index('		match a[0]:\n')
open('build/work/draftcap.gd','w').write(c.replace('		match a[0]:\n','		m.draft = true\n		match a[0]:\n',1))
