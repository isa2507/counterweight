extends SceneTree
## Проверка лестницы: godot --headless -s tests/weight_ladder.gd
var bad := 0
func ok(name: String, yes: bool, info = "") -> void:
	if not yes: bad += 1
	print("  да " if yes else "НЕТ  ", name, "" if yes else "  <- %s" % [info])

func fresh(change := {}) -> WeightLadder:
	var l := WeightLadder.new()
	l.keep = false
	for k in change: l.set(k, change[k])
	return l

func _init() -> void:
	var l := fresh()
	l.result(8, [], 1)
	ok("новичок за последнее место ничего не теряет", l.points == 0 and l.rank == 0)
	ok("обидчик приходит в следующий бой первым", l.foe == 1 and l.next[0] == 1 and l.next.size() == 3, l.next)
	var r := l.result(1, [1, 0], -1)
	ok("победа, двое выбитых и реванш: 30 + 14 + 8", l.points == 52 and l.rank == 1 and l.foe == -1, l.points)
	ok("за новый ранг дают гири", l.coins == WeightLadder.RANK_COINS and r.coins == l.coins and r.rank_to == 1, l.coins)
	l.result(1, [], -1)
	ok("вторая победа подряд: ещё +5", l.points == 52 + 35, l.points)
	l = fresh({"points": 182, "rank": 3})
	l.result(8, [], -1)
	ok("ниже своего ранга не падаешь", l.points == 180 and l.rank == 3, l.points)
	l = fresh({"points": 250, "rank": 3})
	l.result(8, [], 0)
	ok("внутри ранга за последнее место минус 6", l.points == 244, l.points)
	l = fresh()
	l.result(5, [-1, -1], -1)
	ok("подмастерья: очки дают, трофеев и обид нет", l.points == 5 + WeightLadder.KILL * 2 and l.taken.max() == 0 and l.foe == -1, [l.points, l.taken, l.foe])
	ok("за каждое из восьми мест очков не больше, чем за место выше", range(7).all(func(i): return WeightLadder.PRIZE[i] > WeightLadder.PRIZE[i + 1] and WeightLadder.EARLY[i] >= WeightLadder.EARLY[i + 1]))
	ok("охота дороже пряток: четвёртое место с двумя выбитыми против второго без них", WeightLadder.PRIZE[3] + 2 * WeightLadder.KILL > WeightLadder.PRIZE[1])
	l = fresh({"points": 250, "rank": 3})
	l.result(2, [], -1, false)
	ok("отсиделся до второго места без единого удара: очков нет", l.points == 250, l.points)
	l = fresh({"taken": [4, 0, 0, 0, 0, 0, 0, 0], "points": 1080, "rank": 9})
	r = l.result(2, [0], -1)
	ok("пятый раз выбил - получи гири, шестой уже без них", r.beaten == [0] and l.coins == WeightLadder.TROPHY_COINS and l.result(2, [0], -1).coins == 0 and l.coins == WeightLadder.TROPHY_COINS, l.coins)
	l = fresh({"points": 1070, "rank": 8})
	l.result(1, [], -1)
	l.result(1, [], -1)
	ok("вершина: дальше некуда, но ничего не ломается", l.rank == 9 and l.top() == -1)
	# лиги
	var cups := {}
	for i in 10: cups[WeightLadder.league(i)] = cups.get(WeightLadder.league(i), 0) + 1
	ok("пять лиг по два ранга", cups.size() == 5 and cups.values().all(func(k): return k == 2) and WeightLadder.LEAGUES.size() == 5, cups)
	l = fresh({"points": 95, "rank": 1})
	ok("до Портовой лиги док закрыт", not l.has_arena(3) and not l.has_arena(2))
	r = l.result(1, [], -1)
	ok("Портовая лига открывает док, следующий бой сразу в доке", l.rank == 2 and l.has_arena(3) and l.arena == 3 and not l.has_arena(2), [l.rank, l.arena])
	l = fresh({"points": 530, "rank": 5})
	l.result(1, [], -1)
	ok("Полярная лига открывает Ледяную кузню", l.rank == 6 and WeightLadder.league(l.rank) == 3 and l.has_arena(4) and l.arena == 4, [l.rank, l.arena])
	var far := fresh()
	ok("кто уже выше Полярной лиги, у того кузня открыта сразу", far.unpack('{"points":900,"rank":8,"shop":false}') and far.has_arena(4))
	var all := {}
	for q in WeightLadder.RANKS:
		for g: Array in q[3]: all["%s%d" % g] = all.get("%s%d" % g, 0) + 1
	ok("каждая награда лестницы одна и ровно раз", all.size() == 4 and all.values().all(func(k): return k == 1), all)
	var old := fresh()
	ok("запись версии 5: Цех, открытый на 4-м ранге, остаётся в свободном бою, а за очки бьются в своём доке", old.unpack('{"points":200,"rank":3,"arena":2}') and old.shop and old.has_arena(2) and old.arena == 3)
	var again := fresh()
	ok("и после новой записи тоже", again.unpack(old.pack()) and again.has_arena(2))
	var low := fresh()
	ok("а новичку Цех раньше времени не открыт", low.unpack('{"points":120,"rank":2,"arena":2}') and not low.has_arena(2) and low.arena == 3)
	var now := fresh({"points": 200, "rank": 3})
	ok("у новой записи Цех открывает 5-й ранг", low.unpack(now.pack()) and not low.has_arena(2))
	var home := true
	for n in 10:
		l = fresh({"rank": n, "points": WeightLadder.RANKS[n][1], "arena": 2})
		l.draw_next()
		var back := fresh()
		home = home and l.arena == WeightLadder.HOME[n / 2] and l.has_arena(l.arena) and back.unpack(l.pack()) and back.arena == l.arena
	ok("бой за очки всегда на арене своей лиги, и она открыта", home)
	var early := fresh()
	ok("«Сердце горна» из записи до 20-й версии остаётся открытым", early.unpack('{"points":0,"rank":0,"arena":0}') and early.has_arena(0) and early.arena == 1 and low.unpack(early.pack()) and low.has_arena(0))
	ok("а новичку откроется с Обсидиановой лигой", not fresh().has_arena(0) and fresh({"rank": 8}).has_arena(0))
	# сундуки, гири и магазин
	l = fresh()
	ok("поражение без сундука, победа с сундуком", not l.result(2, [], -1).chest and l.chests == 0 and l.result(1, [], -1).chest and l.chests == 1)
	ok("чужого персонажа не надеть, свой с самого начала", not l.has_hero(1) and not l.has_ball(1) and l.has_hero(0) and l.has_ball(0))
	seed(3)
	l = fresh({"chests": 6000})
	var got := []
	var bare_ := 0
	var before := 0
	while l.chests > 0:
		before = l.coins
		var what := l.open_chest()
		if WeightSkins.kind(what) == "trick": got.append(what)
		elif WeightSkins.kind(what) != "coins" or l.coins - before != WeightSkins.number(what) or l.coins == before: bare_ += 1
	ok("сундуков можно накопить сколько угодно, пустых не бывает, способности не повторяются", bare_ == 0 and got.size() == WeightSkins.crafts().size() and got.all(func(w: String) -> bool: return got.count(w) == 1) and l.open_chest() == "", [bare_, got.size()])
	var middle := l.coins / float(6000 - got.size())
	ok("в среднем в сундуке 28 гирь", absf(middle - 28.0) < 1.5, middle)
	l = fresh({"chests": 7})
	var sum := l.open_all()
	ok("все разом: отдано столько же, сколько легло на счёт", sum[0] == 7 and sum[1] == l.coins and l.chests == 0 and sum[2].size() == l.skins.size() and l.open_all() == [0, 0, []], sum)
	l = fresh({"coins": 149})
	ok("не хватает гири: не продаётся и счёт цел", not l.buy(1) and l.coins == 149 and not l.has_hero(1))
	l.coins = 160
	ok("покупка: персонаж с ядром твой и сразу надет, второй раз не продаётся", l.buy(1) and l.coins == 10 and l.has_hero(1) and l.has_ball(1) and l.hero == 1 and l.ball == 1 and not l.buy(1) and not l.buy(0) and not l.buy(99) and l.coins == 10)
	l.ball = 0
	var kept := fresh()
	ok("покупка и смешанное ядро переживают запись", kept.unpack(l.pack()) and kept.hero == 1 and kept.ball == 0 and kept.coins == 10 and kept.has_hero(1))
	ok("у восьми бойцов восемь разных листов, имён и ядер", range(8).all(func(i: int) -> bool: return Heroes.WHO.filter(func(q: Dictionary) -> bool: return q.name == Heroes.WHO[i].name or q.ball == Heroes.WHO[i].ball or q.file == Heroes.WHO[i].file).size() == 1))
	var differ := true
	for mine in 8:
		for n in 40:
			var line := range(8)
			line.shuffle()
			var cast := WeightLadder.cast(mine, line.slice(0, 3) + [-1, -1, -1, -1])
			differ = differ and cast.size() == 8 and cast[0] == mine and cast.all(func(i: int) -> bool: return cast.count(i) == 1)
	ok("в бою восемь разных бойцов, кем бы ты ни вышел", differ)
	# запись до версии 30: вещи прежних бойцов становятся гирями, способности остаются
	l = fresh()
	var was := '{"points":180,"rank":3,"taken":[5,7,1,0,0,0,0,0],"helm":1,"core":2,"skins":["suit_1","cloth_4","metal_5","trick_3"],"chests":4,"sure":1,"trick":3}'
	ok("старая запись: за ранги, трофеи и вещи пришли гири, способность и сундуки целы", l.unpack(was) and l.coins == 3 * WeightLadder.RANK_COINS + 2 * WeightLadder.TROPHY_COINS + 3 * WeightLadder.OLD_COINS and l.skins == ["trick_3"] and l.trick == 3 and l.chests == 4 and l.hero == 0, [l.coins, l.skins, l.chests])
	kept = fresh()
	ok("перевод в гири один раз", kept.unpack(l.pack()) and kept.coins == l.coins)
	ok("гири словами", WeightSkins.coins(1) == "1 гиря" and WeightSkins.coins(3) == "3 гири" and WeightSkins.coins(12) == "12 гирь" and WeightSkins.coins(25) == "25 гирь" and WeightSkins.coins(101) == "101 гиря")
	# темп: сколько боёв до первого персонажа и до первого скина у того, кто выигрывает каждый шестой бой
	var first_ := 0
	var skin_ := 0
	for n in 300:
		var one := fresh()
		var fights_ := 0
		var had := false
		while one.coins < 400:
			fights_ += 1
			var place := 1 + randi() % 6
			one.result(place, [randi() % 8] if randi() % 2 == 0 else [], -1)
			one.open_all()
			if not had and one.coins >= 150:
				had = true
				first_ += fights_
		skin_ += fights_
	print("  темп: на персонажа %.0f боёв, на скин %.0f" % [first_ / 300.0, skin_ / 300.0])
	ok("персонаж за 10-30 боёв, скин за 30-80", first_ / 300.0 > 10 and first_ / 300.0 < 30 and skin_ / 300.0 > 30 and skin_ / 300.0 < 80)
	if WeightView.PC:                                # способность: одна победа из двенадцати, без гарантии
		seed(5)
		var hits := 0
		var wins_ := 0
		for n in 400:
			var one := fresh()
			for m in 20:
				wins_ += 1
				one.grant()
				if WeightSkins.kind(one.open_chest()) == "trick": hits += 1
		ok("способность приходит в среднем раз в двенадцать побед, и после всех вещей тоже", absf(hits / float(wins_) * 12.0 - 1.0) < 0.10, hits / float(wins_) * 12.0)
		var bare := fresh()
		bare.trick = 4
		var back_ := fresh()
		ok("чужую способность из порченой записи не взять, свою запись помнит", back_.unpack(bare.pack()) and back_.trick == -1 and not back_.has_trick(4) and not back_.has_trick(-1))
		bare.skins = ["trick_4"]
		ok("выбранная способность переживает запись", back_.unpack(bare.pack()) and back_.trick == 4 and back_.has_trick(4))
		ok("у каждого соперника две свои способности, и все двенадцать где-то встретятся", WeightLadder.RIVALS.all(func(r: Dictionary) -> bool: return r.feats.size() == 2 and r.feats[0] != r.feats[1]) and range(Trick.NAMES.size()).all(func(k: int) -> bool: return WeightLadder.RIVALS.any(func(r: Dictionary) -> bool: return r.feats.has(k))))
		var fell := []
		fell.resize(12)
		fell.fill(0)
		for n in 2400:
			var one := fresh()
			fell[WeightSkins.number(one.draw_lot())] += 1
		ok("первая способность: лотерея, у всех двенадцати шанс равный", fell.min() > 150 and fell.max() < 250, fell)
		var first := fresh()
		var drew := first.owed()
		var what_ := first.draw_lot()
		ok("лотерея одна: способность сразу выбрана, второй раз не дают", drew and first.trick == WeightSkins.number(what_) and first.skins == [what_] and not first.owed() and first.draw_lot() == "")
		ok("после записи лотерея не повторяется", back_.unpack(first.pack()) and not back_.owed() and back_.trick == first.trick)
		first = fresh()
		first.unlock(true)
		ok("пока в мастерской всё открыто, лотереи нет", not first.owed())
	l = fresh()
	for n in 40: l.grant()
	ok("сорок побед - сорок сундуков", l.chests == 40)
	l.open_chest()
	var twin := fresh()
	ok("сундуки, гири и вещи переживают запись", twin.unpack(l.pack()) and twin.chests == 39 and twin.coins == l.coins and twin.trick == l.trick and twin.skins == l.skins)
	twin = fresh()
	ok("чужой персонаж из порченой записи не надевается, незнакомое не теряется", twin.unpack('{"points":5,"coins":-7,"hero":3,"ball":99,"skins":["wing_4",7,null],"chests":-3}') and [twin.hero, twin.ball, twin.coins, twin.chests] == [0, 0, 0, 0] and twin.skins == ["wing_4"] and JSON.parse_string(twin.pack()).skins == ["wing_4"], [twin.hero, twin.ball, twin.coins, twin.skins, twin.chests])
	var fair := true
	for n in 300:
		l = fresh({"rank": n % 10, "points": WeightLadder.RANKS[n % 10][1], "foe": (n % 9) - 1, "arena": n % 5})
		l.draw_next()
		var cast := WeightLadder.cast(n % 8, Array(l.next) + [-1, -1, -1, -1])
		for k in 3: if cast[k + 1] != WeightLadder.RIVALS[l.next[k]].hero and WeightLadder.RIVALS[l.next[k]].hero != n % 8: fair = false
		var three := {}
		for i in l.next: three[i] = true
		if three.size() != 3 or not l.has_arena(l.arena) or l.next.any(func(i): return WeightLadder.RIVALS[i].from > l.rank and i != l.foe): fair = false
	ok("всегда трое разных соперников по рангу, открытая арена, каждый в своём облике, если его не занял ты", fair)
	l = fresh({"points": 333, "rank": 4, "coins": 3, "taken": [1, 2, 3, 4, 5, 6, 7, 8]})
	var m := fresh()
	ok("запись читается обратно", m.unpack(l.pack()) and m.points == 333 and m.taken == l.taken and m.coins == 3)
	ok("порченая запись не роняет игру", not m.unpack("{чушь") and not m.unpack("") and not m.unpack("[1]") and m.unpack("{\"points\":5,\"rank\":99,\"next\":[9,-4,2],\"taken\":7,\"foe\":44}") and m.rank == 9 and m.next[0] == 7 and m.taken.size() == 8)
	for i in WeightLadder.RIVALS.size():
		var b := WeightBot.new(1, 1, 0.5)
		for k: String in WeightLadder.RIVALS[i].style:
			if not k in b: ok("характер %s понятен боту" % WeightLadder.RIVALS[i].name, false, k)
	# сколько боёв до вершины у того, кто выигрывает 40 %
	seed(1)
	var need := []
	for n in 200:
		l = fresh()
		while l.rank < 9:
			var place := 1 if randf() < 0.3 else randi_range(2, 8)
			l.result(place, [0] if randf() < 0.6 else [], 0 if place > 1 else -1)
		need.append(l.fights)
	need.sort()
	print("     (боёв до «Чемпиона» при 30 %% побед: %d, у половины от %d до %d)" % [need[100], need[50], need[150]])
	print("ИТОГ: всё прошло" if bad == 0 else "ИТОГ: ошибок %d" % bad)
	quit(mini(bad, 1))
