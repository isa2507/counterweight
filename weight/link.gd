class_name WeightLink
extends RefCounted
## Дуэль с другом по одной сети, без сервера. Ходят только нажатия: бой у обоих считается одинаково, след боя сверяется.
## Ввод шага N нажат на LAG шагов раньше. Не доехал вовремя - шаг играется наугад и потом поправляется, это weight/ahead.gd. Нумерация сквозная на все раунды.
## Пакетам из сети не верим: длина, номера и значения проверяются, объекты не разбираются.

const PORT := 47635
const LAG := 3                        # шагов между нажатием и ходом: 50 мс. С двумя поправок в сто раз больше
const MANY := 40                      # столько неподтверждённых ходов в одном пакете
const HEAD := 26                      # байт до ходов
const WIRE := 6                       # байт на ход
const MARK := 30                      # раз в столько шагов сверяется след
const QUIET := 9000                   # мс тишины: связь потеряна
enum { OFF, HOST, SEEK, READY, LOST }
enum { ASK = 1, INFO, MOVES, BYE, JIG }
var their_jig := -1                   # друг начал танец: бой его не знает, это только вид
var _jigs := 0                        # который мой танец и последний услышанный
var _jig_heard := 0

var state := OFF
var why := ""                         # почему не вышло, словами для экрана
var host := false
var address := ""                     # адрес, набранный руками
var mine := {"hero": 0, "ball": 0, "trick": -1, "spare": -1}
var theirs := {"hero": 0, "ball": 0, "trick": -1, "spare": -1}
var deal := {"seed": 0, "arena": 0, "map": 0}      # о чём договорились, решает хозяин
var bout := 0                         # номер дуэли: хозяин начал новую, число выросло
var playing := 0                      # какую дуэль играю я
var halted := false                   # я на паузе
var their_halt := false
var version := 0
var step := 0                         # сколько шагов уже сыграно, вместе с угаданными
var keep := 0                         # ходы раньше этого шага больше не понадобятся
var talk := 0                         # чьи ходы шлём: и после боя, пока друг не получил последние
var early := 0.0                      # на сколько шагов я впереди друга, сглажено

var _udp := PacketPeerUDP.new()
var _to := ""
var _port := 0
var _key := 0                         # случайное число этой встречи: чужие пакеты не подходят
var _heard := 0
var _said := 0
var _out: Array[PackedByteArray] = []      # мои ходы с номера _out_from
var _out_from := 0
var _in := {}                         # ходы друга по номерам
var _in_next := 0                     # до этого номера ходы друга есть все
var _marks := {}

static func places() -> Array:
	var a := []
	for s in IP.get_local_addresses():
		var p := s.split(".")
		if p.size() == 4 and (p[0] == "192" and p[1] == "168" or p[0] == "10" or p[0] == "172" and int(p[1]) >= 16 and int(p[1]) < 32): a.append(s)
	return a

func open(as_host: bool, port := PORT) -> bool:
	close()
	host = as_host
	why = ""
	bout = 0
	playing = 0
	_key = randi() if host else 0
	_heard = Time.get_ticks_msec()
	if _udp.bind(port if host else 0, "0.0.0.0") != OK:
		state = LOST
		why = "Порт %d занят: закрой вторую игру на этом компьютере" % port
		return false
	_udp.set_broadcast_enabled(true)
	state = HOST if host else SEEK
	return true

func close() -> void:
	if state == READY: for n in 3: _send(_pack([BYE, _key]))
	_udp.close()
	state = OFF
	_to = ""

func _fail(text: String) -> void:
	_udp.close()
	state = LOST
	why = text

func _pack(a: Array) -> PackedByteArray: return var_to_bytes(PackedInt64Array(a))

func _send(b: PackedByteArray, to := _to, port := _port) -> void:
	if to == "" or _udp.set_dest_address(to, port) != OK: return
	_udp.put_packet(b)

## Две способности одним числом. Размер пакета прежний: игра старой версии поймёт, что версии разные.
static func both(d: Dictionary) -> int: return int(d.trick) + 1 + 100 * (int(d.spare) + 1)

static func _who(a: PackedInt64Array) -> Dictionary: return {"hero": a[3], "ball": a[4], "trick": a[5] % 100 - 1, "spare": a[5] / 100 - 1}

func _card() -> Array: return [version, mine.hero, mine.ball, both(mine)]

func _info() -> void:
	_send(_pack([INFO, _key] + _card() + [deal.seed, deal.arena, deal.map, bout, int(halted)]))

## Каждый тик, что бы ни было на экране.
func poll() -> void:
	if state == OFF or state == LOST: return
	for n in 64:
		if _udp.get_available_packet_count() < 1: break
		var b := _udp.get_packet()
		_take(b, _udp.get_packet_ip(), _udp.get_packet_port())
		if state == OFF or state == LOST: return
	var now := Time.get_ticks_msec()
	if state == READY:
		if now - _heard > QUIET:
			_fail("Связь с другом пропала")
			return
		if talk > 0 and (playing > 0 or not _out.is_empty()): _say_moves()
	if now - _said < (120 if state == READY else 400): return
	_said = now
	if state == READY: _info()
	elif state == SEEK:
		var b := _pack([ASK, 0] + _card())
		var to := {"255.255.255.255": 1, "127.0.0.1": 1}
		for s: String in places(): to[s.substr(0, s.rfind(".")) + ".255"] = 1
		if address.is_valid_ip_address(): to[address] = 1
		for s: String in to: _send(b, s, PORT)

func _card_ok(a: PackedInt64Array) -> bool:
	return a[3] >= 0 and a[3] < Heroes.WHO.size() and a[4] >= 0 and a[4] < Heroes.WHO.size() and a[5] >= 0 and a[5] % 100 <= Trick.NAMES.size() and a[5] / 100 <= Trick.NAMES.size()

func _take(b: PackedByteArray, from: String, port: int) -> void:
	if b.size() < 12 or b.size() > 1200: return
	if b[0] == 0xC7:
		if state == READY and from == _to and port == _port: _hear_moves(b)
		return
	if b.decode_u32(0) != TYPE_PACKED_INT64_ARRAY: return
	if b.decode_u32(4) * 8 + 8 != b.size(): return
	var a: PackedInt64Array = bytes_to_var(b)
	if a.size() < 2: return
	if a[0] == ASK and a.size() == 6 and state == HOST:
		if a[2] != version:      # сказать другу, в чём дело, но ждать дальше
			_send(_pack([INFO, _key] + _card() + [0, 0, 0, 0, 0]), from, port)
			why = "У друга версия %d, у тебя %d" % [a[2], version]
			return
		if not _card_ok(a): return
		_meet(from, port, a)
		_info()
	elif a[0] == INFO and a.size() == 11:
		if state == SEEK:
			if a[2] != version:
				_fail("У друга версия %d, у тебя %d. Обновите обе игры" % [a[2], version])
				return
			if not _card_ok(a): return
			_key = a[1]
			_meet(from, port, a)
		if state != READY or a[1] != _key or from != _to or port != _port or not _card_ok(a): return
		_heard = Time.get_ticks_msec()
		their_halt = a[10] > 0
		if playing == 0: theirs = _who(a)
		if not host and a[9] > bout:
			deal = {"seed": clampi(a[6], 0, 999999), "arena": clampi(a[7], 0, WeightLadder.ARENAS.size() - 1), "map": clampi(a[8], 0, 9999)}
			theirs = _who(a)
			bout = a[9]
	elif a[0] == JIG and a.size() == 4 and state == READY and a[1] == _key and from == _to and port == _port:
		if a[2] <= _jig_heard: return
		_jig_heard = a[2]
		their_jig = clampi(a[3], 0, Dance.NAMES.size() - 1)
	elif a[0] == BYE and state == READY and a[1] == _key and from == _to and port == _port: _fail("Друг вышел")

## Пакет может потеряться, поэтому три подряд: повтор узнают по номеру.
func jig(kind: int) -> void:
	_jigs += 1
	for n in 3: _send(_pack([JIG, _key, _jigs, kind]))

func _meet(from: String, port: int, a: PackedInt64Array) -> void:
	_to = from
	_port = port
	theirs = _who(a)
	_heard = Time.get_ticks_msec()
	_jigs = 0
	_jig_heard = 0
	their_jig = -1
	state = READY
	why = ""

## Хозяин зовёт в бой: друг увидит новый номер и начнёт ту же дуэль.
func call_out(arena: int, map: int) -> void:
	deal = {"seed": randi() % 1000000, "arena": arena, "map": map}
	bout += 1
	_info()

## Оба начинают с одинаковых пустых ходов: первые нажатия ещё в пути.
func begin() -> void:
	playing = bout
	talk = bout
	step = 0
	keep = 0
	early = 0.0
	_lead = 0
	_newest = -1
	_out.clear()
	_out_from = 0
	_in.clear()
	_in_next = LAG
	_marks.clear()
	for n in LAG:
		_out.append(wire([0, 0, 0, -1, 0, 0, 0, 0, 0]))
		_in[n] = _out[n]

func end() -> void:
	playing = 0
	keep = step

func wants() -> bool: return _out_from + _out.size() <= step + LAG

func push(inp: Array) -> void: _out.append(wire(inp))

## До какого шага известны ходы обоих.
func known() -> int: return mini(_in_next, _out_from + _out.size())

func my(n: int) -> Array: return unwire(_out[n - _out_from], 0)

func their(n: int) -> Array: return unwire(_in[n], 0)

## Что друг, скорее всего, делает сейчас: то же, что в последнем известном ходе, но без разовых нажатий.
func guess() -> Array:
	var h: Array = their(_in_next - 1) if _in.has(_in_next - 1) else [0, 0, 0, -1, 0, 0, 0, 0, 0]
	for k in [4, 5, 6, 7]: h[k] = 0
	if h[3] == Weight.CANCEL: h[3] = -1
	return h

func forget(before: int) -> void:
	keep = before
	for n: int in _in.keys(): if n < before - 1: _in.erase(n)

static func wire(h: Array) -> PackedByteArray:
	var b := PackedByteArray()
	b.resize(WIRE)
	b.encode_s8(0, clampi(h[0], -100, 100))
	b.encode_s8(1, clampi(h[1], -100, 100))
	b[2] = int(h[2]) & 1 | (int(h[4]) & 3) << 1 | (int(h[5]) & 1) << 3 | (int(h[6]) & 1) << 4 | (int(h[7]) & 7 if h.size() > 7 else 0) << 5
	b.encode_s16(3, clampi(h[3], Weight.CANCEL, Weight.N - 1))
	b[5] = clampi(h[8], 0, 255) if h.size() > 8 else 0
	return b

static func _feat(v: int) -> int: return v if v & 3 in [1, 2] else 0

static func unwire(b: PackedByteArray, at: int) -> Array:
	var f := b[at + 2]
	return [clampi(b.decode_s8(at), -100, 100), clampi(b.decode_s8(at + 1), -100, 100), f & 1, clampi(b.decode_s16(at + 3), Weight.CANCEL, Weight.N - 1), mini(f >> 1 & 3, 2), f >> 3 & 1, f >> 4 & 1, _feat(f >> 5 & 7), b[at + 5]]

# 0 метка, 1 номер дуэли, 2 сколько ходов, 4 первый номер, 8 до какого слышал друга, 12 шаг следа, 16 след, 20 мой шаг, 24 на сколько я впереди, 26 ходы
func _say_moves() -> void:
	var n := mini(_out.size(), MANY)
	var b := PackedByteArray()
	b.resize(HEAD)
	b[0] = 0xC7
	b[1] = talk & 255
	b[2] = n
	b.encode_u32(4, _out_from)
	b.encode_u32(8, _in_next)
	var last := 0
	for k: int in _marks: if k <= keep and k > last: last = k
	b.encode_u32(12, last)
	b.encode_u32(16, _marks.get(last, 0))
	b.encode_u32(20, step)
	b.encode_s16(24, clampi(_lead, -999, 999))
	for k in n: b.append_array(_out[k])
	_send(b)

var _lead := 0                        # мой шаг минус шаг друга из последнего пакета, вместе с дорогой
var _newest := -1                     # пакеты приходят не по порядку: старым в счёте времени не верим

func _hear_moves(b: PackedByteArray) -> void:
	if b.size() < HEAD or b[2] > MANY or b.size() != HEAD + b[2] * WIRE: return
	_heard = Time.get_ticks_msec()
	if talk == 0 or b[1] != talk & 255: return
	var first := b.decode_u32(4)
	for k in b[2]:
		var n := first + k
		if n >= _in_next and n < step + 240: _in[n] = b.slice(HEAD + k * WIRE, HEAD + (k + 1) * WIRE)
	while _in.has(_in_next): _in_next += 1
	var got := mini(b.decode_u32(8), keep)      # что друг получил и мне уже не понадобится
	while _out_from < got and not _out.is_empty():
		_out.pop_front()
		_out_from += 1
	var there := b.decode_u32(20)
	if there >= _newest and playing > 0:
		_newest = there
		_lead = step - there
		# дорога в обе стороны одна, в разности она уходит, остаётся, кто на сколько впереди
		early = lerpf(early, (_lead - b.decode_s16(24)) / 2.0, 0.08)
	if playing == 0 and b[2] > 0 and _out.is_empty(): _say_moves()      # я уже доиграл, но пусть знает, что всё дошло
	var at := b.decode_u32(12)
	if at > 0 and at <= keep and _marks.has(at) and _marks[at] != b.decode_u32(16): _fail("Бои на двух компьютерах разошлись")

## След боя после шага n: у обеих сторон он обязан совпасть. Угаданный шаг потом перепишется, друг видит только верные.
func mark(s: Weight, n: int) -> void:
	if n % MARK != 0: return
	var m := 17
	for p: Weight.Player in s.players: m = (m * 31 + p.x + p.y * 7 + p.hp * 13 + p.core) & 0xffffffff
	for c: Weight.Core in s.cores: m = (m * 31 + c.x + c.y * 5 + c.state) & 0xffffffff
	_marks[n] = m
	_marks.erase(n - MARK * 8)
