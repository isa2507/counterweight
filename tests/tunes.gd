extends SceneTree
## Звук на компьютере: в каждом режиме своя тема, меняются без наложения, музыка выключается, у каждого события есть запись.
var bad := 0
var g: Node
func ok(what: String, yes: bool, more: Variant = "") -> void:
	if not yes: bad += 1
	print("%s  %s%s" % ["да " if yes else "НЕТ ", what, "" if yes else "  <- %s" % str(more)])

func hold(n: int) -> void:
	for i in n: await physics_frame

func _initialize() -> void:
	WeightView.PC = true
	g = load("res://weight/main.tscn").instantiate()
	root.add_child(g)
	for i in 3: await process_frame
	g.ladder.keep = false
	for k: String in ["drill", "dash", "edge", "eight", "full"]: g.ladder.set(k, true)
	g.hud.menu.music_on = true
	g.hud.menu.music_level = 100
	await hold(150)
	ok("в меню тема меню", g.air == "menu" and g.score.playing and g.score.volume_db > -20.0, [g.air, g.score.volume_db])
	g.start(1, false)
	await hold(200)
	ok("в общем бою ведут два слоя, тема молчит", g.air == "" and not g.score.playing and g.music[0].playing and g.music[1].playing and g.music[0].volume_db > -20.0, [g.air, g.music[0].volume_db])
	ok("слои одной длины и по кругу", is_equal_approx(g.music[0].stream.get_length(), g.music[1].stream.get_length()) and g.music[0].stream.loop and g.music[1].stream.loop)
	g.hud.duo = [0, 1]
	await hold(200)
	ok("остались двое: тема финала, слои стихли", g.air == "final" and g.score.playing and g.music[0].volume_db < -50.0, [g.air, g.music[0].volume_db])
	g.hud.duo = []
	g._descend()
	await hold(200)
	ok("в кампании тема кузни", g.air == "forge" and g.score.playing, g.air)
	g.hud.menu.music_on = false
	await hold(120)
	ok("музыка выключается", g.air == "" and not g.score.playing, g.air)
	var mute := []
	for n: String in g.sounds: if g.sounds[n] == null or g.sounds[n].get_length() < 0.03: mute.append(n)
	ok("у всех звуков есть запись", mute.is_empty(), mute)
	var lost := []
	for path: String in ["main", "menu"]:
		var re := RegEx.create_from_string("(?:_sound|bell\\.call)\\(\"([a-z_0-9]+)\"")
		for m in re.search_all(FileAccess.get_file_as_string("res://weight/%s.gd" % path)):
			if not g.sounds.has(m.get_string(1)): lost.append(m.get_string(1))
	ok("код не просит звуков, которых нет", lost.is_empty(), lost)
	g.queue_free()
	await process_frame
	quit(1 if bad else 0)
