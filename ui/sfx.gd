class_name Sfx
extends Node
## Kısa efektler. Sfx.play("ad") her yerden çağrılır.
static var on := true
static var inst: Sfx
var players := {}

func _ready() -> void:
	inst = self
	for n in ["tie", "tick", "pour", "fill", "no", "bake", "win"]:
		var p := AudioStreamPlayer.new()
		p.stream = load("res://sfx/%s.wav" % n)
		p.volume_db = -14.0 if n == "tick" else -6.0
		add_child(p)
		players[n] = p

static func play(n: String) -> void:
	if on and inst:
		inst.players[n].play()
