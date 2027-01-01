class_name WeightSkins
extends RefCounted
## Что можно получить: персонажи и скины (hero_N, покупаются за гири) и способности (trick_N, из сундука за победу или за гири).
## Каждая вещь - строка в записи игрока. Скины меняют только вид, силы не дают; способности за настоящие деньги не продаются никогда.
## Когда появится оплата деньгами, она добавит ту же строку hero_N, больше ничего менять не придётся.

const KINDS := {"hero": "Персонаж", "trick": "Способность", "dance": "Танец"}
const CRAFT := 500                          # цена способности в гирях: дороже любого бойца
const OLD := ["suit", "cloth", "metal"]      # вещи прежних бойцов: при первом запуске меняются на гири

static func id(kind: String, n: int) -> String: return "%s_%d" % [kind, n]
static func kind(what: String) -> String: return what.get_slice("_", 0)
static func number(what: String) -> int: return what.get_slice("_", 1).to_int()

## Все способности. Правила у них компьютерные, на телефоне их нет.
static func crafts() -> Array[String]:
	var out: Array[String] = []
	if WeightView.PC: for n in Trick.NAMES.size(): out.append(id("trick", n))
	return out

## Гири словами: 1 гиря, 3 гири, 15 гирь.
static func coins(n: int) -> String:
	var a := absi(n) % 100
	var b := a % 10
	return "%d %s" % [n, "гирь" if a > 10 and a < 20 or b == 0 or b > 4 else "гиря" if b == 1 else "гири"]
