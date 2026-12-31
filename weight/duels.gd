class_name WeightDuels
extends RefCounted
## Лига дуэлей: один на один, до двух побед. Вместо очков звенья цепи.
## Победа добавляет звено, победа 2:0 сразу два, поражение снимает одно. Пять звеньев - бой за щит с его хозяином.
## Лестница на восьмерых от дуэлей не меняется. Запись хранится внутри записи лестницы: сохраняется и переезжает вместе с ней.

const SHIELDS := ["Чугунный щит", "Медный щит", "Латунный щит", "Стальной щит", "Золотой щит"]
const FOR := ["чугунный щит", "медный щит", "латунный щит", "стальной щит", "золотой щит"]
const SKILL := [0.42, 0.56, 0.70, 0.83, 0.94]      # сила соперников на пути к щиту
const KEEPER := [0, 2, 4, 6, 7]                    # хозяева: Решётка, Клин, Шип, Наковальня, Якорь
const POOL := [[1, 2, 3], [0, 1, 3, 4], [1, 2, 3, 5], [2, 3, 4, 5], [1, 4, 5, 6]]      # кого присылают до хозяина
const ARENAS := [[0, 1], [3, 0], [2, 1], [4, 3], [1, 2, 4]]      # где дерутся: у каждого щита свои места
const LINKS := 5
const BACK := 3                       # проиграл хозяину: столько звеньев остаётся
const SIZE := 12                      # чисел в записи, с запасом

var taken := 0                        # сколько щитов взято, 0..5
var links := 0
var rival := 1                        # с кем следующая дуэль
var arena := 0
var fights := 0
var wins := 0
var streak := 0
var best := 0
var held := 0                         # все щиты взяты: сколько раз подряд отстоял золотой
var held_best := 0

func shield() -> int: return mini(taken, SHIELDS.size() - 1)

func champion() -> bool: return taken >= SHIELDS.size()

func keeper() -> bool: return not champion() and links >= LINKS

func skill() -> float:
	if champion(): return minf(1.0, 0.95 + held * 0.005)
	return minf(1.0, SKILL[shield()] + (0.05 if keeper() else 0.0))

## Со способностью выходят хозяин медного щита и все, кто дальше.
func feat() -> bool: return shield() > 1 or shield() == 1 and keeper()

## Доспех соперника: хозяин щита выходит в металле своего щита.
func metal() -> int: return shield() if keeper() else 0

func draw_next() -> void:
	if keeper(): rival = KEEPER[shield()]
	else:
		var from: Array = range(WeightLadder.RIVALS.size()) if champion() else POOL[shield()]
		var fresh := from.filter(func(i: int) -> bool: return i != rival)
		rival = fresh.pick_random()
	var where: Array = range(WeightLadder.ARENAS.size()) if champion() else ARENAS[shield()]
	var other := where.filter(func(i: int) -> bool: return i != arena)
	arena = (other if not other.is_empty() else where).pick_random()

## Итог дуэли по раундам. Возвращает всё, что нужно экрану итога.
func result(mine: int, theirs: int) -> Dictionary:
	var was := {"shield": shield(), "taken": taken, "links": links, "keeper": keeper(), "rival": rival, "held": held}
	fights += 1
	var won := mine > theirs
	if won:
		wins += 1
		streak += 1
		best = maxi(best, streak)
	elif mine < theirs: streak = 0
	if champion():
		if won: held += 1
		elif mine < theirs: held = 0
		held_best = maxi(held_best, held)
	elif was.keeper:
		if won:
			taken += 1
			links = 0
		elif mine < theirs: links = BACK
	elif won: links = mini(LINKS, links + (2 if theirs == 0 else 1))
	elif mine < theirs: links = maxi(0, links - 1)
	draw_next()
	return {"won": won, "draw": mine == theirs, "was": was, "taken": taken, "links": links, "shield": shield(), "keeper": keeper(), "held": held, "fresh": taken > was.taken}

func pack() -> Array:
	var a := [taken, links, rival, arena, fights, wins, streak, best, held, held_best]
	while a.size() < SIZE: a.append(0)
	return a

func unpack(a: Array) -> void:                   # чужая или старая запись не должна уронить игру
	if a.size() < SIZE: return
	taken = clampi(a[0], 0, SHIELDS.size())
	links = clampi(a[1], 0, LINKS)
	rival = clampi(a[2], 0, WeightLadder.RIVALS.size() - 1)
	arena = clampi(a[3], 0, WeightLadder.ARENAS.size() - 1)
	fights = maxi(0, a[4])
	wins = clampi(a[5], 0, fights)
	streak = clampi(a[6], 0, wins)
	best = clampi(maxi(a[7], streak), 0, wins)
	held = clampi(a[8], 0, wins)
	held_best = clampi(maxi(a[9], held), 0, wins)
	if keeper(): rival = KEEPER[shield()]
