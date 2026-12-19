extends RefCounted
## Quest RUNTIME for school.gd: spawns giver/target NPCs, pickups, skill spots, quest enemies/guards into the current room from quests.gd data,
## handles talking/collecting/skills/timers/choices, draws markers (! ? and gold target arrows), the HUD tracker and the fight-result toast.
## Hooks in school.gd: _merge->rebuild, _npc_act->talk, _input(special)->special_pressed, _process->tick, _draw_world->draw, _draw_hud->hud.

const Art = preload("res://scripts/art/art.gd")
const Ink = preload("res://scripts/art/ink.gd")
const Quests = preload("res://scripts/world/quests.gd")
const Paint = preload("res://scripts/world/paint.gd")
const FLOOR := 320.0

var s  ## the school node
var spots: Array = []
var guards_here := false
var choice := {}
var hint_cd := 0.0
var res_age := -1.0
var res := {}


func _init(school) -> void:
	s = school


# ================================================================ spawn
## Rebuild the quest entities of the current room (call after load / any quest state change).
func rebuild() -> void:
	var base: Array = []
	for n in s.R.get("npcs", []):
		if not n.has("q"):
			base.append(n)
	s.R["npcs"] = base
	spots = []
	guards_here = false
	s.enemies = s.enemies.filter(func(e): return not e.has("q"))
	if s.solo:
		return  # solo walk: no quests
	if s.timer_total > 0.0:
		return  # fear-zone set pieces: everybody is hiding, quests are dormant
	for q in Quests.LIST:
		var id: String = q["id"]
		var stt := Quests.status(id)
		var g: Dictionary = q["giver"]
		if g["room"] == s.rid and stt != "locked":
			s.R["npcs"].append({"x": float(g["x"]), "name": g["name"], "kind": g.get("kind", "kid"), "c": g.get("c", "c8c8c0"), "act": "quest", "say": ["..."], "q": {"id": id, "role": "giver", "ti": -1}})
		if stt != "active":
			continue
		var step: Dictionary = Quests.cur_step(id)
		for t in Quests.targets(id):
			if t["done"] or t["room"] != s.rid or t.get("giver", false):
				continue
			match step["type"]:
				"talk", "pen":
					s.R["npcs"].append({"x": float(t["x"]), "name": t["name"], "kind": t.get("kind", "kid"), "c": t.get("c", "c8c8c0"), "act": "quest", "say": ["..."], "q": {"id": id, "role": "target", "ti": t["ti"]}})
				"fetch", "skill":
					spots.append({"qid": id, "ti": t["ti"], "kind": step["type"], "x": float(t["x"]), "y": float(t.get("y", FLOOR)), "label": str(t.get("label", t.get("name", "?"))),
						"skill": str(step.get("skill", "")), "name": str(t.get("name", "")), "lines": t.get("lines", ["..."]), "prog": 0.0})
				"fight":
					s.enemies.append({"key": "q_%s_%d" % [id, t["ti"]], "fight": t["fight"], "x": float(t["x"]), "home": float(t["x"]), "dir": -1, "ai": str(t.get("ai", "loiter")), "n": int(t.get("n", 2)),
						"alert": 0.0, "chase": false, "pause": 0.0, "dead": false, "range": 90.0, "q": {"id": id, "ti": t["ti"], "kind": "fight"}})
		for gd in step.get("guards", []):
			if gd["room"] == s.rid:
				guards_here = true
				s.enemies.append({"key": "qg_%s_%d" % [id, int(gd["x"])], "fight": "", "x": float(gd["x"]), "home": float(gd["x"]), "dir": -1, "ai": "patrol", "n": 1,
					"alert": 0.0, "chase": false, "pause": 0.0, "dead": false, "range": float(gd.get("range", 130.0)), "q": {"id": id, "kind": "guard", "from": float(step.get("from", 80.0))}})


func stealth_active() -> bool:
	return guards_here


# ================================================================ talking
func talk(npc: Dictionary) -> void:
	var qi: Dictionary = npc["q"]
	var id: String = qi["id"]
	var q := Quests.get_q(id)
	var nx: float = float(npc["x"])
	var nm: String = str(npc["name"])
	if qi["role"] == "giver":
		match Quests.status(id):
			"available":
				s._say(nm, q["start"], nx, {"fn": _begin.bind(id)})
			"active":
				for t in Quests.targets(id):
					if t.get("giver", false) and not t["done"]:
						_talk_target(nm, id, t, nx)
						return
				var step: Dictionary = Quests.cur_step(id)
				s._say(nm, ["Still on it? Good. Do not make me ask twice.", "(HOMEWORK: %s)" % step.get("text", "")], nx)
			_:
				s._say(nm, q["done"], nx)
		return
	for t in Quests.targets(id):
		if t["ti"] == int(qi["ti"]):
			_talk_target(nm, id, t, nx)
			return


func _begin(id: String) -> void:
	Quests.start(id)
	rebuild()
	s._pop("NEW HOMEWORK: %s" % Quests.get_q(id)["name"], s.px, Art.GOLD, 3.0)
	Sfx.play("super", -6.0)


func _talk_target(nm: String, id: String, t: Dictionary, nx: float) -> void:
	var step: Dictionary = Quests.cur_step(id)
	var ti: int = int(t["ti"])
	if step.has("carrier") and s.leader() != str(step["carrier"]):
		s._say(nm, ["(THIS HAS TO BE DELIVERED BY %s. ANYONE ELSE WOULD EAT IT. TAG HIM IN: U.)" % str(Game.NAMES.get(step["carrier"], "?")).to_upper()], nx)
		return
	if step["type"] == "pen":
		s._say(nm, t["lines"], nx, {"fn": func(): start_pen(id, ti, str(t["opp"]))})
		return
	if t.has("choice"):
		s._say(nm, t["lines"], nx, {"fn": func(): open_choice(id, ti, nm, nx, t["choice"])})
		return
	s._say(nm, t["lines"], nx, {"fn": func(): finish(id, ti)})


func finish(id: String, ti: int) -> void:
	var msg := Quests.target_done(id, ti)
	rebuild()
	if msg != "":
		s._pop(msg, s.px, Art.GOLD, 3.2)
		Sfx.play("super", -8.0)
		if msg.begins_with("HOMEWORK DONE"):
			s.flash = 0.5


func start_pen(id: String, ti: int, opp: String) -> void:
	if Game.cli.has("questtest"):
		finish(id, ti)
		return
	Game.set_world(s.rid, s.px)
	var ctx := {"kind": "pen", "back": s._back_params(), "quest": [id, ti], "toast": "PEN FIGHT WON!", "win": {}, "key": ""}
	Game.goto(Game.PENFIGHT, {"opponent": opp, "on_done": Callable(Game, "school_return").bind(ctx)})


# ---------------------------------------------------------------- choice overlay
func open_choice(id: String, ti: int, nm: String, nx: float, opts: Array) -> void:
	choice = {"id": id, "ti": ti, "nm": nm, "x": nx, "opts": opts, "cur": 0}
	s.overlay = "choice"


func choice_input(e: InputEvent) -> void:
	var n: int = choice["opts"].size()
	if e.is_action_pressed("down") or e.is_action_pressed("right"):
		choice["cur"] = posmod(int(choice["cur"]) + 1, n)
		Sfx.play("select")
	elif e.is_action_pressed("up") or e.is_action_pressed("left"):
		choice["cur"] = posmod(int(choice["cur"]) - 1, n)
		Sfx.play("select")
	elif (e.is_action_pressed("confirm") or e.is_action_pressed("light")) and not (e is InputEventKey and e.echo):
		pick_choice(int(choice["cur"]))


func pick_choice(i: int) -> void:
	var o: Dictionary = choice["opts"][i]
	var id: String = choice["id"]
	var ti: int = int(choice["ti"])
	s.overlay = ""
	if o.has("flag"):
		Game.state["flags"][str(o["flag"])] = true
	if o.has("give"):
		var m: String = s.apply_give(str(o["give"]))
		if m != "":
			s._pop(m, s.px, Art.GOLD, 2.6)
	var nm: String = choice["nm"]
	var nx: float = choice["x"]
	choice = {}
	s._say(nm, [str(o.get("line", "..."))], nx, {"fn": func(): finish(id, ti)})


func draw_choice(c: CanvasItem) -> void:
	c.draw_rect(Rect2(0, 0, 640, 360), Color(0, 0, 0, 0.55))
	var r := Rect2(150, 110, 340, 130)
	Ink.panel(c, [r.position + Vector2(4, 0), Vector2(r.end.x, r.position.y + 3), r.end - Vector2(4, 0), Vector2(r.position.x, r.end.y - 3)], Color("2f5d3a"), 3.0)
	Ink.letter(c, Vector2(320, 142), "DECISION TIME", 22, Art.GOLD, {"outline": 3, "align": 1, "skew": 0.15, "shadow": Vector2(2, 2)})
	for i in choice["opts"].size():
		var sel: bool = i == int(choice["cur"])
		var y: float = 172.0 + i * 26.0
		if sel:
			Ink.poly(c, [Vector2(176, y - 16), Vector2(464, y - 19), Vector2(460, y + 6), Vector2(172, y + 8)], Art.GOLD, 2.0)
		Ink.letter(c, Vector2(320, y), str(choice["opts"][i]["label"]), 16, Art.OUTLINE if sel else Art.CREAM, {"align": 1, "kind": "display"})
	Art.text(c, Vector2(320, 232), "UP/DOWN: SELECT   J: DECIDE", 7, Art.CREAM, 1, 1)


# ================================================================ skills / fetch / timers / guards
func _hint(msg: String) -> void:
	if hint_cd <= 0.0:
		hint_cd = 2.2
		s._pop(msg, s.px, Color("ffb060"), 2.2)
		Sfx.play("block", -8.0)


func _range_of(sp: Dictionary) -> float:
	match sp["skill"]:
		"tech": return 260.0
		"pen": return 420.0
		"sports": return 50.0
		"rage": return 90.0
		"tycoon": return 90.0
	return 80.0


func _complete_spot(sp: Dictionary) -> void:
	s.gt.fx.append({"k": "ring", "p": Vector2(sp["x"], sp["y"] if sp["kind"] == "skill" else 270.0), "age": 0.0, "life": 0.6})
	s.shake = 0.18
	Sfx.play("super", -8.0)
	var id: String = sp["qid"]
	var ti: int = int(sp["ti"])
	s._say(str(sp["name"]) if str(sp["name"]) != "" else str(sp["label"]), sp["lines"], sp["x"], {"fn": func(): finish(id, ti)})
	spots.erase(sp)


## L pressed (press-skills). Returns true if a quest spot consumed it.
func special_pressed() -> bool:
	if s.autopilot:
		return false
	var lead: String = s.leader()
	for sp in spots.duplicate():
		if sp["kind"] != "skill":
			continue
		var dx: float = absf(s.px - float(sp["x"]))
		if dx > maxf(_range_of(sp), 140.0):
			continue
		if lead != sp["skill"]:
			_hint("THIS NEEDS %s (%s). TAG HIM IN: U." % [str(Game.NAMES.get(sp["skill"], "?")), Quests.SKILL_VERB.get(sp["skill"], "")])
			return false
		if Quests.HOLD_SKILLS.has(lead):
			return false  # hold-skills are handled in tick()
		if dx > _range_of(sp):
			continue
		if lead == "rage":
			if int(Game.state.get("insults", 0)) < 1:
				_hint("NO INSULT CHARGES. GET ROASTED FIRST (TALK TO SOMEONE RUDE).")
				return true
			Game.state["insults"] = int(Game.state["insults"]) - 1
		elif lead == "tycoon":
			if Game.state["items"].is_empty():
				_hint("GOLU HAS NO FOOD TO BRIBE WITH. (CANTEEN. PLEASE.)")
				return true
			Game.state["items"].remove_at(0)
		_complete_spot(sp)
		return true
	return false


func tick(d: float) -> void:
	hint_cd = maxf(0.0, hint_cd - d)
	if res_age >= 0.0:
		res_age += d
	if s.autopilot:
		return
	if s.overlay != "" or not s.dlg.is_empty():
		return
	# --- timed steps
	for id in Quests.active_ids():
		var stt: Dictionary = Quests.st(id)
		if stt.has("t"):
			stt["t"] = float(stt["t"]) - d
			if float(stt["t"]) <= 0.0:
				Quests.fail_timer(id)
				rebuild()
				s._pop("TOO SLOW! (STEP RESET: GO BACK AND TAKE THE ORDER AGAIN)", s.px, Art.RED, 3.2)
				Sfx.play("stamp", -6.0)
	# --- spots
	for sp in spots.duplicate():
		var dx: float = absf(s.px - float(sp["x"]))
		if sp["kind"] == "fetch":
			if dx < 22.0 and absf(s.py - float(sp["y"])) < 40.0:
				Sfx.play("coin")
				_complete_spot(sp)
			continue
		# skill spots: hold-skills here, press-skills in special_pressed()
		if not Quests.HOLD_SKILLS.has(sp["skill"]):
			continue
		if dx > _range_of(sp):
			sp["prog"] = 0.0
			continue
		if s.leader() != sp["skill"]:
			if s.held("special") and dx < 140.0:
				_hint("THIS NEEDS %s (%s). TAG HIM IN: U." % [str(Game.NAMES.get(sp["skill"], "?")), Quests.SKILL_VERB.get(sp["skill"], "")])
			continue
		if sp["skill"] == "sports":
			if s.held("special") and absf(s.vx) > 110.0:
				_complete_spot(sp)
			continue
		if s.held("special"):
			sp["prog"] += d
			if sp["prog"] >= 0.9:
				_complete_spot(sp)
		else:
			sp["prog"] = maxf(0.0, sp["prog"] - d * 2.0)


## A guard spotted the player: back to the step's start, no fight.
func busted(e: Dictionary) -> void:
	var fx: float = float(e["q"].get("from", 80.0))
	s.px = clampf(fx, 30.0, s.W - 30.0)
	s.vx = 0.0
	s.grace = 1.5
	s.shake = 0.3
	e["chase"] = false
	e["alert"] = 0.0
	e["x"] = e["home"]
	s._pop("SPOTTED! 'WHAT'S IN YOUR BAG, BETA?' (BACK TO THE START.)", s.px, Art.RED, 2.6)
	Sfx.play("stamp", -6.0)


# ================================================================ drawing (world)
func _mark(c: CanvasItem, x: float, y: float, txt: String, col: Color) -> void:
	var by: float = y + sin(s.t * 5.0 + x) * 3.0
	Ink.letter(c, Vector2(x, by), txt, 24, col, {"outline": 3, "align": 1, "skew": 0.12, "shadow": Vector2(1.5, 1.5)})


func draw(c: CanvasItem) -> void:
	for n in s.R.get("npcs", []):
		if not n.has("q") or not s._vis(float(n["x"])):
			continue
		var qi: Dictionary = n["q"]
		var id: String = qi["id"]
		var x: float = float(n["x"])
		if qi["role"] == "giver":
			match Quests.status(id):
				"available":
					_mark(c, x, FLOOR - 128.0, "!", Art.GOLD)
				"active":
					var ready := false
					for t in Quests.targets(id):
						if t.get("giver", false) and not t["done"]:
							ready = true
					_mark(c, x, FLOOR - 128.0, "?", Art.GOLD if ready else Color("8a9ab8"))
		else:
			_mark(c, x, FLOOR - 128.0, "!", Color("7ae0ff"))
	for sp in spots:
		if not s._vis(float(sp["x"])):
			continue
		if sp["kind"] == "fetch":
			s._draw_pickup(c, sp["x"], sp["y"], str(sp["label"]), true)
			_mark(c, sp["x"], FLOOR - 128.0, "!", Color("7ae0ff"))
		else:
			var yy: float = float(sp["y"])
			var pulse: float = 0.5 + 0.5 * sin(s.t * 4.0)
			Ink.dot(c, Vector2(sp["x"], yy), 17.0 + pulse * 3.0, Color(0.4, 0.9, 1.0, 0.16))
			Ink.ring(c, Vector2(sp["x"], yy), 14.0 + pulse * 2.0, 2.0, Color("7ae0ff"), 1.0)
			Paint.strip(c, Vector2(sp["x"], yy - 28.0), str(sp["label"]), 6.0)
			Paint.strip(c, Vector2(sp["x"], yy - 41.0), "%s: %s" % [str(Game.NAMES.get(sp["skill"], "?")), str(Quests.SKILL_VERB.get(sp["skill"], ""))], 6.0, Color("bfeaff"))
			if float(sp["prog"]) > 0.0:
				c.draw_arc(Vector2(sp["x"], yy), 20.0, -PI / 2.0, -PI / 2.0 + TAU * clampf(float(sp["prog"]) / 0.9, 0.0, 1.0), 20, Art.GOLD, 3.0)
			_mark(c, sp["x"], yy - 56.0, "!", Color("7ae0ff"))
	for e in s.enemies:
		if e.has("q") and not e["dead"] and e["q"].get("kind", "") == "fight" and s._vis(float(e["x"])):
			_mark(c, float(e["x"]), FLOOR - 142.0, "!", Art.RED)
		elif e.has("q") and e["q"].get("kind", "") == "guard" and s._vis(float(e["x"])):
			Paint.strip(c, Vector2(float(e["x"]), FLOOR - 128.0), "PREFECT", 6.0)


# ================================================================ drawing (HUD)
func tracked() -> String:
	var tr: String = str(Game.state.get("tracked", ""))
	if tr != "" and Quests.started(tr) and not Quests.is_done(tr):
		return tr
	var act: Array = Quests.active_ids()
	return str(act[act.size() - 1]) if not act.is_empty() else ""


func hud(c: CanvasItem) -> void:
	var id := tracked()
	if id == "":
		return
	var q := Quests.get_q(id)
	var step: Dictionary = Quests.cur_step(id)
	var y := 60.0 if not s.goal.is_empty() and not s.goal_done else 26.0
	var line: String = "HW: %s  [%s]" % [q["name"], Quests.step_progress(id)]
	var sub: String = str(step.get("text", ""))
	var stt: Dictionary = Quests.st(id)
	var extra := ""
	if stt.has("t"):
		var secs := int(ceil(float(stt["t"])))
		extra = "TIME LEFT: %d:%02d" % [secs / 60, secs % 60]
	var nr := Quests.next_room(id)
	var nxt := ""
	if nr != "" and nr != s.rid and str(Game.state.get("tracked", "")) != "":
		nxt = "NEXT: " + str(load("res://scripts/world/rooms.gd").get_room(nr).get("name", nr))
	var w: float = minf(330.0, maxf(Ink.text_w(line, 9.0, "label"), Ink.text_w(sub, 8.0, "body")) + 26.0)
	var lines: Array = load("res://scripts/world/hud.gd").wrapt(sub, w - 22.0, 8.0)
	var h: float = 22.0 + lines.size() * 10.0 + (10.0 if extra != "" else 0.0) + (10.0 if nxt != "" else 0.0)
	var r := Rect2(8, y, w, h)
	var pts := PackedVector2Array([r.position + Vector2(0, 1), r.position + Vector2(w, 0), r.end - Vector2(1, 0), r.position + Vector2(1, h - 1)])
	Ink.poly(c, pts, Color("d8f0f8"), 1.6)
	Ink.dot(c, r.position + Vector2(8, 5), 3.0, Color("2a6ac0"))
	Ink.letter(c, r.position + Vector2(16, 13), line, 9, Art.OUTLINE, {"kind": "label"})
	var yy := 23.0
	for ln in lines:
		Ink.letter(c, r.position + Vector2(11, yy), str(ln), 8, Color("3a3a5a"), {"kind": "body"})
		yy += 10.0
	if extra != "":
		Ink.letter(c, r.position + Vector2(11, yy), extra, 9, Art.RED if int(ceil(float(stt["t"]))) < 20 else Color("8a5a00"), {"kind": "label"})
		yy += 10.0
	if nxt != "":
		Ink.letter(c, r.position + Vector2(11, yy), nxt, 8, Color("8a5a00"), {"kind": "label"})


## Fight result toast (params.result from Game.school_return). Level-up gets a fanfare.
func show_result(r: Dictionary) -> void:
	res = r
	res_age = 0.0
	Sfx.play("stamp", -4.0)
	if not r.get("level_ups", []).is_empty():
		Sfx.play("super", -4.0)


func draw_result(c: CanvasItem) -> void:
	if res_age < 0.0 or res.is_empty():
		return
	if res_age > 5.2:
		res_age = -1.0
		res = {}
		return
	var slide: float = clampf(res_age * 5.0, 0.0, 1.0)
	var out: float = clampf((5.2 - res_age) * 4.0, 0.0, 1.0)
	var k: float = minf(slide, out)
	var x0: float = 640.0 - 258.0 * (1.0 - (1.0 - k) * (1.0 - k))
	var ups: Array = res.get("level_ups", [])
	var h: float = 92.0 + 16.0 * ups.size()
	var r := Rect2(x0, 64, 250, h)
	Ink.panel(c, [r.position + Vector2(0, 3), r.position + Vector2(r.size.x, 0), r.end - Vector2(0, 3), Vector2(r.position.x + 4, r.end.y)], Color("f6efdc"), 3.0, 2.0, Color.WHITE)
	Ink.halftone_fast(c, Rect2(r.position.x + 150, r.position.y + 6, 92, 50), Color("e0302a", 0.22), 0.6)
	Ink.letter(c, Vector2(x0 + 12, 90), "FIGHT REPORT", 17, Art.OUTLINE, {"skew": 0.15})
	Ink.stamp(c, Vector2(x0 + 196, 92), str(res.get("grade", "F")), clampf((res_age - 0.25) * 2.0, 0.0, 1.0), Color("e0302a"), 30)
	Art.text(c, Vector2(x0 + 12, 110), "+%d MARKS EACH   +%d COINS" % [int(res.get("marks", 0)), int(res.get("coins", 0))], 8, Art.OUTLINE, 0, 0)
	var ly := 122.0
	var why: Array = res.get("lines", [])
	for i in mini(3, why.size()):
		Art.text(c, Vector2(x0 + 12, ly), "- " + str(why[i]), 7, Color("5a4a60"), 0, 0)
		ly += 10.0
	for id in ups:
		var pulse: float = 0.5 + 0.5 * sin(res_age * 9.0)
		Ink.burst(c, Vector2(x0 + 22, ly + 4), 5.0, 9.0 + pulse * 2.0, 8, Art.GOLD, 1.5, res_age * 2.0)
		Ink.letter(c, Vector2(x0 + 38, ly + 9), "LEVEL UP! %s: %s" % [str(Game.NAMES.get(id, id)), Game.grade_of(str(id))], 11, Color("c8102a"), {"outline": 0, "skew": 0.12})
		ly += 16.0
