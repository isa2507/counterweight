class_name WeightPoster
extends Control
## Лист афиши за меню: цветная бумага лиги, боец с ядром и непропечатка поверх. Слова и кнопки рисует WeightMenu.
## Портреты и ядра печатает art/weight/heroes/make, бумагу и знаки - art/weight/print.

const INK := Color("161415")
const BONE := Color("ece2cb")
const RED := Color("ce2618")
## Бумага: цвет, краска текста, краска большого слова, плашка кнопки, слово на ней, стрелка линейки.
## Пять первых - цвета лиг, шестая ночная: на ней печатают поражения, седьмая обёрточная.
const PAPERS: Array[Dictionary] = [
	{"paper": Color("cb7f60"), "ink": INK, "big": BONE, "plate": INK, "on": BONE, "mark": BONE},
	{"paper": Color("5f9d8b"), "ink": INK, "big": BONE, "plate": RED, "on": BONE, "mark": RED},
	{"paper": Color("c79f49"), "ink": INK, "big": BONE, "plate": RED, "on": BONE, "mark": RED},
	{"paper": Color("6ca4b8"), "ink": INK, "big": BONE, "plate": RED, "on": BONE, "mark": RED},
	{"paper": Color("e25c26"), "ink": INK, "big": BONE, "plate": INK, "on": BONE, "mark": BONE},
	{"paper": Color("242024"), "ink": BONE, "big": BONE, "plate": RED, "on": BONE, "mark": RED},
	{"paper": Color("b5a88d"), "ink": INK, "big": INK, "plate": RED, "on": BONE, "mark": RED},
]
const NIGHT := 5
const KRAFT := 6
## Лист signs. Первые восемнадцать клеток заняты лицами прежних бойцов и больше не нужны.
enum { CUP = 18, CUP_LINE, LINK, LINK_LINE, SHIELD, SHIELD_LINE, ARROW, LOCK, HAND, TICK }
const BREATH := [0.0, 0.0, 1.0, 2.0, 2.6, 2.6, 2.0, 1.0]      # шаги дыхания: рисунок живёт по кадрам, как мультфильм в печати
const SWING := [-1.0, -0.5, 0.5, 1.0, 1.0, 0.5, -0.5, -1.0]

var paper := 0
var wear := {}                        # кто стоит на листе: hero и ball
var calm := false
var jig := -1                         # какой танец пляшет боец на листе
var hero := true                      # стоит ли боец на листе
var strip := 0.0                      # больше нуля: лист закрывает только полосу слева такой ширины, дальше виден бой
var place := Vector3(0, 0, 0.5)       # левый верхний угол кадра бойца и масштаб
var flood := Rect2()                  # плашка кнопки заливает лист, когда уходим в бой
var flood_ink := RED
var beat := 0                         # шаг дыхания
var t := 0.0
var slip := 0.0                       # сколько ещё краски стоят со сдвигом
var top := Control.new()

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_repeat = TEXTURE_REPEAT_ENABLED
	show_behind_parent = true
	top.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	top.mouse_filter = MOUSE_FILTER_IGNORE
	top.texture_repeat = TEXTURE_REPEAT_ENABLED
	top.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	top.draw.connect(_draw_top)

## Рисунки, без которых меню не показать.
static func stock(who: int, ball_: int) -> Array[Texture2D]:
	var out: Array[Texture2D] = []
	for name: String in ["paper", "speck", "signs", "chests", "busts", "shots", "hero_" + Heroes.WHO[who].file]: out.append(WeightView.sheet("poster/" + name))
	return out

## Лист только что лёг: краски на миг не совпали и встали на место.
func print_() -> void: slip = 0.0 if calm else 0.17

## На сколько сейчас сдвинута краска: 0 чёрная, 1 светлая, 2 красная.
func off(k: int) -> Vector2:
	if slip <= 0.0: return Vector2.ZERO
	var s: float = [2.0, 5.0, 10.0][clampi(int(slip / 0.06), 0, 2)]
	return [Vector2(0.4, 0), Vector2(-1, 0.6), Vector2(0.9, -0.7)][k] * s

func _process(dt: float) -> void:
	if not is_visible_in_tree(): return
	t += dt
	var was := beat
	beat = 0 if calm else int(t * 7.0) % BREATH.size()
	if slip > 0.0 or was != beat or jig >= 0 and not calm:
		slip = maxf(0.0, slip - dt)
		queue_redraw()

func pal() -> Dictionary: return PAPERS[paper]

func _draw() -> void:
	var s := Vector2(strip if strip > 0.0 else size.x, size.y)
	draw_texture_rect_region(WeightView.sheet("poster/paper"), Rect2(Vector2.ZERO, s), Rect2(Vector2.ZERO, s * 1.5), pal().paper)
	if hero:
		texture_filter = TEXTURE_FILTER_LINEAR if place.z * get_viewport_transform().get_scale().x > 0.62 else TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		fighter(self, wear, Vector2(place.x, place.y), place.z, beat, off(2) - off(0), true, 1.0, jig, 0.5 if calm else t * Dance.BEAT)
	top.queue_redraw()

func _draw_top() -> void:
	if flood.has_area(): top.draw_rect(flood, flood_ink)
	var s := Vector2(strip if strip > 0.0 else size.x, size.y)
	top.draw_texture_rect_region(WeightView.sheet("poster/speck"), Rect2(Vector2.ZERO, s), Rect2(Vector2.ZERO, s * 1.5), pal().paper)

# ---------- оттиски: рисуют на любом листе ----------
## Кадр бойца: 991 на 1430 точек, в нём стоит портрет, с кулака свисает цепь, внизу ядро.
const STAND := Rect2(28, 126, 938, 938)
const HOLD := Vector2(764, 799)       # кулак
const LIES := Vector2(660, 1205)      # середина ядра
## step - шаг дыхания, slide - сдвиг красной краски.
static func fighter(on: CanvasItem, kit: Dictionary, at: Vector2, z: float, step := 0, slide := Vector2.ZERO, with_ball := true, fade := 1.0, dance := -1, b := 0.0) -> void:
	var tex := WeightView.sheet("poster/hero_" + Heroes.WHO[kit.hero].file)
	var c := Color(1, 1, 1, fade)
	var up := Vector2(0, -BREATH[step]) * z
	if dance >= 0:                                   # на портрете пляшет во весь рост, груз тянется за кулаком
		var go := Dance.drift(dance, b, 0.569, 0.565) * STAND.size.x / 2.0
		var late := Dance.drift(dance, b - 0.25, 0.569, 0.565) * STAND.size.x / 2.0
		_chain(on, at + (HOLD + go) * z, at + (LIES + Vector2(late.x * 0.45, minf(0.0, late.y * 0.5))) * z, z, kit.ball, slide, c)
		Dance.front(on, tex, Rect2(Vector2.ZERO, tex.get_size()), Rect2(at + STAND.position * z, STAND.size * z), dance, b, c)
		return
	if with_ball:
		var a := at + HOLD * z + up
		var b_ := at + (LIES + Vector2(SWING[step] * 1.6, 0)) * z
		on.draw_texture_rect(tex, Rect2(at + STAND.position * z + up, STAND.size * z), false, c)
		_chain(on, a, b_, z, kit.ball, slide, c)
	else: on.draw_texture_rect(tex, Rect2(at + STAND.position * z + up, STAND.size * z), false, c)

static func _chain(on: CanvasItem, a: Vector2, b: Vector2, z: float, ball_: int, slide: Vector2, c: Color) -> void:
	var n := 6
	for i in n:                                  # звенья через одно красные, как в бою цвет игрока
		var p := a.lerp(b, (i + 0.1) / n) + slide * float(i % 2)
		var q := a.lerp(b, (i + 0.9) / n) + slide * float(i % 2)
		on.draw_line(p, q, Color(INK, c.a), (50.0 if i % 2 == 0 else 34.0) * z, true)
		on.draw_line(p.lerp(q, 0.12), p.lerp(q, 0.88), Color(RED if i % 2 == 0 else BONE, c.a), (30.0 if i % 2 == 0 else 14.0) * z, true)
		if i % 2 == 0: on.draw_line(p.lerp(q, 0.36), p.lerp(q, 0.64), Color(INK, c.a), 10.0 * z, true)
	Heroes.shot(on, ball_, b, 205.0 * z, c)

## Сундук закрытый 0, открытый 1 или гиря 2, вписанные в рамку.
static func chest(on: CanvasItem, i: int, box: Rect2, col := Color.WHITE) -> void:
	var q: Rect2 = WeightParts.CHEST[i]
	var z := minf(box.size.x / q.size.x, box.size.y / q.size.y)
	on.draw_texture_rect_region(WeightView.sheet("poster/chests"), Rect2(box.get_center() - q.size * z / 2.0, q.size * z), q, col)

static func sign_(on: CanvasItem, k: int, c: Vector2, z: float, col: Color, flip := false) -> void:
	var r := Rect2(c - Vector2.ONE * z / 2.0, Vector2.ONE * z)
	if flip: r.size.x = -z
	on.draw_texture_rect_region(WeightView.sheet("poster/signs"), r, Rect2((k % 6) * 300 + 1, (k / 6) * 300 + 1, 298, 298), col)
