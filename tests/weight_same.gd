extends SceneTree
## Телефонные правила не сдвинулись: бойцы получают случайный, но всегда одинаковый ввод, и след боя сверяется с версией 14.
## godot --headless -s tests/weight_same.gd ; с параметром print печатает новые числа - менять их только вместе с правилами телефона.
const WAS := {      # номер боя: тик, след. В боях 6 и 7 одна правка после версии 14: вернувшееся ядро ни на тик не остаётся за краем упавшей плиты.
	# Бои 5-7 идут на большом поле: в версии 20 там третья расстановка и ловушки в «Сердце горна», сами правила прежние
	0: [4000, 202125051364],
	1: [4000, 204302721370],
	2: [4000, 851502977981],
	3: [4000, 621748347289],
	4: [4000, 147669937164],
	5: [4000, 97910912275],
	6: [4000, 1001380740920],
	7: [4000, 62545216817],
}
func _init() -> void:
	var bad := 0
	for m in 8:
		var s: Weight = Weight.new({"seed": 40 + m, "arena": m % 5, "big": int(m >= 5)})
		var dice := 7919 * (m + 1)
		var inp := []
		for i in s.PLAYERS: inp.append([0, 0, 0, -1, 0, 0, 0])
		var mark := 0
		while not s.over and s.tick < 4000:
			for i in s.PLAYERS:
				dice = (dice * 1103515245 + 12345) & 0x7fffffff
				var r := dice >> 8
				if r % 23 == 0: inp[i][0] = (r / 23) % 201 - 100
				if r % 29 == 0: inp[i][1] = (r / 29) % 201 - 100
				if r % 31 == 0: inp[i][2] = (r / 31) % 2
				inp[i][3] = (r / 37) % 4096 if inp[i][2] or r % 3 else -1
				inp[i][4] = int(r % 97 == 0)
				inp[i][5] = int(r % 101 == 0)
				inp[i][6] = int(r % 103 == 0)
			s.step(inp)
			for p: Weight.Player in s.players: mark = (mark * 31 + p.x + p.y * 7 + p.hp * 13 + p.core) & 0xffffffffff
			for c: Weight.Core in s.cores: mark = (mark * 31 + c.x + c.y * 5 + c.state) & 0xffffffffff
		if OS.get_cmdline_user_args().has("print"): print("\t%d: [%d, %d]," % [m, s.tick, mark])
		elif WAS.get(m) != [s.tick, mark]:
			bad += 1
			print("НЕТ  бой %d: %s вместо %s" % [m, [s.tick, mark], WAS.get(m)])
	print("ИТОГ: всё прошло" if bad == 0 else "ИТОГ: ошибок %d" % bad)
	quit(mini(bad, 1))
