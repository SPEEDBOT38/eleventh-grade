extends "res://scripts/fight/mobs/rival_base.gd"
## TOPPER — "RANK 1". STUDY (slow, interruptible) stacks a damage buff; ANSWER KEY shield negates one hit (bait it with a
## jab); textbook / pencil-box zoning; POP QUIZ super. Counter: hit him while he studies, break the key with a cheap poke.

var shield_hits := 0
var shield_t := 0.0
var stacks := 0


func _init() -> void:
	id = "rival_topper"
	display_name = "TOPPER"
	color = Color("4a7ae0")
	max_hp = 880.0
	hp = max_hp
	rival_dmg = 1.2
	walk_speed = 110.0
	ai_range = 70.0
	art = {"shirt": Color("f4f4ff"), "pants": Color("2a3a6a"), "glasses": true, "blazer": Color("4a7ae0"), "hair_style": "side", "badge": Color("ffd24a")}
	taunt_lines = ["Rank 1. Always.", "Did you even revise?", "Tum fail, main topper."]
	intro_line = "Rank 1. Always. Tum kaun?"
	win_line = "Obviously. Main topper hoon."
	tag_line = "Revision complete."
	tag_name = "TOPPER ENTRY"
	throw_name = "ASSIGNMENT DUE"
	perk_text = "LV8: STUDY STACKS TO 4"
	N = {
		"jab": ["COMPASS POKE", Rect2(8, -40, 28, 12)],
		"heavy": ["TEXTBOOK SLAM", Rect2(4, -36, 30, 36)],
		"low": ["PENCIL SWEEP", Rect2(6, -22, 30, 14)],
		"launcher": ["GRADE UP", Rect2(0, -64, 28, 52)],
		"air_light": ["AIR POKE", Rect2(4, -50, 32, 18)],
		"air_heavy": ["TEXTBOOK DIVE", Rect2(0, -48, 26, 34)],
	}


func tick(d: float) -> void:
	shield_t = maxf(0.0, shield_t - d)
	if shield_t <= 0.0:
		shield_hits = 0
	if stacks > 0 and not has_buff("studied"):
		stacks = 0


func on_before_hit(_att, _mv: Dictionary) -> bool:
	if shield_hits > 0 and shield_t > 0.0:
		shield_hits -= 1
		arena.spark(position + Vector2(facing * 12.0, -30), 0, Color("fff8c0"))
		Sfx.play("block", -6.0)
		if shield_hits == 0:
			pop("KEY BROKEN", Color("ff8080"))
			arena.fx.word(position + Vector2(0, -60), "X", Color("ff6060"), 26)
		return false
	return true


func hud_text() -> String:
	var s := "RANK 1"
	if stacks > 0:
		s += " STUDY x%d" % stacks
	if shield_hits > 0:
		s += " KEY"
	return s


func _m_study() -> void:
	stacks = mini(stacks + 1, 4 if perk else 3)
	add_buff("studied", 10.0, {"dmg": 1.0 + 0.12 * stacks, "def": 1.0 - 0.04 * stacks})
	pop("REVISED x%d" % stacks, Color("a0c0ff"))
	fx_prop(position + Vector2(0, -70), "answer_stack", 18.0, 0.8, 20.0)


func _m_key() -> void:
	shield_hits = 1
	shield_t = 6.0
	pop("ANSWER KEY", Color("fff8c0"))


func _m_book() -> void:
	bolt(Vector2(16, -38), Vector2(320, -30), 55.0, {"size": Vector2(16, 16), "shape": "none", "life": 1.5, "gravity": 120.0, "tier": 2,
		"draw_fn": prop_fn("textbook", 17, 17, 14.0)})


func _m_pencils() -> void:
	for i in 3:
		bolt(Vector2(16, -40), Vector2(290 + i * 40, -90 + i * 55), 26.0, {"size": Vector2(14, 5), "shape": "none", "life": 1.6, "gravity": 420.0,
			"draw_fn": prop_fn("pencil", 5, 15, 0.0, PI / 2.0)})


func _m_quiz() -> void:
	arena.cam_punch(position + Vector2(0, -50), 1.4, 0.5)
	for e in arena.enemies_of(self):
		if e.state in ["bench", "leaving", "tag_in"]:
			continue
		if not e.is_boss:
			e.freeze(0.9)
		arena.add_fx({"life": 2.2, "pos": e.position, "draw": func(c, _ev, k):
			if not is_instance_valid(e):
				return
			var p: Vector2 = e.position + Vector2(0, -e.body.y - 22)
			var t := "Q: WHO IS RANK 1?"
			var w := Art.text_width(t, 8) + 10.0
			Ink.balloon(c, Rect2(p.x - w / 2.0, p.y - 9, w, 15), p + Vector2(0, 14), Color(1, 1, 0.94, 1.0 - maxf(0.0, k - 0.85) * 6.0), "speech", 1.2)
			Art.text(c, p + Vector2(0, 1), t, 8, Color("2a3a8a"), 1, 0)})
	set_meta("sheets", 0.0)


func _m_sheets(d: float) -> void:
	if move_t > 0.45:
		return
	set_meta("sheets", float(get_meta("sheets", 0.0)) + d)
	if float(get_meta("sheets")) >= 0.1:
		set_meta("sheets", 0.0)
		var e = enemy()
		if e == null:
			return
		var wp := Vector2(e.position.x + randf_range(-16.0, 16.0), arena.FLOOR_Y - 150.0)
		bolt(world_off(wp), Vector2(0, 200), 22.0, {"gravity": 500.0, "size": Vector2(16, 18), "shape": "none", "life": 1.2, "hitstun": 0.55, "kb": Vector2(0, 0), "team": team,
			"draw_fn": prop_fn("report_card", 14, 18, 9.0)})


func choose_move(btn: String, dir: String, air: bool):
	if btn != "special":
		return normals(btn, dir, air) if btn != "taunt" else taunt_move()
	if air or dir == "f":
		return mk("TEXTBOOK THROW", 0.22, 0.0, 0.35, 0, Rect2(), Vector2.ZERO, 0, 0, {"callout": "PAGE 42!", "frames": {"wind": "sp1_wind", "strike": "sp1"},
			"on_active_start": Callable(self, "_m_book")})
	match dir:
		"d":
			return mk("STUDY", 0.8, 0.0, 0.25, 0, Rect2(), Vector2.ZERO, 0, 0, {"callout": "RANK 1 ENERGY", "anim": "cast", "frames": {"wind": "sp1_wind", "strike": "sp2"},
				"on_active_start": Callable(self, "_m_study")})
		"b":
			return mk("PENCIL BOX", 0.24, 0.0, 0.35, 0, Rect2(), Vector2.ZERO, 0, 0, {"callout": "PENCIL BOX!", "frames": {"wind": "sp1_wind", "strike": "sp1"},
				"on_active_start": Callable(self, "_m_pencils")})
	return mk("ANSWER KEY", 0.2, 0.0, 0.3, 0, Rect2(), Vector2.ZERO, 0, 0, {"callout": "ANSWER KEY!", "anim": "cast", "frames": {"wind": "sp2", "strike": "sp2"},
		"on_active_start": Callable(self, "_m_key")})


func super_move():
	return mk("POP QUIZ", 0.6, 0.12, 0.5, 150, Rect2(0, -72, 96, 72), Vector2(160, -240), 0.8, 3,
		{"knockdown": true, "anim": "swing", "frames": {"wind": "super_wind", "strike": "super"}, "tagline": "Surprise test! Sab pen nikalo!",
		"on_start": Callable(self, "_m_quiz"), "on_update": Callable(self, "_m_sheets")})


func assist(_dir: String):
	return mk("ANSWER SHEET", 0.2, 0.0, 0.35, 0, Rect2(), Vector2.ZERO, 0, 0, {"frames": {"wind": "sp1_wind", "strike": "sp1"}, "on_active_start": func():
		bolt(Vector2(16, -40), Vector2(330, 0), 60.0, {"size": Vector2(14, 16), "shape": "none", "life": 1.3, "draw_fn": prop_fn("report_card", 14, 18, 12.0)})})


func draw_extra() -> void:
	super.draw_extra()
	var tex := Sprites.image("res://assets/props/textbook.png")
	if tex != null:
		for i in stacks:
			var a := anim_t * 2.5 + i * TAU / maxf(1.0, stacks)
			draw_texture_rect(tex, Rect2(cos(a) * 22.0 - 5, -34.0 + sin(a) * 7.0 - 5, 10, 10), false)
	if shield_hits > 0:
		var pulse := 0.55 + 0.2 * sin(anim_t * 8.0)
		Ink.blob(self, Vector2(0, -28), 30.0, 36.0, Color(1, 1, 0.8, pulse * 0.25), 1.5, int(anim_t * 6.0), 0.04)
		var st := Sprites.image("res://assets/props/answer_stack.png")
		if st != null:
			draw_texture_rect(st, Rect2(facing * 22.0 - 7, -52, 14, 16), false, Color(1, 1, 1, 0.9))


func ai_think(_ai, _a):
	var e = enemy()
	if e == null or state not in ["idle", "walk"] or randf() > 0.02:
		return null
	var far := absf(e.position.x - position.x) > 150.0
	if far and stacks < 3 and arena.phase == "fight":
		return {"held": {"down": true}, "pressed": {"special": true}}
	if absf(e.position.x - position.x) < 130.0 and shield_hits == 0 and randf() < 0.5:
		return {"held": {}, "pressed": {"special": true}}
	return null


func ai_moves() -> Array:
	return [
		{"btn": "light", "dir": "n", "tag": "poke"},
		{"btn": "light", "dir": "d", "tag": "low"},
		{"btn": "heavy", "dir": "n", "tag": "heavy"},
		{"btn": "heavy", "dir": "u", "tag": ["launcher", "antiair"]},
		{"btn": "light", "dir": "n", "air": true, "tag": "poke"},
		{"btn": "heavy", "dir": "n", "air": true, "tag": "heavy"},
		{"btn": "special", "dir": "f", "min": 90.0, "max": 380.0, "w": 1.3, "tag": "zone"},
		{"btn": "special", "dir": "b", "min": 70.0, "max": 300.0, "w": 0.8, "tag": "zone"},
	]
