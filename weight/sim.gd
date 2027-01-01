class_name Weight
extends RefCounted
## Правила боя «Противовес»: у каждого своё ядро на цепи. Держишь - раскручиваешь, целишься сам, отпускаешь - летит.
## Одно число на всё: сила 1, 2 или 3. Столько ящиков пробьёт или столько здоровья снимет.
## Без графики, только целые числа: одинаковый ввод и одинаковый seed дают одинаковый матч.

const TPS := 60
const U := 10000              # единиц в клетке
const N := 4096               # делений в полном круге
const Q := N / 4
const ONE := 16384            # единица таблицы синусов
const T1 := 1 << 20           # доля тика при расчёте отскоков
const HELP := 600             # ранил за столько тиков до гибели, а добил другой: это помощь
const CR := 3000              # радиус ядра
const PR := 3600              # радиус бойца
const BR := 3500              # половина бойца при проходе между ящиками
const FULL := 3000            # предел раскрутки
enum { SPEED, HEAT, CHAIN, SHIELD, PLATE }        # что выпадает: ход, жар, цепь, щит, починка
enum { FREE, PILLAR, CRATE, BOILER, LIT, IRON, CHEST, GATE, POST, HOLE }   # что стоит в клетке; IRON - кованый ящик: держит силу 2; CHEST - сундук; GATE - запертый ящик в стене между четвертями; POST - швартовая тумба: ядро от неё пружинит
enum { HOME, HOLD, FLY, LIE, BACK, DRAG }      # ядро: у ног, раскручено в руках, летит, лежит, рывок назад, само катится назад
const NONE := [0, 0, 0, -1, 0, 0, 0]              # пустой ввод: ход x, y; держит бросок; угол прицела; отбор; к ядру; рывок
const CANCEL := -2                                # вместо угла: отпустил, вернув палец в середину, бросок отменён

## Всё, что подбираем на тестах. Скорости в сотых клетки в секунду, время в тиках, длины в единицах.
const RULES := {
	"seed": 0,
	"map": -1,                 # -1 выбирает seed
	"arena": 0,                # 0 литейная (котлы), 1 котельная (паровые решётки), 2 цех (и то и другое), 3 док (швартовые тумбы), 4 ледяная кузня (лёд)
	"hp": 3,
	"walk": 310,
	"carry": 60,               # % скорости, пока раскручиваешь
	"heat": 15,                # раскрутка за тик: сила 2 через секунду, сила 3 через три
	"steps": [0, 900, 2700],   # с какой раскрутки начинается сила 1, 2, 3
	"wind": 12,                # удара без замаха не бывает: короткое касание бросит через 0,2 с
	"over": 120,               # столько можно держать силу 3, потом срывается само
	"fly": [380, 460, 540],    # скорость полёта по силе
	"range": [42000, 45000, 48000, 51000],   # дальность по уровням цепи
	"bounces": 1,
	"post": 45000,             # тумба: отскок не тратится, и ядро снова летит на столько
	"post_max": 2,             # больше двух тумб подряд за бросок не бывает
	"kick": 130,               # и на столько процентов быстрее
	"knock": [9000, 20000, 30000],   # удар отбрасывает на столько: силой 1, силой 2, насмерть
	"ram": [0, 1, 3],          # и боец проламывает собой столько простых ящиков
	"ice_push": 6,             # лёд: скорость догоняет стик на столько % за тик, когда ведёшь
	"ice_glide": 5,            # и на столько тает, когда отпустил или раскручиваешь: скользишь дальше
	"ice_run": 118,            # % скорости на льду
	"far": [100, 100, 100],    # % дальности по силе броска
	"hurt": [1, 2, 3],         # сколько снимает ядро по силе
	"lie": 45,                 # сколько лежит, прежде чем само покатится назад
	"lie_full": 45,            # и сколько после броска полной силой
	"stuck": 70,               # застряло в ящике или котле: столько его не вырвать
	"pull": 1500,              # «К ядру»: с такой скоростью цепь несёт бойца, в полёте его не задеть
	"pull_cd": 480,            # и раз в 8 секунд
	"pull_min": 20000,         # ближе двух клеток лететь незачем
	"warm": 45,                # прилетел: столько тиков раскрутка начинается сразу с силы 2
	"tap": 8,                  # отпустил раньше и не тянул: бросок сам ищет ближайшего, без упреждения. Дольше - передумал
	"back": 800,               # рывок кнопкой: бьёт всех на пути
	"drag": 480,               # возврат сам собой: безвреден
	"rim": 0,                  # пластина на ядре: сработала - столько тиков собирается; 0 - пластины нет, отбивают без счёта (телефон)
	"rim_soft": false,         # сильный в сильный: пластина не гасит чужой удар, а снимает с него ступень, и он летит дальше лёгким
	"clash": 9000,             # с такого расстояния ядра сталкиваются: равные летят назад, сильное сбивает слабое и летит дальше
	"snap": 1100,              # с такой скоростью цепь возвращает ядро после сшибки
	"dash": 11,                # рывок: столько тиков летишь, и ядра проходят сквозь тебя
	"dash_v": 1250,            # с такой скоростью: чуть больше двух клеток
	"dash_cd": 210,            # и раз в 3,5 секунды
	"ram_power": 1,            # Таран: столько снимает рывок
	"ram_held": 0,             # поднятый щит останавливает таран и платит столькими пластинами; 0 - таран проходит сквозь щит
	"ram_open": 0,             # таранщик, упёршийся в щит, открыт столько тиков
	"ram_spare": false,        # последнее деление таран не снимает, только сносит с места
	"gap": 0,                  # поднял щит зря - открыт столько тиков: бьют больнее
	"finish": 0,               # смертельный по готовому врагу снимает столько, полный - только по открытому. 0 - полный всегда
	"heated": [0, 100],         # попал лёгким или обманул: столько тиков следующий замах копится во столько процентов
	"feint_cost": 0,           # после ложного замаха рука занята столько тиков
	"charge": 3,               # на сколько применений хватает перековки
	"duel_step": 12,           # в дуэли до следующего сужения не дольше 12 с. 0 — штатное расписание
	"whiff": 78,               # расплата: бросок силой 3 ни во что не попал - ядро застряло, цепь держит бойца столько тиков. 0 - без расплаты
	"tied": 45,                # % скорости, пока цепь держит
	"pay": 1,                  # и удар по нему сильнее на столько
	"grab": 7,                 # отбор: ядро должно коснуться в эти тики после нажатия (0,12 с)
	"grab_reach": 1500,
	"grab_cone": 540,          # и прийти спереди: в пределах 47 градусов от взгляда
	"grab_cd": 150,
	"guard_idle": 150, "bash": [0, 0, 0, 0, 0],      # толчок щитом и цена пустой стойки: только на компьютере
	"pin": [], "trip": 0, "sled": [],      # об стену, подножка и ящик-снаряд: только на компьютере
	"guard_max": 0,      # прочность блока есть только на компьютере
	"open": 36,                # промахнулся отбором - стоишь открытый
	"keep": 150,               # сколько можно держать отобранное
	"safe": 140,               # неуязвимость после удара
	"safe_full": 140,          # и после сильного
	"block": false,            # отбор держится: false - окно и расплата за промах, true - стойка, пока зажата кнопка
	"mend": [90, 2, 2400],     # ремонтная плита: столько тиков стоять, столько делений вернёт, столько потом остывает
	"reap": 0,                 # столько делений возвращает выбитый враг; тогда ремонтных плит и починки в сундуке нет
	"plates": [],              # пусто - у каждой плиты свой срок; [первая, промежуток] - горячая всегда одна
	"heal_loot": true,
	"last": {},                # финал один на один на большом поле, см. HUGE
	"whiff_low": 0,            # и промах силой 2 тоже держит, столько тиков
	"tire": 0,                 # промах силой 3 ещё и утомляет: столько тиков от промаха не накопить снова больше силы 2
	"tire_walk": 85,           # и ноги чуть тяжелее, % скорости
	"carry_full": 100,         # % скорости после силы 2, не больше carry
	"trap": [],                # ловушка под ногами: краснеет, бьёт, отдыхает. Пусто - бьёт сама по кругу steam
	"trap_dmg": 1,             # сколько снимает ловушка и упавшая плита
	"fuse": 120,               # котёл шипит
	"chain_fuse": 30,          # котёл, задетый взрывом
	"blast": 3,                # длина струй в клетках
	"blast_dmg": 2,
	"run_up": [100, 113, 126, 139],      # усиления: на каждое деление ход, раскрутка
	"heat_up": [100, 130, 165, 200],
	"back_up": [100, 109, 117, 125],     # и как быстро цепь возвращает ядро
	"god": -1,                 # мастерская: этот боец не выбывает
	"tricks": [],              # способность каждого бойца, номер из Trick; -1 или короче - нет
	"trick_uses": 3,           # сколько раз за бой
	"trick_wait": 1200,        # перерыв между применениями, тиков
	"forge": true,             # перековка: первое усиление, дошедшее до 3, меняет приём на charge раз, потом возвращается к 2. Пока она есть, два других дальше 2 не растут
	"burst": 15000,            # жар 3: бросок силой 2 и 3 взрывается там, где остановился, с таким радиусом
	"fill": 95,                # % клеток с ящиками
	"walls": true,             # стены между четвертями; в разминке их нет
	"gate": 40 * 60,           # до этого мига стены заперты, не пробить; потом замки спадают, остаются кованые ящики. 0 - без замков
	"iron": 60,                # % кованых в своей четверти
	"scald": 24,               # столько тиков у сбитого ударом, чтобы сойти с решётки
	"steam": [180, 60, 30, 300],   # решётка: молчит, краснеет, бьёт, весь круг; вторая половина решёток сдвинута на полкруга
	"items": true,
	"blocks": true,
	"chest": 70 * 60,          # когда в середину падает сундук; 0 - никогда
	"chest_hp": 4,             # столько силы он держит
	"duel": true,              # остались двое: ящики рассыпаются, раскрутка быстрее
	"supply": [30 * 60, 12 * 60],   # первый подвоз и промежуток
	"press": [100, 120, 140, 160],  # секунды, когда рушатся крайние плиты
	"fall": 26,                # провалился вместе с плитой: столько тиков цепь тащит на целый пол
	"limit": 220,
	"descent": 0,              # зал кампании, считая с первого; 0 - обычный бой
	"giant": [],               # железный великан: [когда выходит, здоровье, ещё столько за каждого живого, сколько простоит]
	"omens": [],               # событие арены: [первое, второе], см. Happening
	"titan": [20 * 60, 64, 72, [2, 3, 5], 5200],      # его ядро у того, кто добил: тиков, % скорости полёта, % шага, сколько снимает по силе, радиус
	"big": 0,                  # 1 - большое поле на восьмерых, правила LARGE
	"riches": 9,               # большое поле: столько усилений в каждой четверти
}
## Компьютер. Три удара и блок, у каждого приёма есть ответ:
## клик - лёгкий, снимает 1 и сбивает чужой замах; зажать почти на секунду - сильный, снимает 2 и пробивает блок;
## держать дальше, ещё полторы секунды, - смертельный: убивает с целой брони, но сам еле идёшь, замах видят все, а промах держит на цепи;
## правая кнопка - блок: держит лёгкий, а нажатый в последний миг забирает ядро вместе с его силой; рывок уходит от всего.
## Одинаково для человека и ботов. Телефон и «Выбей с арены» живут по RULES.
const DESKTOP := {
	"hp": 5,
	"walk": 338, "carry": 66, "carry_full": 46,        # копишь смертельный: ноги почти стоят
	"spurt": 6, "brake": 4, "turn": 3, "kick": 60, "load": 100,      # вес: тиков до полного хода, до остановки и на гашение хода при развороте.
	# kick: первый шаг резче, % сверху, к полному ходу сходит на нет; load: с ядром в руке ноги слушаются на столько %
	"heat": 50, "heat_up": [100, 112, 125, 140], "steps": [0, 2700, 7200], "wind": 7, "over": 80,      # 0,9 с - сильный, 2,4 с - смертельный
	"fly": [580, 545, 640], "far": [88, 114, 132], "hurt": [1, 2, 4],
	"lie": 14, "lie_full": 40, "drag": 700, "back": 950, "snap": 1200,
	"dash_cd": 192, "safe": 60, "safe_full": 110,       # рывок раз в 3,2 с
	"whiff": 90, "whiff_low": 48, "tied": 50,          # промах смертельным держит вдвое дольше, чем сильным
	"tire": 330,               # и ещё четыре секунды после цепи боец не отдышался: смертельного нет, остальное как обычно
	"block": true, "grab": 100, "grab_cone": 700, "grab_cd": 32, "guard_walk": 52,      # стойку держат до 1,7 с, спереди в пределах 61 градуса
	"precision_ticks": 8, "precision_cone": 230,       # раньше 8 тиков стойку не опустить; ловят только курсором прямо на ядре, в пределах 20 градусов
	"catch_ticks": [4, 3, 2],  # и только если нажал в последний миг: лёгкое за 0,07 с, сильное за 0,05, смертельное за 0,03
	"guard_max": 3, "guard_mend": 240,                 # прочность блока: третий удар выбивает щит; четыре секунды без ударов - деление вернулось
	"guard_cost": [1, 2, 3], "catch_cost": [1, 2, 3],      # чего стоит принять и чего стоит поймать
	"catch_open": [0, 24, 40], "crack": 48, "crack_cd": 240,      # поймал сильное или смертельное - шатает; щит выбит - шатает дольше, и четыре секунды без него
	"rim": 240, "rim_soft": true,      # пластина на заряженном ядре сбивает слабое и ослабляет равное на ступень; сработала - четыре секунды её нет
	"guard_idle": 60,          # поднял щит зря, никто не ударил: секунду без блока. На этом держится ложный замах
	"fake": 14,                # сбросил свой замах правой кнопкой и сразу отпустил её: это обман, щит за него не расплачивается
	"gap": 60, "finish": 3, "heated": [120, 160],       # открыт: поверил финту, потерял щит, промахнулся или его шатает
	"feint_cost": 14,          # но следующий замах начнётся чуть позже: 0,23 с
	"bash": [4, 15500, 2300, 18, 30],                  # толчок щитом: замах, достаёт (от середины до середины), скорость, сколько шатает врага, сколько открыт сам, если мимо
	"pin": [24, 54],           # сильный удар впечатал в стену: шатает столько, а один лёгкий удар проходит столько
	"trip": 18,                # рванул через чужую натянутую цепь: споткнулся на столько
	"sled": [1500, 52000, 18],     # ящик от толчка щитом: скорость за тик, сколько проскользит, сколько шатает сбитого
	"open": 34, "open_walk": 45,                       # столько приходит в себя тот, кому пробили блок
	"throw_recover": [4, 15, 24], "counter_recover": 4, "recover_walk": 90,      # после броска рука занята: новый замах и возврат чуть подождут, ноги и рывок свободны
	"buffer": 10,              # нажал раньше срока - нажатие ждёт столько тиков и срабатывает в первый возможный
	"trap": [46, 26, 100], "trap_dmg": 2, "ram_power": 2, "blast_dmg": 2,
	"ram_held": 1, "ram_open": 24, "ram_spare": true,
}
## Дуэль: ровно двое, ни усилений, ни случайной расстановки.
## Площадки дуэлей 11x7, по две на арену. Рисуется левая верхняя четверть вместе с осями, значки как у большого поля.
## Каждая арена приносит в дуэль своё: колонны, котлы, пар, тумбы или лёд. Боец стоит в клетке (2, 3).
const DUEL_ARENAS := [
	[["______", "_____#", "______", "______"], ["______", "___#__", "_____S", "____s_"]],
	[["______", "_____O", "______", "_____#"], ["_____O", "______", "____#_", "______"]],
	[["______", "_____#", "______", "____sS"], ["______", "____s_", "_____S", "_____#"]],
	[["______", "_____P", "______", "______"], ["______", "___P__", "______", "_____#"]],
	[["______", "_____#", "____~~", "____~~"], ["______", "___~~~", "____s_", "_____#"]],
]
const DUEL_RULES := {
	"big": 0, "walls": false, "gate": 0, "items": false, "chest": 0, "forge": false,
	"blocks": true, "supply": [999999, 999999], "duel": false,
	"press": [50, 70, 90, 110], "limit": 135, "trick_uses": 2,      # раундов до трёх, способность по разу в каждом
}
## Восемь бойцов на телефоне.
const LARGE := {
	"walls": false,
	"gate": 0,
	"fill": 78,
	"iron": 25,
	"chest": 30 * 60,
	"supply": [12 * 60, 7 * 60],
	"press": [60, 80, 100, 120],
	"limit": 180,
}
## Восемь бойцов на компьютере: поле 39x23, до соседа двенадцать клеток. Один длинный матч: сборы, событие арены, великан, обвал краёв, двое.
const HUGE := {
	"walls": false, "gate": 0,
	"fill": 40, "iron": 25, "riches": 9,
	"chest": 35 * 60,
	"supply": [45 * 60, 20 * 60],
	"giant": [80 * 60, 16, 5, 80 * 60],
	"omens": [55 * 60, 140 * 60],
	"press": [180, 215, 245, 270], "limit": 330,
	"reap": 1,
	"heal_loot": false,                # в ящиках починки нет, только в сундуке посередине
	"last": {"truce": 240, "plate": 0, "gaps": [14, 14, 40, 36], "tail": 40},      # остались двое: передышка, одна плита в самом центре через столько секунд и свой ход обвалов; здоровье у каждого своё
}
const HUGE_ARENAS: Array = preload("res://weight/fields.gd").HUGE
const HUGE_STARTS: Array[Vector2i] = [Vector2i(13, 1), Vector2i(2, 5)]      # по борту между соседями всюду по 12 клеток
const LARGE_STARTS: Array[Vector2i] = [Vector2i(6, 0), Vector2i(0, 2)]      # в четверти; по борту между соседями всюду по 8 клеток
const PLANT_SIZE := [Vector2i(3, 3), Vector2i(4, 2), Vector2i(3, 2), Vector2i(3, 3), Vector2i(2, 1)]      # печь, паровая машина, груз, молот, насос
const LARGE_ARENAS := [
	[
		[
			".....__....",
			"..#.s..#..#",
			"_....O..S..",
			"_.#..s.#.._",
			"..S.#....__",
			".O.....#.__",
			"#..#_______",
		], [
			"..#.___....",
			"_.s..#...#.",
			"_#.O......_",
			"...S..#SO._",
			"..#...s...#",
			"#...#.._.._",
			"....____.__",
		], [
			"....#__...S",
			"_.s....#...",
			"_..#.O....#",
			"_#....s.#._",
			"....#....._",
			"S.O...#.s__",
			"..#.___.___",
		],
	], [
		[
			"...#.__.S..",
			"_.....#...#",
			"_.#.s......",
			"_.....#.s._",
			"S.#......#_",
			"....#.S..._",
			"#.s._______",
		], [
			"..s..__...#",
			"_#..#...#..",
			"_...S......",
			"_.#....s#._",
			"...s.#....S",
			"#......#.._",
			"..#.__S____",
		], [
			"..#..__.#..",
			"_...S....s.",
			"_.#...#....",
			"_....s..#._",
			".#.S...#..#",
			"...#..s..__",
			"#....______",
		],
	], [
		[
			"..#..__...S",
			"_...O..#...",
			"_.s...#..#.",
			"_.#......s_",
			"......#S..#",
			"#.O.#....._",
			"...________",
		], [
			"....#__.#..",
			"_.#.....s..",
			"_...#.O...#",
			"_#.s...#..S",
			"....#......",
			"#.O...S.#._",
			"....__._.__",
		], [
			"...s.__..#.",
			"_#...O.....",
			"_...#...S.#",
			"_.S...#..._",
			"#...s....#_",
			"..O..#..O__",
			"....____.__",
		],
	], [
		[
			"...#.__....",
			"_.P...#..#.",
			"_...#......",
			"_.#....P..#",
			"....P...._.",
			"#......#.__",
			"..#________",
		], [
			"..#..__..#.",
			"_...P......",
			"_#.....#..P",
			"_..#..P..._",
			"......#...#",
			"#.P.#....__",
			"....___.___",
		], [
			"....#__....",
			"_.#...P..#.",
			"_...P......",
			"_#.....#.P_",
			"...#.P....#",
			"P......#.__",
			"..#.___.___",
		],
	], [
		[
			"...#.__.~~~",
			"_..~S.#.~~#",
			"_#.~~..~~~.",
			"_..~~#.~s.#",
			".~~~..s.#._",
			"#~~..#.~~~_",
			"~~~________",
		], [
			"..~~.__..#.",
			"_#~~~.S~...",
			"_..#~~~#.~~",
			"_.s.~~...~~",
			"~~#s.#.~#~_",
			"~~~.....~~_",
			"#~~_____~__",
		], [
			"~~...__~~..",
			"_.#~~.#.~~.",
			"_~~.s.~~~#~",
			"_~#~~....~_",
			"..~~#~~S.~_",
			"#.s.~~~.#__",
			"~~..~______",
		],
	],
]
const ORDER := [[0, 1, 2, 3], [0, 1, 3, 2], [0, 2, 1, 3], [0, 2, 3, 1], [0, 3, 1, 2], [0, 3, 2, 1], [1, 0, 2, 3], [1, 0, 3, 2], [1, 2, 0, 3], [1, 2, 3, 0], [1, 3, 0, 2], [1, 3, 2, 0], [2, 0, 1, 3], [2, 0, 3, 1], [2, 1, 0, 3], [2, 1, 3, 0], [2, 3, 0, 1], [2, 3, 1, 0], [3, 0, 1, 2], [3, 0, 2, 1], [3, 1, 0, 2], [3, 1, 2, 0], [3, 2, 0, 1], [3, 2, 1, 0]]
const WARN := 3 * TPS          # столько плиты краснеют, прежде чем упасть
const MOVE := 60
const FALL := 180             # сундук: столько тиков видно, куда он упадёт
const COMING := 300           # великан: столько тиков видно, где он встанет
const DROP := 80              # подвоз: тень видна столько тиков до падения
const DIRS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
## Четверть поля: [колонны, котлы, решётки первой половины, решётки второй, швартовые тумбы, лёд]. Остальные три четверти - отражения, поэтому углы равны.
const ARENAS := [
	[
		[[Vector2i(2, 2), Vector2i(5, 2), Vector2i(7, 3), Vector2i(3, 4), Vector2i(0, 4), Vector2i(1, 4)], [Vector2i(4, 1)], [], []],
		[[Vector2i(1, 3), Vector2i(3, 1), Vector2i(5, 3), Vector2i(7, 1), Vector2i(0, 4), Vector2i(1, 4)], [Vector2i(5, 1)], [], []],
		[[Vector2i(3, 2), Vector2i(6, 1), Vector2i(6, 4), Vector2i(1, 4), Vector2i(0, 4)], [Vector2i(4, 3)], [], []],
	],
	[
		[[Vector2i(1, 2), Vector2i(3, 1), Vector2i(5, 3), Vector2i(7, 2), Vector2i(0, 4), Vector2i(1, 4)], [], [Vector2i(3, 3), Vector2i(7, 0)], [Vector2i(5, 1), Vector2i(7, 4)]],
		[[Vector2i(2, 1), Vector2i(5, 1), Vector2i(3, 3), Vector2i(6, 3), Vector2i(0, 4), Vector2i(1, 4)], [], [Vector2i(4, 2), Vector2i(7, 1)], [Vector2i(2, 2), Vector2i(5, 4)]],
	],
	[
		[[Vector2i(2, 1), Vector2i(4, 3), Vector2i(6, 1), Vector2i(0, 4), Vector2i(1, 4)], [Vector2i(4, 1)], [Vector2i(2, 3)], [Vector2i(6, 3), Vector2i(7, 0)]],
		[[Vector2i(1, 2), Vector2i(3, 3), Vector2i(5, 1), Vector2i(7, 2), Vector2i(0, 4), Vector2i(1, 4)], [Vector2i(3, 1)], [Vector2i(5, 3)], [Vector2i(7, 4), Vector2i(4, 2)]],
	],
	[
		[[Vector2i(4, 1), Vector2i(7, 2), Vector2i(0, 4), Vector2i(1, 4)], [], [], [], [Vector2i(2, 2), Vector2i(5, 3)]],
		[[Vector2i(1, 2), Vector2i(4, 2), Vector2i(0, 4), Vector2i(1, 4)], [], [], [], [Vector2i(3, 3), Vector2i(6, 1)]],
	],
	[
		[[Vector2i(1, 2), Vector2i(4, 1), Vector2i(5, 3), Vector2i(0, 4), Vector2i(1, 4)], [], [], [], [], [Vector2i(2, 0), Vector2i(3, 0), Vector2i(2, 1), Vector2i(3, 1), Vector2i(2, 2), Vector2i(3, 2), Vector2i(4, 2), Vector2i(5, 2), Vector2i(6, 2), Vector2i(7, 2), Vector2i(6, 3), Vector2i(7, 3), Vector2i(4, 3), Vector2i(5, 4), Vector2i(6, 4), Vector2i(7, 4)]],
		[[Vector2i(2, 1), Vector2i(4, 2), Vector2i(6, 3), Vector2i(0, 4), Vector2i(1, 4)], [], [], [], [], [Vector2i(3, 0), Vector2i(4, 0), Vector2i(5, 0), Vector2i(6, 0), Vector2i(7, 0), Vector2i(4, 1), Vector2i(5, 1), Vector2i(6, 1), Vector2i(7, 1), Vector2i(1, 2), Vector2i(1, 3), Vector2i(2, 3), Vector2i(3, 3), Vector2i(4, 3), Vector2i(2, 4), Vector2i(3, 4), Vector2i(4, 4), Vector2i(5, 4)]],
	],
]

class Player:
	var id := 0
	var x := 0
	var y := 0
	var vx := 0               # сдвиг за последний тик
	var vy := 0
	var face := 0
	var hp := 3
	var alive := true
	var down := false         # кнопка броска была нажата
	var aim := -1             # куда целится; -1 - туда, куда смотрит
	var late := false         # отпустил раньше замаха: полетит, когда замах закончится
	var core := -1            # какое ядро сейчас в руках
	var keep := 0             # сколько ещё можно держать отобранное
	var grab := 0             # тиков до конца окна отбора
	var grab_cd := 0
	var wear := 0             # сколько делений прочности блока сбито
	var wear_t := 0           # до возвращения одного
	var bare := 0             # щит выбит: столько ещё без блока
	var grab_all := 1         # из скольких тиков эта пауза блока: для дуги на кнопке
	var mob := -1             # кто это в кампании (Descent.KIND); -1 - обычный боец
	var full := 0             # сколько было здоровья; 0 - как у всех
	var wide := 0             # насколько крупнее обычного
	var armor := false        # пробивается, только пока открыт
	var gap := 0              # открыт: столько ещё его бьют больнее
	var heated := 0           # столько ещё следующий замах копится быстрее
	var fake := -99           # когда сбросил замах правой кнопкой
	var punch := 0            # толчок щитом: столько до удара
	var open := 0
	var hurled := 0           # летит от сильного удара: столько ещё может впечататься
	var pinned := 0           # впечатан в стену: столько ещё проходит один лёгкий удар
	var trips := 0            # сколько врагов споткнулось о мою цепь
	var pins := 0             # и скольких впечатал
	var sleds := 0            # и скольких сбил ящиком
	var side := false         # ядро пришло в окно, но сбоку
	var struck := -99
	var kx := 0
	var ky := 0
	var safe := 0
	var safe_all := 1         # из скольких тиков эта неуязвимость: картинке, чтобы гаснуть вовремя
	var mend := 0             # сколько тиков уже стоит на ремонтной плите
	var up := [0, 0, 0]
	var shield := false
	var place := 0
	var kills := 0
	var throws := 0
	var hits := 0
	var crates := 0
	var backs := 0            # попаданий возвратом
	var perfects := 0         # всех отборов (в том числе неточных; для прежнего прогресса)
	var precisions := 0       # точных отборов: чужое ядро становится сильнее
	var recover := 0          # рука занята после броска, тиков
	# Намерения: нажатие, которое ещё не сработало (см. _fighter)
	var want := 0             # 1 - замах, 2 - вернуть ядро
	var want_t := 0
	var want_aim := -1        # куда смотрел курсор, когда отпустили
	var dash_t := 0
	var pull_t := 0
	var tries := 0
	var guards := 0           # лёгких ударов, принятых на блок
	var blasts := 0           # попаданий котлом
	var top := 0              # самый сильный бросок
	var irons := 0            # кованых ящиков разбито
	var quick := false        # этим нажатием раскрутка и началась: короткое касание считается быстрым тапом
	var hook := false         # решил лететь к ядру, ждёт, пока оно упадёт
	var rallies := 0          # сшибок ядер
	var forge := -1           # что перековано: SPEED, HEAT, CHAIN
	var tied := 0             # промахнулся полным броском: столько цепь ещё держит
	var whiffs := 0
	var titan := 0            # столько тиков на цепи ещё ядро великана
	var tired := 0            # промахнулся смертельным: столько ещё не отдышался
	# --- способность (weight/trick.gd) ---
	var trick := -1
	var spare := -1           # вторая способность: заряды и перерыв у них общие
	var slot := 0             # где та, что сейчас в trick: 0 - на F, 1 - на Q
	var uses := 0
	var trick_cd := 0
	var trick_t := 0          # нажатие ждёт
	var casting := 0          # замах способности
	var burn := 0             # горит: через столько тиков снимет одно деление
	var burner := -1          # кто поджёг
	var cast_a := 0
	var armed := 0            # следующий бросок особый, столько ещё ждёт
	var mirror := 0           # столько ещё держится зеркало
	var cast_d := 0           # как далеко бросает под курсор
	var lie := false          # нажатие было ложным
	var sham := false         # и этот замах тоже
	var rush := 0             # захват: столько ещё бежит
	var load_ := -1           # кого несёт
	var borne := 0            # несут меня
	var trick_slow := false   # вязнет в смоле
	var tug := 0              # крюк тянет
	var tugger := -1          # сам себя - цепь гарпуна за стену
	var tug_x := 0
	var tug_y := 0
	var snared := 0           # застрял в капкане
	var pull := 0             # цепь несёт к ядру, столько тиков ещё можно
	var pull_cd := 0
	var pulls := 0
	var bumped := false
	var blame := {}           # кто его ранил и на каком тике: добьёт другой - этому засчитают помощь
	var helps := 0            # скольких ранил, а выбил их другой
	var shover := -1          # кто последним толкнул: ему и засчитают решётку
	var shoved := -999
	var ix := 0               # скольжение по льду: скорость за тик, 1/16 единицы
	var iy := 0
	var ram := 0              # сколько ящиков ещё проломит собой
	var wreck := 0            # выбит, тело ещё летит
	var dash := 0             # рывок: столько тиков ещё летит
	var dash_cd := 0
	var dx := 0
	var dy := 0
	var rammed := []          # кого уже сбил этим рывком
	var ramming := false
	var leapt := false        # рванул уже из провала
	var charge := 0           # на сколько применений ещё хватит перековки или оружия
	var dodges := 0           # сколько ядер пропустил рывком мимо себя
	var fall := 0             # провалился: столько тиков цепь ещё тащит. В «Выбей с арены» - сколько ещё висит до гибели
	# --- только «Выбей с арены» (weight/ring.gd) ---
	var crack := 0            # насколько разбита броня, 0..100: чем больше, тем дальше летишь
	var stun := 0             # столько тиков после удара ноги и руки не слушаются
	var back := 0             # выбит, но жизни есть: столько тиков до возвращения
	var saving := false       # цепь вытаскивает из провала
	var fell := 0             # сколько раз выбит
	var saves := 0            # сколько раз спасся

	func way() -> int: return face if aim < 0 else aim

class Core:
	var id := 0               # чьё ядро
	var by := 0               # кто его сейчас держит или бросил
	var x := 0
	var y := 0
	var vx := 0
	var vy := 0
	var ang := 0
	var state := HOME
	var heat := 0
	var power := 0            # сколько силы осталось в полёте
	var wound := 0            # тиков в руках
	var over := 0
	var left := 0             # сколько ещё лететь
	var bounces := 0
	var posts := 0            # сколько тумб уже задело этим броском
	var t := 0
	var stuck := 0            # застряло: рвануть нельзя, лететь к нему можно
	var warm := 0             # ещё горячее после полёта хозяина или сшибки: раскрутка начнётся сразу с силы warm_lv
	var warm_lv := 2
	var warm_total := 0
	var born := 0             # на каком тике брошено: кто бросил вторым, тот отбивал
	var watched := 0          # кого это ядро уже пролетело насквозь, по биту на бойца
	var rim := 0              # обод расколот: столько тиков ещё собирается, а пока ядро ничего не отбивает
	var snap := false         # цепь возвращает быстро
	var trait_ := -1          # перековка, с которой брошено: HEAT взорвётся, CHAIN отскочит лишний раз
	var counter := false      # поймано точно: ответ без замаха
	var full := false         # брошено сильно: промах дорого стоит
	var cast := 1             # с какой силой брошено
	var big := false          # ядро великана: крупнее, тяжелее, медленнее
	var trick := -1           # брошено способностью
	var hang := 0             # висит в завесе: столько ещё не летит и не бьёт
	var hop := false          # этим броском уже прошло сквозь люк
	var pace := 0             # своя скорость полёта: у особых бросков и отражённых зеркалом; 0 - по силе
	var scored := false       # уже во что-то попало
	var hurt := []            # кого уже задел этим возвратом
	var broke := 0

	func live() -> bool: return state == HOLD or state == FLY or state == BACK      # раскалено
	func hits() -> bool: return state == FLY and hang == 0 or state == BACK
	func weight() -> int: return power + int(big)

var rules := RULES.duplicate(true)
var map := 0
var cells := PackedByteArray()
var loot := {}                # клетка -> что внутри
var lit := {}                 # клетка -> {t, by}
var grates := {}              # клетка -> 0 или 1: половина решёток
var ice := {}                 # клетка -> true: здесь скользят
var woken := {}               # ловушка -> тик, когда на неё наступили (правило trap)
var forges := {}              # ремонтная плита -> тик, с которого она снова горячая
var plant := []               # станки цеха: [вид, x, y] левой верхней клетки; каждая их клетка - колонна
var plate := -1               # какая из них горит сейчас (правило plates)
var plate_at := 0             # и когда загорится следующая
const NEVER := 1 << 30
var omen: Happening = null    # событие арены, пока оно идёт
var omens := 0                # сколько уже было
var boxes: Array = []         # контейнеры крана: Rect2i в клетках, под ними колонны
const GIANT := 1 << 30        # его бит в Core.watched
var descent: Descent = null  # зал кампании: кто в нём и что делает
var giant: Giant = null       # железный великан, пока он на поле
var tricks: Array = []        # способности на поле, см. Trick
const BANKER := 9             # черта ядра: рикошет, отскакивает от всего
const DRILLER := 10            # пробойник: летит сквозь всё, кроме борта
var blasts: Array = []        # {cells, t, by}
var items: Array = []         # {x, y, kind, t}
var drops: Array = []         # подвоз в воздухе: {c, kind, loot, t}
var changed := 0              # растёт, когда меняются ящики: сигнал картинке и ботам
var tick := 0
var players: Array[Player] = []
var cores: Array[Core] = []
var supplies := 0
var chest_hp := 0             # сколько ещё держит сундук; 0 - его нет
var duel := 0                 # тик, когда остались двое
var x0 := 0
var y0 := 0
var x1 := 15 * U
var y1 := 9 * U
## Поле: обычное 15x9 на четверых или большое 21x13 на восьмерых (правило big).
var W := 15
var H := 9
var PLAYERS := 4
var HUB := 4 * 15 + 7                            # середина поля
var STARTS: Array[Vector2i] = [Vector2i(5000, 5000), Vector2i(145000, 85000), Vector2i(145000, 5000), Vector2i(5000, 85000)]
var PRESS: Array[Vector2i] = [Vector2i(0, 0), Vector2i(1, 1), Vector2i(2, 1), Vector2i(3, 2), Vector2i(4, 2)]      # на сколько клеток сходится пол
var phase := 0
var over := false
var winner := -1
var events: Array = []
var dice := 1
static var SIN := PackedInt32Array()
var pc := false               # правила DESKTOP

static func _static_init() -> void:
	for i in N:
		SIN.append(roundi(sin(i * TAU / N) * ONE))

func _init(change := {}) -> void:
	if change.get("duel_mode", false): _duel_setup()
	elif int(change.get("big", 0)) > 0: _large(int(change.big))
	if change.get("desktop", false):
		rules.merge(DESKTOP.duplicate(true), true)
		pc = true
	for k in change:
		rules[k] = change[k]
	if change.get("duel_mode", false): rules.merge(DUEL_RULES.duplicate(true), true)
	if PLAYERS == 8 and pc:                            # углы те же, меняется только, кто в каком
		var shift := posmod(int(rules.get("spawn_shift",0)),PLAYERS)
		if shift != 0:
			var original := STARTS.duplicate()
			for i in PLAYERS: STARTS[i] = original[(i+shift)%PLAYERS]
	dice = (int(rules.seed) * 2654435761 + 12345) & 0x7fffffff
	for i in 4: roll(2)
	for i in PLAYERS:
		var p := Player.new()
		p.id = i
		p.x = STARTS[i].x
		p.y = STARTS[i].y
		p.hp = rules.hp
		p.face = angle(W * U / 2 - p.x, H * U / 2 - p.y)
		if pc and i < rules.tricks.size() and int(rules.tricks[i]) >= 0:
			p.trick = rules.tricks[i]
			if i < rules.get("spares", []).size(): p.spare = rules.spares[i]
			p.uses = rules.trick_uses
		players.append(p)
		var c := Core.new()
		c.id = i
		c.by = i
		c.x = p.x + (4000 if p.x < W * U / 2 else -4000)
		c.y = p.y
		cores.append(c)
	_build()
	if int(rules.descent) > 0: descent = Descent.new(self)

static func spawn_shift(seed_:int) -> int:
	var slot := posmod(seed_,8)
	return slot/2+(slot%2)*4 # 0,4,1,5,2,6,3,7 — чередуем семейства стартов

## Малое поле для 1 на 1. Никаких неиспользуемых слотов или призрачных ядер.
func _duel_setup() -> void:
	W = 11
	H = 7
	PLAYERS = 2
	HUB = 3 * W + 5
	x1 = W * U
	y1 = H * U
	PRESS = [Vector2i(0, 0), Vector2i(1, 1), Vector2i(2, 1), Vector2i(3, 2), Vector2i(4, 2)]
	STARTS = [Vector2i(25000, 35000), Vector2i(85000, 35000)]

## Большое поле: восемь бойцов, стен между ними нет. 1 - телефон, 21x13, 2 - компьютер, 39x23.
func _large(kind: int) -> void:
	var huge := kind == 2
	W = 39 if huge else 21
	H = 23 if huge else 13
	PLAYERS = 8
	HUB = H / 2 * W + W / 2
	x1 = W * U
	y1 = H * U
	PRESS = [Vector2i(0, 0), Vector2i(2, 1), Vector2i(4, 2), Vector2i(6, 3), Vector2i(7, 4)]
	if huge: PRESS = [Vector2i(0, 0), Vector2i(4, 2), Vector2i(8, 5), Vector2i(12, 7), Vector2i(15, 9)]
	STARTS.clear()
	for v: Vector2i in HUGE_STARTS if huge else LARGE_STARTS:
		for q: Vector2i in mirrors(v): STARTS.append(q * U + Vector2i(U / 2, U / 2))
	rules.merge((HUGE if huge else LARGE).duplicate(true), true)

## Кто ходит n-м в этот тик: никто не ходит всегда первым, ни в какой паре.
func _nth(n: int) -> int: return nth_at(tick, n)

func nth_at(t: int, n: int) -> int:
	if PLAYERS == 4: return ORDER[t % 24][n]
	return (t + n if t / PLAYERS % 2 == 0 else t + PLAYERS - n) % PLAYERS

## Разминка: выбитый возвращается в свой угол целым.
func rise(i: int) -> void:
	if players[i].alive or players[i].wreck > 0 or cores[i].hits() or (cores[i].state == HOLD and cores[i].by != i): return
	var p := Player.new()
	p.id = i
	p.x = STARTS[i].x
	p.y = STARTS[i].y
	p.hp = rules.hp
	p.face = angle(W * U / 2 - p.x, H * U / 2 - p.y)
	players[i] = p
	var c := Core.new()
	c.id = i
	c.by = i
	c.x = p.x
	c.y = p.y
	cores[i] = c
	events.append({"e": "rise", "p": i, "x": p.x, "y": p.y})

func roll(n: int) -> int:                        # свой генератор: одинаков на всех машинах
	dice = (dice * 1103515245 + 12345) & 0x7fffffff
	return (dice >> 12) % n

func mirrors(v: Vector2i) -> Array:       # клетка и её отражения, без повторов
	var out := [v]
	for q: Vector2i in [Vector2i(W - 1 - v.x, H - 1 - v.y), Vector2i(W - 1 - v.x, v.y), Vector2i(v.x, H - 1 - v.y)]:
		if not out.has(q): out.append(q)
	return out

func _shuffle(a: Array) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := roll(i + 1)
		var t = a[i]
		a[i] = a[j]
		a[j] = t

func _build() -> void:
	cells.resize(W * H)
	if rules.get("duel_mode", false):
		_build_duel()
		return
	if PLAYERS == 8:
		_build_large()
		return
	var maps: Array = ARENAS[int(rules.arena)]
	map = int(rules.map) if int(rules.map) >= 0 else roll(maps.size())
	if not rules.blocks:
		return
	for v: Vector2i in maps[map][0]:
		for q: Vector2i in mirrors(v): cells[q.y * W + q.x] = PILLAR
	for v: Vector2i in maps[map][1]:
		for q: Vector2i in mirrors(v): cells[q.y * W + q.x] = BOILER
	for half in 2:
		for v: Vector2i in maps[map][2 + half]:
			for q: Vector2i in mirrors(v): grates[q.y * W + q.x] = half
	if maps[map].size() > 4:
		for v: Vector2i in maps[map][4]:
			for q: Vector2i in mirrors(v): cells[q.y * W + q.x] = POST
	if maps[map].size() > 5:
		for v: Vector2i in maps[map][5]:
			for q: Vector2i in mirrors(v): ice[q.y * W + q.x] = true
	var hard := []                                 # кованые: в них лежит лучшее
	var soft := []
	var shared := []
	for y in 5:
		for x in 8:
			var edge: bool = rules.walls and (x == 7 or y == 4)                   # стена между четвертями: сплошная, решётки под ней закрыты
			if cells[y * W + x] != FREE or x + y < 2 or (grates.has(y * W + x) and not edge):
				continue
			if (y < 3 and x < 6 or not rules.walls) and roll(100) >= rules.fill and x + y > 2:      # пустоты только внутри четверти, у стен их нет
				continue
			var kind := GATE if edge and rules.gate > 0 else IRON if edge or (rules.gate == 0 and rules.walls and y == 3 and x < 4) or (x + y > 2 and roll(100) < rules.iron) else CRATE
			for q: Vector2i in mirrors(Vector2i(x, y)): cells[q.y * W + q.x] = kind
			(shared if edge else (hard if kind == IRON else soft)).append(Vector2i(x, y))
	_shuffle(hard)
	_shuffle(soft)
	_shuffle(shared)
	if not rules.items:
		return
	var a := [SPEED, HEAT, CHAIN, SHIELD, [SPEED, HEAT, CHAIN][roll(3)], PLATE]
	var b := [HEAT, SPEED, CHAIN]
	var spots := hard.slice(0, 4) + soft
	spots += hard.slice(4)
	for i in mini(a.size(), spots.size()):
		for q: Vector2i in mirrors(spots[i]): loot[q.y * W + q.x] = a[i]
	for i in mini(b.size(), shared.size()):
		for q: Vector2i in mirrors(shared[i]): loot[q.y * W + q.x] = b[i]

## Фиксированная геометрия дуэли: две центральные колонны, проходы вокруг, пустая линия боя.
func _build_duel() -> void:
	var maps: Array = DUEL_ARENAS[int(rules.arena)]
	map = posmod(int(rules.map), maps.size()) if int(rules.map) >= 0 else roll(maps.size())
	var rows: Array = maps[map]
	for y in rows.size():
		for x in (rows[y] as String).length():
			var sign_: String = rows[y][x]
			for q: Vector2i in mirrors(Vector2i(x, y)):
				var i := q.y * W + q.x
				match sign_:
					"#": cells[i] = PILLAR
					"O": cells[i] = BOILER
					"P": cells[i] = POST
					"s": grates[i] = 0
					"S": grates[i] = 1
					"~": ice[i] = true

## Большое поле рисуется четвертью: # колонна, O котёл, s и S решётки двух половин, P тумба, ~ лёд, _ всегда пусто, . ящик, если выпадет.
func _build_large() -> void:
	var huge := W == 39
	var maps: Array = (HUGE_ARENAS if huge else LARGE_ARENAS)[int(rules.arena)]
	map = int(rules.map) if int(rules.map) >= 0 else roll(maps.size())
	var rows: Array = maps[map]
	var hard := []
	var soft := []
	for y in rows.size():
		for x in (rows[y] as String).length():
			var v := Vector2i(x, y)
			var sign_: String = rows[y][x]
			var kind := FREE
			match sign_:
				"#": kind = PILLAR
				"O": kind = BOILER
				"P": kind = POST
			var near_start := (HUGE_STARTS if huge else LARGE_STARTS).any(func(q: Vector2i) -> bool: return absi(q.x - x) + absi(q.y - y) < 2)
			if sign_ == "x" or (sign_ == "." or sign_ == "~" and not huge) and not near_start and roll(100) < rules.fill:
				kind = IRON if roll(100) < rules.iron else CRATE
				(hard if kind == IRON else soft).append(v)
			for q: Vector2i in mirrors(v):
				var i := q.y * W + q.x
				cells[i] = kind
				if sign_ == "s" or sign_ == "S": grates[i] = 0 if sign_ == "s" else 1
				if sign_ == "~": ice[i] = true
				if sign_ == "R" and int(rules.reap) == 0: forges[i] = 0 if rules.plates.is_empty() else NEVER
	if not rules.plates.is_empty(): plate_at = rules.plates[0]
	if huge and pc:
		for q: Array in preload("res://weight/fields.gd").PLANT[int(rules.arena)][map]:
			var z: Vector2i = PLANT_SIZE[q[0]]
			for x: int in [q[1], W - q[1] - z.x]:
				for y: int in [q[2], H - q[2] - z.y]: stand([q[0], x, y])
		for q: Array in plant:                      # вокруг станка проход: станки стоят вместо ящиков, а не вдобавок
			var near := Rect2i(Vector2i(q[1], q[2]), PLANT_SIZE[q[0]]).grow(1).intersection(Rect2i(0, 0, W, H))
			for y in range(near.position.y, near.end.y): for x in range(near.position.x, near.end.x):
				if cells[y * W + x] == IRON or cells[y * W + x] == CRATE: cells[y * W + x] = FREE
		var still := func(v: Vector2i) -> bool: return cells[v.y * W + v.x] == IRON or cells[v.y * W + v.x] == CRATE
		hard = hard.filter(still)
		soft = soft.filter(still)
	_shuffle(hard)
	_shuffle(soft)
	if not rules.items: return
	var what := [SPEED, HEAT, CHAIN, SHIELD, PLATE if rules.heal_loot else SPEED, [SPEED, HEAT, CHAIN][roll(3)], SPEED, HEAT, CHAIN]
	var spots := hard.slice(0, 5) + soft
	for i in mini(mini(what.size(), int(rules.riches)), spots.size()):
		for q: Vector2i in mirrors(spots[i]): loot[q.y * W + q.x] = what[i]

## Ставит станок: под ним колонны, ящиков и ловушек больше нет.
func stand(q: Array) -> void:
	if plant.has(q): return
	plant.append(q)
	var z: Vector2i = PLANT_SIZE[q[0]]
	for y in range(q[2], q[2] + z.y): for x in range(q[1], q[1] + z.x):
		var i := y * W + x
		cells[i] = PILLAR
		for d: Dictionary in [loot, grates, forges, ice]: d.erase(i)
	changed += 1

# ---------- числа ----------
static func co(a: int) -> int: return SIN[(a + Q) & (N - 1)]

static func si(a: int) -> int: return SIN[a & (N - 1)]

static func root(v: int) -> int: return int(sqrt(float(v)))

static func per(v: int) -> int: return v * U / (100 * TPS)

static func turn(a: int) -> int: return ((a + N / 2) & (N - 1)) - N / 2   # разница углов, -N/2..N/2

## Угол вектора в делениях круга. Без atan2: таблица одна на всех машинах.
static func angle(x: int, y: int) -> int:
	var a := 0
	if y < 0 or (y == 0 and x < 0):
		a = N / 2
		x = -x
		y = -y
	if x <= 0 and y > 0:
		a += Q
		var t := x
		x = y
		y = -t
	var lo := 0
	var hi := Q
	while hi - lo > 1:
		var m := (lo + hi) >> 1
		if co(m) * y - si(m) * x >= 0: lo = m
		else: hi = m
	return (a + lo) & (N - 1)

func cell(x: int, y: int) -> int: return clampi(y / U, 0, H - 1) * W + clampi(x / U, 0, W - 1)

func mid(i: int) -> Vector2i: return Vector2i(i % W, i / W) * U + Vector2i(U / 2, U / 2)

func at(cx: int, cy: int) -> int:                # что в клетке; за бортом - колонна
	if cx < 0 or cy < 0 or cx >= W or cy >= H:
		return PILLAR
	return cells[cy * W + cx]

func empty(cx: int, cy: int) -> bool: return at(cx, cy) == FREE

static func solid(what: int) -> bool: return what == PILLAR or what == GATE or what == POST      # не ломается, ядро отскакивает

func near(p: Player, x: int, y: int, d: int) -> bool:
	return (p.x - x) * (p.x - x) + (p.y - y) * (p.y - y) < d * d

## Где ядро упрётся на отрезке: x - доля пути (больше T1 - нигде), y - ось, z - клетка или -1 для борта.
func cast(x: int, y: int, dx: int, dy: int, skip := {}) -> Vector3i:
	var best := T1 + 1
	var axis := -1
	var what := -1
	if dx != 0:
		var t := ((x1 - CR if dx > 0 else x0 + CR) - x) * T1 / dx
		if t < best and t >= -T1:
			best = maxi(t, 0)
			axis = 0
	if dy != 0:
		var t := ((y1 - CR if dy > 0 else y0 + CR) - y) * T1 / dy
		if t < best and t >= -T1:
			best = maxi(t, 0)
			axis = 1
	const E := 4700 + CR                           # дыра в полу ядру не помеха
	for cy in range(maxi(0, (mini(y, y + dy) - CR) / U), mini(H - 1, (maxi(y, y + dy) + CR) / U) + 1):
		for cx in range(maxi(0, (mini(x, x + dx) - CR) / U), mini(W - 1, (maxi(x, x + dx) + CR) / U) + 1):
			var i := cy * W + cx
			if cells[i] == FREE or cells[i] == HOLE or skip.has(i):
				continue
			var bx := cx * U + U / 2
			var by := cy * U + U / 2
			var ax := -T1 * 100
			var ex := T1 * 100
			var ay := ax
			var ey := ex
			if dx != 0:
				ax = (bx + (-E if dx > 0 else E) - x) * T1 / dx
				ex = (bx + (E if dx > 0 else -E) - x) * T1 / dx
			elif absi(x - bx) >= E:
				continue
			if dy != 0:
				ay = (by + (-E if dy > 0 else E) - y) * T1 / dy
				ey = (by + (E if dy > 0 else -E) - y) * T1 / dy
			elif absi(y - by) >= E:
				continue
			var inn := maxi(ax, ay)
			if inn >= 0 and inn < mini(ex, ey) and inn < best:
				best = inn
				axis = 0 if ax > ay else 1
				what = i
			elif inn < 0 and mini(ex, ey) > 0 and best > 0:      # уже касается блока (на дуге прижалось): отскок сразу
				var side := 0 if E - absi(x - bx) < E - absi(y - by) else 1
				if (dx * (bx - x) if side == 0 else dy * (by - y)) > 0:
					best = 0
					axis = side
					what = i
	return Vector3i(best, axis, what)

## Сила раскрутки: 1, 2 или 3.
func level(heat: int) -> int:
	return 3 if heat >= rules.steps[2] else (2 if heat >= rules.steps[1] else 1)

## Дальность броска; без силы - та, что у ядра в руках.
func reach(p: Player, power := 0) -> int:
	if p.armed > 0: return Trick.reach(self, p, p.trick)
	if power == 0: power = level(cores[p.core].heat) if p.core >= 0 else 1
	return int(rules.range[p.up[CHAIN]]) * int(rules.far[power - 1]) / 100

## Как перековка меняет бросок этой силы. Быстрый тап её не тратит.
func mark(p: Player, power: int) -> int: return BANKER if p.armed > 0 and p.trick == Trick.BANK else DRILLER if p.armed > 0 and p.trick == Trick.DRILL else -1 if p.armed > 0 else p.forge if power > 1 and (p.forge == HEAT or p.forge == CHAIN) else -1

## Прицел бойца: путь ядра с его цепью и перековкой.
func lane(p: Player, a: int, power: int) -> Dictionary: return path(p.x, p.y, a, 1 if p.armed > 0 else power, reach(p, power), 0, 0, mark(p, power), p.titan > 0 and p.armed == 0)

## Остался последний островок: ядра раскручиваются вдвое быстрее, бой не должен затянуться.
func final() -> bool: return phase == PRESS.size() - 1

## Компьютер: чем дольше стоят двое, тем быстрее замах. Каждые десять секунд на десятую часть, до полутора раз.
func heat_rate() -> int:
	if pc: return 100 + mini(50, (tick - duel) / (10 * TPS) * 10 if duel > 0 else 10 * phase if PLAYERS == 2 else 0)
	return 200 if final() else (150 if duel > 0 else 100)

## Горячее не бывает.
func cap() -> int: return maxi(FULL, int(rules.steps[2]))

func _bounces(trait_: int) -> int: return Trick.BANKS if trait_ == BANKER else 0 if trait_ == HEAT or trait_ == DRILLER else int(rules.bounces) + int(trait_ == CHAIN)

## Куда улетит ядро: {pts, crates}. Тот же расчёт, что и в полёте. Каждый ящик забирает единицу силы.
func path(x: int, y: int, a: int, power: int, length: int, bounced := 0, posts := 0, trait_ := -1, big := false) -> Dictionary:
	var from_ := a
	var power0 := power
	var bounced0 := bounced
	var posts0 := posts
	var pts := PackedVector2Array([Vector2(x, y)])
	var springs: Array[int] = []
	var skip := whole().duplicate() if trait_ == DRILLER else {}
	var dent := -1
	var dx := co(a) * length / ONE
	var dy := si(a) * length / ONE
	for n in 12:
		var h := cast(x, y, dx, dy, skip)
		if h.x > T1:
			x += dx
			y += dy
			break
		x += dx * h.x / T1
		y += dy * h.x / T1
		dx -= dx * h.x / T1
		dy -= dy * h.x / T1
		var bank := trait_ == BANKER and (h.z < 0 or cells[h.z] != CHEST)      # рикошет отскакивает и от ящиков
		if bank: pass
		elif h.z >= 0 and (cells[h.z] == CRATE or cells[h.z] == IRON and (power > 1 or big)):
			if not big: power -= 1 if cells[h.z] == CRATE else 2
			skip[h.z] = true
			if power <= 0: break
			continue
		elif h.z >= 0 and cells[h.z] == IRON:              # силы 1 хватит только сорвать оковы
			dent = h.z
			break
		elif h.z >= 0 and not solid(cells[h.z]): break
		var spring: bool = h.z >= 0 and cells[h.z] == POST and posts < rules.post_max
		if spring: posts += 1
		else: bounced += 1
		if bounced > _bounces(trait_): break
		if spring: springs.append(pts.size())
		pts.append(Vector2(x, y))
		a = (N / 2 - a if h.y == 0 else -a) & (N - 1)
		if spring:
			dx = co(a) * int(rules.post) / ONE
			dy = si(a) * int(rules.post) / ONE
		elif h.y == 0: dx = -dx
		else: dy = -dy
	pts.append(Vector2(x, y))
	var out := {"pts": pts, "springs": springs, "crates": [] if trait_ == DRILLER else skip.keys(), "power": power, "dent": dent}
	if threading or tricks.is_empty(): return out
	var door := Trick.through(self, pts, length)
	if door.is_empty(): return out
	threading = true                                # дорожка кончается в люке, дальше идёт из другого
	out = path(int(pts[0].x), int(pts[0].y), from_, power0, int(door.gone), bounced0, posts0, trait_, big)
	out["then"] = path(door.to.x, door.to.y, door.a, maxi(1, int(out.power)), int(door.left), 0, 0, trait_, big).pts
	threading = false
	return out

var threading := false
var all_ := {}
## Все клетки: пробойнику ни одна не помеха.
func whole() -> Dictionary:
	if all_.is_empty(): for i in cells.size(): all_[i] = true
	return all_

# ---------- ход матча ----------
func step(inp: Array) -> void:
	events.clear()
	tick += 1
	_press()
	for n in PLAYERS:
		var p := players[_nth(n)]
		if p.alive:
			_player(p, inp[p.id])
		else: _wreck(p)
	_apart()
	for c in cores:
		_core(c)
	_clash()
	for c in cores:
		if c.hits(): _touch(c)
	Trick.step(self)
	_window()
	_boil()
	_steam()
	_mend()
	_items()
	_supply()
	_gates()
	_chest()
	_colossus()
	_omen()
	_duel()
	if descent != null: descent.step(self)
	_end()

## Крайние плиты краснеют за три секунды и падают разом. Ядра дальше отскакивают от кромки целого пола.
func _press() -> void:
	if phase >= PRESS.size() - 1: return
	var t: int = int(rules.press[phase]) * TPS
	if tick == t - WARN: events.append({"e": "warn", "n": phase + 1})
	if tick == t + 1: _ruin()
	if tick < t + MOVE: return
	phase += 1
	events.append({"e": "press"})

func inside(x: int, y: int) -> bool: return x > x0 and x < x1 and y > y0 and y < y1

func _ruin() -> void:
	var gone := []
	var was := Rect2i(x0, y0, x1 - x0, y1 - y0)
	var v: Vector2i = PRESS[phase + 1]
	x0 = v.x * U
	y0 = v.y * U
	x1 = W * U - x0
	y1 = H * U - y0
	for i in cells.size():
		var m := mid(i)
		if inside(m.x, m.y) or not was.has_point(m): continue
		gone.append(i)
		if cells[i] == CRATE or cells[i] == IRON: events.append({"e": "crush", "x": m.x, "y": m.y})
		if cells[i] != FREE: _clear(i)
		loot.erase(i)
		grates.erase(i)
		woken.erase(i)
		forges.erase(i)
		ice.erase(i)
	changed += 1
	items = items.filter(func(it): return inside(it.x, it.y))
	events.append({"e": "ruin", "cells": gone})
	for c in cores:                                # ядро не падает: его держит цепь
		if c.state == HOLD or c.state == HOME: continue
		if inside(c.x, c.y):                       # у самой кромки: дальше отскочит от неё
			_inside(c)
			continue
		if players[c.id].alive: _snap(c)
		else: c.state = LIE
	for p in players:
		if inside(p.x, p.y): continue
		if p.alive: _plunge(p)
		elif p.wreck > 0: _sunk(p)

## Плита ушла из-под ног: одно деление, и цепь вытаскивает на ближайшую целую клетку. Кого только что ударили, того щадит.
func _plunge(p: Player, thrown := false) -> void:
	p.pull = 0
	p.hook = false
	p.dash = 0
	p.ramming = false
	p.grab = 0
	p.kx = 0
	p.ky = 0
	if thrown or p.safe == 0 or tick - p.struck > rules.safe_full: _hit(p, p.shover if tick - p.shoved < 90 else -1, 1 if thrown else rules.trap_dmg, "fall", 0, 0, p.x, p.y)
	if not p.alive:                                # тело ушло вниз вместе с плитой
		_sunk(p)
		return
	if p.core >= 0:
		var c := cores[p.core]
		p.core = -1
		p.aim = -1
		p.late = false
		if c.id == p.id: c.state = HOME
		else: _land(c)
	var best := 1 << 40
	for i in cells.size():
		var m := mid(i)
		if cells[i] != FREE or not inside(m.x, m.y): continue
		var d := (m.x - p.x) * (m.x - p.x) + (m.y - p.y) * (m.y - p.y)
		if d < best:
			best = d
			p.dx = m.x
			p.dy = m.y
	p.fall = rules.fall
	p.safe = maxi(p.safe, p.fall + 30)

func _sunk(p: Player) -> void:
	p.wreck = 0
	events.append({"e": "wreck", "p": p.id, "x": p.x, "y": p.y, "deep": true})

func _haul(p: Player) -> void:
	p.vx = (p.dx - p.x) / p.fall
	p.vy = (p.dy - p.y) / p.fall
	p.x += p.vx
	p.y += p.vy
	p.fall -= 1

func _clear(i: int) -> void:
	if not boxes.is_empty():                       # контейнер рушится целиком
		for r: Rect2i in boxes.duplicate():
			if not r.has_point(Vector2i(i % W, i / W)): continue
			boxes.erase(r)
			for y in range(r.position.y, r.end.y):
				for x in range(r.position.x, r.end.x): if cells[y * W + x] == PILLAR: cells[y * W + x] = FREE
	cells[i] = FREE
	lit.erase(i)
	changed += 1

# ---------- боец ----------
## Ввод: [ход x, ход y, держит бросок, угол прицела, отбор, к ядру, рывок]
func _player(p: Player, inp: Array) -> void:
	if pc:
		_fighter(p, inp)
		return
	p.safe = maxi(0, p.safe - 1)
	p.grab_cd = maxi(0, p.grab_cd - 1)
	p.open = maxi(0, p.open - 1)
	p.pull_cd = maxi(0, p.pull_cd - 1)
	p.tied = maxi(0, p.tied - 1)
	p.dash_cd = maxi(0, p.dash_cd - 1)
	var held: bool = inp[2] > 0 and p.open == 0
	var sx := clampi(inp[0], -100, 100)
	var sy := clampi(inp[1], -100, 100)
	var l := root(sx * sx + sy * sy)
	if l > 100:
		sx = sx * 100 / l
		sy = sy * 100 / l
	if p.fall > 0:
		_haul(p)
		p.down = held
		return
	if inp.size() > 5 and inp[5] > 0 and can_pull(p): p.hook = true
	if p.hook: _hook(p)
	if p.pull > 0:
		_reel(p, held)
		p.down = held
		return
	if inp.size() > 6 and inp[6] > 0 and can_dash(p): _dash(p, angle(sx, sy) if l > 20 else p.face)
	if held and not p.down and not p.hook: _button(p)
	elif held and p.core < 0 and not p.hook and cores[p.id].state == HOME: _hold(p, cores[p.id])      # удар выбил ядро, а кнопку держишь: раскрутка с начала
	if p.core >= 0:
		var loose := p.down and not held
		if held and not p.late: p.aim = inp[3]
		elif loose and inp[3] == CANCEL: _cancel(p)
		elif loose and p.aim < 0 and p.core == p.id and not (p.quick and cores[p.core].wound < rules.tap): _cancel(p)      # держал, но не тянул: передумал
		elif p.down or p.late:
			if loose and p.aim < 0 and p.core == p.id: p.aim = _auto(p)
			p.late = cores[p.core].wound < rules.wind
			if not p.late: _throw(p, false)
	p.down = held
	if inp[4] > 0 and p.dash == 0: _grab(p)
	var v: int = per(rules.walk) * rules.run_up[p.up[SPEED]] / 100
	if p.core >= 0: v = v * int(rules.carry) / 100
	if p.tied > 0: v = v * int(rules.tied) / 100
	if p.open > 0: v = v * 25 / 100
	var ox := p.x
	var oy := p.y
	if p.dash > 0: _rush(p)
	else:
		if p.kx != 0 or p.ky != 0: _flung(p)
		_glide(p, sx * v / 100, sy * v / 100, l > 20)
	if l > 20:
		p.face = angle(sx, sy)
	if p.grab > 0 and p.core < 0 and inp[3] >= 0 and not held: p.face = inp[3]      # мышь: отбираешь то, на что смотрит курсор
	p.vx = p.x - ox
	p.vy = p.y - oy

# ---------- боец на компьютере ----------
## Порядок: таймеры, намерения, цепь, рывок, руки, отбор, ноги, взгляд.
## Нажатие не теряется: сделанное чуть раньше срока ждёт rules.buffer тиков, а удержанная кнопка - сколько нужно.
func _fighter(p: Player, inp: Array) -> void:
	p.safe = maxi(0, p.safe - 1)
	p.grab_cd = maxi(0, p.grab_cd - 1)
	p.open = maxi(0, p.open - 1)
	p.pull_cd = maxi(0, p.pull_cd - 1)
	p.tied = maxi(0, p.tied - 1)
	p.dash_cd = maxi(0, p.dash_cd - 1)
	p.recover = maxi(0, p.recover - 1)
	p.bare = maxi(0, p.bare - 1)
	p.hurled = maxi(0, p.hurled - 1)
	p.pinned = maxi(0, p.pinned - 1)
	p.gap = maxi(0, p.gap - 1)
	if p.core != p.id: p.heated = maxi(0, p.heated - 1)      # замах начат вовремя - останется быстрым до броска
	if p.wear > 0 and p.grab == 0:
		p.wear_t -= 1
		if p.wear_t <= 0:
			p.wear -= 1
			p.wear_t = int(rules.guard_mend)
	if p.tired > 0:
		p.tired -= 1
		if p.tired == 0: events.append({"e": "rested", "p": p.id, "x": p.x, "y": p.y})
	if p.titan > 0:
		p.titan -= 1
		if p.titan == 0: events.append({"e": "titan_off", "p": p.id, "x": p.x, "y": p.y})
	Trick.tick(self, p, inp)
	p.trick_slow = not tricks.is_empty() and Trick.sticky(self, p)
	var own := cores[p.id]
	var held: bool = inp[2] > 0
	var loose: bool = p.down and not held
	var look: int = inp[3]
	var sx := clampi(inp[0], -100, 100)
	var sy := clampi(inp[1], -100, 100)
	var l := root(sx * sx + sy * sy)
	if l > 100:
		sx = sx * 100 / l
		sy = sy * 100 / l
	p.dash_t = int(rules.buffer) if inp[6] > 0 else maxi(0, p.dash_t - 1)
	p.pull_t = int(rules.buffer) if inp[5] > 0 else maxi(0, p.pull_t - 1)
	if held and not p.down:                        # что человек имел в виду, решает миг нажатия: ядро у ног - замах, ядро в поле - вернуть
		p.want = 2 if p.late and p.core >= 0 or p.core < 0 and own.by == p.id and own.state != HOME else 1
		p.want_t = rules.buffer
	elif not held: p.want_t = maxi(0, p.want_t - 1)
	if held or loose: p.want_aim = look
	if look == CANCEL or p.want_t == 0: p.want = 0
	p.down = held
	if rules.block and inp[4] > 0 and p.core == p.id:      # поднял блок - замах брошен, даже если кнопку удара отпустил в тот же миг
		_cancel(p, "guard")
		p.recover = maxi(p.recover, int(rules.feint_cost))
		p.fake = tick if incoming(p, 40) < 0 else -99      # в тебя уже летит ядро - это не обман, а попытка поймать: цена обычная
		p.want = 0
		held = false
		loose = false
	if p.fall > 0:
		_haul(p)
		return
	if Trick.tugged(self, p): return
	if p.pull_t > 0 and can_pull(p):
		p.pull_t = 0
		p.hook = true
	if p.hook: _hook(p)
	if p.pull > 0:
		_reel(p, held)
		return
	if p.dash_t > 0 and can_dash(p):
		p.dash_t = 0
		_dash(p, angle(sx, sy) if l > 20 else (look if look >= 0 else p.face))
	if p.core < 0 and p.recover == 0 and p.dash == 0 and p.grab == 0 and p.open == 0 and not p.hook and p.casting == 0 and p.mirror == 0:
		if p.want == 2 and own.by == p.id and own.stuck == 0 and (own.state == FLY or own.state == LIE or own.state == DRAG and not own.snap):
			_yank(p, own)
			p.want = 0
		elif own.state == HOME and (held or p.want == 1):
			_hold(p, own)
			p.want = 0
			if not held:                           # короткий щелчок: замах доиграет сам и бросит туда, куда щёлкнули
				p.aim = p.want_aim if p.want_aim >= 0 else p.face
				p.late = true
	if p.core >= 0:
		if held and not p.late:
			if look >= 0: p.aim = look
		elif look == CANCEL: _cancel(p)
		elif loose or p.late:
			if loose: p.aim = look if look >= 0 else p.face
			p.late = cores[p.core].wound < int(rules.wind) or p.dash > 0 or p.open > 0      # из рывка не бросают: полетит, как только он кончится
			if not p.late: _throw(p, false)
	if inp[4] > 0 and p.dash == 0:
		if p.core == p.id and p.grab_cd == 0: _cancel(p, "guard")         # бросил замах ради блока
		_grab(p)
	elif p.grab > 0 and p.punch == 0 and p.grab <= int(rules.grab) - int(rules.precision_ticks): _idle(p)      # отпустил: стойка опускается, но не раньше, чем кончится миг перехвата
	if inp[4] == 2 and p.grab > 0 and p.punch == 0: p.punch = rules.bash[0]
	if p.punch > 0:
		p.punch -= 1
		if p.punch == 0 and p.grab > 0: _bash(p)
	var v: int = per(rules.walk) * int(rules.run_up[p.up[SPEED]]) / 100
	var pace: int = 100 if p.core < 0 else rules.carry if p.core != p.id or cores[p.core].heat < int(rules.steps[1]) else mini(rules.carry, rules.carry_full)      # помехи не перемножаются: действует самая сильная
	if p.tied > 0: pace = mini(pace, int(rules.tied))
	if p.recover > 0: pace = mini(pace, int(rules.recover_walk))
	if p.grab > 0: pace = mini(pace, int(rules.guard_walk))
	if p.open > 0: pace = mini(pace, int(rules.open_walk))
	if p.tired > 0: pace = mini(pace, int(rules.tire_walk))
	if p.casting > 0: pace = mini(pace, 40)
	if p.trick_slow: pace = mini(pace, Trick.TAR_WALK)
	if p.snared > 0: pace = 0
	if p.titan > 0: pace = pace * int(rules.titan[2]) / 100
	v = v * pace / 100
	var ox := p.x
	var oy := p.y
	if p.dash > 0:
		_rush(p)
		if p.dash == 0:                              # из рывка выходит бегом, а не встаёт
			var d := maxi(1, root(p.dx * p.dx + p.dy * p.dy))
			p.ix = p.dx * per(rules.walk) * 16 / d
			p.iy = p.dy * per(rules.walk) * 16 / d
	else:
		if p.kx != 0 or p.ky != 0: _flung(p)
		_run(p, sx * v / 100, sy * v / 100, l > 20)
	if look >= 0: p.face = look                      # смотрит туда, куда целится, а не туда, куда бежит
	elif l > 20: p.face = angle(sx, sy)
	p.vx = p.x - ox
	p.vy = p.y - oy

## Бег: разгон и остановка за считанные тики, разворот почти сразу. На льду скользят, как все.
func _run(p: Player, dx: int, dy: int, led: bool) -> void:
	if ice.has(cell(p.x, p.y)):
		_glide(p, dx, dy, led)
		return
	if int(rules.turn) > 0:
		_heave(p, dx * 16, dy * 16, led)
		return
	if p.ix * dx < 0: p.ix /= 3
	if p.iy * dy < 0: p.iy /= 3
	var ex := dx * 16 - p.ix
	var ey := dy * 16 - p.iy
	var e := root(ex * ex + ey * ey)
	var a := per(rules.walk) * 16 / int(rules.spurt if led else rules.brake)
	if e > a:
		ex = ex * a / e
		ey = ey * a / e
	p.ix += ex
	p.iy += ey
	if p.ix != 0 or p.iy != 0: _walk(p, p.ix / 16, p.iy / 16)

## Бег с весом (компьютер): трогается сразу, полный ход набирает постепенно, в разворот сперва гасит прежний ход.
func _heave(p: Player, tx: int, ty: int, led: bool) -> void:
	var top := per(rules.walk) * 16
	var now := root(p.ix * p.ix + p.iy * p.iy)
	var a := top / int(rules.brake)
	if led:
		a = top / int(rules.turn)
		if p.ix * tx + p.iy * ty >= 0:
			a = top / int(rules.spurt)
			a += a * int(rules.kick) * maxi(0, top - now) / (top * 100)
	if p.core >= 0 or p.tied > 0: a = a * int(rules.load) / 100
	var ex := tx - p.ix
	var ey := ty - p.iy
	var e := root(ex * ex + ey * ey)
	if e > a:
		ex = ex * a / e
		ey = ey * a / e
	p.ix += ex
	p.iy += ey
	if p.ix == 0 and p.iy == 0: return
	var x := p.x
	var y := p.y
	_walk(p, p.ix / 16, p.iy / 16)
	if p.x == x and absi(p.ix) > 320: p.ix = 0          # упёрся в ящик: ход в эту сторону погас
	if p.y == y and absi(p.iy) > 320: p.iy = 0

# ---------- рывок ----------
func can_dash(p: Player) -> bool: return p.alive and p.dash_cd == 0 and p.dash == 0 and p.open == 0 and p.pull == 0 and p.tied == 0 and p.grab == 0 and p.fall == 0 and p.snared == 0 and p.tug == 0 and p.casting == 0 and p.borne == 0 and p.rush == 0

## Короткий бросок телом: пока летишь, ядра проходят сквозь, и гасит то, что несёт после удара.
func _dash(p: Player, a: int) -> void:
	if pc and p.core == p.id and level(cores[p.core].heat) >= 2:      # сильный замах под неуязвимостью не пронести: замах начнётся заново
		cores[p.core].heat = 0
		cores[p.core].over = 0
		events.append({"e": "damp", "p": p.id, "x": p.x, "y": p.y})
	p.dash = rules.dash
	p.dash_cd = rules.dash_cd
	p.dx = co(a) * per(rules.dash_v) / ONE
	p.dy = si(a) * per(rules.dash_v) / ONE
	p.kx = 0
	p.ky = 0
	p.ix = 0
	p.iy = 0
	p.face = a
	p.rammed = []
	p.safe = maxi(p.safe, p.dash + 2)
	p.hook = false
	p.leapt = p.fall > 0
	events.append({"e": "dash", "p": p.id, "x": p.x, "y": p.y, "a": a, "ram": p.forge == SPEED, "air": p.fall > 0})
	if p.forge == SPEED: _spend(p)

## Между ящиками рывок сворачивает в проход так же, как обычный шаг. Таран простые и кованые ящики проламывает.
func _rush(p: Player) -> void:
	p.dash -= 1
	var gone := Vector2i(p.x, p.y)
	for s in 2:
		if p.ramming: _smash(p, p.x + p.dx / 2, p.y + p.dy / 2)
		_walk(p, p.dx / (4 if p.trick_slow else 2), p.dy / (4 if p.trick_slow else 2))
	if p.ramming: _barge(p)
	_trip(p, gone.x, gone.y)
	if p.dash == 0: p.ramming = false

func _smash(p: Player, x: int, y: int) -> void:
	for cy in [(y - BR) / U, (y + BR - 1) / U]:
		for cx in [(x - BR) / U, (x + BR - 1) / U]:
			if at(cx, cy) == CRATE or at(cx, cy) == IRON: _break(cy * W + cx, p.id)

## Таран: сбить всех, в кого влетел. На компьютере его останавливает поднятый щит, а последнее деление он не снимает.
func _barge(p: Player) -> void:
	for q in players:
		if q.id == p.id or not q.alive or q.safe > 0 or p.rammed.has(q.id) or not near(q, p.x, p.y, 2 * PR + 1200): continue
		p.rammed.append(q.id)
		var v := maxi(1, root(p.dx * p.dx + p.dy * p.dy))
		var at_x := (p.x + q.x) / 2
		var at_y := (p.y + q.y) / 2
		if int(rules.ram_held) > 0 and q.grab > 0 and absi(turn(angle(p.x - q.x, p.y - q.y) - q.face)) <= int(rules.grab_cone):
			events.append({"e": "ram_stop", "p": q.id, "q": p.id, "x": at_x, "y": at_y})
			_strain(q, int(rules.ram_held), p.id)
			p.dash = 0
			p.ramming = false
			p.open = maxi(p.open, int(rules.ram_open))
			return
		var hurt := mini(int(rules.ram_power), q.hp - 1) if rules.ram_spare else int(rules.ram_power)
		if hurt > 0: _hit(q, p.id, hurt, "ram", p.dx * 1000 / v, p.dy * 1000 / v, at_x, at_y)
		else:                                        # держался на последнем: таран только сносит
			q.kx = p.dx * 2
			q.ky = p.dy * 2
			q.shover = p.id
			q.shoved = tick
			q.safe = maxi(q.safe, 30)
			events.append({"e": "ram_soft", "p": q.id, "by": p.id, "x": q.x, "y": q.y})

## Одно применение перековки. Кончились - усиление снова на второй ступени, и его можно докачать ещё раз.
func _spend(p: Player) -> void:
	if p.forge == SPEED: p.ramming = true
	p.charge -= 1
	if p.charge > 0: return
	events.append({"e": "spent", "p": p.id, "kind": p.forge})
	if rules.forge: p.up[p.forge] = 2
	p.forge = -1

## Ход. На льду скорость не меняется сразу: разгоняешься и тормозишь скольжением.
func _glide(p: Player, dx: int, dy: int, led: bool) -> void:
	var fx := dx
	var fy := dy
	if ice.has(cell(p.x, p.y)):
		var k: int = rules.ice_push if led and p.core < 0 else rules.ice_glide
		dx = dx * int(rules.ice_run) / 100 * 16
		dy = dy * int(rules.ice_run) / 100 * 16
		var l := root(dx * dx + dy * dy)
		if led and l > 0:                            # вбок от стика гаснет втрое быстрее: можно свернуть в проход
			var side := (p.ix * -dy + p.iy * dx) / l
			p.ix -= side * -dy / l * 2 * k / 100
			p.iy -= side * dx / l * 2 * k / 100
		p.ix += (dx - p.ix) * k / 100
		p.iy += (dy - p.iy) * k / 100
	else:
		p.ix = dx * 16
		p.iy = dy * 16
	if absi(p.ix) < 160 and not led: p.ix = 0
	if absi(p.iy) < 160 and not led: p.iy = 0
	var ox := p.x
	var oy := p.y
	_walk(p, p.ix / 16, p.iy / 16)
	if led and (p.ix != 0 or p.iy != 0) and (p.x == ox if absi(fx) > absi(fy) else p.y == oy): _walk(p, fx, fy)      # упёрся в угол: обходит обычным шагом, а не скольжением с нуля
	if absi(p.x - ox) * 2 < absi(p.ix / 16): p.ix = (p.x - ox) * 16      # упёрся: скольжение погасло
	if absi(p.y - oy) * 2 < absi(p.iy / 16): p.iy = (p.y - oy) * 16

## Сбитый летит: простые ящики проламывает собой, об остальное ударяется.
func _flung(p: Player) -> void:
	var v := root(p.kx * p.kx + p.ky * p.ky)
	var n := v / 1500 + 1
	for s in n:
		var dx := p.kx / n
		var dy := p.ky / n
		for axis in 2:
			var x := p.x + (dx if axis == 0 else 0)
			var y := p.y + (dy if axis == 1 else 0)
			if x == p.x and y == p.y: continue
			var side := x < x0 + BR or x > x1 - BR or y < y0 + BR or y > y1 - BR
			if not side and _blocked(x, y) and not _blocked(p.x, p.y): side = not _ram(p, x, y, axis)
			if not side:
				p.x = x
				p.y = y
				continue
			if _over_hole(x, y) and p.alive and p.fall == 0:
				p.kx = 0
				p.ky = 0
				_plunge(p, true)
				return
			if absi(p.kx if axis == 0 else p.ky) > 900:
				events.append({"e": "slam", "p": p.id, "x": p.x, "y": p.y, "dx": signi(p.kx) if axis == 0 else 0, "dy": signi(p.ky) if axis == 1 else 0, "v": v})
				if p.hurled > 0 and p.alive: _pin(p)
			if axis == 0:
				p.kx = -p.kx / 5
				dx = 0
			else:
				p.ky = -p.ky / 5
				dy = 0
	var k := 93 if ice.has(cell(p.x, p.y)) else 86      # по льду летит вдвое дальше
	p.kx = p.kx * k / 100
	p.ky = p.ky * k / 100
	if absi(p.kx) + absi(p.ky) < 40:
		p.kx = 0
		p.ky = 0
		p.ram = 0

## Впечатало в стену: миг стоит как вкопанный, и сквозь передышку проходит один лёгкий удар.
func _pin(p: Player) -> void:
	p.hurled = 0
	p.pinned = rules.pin[1]
	p.open = maxi(p.open, int(rules.pin[0]))
	if p.shover >= 0: players[p.shover].pins += 1
	events.append({"e": "pin", "p": p.id, "by": p.shover, "x": p.x, "y": p.y})

## Можно ли сейчас ранить: передышка кончилась или впечатан.
## Открыт: поверил финту, потерял щит, промахнулся, или его шатает. Сильный по нему бьёт на одно больше, смертельный - в полную силу.
func exposed(p: Player) -> bool: return p.gap > 0 or p.tied > 0 or p.open > 0 or p.snared > 0
## Сколько снимет бросок такой силы.
func bite(power: int, open_: bool) -> int:
	var n: int = rules.hurt[power - 1]
	if power == 3: return n if open_ or int(rules.finish) == 0 else int(rules.finish)
	return n + int(rules.pay) if power == 2 and open_ else n
func bare(p: Player) -> bool: return p.safe == 0 or p.pinned > 0

## Подножка: рывок через чужую цепь, которая уже лежит натянутой. Свежий след летящего ядра не считается, иначе уйти рывком от броска было бы нельзя.
func _trip(p: Player, ox: int, oy: int) -> void:
	if int(rules.trip) == 0 or p.ramming or p.leapt or p.dash <= 0: return
	var i := chain_at(p.id, ox, oy, p.x, p.y)
	if i < 0: return
	p.dash = 0
	p.safe = 0
	p.ix = 0
	p.iy = 0
	p.open = maxi(p.open, int(rules.trip))
	players[i].trips += 1
	events.append({"e": "trip", "p": p.id, "by": i, "x": p.x, "y": p.y})

## Чью натянутую цепь пересечёт отрезок; -1 - ничью. Хозяин, которого цепь держит за промах, никого не остановит.
func chain_at(id: int, ox: int, oy: int, nx: int, ny: int) -> int:
	for c in cores:
		if not trippy(c) or c.id == id: continue
		var q := players[c.id]
		var dx := c.x - q.x
		var dy := c.y - q.y
		var d := root(dx * dx + dy * dy)
		var s1 := dx * (oy - q.y) - dy * (ox - q.x)
		var s2 := dx * (ny - q.y) - dy * (nx - q.x)
		if s1 >= 0 and s2 >= 0 or s1 < 0 and s2 < 0: continue
		var along := (dx * (nx - q.x) + dy * (ny - q.y)) / d
		if along >= TAUT[0] and along <= d - TAUT[1]: return c.id
	return -1

const TAUT := [8000, 13000]                      # столько у самого хозяина и у ядра цепь не считается
## Об эту цепь сейчас споткнутся.
func trippy(c: Core) -> bool:
	if int(rules.trip) == 0 or c.by != c.id or c.state != FLY and c.state != LIE: return false
	var q := players[c.id]
	return q.alive and q.tied == 0 and q.core < 0 and not near(q, c.x, c.y, TAUT[0] + TAUT[1] + 1000)

## Край тела над дырой в полу?
func _over_hole(x: int, y: int) -> bool:
	for cy in [(y - BR) / U, (y + BR - 1) / U]:
		for cx in [(x - BR) / U, (x + BR - 1) / U]:
			if at(cx, cy) == HOLE: return true
	return false

## Боец влетает в то, что стоит в клетке. true - проломил, дорога открыта.
func _ram(p: Player, x: int, y: int, axis: int) -> bool:
	for turn_ in 2:                                # тело может зацепить два ящика сразу
		var best := -1
		var near_ := 1 << 30
		for cy in [(y - BR) / U, (y + BR - 1) / U]:
			for cx in [(x - BR) / U, (x + BR - 1) / U]:
				if empty(cx, cy): continue
				var off := absi(cy * U + U / 2 - y) if axis == 0 else absi(cx * U + U / 2 - x)
				if off < near_:
					near_ = off
					best = cy * W + cx
		if best < 0: return true
		var by := p.shover if tick - p.shoved < 90 else -1
		if cells[best] == IRON and p.ram > 0:          # кованый держит, но оковы слетают
			p.ram = 0
			cells[best] = CRATE
			changed += 1
			var m := mid(best)
			events.append({"e": "dent", "p": by, "x": m.x, "y": m.y})
			return false
		if cells[best] != CRATE or p.ram <= 0: return false
		p.ram -= 1
		_break(best, by)
		p.kx = p.kx * 85 / 100
		p.ky = p.ky * 85 / 100
	return not _blocked(x, y)

## Выбитый: тело ещё летит и ломает, на исход боя не влияет.
func _wreck(p: Player) -> void:
	if p.wreck <= 0: return
	p.wreck -= 1
	_flung(p)
	if absi(p.kx) + absi(p.ky) < 350: p.wreck = 0
	if p.wreck == 0: events.append({"e": "wreck", "p": p.id, "x": p.x, "y": p.y})

## Бой решён, но последний сбитый ещё не долетел.
func coast() -> bool:
	events.clear()
	if not players.any(func(p): return p.wreck > 0): return false
	for p in players: _wreck(p)
	return true

func _blocked(x: int, y: int) -> bool:
	for cy in [(y - BR) / U, (y + BR - 1) / U]:
		for cx in [(x - BR) / U, (x + BR - 1) / U]:
			if not empty(cx, cy): return true
	return false

## Ход между ящиками. Упёрся углом - сам соскальзывает в ближайший проход.
func _walk(p: Player, dx: int, dy: int) -> void:
	var x := clampi(p.x + dx, x0 + BR, x1 - BR)
	var y := p.y
	var hx := _blocked(x, y)
	if hx and not _blocked(p.x, y):
		x = p.x
	p.x = x
	y = clampi(p.y + dy, y0 + BR, y1 - BR)
	var hy := _blocked(x, y)
	if hy and not _blocked(x, p.y):
		y = p.y
	p.y = y
	if hx and absi(dx) > absi(dy):
		p.y += _lane(p.x / U, p.y, signi(dx), absi(dx), false)
	elif hy and absi(dy) > absi(dx):
		p.x += _lane(p.y / U, p.x, signi(dy), absi(dy), true)
	if _blocked(p.x, p.y) or p.x < x0 + BR or p.x > x1 - BR or p.y < y0 + BR or p.y > y1 - BR:
		_free(p)

func _lane(along: int, side: int, way: int, v: int, turn: bool) -> int:
	var k := side / U
	var off := side - k * U - U / 2
	for lane: int in [k, k + signi(off)]:
		var ahead := empty(lane, along + way) if turn else empty(along + way, lane)
		var here := empty(lane, along) if turn else empty(along, lane)
		if ahead and here:
			return clampi(lane * U + U / 2 - side, -v, v)
	return 0

## Зажало бортом: ящик, в который вдавило, ломается, и боец выходит в ближайшую свободную клетку.
func _free(p: Player) -> void:
	var in_ := cell(clampi(p.x, x0 + BR, x1 - BR), clampi(p.y, y0 + BR, y1 - BR))
	if cells[in_] == CRATE or cells[in_] == IRON: _break(in_, -1)
	elif cells[in_] == BOILER or cells[in_] == LIT: _clear(in_)
	var best := 1 << 40
	var to := Vector2i(p.x, p.y)
	for i in cells.size():
		var m := mid(i)
		if cells[i] != FREE or m.x < x0 or m.x > x1 or m.y < y0 or m.y > y1:
			continue
		var d := (m.x - p.x) * (m.x - p.x) + (m.y - p.y) * (m.y - p.y)
		if d < best:
			best = d
			to = m
	p.x += clampi(to.x - p.x, -700, 700)
	p.y += clampi(to.y - p.y, -700, 700)

func _apart() -> void:
	for i in PLAYERS:
		for j in range(i + 1, PLAYERS):
			var a := players[i]
			var b := players[j]
			if not a.alive or not b.alive or a.dash > 0 or b.dash > 0 or a.fall > 0 or b.fall > 0 or not near(a, b.x, b.y, 2 * PR + a.wide + b.wide):
				continue
			var dx := b.x - a.x
			var dy := b.y - a.y
			var d := maxi(1, root(dx * dx + dy * dy))
			var k := (2 * PR + a.wide + b.wide - d) / 2 + 1
			_walk(a, -dx * k / d, -dy * k / d)
			_walk(b, dx * k / d, dy * k / d)

# ---------- бросок ----------
func _button(p: Player) -> void:
	if p.core >= 0:                                # отобранное уже в руках: осталось прицелиться
		return
	var c := cores[p.id]
	match c.state:
		HOME:
			_hold(p, c)
			p.quick = true
		FLY, LIE:
			if c.by == p.id and c.stuck == 0: _yank(p, c)      # рывок сразу по нажатию

## Прогноз по текущим позициям. Повторяет шаги _return и учитывает конец неуязвимости.
func yank_targets(c: Core) -> Array[int]:
	var targets: Array[int] = []
	var owner := players[c.id]
	if not owner.alive or owner.core >= 0 or owner.hook or owner.pull > 0 or owner.open > 0 or owner.tied > 0 or owner.down: return targets
	if c.by != c.id or c.stuck > 0 or c.state not in [FLY, LIE]: return targets
	var x := c.x
	var y := c.y
	var v := per(rules.back) * int(rules.back_up[owner.up[CHAIN]]) / 100
	if v < 2: return targets
	for step_idx in range(1, (W + H) * U / (v - 1) + 2):
		var dx := owner.x - x
		var dy := owner.y - y
		var d := root(dx * dx + dy * dy)
		if d < 6000 + v: break
		x += dx * v / d
		y += dy * v / d
		for q in players:
			if q.id == c.id or not q.alive or q.id in targets: continue
			if q.grab >= step_idx and near(q, x, y, CR + PR + q.wide + int(rules.grab_reach)) and absi(turn((angle(x - q.x, y - q.y) if pc else angle(-dx, -dy)) - q.face)) <= rules.grab_cone: return targets
			if q.safe <= step_idx and near(q, x, y, CR + PR + q.wide): targets.append(q.id)
	return targets

func _yank(p: Player, c: Core) -> void:
	if c.trick == Trick.SWAP: Trick.miss(self, players[c.id], Trick.SWAP)      # отозвал рокировку раньше времени: тоже промах
	if pc and c.state == FLY and c.full and not c.scored and c.cast == 3 and int(rules.tire) > 0:      # отозвал смертельный с полдороги: цепь свободна, но силы ушли
		p.tired = rules.tire
		p.whiffs += 1
		events.append({"e": "tire", "p": p.id, "x": p.x, "y": p.y})
	c.trick = -1
	c.pace = 0
	c.hang = 0
	c.state = BACK
	c.power = 1
	c.watched = 0
	c.hurt = []
	events.append({"e": "back", "p": p.id, "x": c.x, "y": c.y})

# ---------- к ядру ----------
## Можно ли лететь по цепи: ядро брошено, далеко, и дорога к нему чистая.
func can_pull(p: Player) -> bool:
	var c := cores[p.id]
	if p.pull_cd > 0 or p.pull > 0 or p.hook or p.core >= 0 or p.open > 0 or p.dash > 0 or p.fall > 0 or (pc and p.grab > 0) or c.by != p.id or (c.state != FLY and c.state != LIE): return false
	var x := c.x
	var y := c.y
	if c.state == FLY:                             # ещё летит: важно, где упадёт
		var way: PackedVector2Array = path(c.x, c.y, c.ang, c.power, c.left, c.bounces, c.posts, c.trait_).pts
		x = int(way[way.size() - 1].x)
		y = int(way[way.size() - 1].y)
	if near(p, x, y, rules.pull_min): return false
	return cast(p.x, p.y, (x - p.x) * 85 / 100, (y - p.y) * 85 / 100).x > T1

## Нажал ещё в полёте ядра - цепь потащит, как только оно упадёт.
func _hook(p: Player) -> void:
	var c := cores[p.id]
	if c.state == FLY and c.by == p.id: return
	p.hook = false
	if c.state != LIE or c.by != p.id: return
	p.pull = 60
	p.pull_cd = rules.pull_cd
	p.tied = 0                                      # промахнулся, но рискнул лететь следом: цепь больше не держит
	p.pulls += 1
	p.bumped = false
	c.t = 90
	events.append({"e": "pull", "p": p.id, "x": p.x, "y": p.y, "a": angle(c.x - p.x, c.y - p.y)})

## Цепь несёт бойца к лежащему ядру напрямик. Колонна или ящик на пути останавливают, встречного сбивает с места.
func _reel(p: Player, held: bool) -> void:
	var c := cores[p.id]
	var dx := c.x - p.x
	var dy := c.y - p.y
	var d := maxi(1, root(dx * dx + dy * dy))
	var v := per(rules.pull)
	p.pull -= 1
	if p.pull <= 0 or c.state != LIE:
		p.pull = 0
		return
	p.safe = maxi(p.safe, 2)                       # в полёте не задеть
	for q in players:
		if q.id == p.id or not q.alive or p.bumped or not near(q, p.x + dx * v / d, p.y + dy * v / d, 2 * PR + 600): continue
		p.bumped = true
		q.kx = dx * per(840) / d
		q.ky = dy * per(840) / d
		q.shover = p.id
		q.shoved = tick
		events.append({"e": "bump", "p": p.id, "q": q.id, "x": q.x, "y": q.y})
	var ox := p.x
	var oy := p.y
	var x := clampi(p.x + dx * v / d, x0 + BR, x1 - BR)
	var y := clampi(p.y + dy * v / d, y0 + BR, y1 - BR)
	if not _blocked(x, y):
		p.x = x
		p.y = y
	elif not _blocked(x, p.y) and absi(dx) > 3000: p.x = x
	elif not _blocked(p.x, y) and absi(dy) > 3000: p.y = y
	p.vx = p.x - ox
	p.vy = p.y - oy
	p.ix = 0
	p.iy = 0
	p.face = angle(dx, dy)
	if d < 6500 + v or absi(p.vx) + absi(p.vy) < 300:
		p.pull = 0
		if near(p, c.x, c.y, 9000):                    # поймал: ядро ещё горячее
			c.warm = rules.warm
			c.warm_total = c.warm
			c.warm_lv = 2
			if held: _hold(p, c)
			else: c.state = HOME
			events.append({"e": "home", "p": p.id, "x": c.x, "y": c.y, "hot": true})
		else: c.t = 1

## Быстрый тап: ближайший враг, до которого ядро долетит, иначе ящик прямо по ходу, иначе куда смотришь.
func _auto(p: Player) -> int:
	var in_ := incoming(p, 60)                      # летит в меня и моё удержит: тап встречает ядро ядром
	if in_ >= 0 and cores[in_].state == FLY and holds(level(cores[p.core].heat), cores[in_].power): return angle(cores[in_].x - p.x, cores[in_].y - p.y)
	var best := reach(p)
	var out := -1
	for q in players:
		if q.id == p.id or not q.alive or q.safe > 20: continue
		var d := root((q.x - p.x) * (q.x - p.x) + (q.y - p.y) * (q.y - p.y))
		if d >= best: continue
		var a := angle(q.x - p.x, q.y - p.y)
		var end: Vector2 = path(p.x, p.y, a, 1, d).pts[1]
		if absi(int(end.x) - q.x) + absi(int(end.y) - q.y) > CR + PR: continue
		best = d
		out = a
	if out >= 0: return out
	var way := ((p.face + Q / 2) / Q * Q) & (N - 1)
	for k in range(1, 5):
		var what := at(p.x / U + co(way) / ONE * k, p.y / U + si(way) / ONE * k)
		if what == CRATE or what == IRON: return way
		if what != FREE: break
	return -1

func _hold(p: Player, c: Core) -> void:
	if p.core >= 0:                                # руки уже заняты отобранным: своё просто у ног
		c.state = HOME
		return
	c.state = HOLD
	c.by = p.id
	c.heat = rules.steps[c.warm_lv - 1] if c.warm > 0 else 0
	c.warm = 0
	c.counter = false
	c.wound = 0
	c.over = 0
	c.x = p.x
	c.y = p.y
	c.vx = 0
	c.vy = 0
	p.core = c.id
	p.aim = -1
	p.late = false
	p.quick = false
	events.append({"e": "spin", "p": p.id, "x": c.x, "y": c.y})

## Передумал: своё ядро гаснет, отобранное остаётся в руках до срока.
func _cancel(p: Player, reason := "feint") -> void:
	p.aim = -1
	if p.core != p.id: return
	cores[p.core].state = HOME
	p.core = -1
	p.late = false
	events.append({"e": "cancel", "p": p.id, "reason": reason})

func _throw(p: Player, slip: bool) -> void:
	var c := cores[p.core]
	c.power = level(c.heat)
	p.heated = 0
	c.ang = p.way()
	c.x = p.x
	c.y = p.y
	c.state = FLY
	c.bounces = 0
	c.posts = 0
	c.broke = 0
	c.left = reach(p, c.power)
	c.trait_ = mark(p, c.power)
	c.cast = c.power
	c.full = c.id == p.id and (c.power == 3 or c.power == 2 and rules.whiff_low > 0)
	c.scored = false
	c.watched = 0
	c.born = tick
	c.trick = -1
	c.hang = 0
	c.hop = false
	if p.armed > 0 and c.id == p.id: Trick.load_(self, p, c)
	c.pace = int(Trick.FLY_.get(c.trick, 0))
	_speed(c, int(c.pace if c.pace > 0 else rules.fly[c.power - 1]) * heft(c) / 100)
	var counter_ := c.counter
	c.counter = false
	if pc: p.recover = int(rules.counter_recover) if counter_ else int(rules.throw_recover[c.power - 1])
	p.core = -1
	p.aim = -1
	p.throws += 1
	p.top = maxi(p.top, c.power)
	events.append({"e": "throw", "p": p.id, "c": c.id, "x": c.x, "y": c.y, "a": c.ang, "power": c.power, "slip": slip, "counter": counter_})
	if c.trait_ >= 0 and c.trait_ != BANKER and c.trait_ != DRILLER and c.id == p.id: _spend(p)

func _speed(c: Core, v: int) -> void:
	c.vx = co(c.ang) * per(v) / ONE
	c.vy = si(c.ang) * per(v) / ONE

# ---------- отбор ----------
## Самый трудный приём: чужое ядро должно коснуться бойца в считанные тики после нажатия и прийти спереди.
func _grab(p: Player) -> void:
	if p.grab > 0 or p.grab_cd > 0 or p.open > 0 or p.core >= 0 or p.casting > 0 or p.mirror > 0:
		return
	p.tries += 1
	p.side = false
	p.grab = rules.grab
	events.append({"e": "grab", "p": p.id, "x": p.x, "y": p.y})

func _lower(p: Player) -> void:
	p.grab = 0
	p.punch = 0
	p.grab_cd = rules.grab_cd
	p.grab_all = p.grab_cd

## Стойка опустилась, а никто не ударил: щит поднимется не скоро. Обманщик за свой ложный замах не платит.
func _idle(p: Player) -> void:
	_lower(p)
	var lie := tick - p.fake <= int(rules.fake)
	p.grab_cd = 8 if lie else int(rules.guard_idle)
	if not lie and int(rules.gap) > 0:
		p.gap = int(rules.gap)
		for q in players:                              # кто обманул, тому и быстрый замах
			if q.id != p.id and q.alive and tick - q.fake < 110 and near(q, p.x, p.y, 60000): q.heated = int(rules.heated[0])
	p.grab_all = p.grab_cd
	events.append({"e": "feint" if lie else "idle", "p": p.id, "x": p.x, "y": p.y})

## Толчок щитом. Урона нет: отбрасывает, сбивает замах и пластину щита. Никого не достал - сам открыт.
func _bash(p: Player) -> void:
	_lower(p)
	var hit := []
	var seen := false
	for n in PLAYERS:
		var q := players[_nth(n)]
		if q.id == p.id or not q.alive or q.fall > 0 or not near(q, p.x, p.y, int(rules.bash[1])): continue
		var dx := q.x - p.x
		var dy := q.y - p.y
		if absi(turn(angle(dx, dy) - p.face)) > int(rules.grab_cone) or cast(p.x, p.y, dx, dy).x <= T1: continue
		seen = true
		if q.dash > 0 or q.safe > 0: continue
		var d := maxi(1, root(dx * dx + dy * dy))
		q.kx = dx * int(rules.bash[2]) / d
		q.ky = dy * int(rules.bash[2]) / d
		q.pull = 0
		q.hook = false
		q.casting = 0
		q.shover = p.id
		q.shoved = tick
		var broke := q.core == q.id
		if broke: _cancel(q, "bash")
		if q.grab > 0: _lower(q)
		if q.bare == 0: _strain(q, 1, p.id)
		q.open = maxi(q.open, int(rules.bash[3]))
		hit.append(q.id)
		events.append({"e": "bashed", "p": q.id, "by": p.id, "x": q.x, "y": q.y, "broke": broke})
	if Trick.shove(self, p): seen = true
	if seen: p.recover = maxi(p.recover, 10)
	else: p.open = maxi(p.open, int(rules.bash[4]))
	events.append({"e": "bash", "p": p.id, "x": p.x, "y": p.y, "a": p.face, "hit": hit})

## Ядро пришло в стойку не в первый миг. Лёгкое отскакивает и лежит, хозяин на время без него; сильное пробивает: снимает одно и сбивает с ног, смертельное снимает три.
## Блок: лёгкий удар держит целиком, сквозь сильный проходит 1, а смертельный оставляет одно деление. Если оно и было последним, блок не спасёт.
func _guard(p: Player, c: Core) -> void:
	var v := maxi(1, root(c.vx * c.vx + c.vy * c.vy))
	if c.weight() > 1:
		var spare := p.shield
		_hit(p, c.by, 1 if c.weight() == 2 else 2 if c.power == 2 else clampi(p.hp - 1, 1, 2) if int(rules.finish) > 0 else maxi(1, p.hp - 1), "guard", c.vx * 1000 / v, c.vy * 1000 / v, c.x, c.y, 0, 0, c.power)
		if p.alive and not spare: p.open = rules.open
	else:
		p.guards += 1
		p.kx += c.vx / 6
		p.ky += c.vy / 6
		events.append({"e": "guard", "p": p.id, "q": c.by, "x": c.x, "y": c.y})
	_lower(p)
	p.grab_cd = rules.grab_cd if c.weight() > 1 else 10
	p.grab_all = p.grab_cd
	if p.alive: _strain(p, int(rules.guard_cost[c.power - 1]) if int(rules.guard_max) > 0 else 0, c.by)
	c.scored = true
	_land(c, int(rules.lie_full))

## Защита не вечна: каждый удар, принятый на щит или отбитый ядром, сбивает деление прочности, последнее выбивает её целиком.
func _strain(p: Player, n: int, by: int) -> void:
	if int(rules.guard_max) == 0 or n == 0: return
	p.wear += n
	p.wear_t = int(rules.guard_mend)
	if p.wear < int(rules.guard_max): return
	p.wear = 0
	p.grab = 0
	p.open = maxi(p.open, int(rules.crack))
	p.gap = maxi(p.gap, int(rules.gap))
	p.grab_cd = int(rules.crack_cd)
	p.bare = p.grab_cd
	p.grab_all = p.grab_cd
	events.append({"e": "unshield", "p": p.id, "by": by, "x": p.x, "y": p.y})

## Мышью смотрят прямо на летящее ядро, на телефоне - навстречу его полёту.
func guard_angle(p: Player, c: Core) -> int:
	return angle(c.x - p.x, c.y - p.y) if pc and (c.x != p.x or c.y != p.y) else angle(-c.vx, -c.vy)

## Точный отбор: и нажал в последний миг, и смотрел прямо на ядро.
func precise_catch(p: Player, c: Core) -> bool:
	return pc and p.grab >= int(rules.grab) - (int(rules.catch_ticks[clampi(c.power, 1, 3) - 1]) if rules.block else int(rules.precision_ticks)) + 1 and absi(turn(guard_angle(p, c) - p.face)) <= int(rules.precision_cone)

func _catch(p: Player, c: Core) -> void:
	var from := c.by
	var precise := precise_catch(p, c)
	if p.core >= 0: cores[p.core].state = HOME     # руки заняты только одним ядром
	# На компьютере обычный отбор сохраняет силу, а точный прибавляет ступень и бьёт без замаха.
	c.heat = rules.steps[mini(2, c.power)] if (precise and not rules.block) or not pc else rules.steps[clampi(c.power - 1, 0, 2)]
	c.counter = precise
	c.by = p.id
	c.state = HOLD
	c.wound = int(rules.wind) if precise else 0
	c.over = 0
	c.vx = 0
	c.vy = 0
	p.core = c.id
	p.aim = -1
	p.late = false
	p.grab = 0
	p.grab_cd = 30
	p.recover = 0
	if precise: p.precisions += 1
	p.keep = rules.keep
	p.pull = 0
	p.hook = false
	p.perfects += 1
	events.append({"e": "perfect", "p": p.id, "q": from, "c": c.id, "x": c.x, "y": c.y, "power": level(c.heat), "precise": precise})
	if rules.block and int(rules.guard_max) > 0:
		p.open = maxi(p.open, int(rules.catch_open[clampi(c.power, 1, 3) - 1]))
		_strain(p, int(rules.catch_cost[clampi(c.power, 1, 3) - 1]), from)

## Окно закрылось ни с чем: боец открыт. Картинка скажет, в чём ошибка.
func _window() -> void:
	for p in players:
		if p.grab <= 0: continue
		p.grab -= 1
		if p.grab > 0 or not p.alive: continue
		if rules.block:                                # устал держать
			_idle(p)
			continue
		p.open = rules.open
		p.grab_cd = rules.grab_cd
		var why := "side" if p.side else ("late" if tick - p.struck < 20 else ("early" if incoming(p, 40) >= 0 else "none"))
		events.append({"e": "miss", "p": p.id, "why": why, "x": p.x, "y": p.y})

## Чужое ядро, которое скорее всего коснётся меня первым на текущем отрезке.
## Не порядок в массиве, а время до контакта; подсказка не реагирует на уже отбитый/пройденный удар.
func incoming(p: Player, soon: int, ignore_mask := 0) -> int:
	var best := -1
	var best_t := 100000000
	for c in cores:
		if ignore_mask & (1 << c.id): continue
		if not c.hits() or c.by == p.id or c.watched & (1 << p.id): continue
		if c.state == BACK and c.hurt.has(p.id): continue
		var dx := p.x - c.x
		var dy := p.y - c.y
		var v := root(c.vx * c.vx + c.vy * c.vy)
		if v == 0: continue
		var along := (dx * c.vx + dy * c.vy) / v
		var radius := girth(c) + PR
		if along < -PR or along > v * soon + radius: continue
		var across := absi(dx * c.vy - dy * c.vx) / v
		if across >= radius: continue
		var distance := maxi(0, along - root(radius * radius - across * across))
		if c.state == FLY and distance > c.left: continue
		var t := distance * 1024 / v
		if t < best_t or t == best_t and (best < 0 or c.power > cores[best].power):
			best = c.id
			best_t = t
	return best

## Удержит ли моё ядро чужое, если они встретятся: равное отбросит, слабое пропустит.
func holds(mine: int, theirs: int) -> bool: return mine >= theirs

## Что даст тап сейчас: 1 - собьёт то, что летит в меня, -1 - оно сильнее, надо уходить, 0 - ничего не летит или уже поздно.
func answer(p: Player) -> int:
	var i := incoming(p, 60)
	if i < 0: return 0
	var c := cores[i]
	var far := root((p.x - c.x) * (p.x - c.x) + (p.y - c.y) * (p.y - c.y)) - root(c.vx * c.vx + c.vy * c.vy) * (int(rules.wind) + 1)
	if far < CR + PR: return 0
	return 1 if holds(cores[p.id].warm_lv if cores[p.id].warm > 0 else 1, c.power) else -1

## Какую кнопку жать прямо сейчас: 1 - бросок собьёт ядро, 2 - спасёт только рывок, 0 - ничего не грозит или поздно.
func urge(p: Player) -> int:
	if not p.alive or p.dash > 0 or p.pull > 0 or p.safe > 20 or p.shield: return 0
	if rules.block:                                # 3 - блок держит лёгкое, 2 - от сильного рывок
		var near_ := incoming(p, 26)
		if near_ < 0 or p.grab > 0: return 0
		if cores[near_].power > 1: return 2 if can_dash(p) else 3 if p.grab_cd == 0 and p.open == 0 else 0
		return 3 if p.grab_cd == 0 and p.open == 0 and p.core < 0 else 0
	var free := p.core < 0 and cores[p.id].state == HOME and p.tied == 0 and p.open == 0
	var say := answer(p) if free else (-1 if incoming(p, 34) >= 0 else 0)
	return 1 if say > 0 else 2 if say < 0 and can_dash(p) else 0

# ---------- ядра ----------
## Ядро великана летит медленнее и задевает шире.
func heft(c: Core) -> int: return int(rules.titan[1]) if c.big else 100

## Скорость ядра в полёте до поправок на тумбу и на ядро великана.
func speed_of(c: Core) -> int: return c.pace if c.pace > 0 else int(rules.fly[clampi(level(c.heat), 1, 3) - 1])

func girth(c: Core) -> int: return int(rules.titan[4]) if c.big else CR

func _core(c: Core) -> void:
	var own := players[c.id]
	if c.rim > 0:
		c.rim -= 1
		if c.rim == 0 and own.alive: events.append({"e": "rim", "p": c.id, "x": c.x, "y": c.y})
	match c.state:
		HOME:
			c.big = own.titan > 0
			_drag(c, own)
			c.warm = maxi(0, c.warm - 1)
		HOLD:
			var p := players[c.by]
			c.x = p.x
			c.y = p.y
			c.wound += 1
			if c.id == c.by: c.big = own.titan > 0
			if c.id != c.by:
				p.keep -= 1
				if p.keep <= 0: _throw(p, true)
				return
			var was := level(c.heat)
			var was_heat := c.heat
			if duel > 0 and pc and tick - duel < int(rules.last.get("truce", 0)): return      # передышка перед финалом: замах не копится
			c.heat = mini(cap(), c.heat + int(rules.heat) * int(rules.heat_up[p.up[HEAT]]) * heat_rate() / 10000 * (int(rules.heated[1]) if p.heated > 0 else 100) / 100)
			if p.tired > 0: c.heat = mini(c.heat, maxi(was_heat, int(rules.steps[1])))      # не отдышался: дальше сильного не идёт
			if pc and level(c.heat) > was: events.append({"e": "ripe", "p": p.id, "x": p.x, "y": p.y, "power": level(c.heat)})
			if level(c.heat) == 3:
				c.over += 1
				if c.over > rules.over: _throw(p, true)
		FLY: _fly(c)
		BACK, DRAG: _return(c, own)
		LIE:
			c.heat = maxi(0, c.heat - 60)
			_inside(c)
			c.t -= 1
			c.stuck = maxi(0, c.stuck - 1)
			if c.t <= 0 and own.alive: c.state = DRAG

func _inside(c: Core) -> void:
	c.x = clampi(c.x, x0 + CR, x1 - CR)
	c.y = clampi(c.y, y0 + CR, y1 - CR)

func _drag(c: Core, p: Player) -> void:          # тёмное ядро волочится следом
	c.heat = 0
	var dx := c.x - p.x
	var dy := c.y - p.y
	var d := root(dx * dx + dy * dy)
	if d > 7200:
		c.x = p.x + dx * 7200 / d
		c.y = p.y + dy * 7200 / d
	_inside(c)

func _break(i: int, by: int) -> void:
	var m := mid(i)
	events.append({"e": "break", "p": by, "x": m.x, "y": m.y, "loot": loot.get(i, -1), "iron": cells[i] == IRON})
	if by >= 0:
		players[by].crates += 1
		if cells[i] == IRON: players[by].irons += 1
	_clear(i)
	if loot.has(i):
		items.append({"x": m.x, "y": m.y, "kind": loot[i], "t": 0})
		loot.erase(i)

## Разминка: убрать все ящики и котлы.
func sweep() -> void:
	for i in cells.size():
		if cells[i] == FREE or cells[i] == PILLAR or cells[i] == POST: continue
		var m := mid(i)
		events.append({"e": "crush", "x": m.x, "y": m.y})
		_clear(i)
	loot.clear()

func _light(i: int, fuse: int, by: int) -> void:
	if cells[i] != BOILER:
		return
	cells[i] = LIT
	lit[i] = {"t": fuse, "by": by}
	changed += 1
	var m := mid(i)
	events.append({"e": "lit", "p": by, "x": m.x, "y": m.y})

## Удар о ящик съедает единицу силы, о колонну или борт - один отскок, котёл поджигается.
func _fly(c: Core) -> void:
	if c.hang > 0:                                 # завеса держит
		c.hang -= 1
		c.vx = 0
		c.vy = 0
		return
	var v: int = per(speed_of(c)) * (rules.kick if c.posts > 0 else 100) / 100 * heft(c) / 100
	var d := mini(v, c.left)
	var dx := co(c.ang) * d / ONE
	var dy := si(c.ang) * d / ONE
	c.left -= d
	var skip := whole() if c.trait_ == DRILLER else {}
	for n in 6:
		var h := cast(c.x, c.y, dx, dy, skip)
		if h.x > T1:
			c.x += dx
			c.y += dy
			break
		c.x += dx * h.x / T1
		c.y += dy * h.x / T1
		dx -= dx * h.x / T1
		dy -= dy * h.x / T1
		var bank := c.trait_ == BANKER and (h.z < 0 or cells[h.z] != CHEST)
		if bank: pass
		elif h.z >= 0 and (cells[h.z] == CRATE or cells[h.z] == IRON and (c.power > 1 or c.big)):
			if not c.big: c.power -= 1 if cells[h.z] == CRATE else 2
			_break(h.z, c.by)
			c.broke += 1
			c.scored = true
			if c.power <= 0:
				_rest(c, rules.stuck)
				return
			continue
		elif h.z >= 0 and cells[h.z] == IRON:              # оковы слетают, ящик остаётся
			var m := mid(h.z)
			cells[h.z] = CRATE
			changed += 1
			events.append({"e": "dent", "p": c.by, "x": m.x, "y": m.y})
			c.scored = true
			_rest(c, rules.stuck)
			return
		elif h.z >= 0 and cells[h.z] == CHEST:
			_crack(c.power, c.by)
			c.scored = true
			_rest(c, rules.stuck / 2)
			return
		elif h.z >= 0 and not solid(cells[h.z]):
			_light(h.z, rules.fuse, c.by)
			c.scored = true
			_rest(c, rules.stuck)
			return
		var spring: bool = h.z >= 0 and cells[h.z] == POST and c.posts < rules.post_max
		if spring:
			c.posts += 1
			c.left = maxi(0, int(rules.post) - root(dx * dx + dy * dy))
		else: c.bounces += 1
		if c.bounces > _bounces(c.trait_):
			_rest(c)
			return
		if c.trait_ == BANKER: c.power = 2
		c.watched = 0             # после отскока начинается другой путь
		if h.y == 0:
			dx = -dx
			c.ang = (N / 2 - c.ang) & (N - 1)
		else:
			dy = -dy
			c.ang = -c.ang & (N - 1)
		events.append({"e": "bounce", "c": c.id, "x": c.x, "y": c.y, "power": c.power, "post": h.z if spring else -1})
	c.vx = co(c.ang) * v / ONE
	c.vy = si(c.ang) * v / ONE
	if c.left <= 0 and c.state == FLY: _rest(c)

## Ядро остановилось: жар 3 взрывается, полный бросок в пустоту - расплата.
func _rest(c: Core, stuck := 0) -> void:
	var own := players[c.id]
	if c.trait_ == HEAT: _burst(c)
	if c.trick == Trick.FIRE and not c.scored: Trick.scorch(self, c)
	var miss: bool = c.full and not c.scored and own.alive and rules.whiff > 0
	var fine: int = rules.whiff if c.cast == 3 else rules.whiff_low
	_land(c, fine if miss else stuck)
	if not miss: return
	own.tied = fine
	own.whiffs += 1
	if c.cast == 3 and int(rules.tire) > 0: own.tired = rules.tire
	events.append({"e": "whiff", "p": own.id, "x": c.x, "y": c.y, "tired": own.tired > 0 and c.cast == 3})

## Взрыв перекованного ядра: круг виден в прицеле заранее, хозяина не ранит.
func _burst(c: Core) -> void:
	c.trait_ = -1
	var r: int = rules.burst
	events.append({"e": "burst", "p": c.by, "x": c.x, "y": c.y, "r": r})
	for i in cells.size():
		var m := mid(i)
		if cells[i] == FREE or absi(m.x - c.x) >= r or absi(m.y - c.y) >= r: continue
		if cells[i] == CRATE: _break(i, c.by)
		elif cells[i] == IRON:
			cells[i] = CRATE
			changed += 1
			events.append({"e": "dent", "p": c.by, "x": m.x, "y": m.y})
		elif cells[i] == BOILER: _light(i, rules.fuse, c.by)
		else: continue
		c.scored = true
	for p in players:
		if not p.alive or p.id == c.by or p.safe > 0 or not near(p, c.x, c.y, r + PR / 2): continue
		c.scored = true
		var d := maxi(1, root((p.x - c.x) * (p.x - c.x) + (p.y - c.y) * (p.y - c.y)))
		_hit(p, c.by, 1, "burst", (p.x - c.x) * 1000 / d, (p.y - c.y) * 1000 / d, c.x, c.y)
	if giant != null and (giant.x - c.x) * (giant.x - c.x) + (giant.y - c.y) * (giant.y - c.y) < (r + Giant.BODY) * (r + Giant.BODY):
		c.scored = true
		giant.hurt(self, c.by, 1, c.x, c.y)

func _land(c: Core, stuck := 0) -> void:
	if c.trick == Trick.SWAP: Trick.miss(self, players[c.id], Trick.SWAP)      # рокировка ни в кого не попала
	c.trick = -1
	c.hang = 0
	c.pace = 0
	c.counter = false
	events.append({"e": "land", "c": c.id, "x": c.x, "y": c.y})
	c.state = LIE
	c.by = c.id                                    # отобранное после броска возвращается хозяину
	c.t = maxi(int(rules.lie_full if c.full else rules.lie) * 100 / int(rules.back_up[players[c.id].up[CHAIN]]), stuck)
	c.stuck = stuck
	c.vx = 0
	c.vy = 0
	if stuck == 0 and cells[cell(c.x, c.y)] == HOLE and players[c.id].alive: _snap(c)      # повисло над дырой: цепь тянет назад

## Цепь рвёт ядро назад, быстро и безвредно.
func _snap(c: Core) -> void:
	c.hang = 0
	c.state = DRAG
	c.trick = -1
	c.snap = true
	c.by = c.id
	c.stuck = 0
	c.power = 0

## Назад к хозяину напрямик, поверх ящиков и колонн. Рывок кнопкой бьёт всех на пути, возврат сам собой безвреден.
func _return(c: Core, p: Player) -> void:
	if not p.alive:
		c.snap = false
		_land(c)
		return
	var dx := p.x - c.x
	var dy := p.y - c.y
	var d := maxi(1, root(dx * dx + dy * dy))
	var v: int = per(rules.back if c.state == BACK else (rules.snap if c.snap else rules.drag)) * int(rules.back_up[p.up[CHAIN]]) / 100 * heft(c) / 100
	c.vx = dx * v / d
	c.vy = dy * v / d
	c.heat = rules.steps[1] if c.state == BACK else 0
	if d < 6000 + v:
		c.snap = false
		if p.down and p.core < 0 and p.open == 0 and p.fall == 0 and not pc: _hold(p, c)     # держишь кнопку - сразу новая раскрутка; из провала сначала вытащит
		else:
			c.state = HOME
			# Цепь может достигнуть владельца у новой кромки из-за обвала.
			# Возвращённое ядро сразу помещаем на пол, не оставляем снаружи на один тик.
			if not inside(c.x, c.y): _inside(c)
			events.append({"e": "home", "p": p.id, "x": c.x, "y": c.y})
		return
	c.x += c.vx
	c.y += c.vy

## Сработает ли пластина ядра против другого: заряжено, не слабее и пластина цела. Лёгкое ничего не гасит.
func parries(c: Core, other: Core) -> bool: return c.rim == 0 and c.weight() >= 2 and c.weight() >= other.weight()

## Ядро в ядро на лету. Равные отлетают к хозяевам, раскрученное сильнее сбивает слабое и летит дальше.
## Третья сила в третью - взрыв. На компьютере решает пластина на ядре: слабое она сбивает, с равного снимает ступень,
## и оно летит дальше лёгким. Сработала хоть одна - обе собираются заново, а пока ни одной - ядра летят насквозь.
func _clash() -> void:
	var rims := int(rules.rim) > 0
	for i in PLAYERS:
		for j in range(i + 1, PLAYERS):
			var a := cores[i]
			var b := cores[j]
			if not a.hits() or not b.hits() or a.by == b.by: continue
			var dx := b.x - a.x
			var dy := b.y - a.y
			var reach_: int = girth(a) + girth(b) if rims else int(rules.clash)
			if dx * dx + dy * dy >= reach_ * reach_: continue
			var mine := rims and parries(a, b)
			var theirs := rims and parries(b, a)
			if rims and not mine and not theirs: continue
			var x := (a.x + b.x) / 2
			var y := (a.y + b.y) / 2
			var best: Core = null if a.weight() == b.weight() else (a if a.weight() > b.weight() else b)
			var soft: bool = rims and rules.rim_soft and best == null and a.weight() < 3
			events.append({"e": "clash", "x": x, "y": y, "p": a.by, "q": b.by, "power": maxi(a.power, b.power), "win": best.by if best != null else -1, "soft": soft})
			for c: Core in [a, b]:
				players[c.by].rallies += 1
				if rims and c.rim == 0: c.rim = int(rules.rim)
			if soft:
				if theirs: _dull(a)
				if mine: _dull(b)
				continue
			if best == null and a.weight() >= 3:
				_boom(a, b, x, y)
				continue
			for c: Core in [a, b]:
				if c != best: _snap(c)
			if best != null:
				if not rims: best.power = maxi(1, best.power - 1)
				best.scored = true

## Чужая пластина сняла ступень: сильный летит дальше лёгким и медленнее, лёгкий падает.
func _dull(c: Core) -> void:
	c.scored = true                                 # встретил ядро - это уже не промах
	c.power -= 1
	if c.power <= 0:
		_snap(c)
		return
	c.heat = int(rules.steps[c.power - 1])
	_speed(c, mini(speed_of(c), root(c.vx * c.vx + c.vy * c.vy)))

## Ящики вокруг сносит, бойцов раскидывает, ядра остывают. Не ранит.
func _boom(a: Core, b: Core, x: int, y: int) -> void:
	events.append({"e": "boom", "x": x, "y": y, "p": a.by, "q": b.by})
	for i in cells.size():
		var m := mid(i)
		if (cells[i] == CRATE or cells[i] == IRON) and absi(m.x - x) < 16000 and absi(m.y - y) < 16000: _break(i, -1)
	for p in players:
		if not p.alive or not near(p, x, y, 40000): continue
		var d := maxi(1, root((p.x - x) * (p.x - x) + (p.y - y) * (p.y - y)))
		p.kx = (p.x - x) * 2200 / d
		p.ky = (p.y - y) * 2200 / d
	for c: Core in [a, b]:
		_land(c)
		c.heat = 0

func _touch(c: Core) -> void:
	for p in players:                              # прошло сквозь рывок
		if p.alive and p.dash > 0 and p.id != c.by and near(p, c.x, c.y, girth(c) + PR) and (c.watched & (1 << p.id)) == 0:
			c.watched |= 1 << p.id
			p.dodges += 1
			events.append({"e": "dodge", "p": p.id, "q": c.by, "x": p.x, "y": p.y})
	for n in PLAYERS:
		if not c.hits():
			return
		var p := players[_nth(n)]
		if not p.alive or p.id == c.by or c.watched & (1 << p.id):      # от чего увернулся, то уже не заденет
			continue
		if p.mirror > 0 and near(p, c.x, c.y, girth(c) + PR + 2500):
			Trick.reflect(self, p, c)
			return
		if p.grab > 0 and near(p, c.x, c.y, girth(c) + PR + p.wide + int(rules.grab_reach)):
			if absi(turn(guard_angle(p, c) - p.face)) <= rules.grab_cone:
				if rules.block and not precise_catch(p, c): _guard(p, c)
				else: _catch(p, c)
				return
			p.side = true
		if not bare(p) or not near(p, c.x, c.y, girth(c) + PR + p.wide):
			continue
		if c.state == BACK:
			if c.hurt.has(p.id): continue
			c.hurt.append(p.id)
			players[c.by].backs += 1
		var had := p.hp
		var v := maxi(1, root(c.vx * c.vx + c.vy * c.vy))
		_hit(p, c.by, (rules.titan[3] if c.big else rules.hurt)[c.power - 1], "fly" if c.state == FLY else "back", c.vx * 1000 / v, c.vy * 1000 / v, c.x, c.y, c.bounces + c.posts, c.broke, c.power)
		if c.state != FLY: continue
		c.scored = true
		if c.trick == Trick.SWAP: Trick.swap(self, c, p)
		elif c.trick == Trick.FIRE and p.hp < had: Trick.ignite(self, c.by, p)
		_rest(c)
	if giant == null or not c.hits() or c.watched & GIANT or not giant.alive(): return
	var dx := c.x - giant.x
	var dy := c.y - giant.y
	var gap := girth(c) + Giant.BODY
	if dx * dx + dy * dy >= gap * gap: return
	c.watched |= GIANT                             # одним ударом - один раз
	giant.hurt(self, c.by, (rules.titan[3] if c.big else rules.hurt)[c.power - 1], c.x, c.y)
	if c.state != FLY: return
	c.scored = true
	_rest(c)

func _hit(p: Player, by: int, dmg: int, how: String, dx: int, dy: int, x: int, y: int, bank := 0, broke := 0, power := 0) -> void:
	if descent != null and descent.soak(self, p, by, how): return
	var winding := p.core == p.id and cores[p.core].wound >= 8
	if power == 0: power = clampi(dmg, 1, 3)
	var again := p.pinned > 0                      # второй удар связки «об стену»: какой бы ни был, снимает одно
	if again:
		dmg = mini(dmg, 1)
		power = 1
	p.pinned = 0
	p.safe = rules.safe if power < 2 and not again else rules.safe_full
	p.safe_all = p.safe
	p.struck = tick
	p.mend = 0
	if rules.block: p.grab = 0
	p.hook = false
	p.casting = 0
	p.sham = false
	p.rush = 0
	p.load_ = -1
	p.borne = 0
	p.recover = 0
	var pay: bool = (p.tied > 0 or power >= 2 and exposed(p)) and how in ["fly", "back", "burst", "ram"]
	if power == 3 and dmg > int(rules.finish) and how in ["fly", "back"] and not exposed(p): dmg = bite(3, false)
	p.gap = 0
	p.tied = 0
	if how in ["fly", "back", "burst", "ram", "guard"]:
		p.shover = by
		p.shoved = tick
	if by >= 0 and by != p.id and how in ["fly", "back", "guard", "zap"]: players[by].hits += 1
	if how == "blast" and by >= 0 and by != p.id: players[by].blasts += 1
	if p.shield:                                   # щит держит один любой удар
		p.shield = false
		events.append({"e": "block", "p": p.id, "by": by, "x": p.x, "y": p.y})
		return
	if pay: dmg = maxi(dmg, mini(3, dmg + int(rules.pay)))        # расплата: попался, пока цепь держала
	var force := maxi(clampi(dmg, 1, 3), power if rules.block else 0) - 1
	dmg = mini(dmg, p.hp - int(p.id == rules.god))
	p.hp -= dmg
	if by >= 0 and by != p.id and dmg > 0: p.blame[by] = tick
	if by >= 0 and by != p.id and power == 1 and how in ["fly", "back"]: players[by].heated = int(rules.heated[0])
	if p.hp <= 0: force = 2
	var k: int = rules.knock[force] * 14 / 100          # с торможением 0,86 за тик пролетит ровно столько
	p.kx = dx * k / 1000
	p.ky = dy * k / 1000
	p.ram = rules.ram[force]
	p.hurled = 24 if not rules.pin.is_empty() and power >= 2 and how == "fly" and p.hp > 0 else 0
	p.ix = 0
	p.iy = 0
	p.dash = 0
	p.ramming = false
	if p.core >= 0:                               # удар выбивает ядро из рук
		var c := cores[p.core]
		p.core = -1
		p.aim = -1
		if c.id == p.id: c.state = HOME
		else: _land(c)
	events.append({"e": "hit", "p": p.id, "by": by, "dmg": dmg, "power": power, "how": how, "x": x, "y": y, "dx": dx, "dy": dy, "bank": bank, "broke": broke, "pay": pay, "again": again, "kill": p.hp <= 0})
	if p.hp <= 0: _fell(p, by)
	elif descent != null: descent.struck(p, winding)

## Огонь догорел: минус один. Ни замаха, ни щита не сбивает и передышки не даёт.
func _sear(p: Player, by: int) -> void:
	var dmg := mini(1, p.hp - int(p.id == rules.god))
	if dmg <= 0 or p.fall > 0: return
	p.hp -= dmg
	if by >= 0 and by != p.id: p.blame[by] = tick
	p.mend = 0
	p.struck = tick
	events.append({"e": "hit", "p": p.id, "by": by, "dmg": dmg, "power": 1, "how": "burn", "x": p.x, "y": p.y, "dx": 0, "dy": 0, "bank": 0, "broke": 0, "pay": false, "kill": p.hp <= 0})
	if p.hp > 0: return
	if p.core >= 0:
		var c := cores[p.core]
		p.core = -1
		p.aim = -1
		if c.id == p.id: c.state = HOME
		else: _land(c)
	_fell(p, by)

## Боец выбит: место, счёт и рассыпанные усиления.
func _fell(p: Player, by: int) -> void:
	p.alive = false
	p.wreck = 45
	p.place = 1 + players.filter(func(q): return q.alive).size()
	if by >= 0 and by != p.id: players[by].kills += 1
	events.append({"e": "out", "p": p.id, "by": by, "x": p.x, "y": p.y})
	if by >= 0 and by != p.id and int(rules.reap) > 0 and players[by].alive and players[by].hp < rules.hp:      # награда за драку
		players[by].hp = mini(rules.hp, players[by].hp + int(rules.reap))
		events.append({"e": "mended", "p": by, "n": int(rules.reap), "x": players[by].x, "y": players[by].y})
	for id: int in p.blame:
		if id == by or tick - int(p.blame[id]) > HELP: continue
		players[id].helps += 1
		events.append({"e": "help", "p": id, "q": p.id, "by": by})
	var kinds := []                                # выбитый рассыпает часть усилений
	for u in 3:
		if p.up[u] > 0: kinds.append(u)
	var spots := []
	for r in 3:
		for cy in range(p.y / U - r, p.y / U + r + 1):
			for cx in range(p.x / U - r, p.x / U + r + 1):
				var v := Vector2i(cx, cy)
				if maxi(absi(cx - p.x / U), absi(cy - p.y / U)) == r and empty(cx, cy) and inside(cx * U + U / 2, cy * U + U / 2): spots.append(v)
	for i in mini(kinds.size(), spots.size()):
		items.append({"x": spots[i].x * U + U / 2, "y": spots[i].y * U + U / 2, "kind": kinds[i], "t": 0})

# ---------- котлы ----------
## Клетки, которые накроет взрыв. Их же картинка подсвечивает заранее.
func cross(i: int) -> Array:
	var out := [i]
	var v := Vector2i(i % W, i / W)
	for d in DIRS:
		for k in range(1, int(rules.blast) + 1):
			var q: Vector2i = v + d * k
			var m := q * U + Vector2i(U / 2, U / 2)
			if solid(at(q.x, q.y)) or m.x < x0 or m.x > x1 or m.y < y0 or m.y > y1:
				break
			out.append(q.y * W + q.x)
			if at(q.x, q.y) != FREE:
				break
	return out

func _boil() -> void:
	for i: int in lit.keys():
		var b: Dictionary = lit[i]
		b.t -= 1
		if b.t > 0:
			continue
		var zone := cross(i)
		var m := mid(i)
		_clear(i)
		events.append({"e": "blast", "p": b.by, "x": m.x, "y": m.y, "cells": zone})
		for q: int in zone:
			if cells[q] == CRATE or cells[q] == IRON: _break(q, b.by)
			elif cells[q] == BOILER: _light(q, rules.chain_fuse, b.by)
			elif cells[q] == CHEST: _crack(rules.blast_dmg, b.by)
		if giant != null and zone.any(func(q: int) -> bool: return maxi(absi(mid(q).x - giant.x), absi(mid(q).y - giant.y)) < Giant.BODY + 3000): giant.hurt(self, b.by, 4, giant.x + Weight.co(giant.face) * 100 / ONE, giant.y + Weight.si(giant.face) * 100 / ONE)
		blasts.append({"cells": zone, "t": 0, "by": b.by, "c": i})
	for b: Dictionary in blasts:
		b.t += 1
		var m := mid(b.c)
		for n in PLAYERS:
			var p := players[_nth(n)]
			if not p.alive or p.safe > 0:
				continue
			for q: int in b.cells:
				var v := mid(q)
				if absi(p.x - v.x) < 6000 and absi(p.y - v.y) < 6000:
					var dx := p.x - m.x
					var dy := p.y - m.y
					var d := maxi(1, root(dx * dx + dy * dy))
					_hit(p, b.by, rules.blast_dmg, "blast", dx * 1000 / d, dy * 1000 / d, p.x, p.y)
					break
	blasts = blasts.filter(func(b): return b.t < 14)

# ---------- паровые решётки ----------
## Где решётка в своём круге: 0 молчит, 1 краснеет, 2 бьёт; и доля этого отрезка.
func vent(i: int, ahead := 0) -> Vector2:
	if not rules.trap.is_empty():
		var w: Array = rules.trap
		var k: int = tick + ahead - int(woken.get(i, -9999))
		if k < w[0]: return Vector2(1, k / float(w[0]))
		return Vector2(2, (k - w[0]) / float(w[1])) if k < w[0] + w[1] else Vector2.ZERO
	var r: Array = rules.steam
	var t: int = (tick + ahead + grates[i] * int(r[3]) / 2) % int(r[3])
	if t < r[0]: return Vector2(0, t / float(r[0]))
	if t < r[0] + r[1]: return Vector2(1, (t - r[0]) / float(r[1]))
	if t < r[0] + r[1] + r[2]: return Vector2(2, (t - r[0] - r[1]) / float(r[2]))
	return Vector2.ZERO

## Пар снимает одно деление. Кто пролетает над решёткой на цепи, того не задевает.
## Неуязвимость после удара ядром от пара не спасает: сбитому на решётку даётся миг, чтобы сойти.
func _steam() -> void:
	if not rules.trap.is_empty(): _stir()
	for i: int in grates:
		var v := vent(i)
		if v.x < 2 or cells[i] != FREE: continue
		var m := mid(i)
		if m.x < x0 or m.x > x1 or m.y < y0 or m.y > y1: continue
		if v.y == 0.0: events.append({"e": "steam", "x": m.x, "y": m.y})
		for n in PLAYERS:
			var p := players[_nth(n)]
			var spared: bool = p.safe > 0 and (p.shoved != p.struck or tick - p.struck < rules.scald)
			if not p.alive or spared or p.pull > 0 or absi(p.x - m.x) > 5500 or absi(p.y - m.y) > 5500: continue
			_hit(p, p.shover if tick - p.shoved < 90 else -1, rules.trap_dmg, "steam", 0, 0, p.x, p.y)

## Ловушка спит, пока на неё не наступят; тогда краснеет вся её полоса, и есть время сойти.
func _stir() -> void:
	for p in players:
		if not p.alive or p.pull > 0 or p.fall > 0: continue
		var here := cell(p.x, p.y)
		if not grates.has(here) or tick < int(woken.get(here, -9999)) + int(rules.trap[0]) + int(rules.trap[1]) + int(rules.trap[2]): continue
		var line := [here]
		var n := 0
		while n < line.size():
			var i: int = line[n]
			n += 1
			woken[i] = tick
			for d in DIRS:
				var x := i % W + d.x
				var y := i / W + d.y
				if x < 0 or y < 0 or x >= W or y >= H: continue
				var j := y * W + x
				if grates.has(j) and not line.has(j): line.append(j)
		var m := mid(here)
		events.append({"e": "stir", "p": p.id, "x": m.x, "y": m.y})

# ---------- ремонт ----------
func can_mend(i: int) -> bool: return forges.has(i) and tick >= int(forges[i])

## Постоял на горячей плите и не получил по голове - броня срослась. Плита остывает, и следующий ждёт.
func _mend() -> void:
	if forges.is_empty(): return
	if not rules.plates.is_empty(): _kindle()
	for p in players:
		var here := cell(p.x, p.y)
		if not p.alive or p.hp >= rules.hp or p.fall > 0 or p.pull > 0 or not can_mend(here):
			p.mend = 0
			continue
		p.mend += 1
		if p.mend == 1: events.append({"e": "mending", "p": p.id, "x": p.x, "y": p.y})
		if p.mend < int(rules.mend[0]): continue
		p.mend = 0
		p.hp = mini(rules.hp, p.hp + int(rules.mend[1]))
		forges[here] = tick + int(rules.mend[2]) if rules.plates.is_empty() else NEVER
		if here == plate:
			plate = -1
			plate_at = tick + int(rules.plates[1])
		events.append({"e": "mended", "p": p.id, "x": p.x, "y": p.y})

## Горит одна плита на всю арену, пока кто-нибудь не починится. Не там, где пол вот-вот рухнет, и не под ногами.
func _kindle() -> void:
	if plate >= 0 and not forges.has(plate):       # ушла вместе с полом
		plate = -1
		plate_at = maxi(plate_at, tick + 10 * TPS)
	if plate >= 0 or tick < plate_at: return
	if duel > 0:                                   # в финале плита одна и загорается посередине, на виду у обоих
		if rules.last.is_empty() or cells[HUB] != FREE: return
		var hub := mid(HUB)
		forges[HUB] = tick
		plate = HUB
		plate_at = NEVER
		events.append({"e": "plate", "x": hub.x, "y": hub.y})
		return
	var v: Vector2i = PRESS[mini(phase + 1, PRESS.size() - 1)] if phase < PRESS.size() - 1 and tick > (int(rules.press[phase]) - 25) * TPS else Vector2i.ZERO
	var good := []
	for i: int in forges:
		var m := mid(i)
		if i % W < v.x or i % W >= W - v.x or i / W < v.y or i / W >= H - v.y or players.any(func(p: Player) -> bool: return p.alive and near(p, m.x, m.y, 30000)): continue
		good.append(i)
	if good.is_empty(): return
	plate = good[roll(good.size())]
	forges[plate] = tick
	var c := mid(plate)
	events.append({"e": "plate", "x": c.x, "y": c.y})

# ---------- усиления и подвоз ----------
func wants(p: Player, kind: int) -> bool:
	if kind == SHIELD: return not p.shield
	if kind == PLATE: return p.hp < rules.hp
	return p.up[kind] < (3 if p.forge < 0 or p.forge == kind else 2)

func _items() -> void:
	for it: Dictionary in items.duplicate():
		it.t += 1
		for n in PLAYERS:
			var p := players[_nth(n)]
			if not p.alive or p.fall > 0 or not near(p, it.x, it.y, 6200) or not wants(p, it.kind):
				continue
			items.erase(it)
			if it.kind == SHIELD: p.shield = true
			elif it.kind == PLATE: p.hp += 1
			else: p.up[it.kind] += 1
			if it.kind < 3 and p.up[it.kind] == 3 and rules.forge:
				p.forge = it.kind
				p.charge = rules.charge
				events.append({"e": "forge", "p": p.id, "kind": it.kind, "x": p.x, "y": p.y})
			events.append({"e": "pick", "p": p.id, "kind": it.kind, "x": it.x, "y": it.y})
			break

## Чтобы арена не пустела: сверху опускаются ящики, а когда котлов не осталось, то и котлы.
func _supply() -> void:
	if rules.blocks and duel == 0 and tick >= rules.supply[0] and (tick - rules.supply[0]) % int(rules.supply[1]) == 0:
		for kind: int in [CRATE, CRATE if supplies % 2 == 0 or cells.has(BOILER) or not grates.is_empty() or cells.has(POST) or not ice.is_empty() else BOILER]:
			for n in 40:
				var v := Vector2i(roll((W + 1) / 2), roll((H + 1) / 2))
				var m := v * U + Vector2i(U / 2, U / 2)
				if m.x < x0 + 2 * U or m.y < y0 + U:       # не под сходящийся борт
					if phase < PRESS.size() - 1 or m.x < x0 or m.y < y0: continue
				var all := mirrors(v)
				if not all.all(func(q): return empty(q.x, q.y) and not grates.has(q.y * W + q.x) and not drops.any(func(e): return e.c == q.y * W + q.x)):
					continue
				var full := drops.any(func(e): return e.t == DROP)   # с начинкой только первая четвёрка
				var what := ([PLATE, HEAT, SHIELD, CHAIN, PLATE, SPEED] if phase < 2 and rules.heal_loot else [SPEED, HEAT, SHIELD, CHAIN, HEAT, SPEED] if phase < 2 else [HEAT, CHAIN, SPEED, HEAT, CHAIN, SPEED])[supplies % 6] as int
				for q: Vector2i in all:
					drops.append({"c": q.y * W + q.x, "kind": kind, "loot": what if kind == CRATE and not full and rules.items else -1, "t": DROP})
				break
		supplies += 1
		events.append({"e": "supply"})
	for e: Dictionary in drops.duplicate():
		e.t -= 1
		if e.t > 0:
			continue
		var m := mid(e.c)
		var busy := cells[e.c] != FREE or m.x < x0 or m.x > x1 or m.y < y0 or m.y > y1
		var taken := players.any(func(p): return p.alive and absi(p.x - m.x) < U / 2 + BR and absi(p.y - m.y) < U / 2 + BR)
		if taken and not busy and e.t > -120:            # на голову не падает: ждёт, пока отойдут
			continue
		drops.erase(e)
		if busy or taken:
			continue
		cells[e.c] = e.kind
		if e.loot >= 0: loot[e.c] = e.loot
		changed += 1
		items = items.filter(func(it): return cell(it.x, it.y) != e.c)
		events.append({"e": "dropped", "x": m.x, "y": m.y, "kind": e.kind})

# ---------- замки, сундук и дуэль ----------
## Замки на стенах спадают волной от середины: под ними обычные кованые ящики.
func _gates() -> void:
	if rules.gate == 0 or tick < rules.gate or tick > rules.gate + 60: return
	if tick == rules.gate: events.append({"e": "gate"})
	for i in cells.size():
		if cells[i] != GATE or (absi(i % W - W / 2) + absi(i / W - H / 2)) * 4 > tick - rules.gate: continue
		var m := mid(i)
		events.append({"e": "unlock", "x": m.x, "y": m.y})
		cells[i] = IRON
		changed += 1

## В середину падает сундук: место видно за три секунды, удар разносит ящики вокруг. Внутри три усиления, хватает их кто успел.
func _chest() -> void:
	if rules.chest == 0 or duel > 0: return
	var m := mid(HUB)
	if tick == rules.chest - FALL: events.append({"e": "chest_soon", "x": m.x, "y": m.y})
	if tick != rules.chest: return
	for y: int in [-1, 0, 1]:
		for x: int in [-1, 0, 1]:
			var i := HUB + y * W + x
			if cells[i] == CRATE or cells[i] == IRON: _break(i, -1)
			elif cells[i] != PILLAR and cells[i] != FREE: _clear(i)
	drops = drops.filter(func(e): return e.c != HUB)
	cells[HUB] = CHEST
	chest_hp = rules.chest_hp
	changed += 1
	for p in players:                              # стоявших рядом отбрасывает, но не ранит
		if not p.alive or not near(p, m.x, m.y, 17000): continue
		var d := maxi(1, root((p.x - m.x) * (p.x - m.x) + (p.y - m.y) * (p.y - m.y)))
		p.kx = (p.x - m.x) * per(900) / d
		p.ky = (p.y - m.y) * per(900) / d
	events.append({"e": "chest", "x": m.x, "y": m.y})

func _crack(power: int, by: int) -> void:
	var m := mid(HUB)
	chest_hp -= power
	changed += 1
	events.append({"e": "crack", "p": by, "x": m.x, "y": m.y, "left": maxi(0, chest_hp)})
	if chest_hp > 0: return
	chest_hp = 0
	_clear(HUB)
	var kinds := [SPEED, HEAT, CHAIN, SHIELD] if int(rules.reap) > 0 else [SPEED, HEAT, CHAIN, SHIELD, PLATE]
	_shuffle(kinds)
	var spots := [HUB, HUB - 1, HUB + 1, HUB - W, HUB + W].filter(func(i): return cells[i] == FREE)
	for i in mini(3, spots.size()):
		var q := mid(spots[i])
		items = items.filter(func(it): return cell(it.x, it.y) != spots[i])
		items.append({"x": q.x, "y": q.y, "kind": kinds[i], "t": 0})
	events.append({"e": "open", "p": by, "x": m.x, "y": m.y})

## Железный великан: место видно за пять секунд. Если к этому мигу остались двое, не приходит.
func _colossus() -> void:
	if giant != null:
		giant.step(self)
		return
	if rules.giant.is_empty() or duel > 0: return
	var m := mid(HUB)
	if tick == int(rules.giant[0]) - COMING: events.append({"e": "giant_soon", "x": m.x, "y": m.y})
	if tick != int(rules.giant[0]): return
	giant = Giant.new(self)
	giant.land(self)

## Сколько тиков до его прихода, если место уже видно; иначе -1.
func coming() -> int:
	if rules.giant.is_empty() or duel > 0 or giant != null: return -1
	var left: int = int(rules.giant[0]) - tick
	return left if left > 0 and left <= COMING else -1

## Событие арены. Одно за раз: пока великан на поле или вот-вот выйдет, ждёт.
func _omen() -> void:
	if omen != null:
		if omen.step(self): omen = null
		return
	if omens >= rules.omens.size() or duel > 0 or giant != null or tick < int(rules.omens[omens]): return
	if not rules.giant.is_empty() and tick < int(rules.giant[0]) and tick > int(rules.giant[0]) - COMING - 1000: return
	omens += 1
	omen = Happening.new(self, int(rules.arena), omens > 1)

## Остались двое: ящики рассыпаются волной от середины, прятаться больше негде.
func _duel() -> void:
	if not rules.duel: return
	if duel == 0:
		if players.filter(func(p): return p.alive).size() != 2: return
		duel = tick
		if not rules.last.is_empty(): _last()
		elif rules.duel_step > 0 and not final():
			# Отдельная копия расписания для этого матча. Предупреждение остаётся за три секунды.
			var schedule: Array = rules.press.duplicate()
			var next := (tick + TPS - 1) / TPS
			for i in range(phase, schedule.size()):
				next = mini(int(schedule[i]), next + maxi(WARN / TPS + 2, int(rules.duel_step)))
				schedule[i] = next
			rules.press = schedule
		drops.clear()
		events.append({"e": "duel"})
	var k := tick - duel
	if k % 8 != 0 or k > 80: return
	for i in cells.size():
		if cells[i] != CRATE and cells[i] != IRON or absi(i % W - W / 2) + absi(i / W - H / 2) > k / 8 + 1: continue
		var m := mid(i)
		events.append({"e": "crush", "x": m.x, "y": m.y})
		_clear(i)
		loot.erase(i)

## Финал большого боя: здоровье у каждого какое осталось, четыре секунды передышки, и пол быстро сходится к середине, а там даёт подраться.
func _last() -> void:
	var how: Dictionary = rules.last
	for p in players:
		if not p.alive: continue
		p.safe = maxi(p.safe, how.truce)
		p.safe_all = p.safe
	for c in cores:
		if c.hits() and players[c.id].alive: _snap(c)
	if plate >= 0: forges[plate] = NEVER
	plate = -1
	plate_at = tick + int(how.plate) * TPS if int(how.plate) > 0 else NEVER
	var schedule: Array = rules.press.duplicate()
	var next := (tick + TPS - 1) / TPS
	for i in range(phase, schedule.size()):
		if i == phase and tick >= int(schedule[i]) * TPS - WARN: next = schedule[i]      # этот обвал уже объявлен
		else: next += int(how.gaps[i])
		schedule[i] = next
	rules.press = schedule
	rules.limit = maxi(int(rules.limit), next + int(how.tail))

func _end() -> void:
	for p in players:                              # ядро выбитого гаснет
		var c := cores[p.id]
		if not p.alive and c.by == p.id and c.state != LIE and not c.hits():
			c.state = LIE
			c.heat = 0
	if descent != null:
		if players[0].alive and not descent.done: return
		over = true
		winner = 0 if players[0].alive else -1
		players[0].place = 1 if players[0].alive else 2
		return
	var left := players.filter(func(p): return p.alive)
	if left.size() > 1 and tick < rules.limit * TPS:
		return
	over = true
	if left.size() > 1:                           # время вышло: у кого больше здоровья, потом выбитых, потом попаданий
		var worth := func(p: Player) -> int: return p.hp * 10000 + p.kills * 100 + mini(99, p.hits)
		left.sort_custom(func(a, b): return worth.call(a) > worth.call(b))
		var tie: bool = worth.call(left[0]) == worth.call(left[1])
		if pc:                                       # места всем, кто дожил: равные делят одно
			var place := 1
			for n in left.size():
				if n > 0 and worth.call(left[n]) != worth.call(left[n - 1]): place = n + 1
				left[n].place = place + int(tie and place == 1)
		if tie: left = []
	if not left.is_empty():
		winner = left[0].id
		left[0].place = 1
	elif pc:                                         # выбили друг друга разом: победителя нет
		for p in players: p.place = maxi(2, p.place)
	events.append({"e": "end", "winner": winner})
