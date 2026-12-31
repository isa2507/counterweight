class_name WeightSchool
extends Node
## Живой показ приёмов для вкладки «Туториал»: настоящий бой двоих по настоящим правилам, только ввод записан заранее. Сами уроки лежат в lessons.gd.
## Показ идёт по кругу. Числа берутся из правил, поэтому текст не расходится с игрой.

signal turned_page                    # сменилась подпись или нажатая кнопка: лист пора перерисовать

const U := Weight.U
const CHAPTERS := ["ОСНОВЫ", "ЗАЩИТА", "ФИНТЫ", "СВЯЗКИ", "СПОСОБНОСТИ", "АРЕНА"]
const HALF := Vector2(4.8, 2.0)      # сколько клеток видно от середины

var pane := SubViewport.new()
var glass := TextureRect.new()        # окно показа: лежит поверх листа, крап бумаги на него не попадает
var view := WeightView.new()
var keys := Control.new()             # кнопки урока поверх окна
var sim: Weight
var lesson := {}
var now := {}                         # какой дубль урока идёт
var take := 0
var tick := 0
var stage := 0                        # какая подпись сейчас на экране
var pressed: Array[bool] = []         # какие кнопки урока горят
var glow: Array[int] = []             # до какого тика горит: щелчок короткий, глаз должен успеть
var seen := {}                        # сколько раз случилось то, чего ждёт подпись
var read := 0                         # столько кадров подпись ещё читают
var clock := 0.0
var arena := 2
var wear := {}

func _ready() -> void:
	pane.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	pane.disable_3d = true
	add_child(pane)
	pane.add_child(view)
	glass.texture = pane.get_texture()
	glass.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	glass.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.tactical = true
	keys.set_anchors_preset(Control.PRESET_FULL_RECT)
	keys.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glass.add_child(keys)
	keys.draw.connect(_draw_keys)
	turned_page.connect(keys.queue_redraw)
	set_physics_process(false)

## r - где окно лежит на листе; рисуем в точках экрана, поэтому на большом мониторе картинка не мылится.
func fit(at: Rect2, scale: float) -> void:
	var r := at.size
	glass.position = at.position
	glass.size = r
	var px := Vector2i((r * scale).round())
	if pane.size == px: return
	pane.size = px
	pane.size_2d_override = Vector2i(r)
	pane.size_2d_override_stretch = true
	view.box = Rect2(Vector2.ZERO, r)

func show_(what: Dictionary) -> void:
	lesson = what
	take = 0
	set_physics_process(true)
	again()

func stop() -> void:
	set_physics_process(false)
	view.end_match()
	lesson = {}

## Дубль с начала: в уроке их бывает два, они идут по очереди.
func again() -> void:
	now = lesson.takes[take]
	sim = WeightLessons.field(lesson, now.get("at", lesson.at), arena)
	if lesson.has("hp"): sim.players[0].hp = lesson.hp
	tick = 0
	stage = 0
	read = 20 + caption().length()
	clock = 0.0
	seen.clear()
	var foe_helm := 4 if int(wear.get("helm", 0)) != 4 else 2
	view.helms = [int(wear.get("helm", 0)), foe_helm]
	view.balls = [int(wear.get("core", 0)), 1]
	view.metals = [int(wear.get("metal", 0)), 0]
	view.suits = [int(wear.get("suit", 0)), WeightView.DRESS[foe_helm]]
	view.cloths = [int(wear.get("cloth", 0)), 3]
	view.lens = Rect2(Vector2(sim.mid(sim.HUB)) / U - HALF, HALF * 2.0)
	view.start(sim)
	pressed.clear(); glow.clear()
	for k: String in lesson.keys:
		pressed.append(false)
		glow.append(0)
	turned_page.emit()

## Новая подпись - показ на миг замедляется, чтобы её успели прочесть. В самом бою такого нет.
func _physics_process(_dt: float) -> void:
	if sim == null or lesson.is_empty(): return
	read = maxi(0, read - 1)
	clock += 0.3 if read > 0 else 1.0
	if clock < 1.0: return
	clock -= 1.0
	advance()

func _process(_dt: float) -> void:
	view.blend = clampf(clock + Engine.get_physics_interpolation_fraction() * (0.3 if read > 0 else 1.0), 0.0, 1.0)

func advance() -> void:
	tick += 1
	var inp: Array = now.play.call(tick, sim)
	sim.step(inp)
	view.sync()
	var news := false
	for e: Dictionary in sim.events:
		for n in now.marks.size():
			var m: Array = now.marks[n]
			if n > 0 and WeightLessons.fits(e, m[0], m[3] if m.size() > 3 else {}): seen[n] = int(seen.get(n, 0)) + 1
	while stage + 1 < now.marks.size() and _due(stage + 1):
		stage += 1
		read = 20 + caption().length()
		news = true
	for n in lesson.keys.size():
		if _down(lesson.keys[n], inp[0]): glow[n] = tick + 14
		var on := tick < glow[n]
		if on != pressed[n]:
			pressed[n] = on
			news = true
	if news: turned_page.emit()
	if tick < int(now.span): return
	take = (take + 1) % lesson.takes.size()
	again()

func _draw_keys() -> void:
	if lesson.is_empty(): return
	var x := 14.0
	for n in pressed.size():
		var w := WeightMenu.BLACK.get_string_size(lesson.keys[n], HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x + 30.0
		var r := Rect2(x, keys.size.y - 56.0 + 3.0 * float(pressed[n]), w, 44)
		keys.draw_rect(r.grow(3), WeightPoster.INK)
		keys.draw_rect(r, WeightPoster.RED if pressed[n] else Color("3b353a"))
		keys.draw_string(WeightMenu.BLACK, Vector2(x + 15, r.get_center().y + 9), lesson.keys[n], HORIZONTAL_ALIGNMENT_LEFT, -1, 26, WeightPoster.BONE if pressed[n] else Color(WeightPoster.BONE, 0.6))
		x += w + 12.0

## Подпись ждёт событие «имя:боец», которое случилось нужное число раз.
func _due(n: int) -> bool:
	var m: Array = now.marks[n]
	return int(seen.get(n, 0)) >= (int(m[2]) if m.size() > 2 else 1)

static func _down(key: String, i: Array) -> bool:
	match key:
		"ЛКМ": return i[2] > 0 or i[4] == 2
		"ПКМ": return i[4] > 0
		"ПРОБЕЛ": return i[6] > 0
		"E": return i[5] > 0
		"F": return i[7] > 0
	return i[0] != 0 or i[1] != 0

func caption() -> String: return now.marks[stage][1] if not lesson.is_empty() else ""
