extends Control
## Menü, oyun ekranı ve sonuç penceresi.

const SAVE := "user://save.cfg"
const INK := Color("3a2a22")
const TEAL := Color("17494b")
const RED := Color("d4553a")
const CREAM := Color("fff7e6")

var cfg := ConfigFile.new()
var font: FontVariation
var board: Board
var index := 0
var menu: Control
var game: Control
var win: Control
var root: MarginContainer
var ui := {}


func _ready() -> void:
	cfg.load(SAVE)
	TranslationServer.set_locale(cfg.get_value("s", "lang", "en"))
	Sfx.on = cfg.get_value("s", "sound", true)
	add_child(Sfx.new())
	font = FontVariation.new()
	font.base_font = load("res://fonts/Baloo2.ttf")
	font.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 700}
	theme = _make_theme()
	get_tree().set_quit_on_go_back(false)
	root = MarginContainer.new()
	root.set_anchors_preset(PRESET_FULL_RECT)
	add_child(root)
	get_viewport().size_changed.connect(_safe_area)
	_safe_area()
	_build()
	show_menu()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if game and game.visible:
			show_menu()
		else:
			get_tree().quit()


func _unhandled_key_input(e: InputEvent) -> void:
	if not e.is_pressed() or not game.visible or win.visible or board.replaying:
		return
	match e.keycode:
		KEY_Z, KEY_LEFT: board.undo()
		KEY_Y, KEY_RIGHT: board.redo()
		KEY_R: board.restart()
		KEY_ESCAPE: show_menu()


## Bilgisayarda tekerlek zamanı ileri geri sarar.
func _input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and game.visible and not win.visible and not board.replaying:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP:
			board.undo()
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			board.redo()


func _draw() -> void:
	var a := Color("7cc7da")
	var b := Color("fbe9c6")
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)]), PackedColorArray([a, a, b, b]))


func _safe_area() -> void:
	var top := 0.0
	var bottom := 0.0
	if OS.has_feature("mobile"):
		var win_size := Vector2(DisplayServer.window_get_size())
		var safe := DisplayServer.get_display_safe_area()
		var k := get_viewport_rect().size.y / win_size.y
		top = safe.position.y * k
		bottom = maxf(0.0, win_size.y - safe.end.y) * k
	# Geniş pencerede oyun ortada, telefon genişliğinde kalır.
	var side := maxf(0.0, (get_viewport_rect().size.x - 1080.0) / 2.0)
	root.add_theme_constant_override("margin_top", int(top))
	root.add_theme_constant_override("margin_bottom", int(bottom))
	root.add_theme_constant_override("margin_left", int(side))
	root.add_theme_constant_override("margin_right", int(side))
	queue_redraw()


func _style(col: Color, r := 26) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = col
	s.set_corner_radius_all(r)
	s.set_content_margin_all(18)
	s.content_margin_left = 26
	s.content_margin_right = 26
	return s


func _make_theme() -> Theme:
	var t := Theme.new()
	t.default_font = font
	t.default_font_size = 40
	t.set_color("font_color", "Label", INK)
	t.set_stylebox("normal", "Button", _style(CREAM))
	t.set_stylebox("hover", "Button", _style(CREAM))
	t.set_stylebox("pressed", "Button", _style(Color("ead9b8")))
	t.set_stylebox("disabled", "Button", _style(Color(1, 0.97, 0.9, 0.45)))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		t.set_color(c, "Button", INK)
	t.set_color("font_disabled_color", "Button", Color(INK, 0.45))
	return t


func _label(fs: int, col := INK, center := true) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if center:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


func _button(f: Callable, col = null, expand := true) -> Button:
	var b := Button.new()
	b.custom_minimum_size.y = 116
	b.pressed.connect(f)
	if expand:
		b.size_flags_horizontal = SIZE_EXPAND_FILL
	if col != null:
		for s in ["normal", "hover"]:
			b.add_theme_stylebox_override(s, _style(col))
		b.add_theme_stylebox_override("pressed", _style((col as Color).darkened(0.15)))
		for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			b.add_theme_color_override(c, Color.WHITE)
	return b


func _column(parent: Control, sep: int, pad := 30) -> VBoxContainer:
	var m := MarginContainer.new()
	for s in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + s, pad)
	m.set_anchors_preset(PRESET_FULL_RECT)
	parent.add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	m.add_child(v)
	return v


func _build() -> void:
	# Menü
	menu = Control.new()
	root.add_child(menu)
	var v := _column(menu, 22, 60)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	var title := _label(150, TEAL)
	title.text = "Cliffworks"
	v.add_child(title)
	ui.sub = _label(46, RED)
	v.add_child(ui.sub)
	ui.rule = _label(42)
	v.add_child(ui.rule)
	var gap := Control.new()
	gap.custom_minimum_size.y = 24
	v.add_child(gap)
	ui.levels = []
	for i in Levels.ALL.size():
		var b := _button(open.bind(i))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_font_size_override("font_size", 46)
		v.add_child(b)
		ui.levels.append(b)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 20)
	v.add_child(h)
	ui.lang = _button(_toggle_lang, TEAL)
	ui.sound = _button(_toggle_sound, TEAL)
	h.add_child(ui.lang)
	h.add_child(ui.sound)
	var ver := _label(30, Color(INK, 0.7))
	ver.text = "v%s · %s" % [ProjectSettings.get_setting("application/config/version"), BuildInfo.COMMIT]
	v.add_child(ver)

	# Oyun
	game = Control.new()
	root.add_child(game)
	var g := VBoxContainer.new()
	g.set_anchors_preset(PRESET_FULL_RECT)
	g.add_theme_constant_override("separation", 0)
	game.add_child(g)
	var headbox := MarginContainer.new()
	for s in ["left", "right", "top"]:
		headbox.add_theme_constant_override("margin_" + s, 20)
	g.add_child(headbox)
	var head := VBoxContainer.new()
	head.add_theme_constant_override("separation", 4)
	headbox.add_child(head)
	var row := HBoxContainer.new()
	head.add_child(row)
	ui.back = _button(show_menu, null, false)
	ui.back.custom_minimum_size = Vector2(170, 96)
	row.add_child(ui.back)
	ui.title = _label(48, TEAL)
	ui.title.size_flags_horizontal = SIZE_EXPAND_FILL
	ui.title.size_flags_vertical = SIZE_SHRINK_CENTER
	row.add_child(ui.title)
	ui.hint = _button(_hint, null, false)
	ui.hint.custom_minimum_size = Vector2(170, 96)
	row.add_child(ui.hint)
	ui.goal = _label(42, RED)
	head.add_child(ui.goal)
	ui.stats = _label(34, INK)
	head.add_child(ui.stats)
	board = Board.new()
	board.font = font
	board.size_flags_vertical = SIZE_EXPAND_FILL
	g.add_child(board)
	var foot := PanelContainer.new()
	var fs := _style(Color("1f7f8c"), 0)
	foot.add_theme_stylebox_override("panel", fs)
	g.add_child(foot)
	var fv := VBoxContainer.new()
	fv.add_theme_constant_override("separation", 14)
	foot.add_child(fv)
	ui.msg = _label(36, Color.WHITE)
	ui.msg.custom_minimum_size.y = 104
	ui.msg.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	fv.add_child(ui.msg)
	ui.act = _button(_act, RED)
	fv.add_child(ui.act)
	var fr := HBoxContainer.new()
	fr.add_theme_constant_override("separation", 14)
	fv.add_child(fr)
	ui.undo = _button(func(): board.undo())
	ui.redo = _button(func(): board.redo())
	ui.reset = _button(func(): board.restart())
	for b in [ui.undo, ui.redo, ui.reset]:
		fr.add_child(b)
	board.changed.connect(_refresh)
	board.say.connect(func(k): ui.msg.text = tr(k) if k else "")
	board.solved.connect(_on_solved)
	board.replay_done.connect(func(): _show_win(false))

	# Sonuç
	win = ColorRect.new()
	win.color = Color(0.05, 0.15, 0.16, 0.55)
	win.set_anchors_preset(PRESET_FULL_RECT)
	add_child(win)
	var cc := CenterContainer.new()
	cc.set_anchors_preset(PRESET_FULL_RECT)
	win.add_child(cc)
	var p := PanelContainer.new()
	p.custom_minimum_size.x = 860
	var ps := _style(CREAM, 44)
	ps.set_content_margin_all(48)
	p.add_theme_stylebox_override("panel", ps)
	cc.add_child(p)
	var wv := VBoxContainer.new()
	wv.add_theme_constant_override("separation", 22)
	p.add_child(wv)
	ui.wtitle = _label(76, RED)
	wv.add_child(ui.wtitle)
	ui.rows = []
	for i in 3:
		var r := HBoxContainer.new()
		var star := StarIcon.new()
		r.add_child(star)
		var a := _label(44, INK, false)
		a.size_flags_horizontal = SIZE_EXPAND_FILL
		r.add_child(a)
		var b := _label(44, INK, false)
		b.autowrap_mode = TextServer.AUTOWRAP_OFF
		r.add_child(b)
		wv.add_child(r)
		ui.rows.append([star, a, b])
	ui.watch = _button(_watch, TEAL)
	ui.again = _button(func(): open(index), Color("8a5a34"))
	ui.next = _button(_next, RED)
	for b in [ui.watch, ui.again, ui.next]:
		wv.add_child(b)


# --- Ekranlar -------------------------------------------------------------

func show_menu() -> void:
	board.replaying = false
	menu.visible = true
	game.visible = false
	win.visible = false
	ui.sub.text = tr("SUB")
	ui.rule.text = tr("RULE")
	ui.lang.text = tr("LANG")
	ui.sound.text = tr("SOUND_ON" if Sfx.on else "SOUND_OFF")
	for i in Levels.ALL.size():
		var id: String = Levels.ALL[i].id
		var stars: int = cfg.get_value("stars", id, -1)
		ui.levels[i].text = "%d.  %s%s" % [i + 1, tr(id), "" if stars < 0 else "   %d/3" % stars]


func open(i: int) -> void:
	index = i
	menu.visible = false
	win.visible = false
	game.visible = true
	ui.back.text = tr("MENU")
	ui.hint.text = tr("HINT")
	ui.title.text = "%d. %s" % [i + 1, tr(Levels.ALL[i].id)]
	ui.undo.text = tr("UNDO")
	ui.redo.text = tr("REDO")
	ui.reset.text = tr("RESET")
	ui.msg.text = tr(Levels.ALL[i].id + "_TIP")
	board.load_level(Levels.ALL[i])


func _refresh() -> void:
	var s := board.state
	var goals := []
	for g in board.level.goals:
		var n := tr("K%d" % g[0])
		var c := mini(Rules.goal_count(s, g), g[2])
		goals.append(_goal_text(n, g, c))
	ui.goal.text = "   ".join(goals)
	ui.stats.text = tr("STATS") % board.cost()
	ui.undo.disabled = board.cursor == 0 or board.replaying
	ui.redo.disabled = board.cursor >= board.history.size() or board.replaying
	ui.reset.disabled = board.replaying
	ui.hint.disabled = board.replaying
	var b := board.bucket()
	var pour := b >= 0 and Rules.can_pour(s, b)
	var fill := b >= 0 and Rules.can_fill(board.level, s, b)
	ui.act.text = tr("FILL") % s.spring if fill else tr("POUR" if pour else "NO_WATER")
	ui.act.disabled = not (pour or fill) or board.replaying


func _goal_text(n: String, g: Array, c: int) -> String:
	if g[1] == 0:
		return tr("GOAL_ANY") % [n, c, g[2]]
	return tr("GOAL_AT").format({"k": n, "f": g[1], "c": c, "n": g[2]})


func _act() -> void:
	var b := board.bucket()
	board.play(["pour" if Rules.can_pour(board.state, b) else "fill", b])


func _hint() -> void:
	if board.busy:
		return
	var r := Solver.solve(board.level, board.state)
	if not r.found or r.path.is_empty():
		ui.msg.text = tr("H_DEAD")
		return
	var m: Array = r.path[0]
	var names := func(i): return "%s (%d)" % [tr("K%d" % board.state.kinds[i]), Rules.weight(board.state, i)]
	match m[0]:
		"pull": ui.msg.text = tr("H_PULL") % [names.call(m[1]), names.call(m[2]), m[3]]
		"lower": ui.msg.text = tr("H_LOWER") % [names.call(m[1]), m[2]]
		"pour": ui.msg.text = tr("H_POUR")
		"fill": ui.msg.text = tr("H_FILL")


func _on_solved() -> void:
	var c := board.cost()
	var par: Array = board.level.par
	var stars := 0
	for k in 3:
		stars += int(c[k] <= par[k])
	var id: String = board.level.id
	cfg.set_value("stars", id, maxi(stars, cfg.get_value("stars", id, -1)))
	cfg.save(SAVE)
	await get_tree().create_timer(0.7).timeout
	# Bu arada menüye dönülmüş ya da hamle geri alınmış olabilir.
	if game.visible and Rules.solved(board.level, board.state) and not board.busy:
		_show_win(true)


func _show_win(sound: bool) -> void:
	if sound:
		Sfx.play("win")
	var c := board.cost()
	ui.wtitle.text = tr("WIN")
	for k in 3:
		var ok: bool = c[k] <= board.level.par[k]
		ui.rows[k][0].set_on(ok)
		ui.rows[k][1].text = tr(["S_WATER", "S_ROPE", "S_MOVES"][k])
		ui.rows[k][2].text = tr("BEST") % [c[k], board.level.par[k]]
	ui.watch.text = tr("WATCH")
	ui.again.text = tr("AGAIN")
	ui.next.text = tr("NEXT" if index + 1 < Levels.ALL.size() else "END")
	win.visible = true


func _watch() -> void:
	win.visible = false
	ui.msg.text = tr("REPLAY")
	board.replay()


func _next() -> void:
	if index + 1 < Levels.ALL.size():
		open(index + 1)
	else:
		show_menu()


func _toggle_lang() -> void:
	var l := "en" if TranslationServer.get_locale().begins_with("tr") else "tr"
	TranslationServer.set_locale(l)
	cfg.set_value("s", "lang", l)
	cfg.save(SAVE)
	show_menu()


func _toggle_sound() -> void:
	Sfx.on = not Sfx.on
	cfg.set_value("s", "sound", Sfx.on)
	cfg.save(SAVE)
	show_menu()


class StarIcon extends Control:
	var on := false
	func _init() -> void:
		custom_minimum_size = Vector2(84, 64)
	func set_on(v: bool) -> void:
		on = v
		queue_redraw()
	func _draw() -> void:
		var pts := PackedVector2Array()
		for i in 10:
			pts.append(Vector2(32, 34) + Vector2.from_angle(-PI / 2 + i * PI / 5) * (30.0 if i % 2 == 0 else 13.0))
		draw_colored_polygon(pts, Color("e0a12e") if on else Color("ddd0b8"))
