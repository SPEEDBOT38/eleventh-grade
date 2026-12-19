extends "res://scripts/fight/hazards/hz_base.gd"
const Rig = preload("res://scripts/art/rig.gd")
## "Bhai log": two superstar cameos stroll in mid-fight and deliver an escalating slap to everyone on the field.

var at := -1.0
var step := "wait"
var st := 0.0
var rnd := 0
var xs := [-40.0, 680.0]
var tx := [200.0, 440.0]
var swing := 0.0
const DMG := [15.0, 30.0, 55.0]
const LINES := [
	["BHAI 1: ARE YAAR, BAS KARO!", "BHAI 2: SCHOOL HAI YA AKHADA?"],
	["BHAI 2: PHIR SE?! SLAP!", "BHAI 1: SAMAJH NAHI AATA?!"],
	["BOTH: ENOUGH! DOUBLE SLAP!", "BHAI 1 & 2: HOMEWORK KIYA?!"],
]


func _init() -> void:
	victims = -1
	hz_name = "BHAI SLAP"
	z_index = 40


func tick(arena, d: float) -> void:
	if at < 0.0:
		at = float(Game.cli.get("hzat", randf_range(12.0, 22.0)))
	st += d
	swing = maxf(0.0, swing - d * 3.0)
	match step:
		"wait":
			if t >= at:
				step = "walk"
				arena.callout("BHAI LOG HAS ENTERED!", Color("ffd24a"), 1.4)
				Sfx.play("select")
		"walk":
			for i in 2:
				xs[i] = move_toward(xs[i], tx[i], 170.0 * d)
			if absf(xs[0] - tx[0]) < 2.0 and absf(xs[1] - tx[1]) < 2.0:
				step = "wind"
				st = 0.0
				arena.callout(LINES[rnd][0], Color("ffd24a"), 1.1)
		"wind":
			if st > 1.0:
				arena.callout(LINES[rnd][1], Color("ffa040"), 0.9)
				swing = 1.0
				arena.shake_screen(8.0 + rnd * 2.0)
				arena.screen_flash(0.4 + rnd * 0.15, Color.WHITE)
				Sfx.play("hit3", -2.0)
				for f in targets(arena):
					strike(arena, f, DMG[rnd], f.position.x + (1.0 if f.position.x < 320.0 else -1.0), Vector2(200 + rnd * 80, -150 - rnd * 60), 0.1, 2, 0.4)
					arena.stamp("SLAP!", f.position + Vector2(0, -60), Color("ffd24a"), 0.8, 10 + rnd * 3)
				step = "rest"
				st = 0.0
		"rest":
			if st > 0.9:
				rnd += 1
				if rnd >= 3:
					step = "leave"
					arena.callout("BHAI LOG: BEHAVE!", Color("ffd24a"), 1.0)
				else:
					step = "wind"
					st = 0.0
					arena.callout(LINES[rnd][0], Color("ffd24a"), 1.0)
		"leave":
			xs[0] -= 200.0 * d
			xs[1] += 200.0 * d
			if xs[0] < -60.0:
				queue_free()


var _rigs: Array = []
const FRAMES := ["staff_guard", "parent_m_point"]


func _draw() -> void:
	if step == "wait":
		return
	if _rigs.is_empty():
		for f in FRAMES:
			_rigs.append(Rig.new({"id": "npc", "frame": f, "tint": Color.WHITE, "scale": 1.2}))
	for i in 2:
		var face := 1 if i == 0 else -1
		if step == "leave":
			face = -face
		var r = _rigs[i]
		r.pose("walk" if step in ["walk", "leave"] else "idle", t + i * 0.3)
		r.tick(get_process_delta_time())
		var lean := 0.0
		r.draw(self, Vector2(xs[i], 320), face, 1.8, {"rot": face * (0.12 * sin(swing * PI) if swing > 0.0 else 0.0)})
		# sunglasses-level swagger: a gold name tag in an inked balloon
		Ink.balloon(self, Rect2(xs[i] - 24, 184, 48, 14), Vector2(xs[i], 212), Color("ffe9a0"))
		Ink.letter(self, Vector2(xs[i], 194), "BHAI %d" % (i + 1), 9.0, Color("3a2a10"), {"align": 1})
	if swing > 0.0:
		var c := Vector2((xs[0] + xs[1]) * 0.5, 280)
		Ink.ring(self, c, 20.0 + (1.0 - swing) * 300.0, 4.0, Color(1, 1, 1, swing), 1.5)
		Ink.speed_lines(self, c, 30.0, 140.0, 12, Color(1, 1, 1, swing * 0.8), int(t * 10.0), 2.0)
		Ink.letter(self, c + Vector2(0, -60), "THAPPAD!", 34.0 + 6.0 * (1.0 - swing), Color("ffd24a"), {"align": 1, "outline": 3.0, "rot": -0.1})
