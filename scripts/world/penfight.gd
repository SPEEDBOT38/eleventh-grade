extends Node2D
## PEN FIGHT: tabletop duel. Open with Game.goto(Game.PENFIGHT, {"opponent": id, "on_done": Callable(won: bool)}).
## Your turn: LEFT/RIGHT aims the pen, J locks the aim, a power bar swings, J again flicks. Pens slide (friction), spin, collide
## (capsule physics). The pen whose centre leaves the desk loses the round. First to 2 rounds. The desk shrinks every full turn pair.
## CLI: --scene=res://scripts/world/penfight.gd --opp=<id> [--penauto] (CPU vs CPU, prints PENFIGHT RESULT) [--allpens]

const Art = preload("res://scripts/art/art.gd")
const Ink = preload("res://scripts/art/ink.gd")
const UI = preload("res://scripts/world/ui.gd")

const OPPONENTS := {
	"deepak": {"name": "DESK-DRUMMER DEEPAK", "rank": 5, "style": "cautious", "pen": "bic", "skill": 0.3, "hair": Color("2a1a14"), "skin": Color("c68a5a"),
		"intro": "THE DESK KNOWS ME.", "win": "Okay okay. The desk has chosen. It is... you.", "lose": "THE DESK AND I ARE ONE. YOU ARE JUST A VISITOR."},
	"sharma": {"name": "SHARMA'S SON", "rank": 4, "style": "wild", "pen": "gel", "skill": 0.45, "hair": Color("1a1a1a"), "skin": Color("d89a6a"),
		"intro": "MY PEN IS AN ENGINEER.", "win": "My father will hear of this. He will be proud. Of the effort.", "lose": "ENGINEERING. ALWAYS ENGINEERING."},
	"ankit": {"name": "ANKIT 'REYNOLDS'", "rank": 3, "style": "cautious", "pen": "reynolds", "skill": 0.6, "hair": Color("3a2a1a"), "skin": Color("b87a50"),
		"intro": "I FLICK LAST. I ALWAYS FLICK LAST.", "win": "Heavy. Blue. Defeated. Like my Mondays.", "lose": "BLUE INK. BLUE FUTURE. YOURS IS NOT."},
	"nair": {"name": "SENIOR NIB NAIR", "rank": 2, "style": "cheater", "pen": "bic", "skill": 0.7, "hair": Color("5a2a1a"), "skin": Color("a87a50"),
		"intro": "EARTHQUAKES ARE COMMON HERE.", "win": "...Fine. I will stop bumping the desk. (I will not.)", "lose": "WHAT EARTHQUAKE? I FELT NOTHING."},
	"kapoor": {"name": "THE FOUR-COLOUR KID", "rank": 1, "style": "wild", "pen": "four", "skill": 0.8, "hair": Color("c8302a"), "skin": Color("e0a878"),
		"intro": "FOUR TIPS. FOUR MISTAKES.", "win": "You win. Take the pen. It is heavy. In every sense.", "lose": "RED. BLUE. GREEN. BLACK. YOU. NOTHING."},
	"pendragon": {"name": "THE 2019 CHAMPION", "rank": 0, "style": "cheater", "pen": "four", "skill": 0.92, "hair": Color("202030"), "skin": Color("c0906a"),
		"intro": "14-14. I NEVER FORGOT.", "win": "15-14. ...Good game. Tell PK. Tell him I flicked left.", "lose": "14-15 IS NOT A SCORE I WILL CARRY."},
}
const PENS := {
	"bic": {"name": "BLUE BALLPEN", "hl": 30.0, "r": 5.0, "m": 1.0, "k": 1.7, "flick": 1.0, "e": 0.75, "body": Color("eef4fa"), "cap": Color("2a5ac0"),
		"desc": "AVERAGE. LIKE YOUR MARKS."},
	"reynolds": {"name": "REYNOLDS (HEAVY)", "hl": 33.0, "r": 5.5, "m": 2.1, "k": 1.45, "flick": 0.8, "e": 0.6, "body": Color("dfe8f0"), "cap": Color("1a3a8a"),
		"desc": "HEAVY. SLOW OFF THE FLICK, BULLIES LIGHTER PENS. (BEAT ANYONE ONCE)"},
	"gel": {"name": "GEL PEN (FAST)", "hl": 27.0, "r": 4.0, "m": 0.6, "k": 1.05, "flick": 1.25, "e": 0.9, "body": Color("b8ffa0"), "cap": Color("20c050"),
		"desc": "SLIPPERY AND FAST. EASY TO OVERSHOOT. (BEAT SHARMA'S SON)"},
	"four": {"name": "4-COLOUR PEN", "hl": 32.0, "r": 8.0, "m": 1.7, "k": 1.6, "flick": 0.95, "e": 0.85, "body": Color("f0f0f0"), "cap": Color("e0302a"),
		"desc": "FAT. BOUNCY. FOUR TIPS, FOUR MISTAKES. (BEAT THE FOUR-COLOUR KID)"},
}
const DESK0 := Rect2(105, 64, 430, 232)
const SUB := 1.0 / 120.0
const SLOW := 9.0

var params := {}
var rng := RandomNumberGenerator.new()
var t := 0.0
var opp_id := "deepak"
var opp: Dictionary = {}
var my_kind := "bic"
var opp_kind := "bic"
var phase := "pick"
var pick_cur := 0
var pens: Array = []
var desk := DESK0
var turn := 0
var aim := 0.0
var power := 0.0
var pw_t := 0.0
var wins := [0, 0]
var rnd := 1
var acc := 0.0
var settle_t := 0.0
var turn_count := 0
var think_t := 0.0
var plan := {}
var phase_t := 0.0
var shake := 0.0
var fx: Array = []
var heads: Array = []
var cmt := ""
var cmt_t := 0.0
var auto := false
var won_match := false
var last_loser := -1
var flick_anim := 0.0


func can_pause() -> bool:
	return false


func _ready() -> void:
	rng.randomize()
	opp_id = str(params.get("opponent", Game.cli.get("opp", "deepak")))
	if not OPPONENTS.has(opp_id):
		opp_id = "deepak"
	opp = OPPONENTS[opp_id]
	opp_kind = str(opp["pen"])
	auto = Game.cli.has("penauto")
	for i in 16:
		var side := i % 4
		var pos := Vector2.ZERO
		match side:
			0: pos = Vector2(110.0 + (i / 4) * 105.0 + rng.randf_range(-12, 12), 30.0)
			1: pos = Vector2(120.0 + (i / 4) * 105.0 + rng.randf_range(-12, 12), 340.0)
			2: pos = Vector2(48.0, 110.0 + (i / 4) * 62.0)
			3: pos = Vector2(592.0, 110.0 + (i / 4) * 62.0)
		heads.append({"p": pos, "seed": i * 7 + 3, "react": 0.0, "kind": "", "col": [Color("c68a5a"), Color("b87a50"), Color("d89a6a"), Color("a86a40")][i % 4],
			"hair": [Color("231a1a"), Color("3a2a1a"), Color("5a2a1a"), Color("1a1a24")][(i + side) % 4]})
	if auto:
		my_kind = str(Game.cli.get("mypen", "bic"))
		_start_round()
	else:
		pick_cur = 0
		if Game.cli.has("pendemo"):
			my_kind = "reynolds"
			_start_round()
			turn = 0
			_begin_turn()
	_say("%s STEPS UP TO THE DESK. '%s'" % [opp["name"], opp["intro"]], 4.0)


func _unlocked(kind: String) -> bool:
	if Game.cli.has("allpens") or kind == "bic":
		return true
	match kind:
		"reynolds": return int(Game.state.get("pen_wins", 0)) >= 1
		"gel": return Game.flag("penwon_sharma")
		"four": return Game.flag("penwon_kapoor")
	return false


func _say(s: String, secs := 2.6) -> void:
	cmt = s
	cmt_t = secs


func _react(kind: String, n := 6) -> void:
	for i in n:
		var h: Dictionary = heads[rng.randi() % heads.size()]
		h["react"] = rng.randf_range(0.6, 1.2)
		h["kind"] = kind


# ================================================================ physics (static: also used by the AI look-ahead)
static func mk_pen(kind: String, team: int, pos: Vector2, ang: float) -> Dictionary:
	var d: Dictionary = PENS[kind]
	return {"kind": kind, "team": team, "p": pos, "v": Vector2.ZERO, "a": ang, "w": 0.0, "hl": float(d["hl"]), "r": float(d["r"]), "m": float(d["m"]),
		"I": float(d["m"]) * float(d["hl"]) * float(d["hl"]) / 3.0, "k": float(d["k"]), "e": float(d["e"]), "out": false, "fall": 0.0}


static func seg_closest(p1: Vector2, q1: Vector2, p2: Vector2, q2: Vector2) -> Array:
	var d1: Vector2 = q1 - p1
	var d2: Vector2 = q2 - p2
	var r: Vector2 = p1 - p2
	var a: float = d1.dot(d1)
	var e: float = d2.dot(d2)
	var f: float = d2.dot(r)
	var s := 0.0
	var tt := 0.0
	var c: float = d1.dot(r)
	var b: float = d1.dot(d2)
	var den: float = a * e - b * b
	if den > 0.0001:
		s = clampf((b * f - c * e) / den, 0.0, 1.0)
	tt = (b * s + f) / e
	if tt < 0.0:
		tt = 0.0
		s = clampf(-c / a, 0.0, 1.0)
	elif tt > 1.0:
		tt = 1.0
		s = clampf((b - c) / a, 0.0, 1.0)
	return [p1 + d1 * s, p2 + d2 * tt]


## One physics step. Returns hit events [{p: Vector2, speed: float}].
static func step(ps: Array, d: float, dsk: Rect2) -> Array:
	var hits: Array = []
	for pn in ps:
		pn["p"] += pn["v"] * d
		pn["a"] += pn["w"] * d
		var sp: float = pn["v"].length()
		if sp > 0.0:
			var ns: float = maxf(0.0, sp * exp(-float(pn["k"]) * d) - 34.0 * d)
			pn["v"] = pn["v"] * (ns / sp)
		pn["w"] *= exp(-2.2 * d)
		if not pn["out"] and not dsk.has_point(pn["p"]):
			pn["out"] = true
		if pn["out"]:
			pn["fall"] += d
	var p0: Dictionary = ps[0]
	var p1: Dictionary = ps[1]
	var u0 := Vector2.from_angle(p0["a"]) * float(p0["hl"])
	var u1 := Vector2.from_angle(p1["a"]) * float(p1["hl"])
	var cl: Array = seg_closest(p0["p"] - u0, p0["p"] + u0, p1["p"] - u1, p1["p"] + u1)
	var c0: Vector2 = cl[0]
	var c1: Vector2 = cl[1]
	var dist: float = c0.distance_to(c1)
	var rr: float = float(p0["r"]) + float(p1["r"])
	if dist < rr and not (p0["out"] and p1["out"]):
		var n: Vector2 = (c1 - c0) / dist if dist > 0.001 else Vector2.from_angle(float(p0["a"]) + PI / 2.0)
		var im0: float = 1.0 / float(p0["m"])
		var im1: float = 1.0 / float(p1["m"])
		var pen_d: float = rr - dist
		p0["p"] -= n * pen_d * im0 / (im0 + im1)
		p1["p"] += n * pen_d * im1 / (im0 + im1)
		var r0: Vector2 = c0 - p0["p"]
		var r1: Vector2 = c1 - p1["p"]
		var v0c: Vector2 = p0["v"] + Vector2(-r0.y, r0.x) * float(p0["w"])
		var v1c: Vector2 = p1["v"] + Vector2(-r1.y, r1.x) * float(p1["w"])
		var vn: float = (v1c - v0c).dot(n)
		if vn < 0.0:
			var e: float = minf(float(p0["e"]), float(p1["e"]))
			var cr0: float = r0.x * n.y - r0.y * n.x
			var cr1: float = r1.x * n.y - r1.y * n.x
			var j: float = -(1.0 + e) * vn / (im0 + im1 + cr0 * cr0 / float(p0["I"]) + cr1 * cr1 / float(p1["I"]))
			p0["v"] -= n * j * im0
			p1["v"] += n * j * im1
			p0["w"] -= (r0.x * n.y - r0.y * n.x) * j / float(p0["I"])
			p1["w"] += (r1.x * n.y - r1.y * n.x) * j / float(p1["I"])
			hits.append({"p": (c0 + c1) * 0.5, "speed": -vn})
	return hits


static func clone_pens(ps: Array) -> Array:
	return [ps[0].duplicate(), ps[1].duplicate()]


static func margin(pn: Dictionary, dsk: Rect2) -> float:
	var p: Vector2 = pn["p"]
	return minf(minf(p.x - dsk.position.x, dsk.end.x - p.x), minf(p.y - dsk.position.y, dsk.end.y - p.y))


static func moving(ps: Array) -> bool:
	for pn in ps:
		if pn["v"].length() > SLOW or absf(float(pn["w"])) > 0.5:
			return true
	return false


# ================================================================ round / turn flow
func _start_round() -> void:
	desk = DESK0
	var cy: float = desk.position.y + desk.size.y / 2.0
	pens = [mk_pen(my_kind, 0, Vector2(desk.position.x + 95.0, cy + rng.randf_range(-30, 30)), rng.randf_range(-0.3, 0.3)),
		mk_pen(opp_kind, 1, Vector2(desk.end.x - 95.0, cy + rng.randf_range(-30, 30)), PI + rng.randf_range(-0.3, 0.3))]
	turn_count = 0
	turn = (rnd + 1) % 2
	last_loser = -1
	_begin_turn()
	_say("ROUND %d.  FIRST FLICK: %s." % [rnd, "YOU" if turn == 0 else str(opp["name"])], 2.4)
	Sfx.play("bell", -6.0)


func _begin_turn() -> void:
	phase = "aim"
	phase_t = 0.0
	plan = {}
	power = 0.0
	var me: Dictionary = pens[turn]
	var other: Dictionary = pens[1 - turn]
	aim = (other["p"] - me["p"]).angle()
	me["a"] = aim
	think_t = 0.8 + rng.randf() * 0.5
	if turn == 1 and str(opp["style"]) == "cheater" and rng.randf() < 0.45:
		_nudge()


func _nudge() -> void:
	var tgt: Dictionary = pens[0]
	var away: Vector2 = (tgt["p"] - (desk.position + desk.size / 2.0)).normalized()
	tgt["v"] += away * 95.0
	shake = 0.4
	_say("NUDGE! THE DESK QUAKES. (%s: 'WHAT EARTHQUAKE?')" % str(opp["name"]), 3.0)
	Sfx.play("land", -4.0)
	_react("gasp", 8)


func _flick(side: int, ang: float, pw: float) -> void:
	var pn: Dictionary = pens[side]
	var kd: Dictionary = PENS[str(pn["kind"])]
	pn["a"] = ang
	pn["v"] += Vector2.from_angle(ang) * (150.0 + 600.0 * pw) * float(kd["flick"])
	pn["w"] += rng.randf_range(-1.0, 1.0) * 3.5 * pw
	phase = "fly"
	settle_t = 0.0
	acc = 0.0
	flick_anim = 0.25
	shake = maxf(shake, 0.1 + pw * 0.2)
	Sfx.play("whoosh", -4.0, 0.8 + pw * 0.5)
	fx.append({"p": pn["p"] - Vector2.from_angle(ang) * float(pn["hl"]), "age": 0.0, "life": 0.35, "txt": "FLICK!" if pw < 0.85 else "FLIIICK!", "col": Art.GOLD, "burst": true})
	if side == 0:
		_say(["A CONFIDENT FLICK.", "THE PEN LEAVES THE FINGER. THE FINGER LEAVES THE CHAT.", "POWER %d%%. THE CROWD HOLDS ITS BREATH." % int(pw * 100.0)][rng.randi() % 3], 2.0)
	else:
		_say(["%s FLICKS. CALMLY." % str(opp["name"]), "THE PEN IS AWAY!", "A FLICK FROM THE OTHER SIDE OF THE DESK."][rng.randi() % 3], 2.0)


func _round_over(loser: int) -> void:
	last_loser = loser
	phase = "round_end"
	phase_t = 0.0
	var winner: int = 1 - loser
	wins[winner] += 1
	shake = 0.5
	Sfx.play("ko" if winner == 1 else "super", -4.0)
	_react("cheer" if winner == 0 else "gasp", 14)
	_say(["OFF THE DESK! AND INTO THE BIN OF HISTORY.", "THE PEN HITS THE FLOOR. SILENCE. THEN CHEERING.", "OUT! THE DESK TAKES NO PRISONERS."][rng.randi() % 3], 3.0)
	fx.append({"p": pens[loser]["p"], "age": 0.0, "life": 0.7, "txt": "OUT!", "col": Art.RED, "burst": true})


func _end_match() -> void:
	won_match = wins[0] >= 2
	phase = "match_end"
	phase_t = 0.0
	if won_match:
		Game.state["pen_wins"] = int(Game.state.get("pen_wins", 0)) + 1
		Game.state["flags"]["penwon_" + opp_id] = true
		if not auto:
			Game.add_marks("pen", 12)
		Sfx.play("super", -2.0)
		_say(str(opp["win"]), 5.0)
	else:
		Sfx.play("stamp", -2.0)
		_say(str(opp["lose"]), 5.0)
	print("PENFIGHT RESULT won=%s opp=%s score=%d-%d" % [won_match, opp_id, wins[0], wins[1]])


func _leave() -> void:
	var cb = params.get("on_done", null)
	if cb is Callable:
		cb.call(won_match)
	elif auto or Game.cli.has("quit"):
		get_tree().quit()
	else:
		Game.goto(Game.TITLE if ResourceLoader.exists(Game.TITLE) else Game.SCHOOL)


# ================================================================ AI
func _ai_plan(side: int) -> Dictionary:
	var me: Dictionary = pens[side]
	var other: Dictionary = pens[1 - side]
	var style := str(opp["style"]) if side == 1 else "balanced"
	var skill: float = float(opp["skill"]) if side == 1 else 0.7
	var direct: float = (other["p"] - me["p"]).angle()
	var best := {"ang": direct, "pw": 0.5}
	var best_sc := -1e9
	var angs: Array = [0.0, -0.12, 0.12, -0.25, 0.25, -0.45, 0.45, 0.8, -0.8]
	var pws: Array = [0.3, 0.45, 0.6, 0.75, 0.9, 1.0]
	var center: Vector2 = desk.position + desk.size / 2.0
	angs.append((center - me["p"]).angle() - direct)  # a "go home" shot
	for da in angs:
		for pw in pws:
			if style == "wild" and pw < 0.6:
				continue
			var sim: Array = clone_pens(pens)
			var kd: Dictionary = PENS[str(me["kind"])]
			var ang: float = direct + float(da)
			sim[side]["a"] = ang
			sim[side]["v"] += Vector2.from_angle(ang) * (150.0 + 600.0 * float(pw)) * float(kd["flick"])
			var n := 0
			while n < 200:
				step(sim, 1.0 / 60.0, desk)
				n += 1
				if n > 8 and not moving(sim):
					break
			var sc := 0.0
			if sim[1 - side]["out"] and not sim[side]["out"]:
				sc = 1000.0
			elif sim[side]["out"]:
				sc = -1000.0
			else:
				var safe_w := 1.0
				if style == "cautious":
					safe_w = 1.8
				elif style == "wild":
					safe_w = 0.25
				sc = -margin(sim[1 - side], desk) * 1.2 + margin(sim[side], desk) * safe_w
				if style == "cautious":
					sc -= float(pw) * 25.0
				elif style == "wild":
					sc += float(pw) * 30.0
			sc += rng.randfn(0.0, (1.0 - skill) * 90.0)
			if sc > best_sc:
				best_sc = sc
				best = {"ang": ang, "pw": float(pw)}
	best["ang"] += rng.randfn(0.0, (1.0 - skill) * 0.12)
	best["pw"] = clampf(float(best["pw"]) + rng.randfn(0.0, (1.0 - skill) * 0.08), 0.15, 1.0)
	return best


# ================================================================ loop
func _process(d: float) -> void:
	t += d
	phase_t += d
	if Game.cli.has("pentime") and int(t) != int(t - d):
		print("PEN t=%.1f phase=%s fps=%d" % [t, phase, Engine.get_frames_per_second()])
	cmt_t = maxf(0.0, cmt_t - d)
	shake = maxf(0.0, shake - d)
	flick_anim = maxf(0.0, flick_anim - d)
	for h in heads:
		h["react"] = maxf(0.0, float(h["react"]) - d)
	for f in fx:
		f["age"] += d
	fx = fx.filter(func(f): return f["age"] < f["life"])
	match phase:
		"aim":
			var mine: bool = turn == 0 and not auto
			if mine:
				if Game.cli.has("pendemo") and phase_t > 0.8:  # debug: lock the aim, freeze the power bar for screenshots
					phase = "power"
					pw_t = 0.55
				var dir: float = Input.get_axis("left", "right")
				if absf(dir) > 0.1:
					aim += dir * d * 1.9 * (-1.0 if absf(aim) > PI / 2.0 else 1.0)
					pens[0]["a"] = aim
			else:
				think_t -= d
				if think_t <= 0.0 and plan.is_empty():
					var t0: int = Time.get_ticks_msec()
					plan = _ai_plan(turn)
					if Game.cli.has("pentime"):
						print("AI PLAN ms=", Time.get_ticks_msec() - t0)
					plan["t"] = 0.0
				if not plan.is_empty():
					plan["t"] += d
					aim = lerp_angle(aim, float(plan["ang"]), minf(1.0, d * 7.0))
					pens[turn]["a"] = aim
					if float(plan["t"]) > 0.7:
						phase = "power"
						phase_t = 0.0
						pw_t = 0.0
		"power":
			pw_t += d
			if turn == 0 and not auto:
				power = 0.5 - 0.5 * cos(pw_t * TAU / 1.5)
				if Game.cli.has("pendemo"):
					set_process(false)
					queue_redraw()
			else:
				power = minf(float(plan["pw"]), pw_t / 0.7 * float(plan["pw"]))
				if pw_t >= 0.7:
					_flick(turn, aim, float(plan["pw"]))
		"fly":
			acc += d
			var guard := 0
			while acc >= SUB and guard < 12:
				acc -= SUB
				guard += 1
				var hits: Array = step(pens, SUB, desk)
				for h in hits:
					_on_hit(h)
			if phase == "fly":
				var any_out: int = -1
				for i in 2:
					if pens[i]["out"]:
						any_out = i
				if any_out >= 0:
					settle_t += d
					if settle_t > 0.9:
						_round_over(any_out)
				elif not moving(pens):
					settle_t += d
					if settle_t > 0.4:
						turn = 1 - turn
						turn_count += 1
						if turn_count % 2 == 0:
							desk = desk.grow(-9.0)
						_begin_turn()
				else:
					settle_t = 0.0
					for pn in pens:
						if margin(pn, desk) < 14.0 and not pn["out"] and pn["v"].length() > 30.0 and rng.randf() < 0.02:
							_say(["ON THE EDGE! THE CROWD GASPS.", "HANGING BY A NIB.", "THE PEN LOOKS DOWN. IT DOES NOT LIKE IT."][rng.randi() % 3], 1.8)
							_react("gasp", 5)
		"round_end":
			if phase_t > 2.2:
				if wins[0] >= 2 or wins[1] >= 2:
					_end_match()
				else:
					rnd += 1
					_start_round()
		"match_end":
			if auto and phase_t > 0.5:
				_leave()
	queue_redraw()


func _on_hit(h: Dictionary) -> void:
	var sp: float = float(h["speed"])
	var big: bool = sp > 220.0
	fx.append({"p": h["p"], "age": 0.0, "life": 0.45 if big else 0.3, "txt": ["CLACK!", "THWAK!", "TAK!", "DHISHOOM!"][rng.randi() % (4 if big else 3)], "col": Art.GOLD if big else Art.CREAM, "burst": true, "big": big})
	shake = maxf(shake, minf(0.45, sp / 700.0))
	Sfx.play("hit3" if big else "hit1", -5.0 + minf(4.0, sp / 150.0), rng.randf_range(0.9, 1.2))
	_react("cheer" if big else "gasp", 6 if big else 3)
	if big and Game.cli.has("penfreeze"):  # debug: freeze on the first big collision for screenshots
		set_process(false)
		queue_redraw()
	if big and cmt_t < 1.0:
		_say(["WHAT A COLLISION!", "THE CROWD LOSES ITS COMPOSURE.", "THAT IS GOING ON THE DESK. IN CARVING."][rng.randi() % 3], 2.0)


func _input(e: InputEvent) -> void:
	if auto:
		return
	if e is InputEventKey and e.echo:
		return
	match phase:
		"pick":
			var kinds: Array = PENS.keys()
			if e.is_action_pressed("right") or e.is_action_pressed("down"):
				pick_cur = (pick_cur + 1) % kinds.size()
				Sfx.play("select")
			elif e.is_action_pressed("left") or e.is_action_pressed("up"):
				pick_cur = (pick_cur + kinds.size() - 1) % kinds.size()
				Sfx.play("select")
			elif UI.confirm(e):
				if _unlocked(str(kinds[pick_cur])):
					my_kind = str(kinds[pick_cur])
					_start_round()
				else:
					Sfx.play("block")
			elif UI.cancel(e):
				won_match = false
				_leave()
		"aim":
			if turn == 0 and (e.is_action_pressed("light") or e.is_action_pressed("confirm")):
				phase = "power"
				phase_t = 0.0
				pw_t = 0.0
				plan = {}
				Sfx.play("select")
		"power":
			if turn == 0:
				if e.is_action_pressed("light") or e.is_action_pressed("confirm"):
					_flick(0, aim, power)
				elif e.is_action_pressed("cancel") or e.is_action_pressed("heavy"):
					phase = "aim"
		"match_end":
			if phase_t > 0.6 and UI.confirm(e):
				_leave()


# ================================================================ drawing
func _draw() -> void:
	var sh := Vector2.ZERO
	if shake > 0.0:
		sh = Vector2(sin(t * 90.0), cos(t * 77.0)) * 5.0 * minf(1.0, shake * 2.5)
	draw_rect(Rect2(0, 0, 640, 360), Color("2a1c30"))
	Ink.gradient_rect(self, Rect2(0, 0, 640, 360), Color("2e2038"), Color("1c1424"))
	draw_set_transform(sh, 0.0, Vector2.ONE)
	_draw_desk()
	_draw_heads()
	if phase != "pick":
		_draw_aim()
		for i in 2:
			_draw_pen(pens[i])
	for f in fx:
		_draw_fx(f)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_draw_hud()
	if phase == "pick":
		_draw_pick()


func _draw_desk() -> void:
	var full := DESK0
	var rim := full.grow(8.0)
	Ink.poly(self, [rim.position, Vector2(rim.end.x, rim.position.y + 2), rim.end, Vector2(rim.position.x + 2, rim.end.y)], Color("4a2a14"), 3.0)
	draw_rect(full, Color("6a4020"))  # chewed outer ring (the desk shrinks)
	draw_rect(desk, Color("b07a40"))
	for i in 22:
		var y: float = desk.position.y + 6.0 + i * (desk.size.y - 8.0) / 22.0
		draw_line(Vector2(desk.position.x + 4, y), Vector2(desk.end.x - 4, y + sin(i * 1.7) * 3.0), Color("8a5a2a", 0.55), 1.0)
	draw_rect(desk, Art.OUTLINE, false, 2.5)
	# carved graffiti + ink stain + compass scratches
	Ink.letter(self, Vector2(desk.position.x + 60, desk.position.y + 34), "PK WAS HERE", 11, Color("7a4a20"), {"rot": -0.12, "skew": 0.1})
	Ink.letter(self, Vector2(desk.end.x - 120, desk.end.y - 18), "2019: 14-14", 10, Color("7a4a20"), {"rot": 0.08})
	Ink.blob(self, Vector2(desk.position.x + desk.size.x * 0.52, desk.position.y + desk.size.y * 0.7), 16.0, 9.0, Color("2a3a8a", 0.55), 0.0, 4)
	Ink.letter(self, Vector2(320, desk.position.y + desk.size.y / 2.0 + 4), "RING OF DOOM" if int(t * 0.5) % 2 == 0 else "DESK 11-A", 14, Color("8a5a2a", 0.5), {"align": 1, "skew": 0.12})
	# danger line
	for i in 40:
		var f: float = float(i) / 40.0
		var a := Vector2(lerpf(desk.position.x, desk.end.x, f), desk.position.y)
		var b := Vector2(lerpf(desk.position.x, desk.end.x, f + 0.015), desk.position.y)
		if i % 2 == 0:
			draw_line(a, b, Art.RED, 2.0)
			draw_line(Vector2(a.x, desk.end.y), Vector2(b.x, desk.end.y), Art.RED, 2.0)


func _draw_heads() -> void:
	for h in heads:
		var p: Vector2 = h["p"]
		var re: float = float(h["react"])
		var bob: float = sin(t * 3.0 + float(h["seed"])) * 2.0
		if re > 0.0 and str(h["kind"]) == "cheer":
			bob -= absf(sin(t * 16.0)) * 8.0 * minf(1.0, re)
		var c: Vector2 = p + Vector2(0, bob)
		var to: Vector2 = (Vector2(320, 180) - p).normalized()
		Ink.blob(self, c + Vector2(0, 18), 17.0, 11.0, Color(Art.SHIRT).darkened(0.1 * float(int(h["seed"]) % 3)), 1.5, int(h["seed"]))
		Ink.blob(self, c, 13.0, 14.0, h["col"], 1.5, int(h["seed"]) + 1)
		Ink.blob(self, c - to * 5.0 + Vector2(0, -3), 12.0, 9.0, h["hair"], 1.0, int(h["seed"]) + 2)
		for sx in [-5.0, 5.0]:
			var e := c + Vector2(sx, -1) + to * 1.5
			Ink.dot(self, e, 3.3, Color.WHITE)
			Ink.dot(self, e + to * 1.6, 1.5, Art.OUTLINE)
		var open: bool = re > 0.0
		if open:
			var big: float = 4.5 if str(h["kind"]) == "gasp" else 3.5
			Ink.dot(self, c + Vector2(0, 8), big, Art.OUTLINE)
			if str(h["kind"]) == "cheer":
				Ink.dot(self, c + Vector2(0, 8.8), big * 0.55, Color("c8302a"))
		else:
			draw_line(c + Vector2(-3, 8), c + Vector2(3, 8), Art.OUTLINE, 1.5)


func _pen_pts(pn: Dictionary) -> Array:
	var u := Vector2.from_angle(float(pn["a"])) * float(pn["hl"])
	return [pn["p"] - u, pn["p"] + u]


func _draw_pen(pn: Dictionary) -> void:
	var kd: Dictionary = PENS[str(pn["kind"])]
	var pts: Array = _pen_pts(pn)
	var scl: float = 1.0
	var alpha: float = 1.0
	if pn["out"]:
		scl = maxf(0.2, 1.0 - float(pn["fall"]) * 1.1)
		alpha = clampf(1.2 - float(pn["fall"]) * 1.2, 0.0, 1.0)
		Ink.dot(self, pn["p"] + Vector2(0, 6), 20.0 * scl, Color(0, 0, 0, 0.3 * alpha))
	var ctr: Vector2 = pn["p"]
	var a: Vector2 = ctr + (pts[0] - ctr) * scl
	var b: Vector2 = ctr + (pts[1] - ctr) * scl
	var r: float = float(pn["r"]) * scl
	var dirv := Vector2.from_angle(float(pn["a"]))
	var accent: Color = Color("e0502a") if int(pn["team"]) == 1 else Color("2a7ae0")
	# drop shadow
	Ink.capsule(self, a + Vector2(3, 5), b + Vector2(3, 5), r, r, Color(0, 0, 0, 0.28 * alpha), 0.0)
	var body: Color = kd["body"]
	body.a = alpha
	Ink.capsule(self, a, b, r, r, body, 1.6)
	# cap (back third) and tip (front cone)
	var cap: Color = kd["cap"]
	cap.a = alpha
	Ink.capsule(self, a, a.lerp(b, 0.28), r * 1.08, r * 1.08, cap, 1.4)
	if str(pn["kind"]) == "four":
		for i in 4:
			var col: Color = [Color("e0302a"), Color("2a5ac0"), Color("20a040"), Color("17121f")][i]
			col.a = alpha
			var q: Vector2 = a.lerp(b, 0.34 + i * 0.12)
			Ink.dot(self, q + Vector2(-dirv.y, dirv.x) * r * 0.55, r * 0.33, col)
			Ink.dot(self, q - Vector2(-dirv.y, dirv.x) * r * 0.55, r * 0.33, col)
	var tip := b + dirv * r * 1.9
	var side := Vector2(-dirv.y, dirv.x) * r
	Ink.poly(self, [b + side, tip, b - side], Color(accent, alpha), 1.4)
	# team ring on the barrel
	var mid: Vector2 = a.lerp(b, 0.5)
	Ink.stroke(self, [mid + side * 0.95, mid - side * 0.95], 3.0, 3.0, Color(accent, alpha))
	Ink.stroke(self, [a.lerp(b, 0.62) + side * 0.8, a.lerp(b, 0.62) - side * 0.8], 1.6, 1.6, Color(Art.OUTLINE, alpha * 0.6))


func _draw_aim() -> void:
	if phase != "aim" and phase != "power":
		return
	var pn: Dictionary = pens[turn]
	var dirv := Vector2.from_angle(aim)
	var start: Vector2 = pn["p"] + dirv * (float(pn["hl"]) + 12.0)
	var mine: bool = turn == 0 and not auto
	var len_px: float = 30.0 + (power if phase == "power" else 0.35) * 150.0
	var col: Color = Art.GOLD if mine else Color(1, 0.4, 0.3, 0.8)
	for i in 8:
		var f: float = float(i) / 8.0
		if i % 2 == 0:
			draw_line(start + dirv * len_px * f, start + dirv * len_px * (f + 0.1), col, 3.0)
	var head: Vector2 = start + dirv * len_px
	var sd := Vector2(-dirv.y, dirv.x)
	Ink.poly(self, [head + dirv * 12.0, head + sd * 7.0, head - sd * 7.0], col, 1.4)
	# the flicking finger: a little blob behind the tail
	var tail: Vector2 = pn["p"] - dirv * (float(pn["hl"]) + 8.0 + (power * 10.0 if phase == "power" else 0.0) - flick_anim * 40.0)
	Ink.blob(self, tail, 10.0, 7.0, Color("d89a6a"), 1.5, 9)


func _draw_fx(f: Dictionary) -> void:
	var k: float = float(f["age"]) / float(f["life"])
	var p: Vector2 = f["p"]
	if f.get("burst", false):
		var rr: float = (8.0 + k * 22.0) * (1.4 if f.get("big", false) else 1.0)
		Ink.burst(self, p, rr * 0.5, rr, 9, Color(1, 0.95, 0.6, 1.0 - k), 1.5, k * 1.5, 0.3, int(p.x))
	Ink.letter(self, p + Vector2(0, -16.0 - k * 14.0), str(f["txt"]), 15.0 + (4.0 if f.get("big", false) else 0.0), Color(f["col"], 1.0 - k * k),
		{"outline": 3, "align": 1, "skew": 0.2, "rot": -0.12, "shadow": Vector2(1.5, 1.5)})


func _draw_hud() -> void:
	# opponent banner, top left; score pips
	var nm: String = str(opp["name"])
	Ink.poly(self, [Vector2(6, 4), Vector2(250, 2), Vector2(246, 26), Vector2(8, 28)], Color("f6efdc"), 2.0)
	Ink.letter(self, Vector2(14, 22), "RANK %d: %s" % [int(opp["rank"]), nm] if int(opp["rank"]) > 0 else "CHAMPION: " + nm, 13, Art.OUTLINE, {"skew": 0.14})
	var pl: String = "YOU" if not auto else "CPU"
	if phase != "pick":
		Ink.letter(self, Vector2(320, 24), "%s  %d - %d  %s" % [pl, wins[0], wins[1], nm.split(" ")[0]], 20, Art.GOLD, {"outline": 3, "align": 1, "shadow": Vector2(2, 2)})
	if phase == "aim" or phase == "power":
		var mine: bool = turn == 0 and not auto
		var who: String = "YOUR FLICK" if mine else "%s IS THINKING..." % str(opp["name"]).split(" ")[0]
		Ink.letter(self, Vector2(634, 24), who, 13, Art.CREAM, {"align": 2, "outline": 2})
		if mine:
			Art.text(self, Vector2(320, 352), "LEFT / RIGHT: AIM    J: LOCK AIM    THEN J AGAIN: FLICK (K: BACK)" if phase == "aim" else "WATCH THE BAR. J: FLICK!", 8, Art.CREAM, 1, 2)
	if phase == "power":
		Ink.bar_ruler(self, Rect2(180, 316, 280, 16), power, power, Color.from_hsv(0.33 - power * 0.33, 0.85, 0.95))
		Ink.letter(self, Vector2(320, 312), "POWER", 11, Art.CREAM, {"align": 1, "outline": 2})
	if cmt_t > 0.0 and phase != "pick":
		var w: float = Art.text_width(cmt, 9) + 24.0
		var r := Rect2(320.0 - w / 2.0, 330, w, 20)
		if not (phase == "power" or (phase == "aim" and turn == 0)):
			Ink.panel(self, [r.position, Vector2(r.end.x, r.position.y + 2), r.end, Vector2(r.position.x + 2, r.end.y)], Color("f6efdc"), 2.0)
			Art.text(self, Vector2(320, 344), cmt, 9, Art.OUTLINE, 1, 0)
		else:
			Art.text(self, Vector2(320, 340), cmt, 8, Art.GOLD, 1, 2)
	if phase == "round_end":
		var won_round: bool = last_loser == 1
		Ink.stamp(self, Vector2(320, 170), "ROUND WON!" if won_round else "ROUND LOST!", clampf(phase_t * 2.0, 0.0, 1.0), Color("20a040") if won_round else Art.RED, 34)
	if phase == "match_end":
		Ink.halftone_fast(self, Rect2(0, 100, 640, 160), Color(0, 0, 0, 0.5), 0.9)
		Ink.stamp(self, Vector2(320, 158), "YOU WIN!" if won_match else "OUT OF INK", clampf(phase_t * 2.0, 0.0, 1.0), Color("20a040") if won_match else Art.RED, 46)
		var unlock := ""
		if won_match and opp_id == "kapoor":
			unlock = "UNLOCKED: THE 4-COLOUR PEN!"
		elif won_match and opp_id == "sharma":
			unlock = "UNLOCKED: THE GEL PEN!"
		elif won_match and int(Game.state.get("pen_wins", 0)) == 1:
			unlock = "UNLOCKED: THE REYNOLDS!"
		if unlock != "":
			Ink.letter(self, Vector2(320, 202), unlock, 18, Art.GOLD, {"align": 1, "outline": 3, "skew": 0.12})
		Art.text(self, Vector2(320, 232), "J: CONTINUE", 9, Art.CREAM, 1, 2)


func _draw_pick() -> void:
	draw_rect(Rect2(0, 0, 640, 360), Color(0, 0, 0, 0.6))
	var kinds: Array = PENS.keys()
	Ink.letter(self, Vector2(320, 52), "PICK YOUR PEN", 30, Art.GOLD, {"align": 1, "outline": 4, "skew": 0.15, "shadow": Vector2(3, 3)})
	Art.text(self, Vector2(320, 74), "VS %s  (RANK %d, %s)" % [str(opp["name"]), int(opp["rank"]), str(opp["style"]).to_upper()], 10, Art.CREAM, 1, 2)
	for i in kinds.size():
		var k: String = str(kinds[i])
		var kd: Dictionary = PENS[k]
		var x: float = 80.0 + i * 160.0
		var sel: bool = i == pick_cur
		var open: bool = _unlocked(k)
		var r := Rect2(x - 68, 100, 136, 190)
		Ink.panel(self, [r.position + Vector2(0, -6 if sel else 0), Vector2(r.end.x, r.position.y + 3), r.end, Vector2(r.position.x + 3, r.end.y)], Color("f6efdc") if open else Color("5a4a60"), 3.0 if sel else 2.0)
		if sel:
			draw_rect(r.grow(5), Art.GOLD, false, 2.5)
		var pn := mk_pen(k, 0, Vector2(x, 150), -PI / 2.0 + sin(t * 2.0 + i) * 0.15)
		if open:
			_draw_pen(pn)
		else:
			Art.text(self, Vector2(x, 160), "?", 30, Color("8a7a9a"), 1, 2)
		Art.text(self, Vector2(x, 218), kd["name"], 8, Art.OUTLINE if open else Color("c0b0d0"), 1, 0)
		Art.paragraph(self, Vector2(x - 58, 234), "LOCKED. " + str(kd["desc"]) if not open else str(kd["desc"]), 118.0, 7, Color("3a2a4a") if open else Color("c0b0d0"), 9.0)
	Art.text(self, Vector2(320, 322), "LEFT / RIGHT: CHOOSE    J: START    K: WALK AWAY", 9, Art.CREAM, 1, 2)
