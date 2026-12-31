class_name Happening
extends RefCounted
## Событие арены: раз-два за длинный матч сама арена вступает в бой. За пять секунд видно где, потом бьёт.
## порт - кран роняет четыре контейнера, и они остаются укрытием; цех - два поезда сносят всё на путях и теряют груз;
## горн - четыре выплеска лавы; лёд - пол проламывается, над дырами ядра летают, а сбитый туда проваливается; котельная - рвутся трубы, пар стеной.
## Место одинаково для всех четырёх четвертей поля; из возможных берётся то, где сейчас больше бойцов.

enum { LAVA, PIPE, TRAIN, CRANE, ICE }             # совпадает с номером арены
const U := Weight.U
const WARN := 300
const HURT := [1, 2, 3, 3, 2]      # сколько снимает
const LAST := [600, 480, 0, 0, 0]  # сколько тиков опасно после начала
const GAP := [0, 0, 75, 45, 30]    # между частями события
const TRAIN_V := 2300              # за тик, почти 14 клеток в секунду
const TRAIN_LONG := 14 * U
const BLOB := [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(2, 0), Vector2i(1, -1), Vector2i(0, 2), Vector2i(-1, 1), Vector2i(2, 1), Vector2i(1, 2)]

var kind := 0
var t := 0
var parts: Array = []              # {cells, at: когда бьёт, rect, way, done}
var flips := false                 # второе за матч событие повёрнуто: поезд идёт сверху вниз

func _init(s: Weight = null, kind_ := 0, second := false) -> void:
	if s == null: return                           # пустое: повтор боя заполнит его снимком
	kind = kind_
	flips = second
	match kind:
		TRAIN: _rails(s)
		_: _scatter(s)
	s.events.append({"e": "omen", "kind": kind})

## Сколько ещё тиков до удара этой части; меньше нуля - уже идёт.
func left(p: Dictionary) -> int: return p.at - t

func live(p: Dictionary) -> bool: return t >= p.at and not p.done

func _shape() -> Array:
	match kind:
		CRANE: return range(6).map(func(k: int) -> Vector2i: return Vector2i(k % 3, k / 3) if not flips else Vector2i(k % 2, k / 2))
		PIPE: return range(8).map(func(k: int) -> Vector2i: return Vector2i(0, k) if not flips else Vector2i(k, 0))
		_: return BLOB.slice(0, 12 if kind == LAVA else 9)

func _scatter(s: Weight) -> void:
	var shape := _shape()
	var edge: Vector2i = s.PRESS[mini(s.phase + 1, s.PRESS.size() - 1)]
	var best := -1
	var spot := Vector2i(-1, -1)
	for n in 40:
		var v := Vector2i(edge.x + 1 + s.roll(maxi(1, s.W / 2 - edge.x - 1)), edge.y + 1 + s.roll(maxi(1, s.H / 2 - edge.y - 1)))
		var good := true
		var worth := s.roll(3)
		for d: Vector2i in shape:
			var q := v + d
			if q.x < edge.x or q.y < edge.y or q.x > s.W / 2 - 1 or q.y > s.H / 2 - (0 if kind == PIPE else 1) or absi(q.x - s.W / 2) + absi(q.y - s.H / 2) < 4 or s.forges.has(q.y * s.W + q.x):
				good = false
				break
		if not good: continue
		for p in s.players:
			if p.alive and shape.any(func(d: Vector2i) -> bool: return s.mirrors(v + d).any(func(q: Vector2i) -> bool: return absi(q.x - p.x / U) + absi(q.y - p.y / U) < 2)): worth += 4
		if worth > best:
			best = worth
			spot = v
	if spot.x < 0: return
	for k in 4:
		var cells := []
		for d: Vector2i in shape:
			var q := spot + d
			if k == 1 or k == 2: q.x = s.W - 1 - q.x
			if k == 1 or k == 3: q.y = s.H - 1 - q.y
			var i := q.y * s.W + q.x
			if not cells.has(i): cells.append(i)
		if parts.any(func(p: Dictionary) -> bool: return p.cells.has(cells[0])): continue
		var a := Vector2i(1000, 1000)
		var b := Vector2i(-1, -1)
		for i: int in cells:
			a = Vector2i(mini(a.x, i % s.W), mini(a.y, i / s.W))
			b = Vector2i(maxi(b.x, i % s.W), maxi(b.y, i / s.W))
		parts.append({"cells": cells, "at": WARN + GAP[kind] * parts.size(), "rect": Rect2i(a, b - a + Vector2i.ONE), "way": 1, "done": false})

## Пути: две полосы по две клетки, поезда навстречу друг другу.
func _rails(s: Weight) -> void:
	for k in 2:
		var across := (s.W if flips else s.H) / 2
		var row := across + (-6 if k == 0 else 5) - (2 if flips and k == 0 else 0) + (2 if flips and k == 1 else 0)
		var cells := []
		for i in s.cells.size():
			var v := (i % s.W if flips else i / s.W) - row
			if v == 0 or v == 1: cells.append(i)
		parts.append({"cells": cells, "at": WARN + GAP[TRAIN] * k, "rect": Rect2i(row, 0, 2, s.H) if flips else Rect2i(0, row, s.W, 2), "way": 1 if k == 0 else -1, "done": false})

## Где поезд: от хвоста до носа вдоль путей.
func train(s: Weight, p: Dictionary) -> Vector2i:
	var long := (s.H if flips else s.W) * U
	var nose := (t - int(p.at)) * TRAIN_V
	return Vector2i(nose - TRAIN_LONG, nose) if p.way > 0 else Vector2i(long - nose, long - nose + TRAIN_LONG)

func step(s: Weight) -> bool:
	t += 1
	var over := true
	for p: Dictionary in parts:
		if p.done: continue
		over = false
		if t == p.at: _strike(s, p)
		if t < p.at: continue
		match kind:
			TRAIN: _pass(s, p)
			LAVA, PIPE:
				_burn(s, p)
				if t > p.at + LAST[kind]: p.done = true
			_: p.done = true
	return over

func _strike(s: Weight, p: Dictionary) -> void:
	var c: Vector2i = p.rect.position * U + p.rect.size * U / 2
	s.events.append({"e": "strike", "kind": kind, "x": c.x, "y": c.y, "cells": p.cells})
	if kind == TRAIN: return
	for i: int in p.cells: _wipe(s, i)
	if kind == LAVA or kind == PIPE: return
	if kind == ICE: for i: int in p.cells: s.cells[i] = Weight.HOLE
	for n in s.PLAYERS:
		var q := s.players[s._nth(n)]
		if not q.alive or not _under(s, p, q): continue
		if kind == ICE:
			s._plunge(q)
			continue
		if q.safe == 0 and q.dash == 0: s._hit(q, _by(s, q), HURT[kind], "event", signi(q.x - c.x) * 700, signi(q.y - c.y) * 700, q.x, q.y)
	if kind == CRANE:
		for i: int in p.cells: s.cells[i] = Weight.PILLAR
		s.boxes.append(p.rect)
	s.items = s.items.filter(func(it: Dictionary) -> bool: return not p.cells.has(s.cell(it.x, it.y)))
	s.changed += 1

func _wipe(s: Weight, i: int) -> void:
	match s.cells[i]:
		Weight.FREE, Weight.HOLE: pass
		Weight.CRATE, Weight.IRON: s._break(i, -1)
		Weight.BOILER: s._light(i, 20, -1) if kind == LAVA else s._clear(i)
		Weight.LIT: pass
		Weight.CHEST: s._crack(99, -1)
		_:
			var m := s.mid(i)
			s.events.append({"e": "crush", "x": m.x, "y": m.y})
			s._clear(i)
	if kind == ICE or kind == CRANE:
		s.grates.erase(i)
		s.ice.erase(i)

func _by(s: Weight, q: Weight.Player) -> int: return q.shover if s.tick - q.shoved < 90 else -1

func _under(s: Weight, p: Dictionary, q: Weight.Player) -> bool:
	return p.cells.has(s.cell(q.x, q.y))

func _burn(s: Weight, p: Dictionary) -> void:
	for n in s.PLAYERS:
		var q := s.players[s._nth(n)]
		if not q.alive or q.safe > 0 or q.dash > 0 or q.pull > 0 or q.fall > 0 or not _under(s, p, q): continue
		var side := 0
		if kind == PIPE:                             # из струи выталкивает вбок
			var c: Vector2i = p.rect.position * U + p.rect.size * U / 2
			side = 600 * (1 if (q.y - c.y if flips else q.x - c.x) >= 0 else -1)
		s._hit(q, _by(s, q), HURT[kind], "event", 0 if flips else side, side if flips else 0, q.x, q.y)

func _pass(s: Weight, p: Dictionary) -> void:
	var at := train(s, p)
	for i: int in p.cells:
		if s.cells[i] == Weight.FREE: continue
		var m := s.mid(i)
		var along := m.y if flips else m.x
		if along > at.x and along < at.y: _wipe(s, i)
	for n in s.PLAYERS:
		var q := s.players[s._nth(n)]
		if not q.alive or q.safe > 0 or q.dash > 0 or q.pull > 0 or q.fall > 0: continue
		var along := q.y if flips else q.x
		var over := (q.x if flips else q.y) - int(p.rect.position.x if flips else p.rect.position.y) * U
		if along < at.x or along > at.y or over < -2600 or over > 2 * U + 2600: continue
		var out := 800 if over > U else -800
		s._hit(q, _by(s, q), HURT[kind], "event", out if flips else p.way * 600, p.way * 600 if flips else out, q.x, q.y)
	var tail := at.x if p.way > 0 else at.y          # с хвоста сыплется груз
	var long := (s.H if flips else s.W) * U
	for k in 3:
		var drop := long * (k * 2 + 2) / 8
		if tail - TRAIN_V * int(p.way) < drop != (tail < drop):
			var i := s.cell(p.rect.position.x * U + U / 2 + (U if k % 2 else 0), drop) if flips else s.cell(drop, p.rect.position.y * U + U / 2 + (U if k % 2 else 0))
			var m := s.mid(i)
			if s.cells[i] == Weight.FREE and s.inside(m.x, m.y) and i != s.HUB and not s.players.any(func(q: Weight.Player) -> bool: return q.alive and s.near(q, m.x, m.y, 9500)):
				s.cells[i] = Weight.CRATE
				s.loot[i] = [Weight.SPEED, Weight.HEAT, Weight.CHAIN][k]
				s.changed += 1
				s.events.append({"e": "dropped", "x": m.x, "y": m.y, "kind": Weight.CRATE})
	if at.x > long + 2 * U or at.y < -2 * U: p.done = true
