class_name Board
extends Control
## Uçurumu çizer, parmağı/fareyi hamleye çevirir ve geçmişi tutar.
## Kural burada değildir: her hamle Rules.apply ile yapılır.

signal changed
signal solved
signal say(key: String)
signal replay_done

const INK := Color("3a2a22")
const ROPE := Color("fff3d6")
const GOLD := Color("e0a12e")
const WATER := Color("5cd0cc")
const TINT := {oven = Color("d4553a"), mill = Color("d59a2c"), spring = Color("2d8c8a")}

const T_STRIPS := [preload("res://art/plain0.webp"), preload("res://art/plain1.webp"), preload("res://art/plain2.webp")]
const T_OVEN := preload("res://art/oven.webp")
const T_HOT := preload("res://art/oven_hot.webp")
const T_MILL := preload("res://art/mill.webp")
const T_SPRING := preload("res://art/spring.webp")
const T_DRY := preload("res://art/spring_dry.webp")
const T_CAP := preload("res://art/cap.webp")
const T_BASE := preload("res://art/base.webp")
const T_WHEEL := preload("res://art/wheel.webp")
const T_PULLEY := preload("res://art/pulley.webp")
const T_BOAT := preload("res://art/boat.webp")
const T_MAN := preload("res://art/apprentice.webp")
const T_BAKER := preload("res://art/baker.webp")
const T_SOFT := preload("res://art/soft.png")
const T_PUFF := preload("res://art/puff.png")
const T_STREAM := preload("res://art/stream.png")
## Rules.Kind sırasıyla
const T_ITEMS := [preload("res://art/i_bucket.webp"), preload("res://art/i_bucket_empty.webp"), preload("res://art/i_grain.webp"),
	preload("res://art/i_flour.webp"), preload("res://art/i_bread.webp"), preload("res://art/i_stone.webp")]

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
var stream_on := false
var heat := 0.0                  # fırının sıcaklığı, 0..1
var dry := 0.0                   # kaynağın kuruluğu, 0..1
var cheer := 0.0                 # sipariş bitince çırak zıplar
var pop := PackedFloat32Array()  # tür değişince kısa büyüme
var sway := PackedFloat32Array() # yükün sallanma açısı
var sway_v := PackedFloat32Array()
var last_vis := PackedFloat32Array()
var sea: TextureRect
var smoke: CPUParticles2D
var splash: CPUParticles2D
var dust: CPUParticles2D
var spark: CPUParticles2D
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
	clip_contents = true
	backdrop = Control.new()
	backdrop.show_behind_parent = true
	backdrop.mouse_filter = MOUSE_FILTER_IGNORE
	backdrop.set_anchors_preset(PRESET_FULL_RECT)
	backdrop.draw.connect(_draw_backdrop)
	add_child(backdrop)
	sea = TextureRect.new()
	sea.texture = T_BASE
	sea.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sea.mouse_filter = MOUSE_FILTER_IGNORE
	sea.material = ShaderMaterial.new()
	sea.material.shader = preload("res://ui/sea.gdshader")
	backdrop.add_child(sea)
	smoke = _particles(T_PUFF, 9, 2.6, Color(1, 1, 1, 0.75), Vector2(0, -70), 0.5, 1.5)
	splash = _particles(T_PUFF, 26, 0.6, Color(0.93, 1, 0.99, 0.9), Vector2(0, -230), 0.12, 0.4, 620.0, 45.0)
	dust = _particles(T_SOFT, 18, 1.0, Color(1, 0.96, 0.85, 0.8), Vector2(0, -60), 0.3, 0.8, -20.0, 70.0)
	spark = _particles(T_SOFT, 22, 0.9, Color(1, 0.86, 0.45, 1), Vector2(0, -190), 0.08, 0.26, 330.0, 80.0)
	for p in [dust, spark]:
		p.one_shot = true
		p.explosiveness = 0.85
	resized.connect(layout)


func _particles(tex: Texture2D, n: int, life: float, col: Color, v: Vector2, s0: float, s1: float, grav := 0.0, spread := 14.0) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.texture = tex
	p.amount = n
	p.lifetime = life
	p.emitting = false
	p.direction = v.normalized()
	p.spread = spread
	p.gravity = Vector2(0, grav)
	p.initial_velocity_min = v.length() * 0.6
	p.initial_velocity_max = v.length()
	p.scale_amount_min = s0
	p.scale_amount_max = s1
	var c := Curve.new()
	c.add_point(Vector2(0, 0.45))
	c.add_point(Vector2(1, 1))
	p.scale_amount_curve = c
	var g := Gradient.new()
	g.colors = [Color(col, 0.0), col, Color(col, 0.0)]
	g.offsets = [0.0, 0.15, 1.0]
	p.color_ramp = g
	add_child(p)
	return p


func load_level(l: Dictionary) -> void:
	level = l
	history = []
	show_hand = l.id == "O1"
	heat = 0.0
	dry = 0.0
	cheer = 0.0
	_reset_to(Rules.initial(l), 0)
	for p in [smoke, splash]:
		p.emitting = false
		p.amount = p.amount   # eski siparişten kalan parçacıkları siler
	layout()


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
	last_vis = vis.duplicate()
	shake.resize(vis.size())
	shake.fill(0.0)
	pop = shake.duplicate()
	sway = shake.duplicate()
	sway_v = shake.duplicate()
	stream_on = false
	changed.emit()


## Harcananlar: [su, halat, hamle]
func cost() -> Array:
	var c := [0, 0, 0]
	for i in cursor:
		var m := Rules.cost(history[i][1])
		for j in 3:
			c[j] += m[j]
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
	var n := roundi(v * 2.0)
	if n != d_tick:
		d_tick = n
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
			t.tween_callback(func():
				stream_on = true
				if hits:
					wheel_v = 6.0
					Sfx.play("mill"))
			t.tween_interval(0.6)
			t.tween_callback(func():
				vis_kinds[m[1]] = Rules.Kind.EMPTY
				stream_on = false)
			t.tween_property(self, "stream", 0.0, 0.3)
		"fill":
			Sfx.play("fill")
			t.tween_interval(0.35)
	t.tween_callback(_settle.bind(from, m, to))


func _settle(from: Rules.State, m: Array, to: Rules.State) -> void:
	busy = false
	var baked := false
	var milled := false
	for i in to.kinds.size():
		if vis_kinds[i] != to.kinds[i]:
			pop[i] = 1.0
		if from.kinds[i] == Rules.Kind.FLOUR and to.kinds[i] == Rules.Kind.BREAD:
			baked = true
			spark.position = item_pos(i)
			spark.restart()
		if from.kinds[i] == Rules.Kind.GRAIN and to.kinds[i] == Rules.Kind.FLOUR:
			milled = true
			dust.position = item_pos(i)
			dust.restart()
	vis_kinds = to.kinds.duplicate()
	if baked or milled:
		Sfx.play("bake")
		buzz(30)
	elif m[0] == "pour" and not replaying:
		say.emit("M_NOGRAIN" if from.floors[m[1]] > level.get("mill", 0) and level.has("mill") else "M_WASTE")
	changed.emit()
	if not replaying and Rules.solved(level, to):
		cheer = 3.0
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
# Görseller temel pikselle ölçülür (tools/art/game_art.py): kat 225, şerit 1400.
# Şeritler üst üste dizilir, ölçek ekrana göre bir kez hesaplanır.

const FLOOR := 225.0
const STRIP := 1400.0
const LEDGE := 24.0          # katın alt kenarından tahta çıkıntının üstüne
const BAY := 160.0           # fırın, değirmen ve kaynağın yeri
const LANES := Vector2(300.0, 1070.0)
const CAP := 700.0
const BASE := 620.0
const BEAM := 129.0          # en üst kattan kirişe
const ITEM := Vector2(200.0, 230.0)
const ITEM_FOOT := 214.0
const ITEM_RING := 31.0

## Üstteki ve alttaki düğmelerin kapladığı yer, ekran bunu bildirir.
var pad_top := 230.0
var pad_bottom := 260.0
var k := 1.0                 # temel pikselden ekrana
var y0 := 0.0                # 1. katın alt kenarı


func layout() -> void:
	if level.is_empty() or size.x < 10.0:
		return
	var n: float = level.floors
	var room := size.y - pad_top - pad_bottom
	k = minf(minf(room / (n * FLOOR + BEAM + 45.0), size.x / 1010.0), 1.6)
	var slack := maxf(0.0, room - (n * FLOOR + BEAM + 45.0) * k)
	y0 = size.y - pad_bottom - slack * 0.4
	_place_nodes()
	backdrop.queue_redraw()


func fh() -> float:
	return FLOOR * k

func lane_w() -> float:
	return (LANES.y - LANES.x) * k / vis.size()

func bx(px: float) -> float:
	return size.x * 0.5 + (px - 562.0) * k

func lane_x(i: int) -> float:
	return bx(LANES.x) + lane_w() * (i + 0.5)

## Katın alt kenarı.
func edge_y(f: float) -> float:
	return y0 - (f - 1.0) * fh()

func floor_y(f: float) -> float:
	return edge_y(f) - LEDGE * k

func beam_y() -> float:
	return edge_y(level.floors + 1.0) - BEAM * k

func item_scale() -> float:
	return k * (1.06 if vis.size() < 4 else 0.95)

func ring_pos(i: int) -> Vector2:
	return Vector2(lane_x(i), floor_y(vis[i]) - (ITEM_FOOT - ITEM_RING) * item_scale())

## Yükün gövdesinin ortası: dokunma ve halat çizimi buna göre.
func item_pos(i: int) -> Vector2:
	return Vector2(lane_x(i), floor_y(vis[i]) - 72.0 * k)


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
	buzz(15)
	say.emit("M_EVEN" if Rules.heavier(state, a, b) < 0 else "M_TIED")


func _snap_back() -> void:
	var t := _new_tween()
	t.tween_interval(0.01)
	for i in vis.size():
		t.parallel().tween_method(_set_vis.bind(i, false), vis[i], float(state.floors[i]), 0.15)
	t.tween_callback(func(): busy = false)


# --- Çizim ----------------------------------------------------------------

static func buzz(ms: int) -> void:
	if Settings.vibrate:
		Input.vibrate_handheld(ms)


func _process(dt: float) -> void:
	if level.is_empty() or not is_visible_in_tree():
		return
	clock += dt
	wheel_a += wheel_v * dt
	if not stream_on:
		wheel_v = move_toward(wheel_v, 0.0, dt * 4.0)
	heat = move_toward(heat, 1.0 if Rules.Kind.BREAD in vis_kinds else 0.0, dt * 1.2)
	dry = move_toward(dry, 0.0 if state.spring > 0 else 1.0, dt * 2.0)
	cheer = move_toward(cheer, 0.0, dt)
	smoke.emitting = heat > 0.5
	splash.emitting = stream > 0.95
	for i in vis.size():
		shake[i] = move_toward(shake[i], 0.0, dt)
		pop[i] = move_toward(pop[i], 0.0, dt * 2.6)
		# Hızlanan yük geriye yatar, sonra sönerek durur.
		var speed := (vis[i] - last_vis[i]) / maxf(dt, 0.001)
		last_vis[i] = vis[i]
		sway_v[i] += (-sway[i] * 60.0 - sway_v[i] * 3.5 + clampf(speed, -4, 4) * (1.6 if i % 2 else -1.6) * sin(clock * 5.0)) * dt
		sway[i] = clampf(sway[i] + sway_v[i] * dt, -0.2, 0.2)
	queue_redraw()


func _place_nodes() -> void:
	sea.size = Vector2(STRIP, BASE) * k
	sea.position = Vector2(bx(-160), y0)
	for p in [smoke, splash, dust, spark]:
		p.scale = Vector2.ONE * k
	if level.has("oven"):
		smoke.position = Vector2(bx(BAY + 50), edge_y(level.oven + 1) + 34 * k)
	splash.position = Vector2(bx(268), y0 + 92 * k)


func _strip_tex(f: int) -> Texture2D:
	match _station(f):
		"oven": return T_OVEN
		"mill": return T_MILL
		"spring": return T_SPRING
	return T_STRIPS[_variant(f)]


## Alt alta iki kat aynı görünmesin: yapıların arka planı da sayılır.
func _variant(f: int) -> int:
	if f < 1:
		return -1
	match _station(f):
		"oven": return 1
		"mill": return 0
		"spring": return 2
	var up: int = {"oven": 1, "mill": 0, "spring": 2}.get(_station(f + 1), -1)
	for j in 3:
		var v := (f + int(level.oven) + j) % 3
		if v != _variant(f - 1) and v != up:
			return v
	return 0


func _draw_backdrop() -> void:
	if level.is_empty():
		return
	var c := backdrop
	var w := STRIP * k
	var x := bx(-160)
	var top := edge_y(level.floors + 1.0)
	var over := 1.0   # şeritler arasında çizgi kalmasın
	# Yanlar: geniş ekranda uçurum aynalanarak sürer.
	var copies := ceili(maxf(0.0, x) / w)
	for s in range(-copies, copies + 1):
		var sx := x + s * w
		var flip := s % 2 != 0
		_tile(c, T_CAP, Rect2(sx, top - CAP * k + over, w, CAP * k), flip)
		for f in range(1, int(level.floors) + 1):
			_tile(c, _strip_tex(f) if s == 0 else T_STRIPS[(f + absi(s)) % 3], Rect2(sx, edge_y(f + 1.0), w, fh() + over), flip)
		if s != 0:
			_tile(c, T_BASE, Rect2(sx, y0, w, BASE * k), flip)
	# Yan parçalar loş kalır, göz ortadaki kuyuda durur.
	if x > 0.0:
		for q in [Rect2(0, 0, x, size.y), Rect2(x + w, 0, size.x - x - w, size.y)]:
			c.draw_rect(q, Color(0.06, 0.12, 0.16, 0.42))
	# Denizin altı: görsel biterse aynı renk sürer.
	if y0 + BASE * k < size.y:
		c.draw_rect(Rect2(0, y0 + BASE * k - 2, size.x, size.y), Color("5fbfb3"))


func _tile(c: CanvasItem, t: Texture2D, r: Rect2, flip: bool) -> void:
	if flip:
		c.draw_set_transform(Vector2(r.position.x * 2 + r.size.x, 0), 0, Vector2(-1, 1))
	c.draw_texture_rect(t, r, false)
	if flip:
		c.draw_set_transform(Vector2.ZERO)


func _station(f: int) -> String:
	for s in ["oven", "mill", "spring"]:
		if level.get(s, 0) == f:
			return s
	return ""


func _txt(p: Vector2, s: String, fs: int, col: Color, w := 400.0) -> void:
	draw_string(font, p + Vector2(-w / 2, fs * 0.35), s, HORIZONTAL_ALIGNMENT_CENTER, w, fs, col)


func _soft(p: Vector2, r: Vector2, col: Color) -> void:
	draw_texture_rect(T_SOFT, Rect2(p - r, r * 2), false, col)


## Dokuyu ortasından döndürerek çizer.
func _spin(t: Texture2D, p: Vector2, s: float, a: float, col := Color.WHITE) -> void:
	draw_set_transform(p, a)
	draw_texture_rect(t, Rect2(Vector2(-s, -s) / 2, Vector2(s, s)), false, col)
	draw_set_transform(Vector2.ZERO)


func _draw() -> void:
	if level.is_empty() or fh() < 40.0:
		return
	var w := STRIP * k
	if heat > 0.0:
		var flick := heat * (0.93 + 0.07 * sin(clock * 13.0) * sin(clock * 7.3))
		draw_texture_rect(T_HOT, Rect2(bx(-160), edge_y(level.oven + 1.0), w, fh() + 1), false, Color(1, 1, 1, flick))
	if level.has("spring") and dry > 0.0:
		draw_texture_rect(T_DRY, Rect2(bx(-160), edge_y(level.spring + 1.0), w, fh() + 1), false, Color(1, 1, 1, dry))
	if level.has("mill"):
		var c := Vector2(bx(BAY), edge_y(level.mill) - 122 * k)
		_soft(c + Vector2(14, 16) * k, Vector2(108, 108) * k, Color(0.1, 0.03, 0, 0.55))
		_spin(T_WHEEL, c, 184 * k, wheel_a)
	for f in range(1, int(level.floors) + 1):
		_draw_floor_sign(f)
	_draw_people()
	if stream > 0.0:
		_draw_stream()
	_draw_boat()
	for i in vis.size():
		_draw_item_shadow(i)
	_draw_ropes()
	for i in vis.size():
		_draw_item(i)
	_draw_guides()
	if show_hand and drag == Drag.NONE and not busy:
		_draw_hand()


## Kat numarası, yapının renginde kiriş ve adı.
func _draw_floor_sign(f: int) -> void:
	var y := edge_y(f) - 12.0 * k
	var st := _station(f)
	var x0 := maxf(bx(-160), 0.0)
	var x1 := minf(bx(1240), size.x)
	if st != "":
		draw_rect(Rect2(x0, y - 11 * k, x1 - x0, 23 * k), Color(TINT[st], 0.72))
		var s := tr(st.to_upper())
		var fs := int(30 * k)
		var tw := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 62 * k
		var r := Rect2(maxf(bx(40), 34 * k) - 10 * k, y - 23 * k, tw, 46 * k)
		_pill(r, TINT[st])
		_txt(r.get_center() + Vector2(14 * k, 0), s, fs, Color.WHITE, tw)
	var p := Vector2(maxf(bx(40), 34 * k), y)
	draw_circle(p, 25 * k, Color("fff7e6"), true, -1, true)
	draw_arc(p, 25 * k, 0, TAU, 32, TINT[st] if st else Color("8f5a34"), 5 * k, true)
	_txt(p, str(f), int(34 * k), INK, 80)


func _pill(r: Rect2, col: Color) -> void:
	var s := StyleBoxFlat.new()
	s.bg_color = col
	s.set_corner_radius_all(int(r.size.y / 2))
	s.border_color = Color("fff7e6")
	s.set_border_width_all(int(maxf(2, 4 * k)))
	draw_style_box(s, r)


func _figure(t: Texture2D, foot: Vector2, h: float, hop: float) -> void:
	var sq := 1.0 + sin(clock * 2.6 + foot.x) * 0.012
	var s := Vector2(h * 110 / 150, h * sq)
	_soft(foot + Vector2(3, 0), Vector2(h * 0.3, h * 0.08), Color(0.15, 0.05, 0, 0.45))
	draw_texture_rect(t, Rect2(foot - Vector2(s.x / 2, s.y * 0.94 + hop), s), false)


func _draw_people() -> void:
	var hop := absf(sin(clock * 7.0)) * 26.0 * k * clampf(cheer, 0, 1)
	_figure(T_MAN, Vector2(bx(262), edge_y(level.floors + 1.0) - 34 * k), 128 * k, hop)
	if level.has("oven"):
		_figure(T_BAKER, Vector2(bx(98), floor_y(level.oven) - 4 * k), 112 * k, hop + heat * absf(sin(clock * 3.0)) * 5.0 * k)


func _draw_boat() -> void:
	for b in [[0.13, 178.0, 1.0, 0.85], [0.9, 236.0, -1.0, 1.05], [0.42, 330.0, 1.0, 1.25]]:
		var p := Vector2(size.x * b[0] + sin(clock * 0.21 + b[1]) * 26 * k, y0 + b[1] * k + sin(clock * 1.3 + b[1]) * 4 * k)
		draw_set_transform(p, sin(clock * 1.1 + b[1]) * 0.05, Vector2(b[2], 1))
		var s: float = 150 * k * b[3]
		draw_texture_rect(T_BOAT, Rect2(-s / 2, -s, s, s * 1.045), false)
		draw_set_transform(Vector2.ZERO)


func _draw_stream() -> void:
	var x := bx(262)
	var y := floor_y(stream_from) - 2.0 * k
	var b := bucket()
	var from_x := lane_x(b) - 70 * k
	# Oluktan akan, sonra düşen su. Doku aşağı kayar.
	var run := clampf(stream * 4.0, 0.0, 1.0)
	draw_line(Vector2(from_x, y), Vector2(lerpf(from_x, x - 13 * k, run), y), WATER, 13 * k)
	draw_line(Vector2(from_x, y - 3 * k), Vector2(lerpf(from_x, x - 13 * k, run), y - 3 * k), Color(1, 1, 1, 0.55), 4 * k)
	if run >= 1.0:
		var h := (y0 + 96 * k - y) * clampf(stream * 1.35 - 0.35, 0.0, 1.0)
		if h > 1.0:
			draw_texture_rect_region(T_STREAM, Rect2(x - 20 * k, y - 6 * k, 40 * k, h), Rect2(0, -clock * 620.0, 64, h / k * 1.5))


func _draw_ropes() -> void:
	var by := beam_y()
	var r := 32.0 * k
	if pair.size() == 2:
		var a := minf(lane_x(pair[0]), lane_x(pair[1]))
		var b := maxf(lane_x(pair[0]), lane_x(pair[1]))
		_rope(Vector2(a, by - r), Vector2(b, by - r))
	for i in vis.size():
		var c := Vector2(lane_x(i), by)
		_soft(c + Vector2(6, 9) * k, Vector2(48, 48) * k, Color(0.12, 0.04, 0, 0.5))
		_spin(T_PULLEY, c, 84 * k, pulley_a if i in pair else 0.0)
		if i in pair:
			_rope(c - Vector2(0, r), ring_pos(i))


func _rope(a: Vector2, b: Vector2) -> void:
	draw_line(a + Vector2(3, 3) * k, b + Vector2(3, 3) * k, Color(0.15, 0.06, 0, 0.35), 8 * k, true)
	draw_line(a, b, Color("c9a874"), 9 * k, true)
	draw_line(a, b, ROPE, 5.5 * k, true)


func _item_rect() -> Rect2:
	var s := item_scale()
	return Rect2(-ITEM.x / 2 * s, -ITEM_RING * s, ITEM.x * s, ITEM.y * s)


func _draw_item_shadow(i: int) -> void:
	var p := item_pos(i) + Vector2(13, 16) * k
	_soft(p, Vector2(112, 100) * k, Color(0.13, 0.05, 0.02, 0.62))


func _draw_item(i: int) -> void:
	var p := ring_pos(i) + Vector2(sin(shake[i] * 40.0) * shake[i] * 30.0, 0)
	var g := 1.0 + 0.16 * sin(pop[i] * PI)
	draw_set_transform(p, sway[i] + sin(clock * 1.4 + i * 1.9) * 0.008, Vector2(g, g))
	draw_texture_rect(T_ITEMS[vis_kinds[i]], _item_rect(), false)
	# Ağırlık rozeti
	var s := item_scale()
	var c := Vector2(0, (ITEM_FOOT - ITEM_RING - 6) * s)
	draw_circle(c, 25 * s, Color("fff7e6"), true, -1, true)
	draw_arc(c, 25 * s, 0, TAU, 32, INK, 4 * s, true)
	_txt(c, str(Rules.WEIGHT[vis_kinds[i]]), int(38 * s), INK, 100)
	draw_set_transform(Vector2.ZERO)
	# Bağlıyken yön oku
	if i in pair and drag != Drag.ROPE and not busy:
		var o: int = pair[0] if pair[1] == i else pair[1]
		var h := Rules.heavier(state, i, o)
		if h >= 0 and Rules.max_pull(level, state, h, o if h == i else i) > 0:
			var d := 1.0 if h == i else -1.0
			var q := item_pos(i) + Vector2(minf(84, lane_w() / k * 0.45) * k, d * (6.0 + 8.0 * sin(clock * 5.0)) * k)
			var tri := PackedVector2Array([q + Vector2(-19, -13 * d) * k, q + Vector2(19, -13 * d) * k, q + Vector2(0, 19 * d) * k])
			draw_colored_polygon(tri, Color("fff7e6"))
			tri.append(tri[0])
			draw_polyline(tri, INK, 4 * k, true)


func _draw_guides() -> void:
	if drag == Drag.ROPE:
		var t := rope_target()
		var p := item_pos(t) if t >= 0 else d_pos
		var a := item_pos(di)
		var pts := PackedVector2Array()
		for q in 17:
			pts.append(a.lerp(p, q / 16.0) + Vector2(0, sin(q / 16.0 * PI) * 26 * k))
		draw_polyline(pts, Color("c9a874"), 12 * k, true)
		draw_polyline(pts, ROPE, 8 * k, true)
		draw_circle(p, 15 * k, ROPE, true, -1, true)
		if t >= 0:
			draw_arc(p, 98 * k, 0, TAU, 48, Color.WHITE, 8 * k, true)
	# Bırakınca duracağı yer
	if drag in [Drag.LOWER, Drag.PULL] and d_amount > 0.05:
		for i in vis.size():
			if absf(vis[i] - state.floors[i]) > 0.01:
				var r := _item_rect()
				r.position += Vector2(lane_x(i), floor_y(roundf(vis[i])) - (ITEM_FOOT - ITEM_RING) * item_scale())
				draw_texture_rect(T_ITEMS[vis_kinds[i]], r, false, Color(1, 1, 1, 0.38))


## İlk siparişte hareketi gösteren parmak.
func _draw_hand() -> void:
	var a := item_pos(0)
	var b := item_pos(1)
	var p := fposmod(clock * 0.45, 1.0)
	var e := smoothstep(0.1, 0.8, p)
	var q := a.lerp(b, e) if pair.is_empty() else a + Vector2(0, fh() * 3.0 * e)
	var fade := 1.0 - smoothstep(0.85, 1.0, p)
	if pair.is_empty():
		draw_dashed_line(a, q, Color(1, 1, 1, 0.9 * fade), 8 * k, 22 * k)
	draw_circle(q, 40 * k, Color(1, 1, 1, 0.45 * fade), true, -1, true)
	draw_circle(q, 24 * k, Color(1, 1, 1, 0.95 * fade), true, -1, true)
