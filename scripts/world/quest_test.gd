extends RefCounted
## --questtest: drives every quest through its real runtime (giver talk -> each step's targets -> turn-in) on a school node and prints
## "QUEST OK <id>" / "QUEST FAIL <id>: why". Fights/pen fights are not launched: their configs/opponents are verified and the same
## Quests.target_done() path used by Game.school_return() is called.

const Quests = preload("res://scripts/world/quests.gd")
const Layout = preload("res://scripts/world/layout.gd")
const Pen = preload("res://scripts/world/penfight.gd")
const FLOOR := 320.0


static func flush(s) -> void:
	var n := 0
	while not s.dlg.is_empty() and n < 60:
		s.dlg["shown"] = 99999.0
		s._dlg_advance()
		n += 1
	if s.overlay == "choice":
		s.qr.pick_choice(0)
		flush(s)


static func travel_secs(from_room: String, from_x: float, to_room: String, to_x: float) -> float:
	var room := from_room
	var x := from_x
	var dist := 0.0
	var guard := 0
	while room != to_room and guard < 30:
		var l: Dictionary = Layout.next_link(room, to_room)
		if l.is_empty():
			return -1.0
		dist += absf(float(l["x"]) - x)
		room = str(l["to"])
		x = float(l["tx"])
		guard += 1
	return (dist + absf(to_x - x)) / 160.0


static func npc_of(s, id: String, role: String, ti: int) -> Dictionary:
	for n in s.R.get("npcs", []):
		if n.has("q") and n["q"]["id"] == id and n["q"]["role"] == role and (role == "giver" or int(n["q"]["ti"]) == ti):
			return n
	return {}


static func goto_room(s, room: String, x: float) -> void:
	if s.rid != room:
		s._load_room(room, maxf(40.0, x - 40.0))
	s.px = x
	s.py = FLOOR
	s.vx = 0.0
	s.grace = 99.0
	s.dlg = {}
	s.overlay = ""
	s.gt.sim = {}


static func run(s) -> void:
	Game.cli["allrooms"] = "1"
	Game.state["act"] = 5
	Game.state["roster"] = Game.CHARS.duplicate()
	Game.state["flags"]["g_hatch"] = true
	Game.state["flags"]["g_shelf"] = true
	Game.state["flags"]["pen_respect"] = true
	Game.state["insults"] = 8
	var fails := 0
	var ok_n := 0
	for q in Quests.LIST:
		var id: String = q["id"]
		var why := ""
		Game.state["items"] = ["samosa", "samosa", "juice", "paratha"]
		Game.state["insults"] = 8
		if Quests.status(id) != "available":
			why = "status is %s, not available" % Quests.status(id)
		var g: Dictionary = q["giver"]
		if why == "":
			for r in Quests.rooms_of(q):
				if not Layout.path_exists(str(g["room"]), str(r)):
					why = "no walkable path %s -> %s" % [g["room"], r]
		# giver
		if why == "":
			goto_room(s, str(g["room"]), float(g["x"]))
			s.qr.rebuild()
			var gn := npc_of(s, id, "giver", -1)
			if gn.is_empty():
				why = "giver NPC missing in %s" % g["room"]
			else:
				s.qr.talk(gn)
				flush(s)
				if not Quests.started(id):
					why = "quest did not start after talking to giver"
		var guard := 0
		var last_room: String = str(g["room"])
		var last_x: float = float(g["x"])
		while why == "" and not Quests.is_done(id) and guard < 40:
			guard += 1
			var step: Dictionary = Quests.cur_step(id)
			var before: int = Quests.step_of(id)
			var tgs := Quests.targets(id)
			for t in tgs:
				if t["done"]:
					continue
				if step.has("time"):
					var secs := travel_secs(last_room, last_x, str(t["room"]), float(t["x"]))
					if secs < 0.0 or secs > float(step["time"]) * 0.8:
						why = "timed step impossible: %.0fs travel vs %ss" % [secs, step["time"]]
						break
				goto_room(s, str(t["room"]), float(t["x"]))
				s.qr.rebuild()
				match str(step["type"]):
					"talk", "pen":
						var role := "giver" if t.get("giver", false) else "target"
						var n := npc_of(s, id, role, int(t["ti"]))
						if n.is_empty():
							why = "target NPC %s missing in %s" % [t["name"], t["room"]]
						else:
							if step["type"] == "pen" and not Pen.OPPONENTS.has(str(t["opp"])):
								why = "pen opponent %s missing" % t["opp"]
							if step.has("carrier"):
								Game.state["party"] = ["hero", str(step["carrier"])]
								s.leader_i = 0
								s.qr.talk(n)  # wrong leader: must refuse
								flush(s)
								if Quests.step_of(id) != before or Quests.targets(id)[int(t["ti"])]["done"]:
									why = "carrier check did not block the wrong leader"
								Game.state["party"] = [str(step["carrier"]), "hero"]
								s.leader_i = 0
							s.qr.talk(n)
							flush(s)
					"fetch":
						s.qr.tick(0.016)
						flush(s)
					"skill":
						var sk := str(step["skill"])
						Game.state["party"] = [sk, "hero" if sk != "hero" else "rage"]
						s.leader_i = 0
						var wrong: String = "rage" if sk != "rage" else "hero"
						Game.state["party"] = [wrong, sk]
						s.qr.hint_cd = 0.0
						var consumed: bool = s.qr.special_pressed()
						if Quests.targets(id)[int(t["ti"])]["done"]:
							why = "wrong leader solved the %s spot" % sk
						Game.state["party"] = [sk, wrong]
						s.leader_i = 0
						if Quests.HOLD_SKILLS.has(sk):
							s.gt.sim = {"special": true}
							s.vx = 220.0 if sk == "sports" else 0.0
							for i in 90:
								s.qr.tick(0.016)
								if not s.dlg.is_empty():
									break
						else:
							s.qr.special_pressed()
						s.gt.sim = {}
						flush(s)
					"fight":
						if Game.fight_config(str(t["fight"])).is_empty():
							why = "fight %s missing" % t["fight"]
						var found := false
						for e in s.enemies:
							if e.has("q") and e["q"]["id"] == id and e["q"]["kind"] == "fight":
								found = true
						if not found:
							why = "fight enemy not spawned"
						else:
							Quests.target_done(id, int(t["ti"]))
							s.qr.rebuild()
				if why != "":
					break
				last_room = str(t["room"])
				last_x = float(t["x"])
			if why == "" and not Quests.is_done(id) and Quests.step_of(id) == before and Quests.targets(id).filter(func(x): return not x["done"]).size() == tgs.filter(func(x): return not x["done"]).size() and not tgs.is_empty():
				why = "step %d did not progress (%s)" % [before, step.get("text", "")]
		if why == "" and not Quests.is_done(id):
			why = "never completed"
		if why == "":
			print("QUEST OK ", id)
			ok_n += 1
		else:
			print("QUEST FAIL ", id, ": ", why)
			fails += 1
	print("QUESTTEST DONE %d ok, %d failed, state=%s" % [ok_n, fails, str(Game.state["quests"]).substr(0, 60)])
	s.get_tree().quit()
