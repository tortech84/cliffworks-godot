class_name Levels
## Fırın Kayası'nın siparişleri: 7 sipariş ve bölümün büyük işi. items: [tür, kat]. goals: [tür, kat, adet].
## par: en iyi çözümün [su, halat, hamle] değerleri. tests/run.gd bunları doğrular.

const K := Rules.Kind

const ALL := [
	{id = "O1", floors = 5, oven = 4,
		items = [[K.BUCKET, 5], [K.FLOUR, 1]],
		goals = [[K.BREAD, 4, 1]], par = [0, 3, 1]},
	{id = "O2", floors = 5, oven = 4, mill = 1,
		items = [[K.BUCKET, 5], [K.FLOUR, 1], [K.GRAIN, 1]],
		goals = [[K.BREAD, 4, 1], [K.FLOUR, 0, 1]], par = [1, 3, 2]},
	{id = "O3", floors = 5, oven = 4, mill = 1, spring = 5, spring_water = 1,
		items = [[K.BUCKET, 5], [K.FLOUR, 1], [K.GRAIN, 4]],
		goals = [[K.BREAD, 4, 2]], par = [1, 6, 4]},
	{id = "O4", floors = 5, oven = 3, mill = 1, spring = 5, spring_water = 1,
		items = [[K.BUCKET, 4], [K.GRAIN, 3], [K.FLOUR, 2]],
		goals = [[K.BREAD, 3, 2]], par = [1, 5, 5]},
	{id = "O5", floors = 5, oven = 3, mill = 1, spring = 4, spring_water = 1,
		items = [[K.BUCKET, 5], [K.GRAIN, 3], [K.FLOUR, 1], [K.STONE, 1]],
		goals = [[K.BREAD, 3, 2]], par = [1, 5, 5]},
	{id = "O6", floors = 6, oven = 3, mill = 2, spring = 6, spring_water = 1,
		items = [[K.BUCKET, 5], [K.GRAIN, 4], [K.FLOUR, 6], [K.STONE, 1]],
		goals = [[K.BREAD, 3, 2]], par = [1, 6, 6]},
	{id = "O7", floors = 5, oven = 4, mill = 1, spring = 5, spring_water = 2,
		items = [[K.BUCKET, 4], [K.GRAIN, 4], [K.GRAIN, 3], [K.STONE, 5]],
		goals = [[K.BREAD, 4, 2]], par = [2, 9, 8]},
	{id = "O8", floors = 6, oven = 4, mill = 1, spring = 6, spring_water = 2,
		items = [[K.BUCKET, 5], [K.GRAIN, 2], [K.GRAIN, 2], [K.STONE, 5]],
		goals = [[K.BREAD, 4, 2]], par = [2, 8, 9]},
]
