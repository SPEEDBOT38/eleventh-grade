extends "res://scripts/fight/hazards/hz_base.gd"
const Rig = preload("res://scripts/art/rig.gd")
## "Jadoo ki jhappi": MUNNA walks in once per fight, hugs team 0 (heal 25%) and the boss freezes for 3s.

var at := -1.0  ## seconds into the fight; -1 = random 10..25
var step := "wait"
var x := -40.0
var tx := 320.0
var side := -1
var st := 0.0


func _init() -> void:
	hz_name = "JHAPPI"
	z_index = 40


func heart(c: CanvasItem, p: Vector2, s: float, col: Color) -> void:
	Ink.dot(c, p + Vector2(-s * 0.5, 0), s * 0.55, col)
	Ink.dot(c, p + Vector2(s * 0.5, 0), s * 0.55, col)
	c.draw_colored_polygon(PackedVector2Array([p + Vector2(-s * 1.02, s * 0.2), p + Vector2(s * 1.02, s * 0.2), p + Vector2(0, s * 1.3)]), col)


func tick(arena, d: float) -> void:
	if at < 0.0:
		at = float(Game.cli.get("hzat", randf_range(10.0, 25.0)))
	st += d
	match step:
		"wait":
			if t >= at:
				var a0 = arena.teams[0].active
				tx = clampf(a0[0].position.x if not a0.is_empty() else 320.0, 60.0, 580.0)
				side = -1 if tx > 320.0 else 1
				x = -30.0 if side == 1 else 670.0
				step = "walk"
				arena.callout("MUNNA IS HERE!", Color("40a0ff"), 1.2)
		"walk":
			x = move_toward(x, tx - side * 26.0, 150.0 * d)
			if absf(x - (tx - side * 26.0)) < 2.0:
				step = "hug"
				st = 0.0
				arena.callout("JADOO KI JHAPPI!", Color("ff80b0"), 1.6)
				Sfx.play("confirm")
				arena.screen_flash(0.35, Color("ffb0d0"))
				for m in arena.teams[0].members:
					if m.hp > 0.0:
						m.heal(m.max_hp * 0.25)
				for f in arena.field():
					if f.team == 1 and f.state not in ["bench", "ko"]:
						f.freeze(3.0)
				for i in 8:
					var hp0 := Vector2(tx + randf_range(-30, 30), 280.0)
					arena.add_fx({"life": 1.4, "pos": hp0, "draw": func(c, fx, k): heart(c, hp0 + Vector2(sin(k * 9.0 + hp0.x) * 8.0, -70.0 * k - 20.0 * float(i % 3)), 5.0, Color(1, 0.4, 0.6, 1.0 - k))})
		"hug":
			if st > 1.6:
				step = "leave"
		"leave":
			x -= side * 160.0 * d
			if x < -60.0 or x > 700.0:
				step = "gone"
				queue_free()


var _rig = null


func _draw() -> void:
	if step in ["wait", "gone"]:
		return
	if _rig == null:
		_rig = Rig.new({"id": "npc", "frame": "staff_vendor", "tint": Color.WHITE, "scale": 1.15})
	var facing := -side if step == "leave" else side
	_rig.pose("walk" if step in ["walk", "leave"] else "idle", t)
	_rig.tick(get_process_delta_time())
	_rig.draw(self, Vector2(x, 320), facing, 1.8)
	if step == "hug":
		# a warm glow + hearts around the hug
		for i in 3:
			Ink.dot(self, Vector2(x + side * 24.0, 270.0), 40.0 - i * 10.0, Color(1.0, 0.5, 0.7, 0.10 + 0.05 * i))
		heart(self, Vector2(x + side * 24.0, 232.0 - sin(st * 8.0) * 3.0), 8.0, Color("ff4080"))
	Ink.balloon(self, Rect2(x - 34, 196, 68, 15), Vector2(x, 226), Color("e8f4ff"))
	Ink.letter(self, Vector2(x, 207), "MUNNA", 9.0, Color("2060c0"), {"align": 1})
