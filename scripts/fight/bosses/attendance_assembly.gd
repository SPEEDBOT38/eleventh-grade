extends "res://scripts/fight/bosses/monster_base.gd"
## ATTENDANCE stage 3: THE DRILL MASTER, a loudspeaker-limbed PT sergeant. PT WHISTLE paralysis (jump!), BATON SWEEP (low),
## ATTENTION SLAM (overhead + floor shockwaves), MARCH PAST (minion waves).

const MOUTH := {"idle": Vector2(262, 162), "whistle": Vector2(322, 200), "slam": Vector2(405, 255), "hurt": Vector2(440, 225)}
const SPEAKER := {"idle": Vector2(215, 285), "whistle": Vector2(268, 305)}

var whistle = null
var whistle_t := 8.0
var march_t := 5.0
var last_atk := ""
var beat := 0.0
const LEAP_AIR := 1.1
var leap_x0 := 0.0
var leap_x1 := 0.0
var leap_go := false
var cam_was := false


func _init() -> void:
	super()
	custom_body = true  # monster_base._init is not chained here; without it the rig draws and ignores wf/sf frames
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	id = "attendance_assembly"
	display_name = "THE DRILL MASTER"
	idle_cycle = ["idle3", "idle2"]  # the old idle frame has a different flag: cycling it with the new frames flickers
	color = Color("2a5ac8")
	max_hp = 8000.0
	body = Vector2(62, 146)
	px = 0.22
	bxs = {"idle": 225.0, "whistle": 260.0, "slam": 226.0, "hurt": 364.0, "idle2": 207.0, "idle3": 231.0, "move1": 219.0, "move2": 216.0, "wind2": 259.0, "strike2": 231.0, "roar": 289.0,
		"punch_wind": 215.0, "punch": 215.0, "leap": 195.0}
	walk_speed = 85.0
	ai_range = 75.0
	atk_gap = Vector2(2.0, 3.0)


func setup_arena(_a) -> void:
	whistle = add_hz("pt_whistle")
	whistle.auto = false


func on_fight_start() -> void:
	arena.callout("ASSEMBLY! SAAVDHAAN!", Color("ffd24a"), 1.4)
	hold("whistle", 0.8)


func on_phase(n: int) -> void:
	hold("roar", 1.2)
	announce("VISHRAAM... NAHI! SAAVDHAAN!" if n == 2 else "PT PERIOD IS NEVER CANCELLED!", Color("ffa030"))
	atk_gap = Vector2(2.0, 3.0) if n == 2 else Vector2(1.7, 2.6)


func mouth() -> Vector2:
	var fn := cur_frame()
	return spot(MOUTH.get(fn, MOUTH["idle"]), fn)


func boss_process(d: float) -> void:
	beat = maxf(0.0, beat - d * 2.5)
	if forced() == "PT WHISTLE":
		whistle_t = minf(whistle_t, 0.3)
	whistle_t -= d
	march_t -= d
	if whistle_t <= 0.0 and state in ["idle", "walk"] and move == null:
		whistle_t = 15.0 - phase_n * 2.0
		queue_attack(mk("PT WHISTLE", 0.35, 1.5, 0.5, 0.0, Rect2(), Vector2.ZERO, 0, 1,
			{"wf": "whistle", "sf": "whistle", "hold": 0.0, "lean_w": 0.0, "lean_s": 0.0,
			"on_start": func(): _whistle_go()}))
	elif march_t <= 0.0 and state in ["idle", "walk"] and move == null and minion_count() < phase_n - 1:
		march_t = 13.0 - phase_n
		queue_attack(mk("MARCH PAST", 0.6, 0.2, 0.6, 0.0, Rect2(), Vector2.ZERO, 0, 1,
			{"wf": "whistle", "sf": "whistle", "callout": "LEFT RIGHT LEFT!", "on_active_start": func(): _march()}))


func _whistle_go() -> void:
	whistle.src = spot(MOUTH["whistle"], "whistle")
	whistle.boss = self
	whistle.blow_warn(arena)


func _march() -> void:
	beat = 1.0
	for i in 2:
		var spec = minion_spec("march_minion", "MARCH KID", 220.0)
		var x := 40.0 if i == 0 else 600.0
		arena.add_fighter(team, spec, Vector2(x, arena.FLOOR_Y))
		arena.fx.dust(Vector2(x, arena.FLOOR_Y), 8, 1 if i == 0 else -1)
		arena.fx.word(Vector2(x, arena.FLOOR_Y - 80.0), "LEFT!" if i == 0 else "RIGHT!", Color("ffd24a"), 28.0, {"life": 0.8})
	arena.shake_screen(5.0)


func _fr(n: String, fb: String) -> String:
	return n if Sprites.has_frame(id, n) else fb


func pick_attack():
	var names := ["BATON SWEEP", "ATTENTION SLAM", "DHISHOOM PUNCH", "PARADE LEAP"]
	var e = enemy()
	var dist: float = absf(e.position.x - position.x) if e else 100.0
	var pool := ["BATON SWEEP", "ATTENTION SLAM", "DHISHOOM PUNCH", "DHISHOOM PUNCH"]
	if dist > 220.0:
		pool = ["PARADE LEAP", "PARADE LEAP", "DHISHOOM PUNCH", "ATTENTION SLAM"]
	last_atk = pool.pick_random()
	if forced() in names:
		last_atk = forced()
		atk_gap = Vector2(0.3, 0.5)
	return _move(last_atk)


func debug_move(nm: String) -> Dictionary:  # --bossmove=NAME --bossshot=t1,t2 (see boss_base)
	return _move(nm) if nm in ["DHISHOOM PUNCH", "PARADE LEAP"] else {}


func _move(last_atk: String) -> Dictionary:
	if last_atk == "BATON SWEEP":
		return mk("BATON SWEEP", 0.5, 0.2, 0.5, 95.0, Rect2(8, -44, 115, 44), Vector2(280, -160), 0.5, 2,
			{"wf": "wind2", "sf": "strike2", "hold": 0.2, "guard": "low", "knockdown": true, "lean_w": -0.1, "lean_s": 0.14,
			"callout": "BATON SWEEP!", "on_start": func(): lane_mark(0.5, 6.0, 120.0, 20.0, Color("ffa030")),
			"on_active_start": func(): _sweep_fx()})
	if last_atk == "DHISHOOM PUNCH":  # hulk punch: slow cocked wind-up, 240-unit lunge, huge launch, long recovery
		return mk("DHISHOOM PUNCH", 0.7, 0.22, 0.8, 160.0, Rect2(10, -125, 135, 85), Vector2(620, -240), 0.8, 3,
			{"wf": _fr("punch_wind", "wind2"), "sf": _fr("punch", "strike2"), "hold": 0.5, "knockdown": true, "armor": 4, "lean_w": -0.16, "lean_s": 0.2,
			"callout": "DHISHOOM PUNCH!", "word": "DHISHOOM!",
			"on_start": func(): lane_mark(0.7, 30.0, 290.0, 26.0, Color("ff3030")),
			"on_update": func(_d): vel.x = facing * 1100.0 if move_active() else 0.0,
			"on_active_start": func(): _punch_fx()})
	if last_atk == "PARADE LEAP":  # crouch 0.3 s, leave the screen, land LEAP_AIR s later on the target's spot
		return mk("PARADE LEAP", 0.3 + LEAP_AIR, 0.18, 0.7, 150.0, Rect2(-110, -110, 220, 110), Vector2(160, -520), 0.8, 3,
			{"wf": "", "sf": "slam", "hold": 0.3, "knockdown": true, "armor": 4, "lean_w": -0.1, "lean_s": 0.1, "callout": "PARADE LEAP!", "word": "DHADAAM!",
			"on_start": func(): _leap_init(),
			"on_update": func(_d): _leap_tick(),
			"on_active_start": func(): _land_fx(),
			"on_end": func(): _leap_end()})
	return mk("ATTENTION SLAM", 0.75, 0.15, 0.65, 120.0, Rect2(0, -105, 120, 105), Vector2(260, -300), 0.6, 3,
		{"wf": "whistle", "sf": "slam", "hold": 0.3, "knockdown": true, "lean_w": -0.12, "lean_s": 0.16, "lunge": Vector2(170, 0),
		"callout": "ATTENTION!", "on_active_start": func(): _slam_fx()})


func cur_frame() -> String:
	if state == "attack" and move != null and str(move.get("name", "")) == "PARADE LEAP":
		if move_t < 0.3:
			return _fr("punch_wind", "wind2")
		if move_t < 0.3 + LEAP_AIR:
			return _fr("leap", "roar")
		return "slam" if move_t < 0.3 + LEAP_AIR + 0.18 + 0.3 else "idle"
	return super()


func _punch_fx() -> void:
	var p := position + Vector2(facing * 100.0, -88.0)
	beat = 1.0
	arena.shake_screen(12.0)
	arena.fx.shockwave(position + Vector2(facing * 90.0, 0))
	arena.fx.ring(p, Color("ffd24a"))
	arena.fx.ring(p, Color.WHITE)
	arena.fx.dust(position + Vector2(facing * 30.0, 0), 8, facing)
	arena.fx.smear(position + Vector2(facing * 20.0, -90.0), position + Vector2(facing * 135.0, -88.0), Color("ffd24a"), 26.0)
	arena.fx.word(p + Vector2(facing * 10.0, -70.0), "DHISHOOM!", Color("ff5a1a"), 40.0, {"life": 0.9})
	arena.cam_punch(p, 1.1, 0.3)
	Sfx.play("land", -2.0)


func _leap_init() -> void:
	leap_x0 = position.x
	var e = enemy()
	leap_x1 = clampf(e.position.x if e else position.x, 70.0, 570.0)
	leap_go = false


func _leap_tick() -> void:
	var t: float = move_t - 0.3
	if t < 0.0:
		return
	if t < LEAP_AIR:
		if not leap_go:  # take-off: lock the landing spot, show the marker
			leap_go = true
			cam_was = arena.cam_fixed
			arena.cam_fixed = true  # the camera would chase him off the top; hold it so the marker stays in view
			leap_x1 = clampf(enemy().position.x if enemy() else leap_x0, 70.0, 570.0)
			facing = 1 if leap_x1 > leap_x0 else -1
			var lx := leap_x1
			var fy: float = arena.FLOOR_Y
			mark(LEAP_AIR + 0.05, func(c: CanvasItem, k: float, _age: float):
				var kk := clampf(k * (LEAP_AIR + 0.05) / LEAP_AIR, 0.0, 1.0)
				var a := 0.3 + 0.4 * kk
				Ink.oval(c, Vector2(lx, fy + 1.0), 18.0 + 52.0 * kk, 5.0 + 10.0 * kk, Color(0.05, 0.03, 0.12, a))
				Ink.ring(c, Vector2(lx, fy - 2.0), 110.0 * (1.0 - kk) + 30.0, 2.0, Color(1.0, 0.2, 0.1, 0.5 + 0.5 * absf(sin(kk * 20.0))), 1.0)
				c.draw_line(Vector2(lx - 40.0, fy + 1.0), Vector2(lx + 40.0, fy + 1.0), Color(1.0, 0.2, 0.1, a), 2.0))
			arena.fx.dust(position, 8)
			arena.shake_screen(6.0)
			Sfx.play("land", -4.0)
		var k := t / LEAP_AIR
		gravity = 0.0
		on_ground = false
		vel = Vector2.ZERO
		invuln = maxf(invuln, 0.1)  # off-screen: nothing on the ground can touch him
		position.x = lerpf(leap_x0, leap_x1, k)
		position.y = arena.FLOOR_Y - 480.0 * 4.0 * k * (1.0 - k)
	elif leap_go:  # touchdown
		leap_go = false
		arena.cam_fixed = cam_was
		position = Vector2(leap_x1, arena.FLOOR_Y)
		vel = Vector2.ZERO
		gravity = 980.0
		invuln = 0.0


func _leap_end() -> void:
	gravity = 980.0
	if leap_go:
		leap_go = false
		arena.cam_fixed = cam_was


func _land_fx() -> void:
	beat = 1.0
	arena.shake_screen(16.0)
	arena.fx.shockwave(position)
	arena.fx.ring(position + Vector2(0, -8), Color("ffd24a"))
	arena.fx.ring(position + Vector2(0, -4), Color.WHITE)
	arena.fx.dust(position, 14)
	arena.fx.word(position + Vector2(0, -120), "DHADAAM!", Color("ff5a1a"), 42.0, {"life": 1.0})
	arena.cam_punch(position + Vector2(0, -40), 1.1, 0.35)
	Sfx.play("land", 0.0)
	_shock_waves()


func _sweep_fx() -> void:
	var a := position + Vector2(facing * 40.0, -6.0)
	var b := position + Vector2(facing * 118.0, -22.0)
	arena.fx.smear(a, b, Color("ffd24a"), 20.0)
	arena.fx.dust(position + Vector2(facing * 70.0, 0), 5, facing)
	beat = 0.6


func _slam_fx() -> void:
	var p := position + Vector2(facing * 90.0, 0)
	beat = 1.0
	arena.shake_screen(9.0)
	arena.fx.shockwave(p)
	arena.fx.ring(p + Vector2(0, -14), Color("ffd24a"))
	arena.fx.dust(p, 10, facing)
	arena.fx.word(p + Vector2(0, -90), "SAAVDHAAN!", Color("ff9a1a"), 34.0, {"life": 0.9})
	arena.cam_punch(p + Vector2(0, -40), 1.07, 0.3)
	Sfx.play("land", -2.0)
	_shock_waves()


func _shock_waves() -> void:
	for s in [-1.0, 1.0]:  # floor shock waves, jump them
		fire(Vector2(position.x + s * 40.0, arena.FLOOR_Y - 12.0), Vector2(s * 250.0, 0), {"size": Vector2(34, 22), "dmg": 45.0,
			"kb": Vector2(160, -240), "life": 1.8, "hitstun": 0.4, "sprite": "blast", "tier": 2, "knockdown": true})


# ---------------------------------------------------------------- look
func deco(fn: String) -> void:
	# loudspeaker chest pulses to the beat / shouting
	if SPEAKER.has(fn):
		var sp: Vector2 = loc(SPEAKER[fn], fn)
		var pulse := maxf(beat, 0.5 + 0.5 * sin(anim_t * 6.0) if fn == "whistle" else beat)
		if pulse > 0.02:
			Ink.dot(self, sp, 7.0 + 3.0 * pulse, Color(1.0, 0.85, 0.35, 0.25 * pulse))
			for i in 2:
				Ink.ring(self, sp, 12.0 + 12.0 * (1.0 - pulse) + i * 9.0, 1.5, Color(1.0, 0.9, 0.5, 0.55 * pulse), 0.8)
	# whistle: sound rings from the mouth
	if fn == "whistle" and state == "attack" and move != null and str(move.get("name", "")) == "PT WHISTLE":
		var m := loc(MOUTH["whistle"], "whistle")
		var k := fmod(anim_t * 1.6, 1.0)
		for i in 3:
			var kk := fmod(k + i / 3.0, 1.0)
			draw_arc(m, 10.0 + kk * 54.0, -0.9, 0.9, 10, Color(1.0, 0.95, 0.5, (1.0 - kk) * 0.9), 3.0)
	# narrowed red eyes
	if fn == "idle":
		Ink.dot(self, loc(Vector2(223, 112), fn), 2.2, Color(1.0, 0.2, 0.1, 0.8))
