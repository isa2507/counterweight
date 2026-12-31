class_name WeightPractice
extends RefCounted
## «Попробовать»: одно задание урока на маленькой площадке против напарника, который каждый раз делает одно и то же.
## Считает шаги по событиям боя и больше ничего: правила, управление и ядро те же, что в бою.

const LIMIT := 300                    # столько тиков ждём следующий шаг, потом всё сначала
const CALM := 36                      # и столько после последнего шага, если задание - не получить самому

var lesson := {}
var task := {}
var arena := 1
var step := 0
var got := 0
var t := 0                            # тиков с последнего шага
var beat := 0                         # тиков на этой площадке: по ним живёт напарник
var pend := 0
var held := false                     # напарник копил удар к началу этого тика
var stale := false                    # площадку пора собрать заново
var word := ""                        # что крикнуть: забирает тот, кто показывает
var good := false

func _init(what: Dictionary, arena_: int) -> void:
	lesson = what
	task = what.try
	arena = arena_

func need() -> int: return task.need
func done() -> bool: return got >= need()
func at() -> Array: return task.get("at", lesson.at)
func say() -> String: return task.steps[mini(step, task.steps.size() - 1)][1]

func field() -> Weight:
	var l := lesson
	if task.has("scene"):
		l = lesson.duplicate()
		l["scene"] = task.scene
	var s := WeightLessons.field(l, at(), arena)
	s.rules["god"] = 0
	if task.get("hurt", false): s.players[0].hp = 2
	step = 0
	t = 0
	beat = 0
	pend = 0
	held = false
	stale = false
	return s

func foe(s: Weight) -> Array: return WeightLessons.partner(s, task.foe, beat, at()[1])

## После каждого шага боя: сошлось ли, не пора ли начать сначала.
func watch(s: Weight) -> void:
	beat += 1
	t += 1
	var hurt := false
	for e: Dictionary in s.events:
		if e.e == "hit" and e.p == 0: hurt = true
		if step >= task.steps.size() or not WeightLessons.fits(e, task.steps[step][0], _need()): continue
		if _need().get("mid", false) and not held: continue
		step += 1
		t = 0
	held = s.cores[1].state == Weight.HOLD
	for p in s.players:
		if p.trick >= 0: p.uses = 3
		if p.hp < int(s.rules.hp) and p.hp > 0 and p.safe == 1 and not (p.id == 0 and task.get("hurt", false)): p.hp = s.rules.hp
	if s.players[0].hp < 2 and task.get("hurt", false): s.players[0].hp = 2
	if hurt and task.get("clean", false) and step > 0: _fail("Задело. Ещё раз")
	elif step >= task.steps.size():
		pend += 1
		if pend > (CALM if task.get("clean", false) else 0): _win()
	elif step > 0 and t > (task.steps[step][3] if task.steps[step].size() > 3 else LIMIT): _fail("Не успел. Сначала")
	_mend(s)

func _need() -> Dictionary: return task.steps[step][2] if task.steps[step].size() > 2 else {}

func _win() -> void:
	got += 1
	step = 0
	t = 0
	pend = 0
	good = true
	word = "Отработано!" if done() else "Есть!"
	if task.get("redo", false): stale = true

func _fail(why: String) -> void:
	step = 0
	t = 0
	pend = 0
	good = false
	word = why
	if task.get("redo", false): stale = true

## Чего на площадке не хватает: ящики и котлы ставим снова, выбитых и разобранное поле собираем заново.
func _mend(s: Weight) -> void:
	if s.over or s.giant == null and lesson.id == "giant" or task.get("redo", false) and beat > 900: stale = true
	if task.has("refill") and beat % 90 == 0 and not task.refill.any(func(c: int) -> bool: return s.cells.has(c)) and s.items.is_empty(): lesson.scene.call(s)
