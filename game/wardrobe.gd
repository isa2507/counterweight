class_name Wardrobe
extends RefCounted
## Каталог внешности. Новый предмет = сетка в hero.glb + строка здесь.
## На правила боя внешность не влияет.

const SLOTS := {
	"face": ["face_a", "face_b", "face_c"],
	"hair": ["hair_tousle", "hair_bob", ""],
	"hat": ["hat_storm", "hat_beanie", "hat_aviator", ""],
	"outfit": ["coat", "overall"],
	"shoes": ["boots", "sneakers"],
	"acc": ["", "acc_scarf"],
}
const TITLES := {
	"face": "Лицо", "hair": "Волосы", "hat": "Шапка", "outfit": "Одежда", "shoes": "Обувь", "acc": "Аксессуар",
	"skin": "Кожа", "hair_c": "Цвет волос", "color": "Цвет",
}
const SKINS := [Color("ffcfa3"), Color("f2b083"), Color("c98556"), Color("8a5636")]
const HAIRS := [Color("8a4a2c"), Color("2f2a45"), Color("f0b64a"), Color("e8654a"), Color("7fd6d0")]
## Основной цвет, тёмный, отделка
const COLORS := [
	[Color("ff5340"), Color("b92c3a"), Color("ffcb45")],
	[Color("ffc21f"), Color("d98612"), Color("fbeed0")],
	[Color("7d5cff"), Color("4c35b8"), Color("ffd98a")],
	[Color("ff72b6"), Color("c83f8c"), Color("d8f3f6")],
	[Color("2fb4e8"), Color("1c74b5"), Color("ffe6bd")],
	[Color("6cc64a"), Color("3a8a3a"), Color("ffe6bd")],
]
## Четыре разных образа для матча
const TEAM := [
	{"face": 0, "hair": 0, "hat": 2, "outfit": 0, "shoes": 0, "acc": 1, "skin": 0, "hair_c": 0, "color": 0},
	{"face": 2, "hair": 0, "hat": 1, "outfit": 1, "shoes": 1, "acc": 0, "skin": 2, "hair_c": 1, "color": 1},
	{"face": 0, "hair": 1, "hat": 0, "outfit": 0, "shoes": 0, "acc": 0, "skin": 1, "hair_c": 3, "color": 2},
	{"face": 1, "hair": 1, "hat": 3, "outfit": 1, "shoes": 0, "acc": 0, "skin": 0, "hair_c": 4, "color": 3},
]
