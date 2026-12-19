extends Node
## Unattended full-campaign harness. `-- --e2e [--speed=8] [--e2efrom=N --e2eto=M] [--e2esave] [--e2eshots=0,5,30:12] [--e2etitle] [--e2ewatch=240]`
## Cutscene choices/notices/rolls are driven by the player's autoplay (the choice takes END HIM first, then CALL HIS NAME, to exercise the loop).
## Prints one `E2E step=.. type=.. id=.. result=ok|lost xN|forced|stuck t=..` line per campaign step and a final `E2E DONE ...`.
## Game._ready sets the CLI flags (ai/ai0/autoplay/autopilot/nosave); this node only drives what flags cannot: duo select, canteen/map exit,
## detention retry, force-win after 3 losses, per-step watchdog, memory log, screenshots.

const STEPS: Array = preload("res://scripts/story/campaign.gd").STEPS

var from := 0
var to := 0
var cur_step := -1
var step_t0 := 0
var node_id := 0       ## instance id of the screen we already acted on
var screen_t0 := 0
var loses := 0
var forced := false
var stuck := false
var forced_list: Array = []
var stuck_list: Array = []
var sel_k := 0         ## duo-select rotation counter
var watch := 240.0
var run_t0 := 0
var shots := {}        ## step -> delay seconds
var shot_done := {}
var running := false
var last_click := 0
var jdone := false     ## per roam step: journal + map trips already made
var mdone := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	from = int(Game.cli.get("e2efrom", 0))
	to = int(Game.cli.get("e2eto", STEPS.size() - 1))
	watch = float(Game.cli.get("e2ewatch", 240.0))
	for tok in str(Game.cli.get("e2eshots", "")).split(",", false):  # step[:delay[:screen]]  e.g. 19:0.8:canteen
		var kv := tok.split(":")
		shots[int(kv[0])] = {"d": float(kv[1]) if kv.size() > 1 else 2.5, "on": kv[2] if kv.size() > 2 else ""}
	if Game.cli.has("e2eui"):  # scripted player path: title -> new game -> skip -> select -> fight -> pause -> continue -> free play -> rush -> map
		_ui_test()
		return
	Game.step_finished.connect(_on_step_finished)
	run_t0 = Time.get_ticks_msec()
	Game.mode = "story"
	if Game.cli.has("e2etitle"):  # windowed tour: show the title for a moment, then NEW GAME
		Game.goto(Game.TITLE)
		await get_tree().create_timer(3.0, true, false, true).timeout
		_shot("e2e_title")
		await get_tree().create_timer(0.5, true, false, true).timeout
	if Game.cli.has("e2eresume"):  # second process of the save/load test: continue from the saved state (--savepath=...)
		Game.reset_state()
		Game.load_game()
		from = int(Game.state["step"])
		print("E2E RESUME step=%d party=%s roster=%s marks=%s" % [from, Game.state["party"], Game.state["roster"], Game.state["marks"]])
	else:
		_replay_before(from)
	running = true
	_begin(from)
	Game.run_step()


## Mid-campaign start: apply the instant steps (unlock / flag / act) before `n` so the state matches a played game.
func _replay_before(n: int) -> void:
	Game.reset_state()
	for i in n:
		var s: Dictionary = STEPS[i]
		if s.has("act"):
			Game.state["act"] = s["act"]
		match str(s.get("type", "")):
			"cutscene":  # cutscene {"flag"} steps (ruler, bankai, yardstick...) must also be replayed
				for raw in preload("res://scripts/story/cutscenes.gd").SCENES.get(str(s["id"]), []):
					if raw is Dictionary and raw.has("flag"):
						Game.state["flags"][raw["flag"]] = true
					elif raw is Dictionary and raw.has("party"):  # silent party steps inside scenes
						Game.state["party"] = Array(raw["party"]).duplicate()
			"roam":
				if s.has("party"):
					Game.state["party"] = Array(s["party"]).duplicate()
			"flag":
				Game.state["flags"][s["flag"]] = s.get("value", true)
			"unlock":
				for r in s.get("rooms", []):
					if not Game.state["rooms"].has(r):
						Game.state["rooms"].append(r)
				for ch in s.get("chars", []):
					if not Game.state["roster"].has(ch):
						Game.state["roster"].append(ch)
				for r in s.get("lock", []):
					Game.state["rooms"].erase(r)
	if Game.cli.has("e2eparty"):  # --e2eparty=hero,tech: fixed duo for every select (require still applies)
		Game.state["party"] = Array(str(Game.cli["e2eparty"]).split(","))
	Game.state["step"] = n
	Game.state["period"] = n


func _begin(i: int) -> void:
	cur_step = i
	step_t0 = Time.get_ticks_msec()
	node_id = 0
	loses = 0
	forced = false
	stuck = false
	jdone = false
	mdone = false
	if Game.cli.has("e2eclick"):  # windowed tour: watch shot cutscenes at human pace (harness taps confirm every N s)
		if shots.has(i) and str(STEPS[i].get("type", "")) == "cutscene":
			Game.cli.erase("autoplay")
		else:
			Game.cli["autoplay"] = "1"


func _secs(since: int) -> float:
	return (Time.get_ticks_msec() - since) / 1000.0


func _on_step_finished(i: int) -> void:
	if not running or i != cur_step:
		return
	var s: Dictionary = STEPS[i]
	var res := "ok"
	if stuck:
		res = "stuck"
	elif forced:
		res = "forced"
	elif loses > 0:
		res = "lost x%d" % loses
	if forced and not forced_list.has(i):
		forced_list.append(i)
	print("E2E step=%d type=%s id=%s result=%s t=%.1f" % [i, s.get("type", "?"), s.get("id", s.get("fight", s.get("goal", {}).get("room", ""))), res, _secs(step_t0)])
	if (i + 1) % 10 == 0:
		print("E2E MEM step=%d static=%.1fMB nodes=%d objects=%d" % [i, OS.get_static_memory_usage() / 1048576.0, Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.OBJECT_COUNT)])
	if i >= to or i + 1 >= STEPS.size():
		running = false
		print("E2E DONE steps=%d forced=%s stuck=%s total=%.0f" % [i - from + 1, forced_list, stuck_list, _secs(run_t0)])
		get_tree().quit()
		return
	_begin(i + 1)


func _where() -> String:
	var c: Node = Game.current
	if c == null or not is_instance_valid(c):
		return "none"
	var w: String = String(c.get_script().resource_path).get_file().get_basename()
	if "phase" in c:
		w += "/" + str(c.phase)
	elif "rid" in c:
		w += "/" + str(c.rid)
	elif "page" in c:
		w += "/" + str(c.page)
	return w


func _process(_d: float) -> void:
	if not running:
		return
	var c: Node = Game.current
	var el := _secs(step_t0)
	if el > watch:
		print("E2E STUCK step=%d where=%s" % [cur_step, _where()])
		stuck = true
		stuck_list.append(cur_step)
		Game.step_done()
		return
	if shots.has(cur_step) and not shot_done.has(cur_step) and c != null and is_instance_valid(c) and c.is_inside_tree():
		var sh: Dictionary = shots[cur_step]
		var base: String = String(c.get_script().resource_path).get_file().get_basename()
		if (sh["on"] == "" and el > sh["d"]) or (sh["on"] == base and _secs(screen_t0) > sh["d"] and c.get_instance_id() == node_id):
			shot_done[cur_step] = true
			_shot("e2e_%d_%s" % [cur_step, STEPS[cur_step].get("type", "?")])
			if Game.cli.has("e2eshotquit"):
				get_tree().create_timer(0.4, true, false, true).timeout.connect(get_tree().quit)
	if c == null or not is_instance_valid(c) or not c.is_inside_tree():
		return
	var id := c.get_instance_id()
	if id != node_id:
		node_id = id
		screen_t0 = Time.get_ticks_msec()
		if c.get_script().resource_path == Game.DETENTION:
			loses += 1
			print("E2E LOST step=%d x%d party=%s fight=%s" % [cur_step, loses, Game.state["party"], STEPS[cur_step].get("fight", "(school fight)")])
	var path: String = c.get_script().resource_path
	var st := _secs(screen_t0)
	var slow := 1.2 if shots.has(cur_step) else 0.4
	if path == Game.CUTSCENE and not c.auto and Game.cli.has("e2eclick") and _secs(last_click) > float(Game.cli["e2eclick"]):
		last_click = Time.get_ticks_msec()
		_ev("confirm", true)
		await get_tree().process_frame
		_ev("confirm", false)
	match path:
		Game.SELECT:
			if st > slow and not c.done:
				c.picks = _pick(c.roster)
				c._finish()
		Game.CANTEEN:
			if st > slow:
				c._leave()
		Game.MAP:
			if st > slow:
				c._leave()
		Game.DETENTION:
			if st > 0.3:
				c.cur = 0
				c._main_pick()
		Game.SCHOOL:  # exercise journal + map round trips (resume params must survive) once per roam step
			if STEPS[cur_step].get("type", "") == "roam" and not c.solo and st > 0.25 and c.overlay == "" and c.dlg.is_empty():
				if not jdone:
					jdone = true
					c.open_journal()
				elif not mdone:
					mdone = true
					c._open_map()
		Game.JOURNAL:
			if st > 0.4:
				for i in 8:  # cycle every tab, then leave
					c._input(_act("assist"))
				c._input(_act("cancel"))
		Game.ARENA:
			if loses >= 3 and not forced and c.phase == "fight" and c.phase_t > 1.0:
				forced = true
				print("E2E FORCE-WIN step=%d (3 losses)" % cur_step)
				c.finish(true)


## Rotate through the roster so every unlocked character fights: pairs (0,1) (2,3) ... wrapping.
func _pick(roster: Array) -> Array:
	var n := roster.size()
	var a: String = roster[(2 * sel_k) % n]
	var b: String = roster[(2 * sel_k + 1) % n]
	if Game.cli.has("e2eparty"):
		a = str(Game.cli["e2eparty"]).split(",")[0]
		b = str(Game.cli["e2eparty"]).split(",")[1]
	sel_k += 1
	var req: Array = STEPS[cur_step].get("require", [])
	if not req.is_empty():
		return Game.enforce_require(req, [a, b])
	print("E2E PICK step=%d party=%s roster=%d" % [cur_step, [a, b], n])
	return [a, b]


func _shot(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://shots"))
	var p := ProjectSettings.globalize_path("res://shots/%s.png" % name)
	get_viewport().get_texture().get_image().save_png(p)
	print("E2E SHOT ", p, " where=", _where())


# ================================================================ scripted player-path test (`--e2eui --savepath=user://ui_test.json --fresh`)
func _act(action: String) -> InputEventAction:
	var e := InputEventAction.new()
	e.action = action
	e.pressed = true
	return e


func _ev(action: String, down: bool) -> void:
	var e := InputEventAction.new()
	e.action = action
	e.pressed = down
	Input.parse_input_event(e)


func _tap(action: String) -> void:
	_ev(action, true)
	for i in 3:
		await get_tree().process_frame
	_ev(action, false)
	for i in 3:
		await get_tree().process_frame


func _wait_for(path: String, timeout := 30.0) -> bool:
	var t0 := Time.get_ticks_msec()
	while _secs(t0) < timeout:
		var c: Node = Game.current
		if c != null and is_instance_valid(c) and c.is_inside_tree() and c.get_script().resource_path == path:
			await get_tree().create_timer(0.3, true, false, true).timeout
			return true
		await get_tree().process_frame
	return false


func _ck(name: String, ok: bool, extra := "") -> void:
	print("UI %s %s %s" % ["OK" if ok else "FAIL", name, extra])


func _title_pick(id: String) -> void:
	var tt: Node = Game.current
	var idx := -1
	for i in tt.items.size():
		if tt.items[i][1] == id:
			idx = i
	_ck("title has " + id, idx >= 0)
	for k in 12:
		if tt.sel == idx:
			break
		await _tap("down")
	await _tap("confirm")


func _ui_test() -> void:
	Game.cli.erase("ai")
	Game.cli.erase("autoplay")
	Game.cli.erase("autopilot")
	Game.reset_state()
	Game.goto(Game.TITLE)
	_ck("title", await _wait_for(Game.TITLE))
	_ck("no CONTINUE on a fresh profile", not Game.has_save())
	await _title_pick("new")
	_ck("new game -> first cutscene", await _wait_for(Game.CUTSCENE) and Game.state["step"] == 0)
	_ev("cancel", true)  # hold K = skip
	var t0 := Time.get_ticks_msec()
	while _secs(t0) < 60.0 and Game.current.get_script().resource_path != Game.SELECT:
		await get_tree().process_frame
	_ev("cancel", false)
	_ck("skip cutscenes -> duo select", Game.current.get_script().resource_path == Game.SELECT, "step=%d" % Game.state["step"])
	print("UI select roster=", Game.current.roster, " cur=", Game.current.cur)
	await _tap("confirm")      # pick roster[0]
	await _tap("right")
	await _tap("confirm")      # pick roster[1]
	await _tap("confirm")      # confirm duo
	print("UI picks=", Game.current.picks if "picks" in Game.current else "-", " now=", Game.current.get_script().resource_path)
	_ck("select -> tutorial fight", await _wait_for(Game.ARENA) and str(Game.current.params.get("fight", "")) == "tutorial", "party=%s" % [Game.state["party"]])
	await get_tree().create_timer(3.0, true, false, true).timeout
	await _tap("pause")
	_ck("pause opens", get_tree().paused and Game._pause_layer.visible)
	_ck("pause lists new controls", "Dash" in Game._pause_label.text and "Throw" in Game._pause_label.text and "AUTO-COMBO" in Game._pause_label.text)
	await _tap("pause")
	_ck("pause closes", not get_tree().paused and not Game._pause_layer.visible)
	var snap: String = JSON.stringify(Game.state)
	var step_now: int = Game.state["step"]
	await _tap("pause")
	var q := InputEventKey.new()
	q.physical_keycode = KEY_Q
	q.pressed = true
	Input.parse_input_event(q)
	_ck("pause + Q -> title", await _wait_for(Game.TITLE))
	_ck("save exists after quitting mid-campaign", Game.has_save())
	# CONTINUE: wipe memory, reload from disk, compare
	Game.reset_state()
	Game.load_game()
	var back: Dictionary = JSON.parse_string(JSON.stringify(Game.state))
	var orig: Dictionary = JSON.parse_string(snap)
	var same := true
	for k in ["step", "act", "party", "roster", "rooms", "quests", "marks", "world", "flags", "chem"]:
		if JSON.stringify(back.get(k)) != JSON.stringify(orig.get(k)):
			same = false
			print("UI diff key ", k, " ", back.get(k), " vs ", orig.get(k))
	_ck("save/load round trip", same and int(Game.state["step"]) == step_now, "step=%d party=%s" % [Game.state["step"], Game.state["party"]])
	Game.goto(Game.TITLE)
	await _wait_for(Game.TITLE)
	await _title_pick("continue")
	_ck("CONTINUE -> same fight, same party", await _wait_for(Game.ARENA) and str(Game.current.params.get("fight", "")) == "tutorial" and Game.state["party"] == orig["party"])
	Game.goto(Game.TITLE)
	await _wait_for(Game.TITLE)
	Game.cli["ai"] = "1"
	Game.cli["speed"] = "1"
	await _title_pick("free")
	for i in 5:
		await _tap("down")
	await _tap("confirm")
	var arena_ok: bool = await _wait_for(Game.ARENA)
	_ck("FREE PLAY starts a fight", arena_ok and Game.mode == "free")
	await get_tree().create_timer(2.0, true, false, true).timeout
	Game.current.finish(true)
	_ck("FREE PLAY fight -> title", await _wait_for(Game.TITLE, 40.0))
	await _title_pick("rush")
	_ck("BOSS RUSH -> duo select", await _wait_for(Game.SELECT))
	Game.current.picks = ["hero", "rage"]
	Game.current._finish()
	_ck("BOSS RUSH starts a boss fight", await _wait_for(Game.ARENA) and Game.mode == "rush", str(Game.current.params.get("fight", "")))
	await get_tree().create_timer(2.0, true, false, true).timeout
	Game.current.finish(false)
	_ck("BOSS RUSH loss -> title", await _wait_for(Game.TITLE, 40.0))
	Game.mode = "story"
	await _title_pick("map")
	_ck("MAP opens", await _wait_for(Game.MAP))
	await _tap("confirm")
	_ck("MAP confirm -> school", await _wait_for(Game.SCHOOL))
	await get_tree().create_timer(1.0, true, false, true).timeout
	get_tree().quit()
