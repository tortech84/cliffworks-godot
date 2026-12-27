class_name Mascot
extends Control
## The Grey Octopus mascot, drawn as vectors so it can move: waving arms,
## blinking eyes and a few moods. The shapes match tools/art/octo.py (the
## logo), in the same 512 x 512 space. It never takes any input.

enum Mood {
	IDLE,   ## looks around and smiles
	TALK,   ## explains something, one arm raised
	HAPPY,  ## cheers: arms up, hopping, closed smiling eyes
	WAVE,   ## smiles at the player and waves one arm
}

const BODY := Color("#8e97ab")
const DARK := Color("#5d6578")
const LIGHT := Color("#b9c0cf")
const INK := Color("#23263a")
const FRAME := 1.0 / 30.0

## Left arms from the outside in, as start + two cubic curves. The right side
## is the mirror image.
const ARMS := [
	[Vector2(165, 270), Vector2(115, 295), Vector2(72, 325), Vector2(62, 368), Vector2(56, 396), Vector2(84, 412), Vector2(98, 390)],
	[Vector2(190, 290), Vector2(155, 335), Vector2(122, 380), Vector2(130, 428), Vector2(135, 456), Vector2(166, 452), Vector2(162, 430)],
	[Vector2(216, 300), Vector2(206, 350), Vector2(194, 398), Vector2(202, 444), Vector2(206, 470), Vector2(178, 468), Vector2(182, 448)],
	[Vector2(242, 306), Vector2(244, 356), Vector2(238, 406), Vector2(240, 456), Vector2(240, 480), Vector2(214, 478), Vector2(218, 458)],
]
## The outer arm when it is raised.
const ARM_UP := [Vector2(150, 262), Vector2(92, 268), Vector2(38, 232), Vector2(34, 172), Vector2(32, 138), Vector2(68, 128), Vector2(76, 156)]
const HEAD := [Vector2(256, 52), Vector2(366, 52), Vector2(410, 140), Vector2(404, 218), Vector2(398, 292), Vector2(336, 318),
		Vector2(256, 318), Vector2(176, 318), Vector2(114, 292), Vector2(108, 218), Vector2(102, 140), Vector2(146, 52), Vector2(256, 52)]

var mood := Mood.IDLE
## 1 = swimming up with the arms trailing behind, 0 = at rest.
var swim := 0.0

var _time := 0.0
var _since_draw := 0.0
var _left_up := 0.0    # 0 = arm down, 1 = raised
var _right_up := 0.0
var _next_blink := 2.0

static var _head_rim: PackedVector2Array
static var _head_points: PackedVector2Array
static var _head_colors: PackedColorArray
static var _head_index: PackedInt32Array


func _init(p_size := 128.0, p_mood := Mood.IDLE) -> void:
	custom_minimum_size = Vector2.ONE * p_size
	size = custom_minimum_size
	mood = p_mood
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _head_rim.is_empty():
		_build_head()


## Puts a mascot on the top edge of a panel, as if it sat there. The panel may
## be a container: the mascot does not change its layout.
static func sit_on(panel: Control, p_size: float, p_mood: Mood) -> Mascot:
	var holder := Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(holder)
	var m := Mascot.new(p_size, p_mood)
	holder.add_child(m)
	m.set_anchors_preset(Control.PRESET_CENTER_TOP)
	m.offset_left = -p_size / 2; m.offset_right = p_size / 2
	# The arms end at 0.95 of the height, let them hang over the edge a little.
	m.offset_top = -p_size * 0.86; m.offset_bottom = p_size * 0.14
	return m


func _process(delta: float) -> void:
	_time += delta
	var k := 1.0 - exp(-delta * 9.0)
	_left_up = lerpf(_left_up, 1.0 if mood == Mood.HAPPY else 0.0, k)
	_right_up = lerpf(_right_up, 1.0 if mood != Mood.IDLE else 0.0, k)
	if _time > _next_blink + 0.16:
		_next_blink = _time + randf_range(2.0, 4.5)
	_since_draw += delta
	if _since_draw >= FRAME:
		_since_draw = 0.0
		queue_redraw()


func _draw() -> void:
	var u := minf(size.x, size.y) / 512.0
	var hop := 0.0
	var squash := 1.0 + sin(_time * 2.2) * 0.012
	squash += swim * 0.07 * sin(_time * 11.0)
	if mood == Mood.HAPPY:
		var beat := absf(sin(_time * 5.0))
		hop = beat * 34.0
		squash = 0.95 + beat * 0.07
	# Squash around the feet, keep it centered.
	var o := Vector2(size.x / 2 - 256 * u * (2.0 - squash), size.y - (512 * squash + hop) * u)
	draw_set_transform(o, 0.0, Vector2(u * (2.0 - squash), u * squash))
	for i in ARMS.size():
		_draw_arm(i, false)
		_draw_arm(i, true)
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), _head_index, _head_points, _head_colors)
	draw_polyline(_head_rim, DARK, 7.0, true)
	draw_polyline(_curve([Vector2(170, 120), Vector2(190, 92), Vector2(222, 80), Vector2(250, 80)]), Color(1, 1, 1, 0.5), 14.0, true)
	_draw_face()
	draw_set_transform(Vector2.ZERO)


func _draw_arm(i: int, right: bool) -> void:
	var up := (_right_up if right else _left_up) if i == 0 else 0.0
	var points := []
	for k in 7:
		var p: Vector2 = ARMS[i][k]
		if up > 0.001:
			p = p.lerp(ARM_UP[k], up)
		# The tip swings more than the root.
		var swing := k / 6.0
		p.x = lerpf(p.x, lerpf(p.x, 236.0, 0.55 * swing), swim)
		p.y += swim * swing * 40.0
		p.x += sin(_time * 1.9 + i * 0.9 + (0.7 if right else 0.0) - k * 0.35) * 11.0 * swing
		if up > 0.001:
			p.y += sin(_time * 7.0 + (1.0 if right else 0.0)) * 12.0 * swing * up
		points.append(Vector2(512 - p.x, p.y) if right else p)
	var line := _curve(points)
	for part in [[DARK, 40.0], [BODY, 29.0]]:
		draw_polyline(line, part[0], part[1], true)
		for tip in [line[0], line[-1]]:
			draw_circle(tip, part[1] / 2, part[0], true, -1, true)


func _draw_face() -> void:
	var happy := mood == Mood.HAPPY
	var look := Vector2(sin(_time * 0.7) * 7.0, sin(_time * 0.43) * 4.0)
	if mood == Mood.WAVE:
		look = Vector2.ZERO
	elif mood == Mood.TALK:
		look = Vector2(8, 4 + sin(_time * 0.9) * 3.0)
	var open := 1.0
	if _time > _next_blink:
		open = absf((_time - _next_blink) / 0.08 - 1.0)
	for x: float in [205.0, 307.0]:
		if happy:
			draw_arc(Vector2(x, 222), 27, PI * 1.12, PI * 1.88, 16, INK, 11.0, true)
		elif open < 0.25:
			draw_line(Vector2(x - 28, 208), Vector2(x + 28, 208), INK, 8.0, true)
		else:
			_ellipse(Vector2(x, 205), Vector2(36, 40 * open), Color.WHITE)
			_ellipse(Vector2(x, 208) + look, Vector2(21, 21 * open), INK)
			_ellipse(Vector2(x + 8, 208 - 9 * open) + look, Vector2(8, 8 * open), Color.WHITE)
	for x: float in [172.0, 340.0]:
		_ellipse(Vector2(x, 258), Vector2(18, 10), Color(1, 0.56, 0.64, 0.6))
	var gape := 0.0
	if happy:
		gape = 24.0
	elif mood == Mood.TALK:
		gape = 5.0 + 10.0 * absf(sin(_time * 7.0) * sin(_time * 2.3))
	if gape > 0.0:
		var mouth := PackedVector2Array()
		for k in 17:
			var a := PI * k / 16.0
			mouth.append(Vector2(256 + cos(a) * 24, 258 + sin(a) * gape))
		draw_colored_polygon(mouth, INK)
		draw_polyline(mouth, INK, 5.0, true)
		if happy:
			_ellipse(Vector2(256, 273), Vector2(12, 6), Color("#ff8fa3"))
	else:
		draw_polyline(_curve([Vector2(236, 262), Vector2(249, 275), Vector2(263, 275), Vector2(276, 262)]), INK, 8.0, true)


func _ellipse(center: Vector2, r: Vector2, col: Color) -> void:
	var pts := PackedVector2Array()
	for k in 24:
		pts.append(center + Vector2.from_angle(TAU * k / 24.0) * r)
	draw_colored_polygon(pts, col)


## Points along cubic curves given as start, (control, control, end)...
static func _curve(p: Array) -> PackedVector2Array:
	var out := PackedVector2Array([p[0]])
	for i in range(0, p.size() - 1, 3):
		for k in range(1, 11):
			out.append((p[i] as Vector2).bezier_interpolate(p[i + 1], p[i + 2], p[i + 3], k / 10.0))
	return out


## The head as rings of colored triangles: a soft light from the top left.
static func _build_head() -> void:
	_head_rim = _curve(HEAD)
	var n := _head_rim.size() - 1
	var center := Vector2(226, 132)
	const RINGS := 6
	_head_points.append(center)
	_head_colors.append(LIGHT)
	for ring in range(1, RINGS + 1):
		for i in n:
			var p := center.lerp(_head_rim[i], float(ring) / RINGS)
			var d := p.distance_to(center) / 225.0
			_head_points.append(p)
			_head_colors.append(LIGHT.lerp(BODY, d / 0.6) if d < 0.6 else BODY.lerp(DARK, minf((d - 0.6) / 0.4, 1.0) * 0.85))
			var a := 1 + (ring - 1) * n + i
			var b := 1 + (ring - 1) * n + (i + 1) % n
			if ring == 1:
				_head_index.append_array([0, a, b])
			else:
				_head_index.append_array([a - n, a, b, a - n, b, b - n])
