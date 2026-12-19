extends Node
## Global state, input map, scene router, campaign runner. Read ARCHITECTURE.md first.

const SAVE_PATH := "user://save.json"
var save_path := SAVE_PATH  ## --savepath=user://x.json overrides (e2e / tests never touch the real save)
const Sprites = preload("res://scripts/art/sprites.gd")
const ARENA := "res://scripts/fight/arena.gd"
const TITLE := "res://scripts/ui/title.gd"
const SELECT := "res://scripts/ui/duo_select.gd"
const CUTSCENE := "res://scripts/story/cutscene_player.gd"
const CORRIDOR := "res://scripts/world/corridor.gd"
const CANTEEN := "res://scripts/world/canteen.gd"
const SCHOOL := "res://scripts/world/school.gd"
const MAP := "res://scripts/world/map_screen.gd"
const DETENTION := "res://scripts/world/detention.gd"
const CAMPAIGN := "res://scripts/story/campaign.gd"
const FIGHTS := "res://scripts/story/fights.gd"
const JOURNAL := "res://scripts/world/journal.gd"
const PENFIGHT := "res://scripts/world/penfight.gd"
const Cards := preload("res://scripts/world/cards.gd")
const GRADES := ["F", "D", "C", "C+", "B", "B+", "A", "A+"]  ## char level 1..8

## The seven. Names locked here (PRD open question 1) so every system agrees.
const CHARS := ["hero", "rage", "sports", "tech", "tycoon", "pen", "duster"]
const NAMES := {
	"hero": "ADI", "rage": "KABIR", "sports": "ISHAAN", "tech": "NEEL",
	"tycoon": "GOLU", "pen": "PK", "duster": "DEV", "circuit": "CIRCUIT",
}
const TITLES := {
	"hero": "FULL MARKS", "rage": "RAGE ISSUES", "sports": "SPORTS QUOTA", "tech": "TECH KID",
	"tycoon": "CANTEEN TYCOON", "pen": "PEN FIGHT KING", "duster": "THE DUSTER", "circuit": "CIRCUIT",
}
const COLORS := {
	"hero": Color("d8d8d0"), "rage": Color("ff7a1a"), "sports": Color("ffd21f"), "tech": Color("2fd6e8"),
	"tycoon": Color("ff7ab8"), "pen": Color("9a5cff"), "duster": Color("c8a860"), "circuit": Color("7a9a6a"),
}

signal event(name: String, data: Dictionary)  ## cross-system bus (insults, pickups, unlocks...)
signal step_finished(i: int)  ## emitted by step_done() with the campaign step that just finished (e2e harness)

var state: Dictionary = {}
var mode := "story"  ## story | free | rush
var cli := {}
var current: Node = null
var _pause_layer: CanvasLayer
var _pause_label: Label


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().root.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF  # only the fight (60 steps/s) turns it on: arena.gd
	_setup_input()
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		cli[kv[0]] = kv[1] if kv.size() > 1 else "1"
	if cli.has("e2e"):  # unattended full run: CPU plays team 0, cutscenes autoplay, school autopilot, no real save
		for k in ["fresh", "ai", "autoplay", "autopilot"]:
			cli[k] = "1"
		cli["ai0"] = cli.get("ai0", "0.7")
		cli["speed"] = cli.get("speed", "8")
		if not cli.has("e2esave"):
			cli["nosave"] = "1"
		else:
			cli["savepath"] = cli.get("savepath", "user://e2e_save.json")
	if cli.has("savepath"):
		save_path = str(cli["savepath"])
	elif not OS.has_feature("editor"):
		save_path = "user://save_v3.json"  # the standalone exe continues the player's real save; dev runs keep save.json
	reset_state()
	if not cli.has("fresh"):
		load_game()
	if cli.has("speed"):
		Engine.time_scale = float(cli["speed"])
		Engine.physics_ticks_per_second = int(60 * float(cli["speed"]))
	if cli.has("quit"):
		get_tree().create_timer(float(cli["quit"]), true, false, true).timeout.connect(get_tree().quit)
	if cli.has("shot"):
		get_tree().create_timer(float(cli["shot"]), true, false, true).timeout.connect(_shot)
	_pause_layer = CanvasLayer.new()
	_pause_layer.layer = 90
	_pause_layer.visible = false
	add_child(_pause_layer)
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 0.6)
	bg.size = Vector2(640, 360)
	_pause_layer.add_child(bg)
	_pause_label = Label.new()
	_pause_label.text = "PAUSED\n[Esc] resume    [Q] quit to title\n\nMove WASD/Arrows   Jump W/Space   Crouch S\nLight J (mash = AUTO-COMBO)   Heavy K   Special L   Taunt P\nTag U   Assist I   Super O   Duo Super: hold I + O\nDash: double-tap fwd   Backdash: double-tap back\nBlock: hold back (down+back = low)   Push-block: guard + attack\nThrow: fwd/back + Heavy up close   Tag-out escape: U in hitstun\nPass the Chalk: Tag during your super\n[I] JOURNAL (school mode)"
	_pause_label.add_theme_font_size_override("font_size", 13)
	_pause_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pause_label.size = Vector2(640, 360)
	_pause_label.position = Vector2(0, 50)
	_pause_layer.add_child(_pause_label)


func reset_state() -> void:
	state = {
		"act": 0, "step": 0, "v": 3, "names": {}, "choices": {},  ## v = campaign version (old saves restart their act), names = speaker tag overrides, choices = cutscene picks
		"junk": 0, "coins": 0,
		"chem": {}, "flags": {}, "cards": [],
		"rooms": ["gate", "canteen", "corridor_6a", "class_11a"],
		"party": ["hero", "rage"],
		"roster": ["hero", "rage", "sports"],
		"insults": 0,
		"world": {}, "period": 0, "beaten": {}, "visited": ["gate"],  ## SCHOOL MODE: {room,x}, bell period, {enemy key: period beaten}, rooms seen
		"max_hp_penalty": 0.0,
		"upgrades": [], "items": [], "chits": [],
		"settings": {"music": 0.8, "sfx": 1.0, "voice": 1.0, "difficulty": 1.0, "difficulty_label": "normal"},
		"marks": {}, "badges": [], "quests": {}, "pen_wins": 0, "last_fight": {}, "tracked": "",  ## progression (JSON-safe)
	}


func _setup_input() -> void:
	var keys := {
		"left": [KEY_A, KEY_LEFT], "right": [KEY_D, KEY_RIGHT],
		"up": [KEY_W, KEY_UP, KEY_SPACE], "down": [KEY_S, KEY_DOWN],
		"light": [KEY_J, KEY_Z], "heavy": [KEY_K, KEY_X], "special": [KEY_L, KEY_C],
		"tag": [KEY_U, KEY_Q], "assist": [KEY_I, KEY_E], "super": [KEY_O, KEY_V], "taunt": [KEY_P, KEY_T],
		"confirm": [KEY_ENTER, KEY_J, KEY_Z], "cancel": [KEY_BACKSPACE, KEY_K, KEY_X], "pause": [KEY_ESCAPE],
	}
	var pads := {
		"up": [JOY_BUTTON_A, JOY_BUTTON_DPAD_UP], "down": [JOY_BUTTON_DPAD_DOWN],
		"left": [JOY_BUTTON_DPAD_LEFT], "right": [JOY_BUTTON_DPAD_RIGHT],
		"light": [JOY_BUTTON_X], "heavy": [JOY_BUTTON_Y], "special": [JOY_BUTTON_B],
		"tag": [JOY_BUTTON_LEFT_SHOULDER], "assist": [JOY_BUTTON_RIGHT_SHOULDER],
		"super": [JOY_BUTTON_RIGHT_STICK], "taunt": [JOY_BUTTON_LEFT_STICK],
		"confirm": [JOY_BUTTON_A], "cancel": [JOY_BUTTON_B], "pause": [JOY_BUTTON_START],
	}
	var axes := {"left": [JOY_AXIS_LEFT_X, -1.0], "right": [JOY_AXIS_LEFT_X, 1.0], "up": [JOY_AXIS_LEFT_Y, -1.0],
		"down": [JOY_AXIS_LEFT_Y, 1.0], "super": [JOY_AXIS_TRIGGER_RIGHT, 1.0], "taunt": [JOY_AXIS_TRIGGER_LEFT, 1.0]}
	for act in keys:
		if not InputMap.has_action(act):
			InputMap.add_action(act, 0.4)
		for k in keys[act]:
			var e := InputEventKey.new()
			e.physical_keycode = k
			InputMap.action_add_event(act, e)
	for act in pads:
		for b in pads[act]:
			var e := InputEventJoypadButton.new()
			e.button_index = b
			InputMap.action_add_event(act, e)
	for act in axes:
		var e := InputEventJoypadMotion.new()
		e.axis = axes[act][0]
		e.axis_value = axes[act][1]
		InputMap.action_add_event(act, e)


# ---------------------------------------------------------------- script warm-up
## Compiling the fight screen + fighter kits took 1-2 s the first time a fight opened (a frozen frame at every walk -> fight hand-off).
## A background thread compiles every screen and kit while a calm screen is up; load() on the main thread then finds them cached.
## Two threads compiling scripts that share dependencies race (seen as a bogus "cannot infer type" parse error in a kit), so the
## thread never runs while the main thread loads a screen: goto() parks it first and restarts it once the new screen is up.
var _warm := Thread.new()
var _warm_keep: Array = []  # keeps the scripts referenced so the resource cache holds them
var _warm_stop := false
var _warm_paths: Array = []
var _warm_i := 0  # next script to compile (only the thread writes it; the main thread reads it after joining)


func _warm_run() -> void:
	while _warm_i < _warm_paths.size() and not _warm_stop:
		_warm_keep.append(load(_warm_paths[_warm_i]))
		_warm_i += 1


func _warm_park() -> void:
	_warm_stop = true
	if _warm.is_started():
		_warm.wait_to_finish()


func _warm_go() -> void:
	var cur := str(current.get_script().resource_path) if current and is_instance_valid(current) and current.get_script() else ""
	if cur in [ARENA, PENFIGHT] or _warm.is_started():  # a fight loads kits as it goes: no second compiler next to it
		return
	if _warm_paths.is_empty():
		_warm_paths = [ARENA, SCHOOL, CUTSCENE, SELECT, CANTEEN, CORRIDOR, DETENTION, PENFIGHT, JOURNAL, MAP]
		for dir in ["chars", "mobs", "bosses", "hazards"]:
			for f in DirAccess.get_files_at("res://scripts/fight/" + dir):
				if f.ends_with(".gd"):
					_warm_paths.append("res://scripts/fight/%s/%s" % [dir, f])
	if _warm_i < _warm_paths.size():
		_warm_stop = false
		_warm.start(_warm_run)


func _exit_tree() -> void:
	_warm_park()


# ---------------------------------------------------------------- router
## Swap the whole screen. `path` is a script extending Node/Node2D with `var params := {}`.
func goto(path: String, params := {}) -> Node:
	_warm_park()
	get_tree().paused = false
	_pause_layer.visible = false
	Sfx.voice_queue.clear()  # an announcer/PA line from the old screen must not talk over the next one
	Sfx.voice_player.stop()
	Music.duck(false)
	var n: Node = load(path).new()
	if "params" in n:
		n.params = params
	if current and is_instance_valid(current):
		current.queue_free()
	current = n
	get_tree().root.add_child.call_deferred(n)
	get_tree().create_timer(0.5).timeout.connect(trim_art)  # old screen is gone by then
	get_tree().create_timer(0.5).timeout.connect(_warm_go)  # once the new screen is up
	return n


## Release least-recently-used textures (see Sprites.trim). Never during a fight.
func trim_art() -> void:
	if current and is_instance_valid(current) and current.get_script() and current.get_script().resource_path == ARENA:
		return
	Sprites.trim()


func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("pause") and current and current.has_method("can_pause") and current.can_pause():
		get_tree().paused = not get_tree().paused
		_pause_layer.visible = get_tree().paused
	elif get_tree().paused and e.is_action_pressed("assist") and current and current.has_method("open_journal"):
		get_tree().paused = false
		_pause_layer.visible = false
		current.open_journal()
	elif get_tree().paused and e is InputEventKey and e.pressed and e.physical_keycode == KEY_Q:
		goto(TITLE if ResourceLoader.exists(TITLE) else ARENA)


# ---------------------------------------------------------------- campaign
func new_game() -> void:
	reset_state()
	mode = "story"
	run_step()


func run_step() -> void:
	var steps: Array = load(CAMPAIGN).STEPS
	if state["step"] >= steps.size():
		state["step"] = 0
		save_game()
		goto(TITLE)
		return
	var s: Dictionary = steps[state["step"]]
	if s.has("act"):
		state["act"] = s["act"]
	match s.get("type", ""):
		"cutscene": goto(CUTSCENE, s)
		"fight":
			if s.has("require"):
				state["party"] = enforce_require(s["require"], state.get("party", []))
			goto(ARENA, s)
		"roam":
			if s.has("party"):  # e.g. the Ishaan chase: Ishaan leads
				state["party"] = Array(s["party"]).duplicate()
			goto(SCHOOL, s)
		"corridor": goto(CORRIDOR, s)
		"canteen": goto(CANTEEN, s)
		"select": goto(SELECT, s)
		"map": goto(MAP, s)
		"scene": goto(s["path"], s)
		"flag":
			state["flags"][s["flag"]] = s.get("value", true)
			step_done()
		"unlock":
			for r in s.get("rooms", []):
				if not state["rooms"].has(r):
					state["rooms"].append(r)
			for ch in s.get("chars", []):
				if not state["roster"].has(ch):
					state["roster"].append(ch)
			for r in s.get("lock", []):
				state["rooms"].erase(r)
			step_done()
		_:
			push_error("bad campaign step %s" % s)
			step_done()


## Party with the required chars first (only those in the roster), then partners from `party`/roster, max 2.
func enforce_require(req: Array, party: Array) -> Array:
	var out: Array = []
	for r in req:
		if state["roster"].has(r) and not out.has(r):
			out.append(r)
	for p in party:
		if out.size() < 2 and not out.has(p):
			out.append(p)
	for p in state["roster"]:
		if out.size() < 2 and not out.has(p):
			out.append(p)
	return out.slice(0, 2)


## Every story screen calls this when finished.
func step_done(_result := {}) -> void:
	if mode != "story":
		goto(TITLE if ResourceLoader.exists(TITLE) else ARENA)
		return
	step_finished.emit(int(state["step"]))
	state["step"] += 1
	state["period"] = int(state.get("period", 0)) + 1  # the bell period changes: beaten groups respawn
	save_game()
	run_step()


const FIGHT_FILES := [FIGHTS, "res://scripts/fight/bosses/boss_fights.gd", "res://scripts/world/mob_fights.gd"]


## ---- difficulty: ai.gd multiplies enemy AI level by settings.difficulty; easy also +15% player damage / -15% damage taken.
const DIFFS := ["easy", "normal", "hard"]
const DIFF_LEVEL := {"easy": 0.75, "normal": 1.0, "hard": 1.25}


func difficulty_label() -> String:
	return str(state.get("settings", {}).get("difficulty_label", "normal"))


func set_difficulty(label: String) -> void:
	var st: Dictionary = state["settings"]
	st["difficulty_label"] = label
	st["difficulty"] = DIFF_LEVEL.get(label, 1.0)


## Damage multiplier for a hit from team att_team (-1 = hazard) onto def_team. Human-controlled player team only.
func diff_dmg_mult(att_team: int, def_team: int) -> float:
	if cli.has("ai") or float(state.get("settings", {}).get("difficulty", 1.0)) >= 0.9:
		return 1.0
	if att_team == 0:
		return 1.15
	return 0.85 if def_team == 0 else 1.0


func fight_config(id: String) -> Dictionary:
	for path in FIGHT_FILES:
		if ResourceLoader.exists(path):
			var f: Dictionary = load(path).FIGHTS
			if f.has(id):
				return f[id].duplicate(true)
	push_error("unknown fight " + id)
	return {}


# ---------------------------------------------------------------- chemistry / helpers
func pair_key(a: String, b: String) -> String:
	var p := [a, b]
	p.sort()
	return "%s+%s" % p


func chem(a: String, b: String) -> int:
	if cli.has("allchem"):
		return 3
	return int(state["chem"].get(pair_key(a, b), 0))


func add_chem(a: String, b: String, n := 1) -> void:
	state["chem"][pair_key(a, b)] = clampi(chem(a, b) + n, 0, 3)
	event.emit("chem", {"a": a, "b": b, "rank": chem(a, b)})


func flag(name: String) -> bool:
	if name == "ruler" and has_upgrade("steel_ruler"):
		return true  # canteen shop sells the Act 1 ruler early
	return bool(state["flags"].get(name, false))


## Bought the bell-mute AND left it on in Options (defaults on once bought).
func bell_muted() -> bool:
	return (has_upgrade("bell_mute") and bool(state.get("settings", {}).get("bell_mute", true))) or bool(state["flags"].get("bell_cut", false))


func has_upgrade(name: String) -> bool:
	return state["upgrades"].has(name)


# ---------------------------------------------------------------- THE COUNT (STORY_V3 section 6)
## All derived from state.step + campaign.gd tables: nothing here is saved, so it cannot drift.
## Result card (cutin.gd) should call:  Game.story_count()  -> PRESENT now (before this fight's scene)
##   Game.story_count_after_fight() -> PRESENT after the scene that follows this fight (animate from the first to the second)
##   Game.names_lost_now() -> ["Bunty","Chintu"] names this fight just sent to ABSENT ([] in Act 2+; list them in Adi's handwriting under PEOPLE I HAVE TO REMEMBER)
func story_count() -> int:
	return load(CAMPAIGN).count_through(int(state["step"]) - 1)


func story_count_after_fight() -> int:
	var C = load(CAMPAIGN)
	for i in range(int(state["step"]), C.STEPS.size()):
		if C.COUNTS.has(C.step_key(i)):
			return int(C.COUNTS[C.step_key(i)])
	return story_count()


func names_lost_now() -> Array:
	var C = load(CAMPAIGN)
	var st := int(state["step"])
	if st < C.STEPS.size():
		return Array(C.LOST_BY_FIGHT.get(C.step_key(st), [])).duplicate()
	return []


## The PEOPLE I HAVE TO REMEMBER page: [{"name", "ticked"}] in the order written; the last line is blank all game, then "Ashwatthama".
func people_page() -> Array:
	var C = load(CAMPAIGN)
	var st := int(state["step"])
	var out: Array = []
	for p in C.PEOPLE:
		var key: String = str(p.get("fight", p.get("scene", "")))
		if not C.passed(key, st):
			continue
		var tick: bool = C.passed(str(p["tick"]), st)
		out.append({"name": str(p.get("real", p["name"])) if tick else str(p["name"]), "ticked": tick})
	out.append({"name": "Ashwatthama" if C.passed("a5_circle", st) else "", "ticked": C.passed("a5_grade", st)})
	return out


# ---------------------------------------------------------------- school mode helpers
func is_beaten(key: String) -> bool:
	return int(state["beaten"].get(key, -1)) == int(state.get("period", 0))


func mark_beaten(key: String) -> void:
	state["beaten"][key] = int(state.get("period", 0))


func set_world(room: String, x: float) -> void:
	state["world"] = {"room": room, "x": x}
	if not state["visited"].has(room):
		state["visited"].append(room)


## Open school mode (free roam from `room`,`x`; or default spawn / saved spot).
func open_school(p := {}) -> void:
	goto(SCHOOL, p)


# ---------------------------------------------------------------- progression: marks, grades, badges
## Cumulative marks needed to REACH level `lv` (1..8). Steps grow ~1.6x: 40, 64, 102, 164, 262, 419, 671.
func level_marks(lv: int) -> int:
	var total := 0
	for i in range(1, clampi(lv, 1, 8)):
		total += int(round(40.0 * pow(1.6, i - 1)))
	return total


func marks_of(id: String) -> int:
	return int(state.get("marks", {}).get(id, 0))


func char_level(id: String) -> int:
	var m := marks_of(id)
	var lv := 1
	while lv < 8 and m >= level_marks(lv + 1):
		lv += 1
	return lv


func grade_of(id: String) -> String:
	return GRADES[char_level(id) - 1]


## Adds marks to one character. Returns true if that levelled them up.
func add_marks(id: String, n: int) -> bool:
	var before := char_level(id)
	var mk: Dictionary = state.get("marks", {})
	mk[id] = marks_of(id) + n
	state["marks"] = mk
	var up := char_level(id) > before
	if up:
		event.emit("level_up", {"id": id, "level": char_level(id)})
	return up


## Product of equipped badges' multiplier `key` (1.0 if none).
func badge_mult(key: String) -> float:
	var m := 1.0
	for b in state.get("badges", []):
		m *= float(Cards.fx(str(b)).get(key, 1.0))
	return m


## Sum of equipped badges' additive `key` (meter, insult_start).
func badge_sum(key: String) -> float:
	var s := 0.0
	for b in state.get("badges", []):
		s += float(Cards.fx(str(b)).get(key, 0.0))
	return s


func coin_gain(n: int) -> int:
	return int(round(float(n) * badge_mult("coins")))


func equip_badge(id: String) -> bool:
	var bl: Array = state.get("badges", [])
	if bl.has(id) or bl.size() >= 3 or not Cards.owned(id):
		return false
	bl.append(id)
	state["badges"] = bl
	return true


func unequip_badge(id: String) -> void:
	var bl: Array = state.get("badges", [])
	bl.erase(id)
	state["badges"] = bl


## Arena-facing: multipliers/offsets for character `id` from level + equipped badges.
## {"hp": mult, "dmg": mult, "meter": start meter (flat), "meter_gain": mult, "speed": mult}
func char_bonus(id: String) -> Dictionary:
	var lv := char_level(id)
	var lvl := float(lv - 1) * 0.02
	return {
		"hp": (1.0 + lvl) * badge_mult("hp"),
		"dmg": (1.0 + lvl) * badge_mult("dmg"),
		"meter": (25.0 if lv >= 4 else 0.0) + badge_sum("meter"),
		"meter_gain": badge_mult("meter_gain"),
		"speed": (1.05 if lv >= 6 else 1.0) * badge_mult("speed"),
	}


## Called when a fight ends. stats = arena stats (max_combo, time, dmg_taken, perfect, first_hit, optional "strength" 0..1.5).
## Returns {"marks", "grade" ("A+".."F"), "level_ups": [ids], "coins", "won", "lines": [why]}.
func award_fight(stats: Dictionary, won: bool, party: Array) -> Dictionary:
	var res := {"marks": 0, "grade": "F", "level_ups": [], "coins": 0, "won": won, "lines": []}
	if not won:
		return res
	var lines: Array = ["WON THE FIGHT"]
	var m: float = 20.0 + 20.0 * float(stats.get("strength", 0.5))
	var tm: float = float(stats.get("time", 60.0))
	if tm < 30.0:
		m += 12.0
		lines.append("FAST: <30s")
	elif tm < 60.0:
		m += 6.0
		lines.append("QUICK: <60s")
	var combo := int(stats.get("max_combo", 0))
	if combo > 1:
		m += minf(float(combo), 12.0) * 2.0
		lines.append("COMBO x%d" % combo)
	var clean: bool = bool(stats.get("perfect", false)) or (stats.has("dmg_taken") and float(stats["dmg_taken"]) <= 0.0)
	if clean:
		m += 15.0
		lines.append("NO DAMAGE")
	if str(stats.get("first_hit", "")) == "player":
		m += 5.0
		lines.append("FIRST STRIKE")
	var gi := 0
	for th in [70.0, 58.0, 48.0, 40.0, 32.0, 25.0, 18.0]:
		if m >= th:
			break
		gi += 1
	res["grade"] = GRADES[7 - gi]
	res["marks"] = int(round(m * badge_mult("marks")))
	res["coins"] = coin_gain(4 + combo / 2 + (3 if clean else 0))
	res["lines"] = lines
	state["coins"] = int(state.get("coins", 0)) + int(res["coins"])
	for id in party:
		if add_marks(str(id), int(res["marks"])):
			res["level_ups"].append(str(id))
	state["last_award"] = res.duplicate(true)
	return res


## Bound as the arena's on_done for school-mode fights/pen fights (a live autoload, so it survives the school node being freed).
## ctx: {"kind": "enc"|"pen", "back": school params, "cfg", "win": {flag: v}, "reward", "toast", "key", "quest": [qid, ti]?}
func school_return(won: bool, ctx: Dictionary) -> void:
	var back: Dictionary = ctx["back"].duplicate(true)
	var msg: String = str(ctx.get("toast", ""))
	if not won:
		if str(ctx.get("kind", "enc")) == "pen":
			back["toast"] = "PEN FIGHT LOST. (THE DESK REMEMBERS.)"
			goto(SCHOOL, back)
		else:
			var cfg: Dictionary = ctx["cfg"]
			goto(DETENTION, {"retry": {"config": cfg, "on_done": Callable(self, "school_return").bind(ctx)}})
		return
	var SchoolS = load(SCHOOL)
	for k in ctx.get("win", {}):
		state["flags"][k] = ctx["win"][k]
	if str(ctx.get("key", "")) != "":
		mark_beaten(str(ctx["key"]))
	if str(ctx.get("kind", "enc")) == "enc":
		var lf: Dictionary = state.get("last_fight", {}).duplicate()
		var cfg2: Dictionary = ctx.get("cfg", {})
		lf["strength"] = clampf(float(cfg2.get("ai_level", 0.4)) + 0.1 * float(cfg2.get("team1", []).size()), 0.0, 1.5)
		back["result"] = award_fight(lf, true, state.get("party", []))
	var rw: String = str(ctx.get("reward", ""))
	if rw != "":
		msg += "  " + SchoolS.apply_give(rw)
	if flag("samosa_deal"):
		state["items"].append("samosa")
		msg += "  +1 FREE SAMOSA"
	if ctx.has("quest"):
		var qm: String = load("res://scripts/world/quests.gd").target_done(str(ctx["quest"][0]), int(ctx["quest"][1]))
		msg += "  " + qm
	back["toast"] = msg.strip_edges()
	state["last_fight"] = {}
	save_game()
	goto(SCHOOL, back)


# ---------------------------------------------------------------- save
func save_game() -> void:
	if cli.has("nosave"):
		return
	var f := FileAccess.open(save_path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(state))


func load_game() -> void:
	if not FileAccess.file_exists(save_path):
		return
	var d = JSON.parse_string(FileAccess.get_file_as_string(save_path))
	if d is Dictionary:
		for k in d:
			state[k] = d[k]
		state["step"] = int(state["step"])
		state["act"] = int(state["act"])
		if int(d.get("v", 0)) < 3:  # save from the previous campaign: restart the act it was in (old step ids no longer exist)
			state["v"] = 3
			state["step"] = load(CAMPAIGN).act_start(int(state["act"]))
			state["world"] = {}
			state["names"] = {}
			state["choices"] = {}


func has_save() -> bool:
	return FileAccess.file_exists(save_path)


func _shot() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://shots"))
	var p: String = cli.get("shotpath", "res://shots/shot.png")
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path(p))
	print("SHOT SAVED ", p)

