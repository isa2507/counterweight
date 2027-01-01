extends SceneTree
## Запись игрока и настройки переживают обрыв записи, мусор и старые версии. Настоящие файлы не трогает.
## godot --headless -s tests/pc_saves.gd
var bad := 0
func ok(what: String, yes: bool, info: Variant = "") -> void:
	if not yes: bad += 1
	print(("  да  " if yes else "  НЕТ ") + what + ("" if yes else "  <- %s" % [info]))

func spoil(file: String, text: String) -> void:
	var f := FileAccess.open(file, FileAccess.WRITE)
	f.store_string(text)
	f.close()

func _init() -> void:
	var dir := "user://proverka-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	DirAccess.make_dir_recursive_absolute(dir)
	ladder(dir + "/ladder.json")
	settings(dir + "/settings.cfg")
	matrix()
	for f in DirAccess.get_files_at(dir): DirAccess.remove_absolute(dir + "/" + f)
	DirAccess.remove_absolute(dir)
	print("ИТОГ: " + ("всё прошло" if bad == 0 else "ошибок %d" % bad))
	quit(mini(bad, 1))

func ladder(file: String) -> void:
	var z := WeightLadder.new()
	z.keep = false
	z.points = 280
	z.peak = 280
	z.rank = 6
	z.fights = 37
	z.wins = 13
	z.streak = 2
	z.best_streak = 6
	z.taken = [5, 2, 1, 0, 0, 0, 0, 0]
	z.lost = [4, 3, 2, 1, 0, 0, 0, 0]
	z.coins = 77
	z.skins = ["hero_2", "trick_3"]
	z.hero = 2
	z.ball = 0
	z.arena = 2
	z.shop = true
	z.drill = true
	z.count = 32
	z.duels.result(2, 0)
	z.duels.result(2, 1)
	var first := z.pack()
	ok("запись легла", WeightLadder._atomic_save(file, first))
	var r := WeightLadder.new()
	ok("прочиталась точь-в-точь, вместе с лигой дуэлей", r._restore_path(file, true) and r.pack() == first and r.duels.links == 3, r.duels.links)
	z.result(1, [2, 0], -1)
	z.count += 1
	var second := z.pack()
	ok("новая запись легла, прошлая осталась запасной", WeightLadder._atomic_save(file, second) and FileAccess.get_file_as_string(file + ".bak") == first)
	r = WeightLadder.new()
	ok("берётся новая, а не запасная", r._restore_path(file, true) and r.pack() == second)
	spoil(file, '{"points":')
	r = WeightLadder.new()
	ok("запись оборвалась на полуслове - вернулась запасная", r._restore_path(file, true) and r.pack() == first)
	ok("мусор не затёр запасную", WeightLadder._atomic_save(file, second) and FileAccess.get_file_as_string(file + ".bak") == first)
	DirAccess.remove_absolute(file + ".bak")
	DirAccess.make_dir_absolute(file + ".bak.tmp")
	ok("запасную записать нельзя - главная цела", not WeightLadder._atomic_save(file, first) and FileAccess.get_file_as_string(file) == second)
	DirAccess.remove_absolute(file + ".bak.tmp")
	r = WeightLadder.new()
	ok("чужие типы не роняют и ничего не меняют", not r.unpack('{"points":{"oops":1}}') and r.points == 0)
	ok("вложенный мусор исправлен", r.unpack('{"points":280,"rank":4,"fights":[],"wins":-50,"taken":[-9,{},4,5,6,7,8,9],"lost":[1,2,3,4,5,6,7,"bad"],"drill":"false","arena":999,"next":[1,2,3],"duel_book":[99,-4,77,"x",{},[],1,2,3,4,5,6]}') and r.wins == 0 and r.taken[0] == 0 and r.taken[1] == 0 and r.taken[2] == 4 and r.lost[7] == 0 and not r.drill and r.has_arena(r.arena) and r.duels.taken <= WeightDuels.SHIELDS.size() and r.duels.links >= 0, [r.wins, r.taken, r.arena, r.duels.pack()])
	r = WeightLadder.new()
	ok("запись до лиги дуэлей читается, лига начинается с нуля", r.unpack('{"points":200,"rank":3,"arena":2}') and r.points == 200 and r.duels.taken == 0 and r.duels.links == 0)

func settings(file: String) -> void:
	var one := ConfigFile.new()
	one.set_value("menu", "music_level", 25)
	var two := ConfigFile.new()
	two.set_value("menu", "music_level", 75)
	var got := ConfigFile.new()
	ok("настройки пишутся, берутся последние", WeightMenu._write_prefs(file, one) and WeightMenu._write_prefs(file, two) and WeightMenu._read_prefs(file, got) and got.get_value("menu", "music_level") == 75)
	spoil(file, "[menu\nmusic_level = ")
	got.clear()
	ok("испорченные настройки заменяет запасная копия", WeightMenu._read_prefs(file, got) and got.get_value("menu", "music_level") == 25)
	ok("и мусор её не затирает", WeightMenu._write_prefs(file, two) and FileAccess.get_file_as_string(file + ".bak") == one.encode_to_text())

## Тридцать игроков по сто боёв и дуэлей подряд: запись после каждого читается точь-в-точь.
func matrix() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 180102
	var worst := ""
	for who in 30:
		var z := WeightLadder.new()
		z.keep = false
		z.rank = who % 16
		z.points = z.floor_()
		seed(2001 + who)
		z.draw_next()
		for n in 100:
			var place := rng.randi_range(1, 8)
			var beaten := z.next.filter(func(_i: int) -> bool: return rng.randf() < 0.3)
			var rest := z.next.filter(func(i: int) -> bool: return not beaten.has(i))
			z.result(place, beaten, rest[0] if place > 1 and not rest.is_empty() and rng.randf() > 0.4 else -1, rng.randf() > 0.17)
			z.duels.result(rng.randi_range(0, 2), rng.randi_range(0, 2))
			var r := WeightLadder.new()
			r.keep = false
			if not r.unpack(z.pack()) or r.pack() != z.pack():
				worst = "игрок %d, бой %d" % [who, n]
				break
			z = r
	ok("3000 боёв и дуэлей: запись не теряет ни числа", worst == "", worst)
