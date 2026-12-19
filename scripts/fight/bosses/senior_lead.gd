extends "res://scripts/fight/fighter.gd"
## SENIOR BATCH leader "VIKRAM" (Act 1 duo boss, a proper 2v2 rival: no gimmick, great fundamentals, constant board-exam banter).
## Hand anchors from meta.json (sprite px -> authored units = px * 0.1364 at draw_scale 1.2):
##   jab 25.6,-45.8  heavy 31.9,-34.8  low 37,-25.6  launcher 24.4,-56  sp1 33,-42  super 32,-48.5  air_heavy 16,-50.5
## PYQ THROW (papers), BOARD PRESSURE (overhead slam), BOARDS BEATDOWN (super).

const Ink = preload("res://scripts/art/ink.gd")
const BossBase = preload("res://scripts/fight/bosses/boss_base.gd")
const LINES = ["BOARDS ARE COMING, JUNIOR!", "12TH TOPPER? I'M THE TOPPER'S SENIOR.", "PCM OR PACK UP!", "SIXTY PERCENT IS THE NEW FAIL.",
	"TUITION AT 6 AM, BEAT THAT.", "YOU'LL CRY IN 12TH TOO.", "PYQ KIYA? NAHI? CHHI.", "BOARDS MEIN DEKH LENGE."]
var talk_t := 6.0


func _init() -> void:
	id = "senior_lead"
	display_name = "VIKRAM"
	color = Color("c0303a")
	max_hp = 2400.0
	body = Vector2(23, 55)
	walk_speed = 132.0
	ai_range = 52.0


func setup_arena(_a) -> void:
	if Game.has_method("char_level") and Game.char_level(id) >= 8:
		dmg_bonus = 1.1


func char_process(d: float) -> void:
	if arena == null or arena.phase != "fight":
		return
	BossBase.shot_clock(self, arena)
	talk_t -= d
	if talk_t <= 0.0 and state in ["idle", "walk"] and team == 1 and arena.teams[1].active.has(self):
		talk_t = randf_range(8.0, 13.0)
		arena.callout("VIKRAM: " + LINES.pick_random(), color, 1.3)


func choose_move(btn: String, dir: String, air: bool):
	match btn:
		"light":
			if air:
				return mk("AIR PYQ", 0.07, 0.1, 0.14, 40, Rect2(6, -58, 30, 20), Vector2(110, 40), 0.3, 1, {"anim": "air_punch", "frames": {"strike": "jab"}})
			if dir == "d":
				return mk("LOW KICK", 0.09, 0.05, 0.16, 36, Rect2(14, -32, 28, 14), Vector2(90, 0), 0.28, 1, {"guard": "low", "frames": {"strike": "low"}, "anim": "kick"})
			if dir == "f":
				return mk("SHOE FLICK", 0.1, 0.05, 0.17, 44, Rect2(18, -34, 28, 16), Vector2(150, -40), 0.32, 1, {"frames": {"strike": "low"}, "anim": "kick"})
			return mk("JAB", 0.08, 0.05, 0.15, 34, Rect2(10, -56, 28, 18), Vector2(100, 0), 0.28, 1, {"frames": {"strike": "jab"}})
		"heavy":
			if air:
				return mk("AIR STACK SLAM", 0.14, 0.1, 0.22, 82, Rect2(4, -62, 32, 34), Vector2(140, 220), 0.4, 2, {"anim": "air_slam", "frames": {"strike": "air_heavy"}})
			if dir == "u":
				return mk("TOPPER'S RISE", 0.16, 0.08, 0.34, 70, Rect2(4, -76, 32, 52), Vector2(40, -440), 0.6, 2,
					{"launch": true, "knockdown": true, "anim": "uppercut", "frames": {"strike": "launcher", "wind": "crouch"}})
			return mk("BOARD PRESSURE", 0.24, 0.1, 0.34, 96, Rect2(8, -60, 40, 42), Vector2(260, -120), 0.5, 2,
				{"anim": "overhead", "frames": {"wind": "heavy_wind", "strike": "heavy"}, "lunge": Vector2(60, 0), "callout": "BOARD PRESSURE!"})
		"special":
			if air:
				return null
			if dir == "f":
				return mk("PYQ SPRAY", 0.28, 0.05, 0.4, 0, Rect2(), Vector2.ZERO, 0, 2, {"anim": "throw_item", "frames": {"wind": "sp1_wind", "strike": "sp1"},
					"on_active_start": func(): _pyq(3), "tagline": "SPRAY AND PRAY, JUNIOR."})
			return mk("PYQ THROW", 0.22, 0.05, 0.34, 0, Rect2(), Vector2.ZERO, 0, 1, {"anim": "throw_item", "frames": {"wind": "sp1_wind", "strike": "sp1"},
				"on_active_start": func(): _pyq(1)})
		"taunt":
			return mk("BOARD TALK", 0.1, 0.0, 0.7, 0, Rect2(), Vector2.ZERO, 0, 0, {"on_start": func(): _taunt()})
	return super.choose_move(btn, dir, air)


func _taunt() -> void:
	arena.callout("VIKRAM: " + LINES.pick_random(), color, 1.2)
	for e in arena.enemies_of(self):
		e.on_insulted(self)
	Game.event.emit("taunt", {"by": id, "team": team})


func _pyq(n: int) -> void:
	for i in n:
		var p = shoot({"vel": Vector2(330, (i - (n - 1) * 0.5) * 70.0), "size": Vector2(22, 14), "dmg": 52.0, "kb": Vector2(190, -90), "life": 2.0,
			"offset": Vector2(33, -42), "tier": 1, "draw_fn": _paper_draw, "shape": "none"})
		p.gravity = 40.0 if n > 1 else 0.0
	arena.fx.dust(anchor_world("hand_f"), 3, facing)


func _paper_draw(p) -> void:
	var tex: Texture2D = Sprites.image("res://assets/props/paper_plane.png")
	if tex == null:
		return
	if p.texture_filter == CanvasItem.TEXTURE_FILTER_PARENT_NODE:
		p.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var ts := tex.get_size()
	var k := 34.0 / maxf(ts.x, ts.y)
	p.draw_set_transform(Vector2.ZERO, p.vel.angle() + deg_to_rad(21.0), Vector2(k, k))  # the plane art points ~21 deg up-right
	p.draw_texture(tex, -ts * 0.5)
	p.draw_set_transform(Vector2.ZERO)


func throw_move(back: bool):
	return mk("BACK THROW" if back else "NOTES SMASH", 5.0 / 60.0, 0.05, 0.4, 90.0, Rect2(-2, -50, 46, 44), Vector2(150, -200), 0.6, 2,
		{"throw": true, "unblockable": true, "knockdown": true, "hard": true, "back": back, "anim": "grab", "frames": {"strike": "heavy"}})


func tag_in_move():
	return mk("SENIOR ENTRY", 0.0, 0.12, 0.24, 64, Rect2(0, -64, 40, 50), Vector2(220, -90), 0.4, 2,
		{"anim": "air_slam", "frames": {"strike": "air_heavy"}, "callout": "SENIORS ARE HERE!"})


func assist(_dir: String):
	return mk("PYQ ASSIST", 0.15, 0.05, 0.3, 0, Rect2(), Vector2.ZERO, 0, 1,
		{"anim": "throw_item", "frames": {"wind": "sp1_wind", "strike": "sp1"}, "on_active_start": func(): _pyq(1)})


func super_move():
	return mk("BOARDS BEATDOWN", 0.34, 0.45, 0.5, 280, Rect2(0, -68, 50, 56), Vector2(380, -280), 0.8, 3,
		{"multi": 4, "multi_gap": 0.1, "knockdown": true, "lunge": Vector2(90, 0), "anim": "overhead", "frames": {"wind": "super_wind", "strike": "super"},
		"tagline": "SIXTY PERCENT IS THE NEW FAIL!", "callout": "BOARDS BEATDOWN!"})


func ai_moves() -> Array:
	return [
		{"btn": "light", "dir": "n", "min": 0, "max": 52, "w": 3.0, "tag": "poke"},
		{"btn": "light", "dir": "d", "min": 0, "max": 56, "w": 1.5, "tag": "low"},
		{"btn": "heavy", "dir": "n", "min": 20, "max": 64, "w": 2.0, "tag": "overhead"},
		{"btn": "heavy", "dir": "u", "min": 0, "max": 50, "w": 1.5, "tag": ["launcher", "antiair"]},
		{"btn": "special", "dir": "n", "min": 110, "max": 420, "w": 2.5, "tag": "zone"},
		{"btn": "special", "dir": "f", "min": 90, "max": 320, "w": 1.5, "tag": "zone"},
	]


func on_hit_taken(_att, _dmg: float, _mv: Dictionary) -> void:
	if randf() < 0.12 and arena:
		arena.popup(["ARE YAAR!", "ITNA ZYADA?!", "MERI JACKET!"].pick_random(), position + Vector2(0, -90), color)


func draw_extra() -> void:
	if Game.cli.has("hitboxes") and move != null and move_active():
		var hb: Rect2 = move.get("hitbox", Rect2())
		if facing < 0:
			hb.position.x = -hb.position.x - hb.size.x
		draw_rect(hb, Color(1, 0, 0, 0.3))
	if move != null and state == "attack" and String(move.get("name", "")) == "BOARDS BEATDOWN" and move_active():
		Ink.speed_lines(self, Vector2(facing * 30.0, -45.0), 20.0, 70.0, 10, Color(1, 1, 1, 0.5), int(anim_t * 20.0), 2.0)
