extends Node2D
## Comic cutscene player. Plays scenes from cutscenes.gd (SCENES) or chemistry.gd (chem_<a>_<b>_<rank>).
## params {"id": String, "on_done": Callable?}. No on_done -> Game.step_done().
## Two presentation modes, mixed freely:
##   STAGED (default): painted stage bg + full-body sprites + comic balloons (shout/thought) + captions for narrator/pa.
##   PANEL: {"panel": "<name>"} shows assets/story/<name>.png in an inked comic panel with Ken-Burns; `say` lines overlay
##          captions/balloons until the next {"bg"} or {"panel"}.
## Steps: {"bg"} {"panel"} {"say","text","mood"?} (or ["who","text","mood"?] / "narrator line") {"card":{"name","text","blank"?,"stamp"?,"marks"?,"fast"?}}
##   {"stamp"} {"title"} {"shake"} {"flash"} {"sfx"} {"music"} {"wait"} {"insult"} {"chem":[a,b,n]} {"flag"} {"fade"} {"credits"} {"tone": name}
##   V3: {"hush": s} music ducks out, frozen frame | {"notice": TITLE, "text": ..} pinned school notice | {"choice": [A,B], "loop"?, "branch"?: {A: [steps]}}
##   {"roll": NAME} the attendance register (ABSENT -> PRESENT; ASHWATTHAMA is the slow gold one) | {"insults": n} | {"party": [a,b]} (silent)
##   {"chapter": act} full-screen chapter card (2.5 s) | {"hook": "PRESENT 352. SEATS 2."} end-of-act hook card.  The PRESENT count chip (top right, Act 1+) falls/climbs here too.
##   A trailing "*" on a say line = protected beat: stripped here, ~1 s hold before the next line can be advanced (also in autoplay).
## A missing {"panel"} png falls back to the staged bg guessed from the panel name (never a blank frame).
## Debug CLI: --cut=<id> (default a0_lastbell), --autoplay, --cut=all (prints CUTSCENE ALL OK), --cutline=N.

const Art = preload("res://scripts/art/art.gd")
const Ink = preload("res://scripts/art/ink.gd")
const Stages = preload("res://scripts/art/stages.gd")
const Sprites = preload("res://scripts/art/sprites.gd")
const Looks = preload("res://scripts/art/looks.gd")
const Rig = preload("res://scripts/art/rig.gd")
const Cuts = preload("res://scripts/story/cutscenes.gd")
const Chem = preload("res://scripts/story/chemistry.gd")
const Portrait = preload("res://scripts/story/portrait.gd")
const Camp = preload("res://scripts/story/campaign.gd")
const Speakers = preload("res://scripts/story/panel_speakers.gd")

const KNOWN := ["bg", "say", "card", "stamp", "title", "shake", "flash", "sfx", "music", "wait", "insult", "insults", "chem", "flag", "fade", "credits", "panel", "tone", "hush", "notice", "choice", "roll", "party", "chapter", "hook", "showcount", "ghosts", "leave", "cast"]
const PF := [Vector2(16, 14), Vector2(626, 10), Vector2(624, 348), Vector2(14, 350)]  # slightly slanted comic panel
const ALIAS := {"bunty": "rival_bunty", "chintu": "rival_chintu", "topper": "rival_topper", "monitor": "rival_monitor"}
const ROLL_WHO := {"AARAV": "topper", "IRA": "monitor", "LUV": "rival_twin_b", "KUSH": "rival_twin_a", "VIKRAM": "senior_lead", "BALWINDER": "senior_muscle"}  ## roll call -> speaker tag becomes the real name
const PANEL_BG := {"act0_principal_waits": "principal_office", "act0_ask": "assembly_crack", "act1_vent": "canteen", "act2_twoseats": "assembly", "act3_footage": "exam_hall",
	"act4_bench": "classroom", "act5_tuesday": "gate"}
const PANEL_BG_ACT := ["classroom", "corridor", "classroom", "exam_hall", "assembly", "assembly_final"]  ## by act digit when a panel png is missing
const NOSPRITE := ["pa", "narrator", "duster_spirit"]
const MOOD_POSE := {"angry": "taunt", "shock": "hit_high", "pain": "hit_low", "sad": "crouch", "happy": "win"}
const SOUNDS := {"whistle": "PHEEEEE!", "bell": "TRRRING!", "blast": "BHADAAM!", "super": "ZZZAAP!", "stamp": "THAAP!", "coin": "CHING!", "hit": "THWACK!"}
const NIGHT := Color("14142a")

var params := {}
var id := ""
var steps: Array = []
var idx := -1
var bg := "black"
var bg_t := 0.0
var t := 0.0
var mode := ""
var spk := ""
var full := ""
var shown := 0.0
var mood := ""
var say_t := 0.0
var lay := {}
var cast: Array = []          # [{"who","t0"}]
var rigs := {}
var panel := ""
var panel_tex: Texture2D = null
var prev_tex: Texture2D = null
var panel_t := 0.0
var card := {}
var card_t := 0.0
var wait_t := 0.0
var title_t := 0.0
var title_txt := ""
var credits: Array = []
var stamps: Array = []
var words: Array = []
var shake_t := 0.0
var flash_t := 0.0
var fade_t := 0.0
var skip_hold := 0.0
var auto := false
var finished := false
var done_t := 0.0
var all_list: Array = []
var _last_blip := 0
var skip_n := 0
var bg_explicit := false      ## a {"bg"} step ran in this scene (else a missing panel guesses its stage)
var beat := false             ## current say line is a protected beat
var beat_t := 0.0
var hush_t := 0.0
var _hushed := false
var notice := {}
var notice_t := 0.0
var choice := {}
var choice_t := 0.0
var choice_cur := 0
var roll_name := ""
var roll_t := 0.0
var roll_chain := false       ## previous step was also a roll: the register stays open
var roll_big := false
var roll_fx: Array = []
var _roll_phase := 0
var _flip_pending := ""


func can_pause() -> bool:
	return false


## Resolve scene steps (SCENES first, then chemistry scenes).
static func find_scene(sid: String) -> Array:
	if Cuts.SCENES.has(sid):
		return Cuts.SCENES[sid]
	return Chem.scene(sid)


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	auto = Game.cli.has("autoplay")
	skip_n = int(Game.cli.get("cutline", 0))
	skip_to = str(Game.cli.get("cutto", ""))
	id = params.get("id", Game.cli.get("cut", "a0_lastbell"))
	if id == "all":
		all_list = Cuts.SCENES.keys()
		for k in Chem.all_ids():
			all_list.append(k)
		auto = true
		_play_next_all()
		return
	_load(id)


func _exit_tree() -> void:
	Post.tone("comedy")
	if _hushed:
		_hushed = false
		Music.refresh_volume()


func _play_next_all() -> void:
	if all_list.is_empty():
		print("CUTSCENE ALL OK")
		get_tree().quit()
		return
	var sid: String = all_list.pop_front()
	idx = -1
	_load(sid)


func _load(sid: String) -> void:
	id = sid
	steps = find_scene(sid).duplicate(true)  # a choice branch splices steps in: never touch the const data
	finished = false
	bg_explicit = false
	roll_chain = false
	beat = false
	rigs.erase("parent")
	cnt_on = false
	cnt_vis = sid != "a1_gate"
	var stp := int(Game.state.get("step", 0))
	if Game.mode == "story" and not params.has("on_done") and stp < Camp.STEPS.size() and Camp.step_key(stp) == sid and int(Game.state.get("act", 0)) >= 1:
		cnt_on = true
		cnt_to = float(Camp.count_through(stp))
		cnt_disp = float(Game.state.get("count_seen", Game.story_count()))
		cnt_tgt = cnt_disp
		cnt_rate = maxf(14.0, absf(cnt_to - cnt_disp) / 3.0)
	if steps.is_empty():
		push_error("cutscene '%s' not found" % sid)
		_end()
		return
	bg = "black"
	bg_t = 0.0
	spoken = {}
	gone = {}
	cast_x = {}
	ghosts = []
	_plan_cast()
	_seed_cast()
	stamps = []
	words = []
	panel = ""
	panel_tex = null
	prev_tex = null
	mode = ""
	idx = -1
	Post.tone("comedy")
	tone_now = "comedy"
	Game.event.emit("music", {"id": "menu"})
	_next()


func _next() -> void:
	idx += 1
	if cnt_on and not _has_roll() and idx * 2 >= steps.size() and not steps.is_empty():  # scenes with no stamp: the count moves halfway through
		cnt_tgt = cnt_to
	if cnt_on and id == "a4_end":  # the whole register is read aloud: climb over ~4 s (the hook card snaps to the final number)
		cnt_tgt = cnt_to
		cnt_rate = maxf(14.0, absf(cnt_to - cnt_disp) / 4.0)
	while true:
		if idx >= steps.size():
			_end()
			return
		if _run(_norm(steps[idx])):
			if skip_n > 0:  # debug: --cutline=N jumps to the Nth blocking step
				skip_n -= 1
				idx += 1
				continue
			if skip_to != "" and not _is_target(steps[idx]):  # debug: --cutto=key[:value], e.g. roll:ASHWATTHAMA | choice | notice
				idx += 1
				continue
			return
		idx += 1


var skip_to := ""
var chap_t := 0.0
var chap_act := 0
var hook_txt := ""
var cnt_vis := true           ## the chip appears (a1_gate: only once the rules have been read)
var cnt_on := false           ## PRESENT chip for this scene (a campaign scene from Act 1 on)
var cnt_disp := 412.0
var cnt_to := 412.0           ## where the campaign says the count ends after this scene
var cnt_tgt := 412.0          ## where it is heading right now (moves at the stamp / roll / halfway)
var cnt_rate := 40.0
var cnt_snd := 0.0
var tone_now := "comedy"


func _is_target(raw) -> bool:
	var kv := skip_to.split(":", true, 1)
	var d := _norm(raw)
	return d.has(kv[0]) and (kv.size() < 2 or str(d[kv[0]]) == kv[1])


static func _norm(s) -> Dictionary:
	var d: Dictionary
	if s is String:
		d = {"say": "narrator", "text": s}
	elif s is Array:
		d = {"say": s[0], "text": s[1], "mood": s[2] if s.size() > 2 else ""}
	else:
		return s
	var tx: String = d["text"]
	if tx.ends_with("*"):  # protected emotional beat
		d["text"] = tx.trim_suffix("*").strip_edges(false, true)
		d["beat"] = true
	return d


## Returns true when the step blocks (waiting for input/time).
func _run(s: Dictionary) -> bool:
	if s.has("bg"):
		bg = s["bg"]
		bg_explicit = true
		bg_t = 0.0
		fade_t = 0.6
		stamps = []
		words = []
		ghosts = []
		panel = ""
		panel_tex = null
		prev_tex = null
		_seed_cast()
	elif s.has("cast"):  # put people on stage without a line (or move / remove them)
		for w in s["cast"]:
			var v = s["cast"][w]
			if v is String:
				gone[w] = true
				for c in cast:
					if c["who"] == w:
						c["gone"] = true
				continue
			cast_x[w] = v if v is Array else [float(v), 0]
			gone.erase(w)
			if _look_of(w) == null:
				continue
			if not rigs.has(w):
				rigs[w] = Rig.new(_look_of(w))
			var found := false
			for c in cast:
				if c["who"] == w:
					found = true
					if c.get("gone", false):
						c["gone"] = false
						c["t0"] = t
			if not found:
				cast.append({"who": w, "t0": t, "gone": false})
	elif s.has("leave"):  # these people walk off stage; their place stays empty, nobody else moves
		for w in s["leave"]:
			gone[w] = true
		for c in cast:
			if gone.has(c["who"]):
				c["gone"] = true
	elif s.has("ghosts"):
		ghosts = Array(s["ghosts"])
	elif s.has("panel"):
		if s.has("else") and Sprites.image("res://assets/story/%s.png" % s["panel"]) == null:  # new picture not drawn yet: run the fallback step instead ({} keeps the current picture)
			return _run(_norm(s["else"]))
		prev_tex = panel_tex
		panel = s["panel"]
		panel_tex = Sprites.image("res://assets/story/%s.png" % panel)
		for j in range(idx + 1, mini(idx + 40, steps.size())):  # decode the next panel off-thread
			if steps[j] is Dictionary and steps[j].has("panel"):
				Sprites.prefetch("res://assets/story/%s.png" % steps[j]["panel"])
				break
		panel_t = 0.0
		stamps = []
		words = []
		ghosts = []
		if panel_tex == null:
			push_warning("panel '%s' missing: staying staged" % panel)
			panel = ""
		else:
			Sfx.play("select", -8.0)
	elif s.has("say"):
		if _flip_pending != "":  # "It's Balwinder." -> the tag changes from the NEXT line on
			_rename(_flip_pending, "BALWINDER")
			_flip_pending = ""
		spk = s["say"]
		full = s["text"]
		mood = s.get("mood", "")
		beat = bool(s.get("beat", false))
		beat_t = 0.0
		if spk == "senior_muscle" and full.contains("It's Balwinder"):
			_flip_pending = "senior_muscle"
		shown = 0.0
		say_t = 0.0
		_last_blip = 0
		_enter(spk)
		_layout()
		mode = "say"
		return true
	elif s.has("showcount"):
		cnt_vis = true
	elif s.has("chapter"):
		chap_act = int(s["chapter"])
		chap_t = 0.0
		stamps = []
		words = []
		mode = "chapter"
		Sfx.play("super", -6.0)
		return true
	elif s.has("hook"):
		hook_txt = str(s["hook"])
		chap_t = 0.0
		stamps = []
		words = []
		mode = "hook"
		cnt_tgt = cnt_to
		cnt_disp = cnt_to  # the hook card always shows the scene's final number
		Sfx.play("stamp")
		return true
	elif s.has("hush"):
		hush_t = float(s["hush"])
		mode = "hush"
		_duck_music(true)
		return true
	elif s.has("notice"):
		notice = {"title": str(s["notice"]), "text": str(s.get("text", ""))}
		notice_t = 0.0
		Post.tone("comedy")  # the paper is read in true colours (fear/myth tints return when it is dismissed)
		mode = "notice"
		Sfx.play("select")
		return true
	elif s.has("choice"):
		choice = {"opts": Array(s["choice"]).duplicate(), "step": s}
		choice_t = 0.0
		choice_cur = 0
		mode = "choice"
		Sfx.play("select")
		return true
	elif s.has("roll"):
		roll_name = str(s["roll"])
		if ROLL_WHO.has(roll_name):  # the speaker tag becomes the real name from here on
			_rename(ROLL_WHO[roll_name], roll_name)
		roll_big = roll_name == "ASHWATTHAMA"
		roll_t = 0.0
		_roll_phase = 0
		roll_fx = []
		mode = "roll"
		return true
	elif s.has("party"):
		Game.state["party"] = Array(s["party"]).duplicate()
	elif s.has("insults"):
		Game.state["insults"] = int(s["insults"])
	elif s.has("card"):
		card = s["card"].duplicate()
		words = []  # a leftover ZZZAAP!/TRRING! must not show through the card
		card_t = float(Game.cli.get("cardt", 0.0))  # debug: --cardt=3 starts the card late (screenshots)
		mode = "card"
		Sfx.play("select")
		return true
	elif s.has("title"):
		title_txt = s["title"]
		title_t = 0.0
		mode = "title"
		Sfx.play("super")
		return true
	elif s.has("credits"):
		credits = s["credits"]
		title_t = 0.0
		mode = "credits"
		return true
	elif s.has("wait"):
		wait_t = float(s["wait"])
		mode = "wait"
		return true
	elif s.has("stamp"):
		if not _has_roll():
			cnt_tgt = cnt_to
		stamps.append({"text": s["stamp"], "t": 0.0})
		Sfx.play("stamp")
		shake_t = 0.3
		Post.aberrate(4.0, 0.25)
	elif s.has("shake"):
		shake_t = 0.6
		Sfx.play("blast", -6.0)
		Post.aberrate(3.0, 0.3)
		_word("DHADAAM!")
	elif s.has("flash"):
		flash_t = 1.0
		Post.impact(2, Color.WHITE)
	elif s.has("sfx"):
		Sfx.play(s["sfx"])
		if SOUNDS.has(s["sfx"]) and s["sfx"] != "stamp":
			_word(SOUNDS[s["sfx"]])
	elif s.has("music"):
		Game.event.emit("music", {"id": s["music"]})
	elif s.has("tone"):
		tone_now = s["tone"]  # tone colours the picture only (_tone_wash + cast tint); the Post shader would tint captions and UI too
	elif s.has("insult"):
		Game.state["insults"] = mini(20, int(Game.state.get("insults", 0)) + 1)
		Game.event.emit("insult", {"target": s["insult"]})
	elif s.has("chem"):
		var c: Array = s["chem"]
		var cur: int = Game.chem(c[0], c[1])
		if cur < int(c[2]):
			Game.add_chem(c[0], c[1], int(c[2]) - cur)
	elif s.has("flag"):
		Game.state["flags"][s["flag"]] = true
	elif s.has("fade"):
		fade_t = float(s["fade"])
	else:
		push_error("bad cutscene step in %s: %s" % [id, s])
	return false


func _guess_bg(pn: String) -> String:
	if PANEL_BG.has(pn):
		return PANEL_BG[pn]
	var a := int(pn.substr(3, 1)) if pn.begins_with("act") and pn.length() > 3 else 0
	return PANEL_BG_ACT[clampi(a, 0, 5)]


func _rename(who: String, nm: String) -> void:
	var nms: Dictionary = Game.state.get("names", {})
	nms[who] = nm
	Game.state["names"] = nms


## Music "ducks out" (not just the -9 dB talk duck) for hush steps and the roll-call silence.
func _duck_music(on: bool) -> void:
	if on == _hushed:
		return
	_hushed = on
	for p in [Music._a, Music._lay]:
		if p != null and p.playing:
			var tw := create_tween()
			tw.tween_property(p, "volume_db", -60.0 if on else Music._target_db() - (3.0 if p == Music._lay else 0.0), 0.25 if on else 0.9)


func _word(txt: String) -> void:
	words.append({"t": 0.0, "text": txt, "pos": Vector2(randf_range(150, 490) if panel_tex == null else (randf_range(60, 120) if randf() < 0.5 else randf_range(520, 580)), randf_range(72, 108) if panel_tex == null else randf_range(40, 80)), "rot": randf_range(-0.25, 0.25)})
	if words.size() > 1:
		words.pop_front()


func _end() -> void:
	if finished:
		return
	finished = true
	mode = "end"
	if cnt_on:
		Game.state["count_seen"] = int(cnt_to)
	Post.tone("comedy")
	if not all_list.is_empty() or id == "all" or Game.cli.get("cut", "") == "all":
		_play_next_all()
		return
	if params.has("on_done"):
		params["on_done"].call()
	else:
		Game.step_done()


# ================================================================ cast / layout
func _look_of(who: String):
	if NOSPRITE.has(who):
		return null
	match who:
		"mumma":
			return {"id": "npc", "frame": "parent_b8", "tint": Color.WHITE, "scale": 1.15}
		"tycoon_mom":
			return {"id": "npc", "frame": "parent_a8", "tint": Color.WHITE, "scale": 1.15}
		"parent":
			if id == "a4_kabir":  # Kabir's father / Bunty's father have their own sprites
				return {"id": "npc", "frame": "papa_kabir", "tint": Color.WHITE, "scale": 1.15}
			if id == "a4_bunty":
				return {"id": "npc", "frame": "papa_bunty", "tint": Color.WHITE, "scale": 1.15}
			if id == "a4_topper":
				return {"id": "npc", "frame": "parent_a3", "tint": Color.WHITE, "scale": 1.15}
			if id == "a4_twins":
				return {"id": "npc", "frame": "parent_a5", "tint": Color.WHITE, "scale": 1.15}
			return Looks.npc(7, "parent")
		"munna":
			return Looks.npc(3, "kid")
	return Looks.get_look(ALIAS.get(who, who))


var slots: Array = []     # the scene's fixed stage places, worked out once from its whole cast
var spoken := {}
var ghosts: Array = []
var gone := {}
var cast_x := {}  ## {"cast": {id: x | [x, dir] | "off"}}: explicit stage places (x = fraction of the width, dir 1 faces right)


## One fixed place per person: friends on the left, everybody else on the right, at most 5 on stage (the most talkative win).
func _plan_cast() -> void:
	var order: Array = []
	var lines := {}
	var todo: Array = steps.duplicate()
	while not todo.is_empty():
		var st = todo.pop_front()
		if st is Dictionary and st.has("branch"):
			for k in st["branch"]:
				todo.append_array(st["branch"][k])
		var d: Dictionary = _norm(st) if (st is Array or st is String or (st is Dictionary and st.has("say"))) else {}
		if d.has("say"):
			var w: String = str(d["say"])
			if _look_of(w) == null:
				continue
			if not lines.has(w):
				order.append(w)
			lines[w] = int(lines.get(w, 0)) + 1
	var keep: Array = order.duplicate()
	keep.sort_custom(func(a, b): return (int(lines[a]) + (100 if a == "hero" else 0)) * 100 - order.find(a) > (int(lines[b]) + (100 if b == "hero" else 0)) * 100 - order.find(b))
	keep = keep.slice(0, 5)
	slots = []
	for w in order:  # friends first, then the rest, each in order of first appearance
		if keep.has(w) and _side(w) == 0:
			slots.append(w)
	for w in order:
		if keep.has(w) and _side(w) == 1:
			slots.append(w)


func _seed_cast() -> void:
	cast = []
	for w in slots:
		if not rigs.has(w):
			rigs[w] = Rig.new(_look_of(w))
		cast.append({"who": w, "t0": -1000.0, "gone": gone.has(w) or (w == "ashwatthama" and not spoken.has(w))})  # the god arrives on his first line
	for w in cast_x:
		if not slots.has(w) and _look_of(w) != null and not gone.has(w):
			if not rigs.has(w):
				rigs[w] = Rig.new(_look_of(w))
			cast.append({"who": w, "t0": -1000.0, "gone": false})


func _enter(who: String) -> void:
	if _look_of(who) == null:
		return
	spoken[who] = true
	for c in cast:
		if c["who"] == who:
			if c.get("gone", false) and not gone.has(who):
				c["gone"] = false
				c["t0"] = t
			return
	if not rigs.has(who):
		rigs[who] = Rig.new(_look_of(who))
	cast.append({"who": who, "t0": t})
	while cast.size() > 5:
		for i in cast.size():
			if cast[i]["who"] != who:
				cast.remove_at(i)
				break


func _side(who: String) -> int:
	return 0 if (Game.CHARS.has(who) or who == "circuit") else 1


func _layout() -> void:
	var narr := spk == "narrator" or spk == "pa"
	var letters := 0
	var upper := 0
	for ch in full:
		if ch.to_upper() != ch.to_lower():
			letters += 1
			if ch == ch.to_upper():
				upper += 1
	var shout := (letters >= 5 and upper >= letters * 0.75 and not narr) or (full.ends_with("!") and mood in ["angry", "shock"] and not narr)
	var kind := "shout" if shout else "speech"
	if spk == "duster_spirit":
		kind = "thought"
	var fs := 12
	var maxw := 360.0 if narr else (250.0 if kind == "shout" else 280.0)
	var lines := _wrap(full, maxw, fs)
	var f := Ink.font("body")
	var tw := 0.0
	for l in lines:
		tw = maxf(tw, f.get_string_size(l, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x)
	lay = {"lines": lines, "tw": tw, "th": lines.size() * 15.0, "kind": kind, "fs": fs, "narr": narr}


func _wrap(text: String, w: float, fs: int) -> Array:
	var f := Ink.font("body")
	var lines := []
	var cur := ""
	for word in text.split(" "):
		var tl: String = word if cur == "" else cur + " " + word
		if cur != "" and f.get_string_size(tl, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > w:
			lines.append(cur)
			cur = word
		else:
			cur = tl
	lines.append(cur)
	return lines


# ================================================================ update
func _can_adv() -> bool:
	return not beat or beat_t >= 1.0


func _process(d: float) -> void:
	if Input.is_action_pressed("cancel") and not auto:
		skip_hold += d
		if skip_hold > 0.8:
			skip_hold = -99.0
			_end()
			return
	else:
		skip_hold = 0.0
	var press: bool = Input.is_action_just_pressed("confirm")
	if mode == "hush":  # nothing on screen moves: no clocks, no rig ticks
		hush_t -= d * (30.0 if auto else 1.0)
		fade_t = maxf(0.0, fade_t - d)  # transient overlays may finish; the world itself stays frozen
		flash_t = maxf(0.0, flash_t - d * 2.0)
		if hush_t <= 0.0:
			_duck_music(false)
			_next()
		queue_redraw()
		return
	_count_tick(d)
	t += d
	bg_t += d
	panel_t += d
	say_t += d
	shake_t = maxf(0.0, shake_t - d)
	flash_t = maxf(0.0, flash_t - d * 2.0)
	fade_t = maxf(0.0, fade_t - d)
	for st in stamps:
		st["t"] += d
	for w in words:
		w["t"] += d
	while not words.is_empty() and words[0]["t"] > 1.1:
		words.pop_front()
	for r in rigs.values():
		r.tick(d)
	match mode:
		"say":
			var spd := 2000.0 if auto else 48.0
			var was := int(shown)
			shown = minf(float(full.length()), shown + d * spd)
			if int(shown) != was and int(shown) % 2 == 0 and spk != "narrator" and not auto:
				var ch := full.substr(maxi(0, int(shown) - 1), 1)
				if ch != " ":
					Sfx.play("talk", -5.0, 0.7 + float(hash(spk) % 8) * 0.08)
			var complete := int(shown) >= full.length()
			if complete:
				beat_t += d
			if press:
				if complete:
					if _can_adv():
						_next()
				else:
					shown = full.length()
			elif auto and complete and _can_adv():
				done_t += d
				if done_t > 0.01:
					done_t = 0.0
					_next()
		"card":
			card_t += d * (12.0 if auto else (1.5 if card.get("fast", false) else 1.0))
			if card_t > 2.4 and not card.get("_stamped", false):
				card["_stamped"] = true
				if str(card.get("stamp", "CURSED")) != "":
					Sfx.play("stamp")
					shake_t = 0.25
					Post.aberrate(4.0, 0.25)
			if press:
				if card_t < 3.0:
					card_t = 3.0
				else:
					card.erase("_stamped")
					_next()
			elif auto and card_t > 3.2:
				card.erase("_stamped")
				_next()
		"title":
			title_t += d * (12.0 if auto else 1.0)
			if (press and title_t > 1.0) or title_t > 5.0:
				_next()
		"credits":
			title_t += d * (40.0 if auto else 1.0)
			if title_t > credits.size() * 1.4 + 6.0 or (press and title_t > 3.0):
				_next()
		"wait":
			wait_t -= d * (30.0 if auto else 1.0)
			if wait_t <= 0.0:
				_next()
		"chapter", "hook":
			chap_t += d * (12.0 if auto else 1.0)
			if (press and chap_t > 0.7) or chap_t > (2.5 if mode == "chapter" else 3.2):
				_next()
		"notice":
			notice_t += d * (12.0 if auto else 1.0)
			if notice_t > 0.95 and not notice.get("_stamped", false):
				notice["_stamped"] = true
				Sfx.play("stamp")
				shake_t = 0.25
				Post.aberrate(3.0, 0.2)
			if (press and notice_t > 1.2) or (auto and notice_t > 1.6):
				Sfx.play("select")
				_next()
		"choice":
			choice_t += d * (12.0 if auto else 1.0)
			var opts: Array = choice["opts"]
			if Input.is_action_just_pressed("left") or Input.is_action_just_pressed("up"):
				choice_cur = (choice_cur + opts.size() - 1) % opts.size()
				Sfx.play("select")
			if Input.is_action_just_pressed("right") or Input.is_action_just_pressed("down"):
				choice_cur = (choice_cur + 1) % opts.size()
				Sfx.play("select")
			if (press and choice_t > 0.5) or (auto and choice_t > 0.8):
				_pick(opts[choice_cur if not auto else 0])
		"roll":
			_roll_tick(d * (12.0 if auto else 1.0), press)
	queue_redraw()


## A choice was made: remember it, splice its branch (and, with "loop", the remaining options again) after this step.
func _has_roll() -> bool:
	for st in steps:
		if st is Dictionary and st.has("roll"):
			return true
	return false


func _count_tick(d: float) -> void:
	if not cnt_on or is_equal_approx(cnt_disp, cnt_tgt):
		return
	cnt_disp = move_toward(cnt_disp, cnt_tgt, cnt_rate * d * (30.0 if auto else 1.0))
	cnt_snd -= d
	if cnt_snd <= 0.0 and not auto:
		cnt_snd = 0.07
		Sfx.play("talk", -10.0, 1.7)


func _pick(opt: String) -> void:
	var st: Dictionary = choice["step"]
	var ch: Dictionary = Game.state.get("choices", {})
	ch[id] = opt
	if opt == "END HIM":
		ch["end_him_tried"] = true
	Game.state["choices"] = ch
	Sfx.play("super", -4.0)
	var ins: Array = []
	var br: Dictionary = st.get("branch", {})
	if br.has(opt):
		ins = Array(br[opt]).duplicate(true)
		if st.get("loop", false):
			var rest: Array = Array(st["choice"]).filter(func(o): return o != opt)
			if not rest.is_empty():
				var again: Dictionary = st.duplicate(true)
				again["choice"] = rest
				ins.append(again)
	for i in ins.size():
		steps.insert(idx + 1 + i, ins[i])
	choice = {}
	_next()


# ================================================================ drawing
func _draw() -> void:
	var off := Vector2.ZERO
	if shake_t > 0.0:
		off = Vector2(randf_range(-4, 4), randf_range(-4, 4)).round() * minf(1.0, shake_t * 3.0)
	draw_set_transform(off)
	if panel_tex != null:
		_draw_panel()
	else:
		_draw_bg()
	if mode in ["say", "hush", "notice", "wait"]:
		_tone_wash()
	match mode:
		"say":
			_draw_say()
		"hush":
			if panel_tex == null:
				_draw_cast()
		"card":
			_draw_card()
		"title":
			_draw_title()
		"credits":
			_draw_credits()
		"notice":
			if panel_tex == null:
				_draw_cast()
			_draw_notice()
		"choice":
			_draw_choice()
		"roll":
			_draw_roll()
		"chapter":
			_draw_chapter()
		"hook":
			_draw_hook()
	if cnt_on and cnt_vis and mode in ["say", "hush", "notice", "wait", "roll"]:
		_draw_count_chip(Vector2(536, 8))
	for st in stamps:
		var k: float = clampf(st["t"] / 0.35, 0.0, 1.0)
		Ink.stamp(self, Vector2(320, 150), st["text"], k, Art.RED, 34)
	for w in words:
		var k: float = clampf(w["t"] / 0.25, 0.0, 1.0)
		var sc := 1.0 + 0.3 * sin(k * PI)
		var a := 1.0 - clampf((w["t"] - 0.85) / 0.25, 0.0, 1.0)
		Ink.letter(self, w["pos"], w["text"], 40.0, Color(1, 0.85, 0.2, a), {"skew": 0.2, "rot": w["rot"], "outline": 4.0, "outline_col": Color(Ink.INK, a),
			"shadow": Vector2(3, 3), "shadow_col": Color(Art.RED, a), "align": 1, "scale": sc * k})
	draw_set_transform(Vector2.ZERO)
	if fade_t > 0.0:
		draw_rect(Rect2(0, 0, 640, 360), Color(0, 0, 0, fade_t / 0.6))
	if flash_t > 0.0:
		draw_rect(Rect2(0, 0, 640, 360), Color(1, 1, 1, flash_t))
	if skip_hold > 0.1:
		draw_rect(Rect2(480, 344, 160 * clampf(skip_hold / 0.8, 0, 1), 4), Art.GOLD)
	if not auto:
		draw_rect(Rect2(522, 349, 118, 11), Color(0, 0, 0, 0.55))
		Ink.letter(self, Vector2(634, 357.5), "J next   hold K skip", 8, Color(1, 1, 1, 0.7), {"kind": "label", "align": 2})


# ---------------------------------------------------------------- panel mode
func _uv(p: Vector2, tex: Texture2D, kk: float) -> Vector2:
	var prog := clampf(kk / 14.0, 0.0, 1.0)
	var z := 1.0 + 0.10 * prog
	var w := 1.0 / z
	var dir := 1.0 if (panel.hash() % 2 == 0) else -1.0
	var ox := (1.0 - w) * (0.5 + 0.45 * dir * prog)
	var oy := (1.0 - w) * 0.45
	var u := (p.x - 16.0) / 608.0
	var v := (p.y - 12.0) / 338.0
	return Vector2(ox + u * w, oy + v * w)


## The screen point of a picture fraction (fx, fy), following the slow pan/zoom of _uv.
func _panel_pt(fx: float, fy: float) -> Vector2:
	var prog := clampf(panel_t / 14.0, 0.0, 1.0)
	var w := 1.0 / (1.0 + 0.10 * prog)
	var dir := 1.0 if (panel.hash() % 2 == 0) else -1.0
	var ox := (1.0 - w) * (0.5 + 0.45 * dir * prog)
	var oy := (1.0 - w) * 0.45
	return Vector2(16.0 + 608.0 * (fx - ox) / w, 12.0 + 338.0 * (fy - oy) / w)


func _tex_poly(tex: Texture2D, poly: PackedVector2Array, kk: float) -> void:
	if poly.size() < 3:
		return
	var uvs := PackedVector2Array()
	var cols := PackedColorArray()
	for p in poly:
		uvs.append(_uv(p, tex, kk))
		cols.append(Color.WHITE)
	draw_polygon(poly, cols, uvs, tex)


func _draw_panel() -> void:
	draw_rect(Rect2(0, 0, 640, 360), Color("16121c"))
	Ink.halftone(self, Rect2(0, 0, 640, 360), Color("2a2238"), 8.0, 0.35)
	var quad := PackedVector2Array(PF)
	Ink.panel(self, quad, Ink.INK, 4.0, 4.0, Ink.PAPER)
	if prev_tex != null and panel_t < 0.5:
		_tex_poly(prev_tex, quad, 14.0)
	var k := clampf(panel_t / 0.45, 0.0, 1.0)
	if k < 1.0:
		var e := 1.0 - pow(1.0 - k, 3.0)
		var px := lerpf(-80.0, 720.0, e)
		var wipe := PackedVector2Array([Vector2(-100, -10), Vector2(px, -10), Vector2(px - 70, 370), Vector2(-100, 370)])
		for p in Geometry2D.intersect_polygons(quad, wipe):
			_tex_poly(panel_tex, p, panel_t)
		Ink.stroke(self, [Vector2(px, -10), Vector2(px - 70, 370)], 5.0, 5.0, Ink.PAPER)
	else:
		_tex_poly(panel_tex, quad, panel_t)
	if mode == "say":
		Ink.gradient_rect(self, Rect2(16, 230, 608, 118), Color(0, 0, 0, 0), Color(0, 0, 0, 0.5))


# ---------------------------------------------------------------- staged mode
func _draw_bg() -> void:
	var parts := bg.split(":")
	var tex: Texture2D = null
	match parts[0]:
		"black":
			draw_rect(Rect2(0, 0, 640, 360), Color.BLACK)
			return
		"night_home":
			_bg_night(Game.COLORS.get(parts[1], Art.GOLD) if parts.size() > 1 else Art.GOLD)
			return
		"pencil":
			_bg_pencil()
			return
		"card_closeup":
			_bg_desk()
			return
		"assembly_crack":
			tex = Sprites.image("res://assets/stages/assembly.png")
		"school_empty":
			tex = Sprites.image("res://assets/stages/gate.png")
		_:
			tex = Sprites.image("res://assets/stages/%s.png" % parts[0])
	if tex == null:
		Stages.draw(self, parts[0], bg_t)
	else:
		var z := 1.0 + minf(bg_t, 20.0) * 0.0015
		var sz := Vector2(640, 360) * z
		draw_texture_rect(tex, Rect2((Vector2(640, 360) - sz) * 0.5, sz), false)
	if parts[0] == "assembly_crack":
		var g := 0.5 + 0.5 * sin(t * 2.0)
		Ink.gradient_rect(self, Rect2(0, 200, 640, 160), Color(0.1, 0.8, 0.7, 0.0), Color(0.1, 0.8, 0.7, 0.25 + 0.15 * g))
	elif parts[0] == "school_empty":
		draw_rect(Rect2(0, 0, 640, 360), Color(0.05, 0.06, 0.22, 0.55))
	# soft floor shade so sprites sit on the ground
	Ink.gradient_rect(self, Rect2(0, 270, 640, 90), Color(0, 0, 0, 0), Color(0, 0, 0, 0.28))


func _bg_night(lamp: Color) -> void:
	Ink.gradient_rect(self, Rect2(0, 0, 640, 270), Color("0c0c24"), Color("232048"))
	draw_rect(Rect2(0, 270, 640, 90), Color("1a1226"))
	Ink.poly(self, [Vector2(50, 40), Vector2(190, 40), Vector2(190, 180), Vector2(50, 180)], Color("0a0a22"), 3.0)
	Ink.dot(self, Vector2(150, 90), 22, Color("f0f0d0"))
	Ink.dot(self, Vector2(158, 84), 20, Color("0a0a22"))
	for i in 9:
		var p := Vector2(62 + (i * 37) % 120, 54 + (i * 53) % 110)
		Ink.dot(self, p, 1.4, Color(1, 1, 1, 0.5 + 0.5 * sin(t * 2.0 + i)))
	Ink.stroke(self, [Vector2(120, 40), Vector2(120, 180)], 3.0, 3.0)
	Ink.poly(self, [Vector2(430, 50), Vector2(520, 50), Vector2(520, 140), Vector2(430, 140)], Color("3a2a4a"), 2.5)
	Ink.letter(self, Vector2(475, 92), "ONLY 1", 14, Color("aaaaaa"), {"align": 1, "kind": "label"})
	Ink.letter(self, Vector2(475, 110), "YEAR LEFT", 12, Color("aaaaaa"), {"align": 1, "kind": "label"})
	Ink.poly(self, [Vector2(300, 220), Vector2(600, 220), Vector2(600, 236), Vector2(300, 236)], Color("5a3a22"), 3.0)
	Ink.stroke(self, [Vector2(520, 220), Vector2(490, 165)], 4.0, 3.0)
	for r in 6:
		Ink.dot(self, Vector2(488, 168), 110 - r * 16, Color(lamp, 0.05))
	Ink.dot(self, Vector2(488, 168), 8, lamp.lightened(0.5))
	var g := 0.5 + 0.5 * sin(t * 3.0)
	Ink.poly(self, [Vector2(350, 198), Vector2(398, 198), Vector2(398, 220), Vector2(350, 220)], Art.CREAM, 2.5)
	draw_rect(Rect2(344, 192, 60, 32), Color(1, 0.8, 0.3, 0.12 + 0.12 * g))
	Ink.halftone_grad(self, Rect2(0, 0, 640, 360), Color(0, 0, 0, 0.5), 7.0, 0.0, 0.6, true)


func _bg_desk() -> void:
	draw_rect(Rect2(0, 0, 640, 360), Color("5a3a22"))
	for i in 12:
		Ink.stroke(self, [Vector2(0, i * 32 + 6), Vector2(640, i * 32 + 12)], 2.0, 2.0, Color(0, 0, 0, 0.2))
	for r in 6:
		Ink.dot(self, Vector2(320, 180), 380 - r * 55, Color(1, 0.85, 0.5, 0.025))


func _bg_pencil() -> void:
	Ink.gradient_rect(self, Rect2(0, 0, 640, 360), Color("0a0612"), Color("1c1030"))
	var n := mini(7, int(bg_t / 0.9))
	for i in 7:
		var x := 40.0 + i * 85.0
		var col: Color = Game.COLORS[Game.CHARS[i]]
		if i < n:
			draw_rect(Rect2(x - 3, 140, 66, 94).grow(5), Color(col, 0.25))
			Ink.poly(self, [Vector2(x, 140), Vector2(x + 60, 140), Vector2(x + 60, 228), Vector2(x, 228)], Art.CREAM, 2.5)
			draw_rect(Rect2(x + 6, 150, 48, 10), col)
			for l in 4:
				draw_rect(Rect2(x + 6, 172 + l * 10, 48, 2), Color("8a7a60"))
		elif i == n:
			var k := fmod(bg_t, 0.9) / 0.9
			Ink.stroke(self, [Vector2(x, 140), Vector2(x + 60 * k, 140), Vector2(x + 60, 140 + 88 * k)], 3.0, 3.0, col)
			_pencil(Vector2(x + 60 * k, 140 + 88 * k))
	if n >= 7:
		_pencil(Vector2(320, 300 + sin(t * 3.0) * 4.0))


func _pencil(tip: Vector2) -> void:
	var d := Vector2(1, -2.2).normalized()
	var base := tip + d * 90.0
	Ink.stroke(self, [tip, base], 11.0, 11.0)
	Ink.stroke(self, [tip + d * 12.0, base], 8.0, 8.0, Color("ffd24a"))
	Ink.stroke(self, [tip, tip + d * 12.0], 8.0, 4.0, Color("e8d0a0"))
	Ink.stroke(self, [base - d * 8, base], 8.0, 8.0, Color("e06060"))


func _talking() -> bool:
	return mode == "say" or mode == "hush"


func _draw_cast() -> void:
	for gi in ghosts.size():  # faded people at the back of the room (a2_desks: the twins who were both marked absent)
		var gw := str(ghosts[gi])
		if not rigs.has("ghost:" + gw):
			rigs["ghost:" + gw] = Rig.new(Looks.get_look(gw))
		var gr: Rig = rigs["ghost:" + gw]
		gr.pose("stand", t)
		gr.draw(self, Vector2(290.0 + gi * 100.0, 270.0), 1 if gi == 0 else -1, 2.4, {"tint": Color(0.85, 0.9, 1.0, 1.0), "alpha": 0.55 + 0.15 * sin(t * 2.0 + gi)})
	var sides := [[], []]
	for c in cast:
		sides[_side(c["who"])].append(c)
	for s in 2:
		for i in sides[s].size():
			var c: Dictionary = sides[s][i]
			var who: String = c["who"]
			var is_sp: bool = _talking() and who == spk
			if is_sp or c.get("gone", false):
				continue
			_draw_one(c, i, s, false)
	for s in 2:
		for i in sides[s].size():
			var c: Dictionary = sides[s][i]
			if _talking() and c["who"] == spk and not c.get("gone", false):
				_draw_one(c, i, s, true)


var _mouth := Vector2(320, 120)
var _top := Vector2(320, 140)
const TONE_WASH := {"fear": Color(0.42, 0.03, 0.03, 0.34), "myth": Color(0.18, 0.14, 0.42, 0.2), "flashback": Color(0.5, 0.36, 0.16, 0.3)}
const TONE_CAST := {"fear": Color(1.0, 0.62, 0.62), "myth": Color(0.86, 0.84, 1.0), "flashback": Color(1.0, 0.9, 0.74)}


func _tone_wash() -> void:
	if TONE_WASH.has(tone_now):
		draw_rect(Rect2(-8, -8, 656, 376), TONE_WASH[tone_now])


## true when the step after this scene is a fight: friends keep their fists up
func _fighty() -> bool:
	for i in Camp.STEPS.size() - 1:
		if str(Camp.STEPS[i].get("id", "")) == id:
			return str(Camp.STEPS[i + 1].get("type", "")) == "fight"
	return false


func _draw_one(c: Dictionary, i: int, s: int, front: bool) -> void:
	var who: String = c["who"]
	var rig: Rig = rigs[who]
	var x := 85.0 + i * 108.0 if s == 0 else 555.0 - i * 108.0
	var sc := 3.3
	if who == "ashwatthama":
		sc = 4.0
		x = 250.0 if s == 0 else 470.0
	var dirv := 1 if s == 0 else -1
	var placed := cast_x.has(who)
	if placed:
		var cx: Array = cast_x[who]
		x = float(cx[0]) * 640.0
		dirv = int(cx[1]) if int(cx[1]) != 0 else (1 if x < 320.0 else -1)
	var enter := clampf((t - c["t0"]) / 0.3, 0.0, 1.0)
	x += (1.0 - enter) * (-70.0 if x < 320.0 else 70.0)
	var bob := 0.0
	var pose := "idle" if (_fighty() or not Game.CHARS.has(who)) else "stand"
	if front:
		if not placed:
			x += 26.0 if s == 0 else -26.0
		sc *= 1.07
		pose = MOOD_POSE.get(mood, "talk" if pose == "idle" else "stand_talk")
		if int(shown) < full.length() and mode == "say":
			bob = -absf(sin(t * 11.0)) * 2.5
	var tint: Color = (Color.WHITE if (front or not _talking()) else Color(0.62, 0.62, 0.72)) * TONE_CAST.get(tone_now, Color.WHITE)
	if not front and not spoken.has(who):
		tint = tint * Color(0.72, 0.72, 0.8)  # standing in their place already, not yet spoken
	rig.pose(pose, say_t if front else t)
	var o := rig.draw(self, Vector2(x, 334.0 + bob), dirv, sc, {"tint": Color(tint, enter), "alpha": enter})
	if front or (spk == "duster_spirit" and who == "duster"):
		_mouth = o.get("mouth", Vector2(x, 160))
		_top = o.get("top", Vector2(x, 140))


func _accent(who: String) -> Color:
	return Portrait.color_of(who)


func _draw_say() -> void:
	if panel_tex == null:
		_draw_cast()
	var narr: bool = lay["narr"]
	var lines: Array = lay["lines"]
	var fs: int = lay["fs"]
	var kind: String = lay["kind"]
	var tw: float = lay["tw"]
	var th: float = lay["th"]
	var budget := int(shown)
	var f := Ink.font("body")
	var done := budget >= full.length()
	var in_panel := panel_tex != null
	if narr:
		var pa := spk == "pa"
		var r := Rect2(24, 24, tw + 30, th + 20)
		if in_panel:  # captions sit at the bottom so they never cover a face
			r = Rect2(24, 330.0 - (th + 20.0), tw + 30, th + 20)
		var fill := Color("ffd95a") if not pa else Color("cfe4f0")
		Ink.poly(self, Ink._rrect_pts(r, 3.0, 1), fill, 2.5)
		Ink.halftone(self, Rect2(r.end.x - 40, r.end.y - 18, 40, 18), Color(0.8, 0.55, 0.1, 0.5) if not pa else Color(0.4, 0.6, 0.8, 0.5), 4.0, 0.4)
		if pa:
			_tag(Vector2(r.position.x + 8, r.position.y - 8), "P.A. SYSTEM", Color("c0c0c0"))
			Ink.poly(self, [Vector2(r.end.x - 4, r.position.y + 6), Vector2(r.end.x + 20, r.position.y - 6), Vector2(r.end.x + 20, r.position.y + 26), Vector2(r.end.x - 4, r.position.y + 14)], Color("e0e0e8"), 2.0)
		_text(lines, r.position + Vector2(15, 15), budget, fs, Ink.INK, f)
		if done and _can_adv() and int(t * 3) % 2 == 0:
			draw_rect(Rect2(r.end.x - 12, r.end.y - 10, 6, 5), Ink.INK)
		return
	var pad := Vector2(15, 11)
	var size := Vector2(tw + pad.x * 2, th + pad.y * 2)
	if kind == "shout":
		size += Vector2(36, 18)
	elif kind == "thought":
		size = size * 1.18 + Vector2(10, 4)
	var fill := Color.WHITE if kind != "shout" else Color("fff3b0")
	var rect: Rect2
	var tail: Vector2
	var s := _side(spk)
	if in_panel:
		var bx := 34.0 if s == 0 else 606.0 - size.x
		rect = Rect2(bx, 336.0 - size.y - 26.0, size.x, size.y)
		tail = Vector2(rect.get_center().x + (-30.0 if s == 0 else 30.0), 346.0)
		var pe = Speakers.POS.get(panel, {}).get(spk, null)  # where this speaker is in the picture (panel_speakers.gd)
		if pe is String:  # not in the picture: tag only, no tail, at the bottom edge on their side
			tail = Vector2.INF
		elif pe is Array:
			var m := _panel_pt(float(pe[0]), float(pe[1])) + Vector2(0, 28)  # the table points are read off by eye and run a little high
			if m.y + 30.0 + size.y <= 330.0:  # below the chin: covers the body, never the face
				rect = Rect2(clampf(m.x - size.x * 0.5, 24.0, 616.0 - size.x), m.y + 30.0, size.x, size.y)
				tail = m + Vector2(0, 6)
			else:  # beside the head, on the roomier side
				var right := m.x + 34.0 + size.x <= 620.0 and (m.x < 320.0 or m.x - 34.0 - size.x < 20.0)
				var bxx := m.x + 34.0 if right else m.x - 34.0 - size.x
				rect = Rect2(bxx, clampf(m.y - size.y * 0.5, 24.0, 330.0 - size.y), size.x, size.y)
				tail = m + Vector2(8.0 if right else -8.0, 0)
	else:
		var m := Vector2(_top.x, maxf(_top.y, 60.0))  # balloon floats 24 px above the hair, the tail ends above the head
		var cx := clampf(m.x, size.x * 0.5 + 12.0, 628.0 - size.x * 0.5)
		rect = Rect2(cx - size.x * 0.5, clampf(m.y - 24.0 - size.y, 14.0, 170.0), size.x, size.y)
		tail = Vector2(m.x, minf(m.y - 6.0, rect.end.y + 22.0))
		if tail.y < rect.end.y + 6.0:
			tail.y = rect.end.y + 12.0
		if spk == "duster_spirit" and not _has_cast("duster"):
			tail = Vector2.INF
	if spk == "ashwatthama" and not in_panel:  # the god is big: the balloon sits beside his head, not over it
		var side := 1.0 if _side(spk) == 1 else -1.0
		rect.position = Vector2(_mouth.x - side * (70.0 + (size.x * 0.5 if side < 0 else 0.0)) - (size.x if side > 0 else 0.0) + (0.0 if side > 0 else 0.0), 60.0)
		tail = Vector2(_mouth.x - side * 40.0, maxf(_mouth.y, 90.0))
	rect.position.x = clampf(rect.position.x, 20.0, 620.0 - size.x)  # always fully inside the frame (balloon + its name tag)
	rect.position.y = clampf(rect.position.y, 24.0, 330.0 - size.y)
	if not is_inf(tail.x):
		tail.x = clampf(tail.x, 24.0, 616.0)
	Ink.balloon(self, rect, tail, fill, kind, 2.0)
	var tp := rect.position + (size - Vector2(tw, th)) * 0.5
	_text(lines, tp, budget, fs, Ink.INK, f, kind == "shout")
	if _look_of(spk) != null or spk == "duster_spirit":
		_tag(rect.position + Vector2(10, -6), Portrait.name_of(spk), _accent(spk))
	if done and _can_adv() and int(t * 3) % 2 == 0:
		draw_rect(Rect2(rect.end.x - 20, rect.end.y - 14, 6, 5), Color(Ink.INK, 0.8))


func _has_cast(who: String) -> bool:
	for c in cast:
		if c["who"] == who:
			return true
	return false


func _text(lines: Array, p: Vector2, budget: int, fs: int, col: Color, f: Font, bold := false) -> void:
	var left := budget
	for i in lines.size():
		var l: String = lines[i]
		var n := mini(left, l.length() + 1)
		if n <= 0:
			break
		var seg := l.substr(0, n)
		var pos := p + Vector2(0, i * 15.0 + 11.0)
		if bold:
			draw_string(f, pos + Vector2(0.6, 0), seg, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
		draw_string(f, pos, seg, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
		left -= l.length() + 1


func _tag(p: Vector2, text: String, col: Color) -> void:
	var w := Ink.text_w(text, 13.0, "display") + 16.0
	Ink.poly(self, [p + Vector2(5, 0), p + Vector2(w + 5, 0), p + Vector2(w, 16), p + Vector2(0, 16)], col, 2.0)
	var lum := col.get_luminance()
	Ink.letter(self, p + Vector2(w * 0.5 + 2, 13), text, 13.0, Color.WHITE if lum < 0.6 else Ink.INK, {"align": 1, "outline": 1.5 if lum < 0.6 else 0.0, "skew": 0.1})


# ---------------------------------------------------------------- PRESENT count chip, chapter and hook cards (STORY_V3 6.1 / 6.4)
func _draw_count_chip(p: Vector2) -> void:
	var n := int(round(cnt_disp))
	var moving := not is_equal_approx(cnt_disp, cnt_tgt)
	var jit := Vector2(sin(t * 60.0), cos(t * 47.0)) if moving else Vector2.ZERO
	var r := Rect2(p + jit, Vector2(96, 30))
	Ink.poly(self, [r.position + Vector2(0, 1), Vector2(r.end.x, r.position.y), r.end - Vector2(1, 0), Vector2(r.position.x, r.end.y)], Color("f1e7c6"), 2.0)
	draw_rect(Rect2(r.position, Vector2(r.size.x, 9)), Art.RED)
	Ink.letter(self, r.position + Vector2(6, 7.5), "PRESENT", 8, Art.CREAM, {"kind": "label"})
	var col := Color("1c2a6a") if not moving else (Art.RED if cnt_tgt < cnt_disp else Color("2fa84a"))
	Ink.letter(self, r.position + Vector2(r.size.x - 6, 27), "%d" % n, 17, col, {"align": 2, "skew": 0.15})


func _draw_chapter() -> void:
	var c: Array = Camp.CHAPTERS[clampi(chap_act, 0, 5)]
	draw_rect(Rect2(0, 0, 640, 360), Color("0e0a18"))
	Ink.halftone(self, Rect2(0, 0, 640, 360), Color("2a2238"), 8.0, 0.5)
	var k := clampf(chap_t / 0.45, 0.0, 1.0)
	var e := 1.0 - pow(1.0 - k, 3.0)
	Ink.burst(self, Vector2(320, 170), 90.0 * e, 190.0 * e, 22, Color(Art.RED, 0.55), 0.0, chap_t * 0.08, 0.25, chap_act + 3)
	Ink.speed_lines(self, Vector2(320, 170), 120.0, 400.0, 26, Color(1, 0.85, 0.3, 0.16), chap_act + 1, 3.0)
	Ink.letter(self, Vector2(320, 92), "ACT %d" % chap_act, 18, Art.CREAM, {"kind": "label", "align": 1, "outline": 2.0})
	Ink.letter(self, Vector2(320, 176), c[0], 64 if c[0].length() < 12 else 46, Art.GOLD, {"align": 1, "skew": 0.2, "outline": 6.0, "shadow": Vector2(5, 5), "shadow_col": Art.RED, "scale": 1.0 + (1.0 - e) * 1.1, "rot": -0.04})
	var qa := clampf((chap_t - 0.9) / 0.5, 0.0, 1.0)
	Ink.letter(self, Vector2(320, 228), c[1], 17, Color(1, 1, 1, qa), {"kind": "body", "align": 1, "skew": 0.12, "outline": 2.0})
	if not auto:
		Ink.letter(self, Vector2(632, 354), "J skip", 9, Color(1, 1, 1, 0.45), {"kind": "label", "align": 2})


func _draw_hook() -> void:
	draw_rect(Rect2(0, 0, 640, 360), Color("0a0710"))
	Ink.halftone(self, Rect2(0, 0, 640, 360), Color("1e1830"), 8.0, 0.5)
	var parts: PackedStringArray = hook_txt.split(". ", false)
	var y := 196.0 - (parts.size() - 1) * 26.0
	for i in parts.size():
		var ln: String = parts[i]
		if not ln.ends_with("."):
			ln += "."
		var a := clampf((chap_t - 0.25 - i * 0.55) / 0.3, 0.0, 1.0)
		var big := i == 0
		var col := Art.GOLD if big else Art.RED
		if ln.begins_with("PRESENT") and cnt_on:  # the count itself, live
			ln = "PRESENT %d." % int(round(cnt_disp))
		Ink.letter(self, Vector2(320, y + i * 52.0), ln, 52 if big else 38, Color(col, a), {"align": 1, "skew": 0.2, "outline": 5.0, "outline_col": Color(Ink.INK, a), "shadow": Vector2(4, 4), "shadow_col": Color(0, 0, 0, a), "scale": 1.0 + (1.0 - a) * 0.4})
	if not auto:
		Ink.letter(self, Vector2(632, 354), "J skip", 9, Color(1, 1, 1, 0.45), {"kind": "label", "align": 2})


# ---------------------------------------------------------------- school notice (pinned paper)
func _draw_notice() -> void:
	draw_rect(Rect2(0, 0, 640, 360), Color(0.03, 0.02, 0.07, 0.62))
	Ink.halftone_grad(self, Rect2(0, 0, 640, 360), Color(0, 0, 0, 0.6), 7.0, 0.0, 0.7, false)
	var k := clampf(notice_t / 0.38, 0.0, 1.0)
	var drop := pow(1.0 - k, 2.0)
	var w := 392.0
	var title: String = notice["title"]
	var body: String = notice["text"]
	var tl := _wrap_f(title, w - 48.0, 21, "display")
	var bl := _wrap_f(body, w - 48.0, 14, "body")
	var h := 62.0 + tl.size() * 24.0 + 14.0 + bl.size() * 18.0 + 40.0
	var c := Vector2(320.0, 184.0 + (tl.size() - 1) * -4.0)
	var rot := -0.028 + drop * 0.16
	var xf := Transform2D(rot, c + Vector2(0, -drop * 300.0))
	var x0 := -w * 0.5
	var y0 := -h * 0.5
	draw_set_transform_matrix(xf)
	# shadow + paper + torn lower edge
	var pts := PackedVector2Array([Vector2(x0, y0 + 2), Vector2(x0 + w * 0.5, y0 - 1), Vector2(x0 + w, y0 + 1), Vector2(x0 + w + 1, y0 + h - 4)])
	var zz := 14
	for i in zz + 1:
		pts.append(Vector2(x0 + w - w * float(i) / zz, y0 + h + (3.0 if i % 2 == 0 else -3.0) * (0.6 + 0.4 * sin(i * 2.3))))
	draw_colored_polygon(_offset_pts(pts, Vector2(7, 9)), Color(0, 0, 0, 0.42))
	Ink.poly(self, pts, Color("f1e7c6"), 3.0)
	Ink.halftone(self, Rect2(x0 + w - 110, y0 + h - 56, 104, 50), Color(0.62, 0.45, 0.2, 0.22), 4.0, 0.5)
	# header band
	var hb := PackedVector2Array([Vector2(x0, y0 + 2), Vector2(x0 + w * 0.5, y0 - 1), Vector2(x0 + w, y0 + 1), Vector2(x0 + w, y0 + 27), Vector2(x0, y0 + 28)])
	Ink.poly(self, hb, Art.RED, 2.5)
	Ink.letter(self, Vector2(x0 + 20, y0 + 21), "NOTICE", 17, Art.CREAM, {"skew": 0.15, "outline": 0.0, "base": xf})
	Ink.letter(self, Vector2(x0 + w - 18, y0 + 20), "CLASS XI  -  ALL STUDENTS", 8, Art.CREAM, {"kind": "label", "align": 2, "base": xf})
	# title, rule, body
	var y := y0 + 54.0
	for l in tl:
		Ink.letter(self, Vector2(x0 + 24, y), str(l), 21, Color("1c2a6a"), {"skew": 0.16, "outline": 0.0, "base": xf})
		y += 24.0
	draw_rect(Rect2(x0 + 24, y - 12, w - 48, 2.5), Art.RED)
	draw_rect(Rect2(x0 + 24, y - 7, w - 48, 1.0), Color("7a1818"))
	y += 12.0
	for l in bl:
		Ink.letter(self, Vector2(x0 + 24, y), str(l), 14, Color("2a2a34"), {"kind": "body", "skew": 0.1, "base": xf})
		y += 18.0
	# pin
	var pc := Vector2(0, y0 + 3)
	Ink.dot(self, pc + Vector2(3, 4), 7.0, Color(0, 0, 0, 0.35))
	Ink.dot(self, pc, 7.5, Ink.INK)
	Ink.dot(self, pc, 6.0, Color("e0302a"))
	Ink.dot(self, pc + Vector2(-2, -2), 2.2, Color(1, 1, 1, 0.85))
	# tape-torn corners
	Ink.poly(self, [Vector2(x0 - 8, y0 + 8), Vector2(x0 + 22, y0 - 4), Vector2(x0 + 30, y0 + 8), Vector2(x0 - 2, y0 + 18)], Color(0.95, 0.9, 0.6, 0.7), 1.5)
	# stamp
	var sk := clampf((notice_t - 0.95) / 0.3, 0.0, 1.0)
	if sk > 0.0:
		_roll_stamp(Vector2(x0 + w - 74, y0 + h - 34), "NOTED", sk, Art.RED, 19.0, -0.15, 1.0, xf)
	draw_set_transform_matrix(Transform2D.IDENTITY)
	if notice_t > 1.2 and not auto:
		var a := 0.55 + 0.45 * sin(t * 5.0)
		Ink.letter(self, Vector2(320, 346), "J   GOT IT", 12, Color(1, 1, 1, a), {"kind": "label", "align": 1, "outline": 2.0})


func _offset_pts(p: PackedVector2Array, o: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	for v in p:
		out.append(v + o)
	return out


func _wrap_f(text: String, w: float, fs: int, kind: String) -> Array:
	var f := Ink.font(kind)
	var lines := []
	var cur := ""
	for word in text.split(" "):
		var tl: String = word if cur == "" else cur + " " + word
		if cur != "" and f.get_string_size(tl, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > w:
			lines.append(cur)
			cur = word
		else:
			cur = tl
	lines.append(cur)
	return lines


# ---------------------------------------------------------------- choice
func _draw_choice() -> void:
	draw_rect(Rect2(0, 0, 640, 360), Color(0.02, 0.01, 0.05, 0.72))
	Ink.halftone_grad(self, Rect2(0, 0, 640, 360), Color(0, 0, 0, 0.7), 7.0, 0.0, 0.8, false)
	var opts: Array = choice["opts"]
	var n := opts.size()
	var bw := 262.0 if n > 1 else 320.0
	var gap := 26.0
	var total := n * bw + (n - 1) * gap
	var k0 := clampf(choice_t / 0.3, 0.0, 1.0)
	for i in n:
		var o: String = opts[i]
		var sel := i == choice_cur
		var red := o.contains("END")
		var base: Color = Art.RED if red else Art.GOLD
		var x := 320.0 - total * 0.5 + i * (bw + gap)
		var yy := 150.0 + (1.0 - k0) * 40.0 + (0.0 if sel else 6.0)
		var bh := 118.0
		var pop := 1.0 + (0.05 * sin(minf(choice_t, 1.0) * 9.0) if sel else 0.0)
		var c := Vector2(x + bw * 0.5, yy + bh * 0.5)
		var mx := Transform2D(-0.025 if i % 2 == 0 else 0.025, c).scaled_local(Vector2(pop, pop))
		draw_set_transform_matrix(mx)
		var r := Rect2(-bw * 0.5, -bh * 0.5, bw, bh)
		if sel:
			Ink.burst(self, Vector2.ZERO, bw * 0.45, bw * 0.62, 18, Color(base, 0.35), 0.0, t * 0.3, 0.2, 3)
		draw_colored_polygon(_offset_pts(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]), Vector2(6, 8)), Color(0, 0, 0, 0.5))
		Ink.poly(self, [r.position + Vector2(0, 5), Vector2(r.end.x, r.position.y), r.end - Vector2(0, 5), Vector2(r.position.x, r.end.y)], base if sel else Color("2a2040"), 3.5)
		Ink.halftone(self, Rect2(r.end.x - 90, r.end.y - 40, 86, 36), Color(0, 0, 0, 0.22 if sel else 0.4), 4.0, 0.55)
		var tc: Color = Ink.INK if sel else Color(base, 0.9)
		var fs := 34.0
		while Ink.text_w(o, fs, "display") > bw - 36.0 and fs > 16.0:
			fs -= 1.0
		Ink.letter(self, Vector2(0, 12), o, fs, tc, {"align": 1, "skew": 0.2, "outline": 0.0 if sel else 2.0, "outline_col": Ink.INK, "base": mx})
		if sel:
			Ink.letter(self, Vector2(0, bh * 0.5 - 12), "J", 11, Ink.INK, {"kind": "label", "align": 1, "base": mx})
		draw_set_transform_matrix(Transform2D.IDENTITY)
	if choice_t > 0.5 and not auto:
		Ink.letter(self, Vector2(320, 336), "<  >  CHOOSE      J  CONFIRM", 10, Color(1, 1, 1, 0.55 + 0.35 * sin(t * 4.0)), {"kind": "label", "align": 1, "outline": 2.0})


# ---------------------------------------------------------------- roll call: the attendance register (the game's signature beat)
const ROLL_NAMES := ["AGARWAL", "BANSAL", "", "CHOPRA", "DIXIT", "EDWIN", "FARUQI", "GILL", "HEGDE", "IYER", "JOSHI",
	"KAPOOR", "LAL", "MEHRA", "NAIR", "OBEROI", "PATEL", "QURESHI", "RAO", "SETHI", "TIWARI", "UPADHYAY"]


func _roll_times() -> Dictionary:
	var o := {"open": 1.6, "write": 2.0, "gap": 0.8, "sil": 3.0, "press": 2.6, "auto": 3.4} if roll_big else {"open": 0.3 if roll_chain else 0.9, "write": 0.9, "gap": 0.45, "sil": 1.3, "press": 1.5, "auto": 2.0}
	o["w1"] = o["open"] + o["write"]
	o["s0"] = o["w1"] + o["gap"]
	o["ts"] = o["s0"] + o["sil"]
	return o


func _roll_tick(d: float, press: bool) -> void:
	var T := _roll_times()
	var before := roll_t
	roll_t += d
	if _roll_phase == 0 and roll_t >= T["open"]:
		_roll_phase = 1
		Sfx.play("select", -4.0, 0.6 if roll_big else 1.0)
	if _roll_phase == 1:
		var n0 := int(clampf((before - T["open"]) / T["write"], 0.0, 1.0) * roll_name.length())
		var n1 := int(clampf((roll_t - T["open"]) / T["write"], 0.0, 1.0) * roll_name.length())
		if n1 != n0 and not auto:
			Sfx.play("talk", -9.0, 0.45 if roll_big else 0.85)
		if roll_t >= T["s0"]:
			_roll_phase = 2
			_duck_music(true)
	if _roll_phase == 2 and roll_t >= T["ts"]:
		_roll_phase = 3
		if cnt_on:
			cnt_tgt = minf(cnt_to, roundf(cnt_tgt) + 1.0)
			cnt_rate = 6.0
		Sfx.play("stamp")
		Sfx.play("coin", -2.0, 0.7 if roll_big else 1.0)
		Sfx.play("super", -8.0 if roll_big else -16.0)
		shake_t = 0.55 if roll_big else 0.35
		Post.aberrate(6.0 if roll_big else 4.0, 0.35)
		Post.impact(2, Color(1.0, 0.9, 0.5) if roll_big else Color.WHITE)
	if _roll_phase == 3 and roll_t >= T["ts"] + 0.5:
		_roll_phase = 4
		_duck_music(false)
	if _roll_phase >= 3 and ((press and roll_t >= T["ts"] + T["press"]) or (auto and roll_t >= T["ts"] + T["auto"])):
		_roll_done()


func _roll_done() -> void:
	_duck_music(false)
	roll_chain = idx + 1 < steps.size() and steps[idx + 1] is Dictionary and steps[idx + 1].has("roll")
	if not roll_chain:
		fade_t = 0.0
	_next()


func _roll_stamp(p: Vector2, text: String, k: float, col: Color, size: float, rot: float, alpha := 1.0, base := Transform2D.IDENTITY) -> void:
	if k <= 0.0:
		return
	var sc := 1.0 + 1.8 * pow(maxf(0.0, 1.0 - k * 3.0), 1.2)
	var w := Ink.text_w(text, size, "display") + size * 0.6
	var h := size * 1.25
	var r := Rect2(-w * 0.5, -h * 0.5, w, h)
	var a := clampf(k * 6.0, 0.0, 1.0) * alpha
	var cc := Color(col, a)
	var m := base * Transform2D(rot, p).scaled_local(Vector2(sc, sc))
	draw_set_transform_matrix(m)
	draw_rect(r, Color(col, 0.14 * a))
	draw_rect(r, cc, false, maxf(2.5, size * 0.1), true)
	draw_rect(r.grow(-size * 0.17), cc, false, maxf(1.0, size * 0.04), true)
	Ink.letter(self, Vector2(0, size * 0.34), text, size, cc, {"kind": "display", "align": 1, "skew": 0.12, "base": m})
	draw_set_transform_matrix(base)


func _draw_roll() -> void:
	var T := _roll_times()
	var big := roll_big
	var open_k := clampf(roll_t / maxf(T["open"], 0.01), 0.0, 1.0)
	if roll_chain:
		open_k = 1.0
	var e := 1.0 - pow(1.0 - open_k, 3.0)
	var sil: bool = roll_t >= T["s0"] and roll_t < T["ts"]
	var stamped: bool = roll_t >= T["ts"]
	var since: float = roll_t - T["ts"]
	# desk
	draw_rect(Rect2(0, 0, 640, 360), Color("3a2616"))
	for i in 12:
		Ink.stroke(self, [Vector2(0, i * 32 + 6), Vector2(640, i * 32 + 12)], 2.0, 2.0, Color(0, 0, 0, 0.2))
	var lamp := 0.0 if sil else 1.0
	for r in 6:
		Ink.dot(self, Vector2(320, 190), 380 - r * 55, Color(1, 0.85, 0.5, 0.035 * (0.4 + 0.6 * lamp)))
	var gold := Color("ffc830")
	var ink := Color("1c2a6a")
	# cover + pages
	draw_colored_polygon(_offset_pts(PackedVector2Array([Vector2(34, 52), Vector2(606, 52), Vector2(606, 348), Vector2(34, 348)]), Vector2(6, 9)), Color(0, 0, 0, 0.45 * e))
	Ink.poly(self, [Vector2(32, 50), Vector2(608, 50), Vector2(608, 346), Vector2(32, 346)], Color(Color("1f3a2c"), e), 3.5)
	var lp := PackedVector2Array([Vector2(44, 58), Vector2(318, 63), Vector2(318, 338), Vector2(46, 334)])
	var rp := PackedVector2Array([Vector2(322, 63), Vector2(596, 58), Vector2(594, 334), Vector2(322, 338)])
	Ink.poly(self, lp, Color(Color("f2e9cf"), e), 2.5)
	Ink.poly(self, rp, Color(Color("f2e9cf"), e), 2.5)
	draw_polygon(PackedVector2Array([Vector2(296, 63), Vector2(318, 63), Vector2(318, 338), Vector2(296, 336)]), PackedColorArray([Color(0, 0, 0, 0), Color(0.3, 0.2, 0.1, 0.3 * e), Color(0.3, 0.2, 0.1, 0.3 * e), Color(0, 0, 0, 0)]))
	draw_polygon(PackedVector2Array([Vector2(322, 63), Vector2(344, 63), Vector2(344, 336), Vector2(322, 338)]), PackedColorArray([Color(0.3, 0.2, 0.1, 0.3 * e), Color(0, 0, 0, 0), Color(0, 0, 0, 0), Color(0.3, 0.2, 0.1, 0.3 * e)]))
	# headers
	Ink.letter(self, Vector2(58, 80), "ATTENDANCE REGISTER", 9, Color(Art.RED, e), {"kind": "label"})
	Ink.letter(self, Vector2(306, 80), "CLASS XI", 8, Color(Art.RED, e), {"kind": "label", "align": 2})
	Ink.letter(self, Vector2(336, 80), "FINAL EXAM  -  MONDAY", 9, Color(Art.RED, e), {"kind": "label"})
	for pg in 2:
		var hx := 56.0 + pg * 278.0
		Ink.letter(self, Vector2(hx, 98), "NO.", 8, Color(0.3, 0.25, 0.2, e), {"kind": "label"})
		Ink.letter(self, Vector2(hx + 40, 98), "NAME", 8, Color(0.3, 0.25, 0.2, e), {"kind": "label"})
		Ink.letter(self, Vector2(hx + 214, 98), "MON", 8, Color(0.3, 0.25, 0.2, e), {"kind": "label"})
	var trow := 21 if big else 11 + (roll_name.hash() % 7)
	var rows_y0 := 112.0
	var step := 20.0
	var write_k: float = clampf((roll_t - T["open"]) / T["write"], 0.0, 1.0)
	var called: bool = roll_t >= T["open"]
	for i in 22:
		var pg := 0 if i < 11 else 1
		var ry := rows_y0 + (i % 11) * step
		var hx := 56.0 + pg * 278.0
		draw_rect(Rect2(hx - 4, ry + 5, 252, 1.0), Color(0.55, 0.5, 0.4, 0.5 * e))
		var rno := i + 1 if not (i == trow and big) else 413
		var nm: String = ROLL_NAMES[i]
		if i == trow:
			nm = roll_name
		if i == trow:
			# highlight band, ghost name, solid ink as it is called
			var hb := Color(1.0, 0.9, 0.55, 0.45 * e)
			if stamped:
				hb = Color(1.0, 0.9, 0.55, 0.6).lerp(Color(0.62, 1.0, 0.66, 0.62) if not roll_big else Color(1.0, 0.85, 0.35, 0.7), clampf(since * 3.0, 0.0, 1.0))
			draw_rect(Rect2(hx - 5, ry - 14, 254, 20), hb)
			Ink.letter(self, Vector2(hx, ry), "%d" % rno, 11, Color(ink, 0.8 * e), {"kind": "body", "skew": 0.18})
			Ink.letter(self, Vector2(hx + 40, ry), nm, 13, Color(0.45, 0.4, 0.35, 0.35 * e), {"kind": "body", "skew": 0.18})
			if called:
				var shown_n := int(ceil(write_k * nm.length()))
				var pulse := 0.0
				if stamped and since < 0.8:
					pulse = (1.0 - since / 0.8)
				Ink.letter(self, Vector2(hx + 40, ry), nm.substr(0, shown_n), 13 if not big else 14, Color(ink, e), {"kind": "body", "skew": 0.18, "outline": pulse * 1.5, "outline_col": Color(gold, pulse)})
		elif nm != "":
			Ink.letter(self, Vector2(hx, ry), "%d" % rno, 11, Color(ink, 0.5 * e), {"kind": "body", "skew": 0.18})
			Ink.letter(self, Vector2(hx + 40, ry), nm, 12, Color(ink, 0.55 * e), {"kind": "body", "skew": 0.18})
			Ink.letter(self, Vector2(hx + 222, ry), "P", 11, Color(0.16, 0.45, 0.22, 0.5 * e), {"kind": "body", "skew": 0.18})
		else:
			Ink.letter(self, Vector2(hx, ry), "%d" % rno, 11, Color(ink, 0.25 * e), {"kind": "body", "skew": 0.18})
			draw_rect(Rect2(hx + 40, ry - 2, 90, 1.2), Color(0.5, 0.45, 0.4, 0.35 * e))
	var tpg := 0 if trow < 11 else 1
	var tpos := Vector2(56.0 + tpg * 278.0 + 188.0, rows_y0 + (trow % 11) * step - 4.0)
	# the red ABSENT, already there
	var ab_k := clampf(roll_t / 0.35, 0.0, 1.0) if roll_chain else clampf((roll_t - 0.35) / 0.3, 0.0, 1.0)
	var ab_alpha := 0.92 if not stamped else maxf(0.0, 0.3 - since * 0.1)
	if sil:
		ab_alpha = 0.92
	if ab_alpha > 0.0:
		_roll_stamp(tpos, "ABSENT", ab_k, Art.RED, 13.0, -0.12, ab_alpha)
	# top band: the call
	if called and roll_t < T["s0"]:
		var ck := clampf((roll_t - T["open"]) / 0.25, 0.0, 1.0)
		var wob := 1.0 + 0.08 * sin(ck * PI)
		var fa := 1.0 - clampf((roll_t - (T["s0"] - 0.35)) / 0.35, 0.0, 1.0)
		Ink.letter(self, Vector2(320, 40), roll_name + "?" if big else roll_name + "!", 34 if not big else 38, Color(gold, fa), {"align": 1, "skew": 0.2, "outline": 4.0, "outline_col": Color(Ink.INK, fa), "shadow": Vector2(3, 3), "shadow_col": Color(Art.RED, fa), "scale": wob * ck, "rot": -0.03})
	elif not stamped:
		Ink.letter(self, Vector2(320, 34), "ROLL CALL", 11, Color(1, 1, 1, 0.5 * e), {"kind": "label", "align": 1})
	# silence: the room holds its breath (a lamp on the one row, the rest of the page sinks into shadow; nothing moves)
	if sil:
		var sk := clampf((roll_t - T["s0"]) / 0.5, 0.0, 1.0)
		var by0: float = tpos.y - 24.0
		var by1: float = tpos.y + 20.0
		var dkc := Color(0.02, 0.01, 0.04, 0.72 * sk)
		var dk2 := Color(0.02, 0.01, 0.04, 0.0)
		draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(640, 0), Vector2(640, by0), Vector2(0, by0)]), PackedColorArray([dkc, dkc, dk2, dk2]))
		draw_polygon(PackedVector2Array([Vector2(0, by1), Vector2(640, by1), Vector2(640, 360), Vector2(0, 360)]), PackedColorArray([dk2, dk2, dkc, dkc]))
		draw_rect(Rect2(0, by0, 640, by1 - by0), Color(1, 0.93, 0.6, 0.06 * sk))
	# the stamp
	if stamped:
		var k := clampf(since / (0.4 if big else 0.28), 0.0, 1.0)
		var col := gold if big else Color("2fa84a")
		if big:
			var fl := clampf(since / 3.0, 0.0, 1.0)
			for r in 9:
				Ink.dot(self, Vector2(320, 190), 40 + r * 42 + since * 20.0, Color(1.0, 0.85, 0.35, 0.05 * (1.0 - r / 10.0) * fl))
			Ink.speed_lines(self, Vector2(320, 190), 90.0 + since * 14.0, 360.0, 30, Color(1.0, 0.85, 0.35, 0.28 * minf(1.0, since * 1.2)), 7, 3.0)
			_roll_stamp(Vector2(320, 196), "PRESENT", k, col, 74.0, -0.1)
		else:
			for rr in 2:
				var rk := clampf((since - rr * 0.12) / 0.7, 0.0, 1.0)
				if rk > 0.0 and rk < 1.0:
					Ink.ring(self, tpos + Vector2(8, 2), 10.0 + rk * (120.0 + rr * 50.0), 3.0, Color(0.45, 0.95, 0.55, (1.0 - rk) * 0.7), 0.0)
			_roll_stamp(tpos + Vector2(6, 2), "PRESENT", k, col, 24.0, -0.08)
			# green motes lifting off the row
			for i in 14:
				var a := float(i) / 14.0 * TAU + float(i % 3) * 0.3
				var dd := since * (50.0 + float(i % 5) * 16.0)
				var al := clampf(1.0 - since / 1.4, 0.0, 1.0)
				Ink.dot(self, tpos + Vector2(6, 2) + Vector2(cos(a), sin(a) * 0.7) * dd - Vector2(0, since * 20.0), 3.2 - float(i % 3) * 0.7, Color(0.45, 0.9, 0.5, al * 0.9))
		if since < 0.4:
			draw_rect(Rect2(0, 0, 640, 360), Color(1, 1, 0.9, (0.4 - since) * (1.2 if big else 0.7)))
	if _roll_phase >= 3 and roll_t >= T["ts"] + T["press"] and not auto:
		Ink.letter(self, Vector2(632, 354), "J", 10, Color(1, 1, 1, 0.5 + 0.4 * sin(t * 5.0)), {"kind": "label", "align": 2, "outline": 2.0})


# ---------------------------------------------------------------- report card
func _draw_card() -> void:
	if panel_tex == null:
		_bg_desk()
	draw_rect(Rect2(0, 0, 640, 360), Color(0, 0, 0, 0.3))
	var x := 120.0
	var y := 24.0
	var w := 400.0
	var h := 299.0
	var slam := clampf(card_t / 0.4, 0.0, 1.0)
	y -= (1.0 - slam) * 60.0
	draw_rect(Rect2(x + 8, y + 10, w, h), Color(0, 0, 0, 0.4))
	var tex := Sprites.image("res://assets/ui/report_card.png")
	if tex != null:
		draw_texture_rect(tex, Rect2(x, y, w, h), false)
	else:
		Ink.poly(self, [Vector2(x, y + 2), Vector2(x + w, y), Vector2(x + w - 2, y + h), Vector2(x + 3, y + h - 3)], Art.CREAM, 3.0)
		for l in 8:
			draw_rect(Rect2(x + 20, y + 76 + l * 15.6, w - 40, 1), Color("a8987c"))
	var ink := Color("1c2a6a")
	var nm: String = card.get("name", "?")
	var paper := Color("fbe9cb")
	# the printed grid is covered and redrawn as clear cells (its fixed lines cut through any text)
	var plain: bool = (card.get("marks", []) as Array).is_empty() and not card.get("blank", false)  # one big line: no table, no stamp ring
	if plain:
		draw_rect(Rect2(x + 14, y + 70, w - 28, h - 84), paper)
	else:
		draw_rect(Rect2(x + 17, y + 74, w - 34, 150), paper)
		draw_rect(Rect2(x + 110, y + 200, w - 127, 30), paper)
	var tx0 := x + 24.0
	var tx1 := x + w - 24.0
	var tmid := x + 200.0
	var ty := y + 80.0
	var rh := 16.0
	var line := Color("2a2230")
	if not plain:
		for r in 9:  # name row, column-head row, 6 mark rows
			draw_rect(Rect2(tx0, ty + r * rh, tx1 - tx0, 1.4), line)
		draw_rect(Rect2(tx0, ty, 1.4, rh * 8.0), line)
		draw_rect(Rect2(tx1 - 1.4, ty, 1.4, rh * 8.0), line)
		draw_rect(Rect2(tmid, ty + rh, 1.4, rh * 7.0), line)
	Ink.letter(self, Vector2(x + 24, y + 44), "SHRI VIDYA HIGH SCHOOL", 12, Art.RED, {"skew": 0.15, "outline": 0.0})
	Ink.letter(self, Vector2(x + w - 24, y + 44), "REPORT CARD", 12, Art.RED, {"skew": 0.15, "align": 2})
	Ink.letter(self, Vector2(tx0 + 6, ty + 12), "NAME: " + nm, 12, ink, {"kind": "body", "skew": 0.18})
	Ink.letter(self, Vector2(tx1 - 6, ty + 12), "CLASS XI", 10, Color("5a4a3a"), {"kind": "label", "align": 2})
	if not plain:
		Ink.letter(self, Vector2(tx0 + 6, ty + rh + 12), "SUBJECT", 9, Color("5a4a3a"), {"kind": "label"})
		Ink.letter(self, Vector2(tmid + 6, ty + rh + 12), "MARKS", 9, Color("5a4a3a"), {"kind": "label"})
	var subj: Array = card.get("marks", [])
	var shown_marks := mini(subj.size(), int(card_t / 0.35))
	for l in shown_marks:
		var parts: PackedStringArray = String(subj[l]).rsplit("  ", false, 1)
		var sub: String = parts[0].strip_edges()
		var sc: String = parts[1].strip_edges() if parts.size() > 1 else ""
		var fs := 12.0
		while Ink.text_w(sub, fs, "body") > 164.0 and fs > 7.0:
			fs -= 0.5
		var by := ty + rh * 2.0 + l * rh + 11.0
		Ink.letter(self, Vector2(tx0 + 6, by), sub, fs, ink, {"kind": "body", "skew": 0.18})
		var fs2 := 12.0
		while Ink.text_w(sc, fs2, "body") > 164.0 and fs2 > 7.0:
			fs2 -= 0.5
		Ink.letter(self, Vector2(tmid + 6, by), sc, fs2, Color("7a1818"), {"kind": "body", "skew": 0.18})
	var chars := int(card_t * 40.0)
	var body: String = card.get("text", "")
	if card.get("blank", false):
		Ink.letter(self, Vector2(x + 200, ty + 72), "[ blank ]", 30, Color(0.3, 0.25, 0.2, 0.5), {"kind": "body", "align": 1, "skew": 0.18})
	elif subj.is_empty():  # one big line (COME END ME, the pencil's card), written large in the middle of the card
		Ink.letter(self, Vector2(x + 200, y + 178), body.substr(0, chars), 34, Color("7a1818"), {"kind": "body", "align": 1, "skew": 0.12})
	else:
		var lines := _wrap(body, 262.0, 12)
		var left := maxi(0, chars - subj.size() * 14)
		for i in lines.size():
			var l: String = lines[i]
			if left <= 0:
				break
			Ink.letter(self, Vector2(x + 118, y + 232 + i * 13.5), l.substr(0, left), 12, Color("7a1818"), {"kind": "body", "skew": 0.12})
			left -= l.length() + 1
	if not card.get("nofinal", false):
		var fin := "Final exam: Monday. Do not be absent."
		var n := maxi(0, chars - body.length() - 20)
		if card.get("blank", false):
			n = chars
		Ink.letter(self, Vector2(x + 118, y + 272), fin.substr(0, n), 11, Art.RED, {"kind": "body", "skew": 0.12})
	if card_t > 2.4:
		var k := clampf((card_t - 2.4) / 0.25, 0.0, 1.0)
		var st: String = card.get("stamp", "CURSED")
		if st != "":
			Ink.stamp(self, Vector2(x + 74, y + 234), st, k, Art.RED, 22 if st.length() <= 8 else 14)


func _draw_title() -> void:
	draw_rect(Rect2(0, 0, 640, 360), Color(0, 0, 0, 0.55 if panel_tex != null else 0.0))
	var k := clampf(title_t / 0.5, 0.0, 1.0)
	var sc := 1.0 + (1.0 - k) * 1.2
	Ink.letter(self, Vector2(320, 190), title_txt, 62, Art.GOLD, {"skew": 0.2, "outline": 6.0, "shadow": Vector2(5, 5), "shadow_col": Art.RED, "align": 1, "scale": sc, "rot": -0.04})
	Ink.stamp(self, Vector2(320, 262), "PASS / FAIL", clampf((title_t - 1.0) / 0.4, 0.0, 1.0), Art.RED, 26)


func _draw_credits() -> void:
	draw_rect(Rect2(0, 0, 640, 360), Color(0, 0, 0, 0.6 if panel_tex != null else 0.0))
	for i in credits.size():
		var y := 380.0 + i * 22.0 - title_t * 28.0
		if y > -10.0 and y < 370.0:
			var line: String = credits[i]
			var head := i == 0 or line.to_upper() == line
			Ink.letter(self, Vector2(320, y), line, 26 if i == 0 else 15, Art.GOLD if head else Color("e8e0d0"), {"align": 1, "outline": 2.0, "kind": "display" if head else "body", "skew": 0.15 if head else 0.0})
