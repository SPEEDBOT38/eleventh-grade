extends "res://scripts/fight/mobs/mob_base.gd"
## Assembly-ground march minion. Marches in rhythm (LEFT-right-LEFT-right). ATTENTION! salute stun, MARCH STOMP.


func _init() -> void:
	id = "march_minion"
	display_name = "MARCHER"
	mob_hp = 2.7
	mob_dmg = 2.8
	is_mob = true
	color = Color("d0c090")
	max_hp = 250.0
	hp = max_hp
	walk_speed = 100.0
	body = Vector2(20, 50)
	ai_range = 30.0
	intro_line = "LEFT! RIGHT! LEFT!"
	win_line = "SAVDHAAN!"
	hurt_lines = ["LEFT-RIGHT-OW!", "OUT OF STEP!", "ABOUT TURN!"]


func mob_process(_d: float) -> void:
	var beat := int(floor(anim_t * 3.0)) % 2
	walk_speed = 140.0 if beat == 0 else 40.0


func choose_move(btn: String, dir: String, air: bool):
	if air:
		return mk("JUMP STOMP", 0.1, 0.1, 0.2, 30, Rect2(0, -26, 20, 26), Vector2(80, 80), 0.28, 1, {"anim": "air_kick", "guard": "high"})
	match btn:
		"light":
			return mk("PUNCH-PUNCH", 0.1, 0.05, 0.2, 28, Rect2(10, -48, 24, 14), Vector2(100, 0), 0.25, 1, {"frames": {"strike": "jab"}})
		"heavy":
			return mk("MARCH STOMP", 0.26, 0.08, 0.34, 40, Rect2(8, -22, 24, 20), Vector2(150, -40), 0.32, 1,
				{"anim": "kick", "frames": {"strike": "heavy"}, "on_start": func(): tele(),
				"on_active_start": func(): arena.fx.dust(position + Vector2(20 * facing, 0), 4, facing)})
		"special":
			return mk("ATTENTION!", 0.36, 0.1, 0.5, 14, Rect2(-4, -60, 70, 60), Vector2(30, 0), 0.3, 1,
				{"anim": "cast", "frames": {"strike": "sp1"}, "on_start": func(): tele(Color("ff5050")); say("ATTENTION!", 1.1, "shout"),
				"on_hit": func(t, _d):
					t.freeze(0.35)
					pop("SAVDHAAN!", Color("ffe080"))})
		"taunt":
			return taunt_move()
	return null


func ai_moves() -> Array:
	return [
		{"btn": "light", "dir": "n", "tag": "poke", "w": 2.0},
		{"btn": "heavy", "dir": "n", "tag": "heavy"},
		{"btn": "special", "dir": "n", "tag": "heavy", "min": 0, "max": 60, "cd": 6.0},
	]
