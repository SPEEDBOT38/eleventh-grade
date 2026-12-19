extends RefCounted
## CPU brain v2. One instance per team (arena.teams[i].ctl); a Brain per fighter holds the state.
## get_input(f, arena) -> {"held": {...}, "pressed": {...}}. Kits may still override ai_think (non-null wins).
##
## Move knowledge: fighter.ai_moves() -> Array of {"btn","dir","air","min","max","w","need": Callable(f)->bool,"tag"}
## (tag: String or Array: poke heavy low overhead launcher antiair zone mobility reversal grab). Missing numbers are
## filled by probing choose_move(btn, dir, air). Without ai_moves() the whole table is derived by probing.
## Humanisation: enemy state is read through a delay buffer (15/10/6 f by level), decisions come on a cadence, plans are
## committed, combo steps and blocks are botched with a level-scaled probability. CLI: --ai0=LV --ai1=LV --ailog.

const FREE := ["idle", "walk", "crouch", "run", "dash"]
const DIRS := ["n", "f", "b", "d", "u"]
const MOB_PILE_ON := 0.5  ## chance per decision that a second mob attacks while another holds the attack token (global mob aggression knob)

var level := 0.5
var memory := {}  ## free scratch space for ai_think overrides
var brains := {}
var lg := {}  ## --ailog counters
var _hooked := false


func _init(lv := 0.5) -> void:
	var diff = Game.state.get("settings", {}).get("difficulty", 1.0)
	level = clampf(lv * (float(diff) if typeof(diff) in [TYPE_INT, TYPE_FLOAT] else 1.0), 0.0, 1.0)


func delay_frames() -> int:
	return 15 if level < 0.4 else (10 if level < 0.7 else 6)


func cnt(k: String, n := 1) -> void:
	lg[k] = int(lg.get(k, 0)) + n


func get_input(f, arena) -> Dictionary:
	if not _hooked:
		_hooked = true
		var key := "ai%d" % f.team
		if Game.cli.has(key):
			level = clampf(float(Game.cli[key]), 0.0, 1.0)
		if Game.cli.has("ailog"):
			arena.finished.connect(_on_finished.bind(arena, f.team))
	var id: int = f.get_instance_id()
	if not brains.has(id):
		var b := Brain.new()
		b.ai = self
		b.f = f
		b.arena = arena
		brains[id] = b
	return brains[id].run()


func _on_finished(won: bool, arena, team: int) -> void:
	var hp := []
	for tm in arena.teams:
		var s := 0.0
		for m in tm.members:
			s += maxf(0.0, m.hp) / m.max_hp
		hp.append(snappedf(s, 0.01))
	var d := {}
	for k in arena.data:
		if str(k).begins_with("cnt_") or str(k).ends_with("_count"):
			d[k] = arena.data[k]
	var mc: int = int(arena.stats.get("max_combo", 0))
	print("AILOG team=%d lvl=%.2f won0=%s time=%.1f hp=%s maxcombo=%d own=%s arena=%s" % [team, level, won, float(arena.stats.get("time", 0.0)), hp, mc, lg, d])
	arena.get_tree().quit()


# ====================================================================================== per-fighter brain
class Brain extends RefCounted:
	var ai
	var f
	var arena
	var e = null
	var table: Array = []
	var tags := {}
	var built := false
	var hist: Array = []
	var s := {}  ## delayed enemy snapshot
	var fr := 0
	var plan: Array = []
	var plan_commit := false
	var think_t := 20
	var guard_t := 0
	var guard_low := false
	var threat_prev := false
	var proj_f := 0
	var seen_low := 1.0
	var seen_high := 1.0
	var blk_seen := 0.0
	var last_acts: Array = []
	var used := {}
	var cd_t := 0
	var punish_cd := 0
	var e_air_f := 0
	var prev_state := ""
	var tech_roll := false
	var wake_t := 0
	var combo_prev := 0
	var blk_chained := false
	var team_t := 30
	var atk_edge := -999
	var route_done := false
	var tow := "right"
	var away := "left"
	var dx := 0.0
	var dist := 0.0
	var gap := 0.0
	var lvl := 0.5
	var tm = null
	var kite_f := 0
	var chase_f := 0

	func dly() -> int:
		return 15 if lvl < 0.4 else (10 if lvl < 0.7 else 6)

	func run() -> Dictionary:
		e = arena.nearest_enemy(f)
		if e == null:
			return {"held": {}, "pressed": {}}
		lvl = ai.level
		tm = arena.teams[f.team]
		if not built:
			_build()
		_observe()
		var r = f.ai_think(ai, arena) if f.has_method("ai_think") else null
		if r != null and f.is_mob:  # kite limit: a mob may retreat ~3 s, then the default brain makes it stand and fight
			kite_f += 1
			if kite_f > 180:
				r = null
				if kite_f > 300:
					kite_f = 0
		elif r == null:
			kite_f = maxi(0, kite_f - 2)
		if r != null:
			return r
		var out := _think()
		# chase: close on a retreating target with dashes (player-side AI vs kiters)
		if not f.is_mob and out["pressed"].is_empty() and f.state in FREE and gap > 90.0 and absf(e.vel.x) > 20.0 and signf(e.vel.x) == signf(e.position.x - f.position.x):
			chase_f += 1
			if chase_f > 45 and chase_f % 30 == 0:
				out["held"][tow] = true
				out["pressed"]["dash"] = true
		else:
			chase_f = 0
		prev_state = f.state
		return out

	# ---------------------------------------------------------------- move table
	func _build() -> void:
		built = true
		var src: Array = []
		if f.has_method("ai_moves"):
			for m in f.ai_moves():
				var en := _entry(str(m.get("btn", "light")), str(m.get("dir", "n")), bool(m.get("air", false)), m)
				if not en.is_empty():
					src.append(en)
		else:
			var seen := {}
			for btn in ["light", "heavy", "special"]:
				for air in [false, true]:
					for d in DIRS:
						var en := _entry(btn, d, air, {})
						if en.is_empty():
							continue
						var key: String = "%s|%s|%s" % [btn, en["name"], air]
						if seen.has(key):
							continue
						seen[key] = true
						src.append(en)
		table = src
		for en in table:
			for t in en["tag"]:
				tags[t] = true

	func _entry(btn: String, dir: String, air: bool, ov: Dictionary) -> Dictionary:
		var mv = f.choose_move(btn, dir, air)
		if mv == null:
			return {}
		return _entry_from(mv, btn, dir, air, ov)

	func _entry_from(mv: Dictionary, btn: String, dir: String, air: bool, ov: Dictionary) -> Dictionary:
		mv["_air"] = air
		var u: float = f.unit
		var hb: Rect2 = mv.get("hitbox", Rect2())
		var proj: bool = hb.size == Vector2.ZERO
		var lunge: float = absf((mv.get("lunge", Vector2.ZERO) as Vector2).x)
		var su: float = float(mv.get("startup", 0.1))
		var act: float = float(mv.get("active", 0.1))
		var tot: float = su + act + float(mv.get("recovery", 0.2))
		var kb: Vector2 = mv.get("kb", Vector2.ZERO)
		var guard: String = f.guard_of(mv)
		var launch: bool = f.is_launcher(mv)
		var tg: Array = []
		var mn := 0.0
		var mx := 0.0
		if proj:
			if str(mv.get("name", "")) == "TAUNT":
				return {}
			tg.append("zone")
			mn = 70.0
			mx = 420.0
		else:
			mn = maxf(0.0, hb.position.x * u)
			mx = hb.end.x * u + lunge * 0.12
			if mv.get("throw", false):
				tg.append("grab")
			if btn == "light" and not air and su <= 0.1 and tot <= 0.34:
				tg.append("poke")
			if btn == "heavy" or float(mv.get("dmg", 0)) >= 80.0:
				tg.append("heavy")
			if guard == "low":
				tg.append("low")
			if guard == "high" and not air:
				tg.append("overhead")
			if launch and not air:
				tg.append("launcher")
			if dir == "u" or hb.position.y * u < -52.0 or launch:
				tg.append("antiair")
			if lunge >= 240.0:
				tg.append("mobility")
				mx += lunge * 0.1
		if float(mv.get("invuln", 0.0)) >= 0.15 and su <= 0.14 and not air:
			tg.append("reversal")
		var en := {"name": str(mv.get("name", btn)), "btn": btn, "dir": dir, "air": air, "min": mn, "max": mx, "w": 1.0, "su": su, "act": act, "tot": tot,
			"dmg": float(mv.get("dmg", 0.0)), "cd": float(mv.get("cd", 0.0)), "tag": tg, "need": null}
		for k in ov:
			if k == "tag":
				en["tag"] = ov[k] if ov[k] is Array else [ov[k]]
			elif k in ["min", "max", "w", "need", "su", "cd"]:
				en[k] = ov[k]
		if en["tag"].is_empty():
			en["tag"] = ["heavy"] if btn != "light" else ["poke"]
		return en

	## live super entry (kits gate super_move() on charges etc.); {} when unavailable
	func _sup() -> Dictionary:
		if tm.meter < 100.0 or f.locked_buttons.has("super"):
			return {}
		var sm = f.super_move()
		if sm == null or tm.meter < float(sm.get("meter_cost", 100.0)):
			return {}
		return _entry_from(sm, "super", "n", false, {})

	func has(tag: String) -> bool:
		return tags.has(tag)

	func _ok(en: Dictionary) -> bool:
		if en["cd"] > 0.0 and fr - int(used.get(en["name"], -9999)) < int(en["cd"] * 60.0):
			return false
		if en["need"] is Callable and not (en["need"] as Callable).call(f):
			return false
		return true

	## weighted choice among entries having any of `want` tags, in reach at `g`.
	func pick_entry(want: Array, g: float, air := false, lead := 6.0) -> Dictionary:
		var tot := 0.0
		var cands: Array = []
		for en in table:
			if en["air"] != air or not _ok(en):
				continue
			var hit: bool = want.is_empty()
			for t in want:
				if en["tag"].has(t):
					hit = true
			if not hit or g > en["max"] or (en["min"] > 12.0 and g < en["min"] - lead):
				continue
			if not want.has("zone") and en["tag"].has("zone"):
				continue
			var w: float = en["w"] * (1.0 + en["dmg"] / 150.0)
			cands.append([en, w])
			tot += w
		if cands.is_empty():
			return {}
		var r := randf() * tot
		for c in cands:
			r -= c[1]
			if r <= 0.0:
				return c[0]
		return cands[0][0]

	func range_of(tag: String, dflt: float) -> float:
		var m := 0.0
		for en in table:
			if en["tag"].has(tag) and not en["air"]:
				m = maxf(m, en["max"])
		return m if m > 0.0 else dflt

	# ---------------------------------------------------------------- observation
	func _observe() -> void:
		fr += 1
		dx = e.position.x - f.position.x
		dist = absf(dx)
		gap = dist - e.body.x * 0.5
		tow = "right" if dx > 0.0 else "left"
		away = "left" if dx > 0.0 else "right"
		var sn := {"atk": false, "rec": false, "guard": "mid", "thr": false, "reach": 0.0, "gap": gap, "air": not e.on_ground, "state": e.state, "vy": e.vel.y, "name": ""}
		if e.state == "attack" and e.move != null:
			var m: Dictionary = e.move
			var su: float = float(m.get("startup", 0.05))
			var act: float = float(m.get("active", 0.05))
			sn["atk"] = e.move_t < su + act + 0.04
			sn["rec"] = e.move_t >= su + act
			sn["guard"] = str(m.get("_guard", "mid"))
			sn["thr"] = bool(m.get("throw", false))
			sn["name"] = str(m.get("name", ""))
			var hb: Rect2 = m.get("hitbox", Rect2())
			if hb.size != Vector2.ZERO:
				sn["reach"] = hb.end.x * e.unit + absf((m.get("lunge", Vector2.ZERO) as Vector2).x) * 0.12
		hist.append(sn)
		if hist.size() > 20:
			hist.pop_front()
		var was_atk: bool = s.get("atk", false)
		s = hist[maxi(0, hist.size() - 1 - dly())]
		if s["atk"] and not was_atk and s["reach"] > 0.0:
			atk_edge = fr
			if s["guard"] == "low":
				seen_low += 1.0
			elif s["guard"] == "high":
				seen_high += 1.0
		blk_seen = blk_seen * 0.997 + (0.02 if e.state == "blockstun" else 0.0)
		e_air_f = e_air_f + 1 if not e.on_ground else 0
		cd_t -= 1
		punish_cd -= 1
		ai.lg["meter_max"] = maxi(int(ai.lg.get("meter_max", 0)), int(tm.meter))
		var n: int = arena.teams[e.team].combo
		if combo_prev >= 3 and n == 0:
			ai.cnt("combos")
		if n > 0:
			ai.lg["max_combo"] = maxi(int(ai.lg.get("max_combo", 0)), n)
		combo_prev = n

	func _toward(h: Dictionary) -> Dictionary:
		var o := {}
		for k in h:
			if k == "T":
				o[tow] = true
			elif k == "A":
				o[away] = true
			else:
				o[k] = h[k]
		return o

	func _stat(k: String) -> void:
		ai.cnt(k)

	# ---------------------------------------------------------------- main switch
	func _think() -> Dictionary:
		if f.is_mob:
			return _mob()
		match f.state:
			"hitstun":
				plan.clear()
				return _hitstun()
			"knockdown":
				plan.clear()
				return _knockdown()
			"blockstun":
				plan.clear()
				return _blockstun()
			"attack":
				return _attack_state()
			"bench", "leaving", "tag_in", "frozen", "ko", "backdash":
				if f.state != "backdash":
					plan.clear()
				return {"held": {}, "pressed": {}}
		blk_chained = false
		if prev_state == "knockdown":
			wake_t = 20
		wake_t -= 1
		var out := {"held": {}, "pressed": {}}
		# team actions on the decision cadence
		team_t -= 1
		if team_t <= 0 and plan.is_empty() and f.on_ground:
			team_t = 12
			if _team_decide(out):
				return out
		if not f.on_ground:
			if not plan.is_empty():
				return _run_plan()
			return _air()
		_guard_update()
		# PUNISH: enemy recovering (seen through the delay)
		if plan.is_empty() and s["rec"] and punish_cd <= 0 and gap < 140.0 and not s["thr"]:
			punish_cd = 40
			_stat("deck_PUNISH")
			_act("punish")
		elif plan.is_empty() and wake_t > 0 and wake_t < 19 and gap < 90.0 and randf() < 0.012 + 0.03 * lvl:
			_stat("deck_WAKEUP")
			_act("reversal")
		elif plan.is_empty() and e_air_f >= dly() and e.vel.y > 0.0 and gap < range_of("antiair", 60.0) + 25.0 and think_t < 12:
			_stat("deck_ANTI_AIR")
			_act("antiair")
		elif plan.is_empty() and e.state == "knockdown" and e.on_ground and think_t <= 0:
			_stat("deck_OKI")
			_act("oki")
		if guard_t > 0 and (plan.is_empty() or not plan_commit):
			return _guard_out()
		if not plan.is_empty():
			return _run_plan()
		if think_t <= 0:
			_decide()
			think_t = int(lerpf(24.0, 8.0, lvl) * randf_range(0.7, 1.3))
			if f.has_buff("backbencher"):
				think_t = int(think_t * 0.5)
			if not plan.is_empty():
				return _run_plan()
		think_t -= 1
		return _posture()

	# default movement between decisions: hold spacing near poke range
	func _posture() -> Dictionary:
		var h := {}
		var pr := range_of("poke", f.ai_range * f.unit)
		if e.state in ["knockdown"]:
			h[tow] = true
		elif gap > pr + 6.0 and e.state != "attack":
			h[tow] = true
		elif gap < pr * 0.4 and randf() < 0.3:
			h[away] = true
		return {"held": h, "pressed": {}}

	# ---------------------------------------------------------------- defence
	func _guard_update() -> void:
		var thr := false
		var gd: String = s["guard"]
		if s["atk"] and not s["thr"] and s["gap"] <= s["reach"] + 28.0 and s["reach"] > 0.0:
			thr = true
		proj_f = proj_f + 1 if arena.enemy_projectile_near(f, 95.0) else 0
		if proj_f >= maxi(2, dly() / 2):
			thr = true
			gd = "mid"
		if thr:
			if not threat_prev:
				var correct := randf() < 0.55 + 0.43 * lvl
				if gd == "mid":
					guard_low = randf() < 0.55
				else:
					guard_low = (gd == "low") == correct
					_stat("blk_ok" if correct else "blk_bad")
				if randf() < (1.0 - lvl) * 0.22:
					_stat("blk_lapse")
				else:
					guard_t = 6
			elif guard_t > 0:
				guard_t = maxi(guard_t, 6)
		elif s["thr"] and s["gap"] < 60.0 and randf() < 0.03 + 0.12 * lvl:
			_stat("tech_try")
			plan.clear()
			plan.append({"h": {}, "p": {"heavy": true}, "n": 1})
		threat_prev = thr
		guard_t -= 1

	func _guard_out() -> Dictionary:
		var h := {away: true}
		if guard_low:
			h["down"] = true
		return {"held": h, "pressed": {}}

	func _blockstun() -> Dictionary:
		var out := _guard_out()
		if s["atk"] and s["reach"] > 0.0 and s["guard"] != "mid":
			guard_low = (s["guard"] == "low") == (randf() < 0.55 + 0.43 * lvl)
			out = _guard_out()
		if lvl > 0.45 and tm.meter >= 25.0 and randf() < 0.012 * lvl and not s["atk"]:
			out["pressed"]["light"] = true  # push block
			_stat("pushblock")
		return out

	func _hitstun() -> Dictionary:
		var out := {"held": {}, "pressed": {}}
		if tm.max_active != 1 or f.state_t < 0.12:
			return out
		var hpr: float = f.hp / f.max_hp
		var dead := false
		for m in tm.members:
			if m != f and m.hp <= 0.0 and not m.is_minion:
				dead = true
		if dead and not tm.bb_used and hpr < 0.45 and randf() < 0.03 + 0.04 * lvl:
			out["pressed"]["tag"] = true
			_stat("backbencher")
		elif arena.partner_of(f) != null and tm.meter >= 100.0 and hpr < 0.5 and int(arena.teams[f.team].combo) >= 4 and randf() < 0.012 + 0.02 * lvl:
			out["pressed"]["tag"] = true
			_stat("tag_escape")
		return out

	func _knockdown() -> Dictionary:
		var out := {"held": {}, "pressed": {}}
		if not f.on_ground:
			tech_roll = randf() < 0.1 + 0.7 * lvl
			return out
		if tech_roll and not f.hard_kd and not f.kd_tech and f.kd_t < 0.25 and f.kd_t > 0.04:
			out["pressed"]["light"] = true
			if randf() < 0.5:
				out["held"][tow if randf() < 0.4 else away] = true
			tech_roll = false
			_stat("kdtech")
		return out

	# ---------------------------------------------------------------- attack state: combos, DHC, pressure
	func _attack_state() -> Dictionary:
		var out := {"held": {}, "pressed": {}}
		var mv = f.move
		if mv == null:
			return out
		var connected: bool = mv.get("_connected", false)
		# DHC: once my super has landed (or its startup is over) and 100 meter is banked
		if mv.get("super", false) and not mv.get("_ai_dhc", false) and not f.is_assist and (connected or f.move_t > float(mv.get("startup", 0.2)) + 0.1):
			mv["_ai_dhc"] = true
			if _can_dhc() and randf() < 0.45 + 0.45 * lvl:
				out["pressed"]["tag"] = true
				_stat("dhc")
				return out
		if not connected:
			return out
		plan.clear()
		if e.state == "blockstun":
			if not blk_chained and cd_t <= 0:
				blk_chained = true
				cd_t = 8
				if randf() < 0.35 + 0.35 * lvl:
					out["pressed"]["light"] = true
				elif randf() < 0.3 and has("heavy"):
					out["pressed"]["heavy"] = true
			return out
		if e.state != "hitstun" and e.on_ground:
			return out
		return _combo(out, mv)

	func _can_dhc() -> bool:
		if tm.meter < 100.0 or tm.max_active != 1:
			return false
		var p = arena.partner_of(f)
		return p != null and p.state == "bench" and p.super_move() != null

	func _combo(out: Dictionary, mv: Dictionary) -> Dictionary:
		if cd_t > 0:
			return out
		var route: Array = f.auto_combo()
		if randf() < lerpf(0.30, 0.04, lvl):
			cd_t = randi_range(10, 26)
			_stat("combo_drop")
			return out
		cd_t = randi_range(int(lerpf(11.0, 7.0, lvl)), int(lerpf(14.0, 10.0, lvl)))
		var n: int = arena.teams[e.team].combo
		# super cancel / finisher
		var sup := _sup()
		if not sup.is_empty() and mv.get("btn", "") != "super" and n >= 2:
			var est: float = float(sup["dmg"]) * 0.55
			var save: bool = tm.meter < 200.0 and _bench_ready() and arena.partner_of(f).super_move() != null and randf() < 0.75  # bank 200 for a DHC
			if e.hp <= est or tm.meter >= 200.0 or (not save and ((n >= 4 and randf() < 0.3 + 0.4 * lvl) or randf() < 0.05)):
				out["pressed"]["super"] = true
				_stat("super")
				return out
		# assist extension
		if n >= 2 and tm.assist_cd <= 0.0 and _bench_ready() and randf() < 0.08 + 0.12 * lvl:
			out["pressed"]["assist"] = true
			_stat("assist")
			return out
		var in_route: bool = f.jc_ready or (f.ac_i >= 1 and f.ac_i < route.size())
		if f.ac_i >= route.size() and not route_done:
			route_done = true
			_stat("route_done")
		if f.ac_i < route.size() and f.ac_i >= 1 or f.jc_ready:
			route_done = false
		if in_route:
			out["pressed"]["light"] = true
			if f.jc_ready and randf() < 0.3:
				out["pressed"]["up"] = true
			return out
		# manual ender: next rank up
		var cur: String = str(mv.get("btn", "light"))
		var air: bool = not f.on_ground
		var order := ["heavy", "special"] if cur == "light" else (["special"] if cur == "heavy" else [])
		for b in order:
			if air and b == "special" and f.air_special_used:
				continue
			out["pressed"][b] = true
			return out
		return out

	func _bench_ready() -> bool:
		var p = arena.partner_of(f)
		return p != null and p.state == "bench" and tm.max_active == 1

	# ---------------------------------------------------------------- team decisions (tag / backbencher / duo)
	func _team_decide(out: Dictionary) -> bool:
		if tm.max_active != 1:
			return false
		var hpr: float = f.hp / f.max_hp
		var p = arena.partner_of(f)
		if p == null:
			var dead := false
			for m in tm.members:
				if m != f and m.hp <= 0.0 and not m.is_minion:
					dead = true
			if dead and not tm.bb_used and hpr < 0.4 and randf() < 0.5:
				out["pressed"]["tag"] = true
				_stat("backbencher")
				return true
			return false
		if p.state != "bench":
			return false
		var safe: bool = not s["atk"] and gap > 70.0
		if hpr < 0.35 and p.hp / p.max_hp > hpr + 0.2 and safe and randf() < 0.45:
			out["pressed"]["tag"] = true
			_stat("tag_out")
			return true
		if tm.meter >= 200.0 and gap > 30.0 and gap < 260.0 and not s["atk"] and (Game.chem(f.id, p.id) >= 2 or arena.cfg.get("duo_unlocked", false)) and randf() < 0.4:
			out["held"]["assist"] = true
			out["pressed"]["super"] = true
			_stat("duo_super")
			return true
		if gap > 170.0 and hpr > 0.5 and p.hp / p.max_hp > 0.7 and randf() < 0.05 * lvl:
			out["pressed"]["tag"] = true  # tag-in attack as an approach
			_stat("tag_in_attack")
			return true
		return false

	# ---------------------------------------------------------------- decks
	func _decide() -> void:
		var close_r := range_of("poke", f.ai_range * f.unit)
		var deck := "FAR"
		var pressured: bool = fr - atk_edge < 50
		if gap <= close_r + 10.0:
			deck = "CLOSE"
		elif gap <= close_r + 90.0:
			deck = "MID"
		if gap < close_r + 70.0 and (s["atk"] or pressured) and tm != null:
			deck = "DEFENSE"
		_stat("deck_" + deck)
		var w: Array = []
		var has_zone := has("zone")
		var assist_ok: bool = tm.assist_cd <= 0.0 and _bench_ready()
		var meter_ok: bool = not _sup().is_empty()
		match deck:
			"FAR":
				w = [["walk_in", 3.0], ["dash_in", 1.0 + 2.0 * lvl], ["jump_in", 1.2], ["airdash_in", 0.3 + 1.2 * lvl], ["wait", 0.8],
					["zone", 3.5 if has_zone else 0.0], ["taunt", 0.8 if e.id == "rage" else 0.1], ["assist_cover", 0.9 * lvl if assist_ok else 0.0]]
			"MID":
				w = [["poke", 3.0], ["heavy", 1.2], ["dash_in", 1.5 + lvl], ["jump_in", 1.2], ["walk_in", 1.5], ["backstep", 0.8], ["wait", 0.4],
					["zone", 1.5 if has_zone else 0.0], ["mobility", 1.4 if has("mobility") else 0.0], ["assist_cover", 0.7 * lvl if assist_ok else 0.0]]
			"CLOSE":
				w = [["light_string", 3.0], ["low_poke", 2.5 if has("low") else 1.2], ["overhead", 1.6 if has("overhead") else 0.6], ["throw", 1.5 + 4.0 * blk_seen],
					["frame_trap", 1.5], ["heavy", 1.2], ["special", 1.2], ["launcher", 1.4 if has("launcher") else 0.0], ["backdash_bait", 0.4 + 0.5 * lvl],
					["block", 0.7], ["super", 1.0 if meter_ok else 0.0]]
				if f.has_buff("backbencher"):
					w.append(["light_string", 3.0])
			"DEFENSE":
				w = [["block", 4.0], ["backdash", 1.2], ["reversal", (1.0 + lvl) if has("reversal") else 0.3], ["mash_tech", 1.0], ["poke", 1.0 + lvl],
					["throw", 0.7], ["assist_cover", 1.2 if assist_ok else 0.0]]
		_act(_weighted(w))

	func _weighted(w: Array) -> String:
		var tot := 0.0
		var ws: Array = []
		for it in w:
			var x: float = it[1]
			if it[0] in last_acts:
				x *= 0.4 if last_acts.back() == it[0] else 0.7
			ws.append(x)
			tot += x
		var r := randf() * tot
		for i in w.size():
			r -= ws[i]
			if r <= 0.0 and ws[i] > 0.0:
				last_acts.append(w[i][0])
				if last_acts.size() > 3:
					last_acts.pop_front()
				return w[i][0]
		return "walk_in"

	# ---------------------------------------------------------------- plan building
	func _add(h: Dictionary, p: Dictionary, n := 1) -> void:
		plan.append({"h": h, "p": p, "n": n})

	func _atk_step(cats: Array, n := 24) -> void:
		plan.append({"dyn": "atk", "cats": cats, "n": n})

	func _en_press(en: Dictionary) -> Dictionary:
		var h := {}
		match en["dir"]:
			"f":
				h["T"] = true
			"b":
				h["A"] = true
			"d":
				h["down"] = true
			"u":
				h["up"] = true
		used[en["name"]] = fr
		return {"h": h, "p": {en["btn"]: true}, "n": 1}

	func _act(name: String) -> void:
		plan.clear()
		plan_commit = true
		_stat("act_" + name)
		match name:
			"walk_in":
				plan_commit = false
				_add({"T": true}, {}, randi_range(14, 34))
			"dash_in":
				_add({"T": true}, {"dash": true}, 1)
				_add({"T": true}, {}, randi_range(6, 16))
				_atk_step(["poke", "heavy"], 20)
			"jump_in":
				_add({"T": true}, {"up": true}, 1)
				_add({"T": true}, {}, randi_range(8, 18))
				plan.append({"dyn": "air_atk", "n": 50, "age": 0})
			"airdash_in":
				_add({"T": true}, {"up": true}, 1)
				_add({"T": true}, {}, randi_range(10, 16))
				_add({"T": true}, {"dash": true}, 1)
				plan.append({"dyn": "air_atk", "n": 40, "age": 0})
			"zone":
				var en := pick_entry(["zone"], gap)
				if en.is_empty():
					_add({"T": true}, {}, 20)
				else:
					plan.append(_en_press(en))
					_add({}, {}, randi_range(10, 24))
			"taunt":
				plan_commit = false
				_add({}, {"taunt": true}, 1)
			"wait":
				plan_commit = false
				_add({}, {}, randi_range(8, 22))
			"assist_cover":
				_add({"down": randf() < 0.3}, {"assist": true}, 1)
				_add({"T": true}, {"dash": true} if randf() < 0.5 else {}, 1)
				_add({"T": true}, {}, randi_range(8, 20))
				_stat("assist")
			"poke":
				_atk_step(["poke"], 26)
			"heavy":
				_atk_step(["heavy", "poke"], 26)
			"special":
				_atk_step(["heavy", "zone"] if randf() < 0.3 else ["heavy"], 20)
			"launcher":
				_atk_step(["launcher"], 20)
			"mobility":
				_atk_step(["mobility"], 30)
			"backstep":
				plan_commit = false
				_add({"A": true}, {}, randi_range(10, 22))
			"light_string":
				_atk_step(["poke"], 20)
				_add({}, {}, randi_range(6, 10))
				_atk_step(["poke"], 6)
			"low_poke":
				var en := pick_entry(["low"], gap)
				if en.is_empty():
					_add({"down": true}, {"light": true}, 1)
				else:
					plan.append(_en_press(en))
			"overhead":
				var en := pick_entry(["overhead"], gap)
				if en.is_empty():
					_act("jump_in")
				else:
					plan.append(_en_press(en))
			"throw":
				plan.append({"dyn": "throw", "n": 24})
			"frame_trap":
				_atk_step(["poke"], 10)
				_add({}, {}, randi_range(12, 17))
				_atk_step(["heavy", "poke"], 6)
			"backdash_bait", "backdash":
				plan_commit = name == "backdash_bait"
				_add({"A": true}, {"backdash": true}, 1)
				_add({}, {}, randi_range(8, 14))
				if name == "backdash_bait":
					_atk_step(["launcher", "heavy", "poke"], 24)
			"block":
				plan.clear()
				plan_commit = false
				guard_t = randi_range(22, 50)
				guard_low = randf() < seen_low / (seen_low + seen_high)
			"reversal":
				var en := pick_entry(["reversal"], gap)
				if en.is_empty():
					_add({"A": true}, {"backdash": true}, 1)
				else:
					plan.append(_en_press(en))
			"mash_tech":
				_add({}, {"heavy": true}, 1)
				_stat("tech_try")
			"super":
				var sup := _sup()
				if sup.is_empty() or gap > sup["max"] + 30.0:
					_act("light_string")
				else:
					_add({}, {"super": true}, 1)
					_stat("super")
			"punish":
				var en := pick_entry(["launcher", "heavy", "poke"], gap)
				var sup := _sup()
				if not en.is_empty() and not sup.is_empty() and randf() < 0.2 and gap <= sup["max"]:
					_add({}, {"super": true}, 1)
					_stat("super")
				elif not en.is_empty():
					plan.append(_en_press(en))
				elif gap < 150.0:
					_add({"T": true}, {"dash": true}, 1)
					_add({"T": true}, {}, 6)
					_atk_step(["launcher", "heavy", "poke"], 18)
			"antiair":
				var r := randf()
				if r < 0.35 + 0.55 * lvl:
					var en := pick_entry(["antiair"], gap)
					if en.is_empty():
						guard_t = 30
						guard_low = false
					else:
						plan.append(_en_press(en))
				elif r < 0.9:
					plan_commit = false
					guard_t = 28
					guard_low = false
				else:
					_add({"A": true}, {"backdash": true}, 1)
			"oki":
				plan.append({"dyn": "oki", "n": 120, "pick": _weighted_oki()})
			_:
				plan_commit = false
				_add({"T": true}, {}, 12)

	func _weighted_oki() -> String:
		var r := randf() * 6.0
		return "meaty" if r < 3.0 else ("throw" if r < 5.0 else "bait")

	# ---------------------------------------------------------------- plan execution
	func _run_plan() -> Dictionary:
		var st: Dictionary = plan[0]
		if st.has("dyn"):
			return _dyn(st)
		var held := _toward(st["h"])
		var pressed: Dictionary = st["p"].duplicate()
		st["p"] = {}
		st["n"] -= 1
		if st["n"] <= 0:
			plan.pop_front()
			if plan.is_empty():
				plan_commit = false
		for k in pressed:
			if k in ["dash", "backdash"] and f.on_ground and f.state not in FREE:
				pressed.erase(k)
		return {"held": held, "pressed": pressed}

	func _pop() -> void:
		plan.pop_front()
		if plan.is_empty():
			plan_commit = false

	func _dyn(st: Dictionary) -> Dictionary:
		var out := {"held": {}, "pressed": {}}
		st["n"] -= 1
		if st["n"] < 0:
			_pop()
			return out
		match st["dyn"]:
			"atk":
				var en := pick_entry(st["cats"], gap)
				if not en.is_empty():
					_pop()
					var ps := _en_press(en)
					return {"held": _toward(ps["h"]), "pressed": ps["p"]}
				if gap > 150.0:
					_pop()
				out["held"][tow] = true
			"air_atk":
				st["age"] += 1
				if f.on_ground and st["age"] > 8:
					_pop()
					return out
				var en := pick_entry([], gap, true, 20.0)
				if not en.is_empty() and not f.on_ground and (en["btn"] != "special" or not f.air_special_used) and randf() < 0.35 + 0.4 * lvl:
					_pop()
					var ps := _en_press(en)
					return {"held": _toward(ps["h"]), "pressed": ps["p"]}
				out["held"][tow] = true
			"throw":
				if gap > 33.0:
					out["held"][tow] = true
				else:
					_pop()
					_stat("throw_try")
					return {"held": {tow: true}, "pressed": {"heavy": true}}
			"oki":
				return _oki(st)
		return out

	func _oki(st: Dictionary) -> Dictionary:
		var out := {"held": {}, "pressed": {}}
		var down: bool = e.state == "knockdown" and e.on_ground
		var rise_left := 0.0
		if down:
			rise_left = maxf(0.0, e._rise_time() - e.kd_t)
		elif e.invuln <= 0.0 and e.state != "knockdown":
			_pop()
			if st["pick"] == "bait":
				_act("block")
			return out
		var vuln: float = rise_left + (0.25 if down else e.invuln)
		match st["pick"]:
			"bait":
				if gap > 60.0:
					out["held"][tow] = true
				else:
					_pop()
					_act("block")
				return out
			"throw":
				if gap > 30.0:
					out["held"][tow] = true
				elif vuln <= 0.1:
					_pop()
					_stat("throw_try")
					return {"held": {tow: true}, "pressed": {"heavy": true}}
				return out
		# meaty: pick a poke/heavy whose active frames land as the wake-up invuln ends
		var en := pick_entry(["poke", "heavy"], gap)
		if en.is_empty():
			if gap > 30.0:
				out["held"][tow] = true
			return out
		if vuln <= en["su"] + en["act"] * 0.4:
			_pop()
			_stat("meaty")
			var ps := _en_press(en)
			return {"held": _toward(ps["h"]), "pressed": ps["p"]}
		if gap > en["max"] * 0.8:
			out["held"][tow] = true
		return out

	# ---------------------------------------------------------------- airborne default
	func _air() -> Dictionary:
		var out := {"held": {}, "pressed": {}}
		if f.state == "hitstun":
			return out
		var en := pick_entry([], gap, true, 20.0)
		if not en.is_empty() and randf() < 0.06 + 0.18 * lvl and (en["btn"] != "special" or not f.air_special_used):
			var ps := _en_press(en)
			return {"held": _toward(ps["h"]), "pressed": ps["p"]}
		if not f.air_dashed and gap > 110.0 and randf() < 0.01 + 0.015 * lvl:
			out["pressed"]["dash"] = true
		if gap > 30.0:
			out["held"][tow] = true
		return out

	# ---------------------------------------------------------------- mobs: approach, poke, block, one attacker at a time
	func _mob() -> Dictionary:
		var out := {"held": {}, "pressed": {}}
		if f.state == "blockstun":
			return _guard_out()
		if f.state not in FREE or not f.on_ground:
			return out
		var rng: float = f.ai_range * f.unit
		var thr: bool = s["atk"] and s["reach"] > 0.0 and s["gap"] <= s["reach"] + 24.0
		if thr and not threat_prev and randf() < 0.06 + 0.2 * lvl:  # mobs block rarely: they should threaten, not turtle
			guard_t = 18
			guard_low = s["guard"] == "low"
		threat_prev = thr
		guard_t -= 1
		think_t -= 1
		if guard_t > 0:
			return _guard_out()
		var tok = arena.data.get("mob_token")
		var mine: bool = tok == null or float(tok["t"]) < arena.t or int(tok["o"]) == f.get_instance_id() or randf() < MOB_PILE_ON
		if think_t <= 0 and gap <= rng + 14.0 and e.state != "knockdown":
			if mine:
				var en := pick_entry(["poke", "heavy"], gap)
				if en.is_empty():
					en = pick_entry([], gap)
				if not en.is_empty():
					_stat("mob_atk")
					arena.data["mob_token"] = {"o": f.get_instance_id(), "t": arena.t + 0.5}
					var ps := _en_press(en)
					think_t = int(randi_range(14, 36) * lerpf(1.3, 0.85, lvl))
					return {"held": _toward(ps["h"]), "pressed": ps["p"]}
			think_t = 18
			out["held"][away] = true
			return out
		if gap > rng * 0.9:
			out["held"][tow] = true
			if gap > 130.0 and randf() < 0.02:
				out["pressed"]["dash"] = true  # close the distance: mobs rush instead of strolling
		elif gap < rng * 0.4 and randf() < 0.15:
			out["held"][away] = true
		return out
