extends Control
## Menü, sipariş listesi, oyun ekranı, ayarlar ve sonuç penceresi.

const INK := Color("3a2a22")
const TEAL := Color("17595b")
const RED := Color("d4553a")
const CREAM := Color("fff7e6")
const T_HERO := preload("res://art/hero.webp")
const T_HERO_LIT := preload("res://art/hero_lit.webp")
const T_CLOUD := preload("res://art/cloud.webp")
const T_FACE := preload("res://art/apprentice.webp")

var font: FontVariation
var board: Board
var index := 0
var clock := 0.0
var started := 0             # menünün ilk karesine kadar geçen süre, ms
var menu: Control
var orders: Control
var game: Control
var win: Control
var settings: Control
var fade: ColorRect
var columns: Array[MarginContainer] = []
var safe := Vector2.ZERO     # üst ve alt güvenli boşluk
var hero: Control
var sky: GradientTexture2D
var ui := {}
var erase_armed := false


func _ready() -> void:
	font = FontVariation.new()
	font.base_font = load("res://fonts/Baloo2.ttf")
	font.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 700}
	theme = _make_theme()
	get_tree().set_quit_on_go_back(false)
	var g := Gradient.new()
	g.colors = [Color("6fc0d2"), Color("a9d8d2"), Color("fbe7c4")]
	g.offsets = [0.0, 0.45, 1.0]
	sky = GradientTexture2D.new()
	sky.gradient = g
	sky.fill_to = Vector2(0, 1)
	sky.width = 4
	add_child(Sfx.new())
	_build_menu()
	_build_orders()
	_build_game()
	_build_win()
	_build_settings()
	ui.perf = _label(28, Color.WHITE, false)
	ui.perf.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	ui.perf.add_theme_constant_override("outline_size", 10)
	ui.perf.autowrap_mode = TextServer.AUTOWRAP_OFF
	add_child(ui.perf)
	fade = ColorRect.new()
	fade.color = Color("0b2a2c")
	fade.set_anchors_preset(PRESET_FULL_RECT)
	fade.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(fade)
	get_viewport().size_changed.connect(_fit)
	_fit()
	show_menu()
	create_tween().tween_property(fade, "modulate:a", 0.0, 0.35)
	started = Time.get_ticks_msec()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_back()


func _back() -> void:
	if settings.visible:
		settings.visible = false
	elif game.visible:
		go(show_orders)
	elif orders.visible:
		go(show_menu)
	else:
		get_tree().quit()


func _playing() -> bool:
	return game.visible and not win.visible and not settings.visible and not board.replaying


func _unhandled_key_input(e: InputEvent) -> void:
	if not e.is_pressed():
		return
	if e.keycode == KEY_ESCAPE and not win.visible:
		_back()
	elif _playing():
		match e.keycode:
			KEY_Z, KEY_LEFT: board.undo()
			KEY_Y, KEY_RIGHT: board.redo()
			KEY_R: board.restart()
			KEY_SPACE: _act()


## Bilgisayarda tekerlek zamanı ileri geri sarar.
func _input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and _playing():
		if e.button_index == MOUSE_BUTTON_WHEEL_UP:
			board.undo()
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			board.redo()


func _process(dt: float) -> void:
	clock += dt
	if menu.visible or (win.visible and ui.whero.visible):
		hero.queue_redraw()
		ui.whero.queue_redraw()
	ui.perf.visible = Settings.perf
	if Settings.perf and Engine.get_process_frames() % 20 == 0:
		ui.perf.text = "%d FPS   işlem %.1f ms\nbellek %d MB   doku %d MB\naçılış %.1f sn" % [Engine.get_frames_per_second(),
			Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, OS.get_static_memory_usage() / 1048576,
			Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576, started / 1000.0]


func _draw() -> void:
	draw_texture_rect(sky, Rect2(Vector2.ZERO, size), false)


## Çentik payı ve geniş pencerede ortalanan sütun.
func _fit() -> void:
	var v := get_viewport_rect().size
	safe = Vector2.ZERO
	if OS.has_feature("mobile"):
		var w := Vector2(DisplayServer.window_get_size())
		var s := DisplayServer.get_display_safe_area()
		safe = Vector2(s.position.y, maxf(0.0, w.y - s.end.y)) * v.y / w.y
	var side := maxf(0.0, (v.x - 1080.0) / 2.0)
	for m in columns:
		m.add_theme_constant_override("margin_top", int(safe.x) + 24)
		m.add_theme_constant_override("margin_bottom", int(safe.y) + 24)
		m.add_theme_constant_override("margin_left", int(side) + 28)
		m.add_theme_constant_override("margin_right", int(side) + 28)
	ui.perf.position = Vector2(24, safe.x + 250)
	_fit_board.call_deferred()
	queue_redraw()


func _fit_board() -> void:
	board.pad_top = safe.x + 24 + ui.head.size.y + 6
	board.pad_bottom = safe.y + 24 + ui.foot.size.y + 14
	board.layout()


# --- Yapı taşları ---------------------------------------------------------

func _style(col: Color, r := 34, edge := Color.TRANSPARENT) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = col
	s.set_corner_radius_all(r)
	s.set_content_margin_all(16)
	s.content_margin_left = 28
	s.content_margin_right = 28
	s.shadow_color = Color(0.12, 0.05, 0.02, 0.28)
	s.shadow_size = 8
	s.shadow_offset = Vector2(0, 5)
	# Alt kenardaki koyu şerit düğmeye kalınlık verir.
	s.border_color = edge if edge.a > 0 else col.darkened(0.18)
	s.border_width_bottom = 9
	return s


func _pressed(s: StyleBoxFlat) -> StyleBoxFlat:
	var p: StyleBoxFlat = s.duplicate()
	p.bg_color = s.bg_color.darkened(0.08)
	p.border_width_bottom = 3
	p.shadow_size = 3
	return p


func _make_theme() -> Theme:
	var t := Theme.new()
	t.default_font = font
	t.default_font_size = 42
	t.set_color("font_color", "Label", INK)
	var n := _style(CREAM)
	t.set_stylebox("normal", "Button", n)
	t.set_stylebox("hover", "Button", n)
	t.set_stylebox("pressed", "Button", _pressed(n))
	var d := _style(Color(0.93, 0.88, 0.78, 0.75))
	t.set_stylebox("disabled", "Button", d)
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		t.set_color(c, "Button", INK)
	t.set_color("font_disabled_color", "Button", Color(INK, 0.4))
	var bar := StyleBoxFlat.new()
	bar.bg_color = Color("e3d3b3")
	bar.set_corner_radius_all(10)
	bar.content_margin_top = 10
	bar.content_margin_bottom = 10
	t.set_stylebox("slider", "HSlider", bar)
	var fill: StyleBoxFlat = bar.duplicate()
	fill.bg_color = Color("2d8c8a")
	t.set_stylebox("grabber_area", "HSlider", fill)
	t.set_stylebox("grabber_area_highlight", "HSlider", fill)
	var g := GradientTexture2D.new()
	g.width = 56
	g.height = 56
	g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(0.5, 0.5)
	g.fill_to = Vector2(1, 0.5)
	g.gradient = Gradient.new()
	g.gradient.colors = [RED, RED, Color(RED, 0)]
	g.gradient.offsets = [0.0, 0.9, 1.0]
	for i in ["grabber", "grabber_highlight"]:
		t.set_icon(i, "HSlider", g)
	return t


func _label(fs: int, col := INK, center := true) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter = MOUSE_FILTER_IGNORE
	if center:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


func _button(f: Callable, icon := "", col = null, h := 116.0) -> IconButton:
	var b := IconButton.new(icon, h)
	b.pressed.connect(func():
		Sfx.play("click")
		f.call())
	if col != null:
		var n := _style(col)
		b.add_theme_stylebox_override("normal", n)
		b.add_theme_stylebox_override("hover", n)
		b.add_theme_stylebox_override("pressed", _pressed(n))
		for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			b.add_theme_color_override(c, Color.WHITE)
		b.tint = Color.WHITE
	return b


func _screen() -> Control:
	var c := Control.new()
	c.set_anchors_preset(PRESET_FULL_RECT)
	c.mouse_filter = MOUSE_FILTER_IGNORE
	c.visible = false
	add_child(c)
	return c


func _column(parent: Control, sep: int) -> VBoxContainer:
	var m := MarginContainer.new()
	m.set_anchors_preset(PRESET_FULL_RECT)
	m.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(m)
	columns.append(m)
	var v := VBoxContainer.new()
	v.mouse_filter = MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", sep)
	m.add_child(v)
	return v


func _row(parent: Control, sep := 18) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.mouse_filter = MOUSE_FILTER_IGNORE
	h.add_theme_constant_override("separation", sep)
	parent.add_child(h)
	return h


func _space(parent: Control) -> Control:
	var c := Control.new()
	c.mouse_filter = MOUSE_FILTER_IGNORE
	c.size_flags_vertical = SIZE_EXPAND_FILL
	c.size_flags_horizontal = SIZE_EXPAND_FILL
	parent.add_child(c)
	return c


## Karartılmış arka planda ortalanmış pencere.
func _dialog() -> Array:
	var bg := ColorRect.new()
	bg.color = Color(0.04, 0.13, 0.14, 0.62)
	bg.set_anchors_preset(PRESET_FULL_RECT)
	bg.visible = false
	add_child(bg)
	var cc := CenterContainer.new()
	cc.set_anchors_preset(PRESET_FULL_RECT)
	bg.add_child(cc)
	var p := PanelContainer.new()
	p.custom_minimum_size.x = 900
	var s := _style(CREAM, 54, Color("e3cfa6"))
	s.set_content_margin_all(48)
	p.add_theme_stylebox_override("panel", s)
	cc.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 24)
	p.add_child(v)
	return [bg, v, p]


# --- Menü -----------------------------------------------------------------

func _build_menu() -> void:
	menu = _screen()
	hero = Control.new()
	hero.set_anchors_preset(PRESET_FULL_RECT)
	hero.mouse_filter = MOUSE_FILTER_IGNORE
	hero.draw.connect(_draw_hero)
	menu.add_child(hero)
	var v := _column(menu, 20)
	var top := _row(v)
	_space(top)
	top.add_child(_button(_open_settings, "gear"))
	var title := _label(172, CREAM)
	title.text = "Cliffworks"
	title.add_theme_color_override("font_outline_color", TEAL)
	title.add_theme_constant_override("outline_size", 40)
	title.add_theme_constant_override("line_spacing", -40)
	v.add_child(title)
	ui.rule = _label(44, TEAL)
	v.add_child(ui.rule)
	_space(v)
	ui.play = _button(func(): go(open.bind(ui.play.get_meta("to"))), "play", RED, 140)
	ui.play.add_theme_font_size_override("font_size", 56)
	v.add_child(ui.play)
	ui.orders = _button(func(): go(show_orders), "list", null, 120)
	v.add_child(ui.orders)
	var ver := _label(28, Color(INK, 0.65))
	ver.text = "Grey Octopus Games · v%s · %s" % [ProjectSettings.get_setting("application/config/version"), BuildInfo.COMMIT]
	v.add_child(ver)


func _finished() -> bool:
	return Settings.stars.has(Levels.ALL[-1].id)


func _draw_hero() -> void:
	var s := hero.size
	for i in 5:
		var w := 230.0 + 80.0 * (i % 3)
		var x := fposmod(i * 317.0 + clock * (7.0 + i * 2.0), s.x + w * 2) - w
		hero.draw_texture_rect(T_CLOUD, Rect2(x, s.y * (0.1 + 0.085 * i) + safe.x, w, w * 0.575), false, Color(1, 1, 1, 0.8))
	# Ada, yazı ile düğmelerin arasındaki boşluğa oturur, denizi düğmelerin altına biraz girer.
	var top: float = ui.rule.global_position.y + ui.rule.size.y - 10.0
	var bottom: float = ui.play.global_position.y + 40.0
	var h := minf(bottom - top, minf(s.x * 1.04, 1250.0) * 1.25)
	var r := Rect2((s.x - h * 0.8) / 2, (top + bottom - h) / 2 + sin(clock * 0.8) * 7.0, h * 0.8, h)
	_island(hero, r, _finished())


func _island(c: Control, r: Rect2, lit: bool) -> void:
	c.draw_texture_rect(T_HERO_LIT if lit else T_HERO, r, false)
	# Martılar
	for i in 3:
		var a := clock * (0.22 + i * 0.05) + i * 2.2
		var p := r.get_center() + Vector2(cos(a) * r.size.x * 0.46, -r.size.y * (0.27 - i * 0.05) + sin(a * 1.7) * 30.0)
		var f := sin(clock * 6.0 + i * 2.0) * 9.0
		var w := 24.0 - i * 3.0
		c.draw_polyline(PackedVector2Array([p + Vector2(-w, -f), p + Vector2(-w * 0.45, -8 - f * 0.4), p, p + Vector2(w * 0.45, -8 - f * 0.4), p + Vector2(w, -f)]), Color.WHITE, 5.0, true)


func show_menu() -> void:
	_only(menu)
	Sfx.music("menu")
	ui.rule.text = tr("RULE")
	# Sıradaki bitmemiş sipariş, hepsi bittiyse son oynanan.
	var to := Settings.last
	for i in Levels.ALL.size():
		if not Settings.stars.has(Levels.ALL[i].id):
			to = i
			break
	ui.play.set_meta("to", to)
	ui.play.text = tr("PLAY") if Settings.stars.is_empty() else tr("CONTINUE") % (to + 1)
	ui.orders.text = tr("ORDERS")


# --- Siparişler -----------------------------------------------------------

func _build_orders() -> void:
	orders = _screen()
	var v := _column(orders, 18)
	var top := _row(v)
	top.add_child(_button(func(): go(show_menu), "back"))
	ui.ch = _label(52, TEAL)
	ui.ch.size_flags_horizontal = SIZE_EXPAND_FILL
	ui.ch.size_flags_vertical = SIZE_SHRINK_CENTER
	top.add_child(ui.ch)
	top.add_child(_button(_open_settings, "gear"))
	ui.cards = []
	for i in Levels.ALL.size():
		var b := OrderCard.new()
		b.size_flags_vertical = SIZE_EXPAND_FILL
		b.custom_minimum_size.y = 130
		b.pressed.connect(func():
			Sfx.play("click")
			go(open.bind(i)))
		v.add_child(b)
		ui.cards.append(b)


func show_orders() -> void:
	_only(orders)
	Sfx.music("menu")
	ui.ch.text = tr("CHAPTER")
	for i in Levels.ALL.size():
		var id: String = Levels.ALL[i].id
		var c: OrderCard = ui.cards[i]
		c.number = i + 1
		c.title = tr(id)
		c.sub = tr("BIG_JOB") if i == Levels.ALL.size() - 1 else ""
		c.stars = Settings.stars.get(id, -1)
		c.disabled = not Settings.unlocked(i)
		c.queue_redraw()


# --- Oyun -----------------------------------------------------------------

func _build_game() -> void:
	game = _screen()
	board = Board.new()
	board.font = font
	board.set_anchors_preset(PRESET_FULL_RECT)
	game.add_child(board)
	# Alttaki yazı ve düğmeler denizin üstünde okunsun.
	var shade := TextureRect.new()
	var g := GradientTexture2D.new()
	g.gradient = Gradient.new()
	g.gradient.colors = [Color(0.03, 0.2, 0.24, 0), Color(0.03, 0.2, 0.24, 0.6)]
	g.fill_to = Vector2(0, 1)
	shade.texture = g
	shade.set_anchors_preset(PRESET_BOTTOM_WIDE)
	shade.offset_top = -430
	shade.mouse_filter = MOUSE_FILTER_IGNORE
	game.add_child(shade)
	var v := _column(game, 0)
	ui.head = VBoxContainer.new()
	ui.head.mouse_filter = MOUSE_FILTER_IGNORE
	ui.head.add_theme_constant_override("separation", 12)
	v.add_child(ui.head)
	var row := _row(ui.head)
	row.add_child(_button(func(): go(show_orders), "back", null, 108))
	var tp := PanelContainer.new()
	tp.size_flags_horizontal = SIZE_EXPAND_FILL
	tp.mouse_filter = MOUSE_FILTER_IGNORE
	tp.add_theme_stylebox_override("panel", _style(TEAL))
	row.add_child(tp)
	ui.title = _label(44, CREAM)
	ui.title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	ui.title.autowrap_mode = TextServer.AUTOWRAP_OFF
	ui.title.clip_text = true
	tp.add_child(ui.title)
	row.add_child(_button(_hint, "hint", null, 108))
	row.add_child(_button(_open_settings, "gear", null, 108))
	var row2 := _row(ui.head, 14)
	ui.goals = []
	for i in 2:
		var gc := GoalChip.new()
		gc.font = font
		row2.add_child(gc)
		ui.goals.append(gc)
	ui.stats = StatChip.new()
	ui.stats.font = font
	ui.stats.size_flags_horizontal = SIZE_EXPAND_FILL
	row2.add_child(ui.stats)
	_space(v)
	ui.foot = VBoxContainer.new()
	ui.foot.mouse_filter = MOUSE_FILTER_IGNORE
	ui.foot.add_theme_constant_override("separation", 14)
	v.add_child(ui.foot)
	var talk := _row(ui.foot, 6)
	var face := TextureRect.new()
	face.texture = T_FACE
	face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	face.custom_minimum_size = Vector2(96, 118)
	face.mouse_filter = MOUSE_FILTER_IGNORE
	talk.add_child(face)
	var bubble := PanelContainer.new()
	bubble.size_flags_horizontal = SIZE_EXPAND_FILL
	bubble.mouse_filter = MOUSE_FILTER_IGNORE
	var bs := _style(Color(CREAM, 0.96), 30)
	bs.set_content_margin_all(8)
	bs.content_margin_left = 26
	bs.content_margin_right = 26
	bubble.add_theme_stylebox_override("panel", bs)
	talk.add_child(bubble)
	ui.msg = _label(34, INK, false)
	ui.msg.custom_minimum_size.y = 102
	ui.msg.add_theme_constant_override("line_spacing", -8)
	ui.msg.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bubble.add_child(ui.msg)
	var fr := _row(ui.foot, 16)
	ui.undo = _button(func(): board.undo(), "undo", null, 126)
	ui.redo = _button(func(): board.redo(), "redo", null, 126)
	ui.act = _button(_act, "drop", Color("2a94a0"), 126)
	ui.act.add_theme_font_size_override("font_size", 52)
	ui.act.size_flags_horizontal = SIZE_EXPAND_FILL
	ui.reset = _button(func(): board.restart(), "restart", null, 126)
	for b in [ui.undo, ui.redo, ui.act, ui.reset]:
		fr.add_child(b)
	ui.head.resized.connect(_fit_board)
	ui.foot.resized.connect(_fit_board)
	board.changed.connect(_refresh)
	board.say.connect(_say)
	board.solved.connect(_on_solved)
	board.replay_done.connect(func(): _show_win(false))


func open(i: int) -> void:
	index = i
	Settings.last = i
	Settings.save()
	_only(game)
	Sfx.music("game")
	ui.title.text = "%d. %s" % [i + 1, tr(Levels.ALL[i].id)]
	board.load_level(Levels.ALL[i])
	_fit_board()
	ui.msg.text = tr(Levels.ALL[i].id + "_TIP")


func _say(key: String) -> void:
	# Hamle eski uyarıyı siler, siparişin kendi notu geri gelir.
	ui.msg.text = tr(key if key else Levels.ALL[index].id + "_TIP")


func _refresh() -> void:
	var s := board.state
	for i in 2:
		var gc: GoalChip = ui.goals[i]
		gc.visible = i < board.level.goals.size()
		if gc.visible:
			var g: Array = board.level.goals[i]
			gc.show_goal(g[0], tr("ANYWHERE") if g[1] == 0 else tr("FLOOR") % g[1], mini(Rules.goal_count(s, g), g[2]), g[2])
	ui.stats.show_cost(board.cost())
	ui.undo.disabled = board.cursor == 0 or board.replaying
	ui.redo.disabled = board.cursor >= board.history.size() or board.replaying
	ui.reset.disabled = board.replaying or board.cursor == 0
	var b := board.bucket()
	var pour := b >= 0 and Rules.can_pour(s, b)
	var fill := b >= 0 and Rules.can_fill(board.level, s, b)
	ui.act.text = tr("FILL") % s.spring if fill else tr("POUR" if pour else "NO_WATER")
	ui.act.disabled = not (pour or fill) or board.replaying


func _act() -> void:
	if ui.act.disabled:
		return
	var b := board.bucket()
	board.play(["pour" if Rules.can_pour(board.state, b) else "fill", b])


func _hint() -> void:
	if board.busy or board.replaying:
		return
	var r := Solver.solve(board.level, board.state)
	if not r.found or r.path.is_empty():
		ui.msg.text = tr("H_DEAD")
		return
	var m: Array = r.path[0]
	var names := func(i): return "%s (%d)" % [tr("K%d" % board.state.kinds[i]), Rules.weight(board.state, i)]
	var t := ""
	match m[0]:
		"pull": t = tr("H_PULL") % [names.call(m[1]), names.call(m[2]), m[3]]
		"lower": t = tr("H_LOWER") % [names.call(m[1]), m[2]]
		"pour": t = tr("H_POUR")
		"fill": t = tr("H_FILL")
	ui.msg.text = t[0].to_upper() + t.substr(1)


# --- Sonuç ----------------------------------------------------------------

func _build_win() -> void:
	var d := _dialog()
	win = d[0]
	ui.wpanel = d[2]
	var v: VBoxContainer = d[1]
	ui.wtitle = _label(80, RED)
	v.add_child(ui.wtitle)
	ui.whero = Control.new()
	ui.whero.custom_minimum_size.y = 560
	ui.whero.draw.connect(func():
		var h: float = ui.whero.size.y
		_island(ui.whero, Rect2((ui.whero.size.x - h * 0.8) / 2, 0, h * 0.8, h), true))
	v.add_child(ui.whero)
	ui.wend = _label(38)
	v.add_child(ui.wend)
	ui.rows = []
	for i in 3:
		var r := _row(v)
		var star := StarIcon.new()
		r.add_child(star)
		var a := _label(46, INK, false)
		a.size_flags_horizontal = SIZE_EXPAND_FILL
		r.add_child(a)
		var b := _label(46, INK, false)
		b.autowrap_mode = TextServer.AUTOWRAP_OFF
		r.add_child(b)
		ui.rows.append([star, a, b])
	ui.next = _button(_next, "play", RED, 130)
	v.add_child(ui.next)
	var h := _row(v)
	ui.watch = _button(_watch)
	ui.again = _button(func(): go(open.bind(index)))
	for b in [ui.watch, ui.again]:
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		h.add_child(b)


func _on_solved() -> void:
	var c := board.cost()
	var par: Array = board.level.par
	var stars := 0
	for j in 3:
		stars += int(c[j] <= par[j])
	var id: String = board.level.id
	Settings.stars[id] = maxi(stars, Settings.stars.get(id, 0))
	Settings.save()
	await get_tree().create_timer(1.1).timeout
	# Bu arada menüye dönülmüş ya da hamle geri alınmış olabilir.
	if game.visible and Rules.solved(board.level, board.state) and not board.busy and not win.visible:
		_show_win(true)


func _show_win(fresh: bool) -> void:
	var c := board.cost()
	var last := index == Levels.ALL.size() - 1
	ui.wtitle.text = tr("WIN_ALL" if last else "WIN")
	ui.whero.visible = last
	ui.wend.visible = last
	ui.wend.text = tr("END_TEXT")
	for j in 3:
		var ok: bool = c[j] <= board.level.par[j]
		ui.rows[j][0].set_on(ok, 0.35 + j * 0.28 if fresh else 0.0)
		ui.rows[j][1].text = tr(["S_WATER", "S_ROPE", "S_MOVES"][j])
		ui.rows[j][2].text = tr("BEST") % [c[j], board.level.par[j]]
	ui.watch.text = tr("WATCH")
	ui.again.text = tr("AGAIN")
	ui.next.text = tr("ORDERS" if last else "NEXT")
	win.visible = true
	if fresh:
		Sfx.play("win")
		Board.buzz(60)
	var p: Control = ui.wpanel
	await get_tree().process_frame
	p.pivot_offset = p.size / 2
	p.scale = Vector2.ONE * 0.85
	win.modulate.a = 0.0
	var t := create_tween().set_parallel()
	t.tween_property(p, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(win, "modulate:a", 1.0, 0.2)


func _watch() -> void:
	win.visible = false
	ui.msg.text = tr("REPLAY")
	board.replay()
	ui.msg.text = tr("REPLAY")


func _next() -> void:
	go(show_orders if index == Levels.ALL.size() - 1 else open.bind(index + 1))


# --- Ayarlar --------------------------------------------------------------

func _build_settings() -> void:
	var d := _dialog()
	settings = d[0]
	var v: VBoxContainer = d[1]
	ui.stitle = _label(64, TEAL)
	v.add_child(ui.stitle)
	ui.names = {}
	for q in [["MUSIC", "music"], ["SOUNDS", "sound"]]:
		var r := _row(v)
		ui.names[q[0]] = _name_in(r)
		var s := HSlider.new()
		s.custom_minimum_size = Vector2(420, 90)
		s.max_value = 1.0
		s.step = 0.05
		s.value = Settings.music if q[1] == "music" else Settings.sound
		s.value_changed.connect(func(x):
			if q[1] == "music":
				Settings.music = x
			else:
				Settings.sound = x
			Sfx.volumes())
		s.drag_ended.connect(func(_c): Sfx.play("tie"))
		r.add_child(s)
	ui.tog = {}
	for q in ["LANGUAGE", "VIBRATE", "PERF"]:
		var r := _row(v)
		ui.names[q] = _name_in(r)
		var b := _button(_toggle.bind(q), "", null, 104)
		b.custom_minimum_size.x = 300
		r.add_child(b)
		ui.tog[q] = b
	ui.erase = _button(_erase, "", null, 104)
	v.add_child(ui.erase)
	ui.close = _button(func():
		Settings.save()
		settings.visible = false, "", RED, 116)
	v.add_child(ui.close)


func _name_in(r: Control) -> Label:
	var l := _label(44, INK, false)
	l.size_flags_horizontal = SIZE_EXPAND_FILL
	l.size_flags_vertical = SIZE_SHRINK_CENTER
	r.add_child(l)
	return l


func _open_settings() -> void:
	erase_armed = false
	settings.visible = true
	_settings_text()


func _settings_text() -> void:
	ui.stitle.text = tr("SETTINGS")
	for q in ui.names:
		ui.names[q].text = tr(q)
	ui.tog.LANGUAGE.text = "Türkçe" if Settings.lang == "tr" else "English"
	ui.tog.VIBRATE.text = tr("ON" if Settings.vibrate else "OFF")
	ui.tog.PERF.text = tr("ON" if Settings.perf else "OFF")
	ui.erase.text = tr("RESET_SURE" if erase_armed else "RESET_ALL")
	ui.close.text = tr("CLOSE")


func _toggle(q: String) -> void:
	match q:
		"LANGUAGE":
			var l := TranslationServer.get_loaded_locales()
			Settings.lang = l[(Array(l).find(Settings.lang) + 1) % l.size()]
			TranslationServer.set_locale(Settings.lang)
			_retext()
		"VIBRATE":
			Settings.vibrate = not Settings.vibrate
			Board.buzz(30)
		"PERF": Settings.perf = not Settings.perf
	Settings.save()
	_settings_text()


## Dil değişince açık ekranın yazıları da değişir, oyundaki durum korunur.
func _retext() -> void:
	if menu.visible:
		show_menu()
	elif orders.visible:
		show_orders()
	elif game.visible:
		ui.title.text = "%d. %s" % [index + 1, tr(Levels.ALL[index].id)]
		_say("")
		_refresh()


func _erase() -> void:
	if erase_armed:
		Settings.stars = {}
		Settings.last = 0
		Settings.save()
		erase_armed = false
		_retext()
		_settings_text()
		ui.erase.text = tr("ERASED")
	else:
		erase_armed = true
		_settings_text()


# --- Geçişler -------------------------------------------------------------

func _only(s: Control) -> void:
	board.replaying = false
	for c in [menu, orders, game]:
		c.visible = c == s
	win.visible = false


## Ekranı karartıp değiştirir.
func go(f: Callable) -> void:
	if fade.mouse_filter == MOUSE_FILTER_STOP:
		return
	fade.mouse_filter = MOUSE_FILTER_STOP
	var t := create_tween()
	t.tween_property(fade, "modulate:a", 1.0, 0.16)
	t.tween_callback(f)
	t.tween_interval(0.05)
	t.tween_property(fade, "modulate:a", 0.0, 0.22)
	t.tween_callback(func(): fade.mouse_filter = MOUSE_FILTER_IGNORE)


# --- Küçük parçalar -------------------------------------------------------

class StarIcon extends Control:
	var on := false
	var grow := 1.0
	func _init() -> void:
		custom_minimum_size = Vector2(92, 76)
	func set_on(v: bool, delay: float) -> void:
		on = v
		grow = 1.0
		queue_redraw()
		if v and delay > 0.0:
			grow = 0.0
			var t := create_tween()
			t.tween_interval(delay)
			t.tween_callback(Sfx.play.bind("star"))
			t.tween_method(func(x):
				grow = x
				queue_redraw(), 0.0, 1.0, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	func _draw() -> void:
		Parts.star(self, Vector2(38, 40), 28, false)
		if on and grow > 0.02:
			Parts.star(self, Vector2(38, 40), 28 * grow, true)


class OrderCard extends Button:
	var number := 1
	var title := ""
	var sub := ""
	var stars := -1
	func _draw() -> void:
		var f := get_theme_default_font()
		var a := 0.4 if disabled else 1.0
		var c := Vector2(76, size.y / 2 - 4)
		var big := sub != ""
		draw_circle(c, 44, Color(RED if big else Color("2d8c8a"), a), true, -1, true)
		draw_string(f, c + Vector2(-50, 18), str(number), HORIZONTAL_ALIGNMENT_CENTER, 100, 52, Color(CREAM, a))
		var y := size.y / 2 + (-2 if big else 12)
		draw_string(f, Vector2(146, y), title, HORIZONTAL_ALIGNMENT_LEFT, size.x - 400, 44, Color(INK, a))
		if big:
			draw_string(f, Vector2(146, y + 40), sub, HORIZONTAL_ALIGNMENT_LEFT, 400, 30, Color(RED, a))
		for i in 3:
			Parts.star(self, Vector2(size.x - 186 + i * 66, size.y / 2 - 2), 24, i < stars)


class GoalChip extends Control:
	const ICONS := [preload("res://art/i_bucket.webp"), preload("res://art/i_bucket_empty.webp"), preload("res://art/i_grain.webp"),
		preload("res://art/i_flour.webp"), preload("res://art/i_bread.webp"), preload("res://art/i_stone.webp")]
	var font: Font
	var kind := 0
	var where := ""
	var have := 0
	var need := 1
	func _init() -> void:
		custom_minimum_size = Vector2(290, 88)
		mouse_filter = MOUSE_FILTER_IGNORE
	func show_goal(p_kind: int, p_where: String, p_have: int, p_need: int) -> void:
		kind = p_kind
		where = p_where
		have = p_have
		need = p_need
		custom_minimum_size.x = 112 + maxf(font.get_string_size(where, HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x, 70) + 26
		queue_redraw()
	func _draw() -> void:
		var done := have >= need
		var s := StyleBoxFlat.new()
		s.bg_color = Color("dff0d0") if done else CREAM
		s.set_corner_radius_all(28)
		s.border_color = Color("5c9a45") if done else RED
		s.set_border_width_all(5)
		draw_style_box(s, Rect2(Vector2.ZERO, size))
		# Yükün yalnızca alt yarısı, ipleri olmadan
		var t: Texture2D = ICONS[kind]
		var src := Rect2(0, t.get_height() * 0.38, t.get_width(), t.get_height() * 0.62)
		draw_texture_rect_region(t, Rect2(10, 8, 100, 71), src)
		draw_string(font, Vector2(114, 38), where, HORIZONTAL_ALIGNMENT_LEFT, -1, 32, INK)
		draw_string(font, Vector2(114, 74), "%d/%d" % [have, need], HORIZONTAL_ALIGNMENT_LEFT, -1, 36, Color("3f7a2c") if done else RED)


class StatChip extends Control:
	var font: Font
	var cost := [0, 0, 0]
	func _init() -> void:
		custom_minimum_size.y = 88
		mouse_filter = MOUSE_FILTER_IGNORE
	func show_cost(c: Array) -> void:
		cost = c
		queue_redraw()
	func _draw() -> void:
		var s := StyleBoxFlat.new()
		s.bg_color = Color(CREAM, 0.9)
		s.set_corner_radius_all(28)
		draw_style_box(s, Rect2(Vector2.ZERO, size))
		for i in 3:
			var c := size.x * (i + 0.5) / 3.0
			draw_string(font, Vector2(c - 90, 34), [tr("S_WATER"), tr("S_ROPE").get_slice(" (", 0), tr("S_MOVES")][i], HORIZONTAL_ALIGNMENT_CENTER, 180, 27, Color(INK, 0.75))
			draw_string(font, Vector2(c - 90, 74), str(cost[i]), HORIZONTAL_ALIGNMENT_CENTER, 180, 40, TEAL)
