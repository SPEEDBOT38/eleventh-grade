extends "res://scripts/fight/mobs/mob_base.gd"
## Nerd. Keeps his distance, throws paper planes in arcs. Panics when you get close.


func _init() -> void:
	id = "paper_plane"
	display_name = "NERD"
	mob_hp = 0.6
	mob_dmg = 1.0
	is_mob = true
	color = Color("90c8ff")
	max_hp = 280.0
	hp = max_hp
	walk_speed = 100.0
	body = Vector2(22, 50)
	ai_range = 190.0
	intro_line = "ACTUALLY, THIS IS AERODYNAMICS."
	win_line = "A+ FOR ME."
	hurt_lines = ["MY SPECTACLES!", "I'LL TELL SIR!", "NOT THE FACE!"]


func plane(off: Vector2, v: Vector2, g: float, dmg: float, sz := Vector2(22, 12), o := {}) -> void:
	var d := {"sprite": "paper_plane", "size": sz, "gravity": g, "tier": 1, "life": 2.4, "hitstun": 0.3, "kb": Vector2(110, -40)}
	d.merge(o, true)
	bolt(off, v, dmg, d)


func choose_move(btn: String, dir: String, air: bool):
	if air:
		return null
	match btn:
		"light":
			if dir == "d":
				return mk("PANIC SHOVE", 0.12, 0.06, 0.3, 26, Rect2(8, -48, 26, 16), Vector2(230, -40), 0.35, 1, {"frames": {"strike": "jab"}})
			return mk("PAPER PLANE", 0.2, 0.0, 0.34, 0, Rect2(), Vector2.ZERO, 0, 0,
				{"anim": "cast", "frames": {"strike": "jab"}, "on_active_start": func(): plane(Vector2(30, -43), Vector2(300, -15), 30.0, 24.0)})
		"heavy":
			return mk("BIG PLANE", 0.34, 0.0, 0.45, 0, Rect2(), Vector2.ZERO, 0, 0,
				{"anim": "cast", "frames": {"wind": "crouch", "strike": "heavy"}, "on_start": func(): tele(),
				"on_active_start": func(): plane(Vector2(34, -55), Vector2(250, -170), 330.0, 44.0, Vector2(40, 22), {"kb": Vector2(220, -90), "hitstun": 0.4, "tier": 2})})
		"special":
			return mk("PLANE SQUAD", 0.4, 0.0, 0.55, 0, Rect2(), Vector2.ZERO, 0, 0,
				{"anim": "cast", "callout": "PLANE SQUAD!", "frames": {"wind": "crouch", "strike": "sp1"},
				"on_active_start": func():
					for i in 3:
						plane(Vector2(37, -22), Vector2(270, -60 + i * 55), 60.0, 20.0, Vector2(20, 11))})
		"taunt":
			return taunt_move()
	return null


func ai_moves() -> Array:
	return [
		{"btn": "light", "dir": "n", "tag": "poke", "min": 60, "max": 320, "w": 2.0, "cd": 1.3},
		{"btn": "heavy", "dir": "n", "tag": "heavy", "min": 100, "max": 330, "cd": 3.5},
		{"btn": "special", "dir": "n", "tag": "heavy", "min": 110, "max": 330, "cd": 7.0},
		{"btn": "light", "dir": "d", "tag": "poke", "min": 0, "max": 40, "w": 3.0},
	]


var _panic_t := 0.0


func mob_process(d: float) -> void:
	_panic_t = maxf(0.0, _panic_t - d)


## Panics up close: backpedals; cornered, the default AI shoves him into action.
func ai_think(_ai, ar):
	if state not in ["idle", "walk", "run"]:
		return null
	var es: Array = ar.enemies_of(self)
	if es.is_empty():
		return null
	var dx: float = es[0].position.x - position.x
	if absf(dx) > 80.0 or (dx > 0.0 and position.x < 60.0) or (dx < 0.0 and position.x > 580.0):
		return null
	if _panic_t <= 0.0:
		_panic_t = 2.0
		say("EEK! SIR!", 1.0, "shout")
	return {"held": {"left" if dx > 0.0 else "right": true}, "pressed": {}}
