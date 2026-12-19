extends Node2D
const InkD = preload("res://scripts/art/ink.gd")
## Base fighter. Every char/mob/boss: `extends "res://scripts/fight/fighter.gd"`.
## Origin = feet center, +y down. The arena drives update(); never use _physics_process in subclasses.
## Override anything under HOOKS. Build moves with mk(). See ARCHITECTURE.md for the move dict schema.

const Art = preload("res://scripts/art/art.gd")
const Projectile = preload("res://scripts/fight/projectile.gd")
const Rig = preload("res://scripts/art/rig.gd")
const Sprites = preload("res://scripts/art/sprites.gd")
const BASE_PATH := "res://scripts/fight/fighter.gd"
static var _legacy_cache := {}  ## script path -> bool (kit overrides draw_body)

# ---- identity / stats (set these in the subclass _init) ----
var id := "dummy"
var display_name := "DUMMY"
var color := Color("888888")
var max_hp := 1000.0
var hp := 1000.0
var walk_speed := 120.0
var jump_vel := -340.0
var gravity := 980.0
var body := Vector2(22, 50)  ## hurtbox w,h
var size := 1.0  ## art scale
var unit := 1.5  ## v2 size multiplier: scales hurtbox, move hitboxes, shoot offsets and the whole draw space. Bosses default to 1.0.
var unit_fixed := false  ## true = apply_unit() never snaps `unit` (a boss that really wants 1.5). The old `unit = 1.5001` hack still works.
var rig_tint := Color.WHITE  ## multiplies the rig colour (bankai, rage glow...). Kits set it from char_process; never touch rig.look.
var rig_alpha := 1.0  ## rig opacity (ghosting, fade-outs)
var word_set := ""  ## default sound-word theme for this attacker: myth fire chalk food slap (move["word_set"] / move["word"] override)
var dim := 0.0  ## arena sets this (0..0.4) while the stage is darkened (arena.darken); not for kits
var wide_arena := false  ## true = arena caps the camera zoom (monster bosses, edge hazards must stay visible)
var art := {}  ## opts for Art.kid
var look_id := ""  ## sprite folder / look id for the Rig ("" = id). Kits may set it in _init.
var draw_scale := 1.2  ## visual-only sprite scale on top of unit (hurtbox/hitboxes ignore it)
var custom_body := false  ## true = kit's own draw_body() always runs (otherwise sprites are drawn by the rig when art exists)
var dmg_bonus := 1.0  ## permanent damage multiplier (progression)
var meter_gain := 1.0  ## multiplier on meter gained while this fighter is point
var rig: Rig = null  ## sprite renderer (lazy, see get_rig())
var rig_anchors := {}  ## last rig anchors in draw space (scale 1, feet = origin): hand_f hand_b foot_f foot_b head chest hip mouth weapon_tip top bounds
var _prev_hand := Vector2.INF  ## world-space hand_f of the previous draw
var _smear_move = null
var _ghost_t := 0.0
var _use_rig := -1
var ai_range := 42.0  ## preferred attack distance for the default AI
var is_boss := false
var is_mob := false
var wall_bound := true  ## false = may leave the screen (bosses, flyers)
var is_minion := false  ## spawned extra: team does not need to KO it to win
var locked_buttons: Array = []  ## e.g. ["special","super"] — revoked powers (Ashwatthama P2)

# ---- runtime ----
var team := 0
var arena = null
var facing := 1
var vel := Vector2.ZERO
var on_ground := true
var state := "bench"  ## bench idle walk crouch jump attack hitstun blockstun knockdown frozen tag_in leaving ko
var state_t := 0.0
var inp := {"held": {}, "pressed": {}}
var buffer := {}
var move = null  ## current move Dictionary or null
var move_t := 0.0
var stun := 0.0
var frozen := 0.0
var invuln := 0.0
var armor := 0
var air_hits := 0
var air_special_used := false
var light_chain := 0
var is_assist := false
var tag_attack := false
var pending_knockdown := false
var pending_wallsplat := false
var hit_flash := 0.0
var squash := Vector2.ONE
var anim_t := 0.0
var disp_hp := 1000.0
var buffs := {}  ## name -> {"t": secs, "dmg": mult, "def": mult, "speed": mult, "regen": hp/s}
var last_hit_by = null

# ---- v2 runtime ----
const BUFFER_T := 8.0 / 60.0
var _unit_applied := false
var air_dashed := false
var jc_ready := false  ## a launcher connected: up = jump-cancel
var ac_i := -1  ## auto-combo route index (-1 = inactive)
var hard_kd := false  ## next knockdown cannot be teched
var kd_t := 0.0  ## seconds since landing in knockdown
var kd_tech := false
var roll_dir := 0
var pending_bounce := false
var bounce_allowed := true
var splat_allowed := true
var juggle_g := 1.0
var stun_mult := 1.0
var stun_add := 0.0
var last_tier := 0
var last_hit_low := false
var thrown_t := 0.0
var hs_victim := false  ## draw jitter during hitstop
var dhc_pending := false
var press_t := {}  ## button -> arena.t of last press
var _tap_dir := 0
var _tap_t := -9.0
var _dash_req := 0
var _dash_t := -9.0
var _ad_dir := 1
## air combo lock (DBFZ-style): after a launcher + jump-cancel the attacker homes on the victim until the route ender / a drop
var combo_target = null
var combo_lock := 0.0
var lock_hits := 0


# ================================================================ HOOKS (override these)
## btn: light heavy special taunt. dir: n f b d u (relative to facing). Return a move dict (mk()) or null.
func choose_move(btn: String, dir: String, air: bool):
	match btn:
		"light":
			if air:
				return mk("AIR JAB", 0.05, 0.08, 0.12, 40, Rect2(4, -34, 22, 16), Vector2(90, 40), 0.3, 1)
			if dir == "d":
				return mk("LOW KICK", 0.06, 0.06, 0.14, 35, Rect2(6, -12, 26, 10), Vector2(80, 0), 0.25, 1, {"pose": "low"})
			return mk("JAB", 0.05, 0.05, 0.12, 40, Rect2(8, -42, 24, 10), Vector2(90, 0), 0.25, 1)
		"heavy":
			if air:
				return mk("AIR SMASH", 0.1, 0.1, 0.2, 80, Rect2(0, -30, 28, 26), Vector2(120, 200), 0.4, 2, {"pose": "low"})
			if dir == "u":
				return mk("LAUNCHER", 0.1, 0.08, 0.3, 70, Rect2(4, -60, 24, 40), Vector2(40, -420), 0.6, 2, {"pose": "high", "knockdown": true})
			return mk("SWING", 0.12, 0.08, 0.25, 85, Rect2(6, -44, 32, 22), Vector2(220, -60), 0.4, 2)
		"special":
			return mk("SHOVE", 0.15, 0.1, 0.3, 90, Rect2(6, -44, 30, 28), Vector2(320, -120), 0.5, 2, {"lunge": Vector2(180, 0), "wallsplat": true})
		"taunt":
			return taunt_move()
	return null


func super_move():
	return mk("BIG SWING", 0.2, 0.3, 0.4, 250, Rect2(0, -60, 60, 60), Vector2(360, -260), 0.8, 3, {"multi": 3, "knockdown": true, "callout": "BIG SWING!"})


## dir: "n" normal, "d" alt (used by hero copy-assist), "super" (duo super; default = super_move()).
func assist(_dir: String):
	return mk("ASSIST", 0.15, 0.1, 0.3, 70, Rect2(6, -44, 30, 26), Vector2(240, -100), 0.5, 2, {"lunge": Vector2(260, 0)})


## Move performed when tagging in (MvC incoming attack).
func tag_in_move():
	return mk("TAG STRIKE", 0.0, 0.12, 0.2, 60, Rect2(-6, -50, 40, 50), Vector2(200, -80), 0.4, 2)


## Pair-specific duo super; null = generic (both supers).
func duo_super_move(_partner):
	return null


## Resource check for char-specific costs (charges, glucose, junk...). Spend here; return false to refuse.
func can_afford(_mv: Dictionary) -> bool:
	return true


## Speech balloons the arena shows at intro / win (kits that fake it in char_process keep working; mobs say() their own).
## Resolution order in the arena: func intro_line()/win_line() defined by a kit > var intro_line/win_line > these hooks.
func get_intro_line() -> String: return ""
func get_win_line() -> String: return ""
func setup_arena(_arena) -> void: pass  ## once, when the arena builds this fighter
func char_process(_d: float) -> void: pass  ## every tick (not during hitstop)
func on_hit_landed(_def, _dmg: float, _mv: Dictionary) -> void: pass
func on_hit_taken(_att, _dmg: float, _mv: Dictionary) -> void: pass  ## clean (unblocked) hits only
func on_blocked(_def, _mv: Dictionary) -> void: pass  ## my attack got blocked
func on_block(_att, _mv: Dictionary) -> void: pass  ## I blocked something
## Return false to negate an incoming hit (counters, decoys, dodges).
func on_before_hit(_att, _mv: Dictionary) -> bool: return true
func on_insulted(_by) -> void: pass  ## an enemy taunted me
func on_ko() -> void: pass
func draw_extra() -> void: pass  ## extra art on top of draw_body (same local space)
func hud_text() -> String: return ""  ## small status line under the HP bar
## Return {"held":{}, "pressed":{}} to override the default AI, or null.
func ai_think(_ai, _arena): return null


## Renders the fighter through the sprite rig (scale-1 draw space, feet = origin; _draw already scales by unit).
## Kits normally do NOT override this; use draw_extra() for overlays and rig_anchors for attachment points.
func draw_body() -> void:
	if _rig_body():
		_draw_rig_body()
		return
	var o: Dictionary = art.duplicate()
	if move and move.has("pose"):
		o["arm"] = move["pose"]
	Art.kid(self, Vector2.ZERO, color, facing, pose(), anim_t, size, o)


func _draw_rig_body() -> void:
	var r := get_rig()
	var a := anim()
	var opts := {"squash": squash, "flash": clampf(hit_flash / 0.08, 0.0, 1.0) * 0.4, "tint": rig_tint}
	if rig_alpha < 1.0:
		opts["alpha"] = rig_alpha
	if arena:
		opts["ground_y"] = (arena.FLOOR_Y - position.y) / unit
	if invuln > 0.0 and state not in ["tag_in", "leaving", "attack", "knockdown"] and int(anim_t * 20.0) % 2 == 0:
		opts["alpha"] = 0.55 * rig_alpha
	elif state == "frozen":
		opts["tint"] = rig_tint * Color(0.8, 0.85, 1.1)
	if state == "bench":
		return
	if a["kind"] == "attack":
		var su: float = move.get("startup", 0.05)
		var ac: float = move.get("active", 0.05)
		var pt := move_t
		if a["phase"] == "active":
			pt = move_t - su
		elif a["phase"] == "recovery":
			pt = move_t - su - ac
		r.attack(str(a["name"]), str(a["phase"]), float(a["k"]), a["target"], pt, move.get("frames", {}))
	else:
		r.pose(str(a["name"]), float(a["t"]))
	var dpos := Vector2.ZERO
	if hs_victim and arena and arena.hitstop > 0.0:
		dpos = Vector2(randf_range(-2.0, 2.0), randf_range(-1.0, 1.0)) / unit
	if arena and arena.get("impact_t") != null and arena.impact_t > 0.0:
		r.draw_silhouette(_body, dpos, facing, draw_scale, Color(0.05, 0.03, 0.08))
		rig_anchors = r.draw(_body, dpos, facing, draw_scale, {"alpha": 0.0, "shadow": false})
	else:
		rig_anchors = r.draw(_body, dpos, facing, draw_scale, opts)
	_after_draw(r, a)


func get_rig() -> Rig:
	if rig == null:
		rig = Rig.new(look_id if look_id != "" else id)
	return rig


## World position of a rig anchor ("hand_f", "head", ...). Falls back to the body centre.
func anchor_world(name: String) -> Vector2:
	var p: Vector2 = rig_anchors.get(name, Vector2(0, -body.y * 0.5 / unit))
	return position + p * unit


## True when the sprite rig draws this fighter (kit has no custom draw_body, or it has art and custom_body is off).
func _rig_body() -> bool:
	if _use_rig >= 0:
		return _use_rig == 1
	var ok := true
	if custom_body:
		ok = false
	else:
		var key: String = get_script().resource_path
		if not _legacy_cache.has(key):
			var leg := false
			var sc = get_script()
			while sc != null and sc.resource_path != BASE_PATH:
				for m in sc.get_script_method_list():
					if m["name"] == "draw_body":
						leg = true
				sc = sc.get_base_script()
			_legacy_cache[key] = leg
		if _legacy_cache[key]:
			# kit overrides draw_body with legacy Art.kid calls: still use the rig whenever real sprite art exists
			ok = str(get_rig().look.get("id", "")) != "_pilot"
	_use_rig = 1 if ok else 0
	return ok


## Smears on strike, afterimages on dashes. Called from draw_body with fresh anchors.
func _after_draw(r: Rig, a: Dictionary) -> void:
	if arena == null or arena.fx_back == null:
		return
	var hand_w := anchor_world("hand_f")
	if a["kind"] == "attack" and a["phase"] == "active" and _smear_move != move:
		_smear_move = move
		if _prev_hand != Vector2.INF and int(move.get("tier", 1)) >= 1 and not move.get("throw", false):
			var w := 12.0 + 4.0 * int(move.get("tier", 1))
			arena.fx.smear(_prev_hand, hand_w, color.lerp(Color.WHITE, 0.25), w)
	elif a["kind"] != "attack" or a["phase"] != "active":
		if state != "attack":
			_smear_move = null
	_prev_hand = hand_w
	_ghosts(r, get_process_delta_time())


## Afterimages while dashing / running / raging. Runs from the draw, or every step while the body layer is not being redrawn.
func _ghosts(r: Rig, dt: float) -> void:
	if arena == null or arena.fx_back == null:
		return
	var gst: bool = state in ["dash", "backdash", "airdash"] or has_buff("backbencher") or (state == "run")
	if gst and arena.hitstop <= 0.0:
		_ghost_t -= dt
		if _ghost_t <= 0.0:
			_ghost_t = 0.05
			var g := Rig.new(r.look)
			g._fname = r._fname
			g._off = r._off
			g._rot = r._rot
			g._squash = r._squash
			var org := position
			var fc := facing
			var un := unit
			var col := Color(color.r, color.g, color.b, 0.5)
			if has_buff("backbencher"):
				col = Color(1.0, 0.6, 0.15, 0.5)
			arena.fx_back.ghost(func(c, cl, _k): g.draw_silhouette(c, org, fc, un * draw_scale, Color(cl.r, cl.g, cl.b, cl.a * 0.55)), 0.22, col)


func get_damage_mult(target) -> float:
	var m := dmg_bonus
	for b in buffs.values():
		m *= float(b.get("dmg", 1.0))
	if target and target.has_buff("marked"):
		m *= 1.1
	return m


func get_defense_mult() -> float:
	var m := 1.0
	for b in buffs.values():
		m *= float(b.get("def", 1.0))
	return m


# ================================================================ HELPERS for subclasses
## Make a move dict. Times in seconds. hitbox relative to feet, x = forward. kb.x is along facing.
func mk(name: String, startup: float, active: float, recovery: float, dmg: float, hitbox: Rect2,
		kb: Vector2, hitstun: float, tier: int, extra := {}) -> Dictionary:
	var m := {"name": name, "startup": startup, "active": active, "recovery": recovery, "dmg": dmg,
		"hitbox": hitbox, "kb": kb, "hitstun": hitstun, "tier": tier, "blockstun": hitstun * 0.6}
	m.merge(extra, true)
	return m


func taunt_move() -> Dictionary:
	return mk("TAUNT", 0.1, 0.0, 0.6, 0, Rect2(), Vector2.ZERO, 0, 0, {"on_start": func(): arena.taunt(self)})


## Spawn a projectile. o keys = Projectile vars (vel is forward-relative: x along facing) + "offset".
func shoot(o: Dictionary) -> Node2D:
	var p = Projectile.new()
	var off: Vector2 = o.get("offset", Vector2(20, -36))
	p.position = position + Vector2(off.x * facing, off.y) * unit
	p.owner_f = self
	p.team = team
	p.color = color
	for k in o:
		if k == "offset":
			continue
		if k == "vel":
			p.vel = Vector2(o[k].x * facing, o[k].y)
		elif k in p:
			p.set(k, o[k])
	arena.add_projectile(p)
	return p


func add_buff(name: String, secs: float, data := {}) -> void:
	var d := data.duplicate()
	d["t"] = secs
	buffs[name] = d


func has_buff(name: String) -> bool:
	return buffs.has(name)


func clear_buffs() -> void:
	buffs.clear()


## Generic stun (holo principal, bribe, whistle, lecture). Hits still land.
func freeze(secs: float) -> void:
	if state in ["bench", "leaving", "ko", "tag_in"]:
		return
	move = null
	frozen = secs
	state = "frozen"
	state_t = 0.0
	vel.x = 0


func heal(amount: float) -> void:
	hp = minf(max_hp, hp + amount)


func enemy():
	return arena.nearest_enemy(self) if arena else null


func partner():
	return arena.partner_of(self) if arena else null


func apply_unit() -> void:
	if _unit_applied:
		return
	_unit_applied = true
	if is_boss and not unit_fixed and unit == 1.5:
		unit = 1.0
	body *= unit


func hurtbox() -> Rect2:
	var h := body.y
	if state == "crouch":
		h *= 0.6
	elif state == "knockdown" or state == "ko":
		h = 12.0 * unit
	return Rect2(position.x - body.x / 2.0, position.y - h, body.x, h)


func hitbox_world() -> Rect2:
	if move == null:
		return Rect2()
	var r: Rect2 = move.get("hitbox", Rect2())
	if r.size == Vector2.ZERO:
		return Rect2()
	r = Rect2(r.position * unit, r.size * unit)
	if facing < 0:
		r.position.x = -r.position.x - r.size.x
	r.position += position
	return r


func move_active() -> bool:
	if move == null:
		return false
	var su: float = move.get("startup", 0.05)
	return move_t >= su and move_t < su + float(move.get("active", 0.05))


func hittable() -> bool:
	if state == "knockdown" and on_ground:
		return false  # downed = safe (no OTG loops); wake-up invuln follows
	return state not in ["bench", "leaving", "ko", "tag_in"] and invuln <= 0.0 and visible


## Legacy pose name for Art.kid (always valid there).
func pose() -> String:
	match state:
		"attack": return "attack" if move != null and move_t >= float(move.get("startup", 0)) * 0.5 else "idle"
		"hitstun", "frozen": return "hit" if state == "hitstun" else "idle"
		"blockstun": return "block"
		"knockdown", "ko": return "ko" if on_ground else "hit"
		"jump", "tag_in", "leaving", "airdash": return "jump"
		"walk", "run", "dash", "backdash": return "walk"
		"crouch": return "crouch"
	return "idle"


## Rig contract: {"kind": "pose"|"attack", "name", "t", "phase": ""|startup|active|recovery, "k": 0..1, "target": Vector2 (forward-space, scale 1; INF = default)}
func anim() -> Dictionary:
	if state == "attack" and move != null:
		var su: float = move.get("startup", 0.05)
		var ac: float = move.get("active", 0.05)
		var rc: float = move.get("recovery", 0.1)
		if str(move.get("name", "")) == "TAUNT":
			return {"kind": "pose", "name": "taunt", "t": move_t, "phase": "", "k": 0.0, "target": Vector2.INF}
		var ph := "startup"
		var k := move_t / maxf(su, 0.001)
		if move_t >= su + ac:
			ph = "recovery"
			k = (move_t - su - ac) / maxf(rc, 0.001)
		elif move_t >= su:
			ph = "active"
			k = (move_t - su) / maxf(ac, 0.001)
		var hb: Rect2 = move.get("hitbox", Rect2())
		var tg := Vector2.INF if hb.size == Vector2.ZERO else hb.get_center()
		return {"kind": "attack", "name": move.get("_anim", "punch"), "t": move_t, "phase": ph, "k": clampf(k, 0.0, 1.0), "target": tg}
	return {"kind": "pose", "name": _pose_name(), "t": anim_t if state in ["idle", "walk", "run", "crouch", "jump", "frozen"] else state_t, "phase": "", "k": 0.0, "target": Vector2.INF}


func _pose_name() -> String:
	if arena and arena.phase == "intro" and state == "idle":
		return "intro"
	if arena and arena.phase == "end" and state in ["idle", "walk", "crouch"]:
		return "win" if team == arena.winner else "lose"
	match state:
		"walk": return "walk"
		"run": return "run"
		"dash": return "dash"
		"backdash": return "backdash"
		"airdash": return "airdash"
		"crouch": return "crouch"
		"jump": return "jump" if vel.y < 0.0 else "fall"
		"blockstun": return "block_low" if inp.get("held", {}).get("down", false) else "block"
		"hitstun":
			if thrown_t > 0.0:
				return "thrown"
			if not on_ground:
				return "launched"
			return "hit_low" if last_hit_low else "hit_high"
		"knockdown":
			if thrown_t > 0.0 and not on_ground:
				return "thrown"
			if not on_ground:
				return "launched"
			return "getup" if kd_t > _rise_time() - 0.15 else "knockdown"
		"ko": return "ko" if on_ground else "launched"
		"frozen": return "frozen"
		"tag_in": return "tag_in"
		"leaving": return "tag_out"
	return "idle"


func _rise_time() -> float:
	return 0.7 if hard_kd else (0.22 if kd_tech else 0.55)


## Name for a move's attack animation (rig anim ids). Explicit move.anim wins.
func infer_anim(mv: Dictionary) -> String:
	if mv.has("anim"):
		return str(mv["anim"])
	if mv.get("throw", false):
		return "grab"
	var hb: Rect2 = mv.get("hitbox", Rect2())
	if hb.size == Vector2.ZERO:
		return "cast"
	var kb: Vector2 = mv.get("kb", Vector2.ZERO)
	var low: bool = hb.end.y >= -16.0
	if mv.get("_air", false):
		if kb.y > 150.0:
			return "air_slam"
		return "air_kick" if hb.end.y > -24.0 else "air_punch"
	if kb.y <= -300.0 or (hb.position.y < -50.0 and hb.size.y >= 30.0):
		return "uppercut"
	if low:
		return "sweep" if hb.size.x >= 30.0 or int(mv.get("tier", 1)) >= 2 else "kick_low"
	if hb.size.x >= 30.0 and hb.size.y >= 30.0:
		return "swing"
	if hb.get_center().y > -26.0:
		return "kick"
	return "cross" if int(mv.get("tier", 1)) >= 2 else "punch"


## Guard height of a move: explicit mv.guard, else air=high, else low if a low pose hits near the floor.
func guard_of(mv: Dictionary) -> String:
	if mv.has("guard"):
		return str(mv["guard"])
	if mv.get("_air", false):
		return "high"
	var hb: Rect2 = mv.get("hitbox", Rect2())
	if str(mv.get("pose", "")) == "low" and hb.size != Vector2.ZERO and hb.end.y >= -16.0:
		return "low"
	return "mid"


func is_launcher(mv: Dictionary) -> bool:
	return mv.get("launch", false) or (mv.get("kb", Vector2.ZERO) as Vector2).y <= -350.0


## Overridable: the generic throw. back = side-switch throw.
func throw_move(back: bool):
	return mk("BACK THROW" if back else "THROW", 5.0 / 60.0, 0.05, 0.4, 90.0, Rect2(-2, -46, 42, 44), Vector2(150, -200), 0.6, 2,
		{"throw": true, "unblockable": true, "knockdown": true, "hard": true, "back": back, "anim": "grab", "pose": "high"})


## Overridable auto-combo route. Light presses on hit walk it. step: {btn, dir, air?, jc?, launch?, extra?}
func auto_combo() -> Array:
	return [
		{"btn": "light", "dir": "n"},
		{"btn": "light", "dir": "f"},
		{"btn": "heavy", "dir": "u", "launch": true},
		{"btn": "light", "dir": "n", "air": true, "jc": true},
		{"btn": "light", "dir": "n", "air": true},
		{"btn": "heavy", "dir": "n", "air": true, "extra": {"bounce": true}},
	]


# ================================================================ CORE (arena calls these)
func _now() -> float:
	return arena.t if arena else Time.get_ticks_msec() / 1000.0


func feed_input(i: Dictionary) -> void:
	inp = i
	var now := _now()
	var pr: Dictionary = i.get("pressed", {})
	for k in pr:
		if pr[k]:
			buffer[k] = BUFFER_T
			press_t[k] = now
	# double-tap dash detection (edges of left/right); AI may send pressed dash / backdash
	for pair in [["left", -1], ["right", 1]]:
		if pr.get(pair[0], false):
			if _tap_dir == pair[1] and now - _tap_t <= 0.25:
				_dash_req = pair[1]
				_dash_t = now
				_tap_dir = 0
			else:
				_tap_dir = pair[1]
				_tap_t = now
	if pr.get("dash", false):
		_dash_req = facing
		_dash_t = now
	if pr.get("backdash", false):
		_dash_req = -facing
		_dash_t = now


func update(d: float) -> void:
	if not _unit_applied:
		apply_unit()
	if rig != null:
		rig.tick(d)
	anim_t += d
	state_t += d
	invuln = maxf(0.0, invuln - d)
	hit_flash = maxf(0.0, hit_flash - d)
	thrown_t = maxf(0.0, thrown_t - d)
	hs_victim = false
	combo_lock = maxf(0.0, combo_lock - d)
	squash = squash.lerp(Vector2.ONE, minf(1.0, d * 12.0))
	if absf(squash.x - 1.0) < 0.004 and absf(squash.y - 1.0) < 0.004:
		squash = Vector2.ONE  # settled: lets the body layer stop redrawing
	disp_hp = move_toward(disp_hp, hp, max_hp * 0.6 * d) if disp_hp > hp else hp
	for k in buffer.keys():
		buffer[k] -= d
		if buffer[k] <= 0.0:
			buffer.erase(k)
	for k in buffs.keys():
		var b: Dictionary = buffs[k]
		b["t"] -= d
		if b.has("regen") and hp > 0:
			heal(float(b["regen"]) * d)
		if b["t"] <= 0.0:
			buffs.erase(k)
	if state == "bench":
		return
	char_process(d)
	match state:
		"leaving":
			_phys(d)
			if state_t > 0.45:
				state = "bench"
				visible = false
				vel = Vector2.ZERO
				is_assist = false
		"tag_in":
			_phys(d)
			if on_ground:
				state = "idle"
				invuln = 0.0
				if dhc_pending:
					dhc_pending = false
					var sm = super_move()
					if sm:
						sm["super"] = true
						sm["btn"] = "super"
						sm.erase("meter_cost")
						start_move(sm)
				elif tag_attack:
					tag_attack = false
					var m = tag_in_move()
					if m:
						start_move(m)
		"ko":
			_phys(d)
			_friction(d)
		"frozen":
			frozen -= d
			_phys(d)
			_friction(d)
			if frozen <= 0.0:
				state = "idle"
		"hitstun":
			stun -= d
			_phys(d)
			if on_ground:
				_friction(d)
			if stun <= 0.0:
				if on_ground:
					_recover()
				elif not pending_knockdown:
					state = "jump"
		"knockdown":
			_phys(d)
			if on_ground:
				kd_t += d
				var h: Dictionary = inp.get("held", {})
				if not hard_kd and not kd_tech:
					for b in ["light", "heavy", "special"]:
						if buffer.has(b):
							kd_tech = true
							arena.cnt("kdtech")
							roll_dir = int(h.get("right", false)) - int(h.get("left", false))
							buffer.erase(b)
							break
				if kd_tech and roll_dir != 0 and kd_t < _rise_time():
					vel.x = roll_dir * 230.0
					invuln = maxf(invuln, 0.1)
				else:
					_friction(d)
				if kd_t >= _rise_time():
					invuln = maxf(invuln, 0.3 if kd_tech else 0.25)
					hard_kd = false
					kd_tech = false
					_recover()
		"blockstun":
			stun -= d
			_phys(d)
			_friction(d)
			if buffer.has("light") and arena and arena.spend_meter(team, 25):
				buffer.erase("light")
				var e = enemy()
				if e:
					e.vel.x = signf(e.position.x - position.x) * 360.0
					arena.callout("PUSH BLOCK", color)
			if stun <= 0.0:
				state = "idle"
		"attack":
			_update_move(d)
			if state != "bench":
				_phys(d)
		_:
			_neutral(d)


func _recover() -> void:
	pending_knockdown = false
	pending_bounce = false
	ac_i = -1
	if is_assist:
		leave()
	else:
		state = "idle"
		state_t = 0.0


func _friction(d: float) -> void:
	vel.x = move_toward(vel.x, 0.0, 900.0 * d)


func _dir() -> String:
	var h: Dictionary = inp.get("held", {})
	if h.get("down", false):
		return "d"
	if h.get("up", false):
		return "u"
	var x := int(h.get("right", false)) - int(h.get("left", false))
	if x == 0:
		return "n"
	return "f" if x == facing else "b"


func speed_mult() -> float:
	var m := 1.0
	for b in buffs.values():
		m *= float(b.get("speed", 1.0))
	return m


func jump_speed() -> float:
	return jump_vel * (1.0 + 0.44 * (unit - 1.0))


func _super_jump() -> void:
	vel.y = jump_speed() * 1.25
	var h: Dictionary = inp.get("held", {})
	vel.x = (int(h.get("right", false)) - int(h.get("left", false))) * walk_speed * speed_mult() * 1.1
	on_ground = false
	jc_ready = false
	if arena:
		arena.cnt("jumpcancel")
	air_hits = 0
	air_special_used = false
	squash = Vector2(0.8, 1.2)
	Sfx.play("jump", -6.0)
	if state == "attack":
		_end_move(false)
	state = "jump"
	state_t = 0.0
	var lt = arena.last_launched if arena else null
	if lt != null and is_instance_valid(lt) and lt.team != team and lt.state == "hitstun" and not lt.on_ground:
		combo_target = lt
		combo_lock = 1.6
		lock_hits = 0
		position = position.lerp(_lock_pos(), 0.6)  # the jump-cancel already closes most of the gap
		facing = 1 if lt.position.x > position.x else -1


## Where the attacker should hover so the current (or default) move's hitbox centre sits on the victim's torso.
func _lock_pos() -> Vector2:
	var t = combo_target
	var cx := 30.0 * unit
	var cy := -34.0 * unit
	if move != null:
		var hb: Rect2 = move.get("hitbox", Rect2())
		if hb.size != Vector2.ZERO:
			cx = (hb.position.x + hb.size.x * 0.5) * unit
			cy = (hb.position.y + hb.size.y * 0.5) * unit
	var x: float = t.position.x - facing * cx * 0.9
	var y: float = minf(t.position.y - t.body.y * 0.5 - cy, arena.FLOOR_Y - 12.0)  # never pull the attacker onto the floor (would land + end the lock)
	return Vector2(clampf(x, arena.WALL_L + 10.0, arena.WALL_R - 10.0), y)


func _lock_active() -> bool:
	if combo_lock <= 0.0 or arena == null:
		return false
	if combo_target == null or not is_instance_valid(combo_target) or combo_target.state != "hitstun" or combo_target.on_ground \
			or state not in ["jump", "attack", "airdash"]:
		combo_lock = 0.0
		return false
	return true


func _neutral(d: float) -> void:
	var h: Dictionary = inp.get("held", {})
	var dirx := int(h.get("right", false)) - int(h.get("left", false))
	var air := not on_ground
	var sm := speed_mult()
	var free := not (state == "backdash" and state_t < 0.2)
	if free:
		for btn in ["super", "special", "heavy", "light", "taunt"]:
			if buffer.has(btn):
				var mv = _pick(btn, air)
				buffer.erase(btn)
				if mv:
					ac_i = 1 if (btn == "light" and not air) else (ac_i if (air and combo_lock > 0.0 and ac_i >= 1) else -1)
					start_move(mv)
					return
	# dash requests (double-tap / AI)
	if _dash_req != 0 and arena and _now() - _dash_t <= 0.15:
		var rq := _dash_req
		if on_ground and state in ["idle", "walk", "crouch", "run"]:
			_dash_req = 0
			state_t = 0.0
			Sfx.play("dash", -6.0)
			if rq == facing:
				state = "dash"
				arena.cnt("dash")
				vel.x = facing * walk_speed * 2.6 * sm
				arena.dust(position, 3)
			else:
				state = "backdash"
				arena.cnt("backdash")
				vel.x = -facing * walk_speed * 2.3 * sm
				invuln = maxf(invuln, 0.10)
				arena.dust(position, 3)
		elif not on_ground and not air_dashed and state in ["jump", "walk", "idle"]:
			_dash_req = 0
			air_dashed = true
			Sfx.play("dash", -6.0)
			arena.cnt("airdash")
			state = "airdash"
			state_t = 0.0
			_ad_dir = rq
			vel = Vector2(rq * 360.0 * sm, 0.0)
	match state:
		"dash":
			vel.x = facing * walk_speed * 2.6 * sm
			if state_t >= 0.16:
				if dirx == facing:
					state = "run"
					state_t = 0.0
				else:
					state = "idle"
					vel.x *= 0.3
		"run":
			if dirx == facing and on_ground:
				vel.x = facing * walk_speed * 1.75 * sm
			else:
				state = "idle"
				vel.x *= 0.3
		"backdash":
			vel.x = move_toward(vel.x, 0.0, 700.0 * d)
			if state_t >= 0.24:
				state = "idle"
				vel.x = 0.0
		"airdash":
			vel = Vector2(_ad_dir * 360.0 * sm, 0.0)
			if state_t >= 0.16:
				state = "jump"
				vel.x *= 0.4
	if not on_ground and buffer.has("up") and arena != null and arena.chits and arena.chits.extra_jump(self):  # chit EXTRA SHEET
		buffer.erase("up")
		vel.y = jump_speed() * 0.9
		squash = Vector2(0.8, 1.2)
		Sfx.play("jump", -6.0)
	if on_ground and state not in ["backdash"]:
		if buffer.has("up"):
			buffer.erase("up")
			vel.y = jump_speed()
			if state in ["dash", "run"]:
				vel.x = facing * walk_speed * 1.7 * sm
			else:
				vel.x = dirx * walk_speed * sm * 1.1
			on_ground = false
			state = "jump"
			state_t = 0.0
			air_hits = 0
			air_special_used = false
			squash = Vector2(0.8, 1.2)
			Sfx.play("jump", -6.0)
		elif state in ["idle", "walk", "crouch"]:
			if dirx != 0 and not h.get("down", false):
				vel.x = dirx * walk_speed * sm
				state = "walk"
			else:
				vel.x = move_toward(vel.x, 0.0, 1400.0 * d)
				state = "crouch" if h.get("down", false) else "idle"
	_phys(d)


func _throw_target():
	var e = enemy()
	if e == null or e.is_boss or not e.on_ground:
		return null
	if e.state not in ["idle", "walk", "crouch", "blockstun", "dash", "run", "backdash", "attack"]:
		return null
	var gap: float = absf(e.position.x - position.x) - e.body.x / 2.0
	if gap > 40.0 or absf(e.position.y - position.y) > 20.0:
		return null
	return e


func _pick(btn: String, air: bool):
	var mv = null
	if locked_buttons.has(btn):
		return null
	if btn == "super":
		if inp.get("held", {}).get("assist", false):
			return null
		mv = super_move()
		if mv == null:
			return null
		var cost: float = mv.get("meter_cost", 100.0)
		if arena == null or arena.team_meter(team) < cost or not can_afford(mv):
			return null
		arena.spend_meter(team, cost)
		mv["super"] = true
		mv["btn"] = "super"
		return mv
	if btn == "heavy" and not air and not is_assist:
		var dd := _dir()
		if (dd == "f" or dd == "b") and _throw_target() != null:
			mv = throw_move(dd == "b")
			if mv:
				mv["btn"] = "heavy"
				return mv
	if air:
		if btn == "special" and air_special_used:
			return null
		if btn in ["light", "heavy"] and air_hits >= 3:
			return null
	mv = choose_move(btn, _dir(), air)
	if mv == null or not can_afford(mv):
		return null
	if air:
		if btn == "special":
			air_special_used = true
		elif btn in ["light", "heavy"]:
			air_hits += 1
	mv["btn"] = btn
	return mv


func start_move(mv: Dictionary) -> void:
	if Game.cli.has("movedbg") and team == 0:
		print("MOVE %s ground=%s ac_i=%d lock=%.2f jc=%s state=%s" % [mv.get("name"), on_ground, ac_i, combo_lock, jc_ready, state])
	move = mv
	move_t = 0.0
	move["_hits"] = {}
	move["_air"] = not on_ground
	move["_anim"] = infer_anim(mv)
	move["_guard"] = guard_of(mv)
	jc_ready = false
	if is_launcher(mv):
		buffer.erase("up")
	state = "attack"
	state_t = 0.0
	if mv.has("lunge"):
		var l: Vector2 = mv["lunge"]
		vel = Vector2(l.x * facing, l.y if l.y != 0 else vel.y)
		if l.y < 0:
			on_ground = false
	elif on_ground:
		vel.x = 0.0
	if mv.has("invuln"):
		invuln = maxf(invuln, float(mv["invuln"]))
	armor = int(mv.get("armor", 0))
	if mv.get("super", false) and arena:
		arena.super_flash(self, mv.get("callout", mv.get("name", "SUPER")))
	elif mv.has("callout") and arena:
		arena.callout(mv["callout"], color)
	var heavy: bool = mv.get("btn", "") in ["heavy", "super"] or int(mv.get("tier", 1)) >= 3
	Sfx.play(mv.get("sfx", "whoosh_heavy" if heavy else "whoosh"), -8.0)
	if arena and not is_assist and mv.get("btn", "") in ["special", "super"] and arena.has_method("bark"):
		arena.bark(self)
	if mv.has("on_start"):
		mv["on_start"].call()


func _route_jc_index() -> int:
	var route: Array = auto_combo()
	for i in route.size():
		if route[i].get("jc", false):
			return i
	return -1


## Light pressed on hit: advance the auto-combo route. Returns true if it consumed the press.
func _route_next() -> bool:
	var route: Array = auto_combo()
	if jc_ready:
		for i in route.size():
			if route[i].get("jc", false):
				ac_i = i
				break
	if ac_i < 1 or ac_i >= route.size():
		return false
	var st: Dictionary = route[ac_i]
	var air_step: bool = st.get("air", false)
	if st.get("jc", false) and not jc_ready:
		return false
	if air_step and not st.get("jc", false) and on_ground:
		return false
	if not air_step and not on_ground:
		return false
	var was_ground := on_ground
	var mv: Variant = choose_move(str(st["btn"]), str(st.get("dir", "n")), air_step)
	if mv == null or not can_afford(mv):
		return false
	mv.merge(st.get("extra", {}), true)
	if st.get("launch", false):
		mv["launch"] = true  # route step flagged launch: multi-hit / low-kb uppercuts still count as launchers
	mv["btn"] = st["btn"]
	buffer.erase("light")
	if arena:
		arena.cnt("route%d" % ac_i)
	ac_i += 1
	if air_step:
		air_hits += 1
	if st.get("jc", false):
		_super_jump()
	elif move:
		_end_move(false)
	if was_ground and air_step:
		on_ground = false
	start_move(mv)
	return true


func _update_move(d: float) -> void:
	if move == null:
		state = "idle" if on_ground else "jump"
		return
	move_t += d
	var su: float = move.get("startup", 0.05)
	var total: float = su + float(move.get("active", 0.05)) + float(move.get("recovery", 0.1))
	if not move.get("_activated", false) and move_t >= su:
		move["_activated"] = true
		if move.has("on_active_start"):
			move["on_active_start"].call()
	if move == null:
		return
	if move_active() and move.has("on_active"):
		move["on_active"].call(d)
	if move == null:
		return
	if move.has("on_update"):
		move["on_update"].call(d)
	if move == null:
		return
	# jump-cancel after a launcher connects
	if jc_ready and buffer.has("up") and not is_assist:
		buffer.erase("up")
		var ji := _route_jc_index()
		if ji >= 0:
			ac_i = ji + 1  # a manual jump-cancel keeps the auto-combo route alive (next lights = the route's air steps)
		_super_jump()
		return
	# chain cancels (MvC-lite): only after the move connected
	if (move.get("_connected", false) or (arena != null and arena.chits and arena.chits.study(self))) and not is_assist:  # chit LAST-MINUTE STUDY
		var rank := {"light": 0, "heavy": 1, "special": 2, "super": 3}
		var cur: int = rank.get(move.get("btn", "special"), 2)
		if buffer.has("light") and (ac_i >= 1 or jc_ready) and _route_next():
			return
		for btn in ["super", "special", "heavy", "light"]:
			if not buffer.has(btn):
				continue
			var ok: bool = rank[btn] > cur or (btn == "light" and cur == 0 and (light_chain < 2 or (arena != null and arena.chits and arena.chits.study(self))))
			if not ok:
				continue
			var nm = _pick(btn, not on_ground)
			if nm:
				buffer.erase(btn)
				light_chain = light_chain + 1 if btn == "light" else 0
				ac_i = -1
				_end_move(false)
				start_move(nm)
				return
	if move.get("_air", false) and on_ground and move_t > su:
		_end_move()
		return
	if move_t >= total:
		light_chain = 0
		_end_move()


func _end_move(natural := true) -> void:
	if move and move.has("on_end"):
		var cb: Callable = move["on_end"]
		move = null
		cb.call()
	move = null
	armor = 0
	if natural:
		ac_i = -1
		jc_ready = false
	if natural and is_assist:
		leave()
		return
	if state == "attack":
		state = "idle" if on_ground else "jump"


func move_can_hit(e) -> bool:
	var rec = move["_hits"].get(e.get_instance_id())
	if rec == null:
		return true
	return rec["n"] < int(move.get("multi", 1)) and move_t - float(rec["t"]) >= float(move.get("multi_gap", 0.1))


func register_hit(e) -> void:
	var k: int = e.get_instance_id()
	var rec = move["_hits"].get(k, {"n": 0, "t": 0.0})
	rec["n"] += 1
	rec["t"] = move_t
	move["_hits"][k] = rec
	move["_connected"] = true


func crouch_guard() -> bool:
	return inp.get("held", {}).get("down", false)


func is_blocking(src_x: float) -> bool:
	if state == "blockstun":
		return true
	if not on_ground or state not in ["idle", "walk", "crouch"]:
		return false
	var h: Dictionary = inp.get("held", {})
	return (h.get("left", false) and src_x > position.x) or (h.get("right", false) and src_x < position.x)


func block_hit(mv: Dictionary, dir: float) -> void:
	state = "blockstun"
	state_t = 0.0
	stun = float(mv.get("blockstun", 0.15))
	vel.x = dir * float(mv.get("push", 150.0))


func take_hit(att, mv: Dictionary, dmg: float, dir: float) -> void:
	hp -= dmg
	var s_add := stun_add
	var s_mul := stun_mult
	stun_add = 0.0
	stun_mult = 1.0
	hit_flash = 0.08
	last_hit_by = att
	last_tier = int(mv.get("tier", 1))
	if armor > 0 and state == "attack":
		armor -= 1
		squash = Vector2(1.15, 0.9)
		return
	if is_boss and not mv.get("stagger_boss", false):
		squash = Vector2(1.05, 0.95)
		return
	if move:
		move = null
	var kb: Vector2 = mv.get("kb", Vector2(120, 0))
	var was_air := not on_ground
	vel = Vector2(kb.x * dir, kb.y)
	if kb.y < 0.0:
		on_ground = false
	elif was_air and kb.y < 100.0:
		vel.y = kb.y - 90.0  # juggle lift keeps them floating for the next air hit
	state = "hitstun"
	state_t = 0.0
	stun = (float(mv.get("hitstun", 0.3)) + s_add) * s_mul
	pending_bounce = mv.get("bounce", false) and bounce_allowed
	pending_knockdown = mv.get("knockdown", false) or kb.y < -300.0 or pending_bounce
	pending_wallsplat = mv.get("wallsplat", false) and splat_allowed
	hard_kd = mv.get("hard", false)
	kd_tech = false
	kd_t = 0.0
	thrown_t = 0.6 if mv.get("throw", false) else 0.0
	last_hit_low = str(mv.get("_guard", "mid")) == "low"
	ac_i = -1
	squash = Vector2(0.85, 1.15)


func knockdown() -> void:
	move = null
	state = "knockdown"
	state_t = 0.0
	kd_t = 0.0
	kd_tech = false
	vel = Vector2(-facing * 100.0, -120.0)
	on_ground = false


func die() -> void:
	move = null
	state = "ko"
	state_t = 0.0
	vel = Vector2(-facing * 140.0, -220.0)
	on_ground = false
	on_ko()


func leave() -> void:
	move = null
	state = "leaving"
	state_t = 0.0
	invuln = 1.0
	vel = Vector2(-facing * 260.0, -320.0)
	on_ground = false


## Enter from the top of the screen at x.
func enter_tag(x: float, attack: bool) -> void:
	visible = true
	is_assist = false
	position = Vector2(x, -40.0)
	vel = Vector2(0, 260.0)
	on_ground = false
	state = "tag_in"
	state_t = 0.0
	invuln = 2.0
	tag_attack = attack
	disp_hp = hp


func enter_assist(caller, dir: String) -> void:
	var m = assist(dir) if dir != "super" else super_move()
	if m == null:
		return
	visible = true
	is_assist = true
	facing = caller.facing
	position = Vector2(clampf(caller.position.x - caller.facing * 40.0, 30.0, 610.0), caller.arena.FLOOR_Y)
	vel = Vector2.ZERO
	on_ground = true
	invuln = 0.0
	disp_hp = hp
	m.erase("meter_cost")
	m["btn"] = "special"
	if dir != "super":
		m.erase("callout")
	start_move(m)


func _phys(d: float) -> void:
	var prev_y := position.y
	var locked := _lock_active()
	if locked:
		vel = ((_lock_pos() - position) * 22.0).limit_length(1400.0)
	if not on_ground and state != "airdash" and not locked:
		var g := gravity * (1.0 + 0.6 * (unit - 1.0))
		if state == "hitstun":
			g *= juggle_g
		vel.y += g * d
	position += vel * d
	if arena == null:
		return
	var free_state := state in ["leaving", "tag_in"] or not wall_bound
	if not free_state:
		var lo: float = arena.WALL_L + body.x / 2.0
		var hi: float = arena.WALL_R - body.x / 2.0
		if position.x < lo or position.x > hi:
			position.x = clampf(position.x, lo, hi)
			if state == "hitstun" and (pending_wallsplat or (last_tier >= 3 and splat_allowed)) and absf(vel.x) > 120.0:
				pending_wallsplat = false
				vel = Vector2(-vel.x * 0.25, -160.0)
				stun += 0.25
				arena.dust(Vector2(position.x, position.y - 30.0), 14)
				arena.shake_screen(6.0)
				Sfx.play("hit3", -4.0)
				arena.on_wallsplat(self)
			else:
				vel.x = 0.0
	# floor + one-way platforms
	var landed := false
	if position.y >= arena.FLOOR_Y:
		position.y = arena.FLOOR_Y
		landed = true
	elif vel.y >= 0.0 and state != "leaving":
		for pl in arena.platforms:
			var r: Rect2 = pl
			if prev_y <= r.position.y + 0.5 and position.y >= r.position.y and position.x > r.position.x and position.x < r.end.x:
				position.y = r.position.y
				landed = true
				break
	if landed:
		if not on_ground:
			_land()
		vel.y = 0.0
	elif on_ground and position.y < arena.FLOOR_Y:
		var still := false
		for pl in arena.platforms:
			var r: Rect2 = pl
			if absf(position.y - r.position.y) < 1.0 and position.x > r.position.x and position.x < r.end.x:
				still = true
		if not still:
			on_ground = false


func _land() -> void:
	on_ground = true
	air_dashed = false
	squash = Vector2(1.2, 0.82)
	if state == "hitstun" and pending_bounce:
		pending_bounce = false
		on_ground = false
		vel.y = -250.0
		vel.x *= 0.5
		stun = maxf(stun, 0.45)
		juggle_g = 1.0
		if arena:
			arena.on_bounce(self)
		return
	if state == "hitstun" and pending_knockdown:
		state = "knockdown"
		state_t = 0.0
		kd_t = 0.0
		vel.x *= 0.3
		if arena:
			arena.dust(position, 8)
			arena.shake_screen(3.0)
		Sfx.play("knockdown", -4.0)
	elif state in ["jump", "airdash"]:
		Sfx.play("land", -8.0)
		state = "idle"
		ac_i = -1
	elif state == "attack" and move and move.get("_air", false):
		_end_move()


static var DEBUG_BOXES: bool = "--hitboxes" in OS.get_cmdline_user_args()  ## the one authoritative overlay (kit-local copies draw in addition, harmlessly)


func _draw_debug_boxes() -> void:
	var hr := hurtbox()
	hr.position -= position
	draw_rect(hr, Color(0.2, 1.0, 0.3, 0.18))
	draw_rect(hr, Color(0.2, 1.0, 0.3, 0.9), false, 1.0)
	var label := state
	if move != null:
		var hb := hitbox_world()
		if hb.size != Vector2.ZERO:
			hb.position -= position
			var on := move_active()
			draw_rect(hb, Color(1, 0.15, 0.1, 0.4 if on else 0.1))
			draw_rect(hb, Color(1, 0.15, 0.1, 0.95 if on else 0.4), false, 1.0)
		label = "%s %d/%d/%d d%d" % [move.get("name", "?"), roundi(float(move.get("startup", 0)) * 60.0), roundi(float(move.get("active", 0)) * 60.0),
			roundi(float(move.get("recovery", 0)) * 60.0), int(move.get("dmg", 0))]
	Art.text(self, Vector2(0, -body.y - 8.0), "%s [%s]" % [display_name, label], 6, Color.WHITE, 1)


## Rig fighters draw their sprite on a child layer (`_body`, behind this node) that is redrawn only when the picture differs
## (Godot keeps the commands until queue_redraw); this node keeps redrawing every step for the kit's draw_extra overlays.
var _body: Node2D = null
var _benched := false
var _bk: Array = []  ## picture key of the last body draw
var _bk_move = null
const _POSE_STEP := 1.0 / 12.0  ## Rig.STEP


func _pic_extra():
	return null  ## kits whose body frame depends on more than the standard state add it here (boss_base does)


## True when _draw_rig_body would draw something different from last time (or must run for its side effects: smears, ghosts, jitter).
func _body_changed() -> bool:
	if has_buff("backbencher") or (hs_victim and arena != null and arena.hitstop > 0.0) or (arena != null and arena.get("impact_t") != null and arena.impact_t > 0.0):
		_bk = []
		return true
	var a := anim()
	var inv := invuln > 0.0 and state not in ["tag_in", "leaving", "attack", "knockdown"] and int(anim_t * 20.0) % 2 == 0
	var k: Array
	if a["kind"] == "attack":
		var su: float = move.get("startup", 0.05)
		var ak: float = a["k"]  # Rig.attack reads k in quarters, at k < 0.35 / 0.7, and per 1/12 once the recovery breathes (k >= 0.7)
		k = [state, facing, a["name"], a["phase"], int(ak * 4.0), ak < 0.35, ak < 0.7, int(ak * 12.0) if ak >= 0.7 else 0, a["phase"] == "active" and move_t - su <= 0.034]
	else:
		var t: float = a["t"]
		k = [state, facing, a["name"], floori(t / _POSE_STEP), t < 0.1]
	k.append_array([unit, draw_scale, floori(position.y / 4.0), roundi(squash.x * 200.0), roundi(squash.y * 200.0), minf(hit_flash, 0.08), rig_tint, rig_alpha, inv, _pic_extra()])
	var mv_same := is_same(_bk_move, move)
	_bk_move = move
	if mv_same and k == _bk:
		return false
	_bk = k
	return true


func _extra_layers() -> void: pass  ## kits keep their own child draw layers in step here (every physics step)


func _update_modulate() -> void:
	if _rig_body():
		modulate = Color.WHITE.lerp(Color(0.55, 0.55, 0.75), dim)  # flash / blink / freeze go through rig opts
	elif hit_flash > 0.0:
		modulate = Color(1.5, 1.5, 1.5)
	elif invuln > 0.0 and state not in ["tag_in", "leaving", "attack", "knockdown"] and int(anim_t * 20.0) % 2 == 0:
		modulate = Color(1, 1, 1, 0.55)
	elif state == "frozen":
		modulate = Color(0.8, 0.85, 1.2)
	else:
		modulate = Color.WHITE


func _physics_process(_d: float) -> void:
	if state == "bench":
		if _benched:
			return  # nothing is drawn while benched: one last redraw (below) cleared it
		_benched = true
	else:
		_benched = false
	_update_modulate()
	if _rig_body():
		if _body == null:
			_body = Node2D.new()
			_body.name = "Body"
			_body.show_behind_parent = true
			_body.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			add_child(_body)
			_body.draw.connect(_draw_body_layer)
		if _body.self_modulate != self_modulate:
			_body.self_modulate = self_modulate  # (self_modulate does not reach children: the sports decoy ghost)
		if _body_changed():
			_body.queue_redraw()
		else:
			_prev_hand = anchor_world("hand_f")  # what the skipped draw would have recorded (smear start point)
			_ghosts(get_rig(), get_physics_process_delta_time())
	_extra_layers()
	queue_redraw()  # after the body: its draw refreshes rig_anchors that draw_extra reads


func _draw_body_layer() -> void:
	if state == "bench":
		return
	_draw_aura(_body)
	_body.draw_set_transform(Vector2.ZERO, 0.0, Vector2(unit, unit))
	_draw_rig_body()
	_body.draw_set_transform(Vector2.ZERO)


func _draw_aura(c: CanvasItem) -> void:
	if has_buff("backbencher"):
		var pulse := 0.5 + 0.5 * sin(anim_t * 14.0)
		var ctr := Vector2(0, -body.y * 0.5)
		InkD.dot(c, ctr, body.y * (0.62 + 0.06 * pulse), Color(1.0, 0.55, 0.1, 0.16))
		for i in 6:
			var a := anim_t * 3.0 + i * TAU / 6.0
			var bx := cos(a) * body.x * 0.7
			var fl := 14.0 + 10.0 * sin(anim_t * 20.0 + i)
			c.draw_colored_polygon(PackedVector2Array([Vector2(bx - 4, -2), Vector2(bx + 4, -2), Vector2(bx, -fl - 8)]), Color(1.0, 0.7, 0.15, 0.45))


func _draw() -> void:
	if state == "bench":
		return
	var rigb := _rig_body()
	if arena and not rigb:
		var gy: float = arena.FLOOR_Y - position.y
		draw_rect(Rect2(-body.x * 0.6, gy - 2, body.x * 1.2, 3), Color(0, 0, 0, 0.25))
	if not rigb:
		_draw_aura(self)
		_update_modulate()
	var off := Vector2.ZERO
	if hs_victim and arena and arena.hitstop > 0.0:
		off = Vector2(randf_range(-2.0, 2.0), randf_range(-1.0, 1.0))
	if not rigb:
		draw_set_transform(off, 0.0, squash * unit)
		draw_body()
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(unit, unit) if rigb else squash * unit)
	draw_extra()
	draw_set_transform(Vector2.ZERO)
	if DEBUG_BOXES:
		_draw_debug_boxes()
