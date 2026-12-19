extends "res://scripts/fight/fighter.gd"
## Training dummy: straw dummy sprites (assets/chars/dummy; target is painted on the shirt), name tag. Stands still (no attacks) unless spec {"aggro": true}.
var aggro := false


func _init() -> void:
	id = "dummy"
	display_name = "DUMMY"
	color = Color("888888")
	look_id = "dummy"
	art = {"dummy": true}


func get_rig() -> Rig:  # typed: the release runtime cannot infer through an untyped override
	if rig == null:
		rig = Rig.new({"id": "dummy", "tint": Color.WHITE, "scale": 1.0})  # no walk/attack frames: Sprites.resolve falls back to idle
	return rig


## Inert: never presses a button (recovery/wakeup is automatic in the engine).
func ai_think(_ai, _ar):
	return null if aggro else {"held": {}, "pressed": {}}


func draw_extra() -> void:
	if state in ["bench", "ko"]:
		return
	var top: float = (rig_anchors.get("top", Vector2(0, -80)) as Vector2).y
	Art.text(self, Vector2(0, top - 6.0), display_name, 8, Color("ffd24a"), 1, 2)
