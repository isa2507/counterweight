class_name Dance
extends RefCounted
## Танцы: только вид, на бой не влияют. Клавиши 1-8, у каждого танца своя. Покупаются за гири, первый есть у всех.
## Портрет спереди гнётся сеткой (front), боец на арене пляшет готовыми позами сверху (above). Любой танец годится любому персонажу.

const NAMES := ["Маятник", "Поклон", "Вприсядку", "Волчок", "Волна", "Механизм", "Кувалда", "Чемпион"]
const PRICE := [0, 100, 100, 150, 150, 200, 250, 300]
const SAY := ["Качается, как груз на цепи. Есть у каждого", "Низкий поклон. Вежливый, но обидный", "Вниз, вверх и ногами врозь", "Крутится, пока не надоест",
	"Всё тело идёт волной, будто костей нет", "Руки и голова ходят рывками, как рычаги", "Бьёт головой в такт, пол гудит", "Прыжки с руками вверх. Для тех, кто выиграл"]
const BEAT := 2.1                     # ударов в секунду
const LAST := 9.0                     # дольше не пляшет

static func id(i: int) -> String: return WeightSkins.id("dance", i)

## Поза спереди в миг b (в ударах). Чего нет в ответе, то стоит на месте.
static func _pose(kind: int, b: float) -> Dictionary:
	var s := sin(PI * b)
	var up := absf(s)
	match kind:
		0: return {"head": 0.34 * s, "sway": -0.20 * s, "left": 0.30 * maxf(0.0, s), "right": 0.30 * maxf(0.0, -s), "tilt": 0.07 * s}
		1:
			var q := fposmod(b, 4.0)
			var low := smoothstep(0.0, 0.7, q) * (1.0 - smoothstep(1.8, 2.1, q))
			var pop := smoothstep(1.9, 2.2, q) * (1.0 - smoothstep(3.6, 4.0, q))
			return {"nod": -0.62 * low, "left": 0.55 * pop - 0.10 * low, "right": 0.55 * pop - 0.10 * low, "sway": 0.16 * pop * sin(TAU * b), "hop": 0.10 * pop * absf(sin(TAU * b))}
		2: return {"tall": 0.74 + 0.16 * up, "hop": 0.16 * up, "step": 0.30 * s, "go": 0.10 * s, "left": 0.16, "right": 0.16, "tilt": -0.10 * s}
		3: return {"wide": cos(PI * b), "hop": 0.07 * absf(sin(TAU * b)), "left": 0.26, "right": 0.26}
		4: return {"wave": 0.24, "phase": PI * b * 1.5, "left": 0.28 * sin(PI * b * 1.5), "right": -0.28 * sin(PI * b * 1.5)}
		5:
			var n := int(floorf(b * 2.0))
			var k := smoothstep(0.0, 0.35, fposmod(b * 2.0, 1.0))      # рывок и стоп
			var a: Array = [[0.5, 0.0, 0.0], [0.5, 0.5, 0.10], [0.0, 0.5, -0.10], [0.0, 0.0, 0.0], [0.0, 0.5, 0.12], [0.5, 0.0, -0.12]]
			var u: Array = a[posmod(n - 1, 6)]
			var v: Array = a[posmod(n, 6)]
			return {"left": lerpf(u[0], v[0], k), "right": lerpf(u[1], v[1], k), "tilt": lerpf(u[2], v[2], k), "head": -2.0 * lerpf(u[2], v[2], k)}
		6: return {"nod": -0.46 * pow(up, 3.0), "tall": 1.0 - 0.09 * pow(up, 3.0), "left": 0.34 * (1.0 - up), "right": 0.34 * (1.0 - up), "step": 0.08 * signf(s) * up}
		7:
			var q := fposmod(b, 4.0)
			return {"hop": 0.42 * up, "tall": 0.86 + 0.20 * up, "left": 0.25 + 0.38 * up, "right": 0.25 + 0.38 * up, "wide": cos(TAU * smoothstep(3.0, 4.0, q)), "tilt": 0.06 * sin(PI * b * 0.5)}
	return {}

## Куда уходит точка портрета: x от -1 до 1, y от 0 у ног до 2 над головой.
static func _warp(p: Dictionary, x: float, y: float) -> Vector2:
	var h := y / 2.0
	var arm := smoothstep(0.10, 0.28, h) * (1.0 - smoothstep(0.60, 0.80, h))
	var out := Vector2(x, y)
	out.y += float(p.get("left", 0.0)) * smoothstep(0.38, 0.80, -x) * arm + float(p.get("right", 0.0)) * smoothstep(0.38, 0.80, x) * arm
	out.y += float(p.get("step", 0.0)) * (1.0 - smoothstep(0.02, 0.28, h)) * clampf(x * 2.5, -1.0, 1.0)
	out.y += float(p.get("nod", 0.0)) * smoothstep(0.30, 1.0, h)
	out.x += float(p.get("head", 0.0)) * smoothstep(0.35, 1.0, h) + float(p.get("sway", 0.0)) * sin(PI * h)
	out.x += float(p.get("wave", 0.0)) * sin(h * 5.0 - float(p.get("phase", 0.0))) * smoothstep(0.0, 0.3, h)
	var tall := float(p.get("tall", 1.0))
	out = Vector2(out.x * float(p.get("wide", 1.0)) / sqrt(tall), out.y * tall).rotated(-float(p.get("tilt", 0.0)))
	return out + Vector2(float(p.get("go", 0.0)), float(p.get("hop", 0.0)))

const NX := 8
const NY := 10
## Портрет: box - где он стоял бы спокойно, part - его место на листе. Одна сетка, один вызов.
static func front(l: CanvasItem, tex: Texture2D, part: Rect2, box: Rect2, kind: int, b: float, col := Color.WHITE) -> void:
	var p := _pose(kind, b)
	var r := box.size.x / 2.0
	var foot := Vector2(box.get_center().x, box.end.y)
	var pts := PackedVector2Array()
	var uvs := PackedVector2Array()
	var ids := PackedInt32Array()
	for j in NY + 1:
		for i in NX + 1:
			var u := Vector2(i / float(NX), j / float(NY))
			var q := _warp(p, u.x * 2.0 - 1.0, 2.0 - u.y * 2.0)
			pts.append(foot + Vector2(q.x, -q.y) * r)
			uvs.append((part.position + u * part.size) / tex.get_size())
			if i < NX and j < NY:
				var n := j * (NX + 1) + i
				ids.append_array(PackedInt32Array([n, n + 1, n + NX + 2, n, n + NX + 2, n + NX + 1]))
	RenderingServer.canvas_item_add_triangle_array(l.get_canvas_item(), ids, pts, PackedColorArray([col]), uvs, PackedInt32Array(), PackedFloat32Array(), tex.get_rid())

## Насколько точка портрета ушла с места, в половинах ширины. Нужна кулаку с цепью.
static func drift(kind: int, b: float, x: float, y: float) -> Vector2:
	var q := _warp(_pose(kind, b), x, y)
	return Vector2(q.x - x, y - q.y)

## Сверху: [поза, доворот, размер].
static func above(kind: int, b: float) -> Array:
	var s := sin(PI * b)
	var odd := posmod(int(floorf(b)), 2)
	match kind:
		0: return [Heroes.RUN_A if s > 0.0 else Heroes.RUN_B, 0.45 * s, 1.06]
		1: return [Heroes.GUARD if fposmod(b, 4.0) < 2.0 else Heroes.STRIKE, 0.0, 1.0 if fposmod(b, 4.0) < 2.0 else 1.12 + 0.05 * absf(sin(TAU * b))]
		2: return [Heroes.RUN_A if odd == 0 else Heroes.RUN_B, 0.30 * s, 0.96 + 0.18 * absf(s)]
		3: return [Heroes.HOLD, PI * b, 1.10]
		4: return [Heroes.STAND, 0.60 * sin(PI * b * 1.5), 1.05 + 0.05 * s]
		5: return [[Heroes.GUARD, Heroes.STAND, Heroes.HOLD, Heroes.STRIKE][posmod(int(floorf(b * 2.0)), 4)], [0.0, 0.7, 0.0, -0.7][posmod(int(floorf(b * 2.0)), 4)], 1.06]
		6: return [Heroes.STRIKE if odd == 0 else Heroes.THROW, 0.25 * s, 1.0 + 0.12 * absf(s)]
	return [Heroes.STRIKE if absf(s) > 0.4 else Heroes.HOLD, TAU * smoothstep(3.0, 4.0, fposmod(b, 4.0)), 1.0 + 0.26 * absf(s)]
