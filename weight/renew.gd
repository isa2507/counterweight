extends RefCounted
## Что игра узнаёт о неудавшемся обновлении. Отдельно от update.gd: тот при обновлении остаётся в памяти прежним.
const STATE := "user://update/state.cfg"

## Почему в прошлый раз не обновились: {build, why}; пусто - всё в порядке.
static func missed() -> Dictionary:
	var s := ConfigFile.new()
	if s.load(STATE) != OK or not s.has_section("miss"): return {}
	return {"build": int(s.get_value("miss", "build", 0)), "why": str(s.get_value("miss", "why", ""))}

## Кнопка «Обновить»: попробовать заново с чистого листа, даже если эта версия уже не запускалась.
static func again() -> void:
	var s := ConfigFile.new()
	s.load(STATE)
	s.set_value("pack", "bad", 0)
	s.save(STATE)
