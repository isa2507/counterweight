class_name WeightAhead
extends RefCounted
## Бой по сети без остановок. Ход друга опоздал - шаг играется наугад, а когда настоящий ход приехал и оказался другим,
## бой возвращается к последнему верному шагу и проигрывается заново за доли миллисекунды. Совпало - не меняется ничего.
## Итог боя и выбывание объявляются только по верным шагам.

const MAX := 9                        # дальше этого вслепую не уходим: 150 мс
const GRAVE := ["out", "wreck"]       # угаданным верить нельзя

var link: WeightLink
var sim: Weight
var me := 0
var slip := []                        # на сколько рисунок отстал от поправки: бойцы, потом ядра
var fixes := 0                        # сколько раз поправляли
var stalls := 0                       # сколько тиков стояли

var _sure := 0                        # до этого шага бой верный и снимок сделан здесь
var _base := []                       # снимок; пусто - весь бой сейчас верный
var _guess := {}                      # угаданные ходы по шагам
var _late := []                       # события, которые надо показать
var _wait := {}                       # выбывания по шагам, ждут подтверждения
var _shown := []                      # [шаг, ключ]: что уже показано
var _tape: WeightReplay
var _fields: PackedStringArray

func _init(l: WeightLink, s: Weight, mine: int) -> void:
	link = l
	sim = s
	me = mine
	_tape = WeightReplay.new(s)
	_fields = _tape.sim_fields
	_sure = link.step
	for i in sim.PLAYERS * 2: slip.append(Vector2.ZERO)

func sure() -> bool: return _base.is_empty()

func _save() -> void:
	_sure = link.step
	_base = [_tape._dump(sim, _fields), sim.players.map(func(p: Variant) -> Array: return _tape._dump(p, _tape.player_fields)), sim.cores.map(func(c: Variant) -> Array: return _tape._dump(c, _tape.core_fields))]

func _load() -> void:
	_tape._restore(sim, _fields, _base[0])
	for n in sim.PLAYERS:
		_tape._restore(sim.players[n], _tape.player_fields, _base[1][n])
		_tape._restore(sim.cores[n], _tape.core_fields, _base[2][n])
	link.step = _sure

func _where() -> Array:
	var a := []
	for p in sim.players: a.append(Vector2(p.x, p.y) / Weight.U)
	for c in sim.cores: a.append(Vector2(c.x, c.y) / Weight.U)
	return a

## Один шаг: по настоящим ходам, а если их ещё нет, по догадке.
func _step() -> void:
	var n := link.step
	var real := n < link.known()
	var foe: Array
	if real:
		foe = link.their(n)
		_guess.erase(n)
	else:
		if _base.is_empty(): _save()
		foe = link.guess()
		_guess[n] = foe
	var mine := link.my(n)
	sim.step([mine, foe] if me == 0 else [foe, mine])
	link.step = n + 1
	link.mark(sim, n + 1)
	_wait.erase(n)
	for e: Dictionary in sim.events:
		if e.e in GRAVE:
			if not _wait.has(n): _wait[n] = []
			_wait[n].append(e)
		else: _show(n, e)

## После поправки то же событие могло сдвинуться на пару шагов: второй раз не показываем.
func _show(n: int, e: Dictionary) -> void:
	var key := "%s %s %s %s" % [e.e, e.get("p", ""), e.get("by", ""), e.get("c", "")]
	for s: Array in _shown:
		if s[1] == key and (s[0] == n or s[2] and absi(s[0] - n) < MAX):
			s[0] = n
			s[2] = false
			return
	_shown.append([n, key, false])
	_late.append(e)

## Пришли настоящие ходы: сверить с догадками.
func _correct() -> void:
	if _base.is_empty(): return
	var real := link.known()
	var till := link.step
	var wrong := till - _sure > MAX * 2                    # снимок устарел: сделать новый
	for n: int in _guess.keys():
		if n >= real: continue
		if _guess[n] != link.their(n): wrong = true
		_guess.erase(n)
	if not wrong:
		if real >= till: _base = []
		return
	var old := _where()
	for s: Array in _shown: s[2] = s[0] >= _sure
	_load()
	_base = []
	_guess.clear()
	fixes += 1
	while link.step < till and not sim.over: _step()
	var now := _where()
	for i in old.size():
		var gap: Vector2 = old[i] - now[i]
		slip[i] = slip[i] + gap if gap.length() < 3.0 else Vector2.ZERO
	for s: Array in _shown: s[2] = false

## Тик игры. Ложь: стоим, друг слишком отстал.
func tick(human: Callable) -> bool:
	_late = []
	_correct()
	var go := not sim.over and link.step - link.known() < MAX
	if go:
		while link.wants(): link.push(human.call())
		_step()
	elif not sim.over: stalls += 1
	var safe := link.step if _base.is_empty() else mini(link.step, maxi(_sure, link.known()))
	for n: int in _wait.keys():
		if n < safe:
			_late.append_array(_wait[n])
			_wait.erase(n)
	link.forget(link.step if _base.is_empty() else _sure)
	while not _shown.is_empty() and _shown[0][0] < link.step - 60: _shown.pop_front()
	sim.events.assign(_late)
	return go or not _late.is_empty()

## Насколько притормозить или ускорить часы, чтобы оба шли вровень: на глаз незаметно.
func pace() -> float:
	var d := link.early
	return 1.0 if absf(d) < 0.3 else 1.0 - clampf(d * 0.012, -0.04, 0.04) if absf(d) < 4.0 else 1.0 - signf(d) * 0.12
