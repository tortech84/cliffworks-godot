class_name Board
extends Control
## Uçurumu çizer, parmağı/fareyi hamleye çevirir ve geçmişi tutar.
## Kural burada değildir: her hamle Rules.apply ile yapılır.

signal changed
signal solved
signal say(key: String)
signal replay_done

const INK := Color("3a2a22")
const WOOD := Color("9a5a2e")
const WOOD_D := Color("6f3d1f")
const ROPE := Color("fff6e0")
const GOLD := Color("e0a12e")
const WATER := Color("5cc4c4")
const COLORS := [Color("a5602f"), Color("a5602f"), Color("e2ac3f"), Color("fbf4e4"), Color("c97a34"), Color("8f979c")]

var level: Dictionary
var state: Rules.State
var history: Array = []   # her öğe: [önceki durum, hamle, sonraki durum]
var cursor := 0
var pair := []            # halatla bağlı iki yük
var busy := false
var replaying := false

var font: Font
var vis: PackedFloat32Array      # yüklerin ekrandaki katı
var vis_kinds: PackedInt32Array
var wheel_a := 0.0
var wheel_v := 0.0
var pulley_a := 0.0
var stream := 0.0                # 0..1 akan su
var stream_from := 0
var smoke := 0.0
var clock := 0.0
var shake := PackedFloat32Array()
var show_hand := false
var tween: Tween

enum Drag { NONE, PRESS, ROPE, LOWER, PULL }
var drag := Drag.NONE
var di := -1
var d_start: Vector2
var d_pos: Vector2
var d_amount := 0.0
var d_tick := 0
var warned := false
var backdrop: Control


func _ready() -> void:
	backdrop = Control.new()
	backdrop.show_behind_parent = true
	backdrop.mouse_filter = MOUSE_FILTER_IGNORE
	backdrop.draw.connect(_draw_backdrop)
	add_child(backdrop)
	resized.connect(backdrop.queue_redraw)


func load_level(l: Dictionary) -> void:
	level = l
	history = []
	show_hand = l.id == "O1"
	smoke = 0.0
	_reset_to(Rules.initial(l), 0)
	backdrop.queue_redraw()


func restart() -> void:
	_reset_to(Rules.initial(level), 0)
	history = []
	changed.emit()


func _reset_to(s: Rules.State, c: int) -> void:
	if tween:
		tween.kill()
	busy = false
	replaying = false
	stream = 0.0
	wheel_v = 0.0
	drag = Drag.NONE
	pair = []
	state = s
	cursor = c
	vis = PackedFloat32Array()
	for f in s.floors:
		vis.append(f)
	vis_kinds = s.kinds.duplicate()
	shake.resize(vis.size())
	shake.fill(0.0)
	changed.emit()


## Harcananlar: [su, halat, hamle]
func cost() -> Array:
	var c := [0, 0, 0]
	for i in cursor:
		var m := Rules.cost(history[i][1])
		for k in 3:
			c[k] += m[k]
	return c


func bucket() -> int:
	for i in state.kinds.size():
		if state.kinds[i] <= Rules.Kind.EMPTY:
			return i
	return -1


# --- Hamleler -------------------------------------------------------------

func play(m: Array) -> bool:
	if busy:
		return false
	var n := Rules.apply(level, state, m)
	if n == null:
		return false
	say.emit("")
	history.resize(cursor)
	history.append([state, m, n])
	cursor += 1
	show_hand = false
	_animate(state, m, n)
	state = n
	changed.emit()
	return true


func undo() -> void:
	if busy or cursor == 0:
		return
	cursor -= 1
	_rewind(history[cursor][0], history[cursor][1])


func redo() -> void:
	if busy or cursor >= history.size():
		return
	var h: Array = history[cursor]
	cursor += 1
	_animate(state, h[1], h[2])
	state = h[2]
	changed.emit()


func replay() -> void:
	var moves := history.slice(0, cursor)
	_reset_to(Rules.initial(level), 0)
	replaying = true
	for h in moves:
		await get_tree().create_timer(0.35).timeout
		if not replaying:
			return
		redo()
		while busy:
			await get_tree().process_frame
		if not replaying:
			return
	await get_tree().create_timer(0.7).timeout
	if replaying:
		replaying = false
		replay_done.emit()


func _new_tween() -> Tween:
	if tween:
		tween.kill()
	busy = true
	tween = create_tween()
	return tween


func _slide(t: Tween, i: int, to: float, time: float, first: bool) -> void:
	var tw := (t if first else t.parallel()).tween_method(_set_vis.bind(i, first), vis[i], to, time)
	tw.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _set_vis(v: float, i: int, lead: bool) -> void:
	if lead:
		pulley_a += (v - vis[i]) * 2.0
		_tick(v)
	vis[i] = v


func _tick(v: float) -> void:
	var k := roundi(v * 2.0)
	if k != d_tick:
		d_tick = k
		Sfx.play("tick")


func _animate(from: Rules.State, m: Array, to: Rules.State) -> void:
	var t := _new_tween()
	match m[0]:
		"pull", "lower":
			var i: int = m[1]
			if m[0] == "pull":
				pair = [m[1], m[2]]
			var time := clampf(absf(vis[i] - to.floors[i]) * 0.38, 0.08, 1.6)
			_slide(t, i, to.floors[i], time, true)
			if m[0] == "pull":
				_slide(t, m[2], to.floors[m[2]], time, false)
		"pour":
			stream_from = from.floors[m[1]]
			Sfx.play("pour")
			var hits: bool = level.get("mill", 0) > 0 and stream_from > level.get("mill", 0)
			t.tween_property(self, "stream", 1.0, 0.45)
			t.tween_callback(func(): wheel_v = 7.0 if hits else 0.0)
			t.tween_interval(0.6)
			t.tween_callback(func(): vis_kinds[m[1]] = Rules.Kind.EMPTY)
			t.tween_property(self, "stream", 0.0, 0.3)
		"fill":
			Sfx.play("fill")
			t.tween_interval(0.35)
	t.tween_callback(_settle.bind(from, m, to))


func _settle(from: Rules.State, m: Array, to: Rules.State) -> void:
	busy = false
	vis_kinds = to.kinds.duplicate()
	var baked := false
	var milled := false
	for i in to.kinds.size():
		baked = baked or (from.kinds[i] == Rules.Kind.FLOUR and to.kinds[i] == Rules.Kind.BREAD)
		milled = milled or (from.kinds[i] == Rules.Kind.GRAIN and to.kinds[i] == Rules.Kind.FLOUR)
	if baked:
		smoke = 1.0
	if baked or milled:
		Sfx.play("bake")
	elif m[0] == "pour" and not replaying:
		say.emit("M_NOGRAIN" if from.floors[m[1]] > level.get("mill", 0) and level.has("mill") else "M_WASTE")
	changed.emit()
	if not replaying and Rules.solved(level, to):
		solved.emit()


func _rewind(to: Rules.State, m: Array) -> void:
	state = to
	vis_kinds = to.kinds.duplicate()
	var t := _new_tween()
	t.tween_interval(0.01)
	if m[0] == "pull":
		pair = [m[1], m[2]]
	for i in vis.size():
		if not is_equal_approx(vis[i], to.floors[i]):
			t.parallel().tween_method(_set_vis.bind(i, i == m[1]), vis[i], float(to.floors[i]), 0.3).set_trans(Tween.TRANS_SINE)
	t.tween_callback(func(): busy = false)
	changed.emit()


# --- Yerleşim -------------------------------------------------------------

func fh() -> float:
	return (size.y - 190.0) / level.floors

func wall_w() -> float:
	return minf(size.x * 0.3, 330.0)

func lane_w() -> float:
	return (minf(size.x, 1080.0) - wall_w() - 20.0) / vis.size()

func lane_x(i: int) -> float:
	return wall_w() + 10.0 + lane_w() * (i + 0.5)

func floor_y(f: float) -> float:
	return size.y - 70.0 - (f - 1.0) * fh()

func item_r() -> float:
	return minf(minf(lane_w() * 0.36, fh() * 0.33), 78.0)

func item_pos(i: int) -> Vector2:
	return Vector2(lane_x(i) + sin(shake[i] * 40.0) * shake[i] * 30.0, floor_y(vis[i]) - item_r())

## Halatın yüke bağlandığı nokta.
func hook(i: int) -> Vector2:
	var low := vis_kinds[i] == Rules.Kind.BREAD
	return item_pos(i) - Vector2(0, item_r() * (0.1 if low else 0.95))

func beam_y() -> float:
	return 58.0


# --- Girdi ----------------------------------------------------------------

func _hit(p: Vector2, slack: float) -> int:
	var best := -1
	var bd := INF
	for i in vis.size():
		var q := item_pos(i)
		if absf(p.x - q.x) < lane_w() * 0.55 and absf(p.y - q.y) < fh() * slack:
			var d := p.distance_to(q)
			if d < bd:
				bd = d
				best = i
	return best


func _gui_input(e: InputEvent) -> void:
	if busy or replaying:
		return
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			di = _hit(e.position, 0.6)
			if di >= 0:
				drag = Drag.PRESS
				d_start = e.position
				d_pos = e.position
				d_amount = 0.0
				warned = false
		else:
			_release()
	elif e is InputEventMouseMotion and drag != Drag.NONE:
		d_pos = e.position
		_drag_move()


func _drag_move() -> void:
	var d := d_pos - d_start
	if drag == Drag.PRESS and d.length() < 22.0:
		return
	var tied: bool = di in pair
	var over := _hit(d_pos, 0.45)
	var third := over >= 0 and over != di and not over in pair
	if drag == Drag.PULL and not third:
		_drag_pull(d.y)
		return
	var own := absf(d_pos.x - lane_x(di)) < lane_w() * 0.5
	if tied and own and not third and absf(d.y) > absf(d.x):
		drag = Drag.PULL
		_drag_pull(d.y)
	elif own and not tied:
		drag = Drag.LOWER
		d_amount = clampf(d.y / fh(), 0.0, state.floors[di] - 1.0)
		vis[di] = state.floors[di] - d_amount
		_tick(vis[di])
		if d.y < -50.0 and not warned:
			_warn("M_ALONE")
	else:
		drag = Drag.ROPE
		d_amount = 0.0
		for i in vis.size():
			vis[i] = state.floors[i]


func _drag_pull(dy: float) -> void:
	var o: int = pair[0] if pair[1] == di else pair[1]
	var h := Rules.heavier(state, di, o)
	if h < 0:
		if not warned:
			_warn("M_EVEN")
		return
	var l: int = o if h == di else di
	var want := (dy if h == di else -dy) / fh()
	var room := Rules.max_pull(level, state, h, l)
	if want < -0.25 and not warned:
		_warn("M_WRONG")
	var before := vis[h]
	d_amount = clampf(want, 0.0, room)
	vis[h] = state.floors[h] - d_amount
	vis[l] = state.floors[l] + d_amount
	pulley_a += (vis[h] - before) * 2.0
	_tick(vis[h])


func _warn(key: String) -> void:
	warned = true
	shake[di] = 0.5
	Sfx.play("no")
	say.emit(key)


func rope_target() -> int:
	var t := _hit(d_pos, 0.65)
	return -1 if t == di else t


func _release() -> void:
	var was := drag
	drag = Drag.NONE
	var steps := roundi(d_amount)
	match was:
		Drag.ROPE:
			var t := rope_target()
			if t >= 0:
				tie(di, t)
		Drag.LOWER:
			if steps == 0 or not play(["lower", di, steps]):
				_snap_back()
			elif di in pair:
				pair = []
		Drag.PULL:
			var o: int = pair[0] if pair[1] == di else pair[1]
			var h := Rules.heavier(state, di, o)
			if steps == 0 or h < 0 or not play(["pull", h, o if h == di else di, steps]):
				_snap_back()


func tie(a: int, b: int) -> void:
	pair = [a, b]
	Sfx.play("tie")
	say.emit("M_EVEN" if Rules.heavier(state, a, b) < 0 else "M_TIED")


func _snap_back() -> void:
	var t := _new_tween()
	t.tween_interval(0.01)
	for i in vis.size():
		t.parallel().tween_method(_set_vis.bind(i, false), vis[i], float(state.floors[i]), 0.15)
	t.tween_callback(func(): busy = false)


# --- Çizim ----------------------------------------------------------------

func _process(dt: float) -> void:
	if level.is_empty() or not is_visible_in_tree():
		return
	clock += dt
	wheel_a += wheel_v * dt
	if stream < 0.5:
		wheel_v = move_toward(wheel_v, 0.0, dt * 6.0)
	smoke = move_toward(smoke, 0.35 if Rules.Kind.BREAD in vis_kinds else 0.0, dt * 0.3)
	for i in shake.size():
		shake[i] = move_toward(shake[i], 0.0, dt)
	queue_redraw()


func _box(c: CanvasItem, r: Rect2, col: Color, rad := 10.0) -> void:
	var s := StyleBoxFlat.new()
	s.bg_color = col
	s.set_corner_radius_all(int(rad))
	c.draw_style_box(s, r)


func _disc(p: Vector2, r: float, col: Color, c: CanvasItem = self) -> void:
	c.draw_circle(p, r, col, true, -1.0, true)


## Kenarı yumuşatılmış dolgu.
func _poly(pts: PackedVector2Array, col: Color) -> void:
	draw_colored_polygon(pts, col)
	var o := pts.duplicate()
	o.append(pts[0])
	draw_polyline(o, col, 2.0, true)


func _txt(c: CanvasItem, p: Vector2, s: String, fs: int, col: Color, w := 400.0) -> void:
	c.draw_string(font, p + Vector2(-w / 2, fs * 0.35), s, HORIZONTAL_ALIGNMENT_CENTER, w, fs, col)


func _draw_backdrop() -> void:
	if level.is_empty():
		return
	var c := backdrop
	var w := wall_w()
	var H := fh()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	# Uçurum taşları
	var top := floor_y(level.floors) - H
	c.draw_rect(Rect2(0, top, w, size.y - top), Color("a9622f"))
	var bh := H / 3.0
	for row in int((size.y - top) / bh) + 1:
		var x := -rng.randf_range(0, 90)
		while x < w - 4:
			var bw := minf(rng.randf_range(80, 150), w - x)
			var col := Color("d08a4c").lerp(Color("c17239"), rng.randf())
			_box(c, Rect2(x + 2, top + row * bh + 2, bw - 4, bh - 4), col, 9)
			x += bw
	for f in range(1, int(level.floors) + 1):
		var y := floor_y(f)
		var st := _station(f)
		if st != "":
			var tint := {"OVEN": Color("e8643c"), "MILL": Color("b9813f"), "SPRING": Color("2f9c9c")}[st] as Color
			tint.a = 0.26
			c.draw_rect(Rect2(w, y - H + 14, size.x - w, H - 14), tint)
		# Kemerli oyuk
		var r := minf(w * 0.36, H * 0.4)
		var cx := w * 0.56
		var ay := y - H * 0.9 + r
		_disc(Vector2(cx, ay), r + 10, Color("f6ecd8"), c)
		c.draw_rect(Rect2(cx - r - 10, ay, r * 2 + 20, y - ay), Color("f6ecd8"))
		_disc(Vector2(cx, ay), r, Color("4a2c20"), c)
		c.draw_rect(Rect2(cx - r, ay, r * 2, y - ay), Color("4a2c20"))
		# İskele
		_box(c, Rect2(8, y, size.x - 16, 16), WOOD, 5)
		c.draw_rect(Rect2(12, y + 11, size.x - 24, 5), WOOD_D)
		_box(c, Rect2(8, y - 50, 44, 46), Color("f6ecd8"), 10)
		_txt(c, Vector2(30, y - 27), str(f), 36, INK, 60)
	# Makara kirişi
	_box(c, Rect2(w * 0.5, beam_y() - 40, size.x - w * 0.5 - 12, 22), WOOD_D, 6)
	_box(c, Rect2(w * 0.62, beam_y() - 30, 24, top - beam_y() + 40), WOOD_D, 4)


func _station(f: int) -> String:
	for k in ["oven", "mill", "spring"]:
		if level.get(k, 0) == f:
			return k.to_upper()
	return ""


func _draw() -> void:
	if level.is_empty() or fh() < 60.0:
		return
	for f in range(1, int(level.floors) + 1):
		var st := _station(f)
		if st != "":
			_draw_station(st, f)
	if stream > 0.0:
		_draw_stream()
	_draw_sea()
	_draw_ropes()
	for i in vis.size():
		_draw_item(i)
	if show_hand and drag == Drag.NONE and not busy:
		_draw_hand()


func _draw_station(st: String, f: int) -> void:
	var w := wall_w()
	var H := fh()
	var y := floor_y(f)
	var r := minf(w * 0.36, H * 0.4)
	var c := Vector2(w * 0.56, y - r * 0.75)
	match st:
		"OVEN":
			var dome := PackedVector2Array()
			for k in 25:
				dome.append(Vector2(c.x, y - r * 0.4) + Vector2.from_angle(PI + PI * k / 24) * r * 0.86)
			_poly(dome, Color("d9826b"))
			draw_rect(Rect2(c.x - r * 0.9, y - r * 0.45, r * 1.8, r * 0.45), Color("b9604b"))
			var lit := 0.45 + 0.55 * smoke + 0.06 * sin(clock * 9.0)
			_disc(Vector2(c.x, y - r * 0.42), r * 0.4, INK)
			_disc(Vector2(c.x, y - r * 0.36), r * 0.32, Color("ff9a3c").lerp(Color("ffe08a"), lit) * Color(1, 1, 1, lit))
			for k in 4:
				var p := fposmod(clock * 0.35 + k * 0.25, 1.0)
				_disc(Vector2(c.x + r * 0.6 + sin(p * 5.0 + k) * 10.0, y - r * 1.2 - p * H * 0.55), 8 + p * 22, Color(1, 1, 1, smoke * (1 - p) * 0.8))
		"MILL":
			var hub := Vector2(c.x, y - r * 0.95)
			draw_arc(hub, r * 0.85, 0, TAU, 40, WOOD, 13, true)
			draw_arc(hub, r * 0.5, 0, TAU, 28, WOOD_D, 5, true)
			for k in 8:
				var a := wheel_a + k * TAU / 8
				var v := Vector2.from_angle(a)
				draw_line(hub, hub + v * r * 0.85, WOOD, 7, true)
				var q := hub + v * r * 0.9
				draw_line(q - v.orthogonal() * 14, q + v.orthogonal() * 14, WOOD_D, 11, true)
			_disc(hub, 13, GOLD)
		"SPRING":
			var left: int = state.spring
			_box(self, Rect2(c.x - r * 0.8, y - r * 0.7, r * 1.6, r * 0.7), Color("e9dcc3"), 12)
			_box(self, Rect2(c.x - r * 0.68, y - r * 0.6, r * 1.36, r * 0.42), WATER if left > 0 else Color("b8ab94"), 9)
			for k in left:
				_drop(Vector2(c.x + (k - (left - 1) * 0.5) * 46, y - r * 1.15 + sin(clock * 3 + k) * 4), 17)
	var name_ := tr(st)
	var tw := font.get_string_size(name_, HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x + 28
	_box(self, Rect2(size.x - tw - 14, y - H + 24, tw, 42), Color(1, 0.97, 0.9, 0.85), 14)
	_txt(self, Vector2(size.x - tw / 2 - 14, y - H + 45), name_, 32, INK, tw)


func _drop(p: Vector2, r: float) -> void:
	_disc(p, r, WATER)
	_poly(PackedVector2Array([p + Vector2(-r * 0.9, -r * 0.4), p + Vector2(0, -r * 2), p + Vector2(r * 0.9, -r * 0.4)]), WATER)


func _draw_stream() -> void:
	var y0 := floor_y(stream_from) - 12.0
	var x := wall_w() - 8.0
	var b := bucket()
	var bx := lane_x(b) if b >= 0 else x + 100
	draw_line(Vector2(bx, y0), Vector2(x, y0), WATER, 14, true)
	var y1 := lerpf(y0, size.y - 30, stream)
	draw_line(Vector2(x, y0), Vector2(x, y1), WATER, 26, true)
	draw_line(Vector2(x - 4, y0), Vector2(x - 4, y1), Color(1, 1, 1, 0.45), 6, true)
	if stream > 0.95:
		for k in 5:
			_disc(Vector2(x + (k - 2) * 20, size.y - 34 - absf(sin(clock * 11 + k * 1.7)) * 22), 13, Color(1, 1, 1, 0.85))


func _draw_sea() -> void:
	for l in 2:
		var pts := PackedVector2Array()
		var y := size.y - 36.0 + l * 16
		var n := 24
		for k in n + 1:
			var x := size.x * k / n
			pts.append(Vector2(x, y + sin(x * 0.014 + clock * (1.3 + l * 0.5) + l * 2) * 6))
		pts.append(Vector2(size.x, size.y))
		pts.append(Vector2(0, size.y))
		_poly(pts, Color("3aa3a8") if l == 0 else Color("1f7f8c"))


func _pulley(x: float) -> void:
	var c := Vector2(x, beam_y())
	draw_arc(c, 27, 0, TAU, 28, GOLD, 9, true)
	for k in 4:
		draw_line(c, c + Vector2.from_angle(pulley_a + k * TAU / 4) * 26, GOLD, 5, true)
	_disc(c, 7, WOOD_D)


func _draw_ropes() -> void:
	for i in vis.size():
		_pulley(lane_x(i))
	if pair.size() == 2:
		var a: int = pair[0] if lane_x(pair[0]) < lane_x(pair[1]) else pair[1]
		var b: int = pair[1] if a == pair[0] else pair[0]
		var ya := beam_y()
		draw_polyline(PackedVector2Array([hook(a), Vector2(lane_x(a), ya - 27), Vector2(lane_x(b), ya - 27), hook(b)]), ROPE, 8, true)
	if drag == Drag.ROPE:
		var t := rope_target()
		var p := item_pos(t) if t >= 0 else d_pos
		draw_line(item_pos(di), p, ROPE, 9, true)
		_disc(p, 16, ROPE)
		if t >= 0:
			draw_arc(p, item_r() + 16, 0, TAU, 40, Color.WHITE, 8, true)
	# Bırakınca duracağı yer
	if drag in [Drag.LOWER, Drag.PULL] and d_amount > 0.05:
		for i in vis.size():
			if not is_equal_approx(vis[i], state.floors[i]):
				var q := Vector2(lane_x(i), floor_y(roundf(vis[i])) - item_r())
				draw_arc(q, item_r() + 8, 0, TAU, 40, Color(1, 1, 1, 0.8), 5, true)


func _draw_item(i: int) -> void:
	var p := item_pos(i)
	var r := item_r()
	var k := vis_kinds[i]
	var col: Color = COLORS[k]
	match k:
		Rules.Kind.BUCKET, Rules.Kind.EMPTY:
			draw_arc(p + Vector2(0, -r * 0.3), r * 0.72, PI, TAU, 20, INK, 6, true)
			var body := PackedVector2Array([p + Vector2(-r * 0.9, -r * 0.35), p + Vector2(r * 0.9, -r * 0.35), p + Vector2(r * 0.66, r), p + Vector2(-r * 0.66, r)])
			_poly(body, col)
			draw_line(p + Vector2(-r * 0.76, r * 0.62), p + Vector2(r * 0.76, r * 0.62), INK, 7, true)
			_box(self, Rect2(p + Vector2(-r * 0.95, -r * 0.52), Vector2(r * 1.9, r * 0.36)), WATER if k == 0 else Color("5b3a25"), r * 0.18)
		Rules.Kind.GRAIN, Rules.Kind.FLOUR:
			_box(self, Rect2(p + Vector2(-r * 0.85, -r * 0.5), Vector2(r * 1.7, r * 1.5)), col.darkened(0.12), r * 0.5)
			_box(self, Rect2(p + Vector2(-r * 0.85, -r * 0.5), Vector2(r * 1.55, r * 1.42)), col, r * 0.5)
			_poly(PackedVector2Array([p + Vector2(-r * 0.2, -r * 0.45), p + Vector2(-r * 0.45, -r), p + Vector2(r * 0.45, -r), p + Vector2(r * 0.2, -r * 0.45)]), col)
			draw_line(p + Vector2(-r * 0.28, -r * 0.5), p + Vector2(r * 0.28, -r * 0.5), WOOD_D, 8, true)
		Rules.Kind.BREAD:
			_box(self, Rect2(p + Vector2(-r, -r * 0.1), Vector2(r * 2, r * 1.1)), col, r * 0.52)
			for s in 3:
				var q := p + Vector2((s - 1) * r * 0.55, r * 0.12)
				draw_line(q + Vector2(-9, 13), q + Vector2(9, -9), Color("f3cf95"), 8, true)
		Rules.Kind.STONE:
			var pts := PackedVector2Array()
			for a in 8:
				pts.append(p + Vector2(0, r * 0.1) + Vector2.from_angle(a * TAU / 8 + 0.39) * r * (0.97 if a % 2 else 0.9))
			_poly(pts, col)
	# Ağırlık rozeti
	var c := p + Vector2(0, r * 0.38)
	_disc(c, r * 0.38, Color(1, 0.98, 0.93))
	draw_arc(c, r * 0.38, 0, TAU, 28, INK, 4, true)
	_txt(self, c, str(Rules.WEIGHT[k]), int(r * 0.62), INK, r * 2)
	# Bağlıyken yön oku
	if i in pair and drag != Drag.ROPE:
		var o: int = pair[0] if pair[1] == i else pair[1]
		var h := Rules.heavier(state, i, o)
		if h >= 0:
			var dir := 1.0 if h == i else -1.0
			var room := Rules.max_pull(level, state, h, o if h == i else i)
			if room > 0 and not busy:
				var q := p + Vector2(r * 1.12, dir * (6.0 + 8.0 * sin(clock * 5.0)))
				_poly(PackedVector2Array([q + Vector2(-15, -11 * dir), q + Vector2(15, -11 * dir), q + Vector2(0, 15 * dir)]), Color.WHITE)


## İlk siparişte hareketi gösteren parmak.
func _draw_hand() -> void:
	var a := item_pos(0)
	var b := item_pos(1)
	var p := fposmod(clock * 0.45, 1.0)
	var e := smoothstep(0.1, 0.8, p)
	var q: Vector2
	if pair.is_empty():
		q = a.lerp(b, e)
		draw_dashed_line(a, q, Color(1, 1, 1, 0.8), 7, 22)
	else:
		q = a + Vector2(0, fh() * 3.0 * e)
	_disc(q, 34, Color(1, 1, 1, 0.45 * (1.0 - smoothstep(0.85, 1.0, p))))
	_disc(q, 21, Color(1, 1, 1, 0.9 * (1.0 - smoothstep(0.85, 1.0, p))))
