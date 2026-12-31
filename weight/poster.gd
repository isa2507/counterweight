class_name WeightPoster
extends Control
## Лист афиши за меню: цветная бумага лиги, боец из отдельных деталей и непропечатка поверх. Слова и кнопки рисует WeightMenu.
## Детали лежат в assets/weight/poster, их места - в WeightParts. Всё печатает art/weight/print.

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
## Лист signs: девять голов силуэтом, девять их же лиц, дальше по одному.
enum { HEAD = 0, FACE = 9, CUP = 18, CUP_LINE, LINK, LINK_LINE, SHIELD, SHIELD_LINE, ARROW, LOCK, HAND, TICK }
const BREATH := [0.0, 0.0, 1.0, 2.0, 2.6, 2.6, 2.0, 1.0]      # шаги дыхания: рисунок живёт по кадрам, как мультфильм в печати
const SWING := [-1.0, -0.5, 0.5, 1.0, 1.0, 0.5, -0.5, -1.0]

var paper := 0
var wear := {}                        # во что одет: helm, suit, core, metal, cloth
var calm := false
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
static func stock(suit: int) -> Array[Texture2D]:
	var out: Array[Texture2D] = []
	for name: String in ["paper", "speck", "signs", "cloths", "helms", "balls", "chests", "suit%d" % suit]: out.append(WeightView.sheet("poster/" + name))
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
	if slip > 0.0 or was != beat:
		slip = maxf(0.0, slip - dt)
		queue_redraw()

func pal() -> Dictionary: return PAPERS[paper]

func _draw() -> void:
	var s := Vector2(strip if strip > 0.0 else size.x, size.y)
	draw_texture_rect_region(WeightView.sheet("poster/paper"), Rect2(Vector2.ZERO, s), Rect2(Vector2.ZERO, s * 1.5), pal().paper)
	if hero:
		texture_filter = TEXTURE_FILTER_LINEAR if place.z * get_viewport_transform().get_scale().x > 0.62 else TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		fighter(self, wear, Vector2(place.x, place.y), place.z, beat, off(2) - off(0))
	top.queue_redraw()

func _draw_top() -> void:
	if flood.has_area(): top.draw_rect(flood, flood_ink)
	var s := Vector2(strip if strip > 0.0 else size.x, size.y)
	top.draw_texture_rect_region(WeightView.sheet("poster/speck"), Rect2(Vector2.ZERO, s), Rect2(Vector2.ZERO, s * 1.5), pal().paper)

# ---------- оттиски: рисуют на любом листе ----------
static func _part(on: CanvasItem, tex: Texture2D, q: Array, at: Vector2, z: float, col: Color) -> void:
	var r: Rect2 = q[0]
	on.draw_texture_rect_region(tex, Rect2(at + r.position * z, r.size * z), Rect2(q[1], r.size), col)

## Боец целиком: накидка, доспех, шлем, ядро. slide - сдвиг красной краски.
static func fighter(on: CanvasItem, kit: Dictionary, at: Vector2, z: float, step := 0, slide := Vector2.ZERO, with_ball := true, fade := 1.0) -> void:
	var ink: Color = WeightView.INKS[kit.metal] * Color(1, 1, 1, fade)
	var up := Vector2(0, -BREATH[step]) * z
	_part(on, WeightView.sheet("poster/cloths"), WeightParts.CLOTH[kit.cloth], at + slide, z, Color(1, 1, 1, fade))
	_part(on, WeightView.sheet("poster/suit%d" % kit.suit), WeightParts.SUIT[kit.suit], at, z, ink)
	_part(on, WeightView.sheet("poster/helms"), WeightParts.HELM[kit.helm], at + up, z, ink)
	if with_ball: _part(on, WeightView.sheet("poster/balls"), WeightParts.BALL[kit.core], at + Vector2(SWING[step], 0) * z, z, ink)

## Одна деталь, вписанная в рамку: what - helms, balls, cloths, chests.
static func piece(on: CanvasItem, what: String, i: int, box: Rect2, col := Color.WHITE) -> void:
	var q: Array = {"helms": WeightParts.HELM, "balls": WeightParts.BALL, "cloths": WeightParts.CLOTH, "chests": WeightParts.CHEST}[what][i]
	var r: Rect2 = q[0]
	var z := minf(box.size.x / r.size.x, box.size.y / r.size.y)
	on.draw_texture_rect_region(WeightView.sheet("poster/" + what), Rect2(box.get_center() - r.size * z / 2.0, r.size * z), Rect2(q[1], r.size), col)

static func sign_(on: CanvasItem, k: int, c: Vector2, z: float, col: Color, flip := false) -> void:
	var r := Rect2(c - Vector2.ONE * z / 2.0, Vector2.ONE * z)
	if flip: r.size.x = -z
	on.draw_texture_rect_region(WeightView.sheet("poster/signs"), r, Rect2((k % 6) * 300 + 1, (k / 6) * 300 + 1, 298, 298), col)

## Голова соперника в две краски.
static func head(on: CanvasItem, i: int, c: Vector2, z: float, ink := INK, lite := BONE) -> void:
	sign_(on, HEAD + i, c, z, ink)
	sign_(on, FACE + i, c, z, lite)
