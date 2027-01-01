class_name WeightBot
extends RefCounted
## Бот выдаёт такой же ввод, как игрок: стик, бросок с прицелом, отбор, «К ядру», рывок. Целится с ошибкой, видит угрозу с задержкой.

const U := Weight.U
var W := 15
var H := 9
var me := 0
var skill := 0.6
var doze := false                # прозевал замах великана
var nod := false                 # и событие арены
var rng := RandomNumberGenerator.new()
var react := 20               # тиков до ответа на угрозу
var press := false
var aim := 0                  # куда сейчас повёрнут прицел
var miss := 0                 # ошибка этого броска
var sleep := 0                # пауза между бросками
var want := 1                 # до какой силы раскручивает
var job := -1                 # направление ящика, который решил сломать
var job_lv := 1               # какая сила для него нужна
var quick := 0                # идёт быстрый тап
var jump := false             # нажал «К ядру»
## Характер: у каждого соперника свой, сила при этом одна на всех (skill).
var greed := 1.0              # тянет к ящикам и усилениям
var rush := 1.0               # тянет к врагу
var gap := 0.0                # насколько дальше обычного держится, клеток
var sly := 1.0                # как часто обманывает ложным замахом
var load_ := [1.0, 1.0, 1.0]  # как часто выбирает силу 1, 2, 3
var brave_ := 0.0             # прибавка к решимости отбирать
var parry_ := 0.0             # и сбивать чужое ядро своим
var leaps := 0.25             # как часто летит к ядру; больше 3 - летит при любом случае
var yanks := 0.3              # как часто бьёт рывком; больше 3 - сам заходит так, чтобы враг оказался между ним и ядром
var hurry := 1.0              # усиленный жаром бросает чаще
var pause := 1.0              # передышка между бросками
var calm_ := 1.0              # и насколько она длиннее в большом бою: удары реже, зато каждый важен
var alarm := -99              # когда последний раз видел угрозу
var taps := false             # для замеров: бьёт только тапом
var pulls := true             # для замеров: подтягивается ли
var steady := 0               # сколько тиков враг уже на прицеле
var seen := {}
var thrown := 0               # сколько бросков уже сделал
var thrown_at := 0            # и когда был последний
var brave := {}               # решил ли отбирать это ядро
var parry := {}               # решил ли сбить его своим
var duck := {}                # решил ли уйти от него рывком
var dashes := true            # для замеров: рвётся ли
var lunge_at := 90            # раньше этого тика рывок бережёт для защиты
var parries := true           # для замеров: сбивает ли ядра
var dist := PackedInt32Array()
var from := PackedInt32Array()
var goal := -1
var plan := 0
var hot := {}                 # клетки, которые накроет взрыв
var side := 1
var picks := true             # для замеров: собирает ли усиления
var grabs := true
var calm := false             # разминка: бродит и не нападает
var heavy := false            # учебный соперник бьёт сильно: учим уходить рывком
var honest := false           # в обучении ни толчков, ни обмана
var tutor := false            # разминка: иногда бросает в игрока слабо, чтобы он учился отбору
# PC: наблюдения, а не знание будущего ввода. Ошибка и время перехвата выбраны один раз для каждого видимого броска.
var pc := false
var guard_lead := {}
var guard_miss := {}
var parry_miss := {}
var guard_till := 0           # до какого тика держит блок
var lost_target := 0
var _target_id := -1
# ПК: направление/уязвимость соперника наблюдаем с задержкой реакции.
# Снимок каждые 3 тика, а не чтение только что нажатыx чужих кнопок.
enum { SX, SY, SVX, SVY, SHP, SSAFE, SHOLD, SHOME, SOPEN, STIED, SRECOVER, SDASH_CD, SSHIELD, SKNOCK, SDASH, SGUARD, SGAP }
var _frames: Array = []
var _observed: Array = []
var _observed_at := -99
var _threat_stamp := {}
var _recall_enemy := -1
var _recall_since := -1
var _recall_check := -99
var bank_plans := 0               # счётчик для замеров
var recall_plans := 0
var hunt := false                 # охотится на великана
var hunt_at := 0                  # когда решит заново
var brace := -1                   # решение по этому топоту: 1 - успеет увернуться, 0 - прозевает, -1 - ещё не видел
var exchange_at := 0             # последний настоящий боевой обмен, не бросок по ящику

func _init(id: int, s: int, k: float) -> void:
	me = id
	skill = k
	rng.seed = s
	react = int(lerpf(32, 10, k))
	side = 1 if rng.randf() < 0.5 else -1
	sleep = rng.randi_range(20, 60)
	_mood()

func _mood() -> void:
	if pc: lie_at = rng.randi_range(18, 62)      # обманывает то сразу, то когда удар уже созрел
	want = _strength([1.0 * load_[0], 1.7 * load_[1], (0.5 + 1.2 * skill) * load_[2] * (DEADLY if pc else 1.0)])
	miss = int(rng.randfn(0.0, lerpf(200, 25, skill)))

## На компьютере третья сила убивает и копится втрое дольше: замахиваются на неё редко.
const DEADLY := 0.15

## Сила следующего броска по весам для 1, 2 и 3.
func _strength(w: Array) -> int: return 1 + rng.rand_weighted(w)

## Две способности: в каждую минуту думает об одной, раз в треть секунды о другой. Бой при этом не трогает.
func think(sim: Weight) -> Array:
	var p := sim.players[me]
	if p.spare < 0 or not p.alive: return _think(sim)
	var busy := p.armed > 0 or p.casting > 0 or p.mirror > 0 or p.rush > 0
	var n: int = p.slot if busy else (sim.tick / 20 + me) % 2
	var out: Array = Trick.peek(p, n, _think.bind(sim))
	if out.size() > 7 and out[7] > 0: out[7] += 4 * n
	return out

func _think(sim: Weight) -> Array:
	var p := sim.players[me]
	if not p.alive:
		return Weight.NONE
	W = sim.W
	H = sim.H
	pc = bool(sim.rules.get("desktop", false))
	if pc:
		calm_ = 1.6 if sim.PLAYERS == 8 and sim.duel == 0 else 1.0
		_observe(sim)
		for e: Dictionary in sim.events:
			if e.e in ["hit","clash","perfect"] and (e.get("p",-1)==me or e.get("by",-1)==me or e.get("q",-1)==me):
				exchange_at=sim.tick
			if e.e == "giant_wind": doze = rng.randf() < 0.55 * (1.0 - skill)      # загляделся: этот замах заметит поздно
			elif e.e == "omen": nod = rng.randf() < 0.60 * (1.0 - skill)
	sleep = maxi(0, sleep - 1)
	if sim.giant != null: _mark(sim, p)
	else: hunt = false
	hurry = 100.0 / float(sim.rules.heat_up[p.up[Weight.HEAT]])
	plan -= 1
	var here := sim.cell(p.x, p.y)
	if (plan <= 0 or here == goal) and sim.tick % sim.PLAYERS == me:      # тяжёлый расчёт в один кадр делает только один бот
		plan = 12
		_danger(sim)
		_flood(sim, here)
		goal = _spot(sim, p) if tutor else _stalk(sim, here) if hunt and not hot.has(here) else _choose(sim, p, here)
	var go := _follow(sim, p, here)
	if calm and not tutor:
		return [int(go.x * 45), int(go.y * 45), 0, -1, 0, 0, 0]
	if tutor:
		_lesson(sim, p)
		if pc and here == goal:                      # путь броска проверен из середины клетки: сбоку он может задеть ящик
			var mid := Vector2(sim.mid(here).x - p.x, sim.mid(here).y - p.y)
			if mid.length() > 1200.0: go = mid.normalized()
		if pc and (press or p.core >= 0): go=Vector2.ZERO # учебная подача из понятной неподвижной стойки
		return [int(go.x * 60), int(go.y * 60), int(press), aim, 0, 0, 0]
	var foe := _focus(sim, p) if pc else _nearest(sim, p)
	if pc and yanks > 3.0 and skill >= 0.55 and foe != null:
		var line_move := _return_position(sim,p,foe)
		if line_move != Vector2.ZERO: go = line_move
	_hands(sim, p, foe)
	var grab := 0
	var dash := 0
	var c := _threat(sim, p)
	if c != null:
		alarm = sim.tick
		var away := Vector2(c.x - p.x, c.y - p.y)
		if pc and c.hits() and brave.get(c.id, false) and (p.core < 0 or p.core == me and (c.power >= 2 or sim.level(sim.cores[me].heat) < 2)) and (p.grab_cd == 0 or p.grab > 0) and p.open == 0 and p.dash == 0 and p.pull == 0:
			# Стойка перехвата. Прицел в видимое ядро с постоянной ошибкой на этот бросок.
			go = Vector2.ZERO
			press = false
			jump = false
			aim = (sim.guard_angle(p, c) + int(guard_miss.get(c.id, 0))) & (Weight.N - 1)
			var entry := _impact(p, c, Weight.CR + Weight.PR + int(sim.rules.grab_reach))
			if p.grab == 0 and entry >= 0 and entry <= float(guard_lead.get(c.id, 4)):
				grab = 1
				guard_till = sim.tick + int(entry) + 8
			# Если ядро пройдёт мимо даже радиуса перехвата — не стой зря.
			if entry < 0 and p.grab == 0: go = _aside(sim, p, c, Vector2(c.vx, c.vy))
		elif not pc and brave.get(c.id, false) and p.core < 0 and p.grab_cd == 0:
			go = away.normalized() * 0.4
			var v := maxf(1.0, Vector2(c.vx, c.vy).length())
			if (away.length() - 8100) / v <= rng.randfn(2.0, lerpf(6.0, 1.6, skill)): grab = 1
		else:
			go = _aside(sim, p, c, Vector2(c.vx, c.vy))
			if parry.get(c.id, false) and c.state == Weight.FLY and _counter(sim, p, c): go = Vector2.ZERO
			elif c.hits() and duck.get(c.id, false):
				if pc:
					var enter := _impact(p,c,Weight.CR+Weight.PR)
					# Не тратим рывок, если одного шага вбок уже хватает.
					if enter >= 0.0 and enter <= float(sim.rules.dash)+2.0 and _escape_score(sim,p,c,go,enter+5.0) < Weight.CR+Weight.PR+700:
						dash = 1
				elif (away.length() - 6600.0) / maxf(1.0, Vector2(c.vx, c.vy).length()) < 9.0: dash = 1
	elif p.forge == Weight.SPEED and foe != null and foe.safe < 4 and rng.randf() < 0.15 * skill + 0.03:      # Таран: влететь во врага
		var d := Vector2(foe.x - p.x, foe.y - p.y)
		if d.length() < 21000 and sim.can_dash(p):
			go = d.normalized()
			dash = 1
	if pc and dash == 0 and grab == 0 and foe != null and _lunges(sim, p, foe, c):
		dash = 1
		if c == null: go = (_position(sim, foe) - Vector2(p.x, p.y)).normalized()
	if sim.giant != null and dash == 0 and grab == 0:
		match _brace(sim, p):
			1:
				dash = 1
				var g := sim.giant
				go = Vector2(p.x - (g.tx if g.state == Giant.FIST else g.x), p.y - (g.ty if g.state == Giant.FIST else g.y)).normalized()
				if go == Vector2.ZERO: go = Vector2.RIGHT
			2:
				grab = 1
				press = false
				guard_till = sim.tick + 20
				aim = Weight.angle(sim.giant.x - p.x, sim.giant.y - p.y)
	if sim.rules.block and p.grab > 0 and sim.tick < guard_till: grab = 1
	if pc and not honest and int(sim.rules.bash[1]) > 0 and foe != null and dash == 0 and p.dash == 0 and p.open == 0 and p.fall == 0 and p.casting == 0:
		var said := _shield_play(sim, p, foe, c)
		if said > 0:
			grab = said
			press = false
			jump = false
			aim = Weight.angle(foe.x - p.x, foe.y - p.y)
			if ram_way >= 0: aim = ram_way
	if p.grab > 0 and ram_way >= 0: aim = ram_way
	elif p.grab == 0 and grab == 0: ram_way = -1
	if sim.tick < lie_till and p.core == me:            # ложный замах: сбросил правой кнопкой и сразу отпустил её
		grab = 1
		press = false
	var trick := false
	if (not sim.tricks.is_empty() or not sim.rules.tricks.is_empty()) and dash == 0 and grab == 0:
		var slip := _slip(sim, p)
		if slip == 1:
			dash = 1
			go = _slip_way
		elif slip == 2:
			grab = 1
			press = false
			guard_till = sim.tick + 14
			aim = trick_aim
	if p.trick >= 0:
		trick = _ability(sim, p, foe, c)
		if trick and (not Trick.loads(p.trick) or sim.cores[me].state == Weight.HOME) or p.mirror > 0:
			grab = 0
			dash = 0
	if dash == 1:
		var way := _dive(sim, p, go) if dashes and sim.can_dash(p) else Vector2.ZERO
		if way == Vector2.ZERO: dash = 0
		else: go = way
	var eyes := aim
	if pc and p.core < 0 and not press and grab == 0 and p.grab == 0: eyes = _look(sim, p, foe, go)
	if trick and (not Trick.loads(p.trick) or sim.cores[me].state == Weight.HOME) or p.casting > 0: eyes = trick_aim
	return [int(go.x * 100), int(go.y * 100), int(press), eyes, grab, int(jump), dash, int(trick) * (2 if trick_lie else 1), trick_far]

# ---------- щит: толчок и обман ----------
var lie_at := 30
var lie_till := 0             # показывает ложный замах
var ram_way := -1             # откуда ждёт таран

## 0 - ничего, 1 - поднять щит, 2 - толкнуть. Толкает вплотную, а на чужой замах иногда поднимает щит зря: на это его и ловят.
func _shield_play(sim: Weight, p: Weight.Player, foe: Weight.Player, c: Weight.Core) -> int:
	if int(sim.rules.ram_held) > 0 and p.grab == 0 and p.grab_cd == 0 and p.bare == 0 and p.core < 0 and p.pull == 0 and not p.hook:
		for q in sim.players:                           # рядом горит чужой таран: встретить его щитом
			if q.id == me or not q.alive or not (q.ramming or q.forge == Weight.SPEED and q.dash_cd < 12) or not sim.near(p, q.x, q.y, 34000 if q.ramming else 24000): continue
			if _once("r%d:%d" % [q.id, sim.tick / 26], 0.10 + 0.55 * skill):
				guard_till = sim.tick + 20
				ram_way = Weight.angle(q.x - p.x, q.y - p.y)
				return 1
	var close := sim.near(p, foe.x, foe.y, int(sim.rules.bash[1]) - 1500) and foe.safe == 0 and foe.dash == 0 and foe.fall == 0
	var soon := _impact(p, c, Weight.CR + Weight.PR) if c != null and c.hits() else -1.0
	if p.grab > 0:
		if p.punch == 0 and soon < 0.0 and _crate_shot(sim, p, foe): return 2
		if close and p.punch == 0 and (soon < 0.0 or soon > 8.0) and _once("b%d" % (sim.tick + p.grab), 0.20 + 0.55 * skill): return 2
		return 0
	if p.grab_cd > 0 or p.bare > 0 or p.core >= 0 or p.pull > 0 or p.hook or c != null: return 0
	if _crate_shot(sim, p, foe) and _once("s%d" % (sim.tick / 30), 0.10 + 0.50 * skill):
		guard_till = sim.tick + 12
		return 1
	if close and (foe.core >= 0 or foe.grab > 0) and _once("i%d" % (sim.tick / 24), 0.08 + 0.34 * skill):
		guard_till = sim.tick + 12
		return 1
	var q := sim.cores[foe.id]
	if foe.core != foe.id or q.wound < react or p.wear > 1 or not sim.near(p, foe.x, foe.y, 42000): return 0
	if absi(Weight.turn(Weight.angle(p.x - foe.x, p.y - foe.y) - foe.way())) > 170: return 0
	var ripe := q.wound - int(sim.rules.steps[1]) / int(sim.rules.heat)      # столько назад чужой замах созрел до сильного
	var late := ripe >= react and ripe <= react + 2
	if not late and q.wound > react + 2: return 0        # щит поднимает дважды: на самый замах и когда он созрел
	if _once("w%d:%d:%d" % [foe.id, sim.tick - q.wound, int(late)], lerpf(0.34, 0.20, skill) if late else lerpf(0.56, 0.34, skill)):
		guard_till = sim.tick + rng.randi_range(16, 44)
		return 1
	return 0

## Передо мной ящик, а за ним на той же линии враг.
func _crate_shot(sim: Weight, p: Weight.Player, foe: Weight.Player) -> bool:
	var dx := foe.x - p.x
	var dy := foe.y - p.y
	if mini(absi(dx), absi(dy)) > 7000 or maxi(absi(dx), absi(dy)) > 48000 or foe.dash > 0 or foe.safe > 20: return false
	var what := Trick.sled(sim, p, Weight.angle(dx, dy))
	if what.is_empty(): return false
	var m := sim.mid(what[0])
	return sim.cast(m.x, m.y, foe.x - m.x, foe.y - m.y, {what[0]: true}).x > Weight.T1

# ---------- способности ----------
var trick_at := 0             # раньше этого о своей способности не думает
var trick_aim := 0
var trick_far := 0           # и как далеко бросает под курсор, в полклетках по 2000
var trick_lie := false       # нажал понарошку
var _said := {}               # решения, принятые один раз: поймёт ли двойника, заметит ли капкан, успеет ли от крюка
var _slip_way := Vector2.ZERO

func _once(key: String, chance: float) -> bool:
	if not _said.has(key): _said[key] = rng.randf() < chance
	return _said[key]

static func _name(sim: Weight, q: Dictionary) -> String: return "%d:%d:%d" % [q.k, q.by, sim.tick - int(q.t)]

## Поверил ли двойнику: слабый почти всегда, опытный замечает, что ядра нет.
func _fooled(sim: Weight, q: Weight.Player) -> Dictionary:
	if q.id == me: return {}
	for o: Dictionary in sim.tricks:
		if int(o.k) == Trick.DECOY and int(o.by) == q.id and _once(_name(sim, o), 0.90 - 0.62 * skill): return o
	return {}

## Летит чужой крюк или осколок веера: 1 - рывок вбок, 2 - блок, 0 - ничего.
func _slip(sim: Weight, p: Weight.Player) -> int:
	for o in sim.players:                          # под ногами чужая цепь, и по ней сейчас побежит ток
		if o.trick != Trick.ZAP or o.casting <= 0 or o.id == me or not o.alive or Trick.CAST[Trick.ZAP] - o.casting < mini(react, 9) - 3 or not sim.can_dash(p): continue
		var c := sim.cores[o.id]
		if Trick._gap(o.x, o.y, c.x, c.y, p.x, p.y) > Trick.ZAP_R + 1500 or not _once("z%d:%d" % [o.id, o.uses], 0.10 + 0.55 * skill): continue
		var w := Vector2(c.x - o.x, c.y - o.y).normalized()
		_slip_way = w.orthogonal() * (1.0 if w.cross(Vector2(p.x - o.x, p.y - o.y)) >= 0 else -1.0)
		return 1
	for o in sim.players:                          # бежит схватить; ложный замах от настоящего не отличить
		if o.id == me or not o.alive or o.load_ >= 0 or not (o.rush > 0 or o.casting > 0 and o.casting < 5 and o.trick in [Trick.CARRY, Trick.HOOK, Trick.LINK]): continue
		var v := Vector2.from_angle(o.cast_a * TAU / Weight.N)
		var d := Vector2(p.x - o.x, p.y - o.y)
		if d.dot(v) < 0 or d.dot(v) > (26000 if o.trick == Trick.CARRY else 56000) or absf(d.cross(v)) > 8000: continue
		if not _once("c%d:%d:%d" % [o.id, o.uses, int(o.sham)], (0.15 + 0.55 * skill) if o.rush > 0 else 0.05 + 0.25 * skill): continue
		trick_aim = Weight.angle(o.x - p.x, o.y - p.y)
		_slip_way = v.orthogonal() * (1.0 if v.cross(d) < 0 else -1.0)
		if sim.can_dash(p): return 1
		if p.core < 0 and p.grab_cd == 0 and p.open == 0 and p.pull == 0: return 2
	for q: Dictionary in sim.tricks:
		if not int(q.k) in [Trick.HOOK, Trick.LINK, Trick.TRIPLE] or int(q.by) == me or q.has("to"): continue
		if int(q.t) + int(Trick.CAST.get(int(q.k), 0)) < react: continue
		var v := Vector2.from_angle(int(q.a) * TAU / Weight.N)
		var d := Vector2(p.x - int(q.x), p.y - int(q.y))
		if d.dot(v) < 0 or d.dot(v) > 24000 or absf(d.cross(v)) > 6000: continue
		if not _once(_name(sim, q), 0.10 + 0.60 * skill): continue
		trick_aim = Weight.angle(int(q.x) - p.x, int(q.y) - p.y)
		_slip_way = v.orthogonal() * (1.0 if v.cross(d) < 0 else -1.0)
		var shut := p.core < 0 and p.grab_cd == 0 and p.open == 0 and p.pull == 0
		if shut and (not sim.can_dash(p) or _once(_name(sim, q) + "b", 0.5)): return 2
		if sim.can_dash(p): return 1
	return 0

## Куда целить крюк: замах виден, поэтому упреждение берётся и на него.
func _hook_aim(sim: Weight, p: Weight.Player, foe: Weight.Player) -> int:
	var state := _state(sim, foe)
	var to := _position(sim, foe)
	var v := Vector2(state[SVX], state[SVY]) * clampf(skill * 1.1, 0, 1)
	var speed_ := float(Weight.per(Trick.DART[p.trick]) if Trick.DART.has(p.trick) else Trick.RUSH_V if p.trick == Trick.CARRY else 3000 if Trick.TOSS.has(p.trick) else Weight.per(Trick.FLY_[p.trick]))
	var t := p.casting + to.distance_to(Vector2(p.x, p.y)) / speed_
	var d := _project(sim, to, v, t) - Vector2(p.x, p.y)
	return (Weight.angle(int(d.x), int(d.y)) + int(miss * 0.6)) & (Weight.N - 1)

func _clear(sim: Weight, p: Weight.Player, to: Vector2) -> bool:
	return sim.cast(p.x, p.y, int(to.x) - p.x, int(to.y) - p.y).x > Weight.T1

## Метка, заряд и первый люк ждут второго нажатия.
func _second(sim: Weight, p: Weight.Player, foe: Weight.Player, c: Weight.Core, q: Dictionary) -> bool:
	if sim.tick < trick_at: return false
	trick_at = sim.tick + 4
	match p.trick:
		Trick.CHARGE:
			for o in sim.players:
				var at := _position(sim, o)
				if o.alive and o.id != me and o.safe == 0 and at.distance_to(Vector2(q.x, q.y)) < Trick.CHARGE_R - 3000: return rng.randf() < 0.12 + 0.5 * skill
		Trick.MARK:
			trick_aim = p.face
			var eta := _impact(p, c, Weight.CR + Weight.PR) if c != null and c.hits() else -1.0
			if hot.has(sim.cell(q.x, q.y)) or Vector2(p.x - q.x, p.y - q.y).length() < 12000: return false
			if eta >= 0.0 and eta < 14.0: return rng.randf() < 0.15 + 0.5 * skill
			return sim.cores[me].state != Weight.HOME and sim.cores[me].state != Weight.HOLD and q.t > 40 and rng.randf() < 0.10
		Trick.HATCH:
			if foe == null: return false
			var to := _position(sim, foe)
			trick_aim = Weight.angle(int(to.x) - p.x, int(to.y) - p.y)
			trick_far = int(to.distance_to(Vector2(p.x, p.y)) / 2000)
			return rng.randf() < 0.2
	return false

## Пора ли нажать. Смотрит только на то, что видно на экране; думает несколько раз в секунду.
func _ability(sim: Weight, p: Weight.Player, foe: Weight.Player, c: Weight.Core) -> bool:
	trick_lie = false
	if p.casting > 0:
		if foe != null and (Trick.DART.has(p.trick) or Trick.loads(p.trick) or p.trick == Trick.CARRY): trick_aim = _hook_aim(sim, p, foe)
		return false
	var mark: Dictionary = Trick.again(sim, p)
	if not mark.is_empty(): return _second(sim, p, foe, c, mark)
	if not Trick.can(sim, p): return false
	if p.trick == Trick.MIRROR:                    # решает один раз на бросок, а нажимает с ошибкой по времени
		if c == null or not c.hits(): return false
		var eta := _impact(p, c, Weight.CR + Weight.PR + 2500)
		var key := "m%d:%d" % [c.id, c.born]
		if eta < 0.0 or not _once(key, (0.30 + 0.60 * skill) * (1.0 if c.power >= 2 else 0.3)): return false
		if not _said.has(key + "t"): _said[key + "t"] = clampf(rng.randfn(8.0, lerpf(10.0, 5.0, skill)), 0.0, 30.0)
		trick_aim = p.face
		return eta <= float(_said[key + "t"])
	if sim.tick < trick_at: return false
	trick_at = sim.tick + (8 if p.trick != Trick.ZAP else 3)
	if foe == null: return false
	var at := Vector2(p.x, p.y)
	var to := _position(sim, foe)
	var d := to.distance_to(at)
	var state := _state(sim, foe)
	var here := sim.cell(p.x, p.y)
	var ready := p.core == me or p.core < 0 and sim.cores[me].state == Weight.HOME
	var full := p.core == me and sim.level(sim.cores[me].heat) >= 2      # замах жалко
	var stuck := _remaining(sim, state, SOPEN) > 14 or _remaining(sim, state, STIED) > 16 or _remaining(sim, state, SRECOVER) > 14
	var eta := _impact(p, c, Weight.CR + Weight.PR) if c != null and c.hits() else -1.0
	var heavy_ := c != null and (c.power if c.hits() else sim.level(c.heat)) >= 2
	var luck := 0.0
	match p.trick:
		Trick.BANK: if ready and d < 52000: luck = 0.05 if _to >= 0 else 0.22
		Trick.TRIPLE: if ready and d < 31000: luck = 0.10 + (0.25 if int(state[SHP]) == 1 else 0.0)
		Trick.SWAP: if ready and d < 42000 and _clear(sim, p, to): luck = 0.60 if stuck else (0.16 if hot.has(here) or int(state[SHP]) == 1 or _remaining(sim, state, SDASH_CD) > 40 else 0.004) if d < 30000 else 0.0
		Trick.HOOK:
			if ready and not full and d > 18000 and d < 56000 and _clear(sim, p, to):
				luck = 0.45 if stuck else 0.0 if d > 42000 else 0.14 if _remaining(sim, state, SDASH_CD) > 20 else 0.015
				trick_aim = _hook_aim(sim, p, foe)
		Trick.LINK:
			if ready and not full and d < 44000 and _clear(sim, p, to):
				luck = 0.40 if stuck else 0.0 if d > 34000 else 0.12 if _remaining(sim, state, SDASH_CD) > 20 or not bool(state[SHOME]) and not bool(state[SHOLD]) else 0.015
				trick_aim = _hook_aim(sim, p, foe)
		Trick.WALL:
			if c != null and heavy_ and not full and Vector2(c.x, c.y).distance_to(at) > 23000 and (eta < 0.0 or eta > 3.0):
				luck = 0.15 + 0.35 * skill
				trick_aim = Weight.angle(c.x - p.x, c.y - p.y)
		Trick.PULSE:
			var close := sim.players.filter(func(q: Weight.Player) -> bool: return q.alive and q.id != me and sim.near(q, p.x, p.y, 24000)).size()
			if not full:
				if eta >= 7.0 and eta < 17.0: luck = (0.25 + 0.6 * skill) * (1.0 if heavy_ else 0.4)
				elif close > 0: luck = 0.06 + (0.25 if close > 1 or p.hp <= 2 or c != null and heavy_ else 0.0)
				trick_aim = p.face
		Trick.SNARE:
			if not full and d > 14000 and d < 60000 and not hot.has(here):
				luck = 0.06 if ready else 0.12
				trick_aim = p.face
		Trick.DECOY:
			if not full and d < 65000:
				luck = 0.25 if c != null and heavy_ else 0.08 if p.hp <= 2 or not ready else 0.02
				trick_aim = (Weight.angle(int(to.x) - p.x, int(to.y) - p.y) + Weight.N / 4 * side) & (Weight.N - 1)
		Trick.FIRE:
			if ready and d < 44000 and _clear(sim, p, to):
				luck = 0.60 if stuck else 0.0 if foe.burn > 0 else 0.30 if d < 26000 or _remaining(sim, state, SDASH_CD) > 30 and d < 36000 or foe.bare > 0 else 0.01
		Trick.ZAP:                                      # ждёт, пока на цепи кто-то стоит; слабый жмёт и мимо
			var own := sim.cores[me]
			var soon: int = Trick.CAST[Trick.ZAP]
			var on := 0
			if own.state == Weight.FLY or own.state == Weight.LIE and own.t > soon + 8:
				var go_ := mini(soon, own.left / maxi(1, Weight.root(own.vx * own.vx + own.vy * own.vy))) if own.state == Weight.FLY else 0
				for q in sim.players:
					if q.id != me and q.alive and q.safe <= soon and q.dash == 0 and Trick._gap(p.x, p.y, own.x + own.vx * go_, own.y + own.vy * go_, q.x + q.vx * soon, q.y + q.vy * soon) < Trick.ZAP_R + 1500: on += 1
			if on > 0: luck = 0.15 + 0.75 * skill
			trick_aim = p.face
		Trick.DRILL:                                    # враг спрятался за ящиком или колонной
			if ready and d < 46000: luck = 0.04 if _clear(sim, p, to) else 0.30
		Trick.MAGNET:
			if not full and d < 42000:
				luck = 0.35 if stuck else 0.14 if d > 18000 else 0.04
				trick_aim = Weight.angle(int(to.x) - p.x, int(to.y) - p.y)
				trick_far = int(d / 2000)
		Trick.TAR:
			if not full and d < 45000:
				luck = 0.30 if stuck else 0.12
				trick_aim = _hook_aim(sim, p, foe)
				trick_far = int(d / 2000)
		Trick.CHARGE:
			if not full and d < 45000 and d > 12000:
				luck = 0.14
				var past := at + (to - at) * (1.0 + 9000.0 / d)      # за спину: толкнёт к себе под удар
				trick_aim = Weight.angle(int(past.x) - p.x, int(past.y) - p.y)
				trick_far = int((d + 9000.0) / 2000)
		Trick.VEIL:
			if c != null and heavy_ and not full and Vector2(c.x, c.y).distance_to(at) > 25000 and (eta < 0.0 or eta > 10.0):
				luck = 0.15 + 0.35 * skill
				trick_aim = Weight.angle(c.x - p.x, c.y - p.y)
		Trick.MARK:
			if d < 46000 and p.hp > 1 and (eta < 0.0 or eta > 25.0): luck = 0.10
			trick_aim = p.face
		Trick.CARRY:
			if not full and d < 27000 and _clear(sim, p, to):
				var w := (to - at) / d * 42000.0         # за спиной у врага стена
				var wall := sim.cast(int(to.x), int(to.y), int(w.x), int(w.y)).x <= Weight.T1
				luck = (0.55 if stuck or foe.bare > 0 else 0.10) * (1.0 if wall else 0.3)
				trick_aim = _hook_aim(sim, p, foe)
		Trick.KICK:
			var ball_ := Trick.lying(sim, p)
			if ball_ != null and not full and d < 60000:
				var v := to - Vector2(ball_.x, ball_.y)
				if sim.cast(ball_.x, ball_.y, int(v.x), int(v.y)).x > Weight.T1: luck = 0.55 if stuck else 0.22
				trick_aim = (Weight.angle(int(v.x + state[SVX] * v.length() / 1000.0 * skill), int(v.y + state[SVY] * v.length() / 1000.0 * skill)) + int(miss * 0.6)) & (Weight.N - 1)
		Trick.ICE:
			if not full and d < 46000:
				var w := (to - at) / maxf(1.0, d) * 60000.0
				luck = 0.16 if ready and sim.cast(int(to.x), int(to.y), int(w.x), int(w.y)).x <= Weight.T1 else 0.02
				trick_aim = Weight.angle(int(to.x) - p.x, int(to.y) - p.y)
		Trick.HATCH:
			if not full and d < 60000:
				luck = 0.08
				trick_aim = (Weight.angle(int(to.x) - p.x, int(to.y) - p.y) + Weight.N / 2) & (Weight.N - 1)
				trick_far = 8
	if luck > 0.0 and skill >= 0.6 and foe != null and d < 45000 and p.uses > 0 and not full and rng.randf() < 0.01: trick_lie = true      # опытный иногда только пугает
	if trick_lie: return true
	if rng.randf() >= luck: return false
	if Trick.loads(p.trick):
		sleep = 0
		if sim.cores[me].state == Weight.HOME:         # способность бросит сама: целиться сразу
			if p.trick == Trick.BANK: return false       # отскок ищет только в замахе
			trick_aim = _hook_aim(sim, p, foe)
	return true

# ---------- великан ----------
## Идти ли на великана: далёкий и подбитый не лезут, вблизи соперника сперва драка.
func _mark(sim: Weight, p: Weight.Player) -> void:
	var g := sim.giant
	if not g.alive() or p.hp < 2:
		hunt = false
		return
	if sim.tick < hunt_at: return
	hunt_at = sim.tick + rng.randi_range(100, 200)
	var d := Vector2(g.x - p.x, g.y - p.y).length()
	var foe := _nearest(sim, p)
	var busy := foe != null and sim.near(p, foe.x, foe.y, 36000)
	var crowd := sim.players.filter(func(q: Weight.Player) -> bool: return q.alive and q.id != me and sim.near(q, g.x, g.y, 65000)).size()
	hunt = d < 170000 and rng.randf() < (0.35 if busy else 0.72 if crowd < 3 else 0.25) + 0.15 * (rush - 1.0) - (0.25 if p.hp == 2 else 0.0)

## Место для охоты: пять клеток от великана, лучше со спины, и чтобы его было видно.
func _stalk(sim: Weight, here: int) -> int:
	var g := sim.giant
	var at := Vector2(g.x, g.y) / U
	var back := Vector2.from_angle(g.face * TAU / Weight.N + PI)
	var best := -1e9
	var out := here
	for i in dist.size():
		if dist[i] < 0 or dist[i] > 26: continue
		var c := Vector2(i % W + 0.5, i / W + 0.5)
		var d := c.distance_to(at)
		if d > 9.0 and i != here and dist[i] > 2 and (i % W & 1 or i / W & 1): continue
		var v := -0.55 * dist[i] + 9.0 * clampf(1.0 - absf(d - 4.8) / 6.0, 0.0, 1.0) + rng.randf()
		if d < 8.0:
			v += 3.5 * skill * maxf(0.0, (c - at).normalized().dot(back))
			if not _sees(sim, c, at): v -= 4.0
		if v > best:
			best = v
			out = i
	return out

## От кулака и топота: 1 - рывок, 2 - блок, 0 - ничего. Успеет или прозевает, решается один раз на удар.
func _brace(sim: Weight, p: Weight.Player) -> int:
	var g := sim.giant
	var fist := g.state == Giant.FIST and g.t < 14 and sim.near(p, g.tx, g.ty, Giant.FIST_R)
	var ball := g.state == Giant.BALL and g.t < 8 and hot.has(sim.cell(p.x, p.y))
	var ring := false
	if g.wave > 0 and not g.waved & (1 << me):
		var gap_ := Vector2(p.x - g.x, p.y - g.y).length() - Weight.PR - g.wave
		ring = gap_ > 0 and gap_ < Giant.WAVE_V * 5
	if not fist and not ball and not ring:
		if not g.winding() and g.wave == 0: brace = -1
		return 0
	if brace < 0: brace = int(rng.randf() < (0.25 + 0.65 * skill) * (0.4 if doze else 1.0))
	if brace == 0: return 0
	if sim.can_dash(p): return 1
	return 2 if ring and p.grab_cd == 0 and p.open == 0 else 0

## Замахивается на великана: сильным, если он открыт, смертельным - если ещё и далеко до его следующего удара.
func _shoot_giant(sim: Weight, p: Weight.Player) -> bool:
	var g := sim.giant
	if not hunt or p.core >= 0 and p.core != me: return false
	var d := Vector2(g.x - p.x, g.y - p.y)
	if d.length() > sim.reach(p) + Giant.BODY or not _sees(sim, Vector2(p.x, p.y) / U, Vector2(g.x, g.y) / U): return false
	var to := Weight.angle(int(d.x), int(d.y))
	if p.core < 0:
		if sleep > 0 or sim.cores[me].state != Weight.HOME: return false
		press = true
		aim = to
		job = -1
		want = _strength([1.0, 2.2, 0.25 + 0.5 * skill])
		if p.tired > 0: want = mini(want, 2)
		return true
	press = true
	var off := Weight.turn(to + miss - aim)
	var step := int(lerpf(70, 190, skill))
	aim = (aim + clampi(off, -step, step)) & (Weight.N - 1)
	var held := sim.cores[me]
	var hurry_ := (g.state == Giant.FIST and sim.near(p, g.tx, g.ty, Giant.FIST_R + 6000)) or (g.state == Giant.BALL and hot.has(sim.cell(p.x, p.y)))
	if absi(off) < 160 and held.wound >= int(sim.rules.wind) and (sim.level(held.heat) >= want or hurry_ and sim.level(held.heat) >= 2): _loose()
	return true

## Рывок не только от летящего ядра: уйти из-под чужого сильного замаха или влететь в того, кто сейчас открыт.
func _lunges(sim: Weight, p: Weight.Player, foe: Weight.Player, c: Weight.Core) -> bool:
	if skill < 0.4 or sim.tick < lunge_at or p.grab > 0 or p.dash > 0 or p.tied > 0 or not sim.can_dash(p): return false
	if p.core >= 0 and sim.level(sim.cores[p.core].heat) >= (2 if pc else 3): return false      # рывок остудит полный замах
	var out := false
	if c != null: out = c.state == Weight.HOLD and sim.level(c.heat) >= 2 and sim.near(p, c.x, c.y, 55000) and rng.randf() < 0.08 * skill
	else:
		var to := _position(sim, foe)
		var far := to.distance_to(Vector2(p.x, p.y))
		var state := _state(sim, foe)
		var ripe := _remaining(sim, state, SOPEN) > 8 or _remaining(sim, state, STIED) > 14 or _remaining(sim, state, SRECOVER) > 5
		out = ripe and far > 26000 and far < 80000 and (p.core == me or sim.cores[me].state == Weight.HOME) and rng.randf() < 0.12 * skill * clampf(1.0 + rush * 0.1, 0.6, 1.8) and _sees(sim, Vector2(p.x, p.y), to)
	if out: lunge_at = sim.tick + rng.randi_range(190, 420)
	return out

## Куда смотрит, пока руки свободны: на соперника, как человек с мышью, а вдали от всех - куда идёт. Голова поворачивается не мгновенно.
func _look(sim: Weight, p: Weight.Player, foe: Weight.Player, go: Vector2) -> int:
	var to := go
	if foe != null and sim.near(p, foe.x, foe.y, 80000): to = _position(sim, foe) - Vector2(p.x, p.y)
	if to.length_squared() < 0.01: return p.face
	var off := Weight.turn(Weight.angle(int(to.x * 100), int(to.y * 100)) - p.face)
	return (p.face + clampi(off, -190, 190)) & (Weight.N - 1)

## Кадры наблюдения для PC. Движение цели оценивается по старой видимой скорости, не по её следующему вводу.
func _sample(sim: Weight, q: Weight.Player) -> Array:
	var o := {} if sim.tricks.is_empty() else _fooled(sim, q)      # поверил двойнику: следит за ним
	return [int(o.x) if o else q.x, int(o.y) if o else q.y, int(o.vx) if o else q.vx, int(o.vy) if o else q.vy, q.hp, q.safe if q.pinned == 0 else 0, int(q.core >= 0), int(sim.cores[q.id].state == Weight.HOME), q.open, q.tied, q.recover, q.dash_cd, int(q.shield), int(q.kx != 0 or (pc and q.ky != 0)), q.dash, int(q.grab > 0), q.gap]

func _observe(sim: Weight) -> void:
	if _frames.is_empty() or sim.tick - int(_frames.back()[0]) >= 3:
		var sample_: Array = []
		for q in sim.players: sample_.append(_sample(sim,q))
		_frames.append([sim.tick,sample_])
		while _frames.size() > 2 and sim.tick - int(_frames[1][0]) >= react + 6: _frames.pop_front()
	var chosen: Array = _frames[0]
	for frame: Array in _frames:
		if sim.tick - int(frame[0]) >= react: chosen = frame
		else: break
	_observed_at = int(chosen[0])
	_observed = chosen[1]

func _state(sim: Weight, q: Weight.Player) -> Array:
	return _observed[q.id] if pc and q.id < _observed.size() else _sample(sim,q)

func _remaining(sim: Weight, state: Array, idx: int) -> int:
	return maxi(0,int(state[idx]) - (maxi(0,sim.tick-_observed_at) if pc and not _observed.is_empty() else 0))

func _position(sim: Weight, q: Weight.Player) -> Vector2:
	var state := _state(sim,q)
	var from_ := Vector2(state[SX],state[SY])
	var vel := Vector2(state[SVX],state[SVY])
	var age := clampi(sim.tick-_observed_at,0,react+3) if pc and not _observed.is_empty() else 0
	if int(state[SDASH]) > 0: age = mini(age,int(state[SDASH]))
	return _project(sim,from_,vel,float(age))

# Не предсказываем, что человек пройдёт сквозь колонну или за край. Инерция цели — лишь оценка.
func _project(sim: Weight, from_: Vector2, velocity: Vector2, ticks: float) -> Vector2:
	if velocity.length_squared() < 1.0 or ticks <= 0.0: return from_
	var steps := maxi(1,ceili(velocity.length()*ticks/2600.0))
	var pos := from_
	for i in range(1,steps+1):
		var next := from_ + velocity*ticks*float(i)/steps
		if not sim.inside(int(next.x),int(next.y)) or sim._blocked(int(next.x),int(next.y)): break
		pos = next
	return pos

# Точное упреждение на прямой: |d+vt|=скорость ядра*t.
# Если цель быстрее ядра или успевает за предел дальности, бросок по текущему направлению.
static func intercept_ticks(d: Vector2, velocity: Vector2, speed_: float) -> float:
	var aa := velocity.length_squared() - speed_*speed_
	var bb := 2.0*d.dot(velocity)
	var cc := d.length_squared()
	if absf(aa) < 0.001:
		return -cc/bb if bb < -0.001 else -1.0
	var disc := bb*bb - 4.0*aa*cc
	if disc < 0.0: return -1.0
	var t0 := (-bb-sqrt(disc))/(2.0*aa)
	var t1 := (-bb+sqrt(disc))/(2.0*aa)
	if t0 >= 0.0 and t1 >= 0.0: return minf(t0,t1)
	return t0 if t0 >= 0.0 else (t1 if t1 >= 0.0 else -1.0)

## Летит в меня: сбить своим ядром. Слабое против сильного не поможет, тогда остаётся уходить.
func _counter(sim: Weight, p: Weight.Player, c: Weight.Core) -> bool:
	if pc:
		if p.recover > 0 or p.grab > 0 or p.dash > 0 or p.open > 0: return false
		var eta := _impact(p,c,Weight.CR+Weight.PR)
		if eta < 0.0: return false
		var own := sim.cores[p.core] if p.core >= 0 else sim.cores[me]
		var wind_left := maxi(0,int(sim.rules.wind)-own.wound) if p.core >= 0 else int(sim.rules.wind)
		if eta <= wind_left+1: return false
		var heat_ := own.heat if p.core >= 0 else (int(sim.rules.steps[own.warm_lv-1]) if own.warm>0 else 0)
		if p.core == me or p.core < 0:
			heat_ += wind_left*int(sim.rules.heat)*int(sim.rules.heat_up[p.up[Weight.HEAT]])*sim.heat_rate()/10000
		if not sim.holds(sim.level(heat_),c.power): return false
		if int(sim.rules.rim) > 0 and (own.rim > 0 or sim.level(heat_) < 2 or sim.level(heat_) < c.weight()): return false      # лёгким и без обода не отбить
		if p.core >= 0: press = wind_left>0
		elif own.state==Weight.HOME and quick==0 and not p.down: press = true
		else: return false
		aim = (Weight.angle(c.x-p.x,c.y-p.y)+int(parry_miss.get(c.id,0)))&(Weight.N-1)
		return true
	var own := sim.cores[me]
	if p.core == me:
		if own.wound >= sim.rules.wind and not sim.holds(sim.level(own.heat), c.power): return false
		press = own.wound < sim.rules.wind
	elif p.core < 0 and own.state == Weight.HOME and quick == 0 and not p.down and sim.holds(1, c.power): press = true
	else: return false
	aim = Weight.angle(c.x - p.x, c.y - p.y)
	return true

## Куда рвануть от ядра: вбок, но не на плиту, которая сейчас упадёт, и не в стену.
func _dive(sim: Weight, p: Weight.Player, way: Vector2) -> Vector2:
	var far := float(Weight.per(sim.rules.dash_v)) * int(sim.rules.dash)
	var wary := rng.randf()
	var angles := [0.0,0.5,-0.5,1.0,-1.0,PI/2,-PI/2,PI] if pc else [0.0,0.5,-0.5,1.0,-1.0]
	for turn_: float in angles:
		var w := way.rotated(turn_)
		var x := p.x + int(w.x * far)
		var y := p.y + int(w.y * far)
		if pc:
			var clear := true
			for n in range(1,7):
				var at := Vector2(p.x,p.y)+w*far*float(n)/6.0
				if not sim.inside(int(at.x),int(at.y)) or sim._blocked(int(at.x),int(at.y)) or hot.has(sim.cell(int(at.x),int(at.y))):
					clear=false
					break
			if clear and wary < 0.25 + 0.65 * skill and sim.chain_at(me, p.x, p.y, x, y) >= 0: clear = false      # опытный чаще видит натянутую цепь на пути
			if clear: return w
		elif not sim._blocked(p.x + int(w.x * 5000), p.y + int(w.y * 5000)) and sim.inside(x, y) and not hot.has(sim.cell(x, y)): return w
	return Vector2.ZERO

# Только собственная скорость, видимый вектор ядра и известные препятствия.
# Оцениваем реальный интервал до удара, не воображаемый шаг на целую клетку.
func _escape_score(sim: Weight,p: Weight.Player,c: Weight.Core,way: Vector2,ticks: float) -> float:
	return _escape_measure(sim,p,c,way,ticks).x

func _escape_measure(sim: Weight,p: Weight.Player,c: Weight.Core,way: Vector2,ticks: float) -> Vector2:
	var pace := float(Weight.per(sim.rules.walk))*float(sim.rules.run_up[p.up[Weight.SPEED]])/100.0
	if p.core>=0: pace*=float(sim.rules.carry)/100.0
	if p.open>0: pace*=0.25
	elif p.tied>0: pace*=float(sim.rules.tied)/100.0
	elif p.recover>0: pace*=float(sim.rules.recover_walk)/100.0
	var n := maxi(1,ceili(clampf(ticks,2.0,32.0)/3.0))
	var duration := clampf(ticks,2.0,32.0)
	var at := Vector2(p.x,p.y)
	var ball := Vector2(c.x,c.y)
	var velocity := Vector2(c.vx,c.vy)
	var extra := Vector2(p.vx,p.vy)-way*pace if int(sim.rules.turn)>0 else Vector2.ZERO      # ноги с весом: прежний ход ещё несёт, новый набирается не сразу
	var drift := 0.0
	var glide := maxf(1.0,int(sim.rules.turn)*0.5)
	var best := INF
	var stopped := false
	for i in range(1,n+1):
		var t := duration*float(i)/n
		if not stopped:
			var carried := glide*(1.0-exp(-t/glide))
			var next := at+way*pace*duration/n+extra*(carried-drift)
			drift=carried
			if not sim.inside(int(next.x),int(next.y)) or sim._blocked(int(next.x),int(next.y)) or hot.has(sim.cell(int(next.x),int(next.y))): stopped=true
			else: at=next
		if c.state==Weight.FLY and velocity.length()*t>c.left: break
		best=minf(best,at.distance_to(ball+velocity*t))
	# Уход с линии ценен даже когда ядро ещё далеко: просто бежать от него медленнее
	# самого ядра — не спасение. Близкий удар всё равно требует фактического просвета.
	return Vector2(best,absf((at-ball).dot(velocity.orthogonal().normalized())))

## До первого контакта по текущей траектории (не по будущим движениям другого игрока).
func _impact(p: Weight.Player, c: Weight.Core, radius: int) -> float:
	var v := Vector2(c.vx, c.vy)
	var d := Vector2(p.x - c.x, p.y - c.y)
	if v.length_squared() < 1.0: return -1.0
	if d.length_squared() <= radius * radius: return 0.0
	var t := d.dot(v) / v.length_squared()
	if t < 0: return -1.0
	var cross := (d - v * t).length_squared()
	if cross >= radius * radius: return -1.0
	var entry := maxf(0.0, t - sqrt(float(radius * radius) - cross) / v.length())
	if c.state == Weight.FLY and entry * v.length() > c.left: return -1.0
	return entry

## Выбор соперника для продвижения: близкая видимая уязвимость, а не случайное блуждание.
## Большой бой идёт волнами. Сколько бойцов обычно ещё стоит на такой-то секунде: выбыло больше - боты осторожнее, меньше - злее.
const TIDE := [Vector2(0, 8), Vector2(50, 8), Vector2(90, 7.0), Vector2(120, 6.4), Vector2(165, 5.1), Vector2(205, 3.9), Vector2(245, 2.6), Vector2(275, 1.6)]
static func tide(second: float) -> float:
	for k in range(1, TIDE.size()):
		if second < TIDE[k].x: return remap(second, TIDE[k - 1].x, TIDE[k].x, TIDE[k - 1].y, TIDE[k].y)
	return 1.0

func _fury(sim: Weight) -> float:
	if not pc or sim.PLAYERS != 8 or sim.duel > 0 or sim.players[me].titan > 60: return 1.0      # с ядром великана не прячутся: времени двадцать секунд
	var left := 0
	for q in sim.players: left += int(q.alive)
	var war := 0.4 if sim.giant != null and sim.giant.alive() else 1.0      # пока великан на поле, всем есть чем заняться
	return maxf(0.06, clampf(0.45 + 0.45 * (left - tide(sim.tick / 60.0)), 0.06, 1.0) * war)

func _seeks_exchange(sim: Weight) -> bool:
	var patience := (270 if sim.duel>0 else int(lerpf(510,340,skill) / _fury(sim))) + int(maxf(0.0,greed-1.0)*45.0)
	return pc and sim.tick-exchange_at>patience

## Уже занят другим: соперник ближе к нему, чем я. Третьим без нужды не лезут ни к кому, и к человеку тоже.
func _taken(sim: Weight, p: Weight.Player, q: Weight.Player) -> bool:
	var d := Vector2(q.x - p.x, q.y - p.y).length()
	return d > 26000 and sim.players.any(func(r: Weight.Player) -> bool: return r.id != me and r.id != q.id and r.alive and Vector2(q.x - r.x, q.y - r.y).length() < minf(d, 52000))

func _focus(sim: Weight, p: Weight.Player) -> Weight.Player:
	var out: Weight.Player = null
	var best := 1e18
	for q in sim.players:
		if q.id == me or not q.alive: continue
		var d := Vector2(q.x - p.x, q.y - p.y).length()
		var v := d
		if skill >= 0.6 and d < 85000:
			var state := _state(sim,q)
			if _remaining(sim,state,SSAFE) > 25: v *= 1.35
			if _remaining(sim,state,SOPEN) > 6 or _remaining(sim,state,STIED) > 12 or _remaining(sim,state,SRECOVER) > 10: v *= 0.72
			if int(state[SHP]) * 3 <= int(sim.rules.hp) and not bool(state[SSHIELD]): v *= 0.83
		if sim.PLAYERS > 2 and _taken(sim, p, q): v *= 1.8
		if v < best:
			out = q
			best = v
	return out

func _nearest(sim: Weight, p: Weight.Player) -> Weight.Player:
	var out: Weight.Player = null
	var best := 1e18
	for q in sim.players:
		if q.id != me and q.alive:
			var d := Vector2(q.x - p.x, q.y - p.y).length_squared()
			if d < best:
				best = d
				out = q
	return out

func _danger(sim: Weight) -> void:
	hot.clear()
	for i: int in sim.lit:
		for c: int in sim.cross(i): hot[c] = true
	for b: Dictionary in sim.blasts:
		for c: int in b.cells: hot[c] = true
	for e: Dictionary in sim.drops: hot[e.c] = true
	for q: Dictionary in sim.tricks:                # чужой капкан чуть заметен: опытный обходит
		if int(q.k) == Trick.SNARE and int(q.by) != me and _once(_name(sim, q), 0.15 + 0.55 * skill): hot[sim.cell(q.x, q.y)] = true
		elif int(q.k) == Trick.FLAME and int(q.by) != me and _once(_name(sim, q), 0.45 + 0.5 * skill): _spread(sim, Vector2(q.x, q.y), float(q.get("r", 6500)) + 4500.0)
		elif int(q.k) in [Trick.TAR, Trick.CHARGE, Trick.MAGNET] and int(q.by) != me and _once(_name(sim, q), 0.20 + 0.6 * skill): _spread(sim, Vector2(q.x, q.y), {Trick.TAR: 15000.0, Trick.CHARGE: 22000.0, Trick.MAGNET: 12000.0}[int(q.k)])
	if sim.omen != null: _beware(sim)
	if sim.descent != null: for q: Dictionary in sim.descent.pools: _spread(sim, Vector2(q.x, q.y), Descent.POOL_R + 2000.0)
	if sim.giant != null: _shun(sim)
	elif sim.coming() >= 0 and sim.coming() < 200: _spread(sim, Vector2(sim.mid(sim.HUB)), 34000)
	for i: int in sim.grates:                      # пар: слабый замечает позже
		for ahead: int in [0, 25, 50, 70].slice(0, 2 + int(skill * 3)):
			if sim.vent(i, ahead).x > 1 and sim.cells[i] == Weight.FREE: hot[i] = true
	if sim.phase < sim.PRESS.size() - 1 and sim.tick > int(sim.rules.press[sim.phase]) * 60 - int(lerpf(110, 172, skill)):      # плиты краснеют: слабый спохватится позже
		var v: Vector2i = sim.PRESS[sim.phase + 1]
		for i in W * H:
			if i % W < v.x or i % W >= W - v.x or i / W < v.y or i / W >= H - v.y: hot[i] = true

## Событие арены: место видно заранее, слабый уходит в последний миг.
func _beware(sim: Weight) -> void:
	for p: Dictionary in sim.omen.parts:
		if p.done or sim.omen.left(p) > (34 if nod else int(lerpf(90, 190, skill))): continue
		for i: int in p.cells: hot[i] = true

func _spread(sim: Weight, at: Vector2, r: float) -> void:
	for y in range(maxi(0, int((at.y - r) / U)), mini(H - 1, int((at.y + r) / U)) + 1):
		for x in range(maxi(0, int((at.x - r) / U)), mini(W - 1, int((at.x + r) / U)) + 1):
			if Vector2(x * U + U / 2, y * U + U / 2).distance_to(at) < r: hot[y * W + x] = true

## Великан: под ним не ходят, а куда он бьёт, видно всем. Слабый замечает позже.
func _shun(sim: Weight) -> void:
	var g := sim.giant
	if not g.alive(): return
	_spread(sim, Vector2(g.x, g.y), Giant.BODY + 5000.0)
	if g.fly < 0 and (not g.winding() or g.all - g.t < react or doze and g.t > 16): return
	if g.state == Giant.FIST: _spread(sim, Vector2(g.tx, g.ty), Giant.FIST_R + 2500.0)
	elif g.state == Giant.BALL or g.fly >= 0:
		var way := Vector2.from_angle(g.ang * TAU / Weight.N)
		for k in range(1, g.far / 9000 + 1): _spread(sim, Vector2(g.x, g.y) + way * k * 9000.0, 13500.0)

func _flood(sim: Weight, here: int) -> void:
	dist.resize(W * H)
	dist.fill(-1)
	from.resize(W * H)
	dist[here] = 0
	from[here] = here
	var line := [here]
	var n := 0
	var escape := hot.has(here)
	while n < line.size():
		var i: int = line[n]
		n += 1
		for d in Weight.DIRS:
			var x := i % W + d.x
			var y := i / W + d.y
			# Desktop Weight.empty is exactly a bounds check + a byte lookup.
			# Ring overrides empty(), so preserve the virtual method there.
			if pc:
				if x<0 or x>=W or y<0 or y>=H or sim.cells[y*W+x]!=Weight.FREE:continue
			elif not sim.empty(x, y): continue
			var j := y * W + x
			if dist[j] >= 0 or (hot.has(j) and not escape): continue
			dist[j] = dist[i] + 1
			from[j] = i
			line.append(j)

func _choose(sim: Weight, p: Weight.Player, here: int) -> int:
	if hot.has(here):                              # уйти из-под взрыва
		var near := -1
		for i in dist.size():
			if dist[i] > 0 and not hot.has(i) and (near < 0 or dist[i] < dist[near]): near = i
		return near if near >= 0 else here
	if calm:                                       # бродит поодаль от игрока и не упирается, если путь занят
		if goal >= 0 and goal != here and dist[goal] > 0 and rng.randf() > 0.08: return goal
		var q := sim.players[0]
		var close := Vector2(p.x - q.x, p.y - q.y).length() < 25000
		if rng.randf() > (1.0 if close else 0.2): return here
		var to := rng.randi() % dist.size()
		var m := sim.mid(to)
		return to if dist[to] > 0 and Vector2(m.x - q.x, m.y - q.y).length() > 40000 else here
	var best := -1e9
	var out := here
	var power: int = p.up[0] + p.up[1] + p.up[2]
	var core := sim.cores[me]
	var armed := ((core.state == Weight.HOME or core.state == Weight.HOLD) and core.by == me) or (pc and p.core >= 0)
	var late_ := clampf(sim.tick / 7800.0, 0, 1)
	var foe := _focus(sim, p) if pc else _nearest(sim, p)
	var fight := foe != null and Vector2(foe.x - p.x, foe.y - p.y).length() < 62000
	var impatient := armed and foe != null and _seeks_exchange(sim)
	var foe_pos := Vector2(foe.x,foe.y)/U if foe != null else Vector2.ZERO
	var start_gap := Vector2(float(p.x)/U,float(p.y)/U).distance_to(foe_pos) if impatient else 0.0
	var weak := (p.hp <= 2 if pc and sim.PLAYERS == 8 and sim.duel == 0 else p.hp * 3 <= int(sim.rules.hp)) and not p.shield
	var hurt: int = int(sim.rules.hp) - p.hp
	var quiet := foe == null or Vector2(foe.x - p.x, foe.y - p.y).length() > 60000
	var war: float = clampf((sim.tick - int(sim.rules.gate)) / 600.0, 0, 1)      # стены открыты: дальше главное - драка
	var sly := (yanks > 3.0 or pc and skill >= 0.68) and foe != null and core.by == me and (core.state == Weight.FLY or core.state == Weight.LIE) and core.stuck == 0
	var recall_foe := _position(sim,foe) if sly and pc else (Vector2(foe.x,foe.y) if sly else Vector2.ZERO)
	var recall_weight := (2.8 + minf(yanks,10.0) * 0.55) if pc else 6.0
	for it: Dictionary in sim.items:
		var i := sim.cell(it.x, it.y)
		if picks and dist[i] >= 0 and sim.wants(p, it.kind):
			var v: float = (16.0 if it.kind == Weight.SHIELD or it.kind == Weight.PLATE else 12.0) + 4.0 * (greed - 1.0) - dist[i]
			if impatient and not it.kind in [Weight.SHIELD,Weight.PLATE]: v-=4.0
			if v > best:
				best = v
				out = i
	if p.throws != thrown:
		thrown = p.throws
		thrown_at = sim.tick
	var bored := sim.duel > 0 and foe != null and armed and sim.tick - maxi(thrown_at, sim.duel) > 240      # оба ждут за колонной: пора выходить
	# В большой схватке длительная пауза — повод искать открытый угол атаки, а не крутиться вокруг ящиков.
	# Бот по-прежнему пользуется теми же командами и не получает новых способностей.
	var pressure := fight and armed and ((sim.PLAYERS == 8 and sim.tick - thrown_at > 330) or (pc and sim.tick - thrown_at > int(lerpf(300, 170, skill))))
	bored = bored or pressure or impatient
	# A plan is one immutable simulation tick. Precompute only terms independent
	# of candidate cell; preserve the exact opponent order, arithmetic, and RNG.
	# No cross-tick caches or changed decisions.
	var enemies:= []
	var fury := _fury(sim)
	for q in sim.players:
		if q.id==me or not q.alive:continue
		var theirs := sim.level(sim.cores[q.core].heat) if q.core >= 0 else 0
		var avoid := not armed or (weak and theirs >= 2)
		var need:float=(5.4 if weak else 4.6)-1.4*late_+gap+0.5*p.up[Weight.CHAIN]+(0.8 if skill>0.65 and theirs>0 else 0.0)
		var pull:float=rush+3.0*war+6.0*late_+0.7*power+(2.0 if q.hp<p.hp else 0.0)+(3.0 if sim.cores[q.id].by!=q.id or not sim.cores[q.id].state in [Weight.HOME,Weight.HOLD] else 0.0)
		if sim.duel>0:pull+=4.0
		elif pc and q!=foe and _taken(sim,p,q):
			pull*=0.25
			need=8.0
		enemies.append([q.x/10000.0,q.y/10000.0,avoid,need,pull*fury])
	var ready_foe:=false
	var exposed:=false
	var range_:=0.0
	if pc and foe!=null:
		ready_foe=foe.core>=0 or sim.cores[foe.id].state==Weight.HOME
		exposed=foe.safe<20 and (foe.tied>0 or foe.open>0 or foe.recover>6 or (not ready_foe and foe.dash_cd>0))
		range_=2.8+gap*0.5+(0.7 if weak and not exposed else 0.0)+float(p.up[Weight.CHAIN])*0.2
		if float(load_[2])>=3.0:range_+=0.55
		if impatient:range_=maxf(2.2,range_-0.35)
	var wide := pc and W > 21
	for i in dist.size():
		if dist[i] < 0: continue
		var x := i % W
		var y := i / W
		if wide and dist[i] > 13 and (x & 1 or y & 1) and not sim.forges.has(i): continue      # вдали хватает каждой четвёртой клетки: дойдёт ближе - присмотрится
		var v := -1.0 * dist[i] + rng.randf() * 0.8
		var at:=Vector2(x+0.5,y+0.5)
		var visibility:=-1
		if bored:
			v += 0.6 * dist[i]
			var approach := at.distance_to(foe_pos)
			if impatient:
				# Долго не было контакта: путь к реальному сопернику полезнее очередного ящика.
				# Далеко препятствие между бойцами естественно; не требуем прямой линии сразу.
				var progress := clampf(start_gap-approach,-7.0,7.0)
				if start_gap>4.0: v+=progress*(1.05 if weak else 1.65)
				if approach<6.0:
					v+=8.0*clampf(1.0-absf(approach-2.7)/5.0,0.0,1.0)
					visibility=int(_sees(sim,at,foe_pos))
					if visibility==0:v-=5.0
			else:
				visibility=int(_sees(sim,at,foe_pos))
				if visibility==0:v-=12.0
				elif pressure:v+=7.0*clampf(1.0-absf(approach-3.4)/6.0,0.0,1.0)
		if fight and i == here: v -= 3.0                   # в бою стоять нельзя
		if sim.grates.has(i): v -= 2.5
		if hurt >= 2 and sim.can_mend(i): v += (4.0 + 2.2 * hurt) * (1.0 if quiet else 0.35) + (12.0 if i == here and p.mend > 0 else 0.0)
		if sly:                                              # выход на линию возврата, а не бег в случайный угол
			var ball := Vector2(core.x,core.y)
			var dest := Vector2(x*U+U/2,y*U+U/2)
			var hook := Geometry2D.get_closest_point_to_segment(recall_foe,ball,dest)
			if pc:
				if ball.distance_to(recall_foe) > 6000 and dest.distance_to(recall_foe) > 7500 and hook.distance_to(recall_foe) < 6200:
					v += recall_weight*(1.0-hook.distance_to(recall_foe)/6200.0)
			elif hook.distance_to(recall_foe) < 6000: v += 6.0
		var crates := 0
		for d in Weight.DIRS:
			var k := sim.at(x + d.x, y + d.y)
			if k == Weight.CRATE or k == Weight.IRON: crates += 1
			elif k == Weight.CHEST: v += 5.0 * greed
			elif k == Weight.BOILER: v -= 0.6
		if armed: v += greed * (minf(crates, 2) * 2.6 + (0.5 if crates > 0 else 0.0)) * (1.0 - 0.6 * late_) * (1.0 - power / 14.0) * (1.0 - 0.55 * war) * (0.6 if impatient else 1.0)
		for q in enemies:
			var d := Vector2(x+0.5-q[0],y+0.5-q[1]).length()
			if fury<0.4:v-=maxf(0.0,8.0-d)*(0.4-fury)*3.0      # сейчас не время: держится поодаль
			if q[2]:v-=maxf(0,5.0-d)*1.5
			else:v+=q[4]*clampf(1.0-absf(d-q[3])/9.0,0,1)
		if pc and foe != null:
			# Same line of sight is often queried twice for the same cell.
			# Cache the result locally within this candidate, not across movement.
			var d := at.distance_to(foe_pos)
			if armed:
				v += (6.0 + 5.0 * skill) * fury * clampf(1.0 - absf(d - range_) / 5.0, 0.0, 1.0)
				if d < 5.2 and skill > 0.5:
					if visibility<0:visibility=int(_sees(sim,at,foe_pos))
					v += (2.5 + skill * 2.5 + (1.5 if exposed else 0.0)) if visibility==1 else -2.0
			else:
				v -= maxf(0.0, 3.5 - d) * (1.0 + skill)
				if ready_foe and d < 4.6 and skill > 0.65:
					if visibility<0:visibility=int(_sees(sim,at,foe_pos))
					if visibility==1:v-=3.0
		if v > best:
			best = v
			out = i
	return out

func _sees(sim: Weight, a: Vector2, b: Vector2) -> bool:
	var n := int(a.distance_to(b) * 2.0) + 1
	for k in range(1, n):
		var q := a.lerp(b, float(k) / n)
		if Weight.solid(sim.at(int(q.x), int(q.y))): return false
	return true

func _follow(sim: Weight, p: Weight.Player, here: int) -> Vector2:
	if goal < 0 or goal >= dist.size() or dist[goal] < 0:
		return Vector2.ZERO
	var i := goal
	while from[i] != here and i != here and dist[i] > 0: i = from[i]
	var m := sim.mid(i)
	var d := Vector2(m.x - p.x, m.y - p.y)
	return d.normalized() if d.length() > 900 else Vector2.ZERO

## Бросок: выбрать цель, довести прицел, раскрутить до нужной силы, отпустить.
func _hands(sim: Weight, p: Weight.Player, foe: Weight.Player) -> void:
	var c := sim.cores[me]
	if pc and p.core < 0 and (p.grab > 0 or p.recover > 0 or p.dash > 0 or p.open > 0):
		press = false
		jump = false
		quick = 0
		return
	if hunt and sim.giant != null and _shoot_giant(sim, p): return
	if quick > 0:                                      # быстрый тап: прицел ищет сама игра
		quick -= 1
		press = quick > 9
		aim = -1
		if quick == 0: aim = p.face
		return
	if p.core >= 0:
		jump = false
		press = true
		if aim < 0: aim = p.face
		var to := _target(sim, p)
		if pc and _target_id >= 0 and sim.players[_target_id].alive: foe = sim.players[_target_id]
		lost_target = 0 if to >= 0 else lost_target + 1
		var turn := lerpf(70, 190, skill)                 # с какой скоростью ведёт прицел
		if to >= 0:
			var off := Weight.turn(to + miss - aim)
			aim = (aim + clampi(off, -int(turn), int(turn))) & (Weight.N - 1)
			steady = steady + 1 if absi(off) < 60 else 0
		elif job >= 0:
			var off := Weight.turn(job - aim)
			aim = (aim + clampi(off, -int(turn), int(turn))) & (Weight.N - 1)
			steady = 0
			if absi(off) < 20 and sim.cores[p.core].heat > 200 and sim.level(sim.cores[p.core].heat) >= job_lv: _loose()
			return
		else: steady = 0
		if pc and p.tired > 40 and want == 3: want = 2      # не отдышался: смертельного сейчас не будет
		if pc and foe != null and foe.pinned > 0: want = 1      # впечатан в стену: хватит лёгкого, и времени мало
		if pc and p.core == me and foe != null and not _light_will_do(sim, foe) and (p.heated > 0 or _remaining(sim,_state(sim,foe),SGAP) > 20): want = 2      # открыт или замах разогнан: сильным, пока не закрылся
		if p.armed > 0: want = 1                            # способность не требует замаха
		if pc and p.core == me and p.armed == 0 and foe != null and not honest and int(sim.rules.bash[1]) > 0 and sim.cores[me].wound == lie_at and foe.core < 0 and foe.bare == 0 and p.grab_cd == 0 and sim.near(p, foe.x, foe.y, 42000) and rng.randf() < (0.04 + 0.20 * skill) * sly:
			lie_till = sim.tick + 3
		var lv := sim.level(sim.cores[p.core].heat)
		var prize := foe != null and sim.players.any(func(q): return q.id != me and q.alive and _remaining(sim,_state(sim,q),STIED) > 8 and _remaining(sim,_state(sim,q),SSAFE) == 0 and absi(Weight.turn(Weight.angle(q.x - p.x, q.y - p.y) - aim)) < 160)
		var close := foe != null and sim.near(p, foe.x, foe.y, 24000)
		var knowledge := _state(sim,foe) if foe != null else []
		var enemy_hp := int(knowledge[SHP]) if foe != null else 999
		var enemy_shield := bool(knowledge[SSHIELD]) if foe != null else false
		var enemy_tied := _remaining(sim,knowledge,STIED) if foe != null else 0
		var enemy_open := _remaining(sim,knowledge,SOPEN) if foe != null else 0
		var enemy_recover := _remaining(sim,knowledge,SRECOVER) if foe != null else 0
		var enemy_safe := _remaining(sim,knowledge,SSAFE) if foe != null else 0
		var enemy_dash_cd := _remaining(sim,knowledge,SDASH_CD) if foe != null else 0
		var enemy_hold := bool(knowledge[SHOLD]) if foe != null else false
		var enemy_knock := bool(knowledge[SKNOCK]) if foe != null else false
		# опытный бросает наверняка: вблизи или когда соперник занят и не увернётся, иначе держит и пугает
		var sure: bool = skill < 0.65 or foe == null or sim.near(p, foe.x, foe.y, 30000) or enemy_hold or enemy_tied > 0 or enemy_open > 0 or enemy_knock or sim.cores[p.core].over > 50
		# Стиль важнее скрытой общей меты: Колокол действительно копит 3, Шип не копит.
		# Чужое пойманное ядро остаётся исключением: от него надо избавиться.
		var permitted := not pc or p.core != me or float(load_[lv - 1]) > 0.0 or p.armed > 0
		sure = sure or p.armed > 0 and (p.trick != Trick.SWAP or p.armed < Trick.ARMED - 45)      # рокировку придержит на миг до верного броска, но не стоит с ней
		var gape := maxi(maxi(enemy_open, enemy_tied), _remaining(sim,knowledge,SGAP)) if foe != null else 0      # открыт ещё столько
		var bite: int = sim.bite(lv, gape > 10) if pc else int(sim.rules.hurt[lv - 1])
		var signature := not pc or float(load_[2]) < 3.0 or lv >= 3 or p.armed > 0
		if pc and foe != null:
			sure = sure or enemy_recover > 4 or enemy_dash_cd > 15 or (_seeks_exchange(sim) and to>=0)
			# Наказываем видимую уязвимость, но не стираем характер соперника.
			var finisher := bite >= enemy_hp and not enemy_shield
			if skill >= 0.65 and permitted and (signature or finisher) and to >= 0 and steady >= 2 and sim.cores[p.core].wound >= sim.rules.wind and enemy_safe < 4 and (enemy_open > 5 or gape > 10 and lv >= 2 or enemy_tied > 8 or enemy_recover > 12 or (enemy_hold and sim.near(p, foe.x, foe.y, 21000))):
				_loose()
				return
		if sim.descent != null and foe != null and foe.armor and p.core == me and p.armed == 0 and not sim.exposed(foe):      # закрытую броню не бьёт: пугает замахом, сбрасывает и ждёт жёлтых клиньев
			if foe.grab > 0 and sim.cores[me].wound > 16 and _once("arm%d" % (sim.tick / 20), 0.15 + 0.6 * skill) or sim.cores[me].over > 40:
				_loose()
				aim = Weight.CANCEL
			return
		var patience := 54 if float(load_[2]) >= 3.0 else 30
		if pc and to < 0 and job < 0 and lost_target >= patience and sim.cores[p.core].wound > 60 and lv >= 2 and skill >= 0.62 and p.core == me:
			# Линия закрылась — отмена, смена угла. Это видимый уход от обязательства, без выстрела в стену.
			_loose()
			aim = Weight.CANCEL
			return
		if pc and p.core == me and not permitted and lv == 3:
			# Специалист коротких ударов теряет замах, если линия закрылась надолго, а не меняет стиль.
			_loose()
			aim = Weight.CANCEL
		elif permitted and steady > react / 3 and ((lv >= want and sure) or p.core != me or (close and lv >= 2 and load_[2] < 3.0) or (foe != null and enemy_hp <= bite + (int(sim.rules.pay) if enemy_tied > 20 else 0) and not enemy_shield)): _loose()
		elif permitted and signature and to >= 0 and prize and steady > 1 and sim.cores[p.core].wound >= sim.rules.wind: _loose()      # враг пойман на промахе: бить, не дожидаясь силы
		elif to < 0 and lv == 3 and sim.cores[p.core].over > 60:      # цели нет: опытный гасит ядро, новичок бросает в пустоту и платит
			_loose()
			if rng.randf() < skill: aim = Weight.CANCEL
		return
	press = false
	if pc and leaps>3.0 and pulls and p.pull_cd==0 and _leap(sim,p,c,foe):
		jump=true
		sleep=0
		return
	if pc and skill >= 0.60 and _recall_choice(sim,p,c):
		# Та же ЛКМ, тот же возврат силой 1: сначала создаём линию, потом используем её.
		press = true
		jump = false
		sleep = 12
		return
	# Шип быстрее подбирает собственное лежащее ядро ручным возвратом. Это обычная
	# кнопка и обычная скорость цепи, а не скрытое сокращение восстановления.
	if pc and (pause < 0.6 or foe != null and foe.pinned > 0 and rng.randf() < 0.10 + 0.40 * skill) and _quick_return(p,c):
		press=true
		jump=false
		sleep=0
		return
	jump = pulls and p.pull_cd == 0 and (not pc or leaps<=3.0) and _leap(sim, p, c, foe)
	if jump:
		sleep = 0
		return
	if p.hook or p.pull > 0: return
	if c.warm > 0 and foe != null and sim.near(p, foe.x, foe.y, 60000):      # прилетел с горячим ядром: бить сразу
		press = true
		var to := _position(sim,foe) - Vector2(p.x,p.y) if pc else Vector2(foe.x-p.x,foe.y-p.y)
		aim = Weight.angle(int(to.x),int(to.y))
		want = c.warm_lv
		return
	if (not pc or skill < 0.60) and (c.state == Weight.LIE or c.state == Weight.FLY) and c.by == me and c.stuck == 0 and skill >= 0.35:
		for q in sim.players:                              # враг между мной и ядром: рывок ударит в спину
			if q.id == me or not q.alive or q.safe > 0: continue
			var s := Geometry2D.get_closest_point_to_segment(Vector2(q.x, q.y), Vector2(c.x, c.y), Vector2(p.x, p.y))
			if s.distance_to(Vector2(q.x, q.y)) < 5500 and rng.randf() < (0.15 * skill * maxf(0.7,yanks) if pc and skill > 0.6 else 0.12 * skill * yanks):
				# В PC опытные проверяют реальную линию возврата на текущем расположении, не гадают через стены.
				if pc and skill > 0.6 and q.id not in sim.yank_targets(c): continue
				press = true
				sleep = 12
				return
	if not pc and c.state == Weight.HOME and c.by == me and rng.randf() < 0.25 * skill:      # кого-то держит цепь после промаха: миг для удара
		for q in sim.players:
			if q.id != me and q.alive and q.tied > 24 and q.safe == 0 and sim.near(p, q.x, q.y, sim.reach(p)) and _line(sim, p, Weight.angle(q.x - p.x, q.y - p.y), 1, Vector2(q.x, q.y)):
				job = -1
				_start(p, q)
				if pc: _desktop_plan(sim, p, q)
				return
	if pc and foe != null and skill >= 0.4 and (p.heated > 0 or _remaining(sim,_state(sim,foe),SGAP) > 20 and sim.near(p, foe.x, foe.y, 50000)): sleep = 0      # момент: не мешкать
	if sleep > 0: return
	if pc and foe != null and sim.PLAYERS == 8 and sim.duel == 0 and not sim.near(p, foe.x, foe.y, 32000):      # начало боя - сборы: издалека сам драку не начинает, но вблизи отвечает
		if rng.randf() > 0.1 + _fury(sim):
			sleep = 30
			if rng.randf() < 0.3: job = _crate(sim, p, foe)
			if job >= 0:
				press = true
				aim = p.face
			return
	match c.state:
		Weight.HOME:
			if foe != null and (taps or (not pc and skill < 0.4 and load_[0] >= 1.0 and rng.randf() < 0.05)) and sim.near(p, foe.x, foe.y, 36000) and _target(sim, p) >= 0:
				quick = 14
				press = true
				aim = -1
				sleep = rng.randi_range(50, 110)
				return
			if taps and foe != null and sim.near(p, foe.x, foe.y, 45000): return
			if foe != null and sim.near(p, foe.x, foe.y, sim.reach(p) + 9000) and _target(sim, p) >= 0:
				job = -1
				_start(p, foe)
				if pc: _desktop_plan(sim, p, sim.players[_target_id] if _target_id >= 0 else foe)
				return
			if rng.randf() < (0.025 if foe == null or not sim.near(p, foe.x, foe.y, 55000) else 0.010): job = _crate(sim, p, foe)      # ящики бьёт не подряд, а с передышкой
			else: job = -1
			if job >= 0:
				press = true
				aim = p.face

func _quick_return(p: Weight.Player,c: Weight.Core) -> bool:
	return p.core<0 and not p.down and not p.hook and p.pull==0 and p.recover==0 and p.grab==0 and p.dash==0 and p.open==0 and p.tied==0 and c.by==me and c.state==Weight.LIE and c.stuck==0 and Vector2(c.x-p.x,c.y-p.y).length()>8500

# Наковальня делает короткий осознанный шаг за противника, чтобы натянуть линию
# «ядро — враг — боец». При закрытом маршруте включается обычный поиск пути.
func _return_position(sim: Weight,p: Weight.Player,foe: Weight.Player) -> Vector2:
	var c := sim.cores[me]
	if p.core>=0 or p.pull>0 or p.hook or c.by!=me or c.state not in [Weight.LIE,Weight.FLY] or c.stuck>0: return Vector2.ZERO
	var here := Vector2(p.x,p.y)
	var ball := Vector2(c.x,c.y)
	var target := _position(sim,foe)
	if _remaining(sim,_state(sim,foe),SSAFE)>20: return Vector2.ZERO
	if here.distance_to(target)>33000 or ball.distance_to(target)>42000 or ball.distance_to(target)<8500: return Vector2.ZERO
	if Geometry2D.get_closest_point_to_segment(target,ball,here).distance_to(target)<5000: return Vector2.ZERO
	var dest := target+(target-ball).normalized()*11500.0
	var move := dest-here
	if move.length()>27000 or move.length()<900 or not sim.inside(int(dest.x),int(dest.y)):return Vector2.ZERO
	for i in range(1,6):
		var at := here+move*float(i)/5.0
		if sim._blocked(int(at.x),int(at.y)) or hot.has(sim.cell(int(at.x),int(at.y))): return Vector2.ZERO
	return move.normalized()

## Читаем линию возврата как игрок: вначале позиция, затем та же кнопка.
## Атака не происходит в первый же кадр, когда враг случайно вошёл в линию.
func _recall_choice(sim: Weight,p: Weight.Player,c: Weight.Core) -> bool:
	if p.down or p.hook or p.pull > 0 or p.open > 0 or p.tied > 0 or c.by != me or c.stuck > 0 or c.state not in [Weight.FLY,Weight.LIE]:
		_recall_enemy = -1
		return false
	if sim.tick - _recall_check < 3: return false
	_recall_check = sim.tick
	var ball := Vector2(c.x,c.y)
	var owner := Vector2(p.x,p.y)
	var possible := false
	for q in sim.players:
		if q.id == me or not q.alive: continue
		var to := _position(sim,q)
		if Geometry2D.get_closest_point_to_segment(to,ball,owner).distance_to(to) <= 6600:
			possible = true
			break
	if not possible:
		_recall_enemy = -1
		return false
	var targets := sim.yank_targets(c)
	if targets.is_empty():
		_recall_enemy = -1
		return false
	var target := _recall_enemy if _recall_enemy in targets else int(targets[0])
	if target != _recall_enemy:
		_recall_enemy = target
		_recall_since = sim.tick
		return false
	var delay := maxi(3,roundi(react * (0.32 if yanks > 3.0 else 0.58)))
	if sim.tick-_recall_since < delay: return false
	_recall_enemy = -1
	recall_plans+=1
	return true

## Лететь ли по цепи к ядру: уйти от удара, догнать безоружного, ворваться с горячим ядром.
func _leap(sim: Weight, p: Weight.Player, c: Weight.Core, foe: Weight.Player) -> bool:
	if c.state != Weight.LIE and c.state != Weight.FLY: return false
	var scared := sim.tick - alarm < 10 or hot.has(sim.cell(p.x, p.y))
	if rng.randf() > (0.5 if scared else 0.10) * skill * leaps or not sim.can_pull(p): return false
	if hot.has(sim.cell(c.x, c.y)): return false
	if scared: return true
	if foe == null: return false
	var far := Vector2(foe.x - c.x, foe.y - c.y).length()
	var bare := sim.cores[foe.id].by != foe.id or not sim.cores[foe.id].state in [Weight.HOME, Weight.HOLD]
	return far < (70000 if leaps > 3.0 else 48000) and (bare or p.hp > foe.hp or p.hp == int(sim.rules.hp) or leaps > 3.0) and foe.safe < 40

func _start(p: Weight.Player, foe: Weight.Player) -> void:
	press = true
	aim = _to if pc and _to >= 0 else Weight.angle(foe.x - p.x, foe.y - p.y)
	steady = 0
	lost_target = 0

## Стратегия следующего броска определяется один раз по видимому состоянию врага.
func _desktop_plan(sim: Weight, p: Weight.Player, foe: Weight.Player) -> void:
	if skill < 0.55 or foe == null: return
	var close := sim.near(p, foe.x, foe.y, 26000)
	var state := _state(sim,foe)
	var enemy_hp := int(state[SHP])
	var enemy_shield := bool(state[SSHIELD])
	var weights := PackedFloat32Array([float(load_[0]), 1.7 * float(load_[1]), (0.5 + 1.2 * skill) * float(load_[2]) * DEADLY])
	var factors := Vector3(1.0, 1.0, 1.0)
	if enemy_shield or enemy_hp == 1: factors = Vector3(4.0, 1.1, 0.32)
	elif p.heated > 20: factors = Vector3(0.25, 3.0, 1.2)      # попал лёгким: следующий замах быстрый, пора сильным
	elif _remaining(sim,state,SGAP) > 24: factors = Vector3(0.5, 3.0, 0.9)      # поверил обману: быстрый сильный успеет
	elif _remaining(sim,state,SOPEN) > 0 or _remaining(sim,state,STIED) > 8 or _remaining(sim,state,SRECOVER) > 12: factors = Vector3(2.6, 2.0, 0.75)
	elif bool(state[SHOLD]) and close: factors = Vector3(2.2, 1.3, 0.62)
	elif _remaining(sim,state,SDASH_CD) <= 4: factors = Vector3(1.9, 1.35, 0.72)
	elif enemy_hp == 2: factors = Vector3(0.75, 2.1, 0.8)
	elif not close: factors = Vector3(0.9, 1.3, 1.8)
	for i in 3: weights[i] *= factors[i]
	# У тяжёлого Колокола не случайная общая мета: он сохраняет длинный и читаемый замах.
	if float(load_[2]) >= 3.0 and enemy_hp >= 3 and not enemy_shield: weights[2] *= 2.0
	if bool(state[SGUARD]):                            # закрылся блоком: лёгкий отскочит
		weights[1] *= 3.0
		weights[2] *= 0.2 if enemy_hp == 2 else 2.0      # сквозь блок смертельный оставит одно деление, а от двух столько же оставит и сильный
	want = maxi(1,_strength(weights))

func _light_will_do(sim: Weight, q: Weight.Player) -> bool: return q.pinned > 0 or q.shield or q.hp == 1

func _loose() -> void:
	press = false
	job = -1
	steady = 0
	sleep = int(rng.randi_range(28 if pc else 40, int(lerpf(120, 60, skill) if pc else lerpf(150, 70, skill))) * (lerpf(1.0, pause, 0.55) if pc else pause) * hurry * calm_)      # на компьютере спешка давала Шипу три победы из четырёх при равном умении
	_mood()

## Угол на лучшую цель с упреждением или -1. Считается не каждый тик.
var _to := -1
var _at := -99
func _target(sim: Weight, p: Weight.Player) -> int:
	if sim.tick - _at < 4: return _to
	_at = sim.tick
	_to = -1
	_target_id = -1
	var lv := sim.level(sim.cores[p.core].heat) if p.core >= 0 else 2
	if p.armed > 0: lv = 1 if p.trick == Trick.TRIPLE else 2
	var speed_ := float(Weight.per(sim.rules.fly[lv - 1])) * (float(sim.rules.titan[1]) / 100.0 if p.titan > 0 else 1.0)
	if p.armed > 0 and p.trick == Trick.BANK and skill >= 0.5:      # рикошет сперва ищет удар от стены: он вдвое сильнее
		_to = _desktop_bank(sim, p, 1)
		if _to >= 0:
			_target_id = _pc_bank_enemy
			return _to
	var best := 1e18
	for q in sim.players:
		if q.id == me or not q.alive: continue
		var state := _state(sim,q)
		var safe_ := _remaining(sim,state,SSAFE)
		if safe_ > 40: continue
		var from_ := Vector2(p.x,p.y)
		var predicted := _position(sim,q) if pc else Vector2(q.x,q.y)
		var d := predicted - from_
		var worth := d.length() * (1.0 + 1.2 * int(state[SHP]) / int(sim.rules.hp)) * (0.5 if _remaining(sim,state,STIED) > 15 else 1.0)
		if skill > 0.65 and (bool(state[SHOLD]) or not bool(state[SHOME])): worth *= 0.7
		if d.length() > sim.reach(p) + 6000: continue
		var t := d.length() / speed_
		var velocity := Vector2(state[SVX],state[SVY])*clampf(skill*1.15,0,1)
		var to := predicted + velocity*t
		if pc and skill > 0.6:
			var exact := intercept_ticks(d,velocity,speed_)
			if exact >= 0.0: t = minf(exact,float(sim.reach(p)+5000)/speed_)
			if safe_ > t + sim.rules.wind: continue
			if _remaining(sim,state,SOPEN) > 0 or _remaining(sim,state,STIED) > 10 or _remaining(sim,state,SRECOVER) > 10: worth *= 0.65
			# Ускорение рывка меняется быстро; не считаем его бесконечным.
			if int(state[SDASH]) > 0: t = minf(t,float(_remaining(sim,state,SDASH)))
			to = _project(sim,predicted,velocity,t)
		if worth > best: continue
		var lead := to - from_
		var a := Weight.angle(int(lead.x),int(lead.y))
		if not _line(sim,p,a,lv,to): continue
		best = worth
		_to = a
		_target_id = q.id
	if _to < 0 and pc and skill >= 0.66:
		_to = _desktop_bank(sim,p,lv)
		if _to >= 0: _target_id = _pc_bank_enemy
	if _to < 0 and sim.cells.has(Weight.POST): _to = _bank(sim,p,lv)
	return _to

## Планируем отскок от борта или колонны — отражаем видимую цель и обязательно
## проверяем реальные точки пути тем же Weight.lane. Ядро не получает ни дальность, ни силу.
var _pc_bank_at := -99
var _pc_bank_angle := -1
var _pc_bank_enemy := -1
func _desktop_bank(sim: Weight,p: Weight.Player,lv: int) -> int:
	if sim.tick - _pc_bank_at < 24: return _pc_bank_angle
	_pc_bank_at = sim.tick
	_pc_bank_angle = -1
	_pc_bank_enemy = -1
	if sim.mark(p,lv) == Weight.HEAT: return -1
	var start := Vector2(p.x,p.y)
	var reach_ := float(sim.reach(p))
	var foes: Array[Weight.Player] = sim.players.filter(func(q):return q.id!=me and q.alive and _remaining(sim,_state(sim,q),SSAFE)<35 and Vector2(q.x-p.x,q.y-p.y).length()<reach_+8000)
	foes.sort_custom(func(a,b):return Vector2(a.x-p.x,a.y-p.y).length_squared()<Vector2(b.x-p.x,b.y-p.y).length_squared())
	if foes.is_empty(): return -1
	var surfaces: Array[Vector2i] = [Vector2i(0,sim.x0+Weight.CR),Vector2i(0,sim.x1-Weight.CR),Vector2i(1,sim.y0+Weight.CR),Vector2i(1,sim.y1-Weight.CR)]
	var colliders: Array[int] = []
	for i in sim.cells.size():
		if Weight.solid(sim.cells[i]) and start.distance_to(Vector2(sim.mid(i))) <= reach_+9000: colliders.append(i)
	colliders.sort_custom(func(a,b):return start.distance_squared_to(Vector2(sim.mid(a)))<start.distance_squared_to(Vector2(sim.mid(b))))
	const EDGE := 4700+Weight.CR
	for i in colliders.slice(0,8):
		var m := sim.mid(i)
		var xface := Vector2i(0,m.x-EDGE if p.x<m.x else m.x+EDGE)
		var yface := Vector2i(1,m.y-EDGE if p.y<m.y else m.y+EDGE)
		if xface not in surfaces: surfaces.append(xface)
		if yface not in surfaces: surfaces.append(yface)
	var speed_ := float(Weight.per(sim.rules.fly[lv-1]))
	var best := INF
	for q in foes.slice(0,2):
		var state := _state(sim,q)
		var base := _position(sim,q)
		var velocity := Vector2(state[SVX],state[SVY])*clampf(skill*0.95,0,1)
		for wall in surfaces:
			var axis := wall.x
			var plane := float(wall.y)
			# И стрелок, и цель по одну сторону отражающей плоскости.
			if (start[axis]-plane)*(base[axis]-plane) <= 0.0: continue
			var mirror := base
			mirror[axis]=2.0*plane-base[axis]
			var dist_ := start.distance_to(mirror)
			if dist_>reach_+5000 or dist_<8500: continue
			var target := _project(sim,base,velocity,dist_/speed_)
			if (start[axis]-plane)*(target[axis]-plane)<=0.0: continue
			mirror=target
			mirror[axis]=2.0*plane-target[axis]
			var d := mirror-start
			if d.length()>reach_+5000: continue
			var a := Weight.angle(int(d.x),int(d.y))
			var pts: PackedVector2Array = sim.lane(p,a,lv).pts
			if pts.size()<3: continue
			# Засчитывается только участок после настоящего отскока, а не воображаемое зеркало.
			var length_ := pts[0].distance_to(pts[1])
			for k in range(1,pts.size()-1):
				var near_ := Geometry2D.get_closest_point_to_segment(target,pts[k],pts[k+1])
				var miss_ := target.distance_to(near_)
				var cost := length_+pts[k].distance_to(near_)+miss_*2.0
				if miss_<=4900 and cost<best:
					best=cost
					_pc_bank_angle=a
					_pc_bank_enemy=q.id
				length_+=pts[k].distance_to(pts[k+1])
	if _pc_bank_angle>=0: bank_plans+=1
	return _pc_bank_angle

## Прямой дороги нет: попасть от швартовой тумбы. Считается редко, это дорого; слабый бот тумбы не замечает.
var _way := -1
var _way_at := -99
func _bank(sim: Weight, p: Weight.Player, lv: int) -> int:
	if sim.tick - _way_at < 24 or sim.tick % sim.PLAYERS != me: return _way
	_way_at = sim.tick
	_way = -1
	if rng.randf() > skill: return -1
	for i in sim.cells.size():
		if sim.cells[i] != Weight.POST: continue
		var m := sim.mid(i)
		var d := Vector2(m.x - p.x, m.y - p.y)
		if d.length() > sim.reach(p): continue
		for off: float in [-2600.0, 0.0, 2600.0]:
			var to := d + d.normalized().orthogonal() * off
			var a := Weight.angle(int(to.x), int(to.y))
			var pts: PackedVector2Array = sim.lane(p, a, lv).pts
			for q in sim.players:
				if q.id == me or not q.alive or q.safe > 40: continue
				for k in range(1, pts.size() - 1):
					if Geometry2D.get_closest_point_to_segment(Vector2(q.x, q.y), pts[k], pts[k + 1]).distance_to(Vector2(q.x, q.y)) < 5000:
						_way = a
						return a
	return -1

func _line(sim: Weight, p: Weight.Player, a: int, power: int, to: Vector2) -> bool:
	var way := sim.lane(p, a, power)
	if sim.mark(p, power) == Weight.HEAT and way.pts[way.pts.size() - 1].distance_to(to) < sim.rules.burst: return true      # заденет взрывом
	for k in way.pts.size() - 1:
		if Geometry2D.get_closest_point_to_segment(to, way.pts[k], way.pts[k + 1]).distance_to(to) < 5000: return true
	return false

## Ближайший ящик по четырём сторонам, до которого стоит бросить.
func _crate(sim: Weight, p: Weight.Player, foe: Weight.Player) -> int:
	if foe != null and sim.near(p, foe.x, foe.y, 30000) and rng.randf() < 0.9: return -1
	var out := -1
	var best := 99
	for n in 4:
		var d: Vector2i = Weight.DIRS[n]
		for k in range(1, 5):
			var x := p.x / U + d.x * k
			var y := p.y / U + d.y * k
			var what := sim.at(x, y)
			if what == Weight.FREE: continue
			if what == Weight.CHEST: best = -1
			elif what == Weight.BOILER and k == 4 and rng.randf() < 0.02: best = 0
			elif (what != Weight.CRATE and what != Weight.IRON) or k >= best: break
			else: best = k
			job_lv = 2 if what == Weight.CHEST or what == Weight.IRON and rng.randf() < 0.4 + skill * 0.6 else 1
			out = [0, 2048, 1024, 3072][n]
			break
	return out

## Чужое ядро, которое уже летит в меня и которое я успел заметить.
func _threat(sim: Weight, p: Weight.Player) -> Weight.Core:
	var earliest: Weight.Core = null
	var impact := 1e9
	for c in sim.cores:
		if not c.hits() or c.by == me or c.watched & (1 << me) or (c.state == Weight.BACK and c.hurt.has(me)):
			seen.erase(c.id)
			brave.erase(c.id)
			parry.erase(c.id)
			duck.erase(c.id)
			guard_lead.erase(c.id)
			guard_miss.erase(c.id)
			parry_miss.erase(c.id)
			_threat_stamp.erase(c.id)
			continue
		if pc:
			var stamp := (c.born * 8 + c.state) * 4 + mini(c.power, 3)      # потеряло силу о чужое ядро - решает заново
			if int(_threat_stamp.get(c.id,-1)) != stamp:
				# Ручной возврат — новый видимый удар, а не телепатическая реакция из старого замаха.
				seen.erase(c.id)
				brave.erase(c.id)
				parry.erase(c.id)
				duck.erase(c.id)
				guard_lead.erase(c.id)
				guard_miss.erase(c.id)
				parry_miss.erase(c.id)
				_threat_stamp[c.id] = stamp
		var d := Vector2(p.x - c.x, p.y - c.y)
		var v := Vector2(c.vx, c.vy)
		if v.length_squared() < 1.0: continue
		var t := d.dot(v) / v.length_squared()
		if t < 0 or t > lerpf(50, 80, skill) or (d - v * t).length() > 8000: continue
		var entry := maxf(0.0, t - sqrt(maxf(0.0, 8000.0 * 8000.0 - (d - v * t).length_squared())) / v.length())
		if c.state == Weight.FLY and entry * v.length() > c.left: continue
		if not seen.has(c.id):
			seen[c.id] = sim.tick
			parry[c.id] = parries and rng.randf() < (0.45 if skill < 0.65 else 0.55) * skill + parry_      # с ядром в руках уйти трудно: опытный отбивает
			duck[c.id] = rng.randf() < 0.15 + 0.6 * skill
			if pc and sim.rules.block:                  # блок: от лёгкого почти всегда, сильный его пробьёт; перехват в последний миг удаётся опытному
				# Щит треснул - бережёт его и уходит ногами. Ловят редко, и чем сильнее удар, тем реже.
				var spare := 1.0 if int(sim.rules.guard_max) == 0 else [1.0, 0.70, 0.30][clampi(p.wear, 0, 2)] as float
				brave[c.id] = grabs and rng.randf() < clampf(lerpf(0.10, 0.78, skill) + brave_, 0.05, 0.95) * spare * float([1.0, 0.6, 1.2][clampi(c.power, 1, 3) - 1])
				if brave[c.id] and sim.PLAYERS == 8 and c.power >= 2 and sim.can_dash(p) and rng.randf() < clampf((skill - 0.45) * 2.0, 0.0, 0.9):      # сильный удар щит пробьёт: опытный бережёт щит и уходит рывком
					brave[c.id] = false
					duck[c.id] = true
				var keen := rng.randf() < clampf(lerpf(-0.10, 0.18, skill) + brave_ * 0.5, 0.0, 0.6) * float([1.0, 0.6, 0.3][clampi(c.power, 1, 3) - 1])
				guard_lead[c.id] = clampi(roundi(rng.randfn(3.5, 1.6) if keen else rng.randfn(17.0, 5.0)), 1, 30)
				guard_miss[c.id] = roundi(rng.randfn(0.0, lerpf(420.0, 90.0, skill)))
				parry_miss[c.id] = roundi(rng.randfn(0.0,lerpf(160.0,28.0,skill)))
			elif pc:
				brave[c.id] = grabs and rng.randf() < clampf(lerpf(-0.12, 0.62, skill) + brave_, 0.0, 0.90)
				guard_lead[c.id] = clampi(roundi(rng.randfn(lerpf(8.5, 2.3, skill), lerpf(4.0, 1.4, skill))), 1, 14)
				guard_miss[c.id] = roundi(rng.randfn(0.0, lerpf(340.0, 70.0, skill)))
				parry_miss[c.id] = roundi(rng.randfn(0.0,lerpf(160.0,28.0,skill)))
			else: brave[c.id] = grabs and rng.randf() < lerpf(-0.25, 0.20, skill) + brave_
		if sim.tick - seen[c.id] >= react and entry < impact:
			earliest = c
			impact = entry
	if earliest != null: return earliest
	for q in sim.players:                          # чужой прицел лёг на меня: уйти с линии
		if q.id == me or not q.alive or q.core < 0:
			if pc: seen.erase(10 + q.id)             # новый замах снова требует реакции
			continue
		var c := sim.cores[q.core]
		var d := Vector2(p.x - q.x, p.y - q.y)
		if d.length() > 50000 or absi(Weight.turn(Weight.angle(int(d.x), int(d.y)) - q.way())) > 110:
			seen.erase(10 + q.id)
			continue
		if not seen.has(10 + q.id): seen[10 + q.id] = sim.tick
		if sim.tick - seen[10 + q.id] >= react * 2 and rng.randf() < skill:
			return c
	return null

## Шаг вбок с линии удара туда, где есть место.
func _aside(sim: Weight, p: Weight.Player, c: Weight.Core, v: Vector2) -> Vector2:
	var d := Vector2(p.x - c.x, p.y - c.y)
	if v.length() < 1.0: v = d
	if pc and skill>=0.62 and c.hits():
		var closest := maxf(0.0,Vector2(p.x-c.x,p.y-c.y).dot(v)/maxf(1.0,v.length_squared()))
		var horizon_ := clampf(closest+5.0,6.0,28.0)
		var best := -INF
		var out := Vector2.ZERO
		for k in 8:
			var w := Vector2.from_angle(k*PI/4)
			var m := _escape_measure(sim,p,c,w,horizon_)
			var safe_ := minf(m.x,Weight.CR+Weight.PR+5000)+minf(m.y,12000.0)*(0.85 if closest>12.0 else 0.30)
			if safe_>best:
				best=safe_
				out=w
		return out
	if skill > 0.65:                                 # опытный смотрит, где за шаг-другой уйдёт дальше всего от линии удара
		var n := v.orthogonal().normalized()
		var best := -1.0
		var out := Vector2.ZERO
		for k in 8:
			var w := Vector2.from_angle(k * PI / 4)
			var q := Vector2(p.x, p.y)
			for s in 4:
				var r := q + w * 2600.0
				if sim._blocked(int(r.x), int(r.y)): break
				q = r
			var far := absf((q - Vector2(c.x, c.y)).dot(n))
			if far > best:
				best = far
				out = w
		return out
	var off := d - v * d.dot(v) / maxf(1.0, v.length_squared())
	var way := off.normalized() if off.length() > 500 else (v.orthogonal() * side).normalized()
	for w: Vector2 in [way, -way]:
		if not sim._blocked(p.x + int(w.x * 2600), p.y) and not sim._blocked(p.x, p.y + int(w.y * 2600)): return w
	return way

## Учебный соперник встаёт в четырёх клетках напротив игрока, чтобы между ними было чисто.
func _spot(sim: Weight, p: Weight.Player) -> int:
	var q := sim.players[0]
	var best := 1e9
	var out := -1
	var here := sim.cell(p.x, p.y)
	var open_ := not sim.near(p, sim.mid(here).x, sim.mid(here).y, 1600) or _line(sim, p, Weight.angle(q.x - p.x, q.y - p.y), 1, Vector2(q.x, q.y))
	for i in dist.size():
		if dist[i] < 0: continue
		var m := sim.mid(i)
		var d := Vector2(q.x - m.x, q.y - m.y)
		var way := sim.path(m.x, m.y, Weight.angle(int(d.x), int(d.y)), 1, int(d.length()))
		var v := absf(d.length() / U - 4.0) * 3.0 + dist[i] * 0.5 + (0.0 if way.pts.size() == 2 and way.crates.is_empty() and way.pts[1].distance_to(Vector2(q.x, q.y)) < 3000 else 60.0)
		if i == here and not open_: v += 60.0          # отсюда бросок задевает ящик, даже из середины клетки
		if v < best:
			best = v
			out = i
	return out

## Учебный соперник: раз в несколько секунд медленно бросает в игрока.
func _lesson(sim: Weight, p: Weight.Player) -> void:
	var q := sim.players[0]
	var d := Vector2(q.x - p.x, q.y - p.y)
	if p.core >= 0:
		press = true
		aim = Weight.angle(int(d.x), int(d.y))
		steady += 1
		var release_ := steady > 50
		if pc:
			# 50 тиков на мобильном давали силу 1, на ПК уже силу 2.
			# Ученик должен получить повторяемую слабую подачу для отбива/перехвата.
			var held := sim.cores[p.core]
			var rate := int(sim.rules.heat)*int(sim.rules.heat_up[p.up[Weight.HEAT]])*sim.heat_rate()/10000
			release_ = sim.level(held.heat) >= 2 if heavy else held.wound>=int(sim.rules.wind) and (steady>=24 or held.heat+rate>=int(sim.rules.steps[1]))
		if release_:
			press = false
			steady = 0
			sleep = 60
	else:
		press = sleep == 0 and sim.cores[me].state == Weight.HOME and d.length() > 25000 and d.length() < 45000 and _line(sim, p, Weight.angle(int(d.x), int(d.y)), 1, Vector2(q.x, q.y))
		steady = 0
