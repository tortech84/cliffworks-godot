class_name Rules
## Oyunun kuralı. Ekrandan bağımsızdır, durum yalnızca burada değişir.
## Ağır olan iner, hafif olan aynı miktarda çıkar.

enum Kind { BUCKET, EMPTY, GRAIN, FLOUR, BREAD, STONE }
const WEIGHT := [3, 1, 3, 2, 1, 2]

## Bir durum: her yük için tür ve kat, ayrıca kaynakta kalan su.
class State:
	var kinds: PackedInt32Array
	var floors: PackedInt32Array
	var spring := 0

	func copy() -> State:
		var s := State.new()
		s.kinds = kinds.duplicate()
		s.floors = floors.duplicate()
		s.spring = spring
		return s

	func key() -> int:
		var k := spring
		for i in kinds.size():
			k = (k << 6) | (kinds[i] << 3) | floors[i]
		return k


static func initial(level: Dictionary) -> State:
	var s := State.new()
	for it in level.items:
		s.kinds.append(it[0])
		s.floors.append(it[1])
	s.spring = level.get("spring_water", 0)
	return s


static func weight(s: State, i: int) -> int:
	return WEIGHT[s.kinds[i]]


## i ile j bağlıyken inecek olanı verir, dengedeyse -1.
static func heavier(s: State, i: int, j: int) -> int:
	var d := weight(s, i) - weight(s, j)
	return -1 if d == 0 else (i if d > 0 else j)


static func max_pull(level: Dictionary, s: State, heavy: int, light: int) -> int:
	if weight(s, heavy) <= weight(s, light):
		return 0
	return mini(s.floors[heavy] - 1, int(level.floors) - s.floors[light])


static func can_pour(s: State, i: int) -> bool:
	return s.kinds[i] == Kind.BUCKET


static func can_fill(level: Dictionary, s: State, i: int) -> bool:
	return s.kinds[i] == Kind.EMPTY and s.spring > 0 and s.floors[i] == level.get("spring", 0)


## Hamleler: ["pull", ağır, hafif, kat], ["lower", yük, kat], ["pour", kova], ["fill", kova]
static func apply(level: Dictionary, s: State, m: Array) -> State:
	var n := s.copy()
	match m[0]:
		"pull":
			if m[1] == m[2] or m[3] < 1 or m[3] > max_pull(level, s, m[1], m[2]):
				return null
			n.floors[m[1]] -= m[3]
			n.floors[m[2]] += m[3]
		"lower":
			if m[2] < 1 or s.floors[m[1]] - m[2] < 1:
				return null
			n.floors[m[1]] -= m[2]
		"pour":
			if not can_pour(s, m[1]):
				return null
			var mill: int = level.get("mill", 0)
			if mill > 0 and mill < s.floors[m[1]]:
				for j in n.kinds.size():
					if n.kinds[j] == Kind.GRAIN and n.floors[j] == mill:
						n.kinds[j] = Kind.FLOUR
			n.kinds[m[1]] = Kind.EMPTY
		"fill":
			if not can_fill(level, s, m[1]):
				return null
			n.kinds[m[1]] = Kind.BUCKET
			n.spring -= 1
	for j in n.kinds.size():
		if n.kinds[j] == Kind.FLOUR and n.floors[j] == level.get("oven", 0):
			n.kinds[j] = Kind.BREAD
	return n


## Bir hamlenin harcadığı: [su, halat (inen yükün geçtiği kat), hamle]
static func cost(m: Array) -> Array:
	return [1 if m[0] == "pour" else 0, m[-1] if m[0] in ["pull", "lower"] else 0, 1]


## Hedef: [tür, kat, adet]. Kat 0 ise nerede olduğu önemli değildir.
static func goal_count(s: State, g: Array) -> int:
	var c := 0
	for i in s.kinds.size():
		if s.kinds[i] == g[0] and (g[1] == 0 or s.floors[i] == g[1]):
			c += 1
	return c


static func solved(level: Dictionary, s: State) -> bool:
	for g in level.goals:
		if goal_count(s, g) < g[2]:
			return false
	return true


static func moves(level: Dictionary, s: State) -> Array:
	var out := []
	var n := s.kinds.size()
	for i in n:
		for j in n:
			if i != j:
				for d in range(1, max_pull(level, s, i, j) + 1):
					out.append(["pull", i, j, d])
		for d in range(1, s.floors[i]):
			out.append(["lower", i, d])
		if can_pour(s, i):
			out.append(["pour", i])
		if can_fill(level, s, i):
			out.append(["fill", i])
	return out
