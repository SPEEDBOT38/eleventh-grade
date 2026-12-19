extends "res://scripts/fight/fighter.gd"
## DEV — THE DUSTER. Execution character: long reach, slow recovery, big rewards for spacing. A lazy senior-dev voice talks in
## comic balloons. Bankai "DETENTION" (Game.flag("bankai") or --bankai): 10s, +50% reach, hits drain 25 enemy meter and leave
## eraser smudges, every move carries cuts_immortal, ends with BOARD WIPE. Without bankai the super is a lesser BOARD WIPE.
## Hitboxes are authored at scale 1 and matched to the sprite hands (hand units * draw_scale 1.2). --hitboxes draws them.

const Ink = preload("res://scripts/art/ink.gd")
const GOLD := Color("d9b44a")
const CHALK := Color("f4f1e6")
const LINES := {
	"miss": ["swing earlier, you've seen the punch.", "you swung at air. air won.", "bro. the enemy is THERE. left. no, your left."],
	"hit": ["finally. took you long enough.", "see? chalk beats thumbs.", "I did all the work there. just saying."],
	"block": ["blocking. cute. I'll wait.", "that's a wall. I've erased walls.", "fine. I'll hit the other thing."],
	"hurt": ["ow. that was my felt.", "you're gonna get us detention.", "block. it's the button that's not attack."],
	"combo": ["five hits. I'm tired just watching.", "marks deducted. all of them.", "that's a combo. write that down."],
	"ko": ["that was MY kill, boy.", "erased. clean. like homework.", "I've erased better combos off a blackboard."],
	"idle": ["...are we fighting or napping?", "I was a teacher's once. he lost too.", "wake me when something dies."],
	"low": ["I'm at low battery. like my phone.", "this is why I don't do cardio.", "okay okay. now I'm paying attention."],
	"super": ["...fine. let's grade them.", "class dismissed. permanently.", "I was saving this for exams."],
	"taunt": ["come. sit. I'll explain the syllabus.", "I have a pension plan older than you."],
	"intro": ["this is gonna be a short period.", "who's next on the attendance sheet?"],
	"win": ["detention's over. you stay.", "told you. chalk beats thumbs."],
}

## Bankai form: the same rig, but every pose/attack frame is swapped for its bk_* twin when one exists.
class BkRig extends "res://scripts/art/rig.gd":
	var bk := false

	func _bk() -> void:
		if bk and not _fname.begins_with("bk_") and Sprites.has_frame(_id, "bk_" + _fname):
			_fname = "bk_" + _fname

	func draw(c: CanvasItem, origin: Vector2, facing: int, scale := 1.0, opts := {}) -> Dictionary:
		_bk()
		return super.draw(c, origin, facing, scale, opts)

	func draw_silhouette(c: CanvasItem, origin: Vector2, facing: int, scale: float, col: Color) -> void:
		_bk()
		super.draw_silhouette(c, origin, facing, scale, col)


var bankai_t := 0.0
var wipe_pending := 0.0
var say_text := ""
var say_t := 0.0
var say_cd := 1.0
var idle_t := 0.0
var tracked = null
var cloak_t := 0.0
var said_phase := ""
var perk_told := false
var perk := false


func _init() -> void:
	id = "duster"
	display_name = "DEV"
	color = Color("d9b44a")
	max_hp = 1000.0
	hp = max_hp
	walk_speed = 125.0
	ai_range = 70.0
	art = {"shirt": Color("a8a7b0"), "pants": Color("45434f"), "hair_style": "spiky", "hair": Color("3a3a44"), "fist": Color("d9b44a")}


func get_rig() -> Rig:  # typed: the release runtime cannot infer through an untyped override
	if rig == null:
		rig = BkRig.new(look_id if look_id != "" else id)
	return rig


func setup_arena(a) -> void:
	a.fighter_ko.connect(func(f):
		if is_instance_valid(f) and f.team != team and state != "ko":
			say("ko", true))
	perk = Game.has_method("char_level") and Game.char_level("duster") >= 8
	if Game.cli.has("bankaiform"):
		bankai_t = 99.0  # dev: screenshot the bankai form directly


# ---------------------------------------------------------------- voice
func say(kind: String, force := false) -> void:
	if say_cd > 0.0 and not force:
		return
	say_text = LINES[kind].pick_random()
	say_t = 2.6
	say_cd = 3.0
	idle_t = 0.0
	Sfx.play("talk", -10.0)


func on_hit_landed(def, _dmg: float, _mv: Dictionary) -> void:
	chalk_puff(def.position + Vector2(facing * 8.0, -44.0 * unit))
	if arena.teams[def.team].combo >= 5 and randf() < 0.5:
		say("combo")
	elif randf() < 0.35:
		say("hit")
	if bankai_t > 0.0:
		arena.add_meter(def.team, -25.0)
		arena.fx.text_tag(def.position + Vector2(0, -80), "-25 METER", Color("ff6090"))
		eraser_mark(Vector2(def.position.x, arena.FLOOR_Y))


func on_blocked(_def, _mv: Dictionary) -> void:
	if randf() < 0.5:
		say("block")


func on_hit_taken(_att, _dmg: float, _mv: Dictionary) -> void:
	if hp < max_hp * 0.25 and randf() < 0.6:
		say("low")
	elif randf() < 0.4:
		say("hurt")


# ---------------------------------------------------------------- fx helpers
## Chalk-dust poof from the fx_chalk sheet (animated on twos).
func chalk_puff(pos: Vector2, size := 40.0) -> void:
	if arena == null:
		return
	arena.add_fx({"life": 0.42, "pos": pos, "draw": func(c, e, k):
		var i := mini(7, int(k * 8.0) / 2 * 2)
		var tex: Texture2D = Sprites.image("res://assets/fx/chalk_%d.png" % (i + 1))
		if tex == null:
			return
		var ts := tex.get_size()
		var s: float = size * (0.8 + 0.4 * k)
		c.draw_texture_rect(tex, Rect2(e["pos"] - Vector2(s, s * ts.y / ts.x) * 0.5, Vector2(s, s * ts.y / ts.x)), false, Color(1, 1, 1, 1.0 - k * 0.5))})


## Big white chalk crescent (prop art) flashed in front of a swing; convex side faces the blow.
func chalk_slash_fx(pos: Vector2, rot: float, k_scale: float, fc: int) -> void:
	arena.add_fx({"life": 0.3, "pos": pos, "draw": func(c, e, k):
		var tex: Texture2D = Sprites.image("res://assets/props/chalk_slash.png")
		if tex == null:
			return
		var ts := tex.get_size()
		c.draw_set_transform(e["pos"], rot * fc, Vector2(-fc * k_scale * (0.8 + 0.4 * minf(1.0, k * 3.0)), k_scale))
		c.draw_texture(tex, -ts * 0.5, Color(1, 1, 1, 1.0 - k * k))
		c.draw_set_transform_matrix(Transform2D.IDENTITY)})


## Dusty grey eraser smear left on the floor.
func eraser_mark(pos: Vector2) -> void:
	var seed := randf() * 10.0
	arena.add_fx({"life": 1.6, "pos": pos, "draw": func(c, e, k):
		var a: float = 0.75 * (1.0 - k)
		var p: Vector2 = e["pos"]
		for i in 3:
			var y := p.y - 2.0 + i * 3.0
			var x0 := p.x - 26.0 + sin(seed + i) * 6.0
			Ink.stroke(c, [Vector2(x0, y), Vector2(x0 + 52.0, y - 1.0)], 1.0, 5.0 - i, Color(0.78, 0.78, 0.84, a))
		Ink.puff(c, p + Vector2(0, -6), 9.0, k, Color(0.8, 0.8, 0.86, a))})


## dev: --force=btn:dir[:air] (or super / throw) makes this fighter spam that move when it is free (screenshots).
func _force() -> void:
	var spec := str(Game.cli.get("force", ""))
	if move != null and Game.cli.has("shotat") and move_t >= float(Game.cli["shotat"]) and not has_meta("shot_done"):
		set_meta("shot_done", true)  # --shotat=SECS_INTO_MOVE: screenshot mid-move (windowed runs are ~1 fps under load)
		await get_tree().process_frame
		await get_tree().process_frame
		Game._shot()
		get_tree().quit()
	if spec == "" or move != null or state not in ["idle", "walk", "crouch", "jump"] or arena.phase != "fight":
		return
	var p := spec.split(":")
	var mv = null
	if p[0] == "super":
		mv = super_move()
		if mv != null:
			mv["super"] = true
	elif p[0] == "throw":
		mv = throw_move(false)
	else:
		mv = choose_move(p[0], p[1] if p.size() > 1 else "n", p.size() > 2)
	if mv != null:
		start_move(mv)


# ---------------------------------------------------------------- per-frame
func char_process(d: float) -> void:
	_force()
	say_t = maxf(0.0, say_t - d)
	say_cd = maxf(0.0, say_cd - d)
	idle_t += d
	if perk and not perk_told:
		perk_told = true
		arena.callout("PERK: CHALK PIERCES, SMUDGE DRAINS 75", GOLD, 1.4)
	if arena.phase != said_phase:
		said_phase = arena.phase
		if said_phase == "intro":
			say("intro", true)
		elif said_phase == "end" and arena.winner == team:
			say("win", true)
	if idle_t > 7.0 and state in ["idle", "walk"]:
		say("idle")
	# a damaging move ended without connecting = whiff; any new move = chalk puff on the swing
	if move != tracked:
		if tracked != null and float(tracked.get("dmg", 0)) > 0.0 and not tracked.get("_connected", false) and state != "hitstun":
			say("miss")
		if move != null and state == "attack" and str(move.get("name", "")) != "TAUNT":
			chalk_puff(anchor_world("hand_f"), 34.0)
		tracked = move
	(get_rig() as BkRig).bk = bankai_t > 0.0
	if bankai_t > 0.0:
		bankai_t -= d
		arena.darken = maxf(arena.darken, 0.4)
		cloak_t -= d
		if cloak_t <= 0.0:
			cloak_t = 0.05
			var ch := anchor_world("chest")
			var hp_ := anchor_world("hip")
			var fc := facing
			var tm := anim_t
			arena.fx_back.ghost(func(c, _cl, k): _cloak(c, ch, hp_, fc, tm, 0.92 * (1.0 - k)), 0.16, Color.BLACK)
		if bankai_t <= 0.0:
			arena.callout("DETENTION OVER", color, 0.9)
			wipe_pending = 4.0
	if wipe_pending > 0.0:
		wipe_pending -= d
		if state in ["idle", "walk", "crouch"] and move == null:
			wipe_pending = 0.0
			var mv := _board_wipe(true)
			start_move(mv)


## Flowing black cloak + ink wisps, world space (drawn on the layer behind the fighters).
func _cloak(c: CanvasItem, ch: Vector2, hp_: Vector2, fc: int, tm: float, a: float) -> void:
	var back := Vector2(-fc, 0.0)
	var dark := Color(0.05, 0.03, 0.09, a)
	var pts := PackedVector2Array([ch + Vector2(0, -12), ch + Vector2(-fc * 10.0, -4.0)])
	for i in 5:
		var t := i / 4.0
		pts.append(ch + back * (22.0 + t * 58.0 + sin(tm * 7.0 + i) * 7.0) + Vector2(0, 8.0 + t * 46.0 + cos(tm * 6.0 + i * 1.3) * 6.0))
	pts.append(hp_ + back * 8.0 + Vector2(0, 52.0))
	pts.append(hp_ + Vector2(fc * 6.0, 18.0))
	for i in range(1, pts.size() - 1):  # triangle fan: always valid, unlike one concave polygon
		var tri := PackedVector2Array([pts[0], pts[i], pts[i + 1]])
		if absf((tri[1] - tri[0]).cross(tri[2] - tri[0])) > 1.0:
			c.draw_colored_polygon(tri, dark)
	for i in 4:
		var y := -6.0 + i * 14.0
		var tip := ch + back * (50.0 + i * 12.0 + sin(tm * 9.0 + i * 2.0) * 10.0) + Vector2(0, y + 10.0 + cos(tm * 8.0 + i) * 8.0)
		Ink.stroke(c, [ch + Vector2(0, y), ch.lerp(tip, 0.5) + Vector2(0, -6), tip], 5.0, 0.6, Color(0.08, 0.05, 0.14, a * 0.9))


func hud_text() -> String:
	if bankai_t > 0.0:
		return "BANKAI: DETENTION  %.1f" % bankai_t
	return "BANKAI READY" if (Game.flag("bankai") or Game.cli.has("bankai")) else ""


# ---------------------------------------------------------------- moves
func _bank(mv: Dictionary) -> Dictionary:
	if bankai_t > 0.0:
		var hb: Rect2 = mv.get("hitbox", Rect2())
		if hb.size != Vector2.ZERO:
			hb.size.x *= 1.5
			hb.position.x *= 1.5
			hb.size.y *= 1.1
			hb.position.y -= hb.size.y * 0.05
			mv["hitbox"] = hb
		mv["cuts_immortal"] = true
	return mv


func _damp(d: float) -> void:
	vel.x = move_toward(vel.x, 0.0, 800.0 * d)


func choose_move(btn: String, dir: String, air: bool):
	var mv = _choose(btn, dir, air)
	if mv != null:
		_bank(mv)
	return mv


func _choose(btn: String, dir: String, air: bool):
	match btn:
		"light":
			if air:
				return mk("AIR DUST", 0.07, 0.08, 0.14, 38, Rect2(4, -66, 30, 26), Vector2(90, 40), 0.3, 1)
			if dir == "d":
				return mk("LOW WIPE", 0.08, 0.05, 0.17, 34, Rect2(6, -28, 38, 18), Vector2(80, 0), 0.26, 1,
					{"pose": "low", "guard": "low", "anim": "kick_low"})
			var back := light_chain % 2 == 1
			return mk("BACKHAND" if back else "DUSTER BONK", 0.08, 0.05, 0.16, 36 if back else 32, Rect2(10, -58, 32, 17), Vector2(90, 0), 0.28, 1,
				{"frames": {"wind": "", "strike": "jab2" if back else "jab"}})
		"heavy":
			if air:
				return mk("SWORD DIVE", 0.14, 0.12, 0.22, 85, Rect2(-4, -34, 48, 40), Vector2(120, 220), 0.4, 2, {"guard": "high"})
			if dir == "u":
				return mk("BROOM RISE", 0.17, 0.08, 0.34, 75, Rect2(6, -98, 38, 76), Vector2(40, -430), 0.6, 2,
					{"launch": true, "knockdown": true, "pose": "high", "anim": "uppercut", "on_active_start": func(): chalk_puff(position + Vector2(facing * 50.0, -90.0), 46.0)})
			if dir == "d":
				return mk("SWEEP", 0.2, 0.08, 0.38, 70, Rect2(4, -26, 76, 24), Vector2(160, -60), 0.42, 2,
					{"pose": "low", "guard": "low", "knockdown": true, "anim": "sweep", "on_active_start": func(): arena.fx.dust(position + Vector2(facing * 50.0, -4.0), 5, facing)})
			return mk("GREATSWORD", 0.22, 0.08, 0.33, 85, Rect2(4, -54, 88, 46), Vector2(190, -50), 0.45, 2,
				{"lunge": Vector2(70, 0), "on_update": _damp, "pose": "mid", "wallsplat": true, "on_active_start": _greatsword_fx})
		"special":
			match dir:
				"d":
					return mk("SMUDGE", 0.22, 0.2, 0.4, 60, Rect2(4, -30, 52, 26), Vector2(60, 0), 0.4, 2,
						{"frames": {"wind": "sp2_wind", "strike": "sp2"}, "anim": "cast", "guard": "low", "pose": "low", "lunge": Vector2(300, 0),
						"on_update": _damp, "callout": "SMUDGE!", "on_hit": _smudge,
						"on_active_start": func(): eraser_mark(Vector2(position.x, arena.FLOOR_Y))})
				"f":
					return mk("BROOM SPEAR", 0.2, 0.1, 0.38, 85, Rect2(8, -50, 62, 20), Vector2(220, -30), 0.4, 2,
						{"frames": {"wind": "", "strike": "sp4"}, "anim": "stab", "lunge": Vector2(120, 0), "on_update": _damp, "callout": "BROOM SPEAR!"})
				"u":
					return mk("CHALK SPIN", 0.12, 0.16, 0.36, 70, Rect2(-36, -88, 80, 84), Vector2(40, -380), 0.5, 2,
						{"frames": {"wind": "crouch", "strike": "sp3"}, "anim": "spin", "launch": true, "invuln": 0.1, "knockdown": true,
						"callout": "CHALK SPIN!", "on_active_start": func():
							arena.fx.ring(position + Vector2(0, -50), CHALK)
							chalk_puff(position + Vector2(0, -60), 70.0)})
				_:
					return mk("CHALK EDGE", 0.3, 0.0, 0.45, 0, Rect2(), Vector2.ZERO, 0, 0,
						{"frames": {"wind": "sp1_wind", "strike": "sp1"}, "anim": "cast", "callout": "CHALK EDGE!", "pose": "high", "on_active_start": _chalk_edge})
		"taunt":
			var t := taunt_move()
			t["on_start"] = func():
				arena.taunt(self)
				say("taunt", true)
			return t
	return null


func _greatsword_fx() -> void:
	var f := float(facing)
	arena.fx.smear(position + Vector2(-f * 10.0, -118.0), position + Vector2(f * 105.0, -22.0), CHALK, 22.0)
	chalk_slash_fx(position + Vector2(f * 62.0, -62.0), 0.35, 0.2, facing)
	chalk_puff(position + Vector2(f * 95.0, -20.0), 56.0)
	arena.cam_punch(position + Vector2(f * 50.0, -50.0), 1.25, 0.2)


func _smudge(target, _dmg) -> void:
	target.clear_buffs()
	arena.add_meter(target.team, -75.0 if perk else -50.0)
	if target.state == "attack":
		target._end_move(false)
	arena.callout("BUFFS ERASED!", color, 0.8)
	arena.fx.text_tag(target.position + Vector2(0, -80), "-%d METER" % (75 if perk else 50), Color("ff6090"))
	eraser_mark(Vector2(target.position.x, arena.FLOOR_Y))


func _chalk_edge() -> void:
	arena.fx.smear(position + Vector2(facing * 20.0, -60.0), position + Vector2(facing * 110.0, -100.0), CHALK, 18.0)
	for ang in [0.0, -0.5, 0.5]:
		var p = shoot({"offset": Vector2(44, -62), "vel": Vector2(330.0 * cos(ang), 330.0 * sin(ang)), "size": Vector2(34, 20), "dmg": 52.0,
			"kb": Vector2(140, -40), "hitstun": 0.3, "life": 1.0, "shape": "none", "hits_left": 2 if perk else 1,
			"extra": {"cuts_immortal": bankai_t > 0.0}, "draw_fn": Callable(self, "_draw_chalk"), "process_fn": Callable(self, "_chalk_proc")})
		p.set_meta("ang", ang)


func _chalk_proc(p, _d: float) -> void:
	if p.position.y > arena.FLOOR_Y - 2.0:
		chalk_puff(p.position, 36.0)
		p.kill()


func _draw_chalk(p) -> void:
	var tex: Texture2D = Sprites.image("res://assets/props/chalk_slash.png")
	if tex == null:
		return
	var ts := tex.get_size()
	var k := 0.085
	p.draw_set_transform(Vector2.ZERO, p.vel.angle(), Vector2(-k, k))
	p.draw_texture(tex, -ts * 0.5)
	p.draw_set_transform(Vector2.ZERO)


func super_move():
	if bankai_t > 0.0:
		return null
	if Game.flag("bankai") or Game.cli.has("bankai"):
		return mk("BANKAI: DETENTION", 0.55, 0.0, 0.45, 0, Rect2(), Vector2.ZERO, 0, 3,
			{"frames": {"wind": "super_wind", "strike": "super"}, "anim": "cast", "pose": "high", "callout": "BANKAI: DETENTION",
			"tagline": "Bankai: Detention. Sab baith jao, bell nahi bajegi.",
			"on_start": func(): say("super", true),
			"on_active_start": func():
				bankai_t = 10.0
				arena.screen_flash(0.9, Color("ffffff"))
				arena.shake_screen(10.0)
				arena.fx.ring(position + Vector2(0, -30), GOLD)
				arena.fx.crack(position + Vector2(0, -30), GOLD)
				arena.fx.speed_burst(position + Vector2(0, -40), Color(0.1, 0.05, 0.2))})
	return _board_wipe(false)


func _board_wipe(finale: bool) -> Dictionary:
	var mv := mk("BOARD WIPE", 0.5, 0.35, 0.5, 320 if finale else 260, Rect2(-640, -120, 1280, 130), Vector2(300, -300), 0.8, 3,
		{"knockdown": true, "pose": "high", "callout": "BOARD WIPE!", "tagline": "Board saaf. Ab sabko naya syllabus.", "cuts_immortal": finale,
		"frames": {"wind": "heavy_wind", "strike": "super2"} if finale else {"wind": "heavy_wind", "strike": "sp1"}, "anim": "cast",
		"on_hit": func(t, _d): t.clear_buffs(),
		"on_start": func(): say("super", true),
		"on_active_start": func():
			arena.screen_flash(0.6, Color("ffffff"))
			arena.shake_screen(9.0)
			arena.cam_punch(position + Vector2(0, -50), 1.4, 0.5)
			arena.add_fx({"life": 0.6, "pos": position, "draw": func(c, _e, k):
				var tex: Texture2D = Sprites.image("res://assets/props/duster.png")
				if tex == null:
					return
				var x: float = lerpf(-60.0, 700.0, k)
				var ts := tex.get_size()
				var sc := 180.0 / ts.y
				for j in 3:
					c.draw_set_transform(Vector2(x - j * 46.0, 250.0 + j * 10.0), 0.0, Vector2(sc, sc))
					c.draw_texture(tex, -ts * 0.5, Color(1, 1, 1, (1.0 - k) * (1.0 - j * 0.3)))
				c.draw_set_transform_matrix(Transform2D.IDENTITY)})
			for i in 7:
				get_tree().create_timer(0.05 * i, false).timeout.connect(func(): chalk_puff(Vector2(40.0 + i * 90.0, 270.0 + (i % 2) * 20.0), 70.0))})
	return mv


func throw_move(back: bool):
	return mk("BACK THROW" if back else "THROW", 5.0 / 60.0, 0.05, 0.42, 90.0, Rect2(-2, -50, 42, 46), Vector2(150, -200), 0.6, 2,
		{"throw": true, "unblockable": true, "knockdown": true, "hard": true, "back": back, "anim": "grab", "pose": "high",
		"frames": {"wind": "", "strike": "grab"}, "on_update": func(_d):
			if move != null and move_t > 0.13:
				move["frames"] = {"wind": "", "strike": "toss"}})


func auto_combo() -> Array:
	return [
		{"btn": "light", "dir": "n"},
		{"btn": "light", "dir": "n"},
		{"btn": "heavy", "dir": "u", "launch": true},
		{"btn": "light", "dir": "n", "air": true, "jc": true},
		{"btn": "light", "dir": "n", "air": true},
		{"btn": "heavy", "dir": "n", "air": true, "extra": {"bounce": true}},
	]


func assist(_dir: String):
	return mk("CROSS-SLASH", 0.2, 0.0, 0.4, 0, Rect2(), Vector2.ZERO, 0, 0, {"frames": {"wind": "sp1_wind", "strike": "sp1"}, "anim": "cast", "on_active_start": func():
		var e = enemy()
		var ex: float = e.position.x if e else position.x + facing * 120.0
		for i in 2:
			var p = shoot({"offset": Vector2(0, -40), "vel": Vector2.ZERO, "size": Vector2(34, 20), "dmg": 55.0, "kb": Vector2(140, -80), "hitstun": 0.3,
				"life": 0.6, "shape": "none", "draw_fn": Callable(self, "_draw_chalk")})
			p.position = Vector2(ex - 100.0, 220.0 if i == 0 else 318.0)
			p.vel = Vector2(260.0, 160.0 if i == 0 else -160.0)})


func tag_in_move():
	return mk("ENTRANCE WIPE", 0.0, 0.14, 0.24, 60, Rect2(-8, -60, 56, 60), Vector2(200, -100), 0.4, 2,
		{"frames": {"wind": "", "strike": "tagin"}, "anim": "kick_high", "on_start": func():
			arena.callout("DEV: late aaya, par aaya.", color, 0.8)
			chalk_puff(position + Vector2(0, -40), 60.0)})


func ai_moves() -> Array:
	return [
		{"btn": "light", "dir": "n", "min": 0, "max": 62, "w": 2.0, "tag": "poke"},
		{"btn": "light", "dir": "d", "min": 0, "max": 66, "w": 1.2, "tag": "low"},
		{"btn": "light", "dir": "n", "air": true, "min": 0, "max": 70, "w": 1.0, "tag": "poke"},
		{"btn": "heavy", "dir": "n", "min": 40, "max": 115, "w": 1.6, "tag": "heavy"},
		{"btn": "heavy", "dir": "u", "min": 0, "max": 60, "w": 1.0, "tag": "launcher"},
		{"btn": "heavy", "dir": "d", "min": 30, "max": 100, "w": 1.0, "tag": "low"},
		{"btn": "heavy", "dir": "n", "air": true, "min": 0, "max": 80, "w": 1.0, "tag": "overhead"},
		{"btn": "special", "dir": "n", "min": 110, "max": 420, "w": 1.3, "tag": "zone"},
		{"btn": "special", "dir": "d", "min": 40, "max": 150, "w": 1.0, "tag": "low"},
		{"btn": "special", "dir": "f", "min": 70, "max": 125, "w": 1.0, "tag": "poke"},
		{"btn": "special", "dir": "u", "min": 0, "max": 70, "w": 1.0, "tag": ["antiair", "reversal"]},
	]


# ---------------------------------------------------------------- art overlays (the sprite itself is drawn by the rig)
func draw_extra() -> void:
	if arena == null:
		return
	if Game.cli.has("hitboxes"):
		_debug_boxes()
	if say_t <= 0.0 or state == "ko":
		return
	var top: Vector2 = rig_anchors.get("top", Vector2(0, -90))
	var hand: Vector2 = rig_anchors.get("hand_f", Vector2(14, -40))
	var cx := (clampf(position.x + top.x * unit, 110.0, 530.0) - position.x) / unit
	var w := Ink.text_w(say_text, 7.0, "body") + 14.0
	var r := Rect2(cx - w / 2.0, top.y - 30.0, w, 17.0)
	var base := Transform2D(Vector2(unit, 0), Vector2(0, unit), Vector2.ZERO)
	Ink.balloon(self, r, hand, Color(1, 1, 0.95), "speech", 1.0)
	Ink.letter(self, Vector2(cx, r.position.y + 12.0), say_text, 7.0, Color("2a2030"), {"kind": "body", "align": 1, "base": base})


func _debug_boxes() -> void:
	if move != null:
		var r: Rect2 = move.get("hitbox", Rect2())
		if r.size != Vector2.ZERO:
			var x := r.position.x if facing > 0 else -r.position.x - r.size.x
			draw_rect(Rect2(x, r.position.y, r.size.x, r.size.y), Color(1, 0.9, 0.1, 0.8 if move_active() else 0.25), false, 1.0)
	draw_rect(Rect2(-body.x / 2.0 / unit, -body.y / unit, body.x / unit, body.y / unit), Color(0.2, 0.8, 1.0, 0.6), false, 1.0)
