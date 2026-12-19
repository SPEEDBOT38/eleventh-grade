extends "res://scripts/fight/fighter.gd"
## SENIOR BATCH muscle "BULLDOZER": slow, enormous reach, hits like a locker door. Bench swings, PT SIR CHARGE (armored rush),
## LAST-BENCH TSUNAMI (super). Hand anchors (authored units = px*0.1364): jab 25.6,-49  heavy 32,-36  sp1 28,-32  sp2 26,-5  super 30,-46  low 34.5,-14

const Ink = preload("res://scripts/art/ink.gd")
const BossBase = preload("res://scripts/fight/bosses/boss_base.gd")
const LINES = ["MAIN BACK-BENCH KA RAJA HOON.", "PT SIR NE SIKHAYA HAI.", "BENCH KO HAATH LAGAYA TOH BENCH TOOT JAYEGI.", "BOARDS MEIN BHI YAHI KARUNGA.", "BHAI, BAS EK BAAR..."]
var talk_t := 11.0


func _init() -> void:
	id = "senior_muscle"
	display_name = "BULLDOZER"
	color = Color("3a5a9a")
	max_hp = 2600.0
	body = Vector2(34, 58)
	walk_speed = 100.0
	ai_range = 60.0


func setup_arena(_a) -> void:
	if Game.has_method("char_level") and Game.char_level(id) >= 8:
		dmg_bonus = 1.1


func char_process(d: float) -> void:
	if arena == null or arena.phase != "fight":
		return
	BossBase.shot_clock(self, arena)
	talk_t -= d
	if talk_t <= 0.0 and state in ["idle", "walk"] and team == 1 and arena.teams[1].active.has(self):
		talk_t = randf_range(11.0, 16.0)
		arena.callout("BULLDOZER: " + LINES.pick_random(), color, 1.3)


func choose_move(btn: String, dir: String, air: bool):
	match btn:
		"light":
			if air:
				return mk("AIR ELBOW", 0.08, 0.1, 0.16, 46, Rect2(6, -58, 30, 22), Vector2(110, 40), 0.3, 1, {"anim": "air_punch", "frames": {"strike": "jab"}})
			if dir == "d":
				return mk("SLIDE KICK", 0.1, 0.06, 0.2, 44, Rect2(14, -26, 38, 18), Vector2(110, 0), 0.3, 1, {"guard": "low", "anim": "kick_low", "frames": {"strike": "low"}})
			return mk("FOREARM", 0.1, 0.05, 0.17, 52, Rect2(10, -58, 32, 20), Vector2(140, -20), 0.3, 1, {"frames": {"strike": "jab"}})
		"heavy":
			if air:
				return mk("AIR BENCH DROP", 0.16, 0.12, 0.24, 96, Rect2(4, -60, 34, 40), Vector2(140, 240), 0.45, 2, {"anim": "air_slam", "frames": {"strike": "air_heavy"}})
			if dir == "u":
				return mk("ROOF RAISER", 0.17, 0.08, 0.36, 80, Rect2(0, -84, 30, 66), Vector2(40, -450), 0.6, 2, {"launch": true, "knockdown": true, "anim": "uppercut", "frames": {"strike": "launcher", "wind": "crouch"}})
			return mk("BENCH SWING", 0.38, 0.12, 0.46, 130, Rect2(-8, -72, 66, 58), Vector2(300, -170), 0.55, 2,
				{"anim": "swing", "frames": {"wind": "super_wind", "strike": "super"}, "knockdown": true, "armor": 1, "lunge": Vector2(60, 0)})
		"special":
			if air:
				return null
			if dir == "d":
				return mk("BACKBENCH SLAM", 0.3, 0.1, 0.42, 120, Rect2(6, -34, 42, 34), Vector2(280, -200), 0.5, 2,
					{"anim": "swing", "frames": {"wind": "heavy_wind", "strike": "sp2"}, "knockdown": true, "on_active_start": func(): _slam_fx(),})
			return mk("PT SIR CHARGE", 0.3, 0.45, 0.42, 105, Rect2(4, -50, 44, 46), Vector2(300, -140), 0.5, 2,
				{"anim": "shoulder", "frames": {"wind": "sp1_wind", "strike": "sp1"}, "lunge": Vector2(340, 0), "armor": 1, "wallsplat": true,
				"callout": "PT SIR CHARGE!", "tagline": "PT PERIOD MEIN DAUD LAGAO!"})
		"taunt":
			return mk("FLEX", 0.1, 0.0, 0.6, 0, Rect2(), Vector2.ZERO, 0, 0, {"on_start": func(): _taunt()})
	return super.choose_move(btn, dir, air)


func _taunt() -> void:
	arena.callout("BULLDOZER: " + LINES.pick_random(), color, 1.2)
	for e in arena.enemies_of(self):
		e.on_insulted(self)
	Game.event.emit("taunt", {"by": id, "team": team})


func _slam_fx() -> void:
	arena.shake_screen(6.0)
	arena.dust(position + Vector2(facing * 50, 0), 8)
	arena.fx.shockwave(position + Vector2(facing * 50, 0))


func throw_move(back: bool):
	return mk("BACK THROW" if back else "BENCH PRESS", 5.0 / 60.0, 0.05, 0.42, 100.0, Rect2(-2, -54, 48, 48), Vector2(150, -200), 0.6, 2,
		{"throw": true, "unblockable": true, "knockdown": true, "hard": true, "back": back, "anim": "grab", "frames": {"strike": "heavy"}})


func tag_in_move():
	return mk("BULLDOZER ENTRY", 0.0, 0.14, 0.26, 70, Rect2(0, -62, 44, 52), Vector2(240, -90), 0.4, 2,
		{"anim": "air_slam", "frames": {"strike": "air_heavy"}, "callout": "MAKE WAY!"})


func assist(_dir: String):
	return mk("CHARGE ASSIST", 0.18, 0.3, 0.3, 80, Rect2(4, -50, 44, 46), Vector2(260, -100), 0.5, 2,
		{"anim": "shoulder", "frames": {"wind": "sp1_wind", "strike": "sp1"}, "lunge": Vector2(300, 0)})


func super_move():
	return mk("LAST-BENCH TSUNAMI", 0.4, 0.5, 0.5, 290, Rect2(-8, -74, 70, 60), Vector2(400, -260), 0.8, 3,
		{"multi": 3, "multi_gap": 0.14, "knockdown": true, "lunge": Vector2(120, 0), "anim": "swing", "frames": {"wind": "super_wind", "strike": "super"},
		"tagline": "LAST BENCH SE AAYA HOON, TSUNAMI LEKE!", "callout": "LAST-BENCH TSUNAMI!",
		"on_active_start": func(): _tsunami()})


func _tsunami() -> void:
	arena.shake_screen(9.0)
	var p = shoot({"vel": Vector2(260, 0), "size": Vector2(70, 56), "dmg": 60.0, "kb": Vector2(240, -220), "life": 1.3, "offset": Vector2(40, -30), "tier": 2,
		"draw_fn": _bench_draw, "shape": "none", "knockdown": true})
	p.hits_left = 2


func _bench_draw(p) -> void:
	var tex: Texture2D = Sprites.image("res://assets/props/bench_side.png")
	if tex == null:
		return
	if p.texture_filter == CanvasItem.TEXTURE_FILTER_PARENT_NODE:
		p.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var ts := tex.get_size()
	var s := signf(p.vel.x)
	var k := 64.0 / ts.x
	p.draw_set_transform(Vector2.ZERO, sin(p.t * 14.0) * 0.12, Vector2(k * s, k))
	p.draw_texture(tex, -ts * 0.5)
	p.draw_set_transform(Vector2.ZERO)
	Ink.speed_lines(p, Vector2(-s * 26.0, 0), 4.0, 22.0, 5, Color(1, 1, 1, 0.5), int(p.t * 20.0), 1.5)


func ai_moves() -> Array:
	return [
		{"btn": "light", "dir": "n", "min": 0, "max": 58, "w": 3.0, "tag": "poke"},
		{"btn": "light", "dir": "d", "min": 0, "max": 62, "w": 1.5, "tag": "low"},
		{"btn": "heavy", "dir": "n", "min": 20, "max": 80, "w": 2.5, "tag": "heavy"},
		{"btn": "heavy", "dir": "u", "min": 0, "max": 50, "w": 1.5, "tag": ["launcher", "antiair"]},
		{"btn": "special", "dir": "n", "min": 90, "max": 300, "w": 2.5, "tag": "mobility"},
		{"btn": "special", "dir": "d", "min": 0, "max": 60, "w": 1.2, "tag": "heavy"},
	]


func draw_extra() -> void:
	if Game.cli.has("hitboxes") and move != null and move_active():
		var hb: Rect2 = move.get("hitbox", Rect2())
		if facing < 0:
			hb.position.x = -hb.position.x - hb.size.x
		draw_rect(hb, Color(1, 0, 0, 0.3))
	if move != null and state == "attack" and String(move.get("name", "")) == "PT SIR CHARGE" and move_t > float(move.get("startup", 0.3)):
		Ink.speed_lines(self, Vector2(-facing * 20.0, -40.0), 24.0, 80.0, 8, Color(1, 1, 1, 0.45), int(anim_t * 20.0), 2.0)
