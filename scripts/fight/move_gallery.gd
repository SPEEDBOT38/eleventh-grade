extends Node2D
## MOVE GALLERY (QA tool). Runs every move of one kit against a training dummy in the REAL arena and saves PNGs of the
## last startup frame / hit frame / mid recovery, with a caption strip (frame data, dmg, guard, HIT/WHIFF) burned in.
##   godot --path . -- --scene=res://scripts/fight/move_gallery.gd --who=hero [--foe=dummy] [--stage=classroom]
##        [--moves=all|name1,name2|poses|route] [--hitboxes] [--defend=hit|block|none] [--timeout=300] --fresh --nosave --allchem
## (NOT --vs: main.gd treats --vs as a normal fight.) Output: shots/moves/<who>/NN_<move>_<phase>.png + index.json.
## Wrapper with contact sheets: tools/gallery.py. Must run windowed (screenshots need a renderer).

const Arena = preload("res://scripts/fight/arena.gd")
const DT := 1.0 / 60.0
const FLOOR := 320.0
const DIRS := ["n", "f", "b", "d", "u"]
const BTNS := ["light", "heavy", "special"]
const POSES := ["idle", "walk", "dash", "backdash", "jump", "airdash", "crouch", "block_high", "block_low", "hit_high",
		"hit_low", "launched", "knockdown", "getup", "ko", "win"]
const REFILL := {"glucose": 100.0, "junk": 20, "counter": 100.0}  ## kit resources (set if the kit has that var)


class Ctl extends RefCounted:
	var held := {}
	var pressed := {}

	func get_input(_f, _a) -> Dictionary:
		var r := {"held": held.duplicate(), "pressed": pressed.duplicate()}
		pressed.clear()
		return r


var params := {}
var arena = null
var who := "hero"
var foe := "dummy"
var partner_id := "rage"
var defend := "hit"
var show_hb := false
var out_dir := ""
var res_dir := ""
var ctl0 := Ctl.new()
var ctl1 := Ctl.new()
var who_f = null
var partner_f = null
var tick_n := 0
var t0_ms := 0
var timeout_s := 600.0
var entry_deadline := 0  ## tick_n limit for the current entry
var cur_label := "(startup)"
var ko_mode := false
var pin_x := -1.0
var actor = null
var R := {}
var cap := {"l1": "", "l2": "", "phase": ""}
var ov: Node2D
var capnode: Node2D
var results: Array = []
var failed: Array = []
var done := false
var base_hazards: Array = []
var route_hits: Array = []


func can_pause() -> bool:
	return false


func fail(msg: String, code := 2) -> void:
	printerr("GALLERY ERROR: " + msg)
	done = true
	get_tree().quit(code)


func _kit_path(k: String) -> String:
	for dir in ["chars", "mobs", "bosses"]:
		var p := "res://scripts/fight/%s/%s.gd" % [dir, k]
		if ResourceLoader.exists(p):
			return p
	return ""


func _ready() -> void:
	t0_ms = Time.get_ticks_msec()
	var c: Dictionary = Game.cli
	who = str(c.get("who", "hero"))
	foe = str(c.get("foe", "dummy"))
	defend = str(c.get("defend", "hit"))
	show_hb = c.has("hitboxes")
	timeout_s = float(c.get("timeout", 600))
	partner_id = "rage" if who == "hero" else "hero"
	for k in [who, foe, partner_id]:
		var p := _kit_path(k)
		if p == "":
			return fail("unknown kit '%s' (no script in chars/mobs/bosses)" % k)
		var sc = load(p)
		if sc == null or not sc.can_instantiate():
			return fail("kit script failed to load/parse: " + p)
	res_dir = "res://shots/moves/" + who
	out_dir = ProjectSettings.globalize_path(res_dir)
	DirAccess.make_dir_recursive_absolute(out_dir)
	for fn in DirAccess.get_files_at(out_dir):
		if fn.ends_with(".png") or fn == "index.json" or fn.ends_with(".jpg"):
			DirAccess.remove_absolute(out_dir + "/" + fn)
	Game.cli["speed"] = "1"  # makes arena._skip_ui() true (no VS / result screens)
	Game.state["insults"] = 20
	var cfg := {"stage": str(c.get("stage", "classroom")), "team0": [who, partner_id], "team1": [foe, foe], "time": 999,
		"gaze": false, "hazards": [], "duo_unlocked": true, "ai_level": 0.0}
	arena = Arena.new()
	arena.params = {"config": cfg}
	add_child(arena)
	arena.teams[0].ctl = ctl0
	arena.teams[1].ctl = ctl1
	arena.hud_layer.visible = false
	who_f = arena.teams[0].members[0]
	partner_f = arena.teams[0].members[1]
	if who_f.id != who:
		return fail("kit '%s' did not instantiate in the arena (got '%s')" % [who, who_f.id])
	for tm in arena.teams:
		for f in tm.members:
			f.set_meta("g0", f.gravity)
	arena.hit_landed.connect(_on_hit)
	ov = Node2D.new()
	ov.z_index = 300
	arena.world.add_child(ov)
	ov.draw.connect(_draw_world)
	var cl := CanvasLayer.new()
	cl.layer = 100
	add_child(cl)
	capnode = Node2D.new()
	cl.add_child(capnode)
	capnode.draw.connect(_draw_caption)
	_run()


# ================================================================ per-tick housekeeping (runs before the arena's tick)
func _physics_process(_d: float) -> void:
	if arena == null:
		return
	var t0m = arena.teams[0]
	t0m.meter = 300.0
	Game.state["insults"] = 20
	for f in t0m.members:
		for k in REFILL:
			if k in f:
				var cur = f.get(k)
				f.set(k, int(REFILL[k]) if typeof(cur) == TYPE_INT else float(REFILL[k]))
	if not ko_mode:
		for tm in arena.teams:
			for f in tm.members:
				if f.hp < f.max_hp and f.state != "ko":
					f.hp = f.max_hp
	if defend == "block" and pin_x > 0.0 and not arena.teams[1].active.is_empty():
		var d = arena.teams[1].active[0]
		if d.state in ["idle", "walk", "crouch", "blockstun"]:
			d.position.x = pin_x
	ov.queue_redraw()
	capnode.queue_redraw()


func _process(_d: float) -> void:
	if done:
		return
	if Time.get_ticks_msec() - t0_ms > int(timeout_s * 1000.0):
		printerr("GALLERY TIMEOUT: global watchdog hit while on move '%s'" % cur_label)
		_write_index()
		done = true
		get_tree().quit(3)


## time_scale alone would enlarge the physics delta (4/60 s steps skip short active windows): scale the tick rate too.
func _speed(n: float) -> void:
	Engine.max_physics_steps_per_frame = int(n * 3.0) + 4
	Engine.physics_ticks_per_second = int(60.0 * n)
	Engine.time_scale = n


func _over() -> bool:
	return tick_n > entry_deadline or done


func tick(n := 1) -> void:
	for i in n:
		await get_tree().physics_frame
		tick_n += 1


# ================================================================ drawing
func _draw_world() -> void:
	if arena == null or not show_hb:
		return
	for f in arena.field():
		if f.state in ["bench", "ko"]:
			continue
		var hr: Rect2 = f.hurtbox()
		ov.draw_rect(hr, Color(0.2, 1, 0.3, 0.18), true)
		ov.draw_rect(hr, Color(0.2, 1, 0.3, 0.95), false, 1.0)
		if f.move != null:
			var hb: Rect2 = f.hitbox_world()
			if hb.size != Vector2.ZERO:
				var on: bool = f.move_active()
				ov.draw_rect(hb, Color(1, 0.1, 0.1, 0.35) if on else Color(1, 0.8, 0.2, 0.12), true)
				ov.draw_rect(hb, Color(1, 0.15, 0.15, 1) if on else Color(1, 0.8, 0.2, 0.8), false, 1.5)
	for p in arena.projectiles:
		if is_instance_valid(p) and not p.dead:
			ov.draw_rect(p.rect(), Color(1, 0.3, 0.1, 0.9), false, 1.5)


func _draw_caption() -> void:
	if str(cap["l1"]) == "":
		return
	var font: Font = ThemeDB.fallback_font
	capnode.draw_rect(Rect2(0, 328, 640, 32), Color(0, 0, 0, 0.82), true)
	capnode.draw_string(font, Vector2(4, 340), str(cap["l1"]), HORIZONTAL_ALIGNMENT_LEFT, 520, 10, Color("ffd24a"))
	capnode.draw_string(font, Vector2(4, 354), str(cap["l2"]), HORIZONTAL_ALIGNMENT_LEFT, 632, 9, Color("e8e8e8"))
	capnode.draw_string(font, Vector2(400, 340), str(cap["phase"]), HORIZONTAL_ALIGNMENT_RIGHT, 236, 10, Color("7fe3ff"))


# ================================================================ entries
func _slug(s: String) -> String:
	var o := ""
	for ch in s.to_lower():
		o += ch if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9") else "_"
	while o.contains("__"):
		o = o.replace("__", "_")
	return o.strip_edges().trim_prefix("_").trim_suffix("_")


func _mv_name(mv) -> String:
	return str(mv.get("name", "?")) if mv is Dictionary else ""


func _build_entries() -> Array:
	var out: Array = []
	var a = who_f
	var seen := {}
	for air in [false, true]:
		for btn in BTNS:
			for dir in DIRS:
				var mv = a.choose_move(btn, dir, air)
				if not (mv is Dictionary):
					continue
				var nm := _mv_name(mv)
				if seen.has(nm):
					continue
				seen[nm] = true
				out.append({"kind": "move", "btn": btn, "dir": dir, "air": air, "name": nm,
					"key": "%s_%s_%s" % [btn, dir, "air" if air else "ground"]})
	var tm = a.choose_move("taunt", "n", false)
	if not (tm is Dictionary):
		tm = a.taunt_move()
	out.append({"kind": "taunt", "name": _mv_name(tm), "key": "taunt"})
	var sm = a.super_move()
	if sm is Dictionary:
		out = out.filter(func(x): return x["name"] != _mv_name(sm))
		out.append({"kind": "super", "name": _mv_name(sm), "key": "super"})
	var dm = a.duo_super_move(partner_f)
	if dm is Dictionary:
		out.append({"kind": "duo", "name": _mv_name(dm), "key": "duo_super"})
	for back in [false, true]:
		var th = a.throw_move(back)
		if th is Dictionary:
			out.append({"kind": "throw", "back": back, "name": _mv_name(th), "key": "throw_back" if back else "throw_fwd"})
	var ac: Array = a.auto_combo()
	if ac.size() > 0:
		out.append({"kind": "route", "name": "AUTO COMBO", "key": "route"})
	# partner-group entries (assist / tag-in) are ordered last among moves because they swap the active fighter
	for dir in ["n", "d"]:
		var am = a.assist(dir)
		if am is Dictionary:
			out.append({"kind": "assist", "dir": dir, "name": "ASSIST %s: %s" % [dir.to_upper(), _mv_name(am)], "key": "assist_" + dir})
	var tg = a.tag_in_move()
	if tg is Dictionary:
		out.append({"kind": "tag", "name": "TAG-IN: " + _mv_name(tg), "key": "tag_in"})
	for p in POSES:
		out.append({"kind": "pose", "pose": p, "name": p.replace("_", " ").to_upper(), "key": "pose_" + p})
	return out


func _wanted(e: Dictionary, filt: String) -> bool:
	if filt == "" or filt == "all":
		return true
	for term in filt.to_lower().split(","):
		term = term.strip_edges()
		if term == "":
			continue
		if term == "poses" and e["kind"] == "pose":
			return true
		if term == e["kind"] or term == str(e["key"]).to_lower() or _slug(str(e["name"])).contains(_slug(term)):
			return true
	return false


func _make_mv(e: Dictionary):
	var a = who_f
	var mv = null
	match e["kind"]:
		"move":
			mv = a.choose_move(e["btn"], e["dir"], e["air"])
			if mv is Dictionary:
				mv["btn"] = e["btn"]
		"taunt":
			mv = a.choose_move("taunt", "n", false)
			if not (mv is Dictionary):
				mv = a.taunt_move()
		"super":
			mv = a.super_move()
			if mv is Dictionary:
				mv["super"] = true
				mv["btn"] = "super"
		"throw":
			mv = a.throw_move(e["back"])
			if mv is Dictionary:
				mv["btn"] = "heavy"
		"assist":
			mv = a.assist(e["dir"])
		"tag":
			mv = a.tag_in_move()
		"duo":
			mv = a.duo_super_move(partner_f)
	return mv if mv is Dictionary else null


# ================================================================ run
func _run() -> void:
	_speed(4.0)
	await tick()
	var g := 0
	while arena.phase != "fight" and g < 900:
		await tick()
		g += 1
	await tick(130)
	var filt := str(Game.cli.get("moves", "all"))
	var list: Array = _build_entries()
	var idx := 0
	var partner_kinds := ["assist", "tag"]
	for e in list:
		if not _wanted(e, filt):
			continue
		idx += 1
		e["idx"] = idx
		R = {"files": {}, "hits": 0, "dmg": 0.0, "blocked": false, "result": "", "notes": [], "fd": {}, "spacing": 0.0}
		cur_label = "%02d %s" % [idx, str(e["name"])]
		entry_deadline = tick_n + 2400  # game ticks, not wall time (the machine may be loaded)
		print("GALLERY ", cur_label, "  t=", (Time.get_ticks_msec() - t0_ms) / 1000, "s tick=", tick_n, " fps=", Engine.get_frames_per_second(), " ts=", Engine.time_scale)
		if e["kind"] in partner_kinds:
			await _swap_to(partner_f)
		else:
			await _swap_to(who_f)
		match e["kind"]:
			"pose":
				await _run_pose(e)
			"route":
				await _run_route(e)
			_:
				await _run_move(e)
		await _record(e)
	await _swap_to(who_f)
	_finish()


func _record(e: Dictionary) -> void:
	var fd: Dictionary = R["fd"]
	var rec := {"idx": e["idx"], "name": e["name"], "kind": e["kind"], "key": e["key"], "result": R["result"],
		"hits": R["hits"], "dmg_dealt": roundi(R["dmg"]), "files": R["files"], "notes": R["notes"], "spacing": snappedf(R["spacing"], 0.1)}
	for k in ["btn", "dir", "air", "pose"]:
		if e.has(k):
			rec[k] = e[k]
	rec.merge(fd, true)
	results.append(rec)
	var bad := false
	var rs := str(R["result"])
	if rs in ["WHIFF", "TIMEOUT", "NOSTART"]:
		bad = true
	if bad:
		failed.append("%s (%s)" % [e["name"], rs])
	if _over() and rs == "":
		rec["result"] = "TIMEOUT"
		failed.append("%s (TIMEOUT)" % e["name"])
	await tick()


func _finish() -> void:
	_write_index()
	print("GALLERY DONE who=%s entries=%d out=%s" % [who, results.size(), out_dir])
	for f in failed:
		print("GALLERY FAIL ", f)
	done = true
	get_tree().quit(0)


func _write_index() -> void:
	var f := FileAccess.open(out_dir + "/index.json", FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"who": who, "foe": foe, "defend": defend, "hitboxes": show_hb, "entries": results,
			"failed": failed, "complete": done}, "  "))


# ================================================================ state helpers
func _clean(f, active: bool) -> void:
	f.move = null
	f.vel = Vector2.ZERO
	f.stun = 0.0
	f.frozen = 0.0
	f.invuln = 0.0
	f.armor = 0
	f.buffer.clear()
	f.hit_flash = 0.0
	f.air_hits = 0
	f.air_special_used = false
	f.air_dashed = false
	f.light_chain = 0
	f.ac_i = -1
	f.jc_ready = false
	f.pending_knockdown = false
	f.pending_bounce = false
	f.pending_wallsplat = false
	f.tag_attack = false
	f.dhc_pending = false
	f.kd_t = 0.0
	f.kd_tech = false
	f.hard_kd = false
	f.thrown_t = 0.0
	f.hs_victim = false
	f.is_assist = false
	f.gravity = float(f.get_meta("g0", 980.0))
	f.hp = f.max_hp
	f.disp_hp = f.hp
	f.clear_buffs()
	f.state_t = 0.0
	if active:
		f.state = "idle"
		f.on_ground = true
		f.visible = true
		f.position.y = FLOOR
	else:
		f.state = "bench"
		f.visible = false


func _reset_positions(ax: float, d: float, kind: String) -> void:
	ko_mode = false
	if arena.phase != "fight":
		arena.phase = "fight"
		arena.winner = -1
		arena.phase_t = 0.0
	for p in arena.projectiles.duplicate():
		if is_instance_valid(p):
			p.kill()
	arena.projectiles.clear()
	if base_hazards.is_empty():
		base_hazards = arena.hazards.duplicate()
	for hz in arena.hazards.duplicate():
		if is_instance_valid(hz) and not base_hazards.has(hz):
			hz.queue_free()
	arena.hazards = arena.hazards.filter(func(h): return is_instance_valid(h) and not h.is_queued_for_deletion())
	for tm in arena.teams:
		for f in tm.members.duplicate():
			if f.is_minion:  # summoned by an earlier move (drones, clones...)
				tm.members.erase(f)
				tm.active.erase(f)
				f.queue_free()
		for f in tm.members:
			_clean(f, tm.active.has(f))
		tm.combo = 0
		tm.combo_dmg = 0.0
		tm.juggle = 0
	arena.hitstop = 0.0
	arena.slowmo = 1.0
	arena.slowmo_t = 0.0
	arena.shake = 0.0
	arena.darken = 0.0
	arena.flash = 0.0
	arena.impact_t = 0.0
	arena.cam_punch_t = 0.0
	var main = arena.teams[0].active[0]
	main.position.x = ax + (40.0 if kind == "assist" else 0.0)
	main.facing = 1
	var dd = arena.teams[1].active[0]
	dd.position.x = ax + d
	dd.facing = -1
	pin_x = dd.position.x if defend == "block" else -1.0
	ctl0.held = {}
	ctl0.pressed = {}
	ctl1.held = {}
	ctl1.pressed = {}
	var g := 0
	while arena.cutin.visible and g < 120:
		await tick()
		g += 1


func _swap_to(target) -> void:
	var tm = arena.teams[0]
	if tm.active[0] == target:
		return
	var out = tm.active[0]
	tm.active.erase(out)
	out.leave()
	tm.active.append(target)
	target.facing = out.facing
	target.enter_tag(250.0, false)
	var g := 0
	while target.state != "idle" and g < 200:
		await tick()
		g += 1
	await tick(30)
	out.state = "bench"
	out.visible = false


func _fdata(mv: Dictionary, a) -> Dictionary:
	var flags: Array = []
	if a.is_launcher(mv):
		flags.append("launcher")
	for k in ["throw", "super", "knockdown", "wallsplat", "unblockable", "lunge", "invuln", "armor", "multi", "meter_cost", "bounce", "stagger_boss"]:
		if mv.has(k) and mv[k]:
			flags.append(k)
	return {"startup_f": roundi(float(mv.get("startup", 0.05)) * 60.0), "active_f": roundi(float(mv.get("active", 0.05)) * 60.0),
		"recovery_f": roundi(float(mv.get("recovery", 0.1)) * 60.0), "dmg": roundi(float(mv.get("dmg", 0))),
		"guard": a.guard_of(mv), "tier": int(mv.get("tier", 1)), "flags": flags}


func _spacing(mv: Dictionary, a) -> float:
	var hb: Rect2 = mv.get("hitbox", Rect2())
	if hb.size == Vector2.ZERO:
		return 330.0
	var dd = arena.teams[1].active[0]
	var bw: float = dd.body.x
	var dmin: float = a.body.x * 0.5 + bw * 0.5 + 4.0
	var x1: float = (hb.position.x + hb.size.x) * a.unit
	var d := maxf(dmin, x1 - bw * 0.5)
	if mv.has("lunge"):
		d += float((mv["lunge"] as Vector2).x) * 0.12
	return minf(d, 340.0)


func _on_hit(att, _def, dmg: float, mv: Dictionary) -> void:
	if actor != null and att == actor:
		R["hits"] = int(R.get("hits", 0)) + 1
		R["dmg"] = float(R.get("dmg", 0.0)) + dmg
		R["last_tier"] = int(mv.get("tier", 0))


# ================================================================ snapshot
func _caption(e: Dictionary, phase: String, extra: String) -> void:
	var fd: Dictionary = R["fd"]
	var l1 := "%02d  %s" % [int(e["idx"]), str(e["name"])]
	if e["kind"] == "move":
		l1 += "   [%s %s %s]" % [e["btn"], e["dir"], "air" if e["air"] else "ground"]
	else:
		l1 += "   [%s]" % e["kind"]
	var l2 := ""
	if not fd.is_empty():
		l2 = "startup %df  active %df  recovery %df | dmg %d | %s T%d" % [fd["startup_f"], fd["active_f"], fd["recovery_f"], fd["dmg"], fd["guard"], fd["tier"]]
		if (fd["flags"] as Array).size() > 0:
			l2 += " | " + ",".join(fd["flags"])
	if extra != "":
		l2 += "  >> " + extra
	cap = {"l1": l1, "l2": l2, "phase": phase.to_upper()}


func _snap(e: Dictionary, phase: String, extra := "", label := "") -> void:
	_caption(e, label if label != "" else phase, extra)
	var fname := "%02d_%s_%s.png" % [int(e["idx"]), _slug(str(e["name"])), phase]
	capnode.queue_redraw()
	ov.queue_redraw()
	arena.set_physics_process(false)
	if Game.cli.has("dbg"):
		print("SNAP> ", fname)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	if img:
		img.save_png(out_dir + "/" + fname)
		R["files"][phase] = fname
	arena.set_physics_process(true)
	if Game.cli.has("dbg"):
		print("SNAP< ", fname)


# ================================================================ moves
func _run_move(e: Dictionary) -> void:
	var probe = _make_mv(e)
	if probe == null:
		R["result"] = "NOSTART"
		R["notes"].append("move factory returned null")
		return
	var spacings: Array = []
	var ax := 250.0
	if e["kind"] in ["assist"]:
		ax = 170.0
	var hb: Rect2 = probe.get("hitbox", Rect2())
	var melee: bool = hb.size != Vector2.ZERO
	var d0 := _spacing(probe, who_f)
	if defend == "none":
		d0 = 340.0
	spacings = [d0]
	if melee and defend != "none":
		var dmin: float = who_f.body.x * 0.5 + arena.teams[1].active[0].body.x * 0.5 + 4.0
		spacings.append(maxf(dmin, d0 * 0.7))
		spacings.append(d0 * 1.3 + 12.0)
	for i in spacings.size():
		R["hits"] = 0
		R["dmg"] = 0.0
		R["blocked"] = false
		R["result"] = ""
		R["spacing"] = spacings[i]
		await _attempt(e, ax, float(spacings[i]), probe)
		if str(R["result"]) != "WHIFF" or _over():
			break
		R["notes"].append("whiff at spacing %.0f, retried" % spacings[i])
	if str(R["result"]) == "WHIFF":
		R["notes"].append("never connected at any spacing")


func _attempt(e: Dictionary, ax: float, d: float, probe: Dictionary) -> void:
	var a = who_f
	var kind: String = e["kind"]
	await _reset_positions(ax, d, kind)
	var is_super: bool = kind in ["super", "duo"] or probe.get("super", false)
	_speed(2.0 if is_super else 4.0)
	if defend == "block":
		ctl1.held = {"right": true, "down": a.guard_of(probe) == "low"}
	await tick(45)
	actor = a
	var tm = arena.teams[0]
	var mv = null
	if kind == "assist":
		tm.assist_cd = 0.0
		arena.try_assist(tm, e["dir"])
		mv = a.move
	elif kind == "tag":
		arena.try_tag(tm)
		var g := 0
		while a.move == null and g < 160:
			await tick()
			g += 1
		mv = a.move
	elif kind == "duo":
		if not arena.try_duo_super(tm):
			R["notes"].append("try_duo_super refused")
		mv = a.move
	else:
		mv = _make_mv(e)
		if mv != null:
			if not a.can_afford(mv):
				R["notes"].append("can_afford=false (resource not refilled by gallery)")
			if e.get("air", false):
				var hh := 30.0  # hover height: put the hitbox centre about mid-body of the dummy
				var hbx: Rect2 = mv.get("hitbox", Rect2())
				if hbx.size != Vector2.ZERO:
					hh = clampf(40.0 + (hbx.position.y + hbx.size.y * 0.5) * a.unit, 10.0, 60.0)
				a.position.y = FLOOR - hh
				a.vel = Vector2(0, -20)
				a.on_ground = false
				a.state = "jump"
				a.gravity = 250.0
				await tick()
			a.start_move(mv)
	if mv == null or a.move == null:
		R["result"] = "NOSTART"
		R["notes"].append("move did not start")
		_speed(4.0)
		return
	R["fd"] = _fdata(mv, a)
	await _track(e, mv)
	_speed(4.0)
	a.gravity = float(a.get_meta("g0", 980.0))


func _track(e: Dictionary, mv: Dictionary) -> void:
	var a = actor
	var dd = arena.teams[1].active[0]
	var su := float(mv.get("startup", 0.05))
	var ac := float(mv.get("active", 0.05))
	var rc := float(mv.get("recovery", 0.1))
	var melee: bool = (mv.get("hitbox", Rect2()) as Rect2).size != Vector2.ZERO
	var is_super: bool = mv.get("super", false)
	var second := su + (DT if ac > DT * 1.5 else 0.0)
	var got := {}
	var proj_seen := false
	var n := 0
	var end_wait := 0
	while n < 1500 and not _over():
		var cur: bool = is_same(a.move, mv)
		var mt: float = a.move_t
		for p in arena.projectiles:
			if is_instance_valid(p) and not p.dead and p.owner_f == a:
				proj_seen = true
		if defend == "block" and dd.state == "blockstun":
			R["blocked"] = true
		var contacted: bool = int(R["hits"]) > 0 or bool(R["blocked"])
		if n % 20 == 0 and Game.cli.has("dbg"):
			print("DBG n=%d mt=%.3f slow=%.2f frz=%s act=%s hs=%.3f inv=%.2f ph=%s st=%s vis=%s hb=%s hurt=%s" % [n, mt, arena.slowmo, arena.data.get("freeze"), a.move_active(), arena.hitstop, dd.invuln, arena.phase, a.state, a.visible, a.hitbox_world(), dd.hurtbox()])
		if cur and is_super and not got.has("cutin") and arena.cutin.visible and n >= 10:
			got["cutin"] = true
			await _snap(e, "cutin", "", "super cut-in")
		if cur and not got.has("wind") and su > DT * 0.5 and mt < su and mt + DT >= su - 1e-4:
			got["wind"] = true
			await _snap(e, "wind", "", "wind (last startup frame)")
		if not got.has("hit"):
			if contacted:
				got["hit"] = true
				await _snap(e, "hit", _contact_text(), "hit (contact)")
			elif melee and cur and mt >= second - 1e-4 and mt > 0.0:
				got["hit"] = true
				got["pre"] = true
				R["notes"].append("pre-contact: hitbox %s vs hurtbox %s hittable=%s state=%s" % [a.hitbox_world(), dd.hurtbox(), dd.hittable(), dd.state])
				await _snap(e, "hit", "no contact yet", "active frame 2")
			elif not melee and cur and mt >= su + maxf(ac * 0.5, 3.0 * DT) and not proj_seen:
				got["hit"] = true
				await _snap(e, "hit", "no hitbox (utility move)", "active")
		elif got.has("pre") and contacted and not got.has("contact"):
			got["contact"] = true
			await _snap(e, "contact", _contact_text(), "hit (contact)")
		if is_super and not got.has("peak") and arena.impact_t > 0.0 and contacted:
			got["peak"] = true
			await _snap(e, "peak", _contact_text(), "impact frame")
		if cur and not got.has("recov") and mt >= su + ac + rc * 0.5:
			got["recov"] = true
			await _snap(e, "recov", _contact_text() if contacted else "", "mid recovery")
		if not cur:
			var live := false
			for p in arena.projectiles:
				if is_instance_valid(p) and not p.dead and p.owner_f == a:
					live = true
			if (proj_seen and live and not contacted and end_wait < 300):
				end_wait += 1
			elif not got.has("hit") and (contacted or end_wait < 4):
				end_wait += 1  # let a hit that lands in the final tick register
				if end_wait >= 4 and not contacted:
					break
			else:
				break
		await tick()
		n += 1
	if not got.has("hit") and not _over():
		await _snap(e, "hit", "move ended before active frame", "end")
	var rs := "WHIFF"
	if int(R["hits"]) > 0:
		rs = "HIT"
	elif bool(R["blocked"]):
		rs = "BLOCKED"
	elif (not melee and not proj_seen) or float(mv.get("dmg", 0)) <= 0.0:
		rs = "UTILITY"  # buffs, taunts, item tosses: nothing to hit
	elif defend == "none":
		rs = "NO_TARGET"
	if _over():
		rs = "TIMEOUT"
	R["result"] = rs
	R["proj"] = proj_seen
	if proj_seen:
		(R["fd"]["flags"] as Array).append("projectile")
	if got.has("pre") and not got.has("contact") and rs == "WHIFF":
		pass  # the pre-contact frame is the whiff evidence


func _contact_text() -> String:
	if bool(R["blocked"]) and int(R["hits"]) == 0:
		return "BLOCKED"
	return "HIT x%d dmg %d" % [int(R["hits"]), roundi(R["dmg"])]


# ================================================================ auto-combo route
func _run_route(e: Dictionary) -> void:
	var a = who_f
	var first = a.choose_move("light", "n", false)
	var d := 60.0
	if first is Dictionary:
		d = _spacing(first, a)
	R["spacing"] = d
	await _reset_positions(250.0, d, "route")
	_speed(4.0)
	await tick(45)
	actor = a
	R["fd"] = {}
	var dd = arena.teams[1].active[0]
	var steps: Array = []
	var route_len: int = a.auto_combo().size()
	var last_move = null
	var n := 0
	var idle_n := 0
	var seen_hits := 0
	var snaps := 0
	var started := false
	var air_hit := false
	route_hits = []
	while n < 900 and not _over():
		if steps.size() >= route_len + 1 and ctl0.pressed.is_empty():
			break  # route exhausted: further lights are just a loop of the opener
		if n % 4 == 0 and (not started or idle_n < 25):
			ctl0.pressed["light"] = true
			if a.jc_ready:
				ctl0.pressed["up"] = true
		if a.move != null:
			started = true
			idle_n = 0
			if not is_same(a.move, last_move):
				last_move = a.move
				steps.append(_mv_name(a.move))
		elif started:
			idle_n += 1
		if int(R["hits"]) > seen_hits:
			seen_hits = int(R["hits"])
			var nm: String = steps.back() if steps.size() > 0 else "(projectile/summon)"
			var in_air: bool = not a.on_ground
			air_hit = air_hit or in_air
			route_hits.append("%s%s" % [nm, " (air)" if in_air else ""])
			if snaps < 10 and steps.size() > 0:
				snaps += 1
				R["fd"] = _fdata(a.move, a) if is_instance_valid(a) and a.move != null else {}
				await _snap_route(e, snaps, nm)
		if started and idle_n > 40 and a.state in ["idle", "walk", "jump"]:
			break
		await tick()
		n += 1
	ctl0.pressed.clear()
	R["notes"].append("route: " + " > ".join(steps))
	R["notes"].append("hits: " + " > ".join(route_hits))
	R["notes"].append("route total: %d hits, %d dmg, air hit connected: %s" % [int(R["hits"]), roundi(R["dmg"]), air_hit])
	R["result"] = "HIT" if int(R["hits"]) > 0 else "WHIFF"
	if not started:
		R["result"] = "NOSTART"
	if not air_hit:
		R["notes"].append("route never connected in the air (launcher/jump-cancel/ender)")
	if R["files"].has("hit%d" % snaps):
		R["files"]["hit"] = R["files"]["hit%d" % snaps]  # sheet thumbnail = last route hit (ender)
	R["route"] = {"steps": steps, "hits": route_hits, "dmg": roundi(R["dmg"]), "air": air_hit}


func _snap_route(e: Dictionary, k: int, step_name: String) -> void:
	if not is_instance_valid(actor):
		return
	var tmp := e.duplicate()
	tmp["name"] = "AUTO COMBO"
	_caption(tmp, "route", "")
	cap["l1"] = "%02d  AUTO COMBO   step %d: %s" % [int(e["idx"]), k, step_name]
	cap["l2"] = "L mashed, up on jump-cancel  >>  %d hits, %d dmg so far | " % [int(R["hits"]), roundi(R["dmg"])] + " > ".join(route_hits.slice(-4))
	cap["phase"] = "ROUTE HIT %d" % k
	var fname := "%02d_%s_hit%d.png" % [int(e["idx"]), _slug("AUTO COMBO"), k]
	arena.set_physics_process(false)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	if img:
		img.save_png(out_dir + "/" + fname)
		R["files"]["hit%d" % k] = fname
	arena.set_physics_process(true)


# ================================================================ state poses
func _wait_until(cond: Callable, cap_ticks: int) -> bool:
	var g := 0
	while g < cap_ticks and not _over():
		if cond.call():
			return true
		await tick()
		g += 1
	return false


func _run_pose(e: Dictionary) -> void:
	var a = who_f
	R["spacing"] = 90.0
	await _reset_positions(250.0, 90.0, "pose")
	_speed(4.0)
	await tick(45)
	actor = a
	var ok := true
	match e["pose"]:
		"idle":
			await tick(10)
		"walk":
			ctl0.held = {"right": true}
			ok = await _wait_until(func(): return a.state == "walk", 20)
			await tick(8)
		"dash":
			ctl0.pressed = {"dash": true}
			ok = await _wait_until(func(): return a.state == "dash", 20)
			await tick(4)
		"backdash":
			ctl0.pressed = {"backdash": true}
			ok = await _wait_until(func(): return a.state == "backdash", 20)
			await tick(5)
		"jump":
			ctl0.pressed = {"up": true}
			await tick(3)
			ok = await _wait_until(func(): return not a.on_ground and a.vel.y > -30.0, 90)
		"airdash":
			ctl0.pressed = {"up": true}
			await tick(8)
			ctl0.pressed = {"dash": true}
			ok = await _wait_until(func(): return a.state == "airdash", 30)
			await tick(4)
		"crouch":
			ctl0.held = {"down": true}
			ok = await _wait_until(func(): return a.state == "crouch", 20)
			await tick(6)
		"block_high", "block_low":
			if e["pose"] == "block_low":
				ctl0.held = {"down": true}
			a.state = "blockstun"
			a.stun = 5.0
			await tick(8)
		"hit_high", "hit_low":
			a.state = "hitstun"
			a.stun = 5.0
			a.last_hit_low = e["pose"] == "hit_low"
			await tick(6)
		"launched":
			a.state = "hitstun"
			a.stun = 5.0
			a.on_ground = false
			a.position.y = FLOOR - 20.0
			a.vel = Vector2(-150, -300)
			await tick(10)
		"knockdown", "getup":
			a.knockdown()
			a.hard_kd = true
			ok = await _wait_until(func(): return a.on_ground, 120)
			if e["pose"] == "knockdown":
				await tick(8)
			else:
				ok = await _wait_until(func(): return a._pose_name() == "getup", 150)
		"ko":
			ko_mode = true
			a.die()
			ok = await _wait_until(func(): return a.on_ground, 120)
			await tick(12)
		"win":
			arena.phase = "end"
			arena.winner = 0
			arena.phase_t = 0.0
			await tick(30)
	R["fd"] = {}
	_caption(e, "pose", "state=%s pose=%s" % [a.state, a._pose_name()] + ("" if ok else "  (condition not reached)"))
	cap["l1"] = "%02d  POSE: %s" % [int(e["idx"]), str(e["name"])]
	await _snap_pose(e)
	ctl0.held = {}
	ko_mode = false
	if not ok:
		R["notes"].append("pose condition not reached")
	R["result"] = "POSE" if ok else "POSE_MISSED"


func _snap_pose(e: Dictionary) -> void:
	var fname := "%02d_%s_pose.png" % [int(e["idx"]), _slug(str(e["name"]))]
	capnode.queue_redraw()
	arena.set_physics_process(false)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	if img:
		img.save_png(out_dir + "/" + fname)
		R["files"]["pose"] = fname
	arena.set_physics_process(true)
