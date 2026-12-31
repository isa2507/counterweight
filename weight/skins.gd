class_name WeightSkins
extends RefCounted
## Скины: доспехи, накидки и краски металла. Меняют только вид, силы не дают.
## Способности (trick_0..10) лежат в той же записи, но только в сундуке за победу: за деньги их не будет никогда.
## Сейчас их приносит сундук за победу. Каждая вещь - строка вида "suit_2": когда появится магазин,
## он добавит в ту же запись игрока ту же строку, больше ничего менять не придётся.

const SUITS := ["Латы", "Котельщик", "Цепник", "Кочегар", "Молотобоец"]
const SUIT_SAY := ["С них начинают все", "Нагрудник из котла, на груди топка", "Цепь вместо наплечников и крест на груди", "Кожаный фартук, медная труба, манометр", "Наковальня на плече, на другом ремни"]
const CLOTHS := ["Гладкая", "Полосы", "Шашки", "Молнии", "Заклёпки", "Чешуя", "Крест", "Зубья"]
const INKS := ["Патина", "Воронёная сталь", "Побежалость"]      # краски металла с шестой по восьмую
const FIRST_INK := 5
const KINDS := {"suit": "Доспех", "cloth": "Накидка", "metal": "Металл", "trick": "Способность"}

static func id(kind: String, n: int) -> String: return "%s_%d" % [kind, n]

## Всё, что бывает в сундуке.
static func pool() -> Array[String]:
	var out: Array[String] = []
	for n in range(1, SUITS.size()): out.append(id("suit", n))
	for n in range(1, CLOTHS.size()): out.append(id("cloth", n))
	for n in INKS.size(): out.append(id("metal", FIRST_INK + n))
	return out

## Способности из сундука за победу. Правила у них компьютерные, на телефоне их нет.
static func crafts() -> Array[String]:
	var out: Array[String] = []
	if WeightView.PC: for n in Trick.NAMES.size(): out.append(id("trick", n))
	return out

static func kind(what: String) -> String: return what.get_slice("_", 0)
static func number(what: String) -> int: return what.get_slice("_", 1).to_int()

static func title(what: String) -> String:
	var n := number(what)
	match kind(what):
		"suit": return SUITS[n]
		"cloth": return CLOTHS[n]
		"trick": return Trick.NAMES[n]
	return INKS[n - FIRST_INK]
