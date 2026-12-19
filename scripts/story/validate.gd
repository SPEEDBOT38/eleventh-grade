extends Node
## Story validator. Run: --scene=res://scripts/story/validate.gd --quit=5   -> prints "VALIDATE OK" or lists problems.

const Cuts = preload("res://scripts/story/cutscenes.gd")
const Chem = preload("res://scripts/story/chemistry.gd")
const Player = preload("res://scripts/story/cutscene_player.gd")
const Speakers = preload("res://scripts/story/panel_speakers.gd")
const Portrait = preload("res://scripts/story/portrait.gd")
const Camp = preload("res://scripts/story/campaign.gd")
const Fights = preload("res://scripts/story/fights.gd")
const RoomsD = preload("res://scripts/world/rooms.gd")
const QuestsD = preload("res://scripts/world/quests.gd")
const Pen = preload("res://scripts/world/penfight.gd")
const Lay = preload("res://scripts/world/layout.gd")
const PROC_BG := ["black", "night_home", "pencil", "card_closeup", "assembly_crack", "school_empty"]  ## drawn in code, no png
const ART_SPEAKERS := ["ashwatthama", "pa", "duster_spirit", "narrator", "circuit"]

const STAGES := ["classroom", "corridor", "chem_lab", "physics_lab", "staff_room", "exam_hall", "assembly", "terrace", "canteen", "bike_shed",
	"library", "store_room", "banyan", "principal_office", "sports_room", "gate", "night_home", "assembly_crack", "black", "pencil", "school_empty", "card_closeup", "assembly_final", "assembly_before"]
const ROOMS := ["gate", "reception", "canteen", "cooler", "corridor_6a", "class_11a", "chem_lab", "physics_lab", "staff_room", "exam_hall", "assembly",
	"tanks", "banyan", "library", "store_room", "sports_room", "bike_shed", "principal_office"]
const SPEAKERS := ["hero", "rage", "sports", "tech", "tycoon", "pen", "duster", "circuit", "ashwatthama", "principal", "pa", "duster_spirit", "mumma",
	"tycoon_mom", "bunty", "chintu", "topper", "monitor", "munna", "parent", "narrator", "bully", "teacher_maths", "teacher_pt", "rival_twin_a", "rival_twin_b", "senior_lead", "senior_muscle"]

var errs := 0
var warns := 0


func _ready() -> void:
	for id in Cuts.SCENES:
		_scene(id, Cuts.SCENES[id])
	var chem_n := 0
	for id in Chem.all_ids():
		var st: Array = Chem.scene(id)
		if st.is_empty():
			_err("chem scene missing " + id)
			continue
		chem_n += 1
		if not (st[-1] is Dictionary and st[-1].has("chem")):
			_err(id + " does not end with chem step")
		_scene(id, st)
	var chars := Game.CHARS.duplicate()
	var seen_scenes := 0
	for i in Camp.STEPS.size():
		var s: Dictionary = Camp.STEPS[i]
		var tp: String = s.get("type", "")
		match tp:
			"cutscene":
				seen_scenes += 1
				if Player.find_scene(s["id"]).is_empty():
					_err("step %d: unknown cutscene %s" % [i, s["id"]])
			"fight":
				var cfg := _fight(s["fight"])
				if cfg.is_empty():
					_warn("step %d: fight %s not found (yet)" % [i, s["fight"]])
			"unlock":
				for r in s.get("rooms", []):
					if not ROOMS.has(r):
						_err("step %d: unknown room %s" % [i, r])
			"corridor":
				if not ROOMS.has(s.get("room", "")):
					_err("step %d: bad corridor room" % i)
			"roam":
				for key in ["goal", "start"]:
					if not s.has(key):
						if key == "goal":
							_err("step %d: roam step without goal" % i)
						continue
					var g: Dictionary = s[key]
					if not RoomsD.has_room(str(g.get("room", ""))):
						_err("step %d: roam %s room %s not in layout" % [i, key, g.get("room", "")])
					else:
						var w: float = float(RoomsD.ROOMS[g["room"]]["width"])
						if float(g.get("x", -1.0)) < 0.0 or float(g.get("x", -1.0)) > w:
							_err("step %d: roam %s x=%s outside room width %d" % [i, key, g.get("x", "?"), int(w)])
					if key == "goal":  # a goal behind a one-way wall or inside a gap can't be reached without the right friend
						for gt in Lay.EXTRA.get(str(g.get("room", "")), {}).get("gates", []):
							var past: bool = float(g["x"]) > float(gt["x"]) - 42.0
							var wall: bool = gt["type"] in ["outburst", "cupboard", "bribe", "timed"] or bool(gt.get("solid", false))
							if past and (wall or gt["type"] == "pit"):
								_err("step %d: roam goal x=%s is behind gate %s (x=%s)" % [i, g["x"], gt["id"], gt["x"]])
			"canteen", "select", "map", "scene", "flag":
				pass
			_:
				_err("step %d: bad type %s" % [i, tp])
	_flow_checks()
	_pacing()
	_old_save()
	for room in Lay.EXTRA:  # every roaming mob must show who you will fight: its drawn ids = the first members of its fight team
		for m in Lay.EXTRA[room].get("mobs", []):
			var mcfg := _fight(str(m["fight"]))
			var mids: Array = Lay.mob_ids(mcfg)
			if mcfg.is_empty() or mids.is_empty():
				_err("mob %s/%s: fight %s has no team" % [room, m["id"], m["fight"]])
			for i in mids.size():
				var kk: String = str(mcfg["team1"][i] if mcfg["team1"][i] is String else mcfg["team1"][i].get("kit", ""))
				if mids[i] != kk or not _kit_exists(kk):
					_err("mob %s/%s: drawn id %s != fight member %s (or kit missing)" % [room, m["id"], mids[i], kk])
	var kits := ["hero", "rage", "sports", "tech", "tycoon", "pen", "duster", "circuit", "dummy"]
	for fid in Fights.FIGHTS:
		var cfg: Dictionary = Fights.FIGHTS[fid]
		for sp in cfg.get("team1", []):
			var k: String = sp if sp is String else sp.get("kit", "")
			if not _kit_exists(k):
				_warn("fight %s: kit %s missing (yet)" % [fid, k])
		if not STAGES.has(cfg.get("stage", "classroom")):
			_err("fight %s: bad stage" % fid)
	for k in Fights.FREE_FIGHTERS:
		if not _kit_exists(k):
			_warn("free-play kit %s missing (yet)" % k)
	for q in QuestsD.LIST:
		for r in QuestsD.rooms_of(q):
			if not RoomsD.has_room(str(r)):
				_err("quest %s: unknown room %s" % [q["id"], r])
		for st in q["steps"]:
			for tg in st["targets"]:
				if tg.has("room") and tg.has("x") and float(tg["x"]) > float(RoomsD.ROOMS[tg["room"]]["width"]):
					_err("quest %s: target x %s outside %s" % [q["id"], tg["x"], tg["room"]])
				if tg.has("fight") and _fight(str(tg["fight"])).is_empty():
					_err("quest %s: unknown fight %s" % [q["id"], tg["fight"]])
				if tg.has("opp") and not Pen.OPPONENTS.has(str(tg["opp"])):
					_err("quest %s: unknown pen opponent %s" % [q["id"], tg["opp"]])
	print("VALIDATE steps=%d cutscene_steps=%d scenes=%d chem=%d warnings=%d errors=%d" % [Camp.STEPS.size(), seen_scenes, Cuts.SCENES.size(), chem_n, warns, errs])
	print("VALIDATE OK" if errs == 0 else "VALIDATE FAIL")
	get_tree().quit()


## Walk the campaign accumulating unlocks (on a scratch copy of Game.state): roam goals reachable (BFS over unlocked rooms/acts),
## every fight/select has >= 2 roster chars, explicit team0 kits / step "party" are in the roster.
func _flow_checks() -> void:
	var backup: Dictionary = Game.state.duplicate(true)
	Game.reset_state()
	var here := "gate"
	for i in Camp.STEPS.size():
		var s: Dictionary = Camp.STEPS[i]
		if s.has("act"):
			Game.state["act"] = s["act"]
		var roster: Array = Game.state["roster"]
		match str(s.get("type", "")):
			"unlock":
				for r in s.get("rooms", []):
					if not Game.state["rooms"].has(r):
						Game.state["rooms"].append(r)
				for ch in s.get("chars", []):
					if not roster.has(ch):
						roster.append(ch)
				for r in s.get("lock", []):
					Game.state["rooms"].erase(r)
			"roam":
				for ch in s.get("party", []):
					if not roster.has(ch):
						_err("step %d: roam party char %s not in roster %s" % [i, ch, roster])
				var g: Dictionary = s["goal"]
				var from: String = str(s.get("start", {}).get("room", here))
				if not Lay.path_exists(from, str(g["room"])):
					_err("step %d: roam goal %s unreachable from %s with rooms %s act %d" % [i, g["room"], from, Game.state["rooms"], int(Game.state["act"])])
				if not Lay.room_open(str(g["room"])) or not Lay.room_open(from):
					_err("step %d: roam %s -> %s uses a room that is not unlocked yet" % [i, from, g["room"]])
				here = str(g["room"])
			"select", "fight":
				if roster.size() < 2:
					_err("step %d: %s needs 2 roster chars, have %s" % [i, s["type"], roster])
				for ch in s.get("party", []):
					if not roster.has(ch):
						_err("step %d: party char %s not in roster %s" % [i, ch, roster])
				if s["type"] == "fight":
					for sp in _fight(str(s["fight"])).get("team0", []):
						var k: String = sp if sp is String else str(sp.get("kit", ""))
						if k in Game.CHARS and not roster.has(k):
							_err("step %d: fight %s team0 kit %s not in roster %s" % [i, s["fight"], k, roster])
	Game.state = backup


## Flow rules: first input < 40 s, first punch < 4 min (reading at 18 chars/s), never two cutscenes in a row > 12 lines (the ending is exempt).
func _pacing() -> void:
	Game.cli["allrooms"] = "1"  # path estimates ignore what is unlocked at that moment
	var t := 0.0
	var first_input := -1.0
	var first_punch := -1.0
	var run_lines := 0
	var run_ids := []
	var ending := false
	for i in Camp.STEPS.size():
		var s: Dictionary = Camp.STEPS[i]
		match str(s.get("type", "")):
			"cutscene":
				var sc: Array = Player.find_scene(str(s["id"]))
				var n := 0
				for raw in sc:
					var st: Dictionary = Player._norm(raw)
					if st.has("say"):
						n += 1
					if first_punch < 0.0:
						t += _est(st)
				if str(s["id"]) == "a5_circle":
					ending = true
				if not ending:
					run_lines += n
					run_ids.append(s["id"])
					if run_ids.size() > 1 and run_lines > 12:
						_warn("pacing: cutscenes %s play back to back with %d lines" % [run_ids, run_lines])
			"roam":
				if first_input < 0.0:
					first_input = t
				if first_punch < 0.0:
					t += _est_walk(s)
				run_lines = 0
				run_ids = []
			"fight":
				if first_punch < 0.0:
					first_punch = t + 4.0
				run_lines = 0
				run_ids = []
			_:
				run_lines = 0
				run_ids = []
	Game.cli.erase("allrooms")
	print("PACING first_input=%.0fs (limit 40) first_punch=%.0fs (limit 240)" % [first_input, first_punch])
	if first_input > 40.0:
		_err("first input after %.0fs" % first_input)
	if first_punch > 240.0:
		_err("first punch after %.0fs" % first_punch)


func _est(st: Dictionary) -> float:
	if st.has("say"):
		return String(st["text"]).length() / 18.0 + 0.4 + (1.0 if st.get("beat", false) else 0.0)
	if st.has("hush"):
		return float(st["hush"])
	if st.has("wait"):
		return float(st["wait"])
	if st.has("card"):
		return 2.6 if st["card"].get("fast", false) else 3.4
	if st.has("roll"):
		return 12.0 if st["roll"] == "ASHWATTHAMA" else 5.5
	if st.has("notice"):
		return 3.0 + String(st.get("text", "")).length() / 18.0
	if st.has("title"):
		return 3.0
	if st.has("chapter"):
		return 2.5
	if st.has("hook"):
		return 3.2
	if st.has("choice"):
		return 2.0
	return 0.0


## Seconds to walk a roam step at 160 px/s along the room graph (+0.6 s per door).
func _est_walk(s: Dictionary) -> float:
	var room: String = str(s.get("start", {}).get("room", "gate"))
	var x: float = float(s.get("start", {}).get("x", 80))
	var g: Dictionary = s["goal"]
	var dist := 0.0
	var n := 0
	while room != str(g["room"]) and n < 12:
		var l: Dictionary = Lay.next_link(room, str(g["room"]))
		if l.is_empty():
			break
		dist += absf(x - float(l["x"])) + 100.0
		room = str(l["to"])
		x = float(l["tx"])
		n += 1
	dist += absf(x - float(g["x"]))
	return dist / 160.0


## A save from the previous campaign (no "v", old step numbers) must load and restart the act it was in.
func _old_save() -> void:
	var backup: Dictionary = Game.state.duplicate(true)
	var old_path: String = Game.save_path
	Game.save_path = "user://migr_test.json"
	var f := FileAccess.open(Game.save_path, FileAccess.WRITE)
	f.store_string(JSON.stringify({"act": 3, "step": 61, "party": ["hero", "rage"], "roster": ["hero", "rage", "sports", "tech", "tycoon", "pen", "duster"], "flags": {"ruler": true}}))
	f.close()
	Game.reset_state()
	Game.load_game()
	var want: int = Camp.act_start(3)
	if int(Game.state["step"]) != want or int(Game.state["v"]) != 3:
		_err("old save not migrated: step=%s want %d" % [Game.state["step"], want])
	else:
		print("OLD SAVE act 3 step 61 -> step %d (%s) OK" % [want, Camp.STEPS[want].get("id", Camp.STEPS[want].get("type"))])
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Game.save_path))
	Game.save_path = old_path
	Game.state = backup


func _kit_exists(k: String) -> bool:
	for d in ["chars", "mobs", "bosses"]:
		if ResourceLoader.exists("res://scripts/fight/%s/%s.gd" % [d, k]):
			return true
	return false


func _fight(id: String) -> Dictionary:
	for path in Game.FIGHT_FILES:
		if ResourceLoader.exists(path):
			var f: Dictionary = load(path).FIGHTS
			if f.has(id):
				return f[id]
	return {}


func _scene(id: String, steps: Array) -> void:
	if steps.is_empty():
		_err("empty scene " + id)
	var cur_panel := ""
	for raw in steps:
		var s: Dictionary = Player._norm(raw)
		if s.has("bg"):
			cur_panel = ""
		if s.has("panel") and FileAccess.file_exists("res://assets/story/%s.png" % s["panel"]):
			cur_panel = str(s["panel"])
		elif s.has("panel"):
			cur_panel = ""
		if s.has("say") and cur_panel != "" and not ["narrator", "pa"].has(str(s["say"])):
			var pp: Dictionary = Speakers.POS.get(cur_panel, {})
			if not pp.has(str(s["say"])):
				_warn("%s: panel %s has a line from %s with no entry in panel_speakers.gd (give [x,y] or \"off\")" % [id, cur_panel, s["say"]])
		var has := false
		for k in Player.KNOWN:
			if s.has(k):
				has = true
		if not has:
			_err("%s: bad step %s" % [id, str(s)])
		if s.has("say"):
			if not SPEAKERS.has(s["say"]):
				_err("%s: unknown speaker %s" % [id, s["say"]])
			else:
				var who: String = str(Player.ALIAS.get(s["say"], s["say"]))
				if Portrait.LOOKS.has(str(s["say"])):
					who = str(s["say"])
				if not (Portrait.LOOKS.has(who) or Portrait.LOOKS.has(Portrait.look_key(who)) and who.begins_with("rival_") or ART_SPEAKERS.has(who) or Game.CHARS.has(who)):
					_err("%s: speaker %s has no portrait art (Portrait.LOOKS)" % [id, who])
				elif Game.CHARS.has(who) and not DirAccess.dir_exists_absolute(ProjectSettings.globalize_path("res://assets/chars/%s" % who)):
					_warn("%s: speaker %s has no assets/chars dir (procedural kid)" % [id, who])
			if String(s.get("text", "")).length() > 330:
				_warn("%s: very long line" % id)
		if s.has("bg"):
			var b: String = String(s["bg"]).split(":")[0]
			if not STAGES.has(b):
				_err("%s: unknown bg %s" % [id, b])
			elif not PROC_BG.has(b) and not FileAccess.file_exists("res://assets/stages/%s.png" % b) and not FileAccess.file_exists("res://assets/stages/%s.png.import" % b):
				_warn("%s: bg %s has no assets/stages png (procedural fallback)" % [id, b])
		if s.has("panel") and not FileAccess.file_exists("res://assets/story/%s.png" % s["panel"]):
			_warn("%s: panel art assets/story/%s.png missing (staged fallback)" % [id, s["panel"]])
		if s.has("notice") and (str(s["notice"]) == "" or str(s.get("text", "")) == ""):
			_err("%s: notice needs a title and text" % id)
		if s.has("roll") and str(s["roll"]) == "":
			_err("%s: empty roll" % id)
		if s.has("party"):
			for ch in s["party"]:
				if not Game.CHARS.has(ch) and ch != "circuit":
					_err("%s: party step with unknown char %s" % [id, ch])
		if s.has("choice"):
			if Array(s["choice"]).is_empty():
				_err("%s: empty choice" % id)
			for o in s.get("branch", {}):
				_scene(id + "/" + str(o), s["branch"][o])
		if s.has("chem"):
			for c in s["chem"].slice(0, 2):
				if not Game.CHARS.has(c):
					_err("%s: bad chem char" % id)


func _err(m: String) -> void:
	errs += 1
	printerr("VALIDATE ERROR: ", m)


func _warn(m: String) -> void:
	warns += 1
	print("VALIDATE warn: ", m)
