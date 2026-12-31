# Бойцы, вещи и великан в полный рост

Порядок для арены: скрипты кладутся поверх `art/weight/print/` в рабочую папку, пути вверху файлов ведут на неё.

1. Бойцы: `tall.sh` снимает части с 16 сторон (`tall.py`), `tprint.py` печатает штрихом, `tpack.py` собирает `tall.webp`.
2. Вещи арены: `kit.sh` (`stand.py kit …`), потом `tkit.py палитра tall_N.webp таблица.bin`. Новая арена = новая палитра и набор в `tkit.py`, номер в `Tall.READY`.
3. Великан: `colos.py часть папка 96`, потом `gprint.py tall_big.webp таблица.bin лист.jpg`.
4. Таблицы: `tmap.py weight/tall_map.gd men.bin 1=kit.bin BIG=giant.bin`.

В игре: `weight/tall.gd` (бойцы, вещи, порядок слоёв), `weight/big.gd` (великан). Правила боя от вида не зависят.
