extends SceneTree
## godot --headless --path . -s tests/run.gd
var fails := 0

func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		printerr("HATA: ", what)

func _init() -> void:
	var K := Rules.Kind
	# Tasarım dosyasındaki örnek, adım adım.
	var lv: Dictionary = Levels.ALL[1]
	var s := Rules.initial(lv)
	check(Rules.max_pull(lv, s, 0, 1) == 4, "kova 4 kat inebilir")
	check(Rules.max_pull(lv, s, 1, 0) == 0, "hafif olan inemez")
	check(Rules.heavier(s, 0, 2) == -1, "kova ve buğday dengede")
	check(Rules.apply(lv, s, ["pull", 1, 0, 1]) == null, "geçersiz hamle reddedilir")
	s = Rules.apply(lv, s, ["pull", 0, 1, 3])
	check(s.floors[0] == 2 and s.floors[1] == 4 and s.kinds[1] == K.BREAD, "un pişer")
	s = Rules.apply(lv, s, ["pour", 0])
	check(s.kinds[2] == K.FLOUR and s.kinds[0] == K.EMPTY and Rules.solved(lv, s), "tek kovadan iki iş")
	# Değirmenle aynı kattan dökülen su çarkı çevirmez.
	s = Rules.apply(lv, Rules.initial(lv), ["lower", 0, 4])
	s = Rules.apply(lv, s, ["pour", 0])
	check(s.kinds[2] == K.GRAIN, "düşüş yoksa öğütme yok")
	check(not Solver.solve(lv, s).found, "boşa dökülünce çözüm kalmaz")
	for l in Levels.ALL:
		check_level(l)
	print("Testler tamam, hata: ", fails)
	quit(1 if fails else 0)

func check_level(l: Dictionary) -> void:
	var used := []
	for k in ["oven", "mill", "spring"]:
		if l.has(k):
			check(not l[k] in used, l.id + ": bir katta tek yapı olur")
			used.append(l[k])
	var t := Time.get_ticks_msec()
	var r := Solver.solve(l, Rules.initial(l))
	var ms := Time.get_ticks_msec() - t
	check(r.found, l.id + " çözülür")
	var best := best_cost(l, r.path.size())
	print(l.id, " hamle=", r.path.size(), " en iyi=", best, " ", ms, " ms, durum=", r.seen, " ", r.path)
	check(best == l.par, "%s par %s olmalı, %s yazıyor" % [l.id, best, l.par])

## En az hamleli çözümler içinde en az su, sonra en az halat.
func best_cost(l: Dictionary, depth: int) -> Array:
	var layer := {}
	var s0 := Rules.initial(l)
	layer[s0.key()] = [s0, 0, 0]
	var best := []
	for d in depth:
		var next := {}
		for v in layer.values():
			for m in Rules.moves(l, v[0]):
				var n := Rules.apply(l, v[0], m)
				var c := Rules.cost(m)
				var e := [n, v[1] + c[0], v[2] + c[1]]
				if Rules.solved(l, n):
					var b := [e[1], e[2], d + 1]
					if best.is_empty() or b < best:
						best = b
				var k := n.key()
				if not next.has(k) or [e[1], e[2]] < [next[k][1], next[k][2]]:
					next[k] = e
		layer = next
	return best
