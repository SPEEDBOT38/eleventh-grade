extends "res://scripts/fight/mobs/rival_twin_a.gd"
## The other twin. Identical (tinted by looks.gd). Teacher still can't tell.


func _init() -> void:
	super()
	id = "rival_twin_b"
	display_name = "TWIN B"
	intro_line = "Nahi, main A hoon!"
	win_line = "Hum dono ek hi toh hain!"
	taunt_lines = ["No, I'm A!", "Mujhe kaun pehchaanta hai?", "Peeche dekh!"]
