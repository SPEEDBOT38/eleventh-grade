extends "res://scripts/fight/hazards/hz_base.gd"
## Giant blackboard hands slam down from the top of the screen (telegraphed shadow + chalk outline).

var needs_full_view := true  ## arena caps camera zoom so edge hazards stay visible
var hands: Array = []
var next := 2.0
var interval := 2.6
const WARN := 0.95
const SLAM := 0.15
const HOLD := 0.5


func _init() -> void:
	hz_name = "BLACKBOARD SLAM"
	z_index = 6


func tick(arena, d: float) -> void:
	next -= d
	if next <= 0.0:
		next = interval * randf_range(0.8, 1.2)
		hands.append({"x": target_x(arena), "t": 0.0, "hit": false})
		if randf() < 0.3:
			hands.append({"x": randf_range(60, 580), "t": -0.25, "hit": false})
	for h in hands:
		h["t"] += d
		var tt: float = h["t"]
		if tt >= WARN and not h["hit"]:
			h["hit"] = true
			arena.shake_screen(9.0)
			arena.dust(Vector2(h["x"], arena.FLOOR_Y), 10)
			Sfx.play("hit3", -2.0)
			for f in targets(arena):
				if absf(f.position.x - h["x"]) < 30.0 + f.body.x / 2.0:
					strike(arena, f, 90.0, h["x"], Vector2(120, -330), 1.0, 3, 0.6)
	hands = hands.filter(func(h): return h["t"] < WARN + HOLD + 0.3)


const BOARD := Color("1f3a2c")
const CHALK := Color("f0f0e6")


## A giant blackboard-green hand, chalk-outlined, palm bottom at y. Fingers point down.
func _hand(x: float, y: float, a: float, wob: float) -> void:
	var fill := Color(BOARD.r, BOARD.g, BOARD.b, a)
	var chalk := Color(CHALK.r, CHALK.g, CHALK.b, a)
	Ink.capsule(self, Vector2(x, y - 70), Vector2(x, y - 230), 20.0, 24.0, fill, 2.0, chalk)  # forearm
	Ink.blob(self, Vector2(x, y - 32), 34.0, 32.0, fill, 2.0, 4, 0.04)
	for i in 4:
		var fx := x - 25.0 + i * 16.7
		var tip := Vector2(fx + (i - 1.5) * 2.0 + wob * (i - 1.5), y + 24.0 + (8.0 if i in [1, 2] else 0.0))
		Ink.capsule(self, Vector2(fx, y - 18), tip, 7.0, 5.5, fill, 2.0, chalk)
		Ink.dot(self, tip + Vector2(0, -3), 2.5, Color(1, 1, 0.95, a))
	Ink.capsule(self, Vector2(x - 28, y - 40), Vector2(x - 52, y - 14), 8.0, 6.0, fill, 2.0, chalk)  # thumb
	Ink.letter(self, Vector2(x, y - 26), "2+2=?", 14.0, chalk, {"align": 1, "rot": -0.1})
	Ink.halftone(self, Rect2(x - 30, y - 64, 60, 60), Color(0, 0, 0, 0.25 * a), 5.0, 0.35)


func _draw() -> void:
	for h in hands:
		var tt: float = h["t"]
		var x: float = h["x"]
		if tt < 0.0:
			continue
		if tt < WARN:
			var a := 0.2 + 0.3 * absf(sin(tt * 12.0))
			# chalk target on the floor + dashed drop line
			Ink.blob(self, Vector2(x, 318), 34.0, 6.0, Color(0, 0, 0, 0.4), 0.0, 1)
			Ink.ring(self, Vector2(x, 316), 22.0 + 8.0 * (tt / WARN), 1.5, Color(CHALK.r, CHALK.g, CHALK.b, 0.4 + a), 0.0)
			draw_line(Vector2(x - 20, 310), Vector2(x + 20, 322), Color(1, 0.3, 0.3, 0.6 + a), 2.0)
			draw_line(Vector2(x - 20, 322), Vector2(x + 20, 310), Color(1, 0.3, 0.3, 0.6 + a), 2.0)
			for y in range(0, 280, 18):
				draw_line(Vector2(x, y), Vector2(x, y + 9), Color(CHALK.r, CHALK.g, CHALK.b, a), 2.0)
			_hand(x, lerpf(-70.0, 40.0, tt / WARN), 0.55, sin(tt * 9.0) * 2.0)
		else:
			var k := clampf((tt - WARN) / SLAM, 0.0, 1.0)
			var y := lerpf(40.0, 300.0, k)
			if tt > WARN + HOLD:
				y = lerpf(300.0, 40.0, (tt - WARN - HOLD) / 0.3)
			_hand(x, y, 1.0, 0.0)
			if tt < WARN + HOLD:
				Ink.puff(self, Vector2(x - 40, 316), 16.0, k, Color("c8d4c4"))
				Ink.puff(self, Vector2(x + 40, 316), 16.0, k, Color("c8d4c4"))
				Ink.speed_lines(self, Vector2(x, 316), 36.0, 70.0, 8, Color(CHALK.r, CHALK.g, CHALK.b, 0.6), int(tt * 10.0), 2.0)
