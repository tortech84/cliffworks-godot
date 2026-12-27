class_name Solver
## Bir durumdan en az hamleli çözümü arar. Testler ve oyundaki ipucu kullanır.

## Çözüm yoksa found=false. limit aşılırsa capped=true.
static func solve(level: Dictionary, start: Rules.State, limit := 400000) -> Dictionary:
	var seen := {start.key(): true}
	var layer := [[start, null, []]]  # durum, önceki düğüm, hamle
	var depth := 0
	if Rules.solved(level, start):
		return {found = true, capped = false, path = [], seen = 1}
	while not layer.is_empty():
		depth += 1
		var next := []
		for node in layer:
			for m in Rules.moves(level, node[0]):
				var n := Rules.apply(level, node[0], m)
				var k := n.key()
				if seen.has(k):
					continue
				seen[k] = true
				var nn := [n, node, m]
				if Rules.solved(level, n):
					var path := []
					var p = nn
					while p[1] != null:
						path.push_front(p[2])
						p = p[1]
					return {found = true, capped = false, path = path, seen = seen.size()}
				next.append(nn)
			if seen.size() > limit:
				return {found = false, capped = true, path = [], seen = seen.size()}
		layer = next
	return {found = false, capped = false, path = [], seen = seen.size()}
