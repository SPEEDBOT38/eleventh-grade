extends "res://scripts/fight/hazards/obj_base.gd"
## SPORTS ROOM: grab the hockey stick, your next heavy hits +30% harder.

var armed = null
var _was_heavy := false


func _init() -> void:
	super()
	hz_name = "HOCKEY STICK"
	pos_x = 564.0
	prop = "hockey"
	prop_w = 28.0
	obj_name = "HOCKEY STICK"
	hint = "GRAB STICK"


func use(arena, f) -> void:
	armed = f
	_was_heavy = false
	arena.fx.word(f.position + Vector2(0, -90.0), "NEXT HEAVY +30%!", Color("ffd24a"), 24.0, {"life": 1.0})
	arena.fx.ring(f.position + Vector2(0, -30.0), Color("ffd24a"))
	Sfx.play("confirm")


func _update(_arena_, _d: float) -> void:
	if armed == null:
		return
	if not is_instance_valid(armed) or armed.state == "ko":
		armed = null
		return
	var heavy: bool = armed.state == "attack" and armed.move != null and str(armed.move.get("btn", "")) == "heavy"
	if heavy:
		armed.add_buff("hockey", 0.3, {"dmg": 1.3})
		_was_heavy = true
	elif _was_heavy:
		armed.buffs.erase("hockey")
		armed = null


func live() -> bool:
	return armed != null


func draw_obj() -> void:
	prop_img(prop, pos_x, prop_w)


func draw_used() -> void:
	# the stick follows its owner as a little badge until the heavy lands
	if armed != null and is_instance_valid(armed):
		var p: Vector2 = armed.position + Vector2(0, -armed.body.y - 26.0 + sin(t * 6.0) * 2.0)
		Ink.balloon(self, Rect2(p.x - 20, p.y - 12, 40, 18), p + Vector2(0, 10), Color("fff6d8"), "speech", 1.2)
		Ink.letter(self, p + Vector2(0, 1), "+30%", 10.0, Color("e0302a"), {"align": 1})
