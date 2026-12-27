class_name Parts
## Birkaç ekranın ortak çizimleri.

static func star(c: CanvasItem, p: Vector2, r: float, on: bool) -> void:
	for q in [[r * 1.22, Color("8f5a1c") if on else Color("bca988")], [r, Color("ffc940") if on else Color("e6d8bb")]]:
		var pts := PackedVector2Array()
		for i in 10:
			pts.append(p + Vector2.from_angle(-PI / 2 + i * PI / 5) * q[0] * (1.0 if i % 2 == 0 else 0.5))
		c.draw_colored_polygon(pts, q[1])
		pts.append(pts[0])
		c.draw_polyline(pts, q[1], r * 0.16, true)
