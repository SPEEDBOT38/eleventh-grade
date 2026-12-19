extends "res://scripts/fight/mobs/mob_base.gd"
## 6th grader. Tiny, fast, annoying ankle-biter. SCOOT slides on his backpack. Flees at low HP.
var _flee_t := 0.0
var _flee_cd := 0.0


func _init() -> void:
	id = "junior"
	display_name = "JUNIOR"
	mob_hp = 3.0
	mob_dmg = 2.3
	is_mob = true
	color = Color("7ac0e0")
	max_hp = 260.0
	hp = max_hp
	walk_speed = 185.0
	body = Vector2(16, 34)
	ai_range = 24.0
	intro_line = "SIR BULAAON?"
	win_line = "MUMMY KO BATAUNGA!"
	hurt_lines = ["MUMMYYY!", "SIR! HE HIT ME!", "OWWW!", "CHEATING!"]


func choose_move(btn: String, dir: String, air: bool):
	if air:
		return mk("FLYING POKE", 0.08, 0.1, 0.15, 22, Rect2(4, -32, 20, 16), Vector2(80, 30), 0.25, 1, {"anim": "air_kick", "guard": "high"})
	match btn:
		"light":
			if dir == "d":
				return mk("ANKLE BITE", 0.12, 0.06, 0.22, 24, Rect2(6, -16, 17, 12), Vector2(50, 0), 0.25, 1,
					{"guard": "low", "anim": "kick_low", "pose": "low", "frames": {"strike": "low"}})
			return mk("POKE", 0.09, 0.05, 0.2, 22, Rect2(8, -33, 18, 14), Vector2(70, 0), 0.22, 1, {"frames": {"strike": "jab"}})
		"heavy":
			return mk("PINCH", 0.22, 0.08, 0.3, 42, Rect2(8, -32, 20, 16), Vector2(150, -70), 0.35, 1,
				{"frames": {"strike": "heavy"}, "on_start": func(): tele()})
		"special":
			return mk("SCOOT", 0.2, 0.24, 0.36, 30, Rect2(0, -24, 26, 20), Vector2(110, -30), 0.3, 1,
				{"guard": "low", "anim": "cast", "pose": "low", "frames": {"strike": "sp1"}, "lunge": Vector2(360, 0), "on_start": func(): tele(); say("SCOOT!", 0.8, "shout"),
				"on_update": func(d): _damp(d * 0.5); if move_t > 0.2 and randf() < 0.4: arena.fx.dust(position + Vector2(-8 * facing, 0), 1, facing)})
		"taunt":
			return taunt_move()
	return null


func ai_moves() -> Array:
	return [
		{"btn": "light", "dir": "n", "tag": "poke", "w": 2.0},
		{"btn": "light", "dir": "d", "tag": ["poke", "low"]},
		{"btn": "heavy", "dir": "n", "tag": "heavy"},
		{"btn": "special", "dir": "n", "tag": "heavy", "min": 40, "max": 140, "cd": 4.0},
	]


func mob_process(d: float) -> void:
	_flee_t = maxf(0.0, _flee_t - d)
	_flee_cd = maxf(0.0, _flee_cd - d)


## Low HP: run away for a few seconds, then come back annoying again.
func ai_think(_ai, ar):
	if hp > max_hp * 0.25 or state not in ["idle", "walk", "run"]:
		return null
	if _flee_t <= 0.0 and _flee_cd <= 0.0:
		_flee_t = 2.2
		_flee_cd = 4.5
		say("MUMMYYY!", 1.4, "shout")
	if _flee_t <= 0.0:
		return null
	var es: Array = ar.enemies_of(self)
	if es.is_empty():
		return null
	var dx: float = es[0].position.x - position.x
	if (dx > 0.0 and position.x < 70.0) or (dx < 0.0 and position.x > 570.0):
		return null  # cornered: fight
	return {"held": {"left" if dx > 0.0 else "right": true}, "pressed": {}}
