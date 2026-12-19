extends RefCounted
## Keyboard/gamepad controller for team 0.

const ACTS := ["left", "right", "up", "down", "light", "heavy", "special", "tag", "assist", "super", "taunt"]


func get_input(_f, _arena) -> Dictionary:
	var h := {}
	var p := {}
	for a in ACTS:
		h[a] = Input.is_action_pressed(a)
		p[a] = Input.is_action_just_pressed(a)
	return {"held": h, "pressed": p}
