extends Node
## Ölçüm: godot --path . res://tests/perf.tscn -- <klasör>   (ekran kartı olan bilgisayarda FPS de anlamlıdır)
func _ready() -> void:
	var t0 := Time.get_ticks_msec()
	Settings.path = "user://test.cfg"
	var main = load("res://ui/main.tscn").instantiate()
	add_child(main)
	await RenderingServer.frame_post_draw
	print("motorun açılışı %d ms, oyun ekranlarının yüklenmesi %d ms" % [t0, Time.get_ticks_msec() - t0])
	main.open(7)
	main.board.play(["pull", 1, 3, 1])
	var cpu := 0.0
	var a := Time.get_ticks_usec()
	for i in 60:
		await get_tree().process_frame
		cpu += Performance.get_monitor(Performance.TIME_PROCESS)
	print("kare %.1f ms, bunun betik ve çizim hazırlığı %.2f ms, çizim çağrısı %d" % [(Time.get_ticks_usec() - a) / 60000.0,
		cpu / 60.0 * 1000.0, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])
	print("bellek %d MB, doku belleği %d MB" % [OS.get_static_memory_peak_usage() / 1048576, Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576])
	var img := get_viewport().get_texture().get_image()
	img.save_png(OS.get_cmdline_user_args()[0] + "/perf.png")
	get_tree().quit()
