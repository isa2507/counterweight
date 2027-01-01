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
	ok("за новую ступень дают сундук, и ещё один за победу", l.chests == 2 and r.boxes == 1 and r.rank_to == 1, [l.chests, r.boxes])
	l.result(1, [], -1)
	ok("вторая победа подряд: ещё +5", l.points == 52 + 35, l.points)
	l = fresh({"points": 102, "rank": 3})
	l.result(8, [], -1)
	ok("ниже своей ступени не падаешь", l.points == 100 and l.rank == 3, l.points)
	l = fresh({"points": 250, "rank": 5})
	l.result(8, [], 0)
	ok("внутри ступени за последнее место минус 6", l.points == 244, l.points)
	l = fresh()
	l.result(5, [-1, -1], -1)
	ok("подмастерья: очки дают, трофеев и обид нет", l.points == 5 + WeightLadder.KILL * 2 and l.taken.max() == 0 and l.foe == -1, [l.points, l.taken, l.foe])
	ok("за каждое из восьми мест очков не больше, чем за место выше", range(7).all(func(i): return WeightLadder.PRIZE[i] > WeightLadder.PRIZE[i + 1] and WeightLadder.EARLY[i] >= WeightLadder.EARLY[i + 1]))
	ok("охота дороже пряток: четвёртое место с двумя выбитыми против второго без них", WeightLadder.PRIZE[3] + 2 * WeightLadder.KILL > WeightLadder.PRIZE[1])
	l = fresh({"points": 250, "rank": 5})
	l.result(2, [], -1, false)
	ok("отсиделся до второго места без единого удара: очков нет", l.points == 250, l.points)
	l = fresh({"taken": [4, 0, 0, 0, 0, 0, 0, 0], "points": 1080, "rank": 13})
	r = l.result(2, [0], -1)
	ok("пятый раз выбил - получи гири, шестой уже без них", r.beaten == [0] and l.coins == WeightLadder.TROPHY_COINS and l.result(2, [0], -1).coins == 0 and l.coins == WeightLadder.TROPHY_COINS, l.coins)
	l = fresh({"points": 1330, "rank": 14, "peak": 1330})
	r = l.result(1, [], -1)
	ok("«Легенда»: пять сундуков и 300 гирь", l.rank == WeightLadder.TOP and l.top() == -1 and r.boxes == 5 and l.chests == 6 and l.coins == 300, [l.rank, r.boxes, l.chests, l.coins])
	for n in 5: r = l.result(1, [], -1)
	ok("дальше сундук за каждую новую сотню", l.points > 1450 and l.peak == l.points and l.chests == 6 + 5 + (l.points - 1350) / 100, [l.points, l.chests])
	var was_ := l.chests
	l.points = 1390
	r = l.result(1, [], -1)
	ok("та же сотня второй раз не платит", r.laps == 0 and l.chests == was_ + 1, r.laps)
	# лиги
	var cups := {}
	for i in 15: cups[WeightLadder.league(i)] = cups.get(WeightLadder.league(i), 0) + 1
	ok("пять лиг по три ступени и «Легенда»", cups.size() == 5 and cups.values().all(func(k): return k == 3) and WeightLadder.LEAGUES.size() == 6 and WeightLadder.crest(WeightLadder.TOP) == 5 and WeightLadder.league(WeightLadder.TOP) == 4, cups)
	l = fresh({"points": 95, "rank": 2})
	ok("до Портовой лиги док закрыт", not l.has_arena(3) and not l.has_arena(2))
	r = l.result(1, [], -1)
	ok("Портовая лига открывает док, следующий бой сразу в доке", l.rank == 3 and l.has_arena(3) and l.arena == 3 and not l.has_arena(2), [l.rank, l.arena])
	l = fresh({"points": 530, "rank": 8})
	l.result(1, [], -1)
	ok("Полярная лига открывает Ледяную кузню", l.rank == 9 and WeightLadder.league(l.rank) == 3 and l.has_arena(4) and l.arena == 4, [l.rank, l.arena])
	var far := fresh()
	ok("кто уже выше Полярной лиги, у того кузня открыта сразу", far.unpack('{"points":900,"rank":8,"shop":false}') and far.has_arena(4))
	var all := {}
	for q in WeightLadder.RANKS:
		for g: Array in q[2]: if g[0] == "arena": all[g[1]] = all.get(g[1], 0) + 1
	ok("четыре арены, каждая один раз, и ни одной пустой ступени", all.size() == 4 and all.values().all(func(k): return k == 1) and WeightLadder.RANKS.slice(1).all(func(q: Array) -> bool: return not q[2].is_empty()), all)
	var moved := fresh()
	var same := true
	for n in 10:                                     # прежние десять рангов: очки целы, лига та же
		var pts: int = [0, 40, 100, 180, 280, 400, 540, 700, 880, 1080][n]
		moved = fresh()
		same = same and moved.unpack('{"points":%d,"rank":%d,"coins":9}' % [pts + 7, n]) and moved.points == pts + 7 and WeightLadder.league(moved.rank) == n / 2 and moved.coins == 9 and moved.points >= moved.floor_()
		var copy := fresh()
		same = same and copy.unpack(moved.pack()) and copy.rank == moved.rank and copy.peak == moved.points
	ok("старая запись встала на дорогу лиг в своей лиге, очки и гири целы", same)
	var old := fresh()
	ok("запись версии 5: Цех, открытый на 4-м ранге, остаётся в свободном бою, а за очки бьются в своём доке", old.unpack('{"points":200,"rank":3,"arena":2}') and old.shop and old.has_arena(2) and old.arena == 3)
	var again := fresh()
	ok("и после новой записи тоже", again.unpack(old.pack()) and again.has_arena(2))
	var low := fresh()
	ok("а новичку Цех раньше времени не открыт", low.unpack('{"points":120,"rank":2,"arena":2}') and not low.has_arena(2) and low.arena == 3)
	var now := fresh({"points": 200, "rank": 3})
	ok("у новой записи Цех открывает Механическая лига", low.unpack(now.pack()) and not low.has_arena(2))
	var home := true
	for n in 16:
		l = fresh({"rank": n, "points": WeightLadder.RANKS[n][0], "arena": 2})
		l.draw_next()
		var back := fresh()
		home = home and l.arena == WeightLadder.HOME[WeightLadder.league(n)] and l.has_arena(l.arena) and back.unpack(l.pack()) and back.arena == l.arena
	ok("бой за очки всегда на арене своей лиги, и она открыта", home)
	var early := fresh()
	ok("«Сердце горна» из записи до 20-й версии остаётся открытым", early.unpack('{"points":0,"rank":0,"arena":0}') and early.has_arena(0) and early.arena == 1 and low.unpack(early.pack()) and low.has_arena(0))
	ok("а новичку откроется с Обсидиановой лигой", not fresh().has_arena(0) and fresh({"rank": 12}).has_arena(0))
	# сундуки, гири и магазин
	l = fresh()
	ok("поражение без сундука, победа с сундуком", not l.result(2, [], -1).chest and l.chests == 0 and l.result(5, [], -1).chest == false and l.result(1, [], -1).chest and l.chests == 2)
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
	l.coins = WeightSkins.CRAFT + 5
	ok("способность за гири: твоя и сразу взята, второй раз не продаётся", l.buy_trick(20) and l.coins == 5 and l.trick == 20 and l.has_trick(20) and not l.buy_trick(20) and not l.buy_trick(3) and not l.buy_trick(22) and not l.buy_trick(-1))
	l.coins = 10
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
	ok("персонаж за 8-30 боёв, скин за 22-80", first_ / 300.0 > 8 and first_ / 300.0 < 30 and skin_ / 300.0 > 22 and skin_ / 300.0 < 80)
	if WeightView.PC:                                # способность: одна победа из восьми, без гарантии
		seed(5)
		var hits := 0
		var wins_ := 0
		for n in 400:
			var one := fresh()
			for m in 20:
				wins_ += 1
				one.grant()
				if WeightSkins.kind(one.open_chest()) == "trick": hits += 1
		ok("способность приходит в среднем раз в восемь побед, и после всех вещей тоже", absf(hits / float(wins_) * 8.0 - 1.0) < 0.10, hits / float(wins_) * 8.0)
		var bare := fresh()
		bare.trick = 4
		var back_ := fresh()
		ok("чужую способность из порченой записи не взять, свою запись помнит", back_.unpack(bare.pack()) and back_.trick == -1 and not back_.has_trick(4) and not back_.has_trick(-1))
		bare.skins = ["trick_4"]
		ok("выбранная способность переживает запись", back_.unpack(bare.pack()) and back_.trick == 4 and back_.has_trick(4))
		ok("у каждого соперника три свои способности, и все где-то встретятся", WeightLadder.RIVALS.all(func(r: Dictionary) -> bool: return r.feats.size() == 3 and r.feats.all(func(k: int) -> bool: return r.feats.count(k) == 1)) and range(Trick.NAMES.size()).all(func(k: int) -> bool: return WeightLadder.RIVALS.any(func(r: Dictionary) -> bool: return r.feats.has(k))))
		var fell := []
		fell.resize(Trick.NAMES.size())
		fell.fill(0)
		for n in 4400:
			var one := fresh()
			fell[WeightSkins.number(one.draw_lot())] += 1
		ok("первая способность: лотерея, у всех шанс равный", fell.min() > 150 and fell.max() < 250, fell)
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
		l = fresh({"rank": n % 16, "points": WeightLadder.RANKS[n % 16][0], "foe": (n % 9) - 1, "arena": n % 5})
		l.draw_next()
		var cast := WeightLadder.cast(n % 8, Array(l.next) + [-1, -1, -1, -1])
		for k in 3: if cast[k + 1] != WeightLadder.RIVALS[l.next[k]].hero and WeightLadder.RIVALS[l.next[k]].hero != n % 8: fair = false
		var three := {}
		for i in l.next: three[i] = true
		if three.size() != 3 or not l.has_arena(l.arena) or l.next.any(func(i): return WeightLadder.RIVALS[i].from > l.rank and i != l.foe): fair = false
	ok("всегда трое разных соперников по рангу, открытая арена, каждый в своём облике, если его не занял ты", fair)
	l = fresh({"points": 333, "rank": 6, "coins": 3, "taken": [1, 2, 3, 4, 5, 6, 7, 8]})
	var m := fresh()
	ok("запись читается обратно", m.unpack(l.pack()) and m.points == 333 and m.taken == l.taken and m.coins == 3)
	ok("порченая запись не роняет игру", not m.unpack("{чушь") and not m.unpack("") and not m.unpack("[1]") and m.unpack("{\"points\":5,\"rank\":99,\"next\":[9,-4,2],\"taken\":7,\"foe\":44}") and m.rank == 13 and m.next[0] == 7 and m.taken.size() == 8)
	for i in WeightLadder.RIVALS.size():
		var b := WeightBot.new(1, 1, 0.5)
		for k: String in WeightLadder.RIVALS[i].style:
			if not k in b: ok("характер %s понятен боту" % WeightLadder.RIVALS[i].name, false, k)
	# сколько боёв до вершины у того, кто выигрывает 40 %
	seed(1)
	var need := []
	for n in 200:
		l = fresh()
		while l.rank < WeightLadder.TOP:
			var place := 1 if randf() < 0.3 else randi_range(2, 8)
			l.result(place, [0] if randf() < 0.6 else [], 0 if place > 1 else -1)
		need.append(l.fights)
	need.sort()
	print("     (боёв до «Легенды» при 30 %% побед: %d, у половины от %d до %d)" % [need[100], need[50], need[150]])
	print("ИТОГ: всё прошло" if bad == 0 else "ИТОГ: ошибок %d" % bad)
	quit(mini(bad, 1))
