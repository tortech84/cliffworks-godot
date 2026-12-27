extends Node
## Gerçek dokunma olaylarıyla uçtan uca oynar ve ekran görüntüsü alır.
## Yalnızca görüntü alınan kareler çizilir, bu yüzden --fixed-fps 60 gerekir.
## xvfb-run godot --fixed-fps 60 --path . res://tests/ui.tscn -- <klasör>
var main
var out := "/tmp"
var fails := 0

func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		printerr("HATA: ", what)

func wait(t: float) -> void:
	await get_tree().create_timer(t).timeout

func shot(n: String) -> void:
	RenderingServer.render_loop_enabled = true
	for i in 3:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, n])
	RenderingServer.render_loop_enabled = false

func press(p: Vector2, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	e.position = p
	Input.parse_input_event(e)

func glide(a: Vector2, b: Vector2, snap := "") -> void:
	var k := get_viewport().get_final_transform()
	press(k * a, true)
	for i in 8:
		var e := InputEventMouseMotion.new()
		e.button_mask = MOUSE_BUTTON_MASK_LEFT
		e.position = k * a.lerp(b, (i + 1) / 8.0)
		Input.parse_input_event(e)
		await get_tree().process_frame
	if snap:
		await shot(snap)
	press(k * b, false)
	await get_tree().process_frame

func do_move(m: Array, snap := "") -> void:
	var b: Board = main.board
	var o := b.global_position
	match m[0]:
		"pull":
			await glide(o + b.item_pos(m[1]), o + b.item_pos(m[2]), snap + "_rope" if snap else "")
			var p := o + b.item_pos(m[1])
			await glide(p, p + Vector2(20, b.fh() * m[3]))
		"lower":
			var p := o + b.item_pos(m[1])
			await glide(p, p + Vector2(0, b.fh() * m[2]))
		_:
			var p: Vector2 = main.ui.act.get_global_rect().get_center()
			await glide(p, p)
	if snap and m[0] == "pour":
		await wait(0.8)
		await shot(snap + "_pour")
	while b.busy:
		await get_tree().process_frame

func settle() -> void:
	while main.board.busy or main.fade.mouse_filter == Control.MOUSE_FILTER_STOP:
		await get_tree().process_frame

func _ready() -> void:
	out = OS.get_cmdline_user_args()[0]
	RenderingServer.render_loop_enabled = false
	Settings.path = "user://test.cfg"   # gerçek kayda dokunma
	DirAccess.remove_absolute(Settings.path)
	Settings.load_all()
	check(Settings.lang == "en", "ilk açılış İngilizce")
	main = load("res://ui/main.tscn").instantiate()
	add_child(main)
	await wait(0.5)
	await shot("menu_en")
	main._open_settings()
	main._toggle("LANGUAGE")
	await wait(0.1)
	await shot("settings")
	main.settings.visible = false
	for i in Levels.ALL.size():
		main.open(i)
		await wait(0.4)
		await shot("o%d" % (i + 1))
		var b: Board = main.board
		var path: Array = Solver.solve(b.level, b.state).path
		for j in path.size():
			await do_move(path[j], "o%d_%d" % [i + 1, j] if i in [1, 5] else "")
			check(b.cursor == j + 1 and b.history[j][1] == path[j], "sipariş %d hamle %d: %s" % [i + 1, j, path[j]])
		if i == 1:
			await shot("o2_done")
		await wait(2.8)
		check(main.win.visible, "sipariş %d biter" % (i + 1))
		if i in [1, 7]:
			await shot("win%d" % (i + 1))
	main._watch()
	var t := 0.0
	while not main.win.visible and t < 40.0:
		await wait(0.2)
		t += 0.2
	check(main.win.visible and main.board.cursor == 9, "düzen kendi kendine baştan sona çalışır")
	main.show_orders()
	await wait(0.2)
	await shot("orders")
	main.show_menu()
	await wait(0.2)
	await shot("menu_end")
	# Kayıt yeniden okunur
	Settings.stars = {}
	Settings.lang = "en"
	Settings.load_all()
	check(Settings.stars.size() == 8 and Settings.lang == "tr", "ilerleme ve dil kaydedilir")
	main.open(0)
	await wait(0.2)
	var bb: Board = main.board
	bb.tie(0, 1)
	var p := bb.item_pos(1)
	await glide(p, p + Vector2(0, -bb.fh() * 2))
	await settle()
	check(bb.state.floors[1] == 3, "hafif olanı yukarı sürüklemek de olur")
	bb.undo()
	await settle()
	check(bb.state.floors[1] == 1 and is_equal_approx(bb.vis[1], 1.0), "geri al")
	bb.restart()
	bb.play(["lower", 0, 4])
	await settle()
	main._hint()
	check(main.ui.msg.text == tr("H_DEAD"), "çıkmazı ipucu söyler")
	main.go(main.show_orders)
	await settle()
	check(main.orders.visible and not main.game.visible, "geri dönüş")
	DirAccess.remove_absolute(Settings.path)
	print("Arayüz testi tamam, hata: ", fails)
	get_tree().quit(1 if fails else 0)
