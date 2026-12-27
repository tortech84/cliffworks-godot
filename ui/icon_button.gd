class_name IconButton
extends Button
## Çizimle simge gösteren düğme. Yazısı varsa simge solda kalır.
var icon_name := ""
var tint := Color("3a2a22")


func _init(p_icon := "", p_size := 116.0) -> void:
	icon_name = p_icon
	custom_minimum_size = Vector2(p_size, p_size)


func _draw() -> void:
	var r := 27.0
	var c := Vector2(size.x / 2 if text == "" else 62.0, size.y / 2 - 3)
	var col := Color(tint, 0.35) if disabled else tint
	match icon_name:
		"back": _line([Vector2(8, -20), Vector2(-14, 0), Vector2(8, 20)], c, col)
		"undo", "redo":
			var m := 1.0 if icon_name == "undo" else -1.0
			var pts := PackedVector2Array()
			for i in 15:
				var a := lerpf(-PI * 0.85, PI * 0.55, i / 14.0)
				pts.append(c + Vector2(cos(a) * 20 * m, sin(a) * 20 + 4))
			draw_polyline(pts, col, 8, true)
			var h := pts[0]
			draw_colored_polygon(PackedVector2Array([h + Vector2(-15 * m, 2), h + Vector2(13 * m, 8), h + Vector2(4 * m, -19)]), col)
		"restart":
			draw_arc(c, 21, -PI * 0.25, PI * 1.45, 24, col, 8, true)
			var h := c + Vector2.from_angle(PI * 1.45) * 21
			draw_colored_polygon(PackedVector2Array([h + Vector2(-4, -16), h + Vector2(-4, 16), h + Vector2(19, 1)]), col)
		"hint":
			draw_circle(c + Vector2(0, -8), 19, col, true, -1, true)
			draw_rect(Rect2(c + Vector2(-9, 10), Vector2(18, 8)), col)
			draw_rect(Rect2(c + Vector2(-6, 21), Vector2(12, 5)), col)
			draw_arc(c + Vector2(0, -8), 11, -PI * 0.9, -PI * 0.5, 8, Color(1, 1, 1, 0.8), 4, true)
		"gear":
			for i in 8:
				var v := Vector2.from_angle(i * TAU / 8)
				draw_line(c + v * 14, c + v * r, col, 11, true)
			draw_circle(c, 19, col, true, -1, true)
			draw_circle(c, 8, Color("fff7e6"), true, -1, true)
		"drop":
			var pts := PackedVector2Array([c + Vector2(0, -28)])
			for i in 13:
				var a := lerpf(-0.45, PI + 0.45, i / 12.0)
				pts.append(c + Vector2(cos(a) * 18, sin(a) * 18 + 8))
			draw_colored_polygon(pts, col)
		"play":
			draw_colored_polygon(PackedVector2Array([c + Vector2(-13, -21), c + Vector2(-13, 21), c + Vector2(22, 0)]), col)
		"list":
			for i in 3:
				draw_circle(c + Vector2(-20, -16 + i * 16), 5, col, true, -1, true)
				draw_line(c + Vector2(-7, -16 + i * 16), c + Vector2(24, -16 + i * 16), col, 7, true)


func _line(p: Array, c: Vector2, col: Color) -> void:
	var pts := PackedVector2Array()
	for v in p:
		pts.append(c + v)
	draw_polyline(pts, col, 10, true)
	draw_circle(pts[0], 5, col, true, -1, true)
	draw_circle(pts[-1], 5, col, true, -1, true)
