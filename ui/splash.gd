extends Control
## Firma açılışı: Grey Octopus maskotu derinden yüzerek gelir ve el sallar.
## Inkuation'daki açılışın uyarlaması, su bu oyunun denizinin renginde.
## Dokunuş ya da tuş geçer. Bu sırada oyun ekranı arka planda yüklenir.

const NEXT := "res://ui/main.tscn"
const DURATION := 3.0
const FADE := 0.35
const OCTO := 380.0
const DEEP := Color("0b2a2c")       # project.godot açılış rengiyle aynı
const WATER_TOP := Color("3aa9a6")
const WATER_MIDDLE := Color("17595f")

var _time := 0.0
var _water: Control
var _octo: Mascot
var _name: HBoxContainer
var _sub: Label
var _leaving := false
var _font: FontVariation


func _ready() -> void:
	Settings.load_all()
	ResourceLoader.load_threaded_request(NEXT)
	_font = FontVariation.new()
	_font.base_font = load("res://fonts/Baloo2.ttf")
	_font.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 700}
	set_anchors_preset(PRESET_FULL_RECT)
	_water = Control.new()
	_water.set_anchors_preset(PRESET_FULL_RECT)
	_water.mouse_filter = MOUSE_FILTER_IGNORE
	_water.draw.connect(_draw_water)
	add_child(_water)
	_octo = Mascot.new(OCTO, Mascot.Mood.IDLE)
	_octo.swim = 1.0
	add_child(_octo)
	_name = HBoxContainer.new()
	_name.alignment = BoxContainer.ALIGNMENT_CENTER
	_name.add_theme_constant_override("separation", 20)
	for part in [["grey", Color("b9d3d3")], ["octopus", Color.WHITE]]:
		_name.add_child(_label(part[0], 100, part[1]))
	add_child(_name)
	_sub = _label("G A M E S", 36, Color("b9d3d3"))
	_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_sub)
	var s := AudioStreamPlayer.new()
	s.stream = load("res://sfx/intro.wav")
	s.volume_db = linear_to_db(maxf(Settings.sound, 0.001)) - 8.0
	add_child(s)
	if Settings.sound > 0.0:
		s.play()
	_place()


func _label(text: String, fs: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", _font)
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", color)
	return l


func _process(delta: float) -> void:
	# Yavaş ilk kare maskotu sıçratmasın.
	_time += minf(delta, 0.05)
	if _time > 1.1:
		_octo.mood = Mascot.Mood.WAVE
	_place()
	_water.queue_redraw()
	if _time >= DURATION:
		_leave()


func _place() -> void:
	var middle := size / 2.0
	var q := clampf(_time, 0.0, 1.0) - 1.0
	var rise := 1.0 + 2.2 * q * q * q + 1.2 * q * q
	_octo.swim = 1.0 - smoothstep(0.5, 1.2, _time)
	_octo.position = Vector2(middle.x - OCTO / 2.0,
			middle.y - 300.0 + (1.0 - rise) * (middle.y + 340.0) + sin(_time * 2.0) * 5.0)
	var shown := smoothstep(0.9, 1.4, _time)
	_name.modulate.a = shown
	_name.size = Vector2(size.x, 0)
	_name.position = Vector2(0, middle.y + 84.0 + 14.0 * (1.0 - shown))
	_sub.modulate.a = smoothstep(1.25, 1.75, _time)
	_sub.size = Vector2(size.x, 0)
	_sub.position = Vector2(0, middle.y + 236.0)


func _draw_water() -> void:
	var s := size
	var lit := smoothstep(0.0, 0.8, _time)
	var top := DEEP.lerp(WATER_TOP, lit)
	var middle := DEEP.lerp(WATER_MIDDLE, lit)
	for part in [[0.0, 0.5, top, middle], [0.5, 1.0, middle, DEEP]]:
		var a: float = s.y * part[0]
		var b: float = s.y * part[1]
		_water.draw_polygon([Vector2(0, a), Vector2(s.x, a), Vector2(s.x, b), Vector2(0, b)], [part[2], part[2], part[3], part[3]])
	for i in 6:
		var x := s.x * (0.12 + 0.19 * i) + sin(_time * 0.5 + i * 1.7) * 26.0
		var half := 26.0 + 16.0 * (i % 3)
		var ray := Color(0.85, 1.0, 0.97, (0.07 + 0.025 * sin(_time * 0.9 + i * 2.1)) * lit)
		var none := Color(ray, 0.0)
		_water.draw_polygon([Vector2(x - half, 0), Vector2(x + half, 0), Vector2(x + half * 2.6 - 150, s.y * 0.85),
				Vector2(x - half * 2.6 - 150, s.y * 0.85)], [ray, ray, none, none])
	for i in 26:
		var r := 3.0 + fmod(i * 2.7, 7.0)
		var y := s.y + 40.0 - fmod(i * 157.0 + _time * (60.0 + r * 16.0), s.y + 80.0)
		var p := Vector2(fmod(i * 0.381966, 1.0) * s.x + sin(_time * 1.6 + i) * 9.0, y)
		_water.draw_circle(p, r, Color(0.85, 1, 0.98, 0.1 * lit))
		_water.draw_arc(p, r, 0.0, TAU, 20, Color(0.88, 1, 0.98, 0.4 * lit), 1.4, true)


func _input(event: InputEvent) -> void:
	if event.is_pressed() and not event.is_echo() and _time > 0.2 and (event is InputEventMouseButton
			or event is InputEventScreenTouch or event is InputEventKey):
		_leave()


func _leave() -> void:
	if _leaving:
		return
	_leaving = true
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, FADE)
	tw.tween_callback(func(): get_tree().change_scene_to_packed(ResourceLoader.load_threaded_get(NEXT)))
