class_name Sfx
extends Node
## Müzik ve efektler. Sfx.play("ad") ve Sfx.music("menu") her yerden çağrılır.
static var inst: Sfx
var players := {}
var tracks := {}
var current := ""
var tw: Tween


func _ready() -> void:
	inst = self
	for b in ["Muzik", "Efekt"]:
		if AudioServer.get_bus_index(b) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, b)
	for n in ["tie", "tick", "pour", "fill", "no", "mill", "bake", "win", "star", "click"]:
		var p := AudioStreamPlayer.new()
		p.stream = load("res://sfx/%s.wav" % n)
		p.bus = "Efekt"
		p.volume_db = {"tick": -12.0, "click": -8.0, "mill": -4.0}.get(n, -5.0)
		add_child(p)
		players[n] = p
	for n in ["menu", "game", "sea"]:
		var p := AudioStreamPlayer.new()
		var s: AudioStreamOggVorbis = load("res://music/%s.ogg" % n)
		s.loop = true
		p.stream = s
		p.bus = "Muzik"
		p.volume_db = -60.0
		add_child(p)
		tracks[n] = p
	tracks.sea.volume_db = -20.0
	tracks.sea.play()
	volumes()


static func volumes() -> void:
	for v in [["Muzik", Settings.music], ["Efekt", Settings.sound]]:
		var b := AudioServer.get_bus_index(v[0])
		AudioServer.set_bus_volume_db(b, linear_to_db(maxf(v[1], 0.001)))
		AudioServer.set_bus_mute(b, v[1] <= 0.0)


static func play(n: String) -> void:
	if inst:
		inst.players[n].play()


static func music(n: String) -> void:
	if inst and inst.current != n:
		inst._fade(n)


func _fade(n: String) -> void:
	current = n
	if tw:
		tw.kill()
	tw = create_tween().set_parallel()
	for t in ["menu", "game"]:
		var p: AudioStreamPlayer = tracks[t]
		if t == n:
			if not p.playing:
				p.play()
			tw.tween_property(p, "volume_db", -8.0, 1.2)
		else:
			tw.tween_property(p, "volume_db", -60.0, 1.2)
			tw.tween_callback(p.stop).set_delay(1.2)
