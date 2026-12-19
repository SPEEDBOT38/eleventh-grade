extends "res://scripts/fight/bosses/boss_base.gd"
## FINAL BOSS. Immortal (hp never < 1) until the interlude; then only a FULL MARKS (mv.full_marks) / bankai (mv.cuts_immortal) hit ends him.
## P1 HE KNOWS YOUR MOVES (catches + punishes your most-used moves, counter frame) / P2 POWER VACUUM (revokes powers, report-card rip)
## P3 THE SCHOOL IS HIS BODY (blackboard hands, corridor mouths, bell tolls). Interlude at 10%: FULL MARKS -> kneel -> slow fade (the PASSED - BARELY stamp is in the cutscene).
## Frames: idle walk1 walk2 block hit_high kneel bow_wind bow_fire bash stomp roar rain_wind rain brahma_wind brahma counter.
## Sprite px (x forward, y up negative, from the anchor): bow_wind arrow tip 362,-518 / bow_fire nock 330,-500 / bash bow arc 60..420,-700..-300 /
## rain arrow 255,-770 / brahma flame hand 389,-600 / counter palm 300,-390 / kneel bow 0..420,-260..-40. pxa()/pxr() convert to authored units.

const FOREHEAD := {"idle": Vector2(32, -620), "idle2": Vector2(17, -638), "idle3": Vector2(67, -601), "walk1": Vector2(14, -609), "walk2": Vector2(31, -608), "walk3": Vector2(19, -596), "walk4": Vector2(20, -595),
	"backstep": Vector2(52, -627), "taunt": Vector2(28, -626), "intro": Vector2(18, -625), "block": Vector2(6, -550), "hit_high": Vector2(-67, -632),
	"kneel": Vector2(92, -395), "bow_wind": Vector2(30, -597), "bow_fire": Vector2(33, -599), "bash": Vector2(-40, -549), "stomp": Vector2(-38, -633),
	"roar": Vector2(-32, -572), "rain_wind": Vector2(-24, -570), "rain": Vector2(-90, -602), "brahma": Vector2(-135, -638), "brahma_wind": Vector2(40, -590),
	"counter": Vector2(106, -404), "punch_wind": Vector2(86, -590), "punch": Vector2(183, -589), "leap": Vector2(234, -645)}
const TEAL := Color("30e0c0")
const GOLD := Color("ffd24a")

var fav: Array = []
var fav_t := 0.0
var counter_cd := 0.0
var interlude := false
var warned := false
var interlude_done := false
var interlude_t := 0.0
var marked = null
var mark_t := 0.0
var drishti_cd := 6.0
var brahma_cd := 9.0
var aiming := false
var aim_y := 300.0
var aim_lock := false
var revoked: Array = []  ## [[fighter, button]]
var revoke_t := -100.0
var vacuum := false
var rain_marks: Array = []  ## {x, t, fired}
var wound_pulse := 0.0
var trans_t := 0.0
var balloon_t := 0.0
var balloon_txt := ""
var charge_t := 0.0  ## Brahmashirsha charge 0..1 (draws the burning blade of grass)
var passed := false
var _eye_cache := {}
var leap_cd := 0.0
var leap_on := false  ## MAHARATHI LEAP in progress (marker + airborne draw)
var leap_tx := 320.0
var leap_x0 := 320.0
var leap_u := 0.0  ## 0..1 through the air time (marker shrink)
const LEAP_CROUCH := 0.3
const LEAP_AIR := 1.1
const LEAP_H := 620.0


func _init() -> void:
	super()
	id = "ashwatthama"
	display_name = "ASHWATTHAMA"
	color = Color("e8c050")
	max_hp = 7200.0
	unit = 1.5001  # standard unit (fighter.apply_unit snaps exactly 1.5 to 1.0 for bosses)
	body = Vector2(54, 96)
	walk_speed = 88.0
	ai_range = 118.0
	atk_gap = Vector2(1.9, 3.0)
	warn_col = Color("30e0c0")


# ------------------------------------------------------------------ flow
func on_fight_start() -> void:
	if Game.cli.has("ashphase"):  # dev: --ashphase=3 jumps to that phase after 2 s (friends walk in at 3)
		get_tree().create_timer(2.0).timeout.connect(func(): phase_n = int(Game.cli["ashphase"]); on_phase(phase_n))
	if Game.cli.has("ashfin"):  # dev: --ashfin=secs jumps straight to the scripted finish (kneel + slow fade) for screenshots
		get_tree().create_timer(float(Game.cli["ashfin"])).timeout.connect(func(): _finish(null))
	force_frame = "intro"  # entrance pose; frame is optional (rig ignores a missing one)
	get_tree().create_timer(1.0).timeout.connect(func(): force_frame = "" if force_frame == "intro" else force_frame)
	arena.callout("I'VE WATCHED YOUR RECORDINGS", GOLD, 2.2)
	arena.shake_screen(8.0)
	var pst = get_node_or_null("/root/Post")
	if pst:
		pst.tone("myth")


func on_phase(n: int) -> void:
	pend = null
	move = null
	if Game.cli.has("ailog"):
		print("BOSS phase %d t=%.1f hp=%.0f" % [n, arena.t, hp])
	trans_t = 1.5
	force_frame = "roar"
	atk_t = 2.0
	arena.cam_punch(position + Vector2(0, -90), 1.45, 0.9)
	arena.fx.shockwave(position)
	arena.fx.ring(position + Vector2(0, -90), TEAL)
	for i in 3:
		var dly := 0.15 * i
		get_tree().create_timer(dly).timeout.connect(func(): arena.fx.ring(position + Vector2(0, -90), GOLD if i % 2 == 0 else TEAL))
	if n == 2:
		arena.super_flash(self, "PHASE 2: POWER VACUUM")
		arena.callout("ONE FROM EACH OF YOU. AS IT WAS TAKEN FROM ME.", GOLD, 3.0)
		_revoke()
		atk_gap = Vector2(1.7, 2.7)
	else:
		arena.super_flash(self, "PHASE 3: THE SCHOOL IS HIS BODY")
		for r in revoked:
			if is_instance_valid(r[0]):
				r[0].locked_buttons.erase(r[1])
		revoked.clear()
		vacuum = false
		arena.callout("THIS SCHOOL IS THE ONLY HOUSE I HAVE LEFT.", GOLD, 3.0)
		arena.callout("POWERS RETURN... THE SCHOOL REMEMBERS", GOLD, 1.8)
		var h1 = add_hz("blackboard_hands")
		h1.interval = 3.6
		var h2 = add_hz("corridor_mouths")
		h2.interval = 4.8
		var h3 = add_hz("bell_toll")
		h3.interval = 11.0
		var party: Array = Game.state.get("party", [])
		var roster: Array = Game.state.get("roster", [])
		if "tech" in party or "tech" in roster:
			add_hz("cctv_spotter")
			arena.callout("NEEL: I'M IN THE CCTV ROOM. WATCH MY ARROWS.", Color("40e0ff"), 2.0)
		atk_gap = Vector2(1.5, 2.4)
	get_tree().create_timer(1.5).timeout.connect(func(): force_frame = "" if not done else force_frame)


func hud_text() -> String:
	if interlude:
		return "THE COUNTER READS..."
	match phase_n:
		1: return "HE KNOWS YOUR MOVES" + ((": " + ", ".join(fav)) if not fav.is_empty() else "")  # was "THE TEACHER'S PET", which read as his name
		2: return "POWER VACUUM"
	return "THE SCHOOL IS HIS BODY"


func pose_frame() -> String:
	if force_frame != "":
		return force_frame
	if state in ["knockdown", "ko"] and on_ground:
		return "kneel"
	if move == null and state == "idle" and flinch_t <= 0.0 and Sprites.has_frame(id, "idle2"):  # idle loop ~4 fps: idle idle2 idle3 idle2
		var f: String = ["idle", "idle2", "idle3", "idle2"][int(anim_t * 2.0) % 4]  # held poses, ~0.5 s each
		return f if Sprites.has_frame(id, f) else "idle"
	if state == "walk" and move == null and vel.x * facing < -10.0 and Sprites.has_frame(id, "backstep"):  # retreating
		return "backstep"
	return ""


# ------------------------------------------------------------------ immortality / counters
func on_before_hit(att, mv: Dictionary) -> bool:
	if done:
		return false
	if phase_n == 1 and att != null and "team" in att and att.team == 0 and counter_cd <= 0.0 and move == null and state in ["idle", "walk"] and trans_t <= 0.0:
		var nm: String = mv.get("name", "")
		if nm in fav:
			counter_cd = 4.0
			_counter(att, nm)
			return false
	return true


## He CATCHES the blow (counter frame), a balloon reads "I'VE SEEN THIS ONE.", then punishes (bash).
func _counter(att, nm: String) -> void:
	facing = 1 if att.position.x > position.x else -1
	balloon_txt = "I'VE SEEN THIS ONE."
	balloon_t = 1.3
	var palm := position + pxa(300, -390) * unit * Vector2(facing, 1)
	arena.hitstop_frames(10)
	arena.fx.word(palm, "CAUGHT!", Color("ff6040"), 26)
	arena.fx.ring(palm, GOLD)
	arena.stamp("SEEN IT: %s" % nm, position + Vector2(facing * 40, -170), Art.RED, 0.9, 12)
	Sfx.play("block", -2.0, 0.7)
	var near: bool = absf(att.position.x - position.x) < 170.0
	if near:
		att.freeze(0.62)
	var mvx := _counter_move()
	if not near:  # a projectile: he snatches it and fires it back
		mvx = mk("RETURN TO SENDER", 0.45, 0.05, 0.45, 0, Rect2(), Vector2.ZERO, 0, 2,
			{"frames": {"wind": "counter", "strike": "bow_fire"}, "no_warn": true, "on_active_start": func(): _arrows(1, 700.0)})
	start_move(mvx)


func _counter_move() -> Dictionary:
	return mk("RECORDING COUNTER", 0.55, 0.14, 0.5, 130, pxr(60, -700, 420, -300), Vector2(320, -280), 0.7, 3,
		{"frames": {"wind": "counter", "strike": "bash"}, "anim": "swing", "knockdown": true, "no_warn": true, "lunge": Vector2(60, 0), "armor": 9, "unblockable": true})


func take_hit(att, mv: Dictionary, dmg: float, dir: float) -> void:
	if done:
		return
	if interlude:
		var kill: bool = mv.get("full_marks", false) or mv.get("cuts_immortal", false)
		if kill or interlude_t > 25.0:
			_finish(att)
		else:
			hit_flash = 0.08
			arena.stamp("NOT ENOUGH", position + Vector2(0, -170), GOLD, 0.6, 8)
		return
	super.take_hit(att, mv, dmg, dir)
	var low := max_hp * 0.10
	if hp <= max_hp * 0.3 and not warned:  # say the rule before the moment, not during it
		warned = true
		arena.callout("HE CANNOT FALL. ONLY ADI'S FULL MARKS ENDS HIM.", GOLD, 3.0)
	if hp <= low:
		hp = low
		_start_interlude()
	hp = maxf(hp, 1.0)


func get_damage_mult(target) -> float:
	var m: float = super.get_damage_mult(target)
	if target != null and target == marked and mark_t > 0.0:
		m *= 1.4
	return m


func _start_interlude() -> void:
	if Game.cli.has("ailog"):
		print("BOSS interlude t=%.1f phase=%d" % [arena.t, phase_n])
	interlude = true
	interlude_done = true
	interlude_t = 0.0
	pend = null
	aiming = false
	atk_gap = Vector2(2.6, 3.8)
	arena.hitstop_frames(45)
	arena.darken = 1.0
	arena.screen_flash(0.8, GOLD)
	arena.callout("THE COUNTER IS READING 5000 YEARS OF DEBT", GOLD, 3.5)
	arena.shake_screen(10.0)
	arena.cam_punch(position + Vector2(0, -90), 1.5, 1.2)
	force_frame = "roar"
	get_tree().create_timer(1.4).timeout.connect(func(): force_frame = "" if not done else force_frame)
	Sfx.play("super")
	var tm = arena.teams[0]
	var hero = null
	for m in tm.members:
		m.locked_buttons.clear()
		if m.id == "hero" and m.hp > 0.0:
			hero = m
	if hero:
		if hero.has_method("grant_full_marks"):
			hero.grant_full_marks()
		if hero.state == "bench" and not tm.active.is_empty() and tm.active[0].state != "ko":
			tm.gaze_locked = 0.0
			arena._do_tag(tm, tm.active[0], hero, false)
		arena.callout("ADI: FULL MARKS... PRESS %s NOW!" % preload("res://scripts/fight/tips.gd").key_of("super"), Color.WHITE, 3.0)


func _finish(_att) -> void:
	if Game.cli.has("ailog"):
		print("BOSS finish (FULL MARKS, kneel) t=%.1f" % arena.t)
	if Game.cli.has("bossfin"):  # dev: --bossfin=t1,t2 shoots after the scripted finish instead of --bossshot
		Game.cli["bossshot"] = Game.cli["bossfin"]
		_bs_t = 0.0
		_bs_i = 0
	done = true
	passed = true
	interlude = false
	hp = 1.0
	move = null
	pend = null
	aiming = false
	state = "idle"
	vel = Vector2.ZERO
	force_frame = "kneel"
	arena.darken = 0.0
	arena.hitstop_frames(40)
	arena.screen_flash(1.0, Color("fff0a0"))
	arena.shake_screen(14.0)
	arena.impact(position + Vector2(0, -90), GOLD)
	arena.cam_punch(position + Vector2(0, -80), 1.5, 1.6)
	arena.add_fx({"type": "crack", "pos": position + Vector2(0, -120), "life": 1.8, "col": GOLD})
	Sfx.play("ko")
	arena.slow_fade(1.6, 2.6)  # he falls to his knees; then only a slow fade
	invuln = 99.0
	var pst = get_node_or_null("/root/Post")
	if pst:
		pst.tone("none")
	arena.finish(true)


# ------------------------------------------------------------------ phase 2: power vacuum
func _revoke() -> void:
	var ms: Array = arena.teams[0].members.filter(func(m): return m.hp > 0.0)
	ms.sort_custom(func(a, b): return a.max_hp > b.max_hp)
	var btns := ["special", "super"]
	for i in mini(ms.size(), 2):
		var f = ms[i]
		f.locked_buttons.append(btns[i])
		revoked.append([f, btns[i]])
		arena.callout("%s'S %s: REVOKED!" % [f.display_name, String(btns[i]).to_upper()], Color("ff4060"), 1.6)
		arena.stamp("REVOKED", f.position + Vector2(0, -75), Art.RED, 1.6, 12)
		var p0: Vector2 = f.position + Vector2(0, -90)
		arena.add_fx({"life": 1.1, "draw": func(c, _fx, k): _rip_fx(c, k, p0)})
	vacuum = true
	revoke_t = 3.5


func _rip_fx(c: CanvasItem, k: float, p: Vector2) -> void:
	var tex: Texture2D = Sprites.image("res://assets/props/report_card.png")
	if tex == null:
		return
	var ts := tex.get_size()
	var sc := 58.0 / ts.y
	var a := 1.0 - k * k
	for side in [-1.0, 1.0]:
		var off := Vector2(side * (3.0 + 46.0 * k), -50.0 * k + 150.0 * k * k)
		c.draw_set_transform(p + off, side * 1.0 * k, Vector2(sc, sc))
		c.draw_texture_rect_region(tex, Rect2(-ts.x * 0.25, -ts.y * 0.5, ts.x * 0.5, ts.y), Rect2(0.0 if side < 0.0 else ts.x * 0.5, 0.0, ts.x * 0.5, ts.y), Color(1, 1, 1, a))
	c.draw_set_transform(Vector2.ZERO)
	for i in 6:
		var ang := TAU * i / 6.0 + 0.4
		c.draw_line(p + Vector2.from_angle(ang) * (10.0 + 40.0 * k), p + Vector2.from_angle(ang) * (16.0 + 54.0 * k), Color(1.0, 0.3, 0.3, a), 2.0)


func _flame_burn() -> void:
	if revoked.is_empty() or not Game.flag("flame"):
		return
	var r: Array = revoked.pop_front()
	if is_instance_valid(r[0]):
		r[0].locked_buttons.erase(r[1])
		arena.callout("THE PRINCIPAL'S FLAME BURNS THROUGH!", Color("ff8030"), 2.0)
		arena.callout("PA: Rule six. Ignore rule four.", Color("bfe0ff"), 2.6)
		arena.screen_flash(0.6, Color("ff8030"))
		var f = r[0]
		arena.fx.ring(f.position + Vector2(0, -30), Color("ff8030"))
		arena.add_fx({"life": 1.2, "draw": _flame_fx.bind(f)})
		Sfx.play("blast", -4.0)


func _flame_fx(c, _fx, k: float, f) -> void:
	if not is_instance_valid(f):
		return
	for i in 4:
		fx_frame(c, "fire", f.position + Vector2((i - 1.5) * 16.0, -30.0 - 40.0 * k), 56.0 * (1.0 - k * 0.5), k + i * 0.1, 14.0, Color(1, 1, 1, 1.0 - k))


# ------------------------------------------------------------------ attacks
func pick_attack():
	if done or trans_t > 0.0:
		return null
	var r := randf()
	var e = enemy()
	var far: bool = e != null and absf(e.position.x - position.x) > 190.0
	var ddx: float = absf(e.position.x - position.x) if e != null else 0.0
	var r2 := randf()  ## separate roll: the old kit's odds below stay untouched
	if ddx > 220.0 and leap_cd <= 0.0 and r2 < (0.3 if phase_n == 1 else 0.42):
		leap_cd = 5.0
		return _mv("MAHARATHI LEAP")
	if ddx < 280.0 and r2 > 0.78:
		return _mv("VAJRA FIST")
	var close: bool = e != null and absf(e.position.x - position.x) < 120.0
	if phase_n >= 2 and drishti_cd <= 0.0 and marked == null:
		drishti_cd = 14.0
		return _mv("GURU-DRISHTI")
	if phase_n >= 2 and not interlude and brahma_cd <= 0.0:
		brahma_cd = 17.0 - phase_n * 2.0
		return _mv("BRAHMASHIRSHA")
	if phase_n >= 2 and r < 0.22:
		return _mv("ARROW RAIN")
	if phase_n >= 2 and close and r < 0.45:
		return _mv("BELL-STOMP")
	if far or r < 0.4:
		return _mv("ARROW VOLLEY")
	if r < 0.75:
		return _mv("BOW BASH")
	return _mv("BOW SWEEP")


func debug_move(nm: String) -> Dictionary:
	if nm == "RECORDING COUNTER":
		balloon_txt = "I'VE SEEN THIS ONE."
		balloon_t = 1.3
		return _counter_move()
	return _mv(nm)


func _fr(nm: String, fb: String) -> String:
	return nm if Sprites.has_frame(id, nm) else fb


func _mv(nm: String) -> Dictionary:
	match nm:
		"VAJRA FIST":  # Hulk-strong punch: slow draw-back, 240-unit charge, one huge straight blow
			return mk("VAJRA FIST", 0.7, 0.18, 0.8, 170, pxr(100, -650, 620, -260), Vector2(640, -240), 0.9, 3,
				{"frames": {"wind": _fr("punch_wind", "counter"), "strike": _fr("punch", "bash")}, "anim": "swing", "knockdown": true,
				"on_update": func(_d): _fist_update(), "on_active_start": func(): _fist_start(), "on_hit": func(def, _dm): _fist_hit(def)})
		"MAHARATHI LEAP":  # jumps off the top of the screen, crashes down on where the target stood
			return mk("MAHARATHI LEAP", LEAP_CROUCH + LEAP_AIR, 0.25, 0.6, 150, Rect2(-110, -90, 220, 100), Vector2(120, -420), 0.8, 3,
				{"no_warn": true, "anim": "cast", "knockdown": true, "frames": {"wind": _fr("punch_wind", "stomp"), "strike": "stomp"},
				"on_start": func(): _leap_start(), "on_update": func(_d): _leap_update(), "on_active_start": func(): _leap_land(), "on_end": func(): _leap_end()})
		"GURU-DRISHTI":
			return mk("GURU-DRISHTI", 0.8, 0.1, 0.5, 0, Rect2(), Vector2.ZERO, 0, 1,
				{"no_warn": true, "callout": "GURU-DRISHTI...", "frames": {"wind": "idle", "strike": "roar"}, "anim": "cast", "on_active_start": func(): _drishti()})
		"BRAHMASHIRSHA":
			return mk("BRAHMASHIRSHA", 2.0, 0.25, 1.2, 0, Rect2(), Vector2.ZERO, 0, 3,
				{"no_warn": true, "anim": "cast", "frames": {"wind": "brahma_wind", "strike": "brahma"}, "on_start": func(): _aim_start(), "on_active_start": func(): _brahma(),
				"on_end": func(): _brahma_end()})
		"ARROW RAIN":
			return mk("ARROW RAIN", 1.0, 0.3, 0.6, 0, Rect2(), Vector2.ZERO, 0, 2,
				{"no_warn": true, "anim": "cast", "frames": {"wind": "rain_wind", "strike": "rain"}, "on_start": func(): _rain_warn(), "on_active_start": func(): _rain()})
		"BELL-STOMP":
			return mk("BELL-STOMP", 0.65, 0.18, 0.55, 0, Rect2(), Vector2.ZERO, 0, 2,
				{"anim": "cast", "frames": {"wind": "stomp", "strike": "roar"}, "on_active_start": func(): _stomp()})
		"ARROW VOLLEY":
			return mk("ARROW VOLLEY", 0.6, 0.1, 0.55, 0, Rect2(), Vector2.ZERO, 0, 1,
				{"no_warn": true, "anim": "cast", "frames": {"wind": "bow_wind", "strike": "bow_fire"}, "on_active_start": func(): _arrows(2 if phase_n == 1 else 3, 640.0)})
		"BOW BASH":
			return mk("BOW BASH", 0.5, 0.16, 0.6, 140, pxr(60, -700, 420, -300), Vector2(300, -260), 0.6, 3,
				{"frames": {"strike": "bash"}, "anim": "swing", "knockdown": true, "lunge": Vector2(110, 0)})
	return mk("BOW SWEEP", 0.5, 0.16, 0.6, 110, pxr(-30, -270, 430, -30), Vector2(280, -240), 0.55, 2,
		{"guard": "low", "frames": {"wind": "kneel", "strike": "kneel"}, "anim": "sweep", "knockdown": true})


func _fist_update() -> void:
	var t := move_t
	vel.x = 600.0 * facing if (t >= 0.3 and t < 0.7) else 0.0  # 0.4 s x 600 = 240 units
	force_frame = "" if t < 0.7 else force_frame


func _fist_pos() -> Vector2:
	return position + pxa(480, -470) * unit * Vector2(facing, 1)


func _fist_start() -> void:
	vel.x = 0.0
	arena.fx.ring(_fist_pos(), TEAL)
	arena.dust(Vector2(position.x, arena.FLOOR_Y), 8)
	Sfx.play("whoosh_heavy", -2.0, 0.7)


func _fist_hit(def) -> void:
	var fp := _fist_pos()
	arena.shake_screen(16.0)
	arena.hitstop_frames(9)
	arena.cam_punch(fp, 1.4, 0.55)
	arena.fx.shockwave(Vector2(fp.x, arena.FLOOR_Y))
	arena.fx.ring(fp, TEAL)
	arena.fx.ring(fp, GOLD)
	arena.fx.word(fp + Vector2(0, -40), "VAJRA!!", GOLD, 40, {"dir": facing})
	Sfx.play("hit3", 0.0, 0.7)


func _leap_start() -> void:
	var e = enemy()
	leap_x0 = position.x
	leap_tx = clampf(e.position.x if e else position.x, 70.0, 570.0)
	leap_on = true
	leap_u = 0.0
	arena.cam_punch(Vector2(leap_tx, 190.0), 1.0, LEAP_CROUCH + LEAP_AIR)  # the camera follows fighters' y: pin it so the ground marker stays in frame
	Sfx.play("whoosh_heavy", -2.0, 0.6)


func _leap_update() -> void:
	var t := move_t
	vel = Vector2.ZERO
	if t < LEAP_CROUCH:
		force_frame = _fr("punch_wind", "stomp")
		return
	if t >= LEAP_CROUCH + LEAP_AIR:
		return
	var u := (t - LEAP_CROUCH) / LEAP_AIR
	leap_u = u
	force_frame = _fr("leap", "roar")
	var h: float
	if u < 0.45:
		h = LEAP_H * sin(u / 0.45 * PI * 0.5)
	else:
		var q := (u - 0.45) / 0.55
		h = LEAP_H * (1.0 - q * q)
	position.x = lerpf(leap_x0, leap_tx, smoothstep(0.05, 0.8, u))
	position.y = arena.FLOOR_Y - h
	on_ground = false
	if h > 140.0:
		invuln = maxf(invuln, 0.1)  # off the top of the screen: nothing on the ground can touch him


func _leap_land() -> void:
	position = Vector2(leap_tx, arena.FLOOR_Y)
	vel = Vector2.ZERO
	on_ground = true
	leap_on = false
	force_frame = "stomp" if Sprites.has_frame(id, "stomp") else ""
	var fl := Vector2(position.x, arena.FLOOR_Y)
	_stomp()
	arena.shake_screen(18.0)
	arena.dust(position, 16)
	arena.fx.ring(fl + Vector2(0, -6), TEAL)
	arena.fx.ring(fl + Vector2(0, -6), GOLD)
	arena.fx.crack(fl, GOLD)
	arena.fx.word(fl + Vector2(0, -90), "MAHARATHI!!", TEAL, 36)
	Sfx.play("blast", -2.0, 0.6)


func _leap_end() -> void:
	leap_on = false
	force_frame = ""
	if position.y < arena.FLOOR_Y and not on_ground:
		position.y = arena.FLOOR_Y  # ponytail: only reached if the move was cut short mid-air (phase change)


func _bow_pos(px := Vector2(330, -505)) -> Vector2:
	return position + pxa(px.x, px.y) * unit * Vector2(facing, 1)


func _arrows(n: int, spd: float) -> void:
	var from := _bow_pos()
	var base := look_at_foe(from)
	for i in n:
		fire(from, base.rotated((i - (n - 1) * 0.5) * 0.15) * spd, {"size": Vector2(40, 12), "dmg": 72.0, "kb": Vector2(160, -140), "life": 1.7, "color": TEAL,
			"draw_fn": _arrow_draw, "shape": "none", "tier": 2})
	arena.fx.ring(from, TEAL)
	arena.fx.bolt(from, from + base * 40.0, TEAL)
	Sfx.play("whoosh", -3.0, 1.3)


## arrow_teal prop + a teal trail
func _arrow_draw(p) -> void:
	var a: float = p.vel.angle()
	p.draw_set_transform(Vector2.ZERO, a)
	for i in 3:
		p.draw_line(Vector2(-10.0 - i * 4.0, 0), Vector2(-70.0 - i * 16.0, (i - 1) * 3.0), Color(0.2, 0.9, 0.8, 0.5 - i * 0.14), 7.0 - i * 2.0)
	p.draw_line(Vector2(-6, 0), Vector2(-56, 0), Color(0.8, 1.0, 1.0, 0.8), 2.0)
	p.draw_set_transform(Vector2.ZERO)
	draw_prop(p, "arrow_teal", 66.0)


func _aim_start() -> void:
	aiming = true
	aim_lock = false
	charge_t = 0.0
	arena.callout("BRAHMASHIRSHA!", GOLD, 2.0)
	arena.screen_flash(0.4, GOLD)
	Sfx.play("super", -4.0)


func _brahma() -> void:
	aiming = false
	var from := Vector2(position.x + facing * 80.0, position.y - 123.0)
	var by: float = aim_y
	var p = fire(Vector2(from.x - facing * 260.0, by), Vector2(facing * 950.0, 0.0), {"size": Vector2(560, 60), "dmg": 320.0, "kb": Vector2(460, -320), "life": 1.5, "tier": 3,
		"knockdown": true, "draw_fn": _beam_draw, "hits_left": 99, "multi_gap": 9.0, "clash": false, "unblockable": true, "shape": "none"})
	p.hitstun = 0.8
	arena.shake_screen(14.0)
	arena.screen_flash(0.8, Color("c8fff0"))
	arena.cam_punch(Vector2(position.x + facing * 120.0, by), 1.35, 0.5)
	arena.fx.shockwave(Vector2(from.x, arena.FLOOR_Y))
	arena.darken = 0.0
	Sfx.play("blast", 0.0, 0.6)
	Sfx.play("super", -6.0, 0.7)


func _brahma_end() -> void:
	aiming = false
	charge_t = 0.0


func _beam_draw(p) -> void:
	var s: float = signf(p.vel.x)
	var L := 280.0
	p.draw_set_transform(Vector2.ZERO, 0.0, Vector2(s, 1.0))
	var tt: float = p.t
	# the body fades out toward the tail (8 slices), the head is a bright arrowhead
	var n := 8
	for i in n:
		var x0 := -L + i * (2.0 * L - 70.0) / n
		var x1 := -L + (i + 1) * (2.0 * L - 70.0) / n
		var a := float(i + 1) / n
		var wg := 30.0 + 4.0 * a
		var wc := 18.0 + 2.0 * a
		p.draw_colored_polygon(PackedVector2Array([Vector2(x0, -wg), Vector2(x1, -wg), Vector2(x1, wg), Vector2(x0, wg)]), Color(0.1, 0.8, 0.7, 0.28 * a))
		p.draw_colored_polygon(PackedVector2Array([Vector2(x0, -wc), Vector2(x1, -wc), Vector2(x1, wc), Vector2(x0, wc)]), Color(0.3, 0.95, 0.85, 0.55 * a))
		p.draw_colored_polygon(PackedVector2Array([Vector2(x0, -9), Vector2(x1, -9), Vector2(x1, 9), Vector2(x0, 9)]), Color(0.9, 1.0, 0.98, 0.95 * a))
	p.draw_colored_polygon(PackedVector2Array([Vector2(L - 70, -34), Vector2(L + 10, 0), Vector2(L - 70, 34)]), Color(0.2, 0.9, 0.8, 0.5))
	p.draw_colored_polygon(PackedVector2Array([Vector2(L - 70, -20), Vector2(L, 0), Vector2(L - 70, 20)]), Color(0.9, 1.0, 0.98, 0.95))
	for i in 7:
		var y := sin(tt * 40.0 + i * 1.9) * 24.0
		p.draw_line(Vector2(-L + i * 70.0, y), Vector2(-L + i * 70.0 - 60.0, y * 1.4), Color(0.5, 1.0, 0.9, 0.7), 3.0)
	fx_frame(p, "teal_burst", Vector2(L - 20.0, 0), 130.0, tt, 16.0)
	_peacock_eye(p, Vector2(L - 6.0, 0), 20.0)
	p.draw_set_transform(Vector2.ZERO)


## Peacock-feather eye motif (teal/blue/gold concentric).
static func _peacock_eye(c: CanvasItem, p: Vector2, r: float, a := 1.0) -> void:
	Ink.dot(c, p, r + 2.0, Color(0.03, 0.05, 0.1, a))
	Ink.dot(c, p, r, Color(0.1, 0.6, 0.5, a))
	Ink.dot(c, p, r * 0.7, Color(0.15, 0.3, 0.8, a))
	Ink.dot(c, p, r * 0.42, Color(0.2, 0.85, 0.75, a))
	Ink.dot(c, p, r * 0.2, Color(1.0, 0.82, 0.3, a))


func _rain_warn() -> void:
	rain_marks.clear()
	var e = enemy()
	var cx: float = e.position.x if e else 320.0
	for i in 6:
		rain_marks.append({"x": clampf(cx + (i - 2.5) * 62.0 + randf_range(-14, 14), 30.0, 610.0), "t": -i * 0.09, "fired": false})
	Sfx.play("whoosh", -6.0, 0.6)


func _rain() -> void:
	# the first arrow streaks upward from the bow, the rest fall on the markers
	var up := _bow_pos(Vector2(255, -770))
	var fcz := facing
	arena.add_fx({"life": 0.45, "draw": func(c, _fx, k):
		var pp: Vector2 = up + Vector2(fcz * 40.0 * k, -520.0 * k * k)
		c.draw_line(pp, pp + Vector2(-fcz * 14.0 * k, 70.0), Color(0.2, 0.9, 0.8, 0.6 * (1.0 - k)), 5.0)
		Ink.dot(c, pp, 5.0 * (1.0 - k), Color.WHITE)})
	arena.fx.ring(up, TEAL)
	Sfx.play("whoosh", -3.0, 1.6)
	for m in rain_marks:
		m["t"] = minf(m["t"], 0.0) - 0.15  # falls after the upward arrow
		m["go"] = true


func _stomp() -> void:
	arena.shake_screen(10.0)
	arena.dust(position, 10)
	arena.cam_punch(position + Vector2(0, -40), 1.3, 0.35)
	var fl := Vector2(position.x, arena.FLOOR_Y)
	arena.fx.shockwave(fl)
	arena.fx.word(fl + Vector2(0, -50), "BONG!", GOLD, 30)
	for s in [-1.0, 1.0]:
		fire(position + Vector2(s * 40.0, -20), Vector2(s * 290.0, 0), {"size": Vector2(34, 40), "dmg": 80.0, "kb": Vector2(200, -300), "life": 2.2, "color": GOLD,
			"tier": 2, "draw_fn": _wave_draw, "shape": "none"})
	Sfx.play("bell", -2.0, 0.6)


func _wave_draw(p) -> void:
	var s: float = signf(p.vel.x)
	p.draw_set_transform(Vector2.ZERO, 0.0, Vector2(s, 1.0))
	var f := sin(p.t * 24.0) * 3.0
	var crest := PackedVector2Array([Vector2(-22, 20), Vector2(-14, -4), Vector2(6, -26 - f), Vector2(18, -6), Vector2(24, 20)])
	Ink.poly(p, crest, Color(0.1, 0.8, 0.7, 0.85), 1.5)
	Ink.poly(p, PackedVector2Array([Vector2(-12, 20), Vector2(-4, 2), Vector2(6, -14), Vector2(12, 2), Vector2(16, 20)]), Color(1.0, 0.85, 0.35, 0.95), 0.0)
	_peacock_eye(p, Vector2(2, 6), 7.0)
	p.draw_set_transform(Vector2.ZERO)


func _drishti() -> void:
	var fs := foes()
	if fs.is_empty():
		return
	marked = fs.pick_random()
	mark_t = 8.0
	marked.add_buff("marked", 8.0)
	balloon_txt = "I SEE YOUR WEAKNESS."
	balloon_t = 1.6
	arena.callout("GURU-DRISHTI: %s IS MARKED" % marked.display_name, Color("ff4060"), 1.6)
	arena.add_fx({"life": 8.0, "draw": _mark_fx.bind(marked)})


func _mark_fx(c, _fx, k: float, f) -> void:
	if not is_instance_valid(f) or f != marked or mark_t <= 0.0:
		return
	var p: Vector2 = f.position + Vector2(0, -f.body.y - 26.0)
	_peacock_eye(c, p, 11.0)
	Ink.dot(c, p + Vector2(sin(k * 40.0) * 2.0, 0), 3.0, Color("ff2040"))
	for i in 8:
		var ang := TAU * i / 8.0 + k * 4.0
		c.draw_line(p + Vector2.from_angle(ang) * 14.0, p + Vector2.from_angle(ang) * (20.0 + 3.0 * sin(k * 50.0 + i)), Color(1.0, 0.2, 0.3, 0.8), 2.0)
	c.draw_arc(f.position + Vector2(0, -f.body.y * 0.5), f.body.y * 0.7, 0, TAU, 24, Color(1, 0.2, 0.3, 0.5 + 0.3 * sin(k * 60.0)), 2.0)
	Ink.letter(c, p + Vector2(0, -20), "GURU-DRISHTI", 9.0, Color("ff4060"), {"align": 1, "outline": 2.0})


# ------------------------------------------------------------------ per-frame
func boss_process(d: float) -> void:
	counter_cd = maxf(0.0, counter_cd - d)
	trans_t = maxf(0.0, trans_t - d)
	leap_cd = maxf(0.0, leap_cd - d)
	if leap_on and move == null:  # move was cancelled (phase change): drop out of the air
		leap_on = false
	balloon_t = maxf(0.0, balloon_t - d)
	if trans_t > 0.0:
		pend = null
		atk_t = maxf(atk_t, 0.6)
	if not interlude and not done:
		drishti_cd -= d
		brahma_cd -= d
	mark_t -= d
	if mark_t <= 0.0:
		marked = null
	wound_pulse += d
	hp = maxf(hp, 1.0)
	if phase_n == 1:
		fav_t -= d
		if fav_t <= 0.0:
			fav_t = 3.0
			var ms: Dictionary = Game.state.get("move_stats", {})
			var arr: Array = []
			for k in ms:
				if int(ms[k]) >= 3:
					arr.append(k)
			arr.sort_custom(func(a, b): return int(ms[a]) > int(ms[b]))
			fav = arr.slice(0, 3)
	if revoke_t > -50.0:
		revoke_t -= d
		if revoke_t <= 0.0:
			revoke_t = -100.0
			_flame_burn()
	if interlude:
		interlude_t += d
		arena.darken = maxf(arena.darken, 0.55)
		if interlude_t > 30.0 and not done:  # fallback: nobody landed a hit (no hero / AI stalled) - never soft-lock
			_finish(null)
	if aiming:
		charge_t = minf(1.0, charge_t + d / 1.8)
		arena.darken = lerpf(arena.darken, 0.7, minf(1.0, d * 3.0))
		if not aim_lock:
			var e = enemy()
			if e:
				aim_y = e.position.y - 28.0
			if move != null and move_t >= float(move.get("startup", 1.8)) - 0.45:
				aim_lock = true
				Sfx.play("confirm", -4.0, 0.6)
	elif not interlude and arena.darken > 0.0:
		arena.darken = maxf(0.0, arena.darken - d * 2.0)
	# arrow rain: markers count down and release their arrow
	for m in rain_marks:
		m["t"] += d
		if m.get("go", false) and not m["fired"] and m["t"] >= 0.45:
			m["fired"] = true
			fire(Vector2(m["x"], -30), Vector2(0, 600), {"size": Vector2(14, 40), "dmg": 70.0, "kb": Vector2(100, -220), "life": 1.2, "color": TEAL, "draw_fn": _arrow_draw,
				"shape": "none", "tier": 2})
	rain_marks = rain_marks.filter(func(m): return not m["fired"] or m["t"] < 1.0)


# ------------------------------------------------------------------ art (sprites via the rig; this is the overlay)
func _L(w: Vector2) -> Vector2:
	return (w - position) / unit


func _forehead() -> Vector2:
	var fn := String(get_rig()._fname)
	var px: Vector2 = FOREHEAD.get(fn, FOREHEAD["idle"])
	return Vector2(px.x * facing, px.y) * UPP_PX * draw_scale


var _gl: Node2D = null
var _gl_key := []


## The ground glow never changes shape: its own layer, redrawn only when the phase / leap / unit changes.
func _extra_layers() -> void:
	if _gl == null:
		_gl = Node2D.new()
		_gl.name = "Glow"
		add_child(_gl)
		_gl.draw.connect(func():
			if not leap_on and state != "bench":
				_gl.draw_set_transform(Vector2.ZERO, 0.0, Vector2(unit, unit))
				Ink.blob(_gl, Vector2(0, -2), 70.0, 9.0, Color(0.1, 0.9, 0.75, 0.10 + 0.04 * phase_n), 0.0, 4)
				_gl.draw_set_transform(Vector2.ZERO))
	var key := [leap_on, phase_n, unit, state == "bench"]
	if key != _gl_key:
		_gl_key = key
		_gl.queue_redraw()


func draw_extra() -> void:
	super()
	var t := anim_t
	var fh := _forehead()
	# ground glow lives on its own layer (_extra_layers)
	if leap_on:  # MAHARATHI LEAP landing marker: shadow oval + shrinking warning ring at the spot he will crash into
		var mx: float = (leap_tx - position.x) / unit
		var my: float = (arena.FLOOR_Y - position.y) / unit
		var k := clampf(leap_u, 0.0, 1.0)
		var rr := lerpf(80.0, 32.0, k)
		var pl := 0.6 + 0.4 * absf(sin(t * 16.0))
		Ink.oval(self, Vector2(mx, my - 1.0), rr, rr * 0.28, Color(0.0, 0.0, 0.0, 0.25 + 0.3 * k))
		Ink.oval(self, Vector2(mx, my - 1.0), rr * 0.7, rr * 0.2, Color(1.0, 0.25, 0.25, 0.18 + 0.25 * k * pl))
		for rf in [1.0, 0.6]:  # flattened ring (draw_polyline: no polygon fill)
			var pts := PackedVector2Array()
			for i in 29:
				pts.append(Vector2(mx + cos(TAU * i / 28.0) * rr * rf, my - 1.0 + sin(TAU * i / 28.0) * rr * rf * 0.28))
			draw_polyline(pts, Color(1.0, 0.3, 0.3, 0.9) if rf == 1.0 else Color(1.0, 0.85, 0.3, 0.8), 4.0 if rf == 1.0 else 2.0)
		ltr(Vector2(mx, my - 30.0), "!", 16.0, Color(1.0, 0.3, 0.3, 0.7 + 0.3 * pl), {"align": 1, "outline": 2.0})
	# floating peacock eyes (phase 2+)
	if phase_n >= 2 or interlude:
		for i in 5:
			var a := t * 0.9 + i * TAU / 5.0
			_peacock_eye(self, Vector2(cos(a) * 90.0, -90.0 + sin(a) * 46.0), 5.0 + 2.0 * sin(t * 2.0 + i), 0.55)
	# forehead wound: grows each phase; gold-white blast in the interlude
	var lvl := 0.6 + 0.35 * phase_n + (1.0 if interlude else 0.0)
	var pulse := 0.6 + 0.4 * sin(wound_pulse * 6.0)
	var wc: Color = Color(1.0, 0.95, 0.6) if interlude else Color(0.3, 1.0, 0.85)
	for i in 4:
		Ink.dot(self, fh, (3.0 + i * 4.0) * lvl * (0.8 + 0.2 * pulse), Color(wc.r, wc.g, wc.b, 0.16 - i * 0.03))
	Ink.dot(self, fh, 2.6 * lvl, Color(wc.r, wc.g, wc.b, 0.95))
	Ink.dot(self, fh, 1.2 * lvl, Color.WHITE)
	if phase_n >= 3 or interlude:
		Ink.speed_lines(self, fh, 5.0 * lvl, 16.0 * lvl, 7, Color(wc.r, wc.g, wc.b, 0.6), int(t * 8.0), 1.2)
	if vacuum:
		for i in 3:
			draw_arc(Vector2(0, -80), 60.0 + i * 16.0, t * 3.0 + i * 2.0, t * 3.0 + i * 2.0 + 1.6, 10, Color(0.3, 0.9, 1.0, 0.5), 2.0)
	# revoked-power report cards above the victims
	for r in revoked:
		if is_instance_valid(r[0]):
			var p := _L(r[0].position + Vector2(0, -r[0].body.y - 6.0))
			var tex: Texture2D = Sprites.image("res://assets/props/report_card.png")
			if tex:
				draw_texture_rect(tex, Rect2(p + Vector2(-9, -22), Vector2(18, 24)), false, Color(1, 1, 1, 0.9))
			ltr(p + Vector2(0, -26), "NO " + String(r[1]).to_upper(), 8.0, Color("ff4060"), {"align": 1, "outline": 2.0})
	# balloon
	if balloon_t > 0.0:
		var bp := fh + Vector2(-facing * 4.0, -44.0)
		var rc := Rect2(bp - Vector2(52, 9), Vector2(104, 17))
		Ink.balloon(self, rc, fh + Vector2(facing * 6.0, -6.0), Color.WHITE)
		ltr(bp + Vector2(0, 3), balloon_txt, 8.0, Color("1a1220"), {"align": 1})
	# Brahmashirsha: the burning blade of grass + aim lane
	if aiming:
		var hp0 := Vector2(37.0 * facing, -478.0) * UPP_PX * draw_scale  # the flame baked into brahma_wind
		var k := charge_t
		var blade := PackedVector2Array([hp0 + Vector2(-facing * 4.0, 8.0), hp0 + Vector2(0, -12.0 - 14.0 * k), hp0 + Vector2(facing * 4.0, 8.0)])
		Ink.poly(self, blade, Color("58b848"), 1.0)
		for i in 3:
			Ink.dot(self, hp0 + Vector2(0, -14.0 * k), (8.0 + i * 8.0) * (0.4 + k), Color(0.2, 1.0, 0.85, 0.28 - i * 0.07))
		fx_frame(self, "teal_burst", hp0 + Vector2(0, -10.0 * k), 14.0 + 26.0 * k, t, 14.0)
		var ly: float = (aim_y - position.y) / unit
		var col := Color(1.0, 0.25, 0.25) if aim_lock else Color(0.4, 1.0, 0.9)
		var dx := float(facing)
		var x0 := 110.0 * dx
		var x1 := 900.0 * dx
		var lane := PackedVector2Array([Vector2(x0, ly - 24.0), Vector2(x1, ly - 38.0), Vector2(x1, ly + 38.0), Vector2(x0, ly + 24.0)])
		Ink.poly(self, lane, Color(col.r, col.g, col.b, 0.10 + 0.08 * (1.0 if aim_lock else k)), 0.0)
		for i in 12:  # chevrons racing down the lane
			var cx := fposmod(i * 70.0 - t * 240.0, 840.0) * dx + 110.0 * dx
			draw_polyline(PackedVector2Array([Vector2(cx - 8.0 * dx, ly - 12.0), Vector2(cx, ly), Vector2(cx - 8.0 * dx, ly + 12.0)]), Color(col.r, col.g, col.b, 0.6), 2.0)
		draw_line(Vector2(x0, ly), Vector2(x1, ly), Color(col.r, col.g, col.b, 0.9), 3.0 if aim_lock else 1.5)
		for i in 6:
			_peacock_eye(self, Vector2(lerpf(x0, 560.0 * dx, i / 5.0), ly), 6.0, 0.6 + 0.3 * (1.0 if aim_lock else 0.0))
		ltr(Vector2(0, -190.0), "BRAHMASHIRSHA!" if not aim_lock else "JUMP!", 12.0, col, {"align": 1, "outline": 2.0})
	# arrow rain markers
	for m in rain_marks:
		var x: float = (m["x"] - position.x) / unit
		var gy: float = (arena.FLOOR_Y - position.y) / unit
		var tt: float = m["t"]
		if tt < -0.5:
			continue
		var a := 0.35 + 0.4 * absf(sin(maxf(tt, 0.0) * 14.0 + 1.0))
		Ink.blob(self, Vector2(x, gy - 1.0), 22.0, 5.0, Color(0.1, 0.9, 0.8, a * 0.5), 1.0, 7)
		_peacock_eye(self, Vector2(x, gy - 7.0), 5.0 + 1.5 * a, 0.9)
		ltr(Vector2(x, gy - 26.0), "!", 12.0, Color(1.0, 0.3, 0.3, 0.7 + 0.3 * a), {"align": 1, "outline": 2.0})
