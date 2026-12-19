extends Node2D
## 2v2 MvC-lite tag arena. params: {"fight": id} | {"config": {...}} (+ optional "on_done": Callable(won: bool)).
## Config schema + public API: ARCHITECTURE.md.

const Art = preload("res://scripts/art/art.gd")
const Stages = preload("res://scripts/art/stages.gd")
const AI = preload("res://scripts/fight/ai.gd")
const PlayerCtl = preload("res://scripts/fight/player_ctl.gd")
const Fx = preload("res://scripts/fight/fx.gd")
const Hud = preload("res://scripts/fight/hud.gd")
const Cutin = preload("res://scripts/fight/cutin.gd")
const Sprites = preload("res://scripts/art/sprites.gd")
const Ink = preload("res://scripts/art/ink.gd")
const Prefetch = preload("res://scripts/fight/prefetch_map.gd")
const Chits = preload("res://scripts/fight/chits.gd")
const Crowd = preload("res://scripts/fight/crowd.gd")
const Dares = preload("res://scripts/fight/dares.gd")
const Tips = preload("res://scripts/fight/tips.gd")

## Funny Hinglish super taglines (a move may override with mv["tagline"]).
const TAGLINES := {
	"hero": "पूरे नंबर, पूरा जोश", "rage": "गुस्सा आया तो जल गया सिलेबस", "sports": "PT period kabhi cancel nahi hota",
	"tech": "WiFi gaya, Neel aaya", "tycoon": "Samosa pehle, shaanti baad mein", "pen": "Likhna band, ab maarna shuru",
	"duster": "Sab kuch mita dunga, board bhi", "circuit": "Bhai, tension mat le bhai",
	"rival_bunty": "Bunty bole toh bole", "rival_chintu": "Chintu ka chakkar", "rival_topper": "Rank 1 ka ghamand",
	"principal": "Mummy ko bulao!", "ashwatthama": "Chiranjeevi hoon, tum nahi",
}
const GENERIC_TAGLINES := ["Aaj toh homework bhi nahi bacha", "Ab aayega maza", "Teacher ko mat batana", "Last bench ka badla"]

const FLOOR_Y := 320.0
const WALL_L := 12.0
const WALL_R := 628.0
const W := 640.0
const H := 360.0

signal hit_landed(att, def, dmg: float, mv: Dictionary)
signal fighter_ko(f)
signal finished(won: bool)
signal finished_stats(won: bool, stats: Dictionary)

const COMBO_CAP := 14
const DMG_MULT := 1.0  ## global tuning: keeps fights at ~40-70s
const SCALE_TABLE := [1.0, 1.0, 0.9, 0.8, 0.7, 0.6, 0.5, 0.4, 0.3]
const HITSTOP_F := [3, 6, 9, 12]
const ZOOM_MIN := 1.0
const ZOOM_MAX := 1.45
const ZOOM_WIDE := 1.12  ## zoom cap while a monster boss / wide_arena fighter / needs_full_view hazard is on the field
const MAX_CALLOUTS := 2


class Team:
	var idx := 0
	var members: Array = []
	var active: Array = []
	var max_active := 1
	var meter := 0.0
	var assist_cd := 0.0
	var combo := 0
	var combo_dmg := 0.0
	var juggle := 0
	var splat_used := false
	var bounce_used := false
	var bb_used := false
	var last_hit_t := -9.0
	var gaze_locked := 0.0
	var ctl = null
	var name := ""


var params := {}
var cfg := {}
var teams: Array = []
var projectiles: Array = []
var hazards: Array = []  ## nodes with update(arena, d); added via add_hazard()
var platforms: Array = []  ## Rect2, one-way tops
var fx_list: Array = []  ## legacy add_fx({"draw": Callable}) entries
var fx: Node2D = null  ## comic FX layer (fx.gd), above the fighters
var fx_back: Node2D = null  ## second fx.gd layer BELOW the fighters (afterimages)
var cutin: Node2D = null
var overlay: Node2D = null
var vs_active := false
var loading := false  ## sprite preload card up (non-headless story/free fights)
var load_ids: Array = []
var load_prog := 0.0
var load_t := 0.0
var impact_t := 0.0  ## > 0 while an impact frame is up: fighters draw as silhouettes
var last_impact := -9.0
var result_ui := false
var result_t := 0.0
var award := {}
var callouts: Array = []
var hitstop := 0.0
var shake := 0.0
var slowmo := 1.0
var slowmo_t := 0.0
var darken := 0.0
var flash := 0.0
var flash_col := Color.WHITE
var red_edge := 0.0  ## PT whistle paralysis indicator (seconds)
var phase := "intro"
var phase_t := 0.0
var time_left := 99.0
var t := 0.0
var winner := -1
var result_sent := false
var gaze := {"on": false, "team": -1, "t": 0.0, "next": 8.0}
var spectators: Array = []  ## Act 4: [{"name","color","mood"}] drawn behind the stage
var stage := "classroom"
var world: Node2D
var bg: Node2D
var fx_node: Node2D
var hud: Node2D
var hud_layer: CanvasLayer
var cam := {"zoom": 1.0, "focus": Vector2(320, 180)}  ## read by backgrounds for parallax
var cam_punch_t := 0.0
var cam_punch_d := {"pos": Vector2.ZERO, "zoom": 1.0}
var cam_fixed := false  ## true = no zoom (tutorial / screen-space hazards)
var wipe_t := 0.0
var wipe_swap := ""
var wipe_victim = null
var transition_used := false
var stats := {"max_combo": 0, "dmg_dealt": 0.0, "dmg_taken": 0.0, "time": 0.0, "supers": 0, "first_hit": "", "perfect": true, "counters": 0}
var data := {}  ## scratch space for bosses/hazards
var last_launched = null  ## victim of the most recent launcher (jump-cancel homes on it)
var cam_max_zoom := ZOOM_MAX  ## cfg.cam_max_zoom
var music_id := "battle"
var finish_text := ""  ## scripted finish banner text ("FULL MARKS!"); "" = normal K.O. banner
var speech: Array = []  ## arena-drawn balloons [{f, text, t, t0}] (intro_line / win_line hooks)
var callout_q: Array = []
var _stage_hz: Array = []  ## hazards created by stage objects (replaced on a wall-break swap)
var _bark_t := {}
var _said := {}
var _wide_cache := {}
var chits = null  ## per-fight Chits instance (null = team 0 owns none / not a story fight)


func can_pause() -> bool:
	return true


func _ready() -> void:
	cfg = params.get("config", {})
	if cfg.is_empty() and params.has("fight"):
		cfg = Game.fight_config(params["fight"])
	stage = cfg.get("stage", "classroom")
	platforms = Stages.platforms(stage)
	Stages.apply_light(stage, cfg.get("fear", false))
	time_left = float(cfg.get("time", 99))
	cam_max_zoom = float(cfg.get("cam_max_zoom", ZOOM_MAX))
	spectators = cfg.get("spectators", [])
	# The fight steps 60 times a second; screens refresh faster (144 Hz). The engine blends fighter + camera transforms between steps.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF if Game.cli.has("nointerp") else Node.PHYSICS_INTERPOLATION_MODE_ON
	# Frame lock: off by default. Measured on a 144 Hz screen (--pacelog), vsync + the blending above shows ~90% of frames for exactly
	# one refresh, while a 60 cap alternates 2 and 3 refreshes (judder) and a 72 cap is only ~73% even. --fightfps=60 forces a cap.
	Engine.max_fps = int(Game.cli.get("fightfps", "0"))
	tree_exiting.connect(func(): Engine.max_fps = 0)
	world = Node2D.new()
	add_child(world)
	bg = Node2D.new()
	bg.z_index = -10
	world.add_child(bg)
	bg.draw.connect(_draw_bg)
	fx_node = Node2D.new()
	fx_node.z_index = 50
	world.add_child(fx_node)
	fx_node.draw.connect(_draw_fx)
	fx_back = Fx.new()
	world.add_child(fx_back)
	fx_back.z_index = -1
	fx = Fx.new()
	fx.backdrop_z = -5  # above the stage (-10), below the fighters (0)
	world.add_child(fx)
	fx.shake.connect(func(a): shake_screen(a))
	fx.flash.connect(func(a, col): screen_flash(a, col))
	var cl := CanvasLayer.new()
	cl.layer = 55
	add_child(cl)
	cutin = Cutin.new()
	cutin.visible = false
	cl.add_child(cutin)
	cutin.done.connect(_on_cutin_done)
	hud_layer = CanvasLayer.new()
	hud_layer.layer = 60
	add_child(hud_layer)
	hud = Hud.new()
	hud_layer.add_child(hud)
	hud.setup(self)
	hud.portrait_fn = _portrait
	var ol := CanvasLayer.new()
	ol.layer = 61
	add_child(ol)
	overlay = Node2D.new()
	ol.add_child(overlay)
	overlay.draw.connect(_draw_overlay)
	for i in 2:
		var tm := Team.new()
		tm.idx = i
		teams.append(tm)
	teams[1].max_active = int(cfg.get("max_active1", 1))
	var t0: Array = cfg.get("team0", Game.state.get("party", ["hero", "rage"]))
	var t1: Array = cfg.get("team1", ["dummy", "dummy"])
	if Game.cli.has("party"):  # dev: --party=sports,tech picks the player's pair
		t0 = Array(str(Game.cli["party"]).split(","))
	_build_team(0, t0)
	_build_team(1, t1)
	# food in the bag gets eaten before a story fight (not the tutorial): +10% max HP for the duo, one item per fight
	if Game.mode == "story" and not params.get("fight", "") in ["", "tutorial"] and not "tutorial" in cfg.get("hazards", []):
		for food in ["samosa", "paratha", "juice"]:
			if Game.state["items"].has(food):
				Game.state["items"].erase(food)
				for f in teams[0].members:
					f.max_hp *= 1.1
					f.hp = f.max_hp
					f.disp_hp = f.hp
				callout("ATE A %s: +10%% HP" % food.to_upper(), Color("ffb870"), 1.4)
				break
	var cpu0: bool = Game.cli.has("ai") or cfg.get("cpu0", false)
	teams[0].ctl = AI.new(0.6) if cpu0 else PlayerCtl.new()
	teams[1].ctl = AI.new(float(cfg.get("ai_level", 0.5)))
	for hz in cfg.get("hazards", []):
		_add_hazard_id(hz)
	_add_stage_objects()
	dares = Dares.new()
	add_child(dares)
	add_child(Crowd.new())
	add_child(Tips.new())
	cam_fixed = "tutorial" in cfg.get("hazards", []) or "cctv_spotter" in cfg.get("hazards", [])
	match str(cfg.get("first_strike", "")):
		"player":
			for f in teams[1].members:
				f.hp = f.max_hp * 0.85
				f.disp_hp = f.hp
			teams[0].meter += 50.0
		"enemy":
			teams[1].meter += 100.0
	for tm in teams:
		for f in tm.members:
			f.setup_arena(self)
	chits = Chits.make(self)
	music_id = _pick_music()
	Game.event.emit("music", {"id": music_id})
	# the fight title is the PERIOD band's second line (hud.round_intro), not a callout over the fighters
	if _skip_ui():
		while not _install_warm(50):
			pass
		for k in ["display", "label", "body", "hindi"]:
			Ink.font(k)
		while not Ink.warm_step(1000.0):
			pass
		_intro_audio()
	else:
		vs_active = true  # gates the fight until sprites are in; _start_vs() follows
		Sprites.prefetch(_stage_png(stage))  # 2752x1536 PNG: ~200 ms to decode, so not on the first frame
		if _stage_transition(stage) != "":
			Sprites.prefetch(_stage_png(_stage_transition(stage)))  # the wall-break swap mid-fight must not freeze either
		hud.visible = false
		loading = true


## cfg.music wins; else rival teams -> battle2, bosses -> boss, Ashwatthama -> ashwatthama, otherwise battle.
func _pick_music() -> String:
	var m := "battle"
	for f in teams[1].members:
		if f.id == "ashwatthama":
			return "ashwatthama"
		if f.is_boss:
			m = "boss"
		elif m == "battle" and str(f.id).begins_with("rival_"):
			m = "battle2"
	return str(cfg.get("music", m)) if cfg.has("music") else m


func _intro_audio() -> void:
	Sfx.play("bell")
	Sfx.voice("ann_period1")
	_speak_lines("intro_line", "get_intro_line", 2.3, 2.2, false, 1 if Game.mode == "story" else -1)  # after PERIOD + FIGHT! have cleared; story: one bubble, from the enemy


## dev: with --shotevt=name the demo takes its screenshot (and quits) itself a few real seconds after the event.
func _shot_later(evt: String, delay: float, quit_after := true) -> void:
	if str(Game.cli.get("shotevt", "")) != evt:
		return
	get_tree().create_timer(delay, true, false, true).timeout.connect(func():
		for i in 8:  # let a few frames render first (sprite loading can stall the first ones)
			await get_tree().process_frame
		Game._shot()
		if quit_after:
			get_tree().create_timer(0.3, true, false, true).timeout.connect(get_tree().quit))


func _skip_ui() -> bool:
	if Game.cli.has("showvs"):  # dev: keep the VS splash + result screen in --ai / --quit runs (they auto-advance)
		return false
	return Game.cli.has("ai") or Game.cli.has("quit") or Game.cli.has("speed")


func _start_vs() -> void:
	var ids: Array = []
	var names := [[], []]  # per slot, so two fighters sharing an id (dummies) keep their own names
	for i in 2:
		var l: Array = []
		for m in teams[i].members:
			if m.is_minion or l.size() >= 2:
				continue
			l.append(m.id)
			names[i].append(m.display_name)
		ids.append(l)
	vs_active = true
	hud.visible = false
	hud.auto_banners = false
	cutin.play_vs(ids[0], ids[1], names, Callable(), 1.8, str(data.get("dare_text", "")))


func _on_cutin_done(kind: String) -> void:
	hud.visible = kind != "result"
	if kind == "vs":
		vs_active = false
		hud.auto_banners = true  # the HUD fires PERIOD + FIGHT! itself on the phase change (calling round_intro here as well doubled them)
		_intro_audio()
	elif kind == "result":
		result_ui = false
		_dispatch_result()


func _add_hazard_id(hz: String):
	var p := "res://scripts/fight/hazards/%s.gd" % hz
	if ResourceLoader.exists(p):
		var h = load(p).new()
		add_hazard(h)
		return h
	push_error("missing hazard " + hz)
	return null


## Stage objects (Stages.objects) not already in cfg.hazards. Remembered so a stage swap replaces them instead of stacking duplicates.
func _add_stage_objects() -> void:
	for h in _stage_hz:
		if is_instance_valid(h):
			hazards.erase(h)
			h.queue_free()
	_stage_hz.clear()
	for hid in _stage_objects(stage):
		if not (hid in cfg.get("hazards", [])):
			var h = _add_hazard_id(hid)
			if h != null:
				_stage_hz.append(h)


## Optional stage-art hooks (written by the stage worker): Stages.objects(stage) / Stages.transition(stage).
func _stage_objects(st: String) -> Array:
	return Stages.objects(st)


func _stage_transition(st: String) -> String:
	return Stages.transition(st)


func _stage_png(st: String) -> String:
	return "res://assets/stages/%s.png" % st


func _team_label(i: int) -> String:
	var names := []
	for f in teams[i].members.slice(0, 2):
		names.append(f.display_name)
	return " & ".join(names)


## spec: "kit" or {"kit": "rage", "display_name": "BUNTY", "color": "#ff3355", "max_hp": 900, ...any fighter var}
func make_fighter(spec) -> Node2D:
	var d: Dictionary = spec if spec is Dictionary else {"kit": String(spec)}
	var kit: String = d.get("kit", "dummy")
	var path := ""
	for dir in ["chars", "mobs", "bosses"]:
		var p := "res://scripts/fight/%s/%s.gd" % [dir, kit]
		if ResourceLoader.exists(p):
			path = p
			break
	if path == "":
		push_error("unknown fighter kit " + kit)
		path = "res://scripts/fight/chars/dummy.gd"
	var f: Node2D = load(path).new()
	for k in d:
		if k == "kit":
			continue
		if k == "color" and d[k] is String:
			f.color = Color(d[k])
		elif k in f:
			f.set(k, d[k])
	f.arena = self
	if Game.cli.has("hp"):  # dev/balance: --hp=circuit:1250,tech:1000 overrides kit max_hp
		for kv in str(Game.cli["hp"]).split(","):
			var p2 := kv.split(":")
			if p2.size() == 2 and p2[0] == f.id:
				f.max_hp = float(p2[1])
	f.apply_unit()
	return f


func _build_team(i: int, list: Array) -> void:
	var tm: Team = teams[i]
	for spec in list:
		var f := make_fighter(spec)
		f.team = i
		if i == 0:
			f.max_hp = maxf(100.0, f.max_hp - float(Game.state.get("max_hp_penalty", 0.0)))
		if i == 0 and Game.has_method("char_bonus"):
			var cb: Dictionary = Game.char_bonus(f.id)
			f.max_hp *= float(cb.get("hp", 1.0))
			f.dmg_bonus = float(cb.get("dmg", 1.0))
			f.meter_gain = float(cb.get("meter_gain", 1.0))
			f.walk_speed *= float(cb.get("speed", 1.0))
			tm.meter = maxf(tm.meter, float(cb.get("meter", 0.0)))
		f.hp = f.max_hp
		f.disp_hp = f.hp
		f.visible = false
		f.state = "bench"
		tm.members.append(f)
		world.add_child(f)
		var lid := str(f.get_rig().look.get("id", f.id))
		for pp in Prefetch.MAP.get(f.id, []):
			if not warm_paths.has(pp):
				warm_paths.append(pp)
				Sprites.prefetch(pp)  # decode on a worker; installed (GPU upload) a few per frame behind the opening card
		if _skip_ui():
			Sprites.preload_char(lid)
		elif not load_ids.has(lid):
			load_ids.append(lid)  # decoded behind the PERIOD card (_process), never as a frozen frame
	for k in mini(tm.max_active, tm.members.size()):
		_spawn(tm, tm.members[k], k)


func _spawn(tm: Team, f, k := 0) -> void:
	var base := 160.0 if tm.idx == 0 else 480.0
	f.position = Vector2(base + (k * 50.0 * (1 if tm.idx == 0 else -1)), FLOOR_Y)
	f.facing = 1 if tm.idx == 0 else -1
	f.visible = true
	f.state = "idle"
	f.on_ground = true
	tm.active.append(f)


var dares = null  ## optional story dare (scripts/fight/dares.gd)
var warm_paths: Array = []
var _pf := {"t": 0.0, "n": 0, "mx": 0.0}


## Installs prefetched props/fx textures, n per call; true when none are left.
func _install_warm(n: int) -> bool:
	while n > 0 and not warm_paths.is_empty():
		Sprites.image(warm_paths.pop_back())
		n -= 1
	return warm_paths.is_empty()


func _perf(d: float) -> void:  # dev: --perf prints per-second fps + worst frame, and every frame over 25 ms
	if d > 0.025:
		print("SPIKE %.1fms phase=%s" % [d * 1000.0, phase])
	_pf["t"] += d
	_pf["n"] += 1
	_pf["mx"] = maxf(_pf["mx"], d * 1000.0)
	if _pf["t"] >= 1.0:
		print("PERF fps=%d worst=%.1fms phase=%s" % [_pf["n"], _pf["mx"], phase])
		_pf.merge({"t": 0.0, "n": 0, "mx": 0.0}, true)


var fade_t := 0.0
var fade_delay := 0.0
var fade_dur := 0.0  # > 0 = slow fade to black running (slow_fade)


## Scripted endings: after `delay` s the whole fight fades to black over `secs` s.
func slow_fade(delay: float, secs: float) -> void:
	fade_t = 0.0
	fade_delay = delay
	fade_dur = secs


var _seq_t := 0.0
var _seq_i := 0


func _process(d: float) -> void:
	if Game.cli.has("shotseq"):  # dev: --shotseq=1,2.5,4 saves viewport shots (shotpath_N.png) at those seconds after scene start
		_seq_t += d
		var ts: PackedStringArray = str(Game.cli["shotseq"]).split(",")
		while _seq_i < ts.size() and _seq_t >= float(ts[_seq_i]):
			get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path(str(Game.cli.get("shotpath", "res://shots/seq.png")).replace(".png", "_%02d.png" % _seq_i)))
			_seq_i += 1
	if fade_dur > 0.0:
		fade_t += d
		overlay.queue_redraw()
	if Game.cli.has("perf"):
		_perf(d)
	if Game.cli.has("hide"):  # dev: --hide=hud,bg,fx,crowd,fighters,tick  switches parts off to measure what each costs (with --steplog)
		var hl: PackedStringArray = str(Game.cli["hide"]).split(",")
		for nm in ["bg", "fx_node", "fx", "fx_back", "hud", "overlay", "cutin"]:
			if nm in hl and get(nm) != null:
				get(nm).visible = false
		for c in get_children():
			if c is Crowd and "crowd" in hl:
				c.visible = false
		for c in hud_layer.get_children():
			if c is Tips and "tips" in hl:  # clean footage (tips reparent to the hud layer)
				c.visible = false
		if "fighters" in hl:
			for c in world.get_children():
				if c != bg and c != fx_node and c != fx and c != fx_back:
					c.visible = false
	if loading:
		for k in ["display", "label", "body", "hindi"]:
			Ink.font(k)  # queues the glyph warm-up (Ink.warm_step) so it completes behind the opening card
		load_prog = Sprites.preload_async(load_ids)
		if load_prog >= 1.0 and not Ink.warm_step(10.0):
			load_prog = 0.99  # glyph set still rasterising (first fight of the session only)
		if load_prog >= 1.0 and not _install_warm(3):
			load_prog = 0.99  # props / fx sheets still being uploaded
		if load_prog >= 1.0 and Sprites.pending(_stage_png(stage)):
			load_prog = 0.99  # stage painting still decoding on a worker
		if load_prog < 1.0 or load_t > 0.0:
			load_t += d  # card only appears (and holds ~0.4 s, no flash) when sprites were not already cached
		if load_prog >= 1.0 and (load_t <= 0.0 or load_t > 0.4):
			loading = false
			overlay.queue_redraw()
			_start_vs()
		else:
			overlay.queue_redraw()
		return
	if vs_active and not data.has("vs_shot") and str(Game.cli.get("shotevt", "")) == "vs" and cutin._t > 0.9:  # dev: VS splash screenshot
		data["vs_shot"] = true
		Game._shot()
		get_tree().quit()


# ================================================================ main loop
func _painted(st: String) -> bool:
	if not _painted_c.has(st):
		_painted_c[st] = Stages.has_painting(st)
	return _painted_c[st]


var _nfv := {}
var _bg_key := []
var _painted_c := {}
var _fx_was_live := false
var _ipos := {}  # fighter id -> position after the last step


func _physics_process(delta: float) -> void:
	_tick(delta)
	for f in world.get_children():  # a new node (projectile, assist) or a teleport (tag-in, throw) must snap, not slide for one step
		var id: int = f.get_instance_id()
		if not _ipos.has(id) or ("is_assist" in f and f.position.distance_squared_to(_ipos[id]) > 1600.0):
			f.reset_physics_interpolation()
		_ipos[id] = f.position


func _tick(delta: float) -> void:
	if vs_active:
		return
	t += delta
	impact_t = maxf(0.0, impact_t - delta)
	var fsp := slowmo if (hitstop <= 0.0 or impact_t > 0.0) else 0.0
	if data.get("freeze", false):
		fsp = 0.0
	fx.speed = fsp
	fx_back.speed = fsp
	if result_ui:
		result_t += delta
		overlay.queue_redraw()
		if Game.cli.has("ai") and result_t > 5.0:  # dev runs: nobody presses confirm
			cutin._finish("result")
	darken = maxf(0.0, darken - delta * 1.5)
	flash = maxf(0.0, flash - delta * 3.0)
	red_edge = maxf(0.0, red_edge - delta)
	_update_wipe(delta)
	_update_camera(delta)
	_update_fx(delta)
	for c in callouts:
		c["t"] -= delta
	if not callouts.is_empty():
		callouts = callouts.filter(func(c): return c["t"] > 0.0)
	while callouts.size() < MAX_CALLOUTS and not callout_q.is_empty():
		callouts.append(callout_q.pop_front())
	for sp in speech:
		sp["t"] -= delta
	if not speech.is_empty():
		speech = speech.filter(func(sp): return sp["t"] > 0.0 and is_instance_valid(sp["f"]))
	_dim_fighters()
	# input is polled even during hitstop so presses buffer
	for tm in teams:
		for f in tm.active:
			if phase == "fight" and f.state != "ko":
				f.feed_input(tm.ctl.get_input(f, self))
			else:
				f.feed_input({"held": {}, "pressed": {}})
	# Godot keeps a canvas item's commands until queue_redraw: redraw the backdrop / fx layer only when their picture can differ
	var bk := [cam["zoom"], cam["focus"], darken, loading, stage]
	if not spectators.is_empty() or loading or bk != _bg_key or not _painted(stage):  # code-drawn stages animate with t
		_bg_key = bk
		bg.queue_redraw()
	var fx_live := not fx_list.is_empty() or not speech.is_empty()
	if fx_live or _fx_was_live:
		fx_node.queue_redraw()
	_fx_was_live = fx_live
	if wipe_t > 0.0:
		overlay.queue_redraw()
	if hitstop > 0.0:
		hitstop -= delta
		return
	if slowmo_t > 0.0:
		slowmo_t -= delta
		if slowmo_t <= 0.0:
			slowmo = 1.0
	var d := delta * slowmo
	phase_t += delta
	if phase == "intro" and phase_t > 1.5:
		phase = "fight"
		phase_t = 0.0
		Sfx.voice("ann_fight")
	elif phase == "end" and phase_t > 2.6 and not result_sent:
		_send_result()
	if phase == "end" and phase_t > 0.5 and not _said.has("win"):
		_said["win"] = true
		_speak_lines("win_line", "get_win_line", 0.0, 2.2, true)
	if phase == "fight":
		time_left -= d
		stats["time"] = float(stats["time"]) + d
		if time_left <= 0.0:
			_time_over()
		_update_gaze(d)
		_low_hp_music()
		if Game.cli.has("aidemo"):
			_demo(str(Game.cli["aidemo"]))
		for tm in teams:
			tm.assist_cd = maxf(0.0, tm.assist_cd - d)
			tm.gaze_locked = maxf(0.0, tm.gaze_locked - d)
			_team_actions(tm)
	for tm in teams:
		var stunned := false
		for f in tm.members:
			if f.state in ["hitstun", "knockdown"] or (f.is_boss and t - tm.last_hit_t < 1.0):
				stunned = true
		if not stunned:
			tm.combo = 0
			tm.combo_dmg = 0.0
			tm.juggle = 0
			tm.splat_used = false
			tm.bounce_used = false
	for f in field():
		f.update(d)
	if chits:
		chits.tick(d)
	for p in projectiles.duplicate():
		if is_instance_valid(p) and not p.dead:
			p.update(d)
	if not projectiles.is_empty():
		projectiles = projectiles.filter(func(p): return is_instance_valid(p) and not p.dead)
	for hz in hazards.duplicate():
		if is_instance_valid(hz):
			hz.update(self, d)
	if not hazards.is_empty():
		hazards = hazards.filter(func(h): return is_instance_valid(h))
	_resolve_hits()
	_face()
	_push_apart()


# ================================================================ camera
func _update_camera(delta: float) -> void:
	var fs := []
	for f in field():
		if f.state not in ["ko", "leaving", "bench", "tag_in"] and not f.is_assist:
			fs.append(f)
	var zt := 1.0
	var focus := Vector2(320, 200)
	if not fs.is_empty():
		var lo := INF
		var hi := -INF
		var ysum := 0.0
		for f in fs:
			lo = minf(lo, f.position.x)
			hi = maxf(hi, f.position.x)
			ysum += f.position.y - 40.0 * f.unit
		focus = Vector2((lo + hi) * 0.5, ysum / fs.size())
		var zmax := minf(cam_max_zoom, ZOOM_WIDE) if _needs_wide_view() else cam_max_zoom
		zt = clampf(remap(hi - lo, 150.0, 430.0, zmax, ZOOM_MIN), ZOOM_MIN, zmax)
	var rate := 5.0
	if cam_punch_t > 0.0:
		cam_punch_t -= delta
		zt = float(cam_punch_d["zoom"])
		focus = cam_punch_d["pos"]
		rate = 14.0
	if cam_fixed:
		zt = 1.0
		focus = Vector2(320, 180)
	var k := 1.0 - exp(-delta * rate)
	cam["zoom"] = lerpf(cam["zoom"], zt, k)
	cam["focus"] = cam["focus"].lerp(focus, 1.0 - exp(-delta * (rate + 3.0)))
	var z: float = cam["zoom"]
	var fc: Vector2 = cam["focus"]
	fc.x = clampf(fc.x, 320.0 / z, W - 320.0 / z)
	fc.y = clampf(fc.y, 180.0 / z, H - 180.0 / z)
	cam["focus"] = fc
	if shake > 0.0:
		shake = maxf(0.0, shake - delta * 30.0)
	var sh := Vector2(randf_range(-shake, shake), randf_range(-shake, shake)) if shake > 0.0 else Vector2.ZERO
	world.scale = Vector2(z, z)
	world.position = Vector2(320, 180) - fc * z + sh


## Monster bosses (monster_base), fighters with wide_arena, hazards with needs_full_view keep the whole arena in frame.
func _needs_wide_view() -> bool:
	for f in field():
		if f.state in ["ko", "bench"]:
			continue
		if f.wide_arena:
			return true
		if f.is_boss:
			var key: String = f.get_script().resource_path
			if not _wide_cache.has(key):
				var wide := false
				var sc = f.get_script()
				while sc != null and not wide:
					wide = sc.resource_path.ends_with("/monster_base.gd")
					sc = sc.get_base_script()
				_wide_cache[key] = wide
			if _wide_cache[key]:
				return true
	for hz in hazards:
		if not is_instance_valid(hz):
			continue
		var sc = hz.get_script()
		if not _nfv.has(sc):
			_nfv[sc] = "needs_full_view" in hz  # property lookup by name is slow: once per hazard script
		if _nfv[sc] and hz.needs_full_view:
			return true
	return false


## debug counter (printed with --dbg)
func cnt(n: String) -> void:
	data["cnt_" + n] = int(data.get("cnt_" + n, 0)) + 1


func cam_punch(target_pos: Vector2, zoom: float, secs: float) -> void:
	cam_punch_d = {"pos": target_pos, "zoom": clampf(zoom, 1.0, 2.0)}
	cam_punch_t = secs


func w2s(p: Vector2) -> Vector2:
	return (p - cam["focus"]) * float(cam["zoom"]) + Vector2(320, 180)


func _update_wipe(delta: float) -> void:
	if wipe_t <= 0.0:
		return
	var before := wipe_t
	wipe_t = maxf(0.0, wipe_t - delta)
	if wipe_swap != "" and before > 0.45 and wipe_t <= 0.45:
		_swap_stage(wipe_swap, wipe_victim)
		wipe_swap = ""


func _dbg_print() -> void:
	if Game.cli.has("dbg"):
		var out := {}
		for k in data:
			if str(k).begins_with("cnt_") or str(k).ends_with("_count"):
				out[k] = data[k]
		print("DBG ", out, " stats=", stats)


## dev: --aidemo=throw|guard|bb|dhc|transition|backdash forces one mechanic so it can be verified (use with --dbg)
func _demo(what: String) -> void:
	if teams[0].active.is_empty() or teams[1].active.is_empty():
		return
	var a = teams[0].active[0]
	var e = teams[1].active[0]
	var k := int(stats["time"] * 10.0)
	match what:
		"throw", "throwtech":
			if k % 25 == 0 and a.state == "idle" and e.state in ["idle", "walk"]:
				var sg: float = signf(e.position.x - a.position.x)
				a.position.x = clampf(e.position.x - sg * 50.0, 40.0, 600.0)
				a.facing = int(sg) if sg != 0.0 else 1
				if what == "throwtech":
					e.press_t["heavy"] = t
				a.start_move(a.throw_move((k / 25) % 3 == 0))
		"guard":
			if k % 30 == 0 and e.state in ["idle", "walk", "crouch"]:
				e.state = "blockstun"
				e.stun = 0.5
				var low: Dictionary = a.mk("LOWTEST", 0.0, 0.1, 0.1, 40, Rect2(0, -10, 30, 8), Vector2(60, 0), 0.3, 1, {"pose": "low"})
				low["_guard"] = "low"
				apply_hit(a, e, low, e.position, a)
		"bb":
			if k == 20:
				teams[0].members[1].hp = 0.0
				a.hp = a.max_hp * 0.4
			if k == 25:
				try_backbencher(teams[0])
		"dhc":
			teams[0].meter = 300.0
			if k % 50 == 0 and a.state in ["idle", "walk", "crouch"] and a.move == null:
				var mv = a.super_move()
				mv["super"] = true
				a.start_move(mv)
			if k % 50 == 3:
				a.buffer["tag"] = 0.1
		"impact":
			if k >= 5 and not data.has("demo_done"):  # still-frame review of an impact frame
				data["demo_done"] = true
				fx.review = true
				fx.hit(e.position + Vector2(0, -50), 3, Color("ffd24a"), {"dir": 1, "word": "DHISHOOM!"})
				fx.impact_frame(e.position + Vector2(0, -50), Color("ffd24a"), 3)
				fx.advance(0.06)
				get_node("/root/Post").hold(int(Game.cli.get("pf", "1")), Color("ffd24a"))
				impact_t = 99.0
				hitstop = 99.0
				data["freeze"] = true
				_shot_later("impact", 0.4)
		"super":
			teams[0].meter = 300.0
			if k >= 5 and not data.has("demo_done") and a.state in ["idle", "walk"]:
				data["demo_done"] = true
				var smv = a.super_move()
				smv["super"] = true
				a.start_move(smv)
				cutin.seek(float(Game.cli.get("ct", "0.3")))
				hitstop = 99.0
				data["freeze"] = true
				_shot_later("super", 0.4)
		"win":
			if k >= 5 and not data.has("demo_done"):
				data["demo_done"] = true
				finish(true)
		"transition":
			if k >= 30 and not data.has("demo_done"):
				data["demo_done"] = true
				_shot_later("wall1", 0.1)
				_shot_later("wall2", 1.9)
				change_stage("corridor" if stage != "corridor" else "classroom", e)
		"backdash":
			if k % 30 == 0 and a.state in ["idle", "walk"]:
				a._dash_req = -a.facing
				a._dash_t = t
		"doubletap":
			if k % 20 == 0 and a.state in ["idle", "walk"]:
				var nm := "right" if a.facing > 0 else "left"
				a.feed_input({"held": {nm: true}, "pressed": {nm: true}})
				a.feed_input({"held": {nm: true}, "pressed": {nm: true}})


func _team_actions(tm: Team) -> void:
	if tm.max_active != 1 or tm.active.is_empty():
		return
	var a = tm.active[0]
	if a.state == "ko":
		return
	var bf: Dictionary = a.buffer
	var h: Dictionary = a.inp.get("held", {})
	if (bf.has("super") and h.get("assist", false)) or (bf.has("assist") and h.get("super", false)):
		if try_duo_super(tm):
			a.buffer.erase("super")
			a.buffer.erase("assist")
			return
	if bf.has("tag"):
		a.buffer.erase("tag")
		if a.state == "attack" and a.move != null and a.move.get("super", false) and not a.is_assist:
			try_dhc(tm)
		else:
			try_tag(tm)
	elif bf.has("assist") and not h.get("super", false):
		a.buffer.erase("assist")
		var dir := "d" if h.get("down", false) else "n"
		try_assist(tm, dir)


## Kit line resolution: func NAME() defined by the kit > var NAME > base hook. Fighters that say() their own lines (mobs) are skipped.
func _line_of(f, prop: String, hook: String) -> String:
	if f.has_method(prop):
		return str(f.call(prop))
	if prop in f and f.get(prop) is String:
		return str(f.get(prop))
	return str(f.call(hook)) if f.has_method(hook) else ""


func _speak_lines(prop: String, hook: String, delay: float, secs: float, winners_only := false, only_team := -1) -> void:
	for tm in teams:
		if only_team >= 0 and tm.idx != only_team:
			continue
		if winners_only and tm.idx != winner:
			continue
		var f = tm.active[0] if not tm.active.is_empty() else null
		if f == null or "_said_intro" in f or f.state == "ko":
			continue
		var txt := _line_of(f, prop, hook)
		if txt != "":
			speech.append({"f": f, "text": txt, "t": secs + delay, "t0": secs + delay, "delay": delay})


func _dim_fighters() -> void:
	var k := clampf(darken, 0.0, 1.0)
	for f in field():
		f.dim = 0.0 if (f == data.get("super_user") or f.is_boss) else k * 0.4


## Character bark (specials / supers / tag-ins), at most one per character every 2.5 s. Sfx drops it if the announcer is talking.
func bark(f) -> void:
	if t - float(_bark_t.get(f.id, -9.0)) < 2.5:
		return
	_bark_t[f.id] = t
	Sfx.bark(f.id)


## Announcer line with its own cooldown (seconds) so counters / tags never spam.
func announce(id: String, cooldown := 0.0, priority := false) -> void:
	if cooldown > 0.0:
		if t - float(_said.get(id, -99.0)) < cooldown:
			return
		_said[id] = t
	Sfx.voice(id, priority)


func partner_of(f):
	for m in teams[f.team].members:
		if m != f and m.hp > 0.0:
			return m
	return null


func _bench_partner(tm: Team, a):
	for m in tm.members:
		if m != a and m.hp > 0.0 and m.state == "bench":
			return m
	return null


func try_tag(tm: Team) -> bool:
	var a = tm.active[0]
	var b = _bench_partner(tm, a)
	if b == null:
		return try_backbencher(tm)
	if tm.gaze_locked > 0.0:
		callout("INVIGILATOR IS WATCHING!", Color("ff5050"), 0.8)
		return false
	if a.state in ["hitstun", "knockdown"]:
		if tm.meter < 100.0:
			return false
		tm.meter -= 100.0
		callout("TAG-OUT ESCAPE!", Art.GOLD)
	elif a.state not in ["idle", "walk", "crouch", "jump", "blockstun"]:
		return false
	_do_tag(tm, a, b, true)
	return true


## DHC "PASS THE CHALK": tag during your super (100 meter) -> partner enters doing their super.
func try_dhc(tm: Team) -> bool:
	var a = tm.active[0]
	var b = _bench_partner(tm, a)
	if b == null or tm.meter < 100.0 or tm.gaze_locked > 0.0 or b.super_move() == null:
		return false
	tm.meter -= 100.0
	b.dhc_pending = true
	_do_tag(tm, a, b, false)
	callout("PASS THE CHALK!", Art.GOLD, 1.0)
	announce("ann_chalk", 0.0, true)
	data["dhc_count"] = int(data.get("dhc_count", 0)) + 1
	return true


## BACKBENCHER MODE: tag with the partner KO'd, once per fight per team.
func try_backbencher(tm: Team) -> bool:
	if tm.bb_used or tm.active.is_empty():
		return false
	var a = tm.active[0]
	if a.state in ["ko", "bench", "leaving", "tag_in"]:
		return false
	if tm.members.filter(func(m): return m != a and m.hp <= 0.0 and not m.is_minion).is_empty():
		return false
	tm.bb_used = true
	a.add_buff("backbencher", 9.0, {"dmg": 1.25, "speed": 1.2, "regen": a.max_hp * 0.02, "meter": 2.0})
	a.move = null
	a.stun = 0.0
	a.state = "idle"
	a.state_t = 0.0
	a.invuln = 0.4
	a.pending_knockdown = false
	a.pending_bounce = false
	tm.combo = 0
	callout("BACKBENCHER MODE!", Color("ff9a1a"), 1.3)
	announce("ann_backbencher", 0.0, true)
	add_fx({"type": "ring", "pos": a.position + Vector2(0, -30), "life": 0.5, "col": Color("ff9a1a")})
	screen_flash(0.4, Color("ffb050"))
	cam_punch(a.position + Vector2(0, -40), 1.5, 0.4)
	shake_screen(6.0)
	Sfx.play("super", -4.0)
	for e in enemies_of(a):
		if absf(e.position.x - a.position.x) < 170.0 and e.state not in ["bench", "leaving", "tag_in"]:
			apply_hit(a, e, {"name": "BACKBENCHER BURST", "dmg": 0.0, "kb": Vector2(380, -150), "hitstun": 0.5, "tier": 2, "unblockable": true, "burst": true}, e.position + Vector2(0, -30), a)
			teams[e.team].combo = 0
	data["bb_count"] = int(data.get("bb_count", 0)) + 1
	return true


func _do_tag(tm: Team, out, inc, attack: bool) -> void:
	tm.active.erase(out)
	if out.state != "ko":
		out.leave()
	tm.active.append(inc)
	inc.facing = out.facing
	inc.enter_tag(clampf(out.position.x, 60.0, 580.0), attack)
	callout(inc.display_name + "!", inc.color, 0.7)
	Sfx.play("tag")
	bark(inc)
	if chits:
		chits.on_tag(inc)
	if tm.idx == 0:
		announce("ann_tag", 12.0)


func try_assist(tm: Team, dir: String) -> bool:
	var a = tm.active[0]
	if tm.assist_cd > 0.0:
		return false
	var b = _bench_partner(tm, a)
	if b == null:
		return false
	tm.assist_cd = 8.0
	if gaze["on"] and gaze["team"] == tm.idx:
		_end_gaze()
		callout("GAZE BROKEN!", Art.GOLD)
	b.enter_assist(a, dir)
	if chits:
		chits.on_assist(tm, b, a, dir)
	return true


func try_duo_super(tm: Team) -> bool:
	var a = tm.active[0]
	var b = _bench_partner(tm, a)
	if b == null or tm.meter < 200.0 or a.state not in ["idle", "walk", "crouch", "jump"]:
		return false
	if Game.chem(a.id, b.id) < 2 and not cfg.get("duo_unlocked", false):
		callout("CHEMISTRY TOO LOW", Color("aaaaaa"), 0.6)
		return false
	var mv = a.duo_super_move(b)
	var generic: bool = mv == null
	if generic:
		mv = a.super_move()
	if mv == null:
		return false
	tm.meter -= 200.0
	mv["super"] = true
	mv["btn"] = "super"
	mv["callout"] = mv.get("duo_name", "DUO SUPER!")
	a.start_move(mv)
	if generic:
		b.enter_assist(a, "super")
	return true


# ================================================================ hits
func field() -> Array:
	var out := []
	for tm in teams:
		for f in tm.members:
			if f.state != "bench":
				out.append(f)
	return out


func enemies_of(f) -> Array:
	return field().filter(func(e): return e.team != f.team and e.state != "ko")


func allies_of(f) -> Array:
	return field().filter(func(e): return e.team == f.team and e != f and e.state != "ko")


func nearest_enemy(f):
	var best = null
	var bd := INF
	for e in enemies_of(f):
		if e.state in ["leaving", "bench"]:
			continue
		var dd := absf(e.position.x - f.position.x)
		if dd < bd:
			bd = dd
			best = e
	return best


func enemy_projectile_near(f, dist: float) -> bool:
	for p in projectiles:
		if is_instance_valid(p) and not p.dead and p.team != f.team and p.position.distance_to(f.position + Vector2(0, -30)) < dist:
			return true
	return false


func _resolve_hits() -> void:
	_resolve_clash()
	for f in field():
		if f.move == null or not f.move_active() or f.state == "ko":
			continue
		var hb: Rect2 = f.hitbox_world()
		if hb.size == Vector2.ZERO:
			continue
		for e in field():
			if e.team == f.team or not e.hittable():
				continue
			if f.move == null:
				break
			if f.move_can_hit(e) and hb.intersects(e.hurtbox()):
				var mv: Dictionary = f.move
				f.register_hit(e)
				apply_hit(f, e, mv, (hb.get_center() + e.hurtbox().get_center()) / 2.0, f)
	for p in projectiles.duplicate():
		if p.dead:
			continue
		for e in field():
			if (p.team >= 0 and e.team == p.team) or not e.hittable():
				continue
			if p.can_hit(e) and p.rect().intersects(e.hurtbox()):
				p.register_hit(e)
				apply_hit(p.owner_f, e, p.as_move(), p.position, p)
				if p.hits_left <= 0:
					p.kill()
					break
	# projectile clash
	for i in projectiles.size():
		var a = projectiles[i]
		for j in range(i + 1, projectiles.size()):
			var b = projectiles[j]
			if a.dead or b.dead or a.team == b.team or not a.clash or not b.clash:
				continue
			if a.rect().intersects(b.rect()):
				spark((a.position + b.position) / 2.0, 1, Color.WHITE)
				a.kill()
				b.kill()


## Two opposing active melee hitboxes (both tier >= 2) overlapping: both recoil.
func _resolve_clash() -> void:
	var fs := []
	for f in field():
		if f.move != null and f.move_active() and f.state == "attack" and not f.is_boss and not f.is_assist \
				and int(f.move.get("tier", 1)) >= 2 and not f.move.get("throw", false) and f.hitbox_world().size != Vector2.ZERO and not f.move.get("_clashed", false):
			fs.append(f)
	for i in fs.size():
		for j in range(i + 1, fs.size()):
			var a = fs[i]
			var b = fs[j]
			if a.team == b.team or a.move == null or b.move == null:
				continue
			if a.move.get("_clashed", false) or b.move.get("_clashed", false):
				continue
			if a.hitbox_world().intersects(b.hitbox_world()):
				a.move["_clashed"] = true
				b.move["_clashed"] = true
				var mid: Vector2 = (a.position + b.position) / 2.0 + Vector2(0, -36.0 * a.unit)
				var da: float = signf(a.position.x - b.position.x)
				if da == 0.0:
					da = -a.facing
				for pair in [[a, da], [b, -da]]:
					var f = pair[0]
					f._end_move(false)
					f.state = "blockstun"
					f.state_t = 0.0
					f.stun = 0.3
					f.vel = Vector2(pair[1] * 240.0, 0.0)
				fx.hit(mid, 3, Color.WHITE, {"word": "CLASH!"})
				hitstop_frames(10)
				shake_screen(5.0)
				Sfx.play("clash")
				data["clash_count"] = int(data.get("clash_count", 0)) + 1


func _combo_scale(n: int, mv: Dictionary) -> float:
	var sc: float = SCALE_TABLE[mini(n - 1, SCALE_TABLE.size() - 1)]
	if mv.get("super", false) or mv.get("btn", "") == "super":
		sc = maxf(sc, 0.4)
	return sc


## The one place damage happens. att may be null (hazards). src = node whose position decides knockback direction.
func apply_hit(att, def, mv: Dictionary, at: Vector2, src = null) -> float:
	if def.state == "ko" or def.hp <= 0.0:
		return 0.0
	if not def.on_before_hit(att, mv):
		return 0.0
	var sx: float = src.position.x if src else (att.position.x if att else def.position.x - def.facing)
	var dir := signf(def.position.x - sx)
	if src and "vel" in src and absf(src.vel.x) > 10.0 and mv.get("projectile", false):
		dir = signf(src.vel.x)
	if dir == 0.0:
		dir = -def.facing
	var dtm: Team = teams[def.team]
	var tier: int = mv.get("tier", 1)
	var melee: bool = att != null and src == att
	# ---- throws
	if mv.get("throw", false):
		return _apply_throw(att, def, mv, at, dir)
	# ---- guard
	var guard := "mid"
	if att != null and melee:
		guard = str(mv.get("_guard", att.guard_of(mv)))
	elif mv.has("guard"):
		guard = str(mv["guard"])
	var guard_break := false
	if def.is_blocking(sx) and not mv.get("unblockable", false):
		var crouch: bool = def.crouch_guard()
		if guard == "mid" or (guard == "low" and crouch) or (guard == "high" and not crouch):
			var chip: float = float(mv.get("dmg", 0)) * 0.1
			def.hp = maxf(1.0, def.hp - chip)
			def.block_hit(mv, dir)
			def.on_block(att, mv)
			if chits:
				chits.on_block(att, def)
			if att:
				att.on_blocked(def, mv)
			if t - float(data.get("_blockfx", -9.0)) > 0.22:  # multi-hit blocks: one TAK!, not twenty
				data["_blockfx"] = t
				fx.hit(at, 0, Color("a0d8ff"), {"dir": int(dir)})
			cnt("block")
			if def.team == 0:
				cnt("pblock")  # blocks by the player's side (dare: block 5 in a row)
			hitstop_frames([2, 3, 5, 7][clampi(tier, 0, 3)])
			Sfx.play("block")
			add_meter(def.team, chip)
			return 0.0
		guard_break = true
		fx.text_tag(at + Vector2(0, -34), "GUARD BREAK!", Color("ff9030"))
		cnt("guardbreak")
	# ---- counter / punish
	var counter := false
	var punish := false
	if def.state == "attack" and def.move != null and def.armor <= 0 and not def.is_boss and not mv.get("burst", false):
		var su: float = def.move.get("startup", 0.05)
		if def.move_t < su + float(def.move.get("active", 0.05)):
			counter = true
		else:
			punish = true
	# ---- combo bookkeeping
	dtm.combo += 1
	if dtm.combo > COMBO_CAP and not def.is_boss:
		def.invuln = 0.6
		def.knockdown()
		def.hard_kd = false
		callout("COMBO CAP", Color("aaaaaa"), 0.5)
		dtm.combo = 0
		return 0.0
	var n: int = dtm.combo
	dtm.last_hit_t = t
	var scale := _combo_scale(n, mv)
	var dmg: float = float(mv.get("dmg", 0)) * scale * def.get_defense_mult() * DMG_MULT * (0.8 if def.is_boss else 1.0) \
			* Game.diff_dmg_mult(att.team if att else -1, def.team)
	if att:
		dmg *= att.get_damage_mult(def)
		if att.team == 0 and mv.get("btn", "") == "heavy":  # sports-room gear: +5% heavies each
			for wf in ["weapon_hockey", "weapon_javelin", "weapon_bat"]:
				if Game.flag(wf):
					dmg *= 1.05
	if counter:
		dmg *= 1.2
		def.stun_add = 0.10
	if n > 6:
		def.stun_mult = maxf(0.5, pow(0.9, n - 6))
	if not def.on_ground:
		dtm.juggle += 1
		def.juggle_g = 1.0 + 0.1 * dtm.juggle
	else:
		def.juggle_g = 1.0
	def.splat_allowed = not dtm.splat_used
	def.bounce_allowed = not dtm.bounce_used
	dtm.combo_dmg += dmg
	def.take_hit(att, mv, dmg, dir)
	if melee and def.state == "hitstun":
		_juggle_physics(att, def, mv, dir)
	var fr: int = HITSTOP_F[clampi(tier, 0, 3)] + (3 if counter else 0)
	hitstop_frames(fr)
	def.hs_victim = true
	shake = minf(10.0, shake + dmg / 30.0)
	var scol: Color = mv.get("spark_color", att.color if att else Color.WHITE)
	var hopts := {"dir": int(dir), "counter": counter}
	if mv.has("word"):
		hopts["word"] = str(mv["word"])
	else:
		var wset := str(mv.get("word_set", att.word_set if att != null else ""))
		if wset != "":
			hopts["word_set"] = wset
	fx.hit(at, mini(3, tier + (1 if counter else 0)), scol, hopts)
	if mv.get("super", false) and t - last_impact > 0.5 and not mv.get("burst", false):
		impact(at, Color("ffd24a"))
	Sfx.play("hit%d" % clampi(tier, 1, 3))
	if counter:
		cnt("counter")
		if att and att.team == 0:
			announce("ann_counter", 6.0)
		stats["counters"] = int(stats["counters"]) + (1 if att and att.team == 0 else 0)
		Sfx.play("hit3", -6.0)
	elif punish:
		cnt("punish")
		fx.text_tag(at + Vector2(0, -34), "PUNISH!", Color("ffb030"))
	if guard_break:
		def.hit_flash = 0.15
	if att:
		add_meter(att.team, dmg * 0.1)
	add_meter(def.team, dmg * 0.05)
	if att and att.team == 0:
		var ms: Dictionary = Game.state.get("move_stats", {})
		ms[mv.get("name", "?")] = int(ms.get(mv.get("name", "?"), 0)) + 1
		Game.state["move_stats"] = ms
	if not mv.get("burst", false):
		if att and att.team == 0:
			stats["dmg_dealt"] = float(stats["dmg_dealt"]) + dmg
			stats["max_combo"] = maxi(int(stats["max_combo"]), n)
		if def.team == 0:
			stats["dmg_taken"] = float(stats["dmg_taken"]) + dmg
			stats["perfect"] = false
		if str(stats["first_hit"]) == "":
			stats["first_hit"] = "player" if (att and att.team == 0) else "enemy"
			if att and att.team == 0:
				fx.text_tag(at + Vector2(0, -50), "FIRST STRIKE!", Art.GOLD)
				announce("ann_firststrike")
	# launcher: enables jump-cancel + camera punch
	if melee and def.state == "hitstun" and att.is_launcher(mv):
		att.jc_ready = true
		cam_punch(def.position + Vector2(0, -50), 1.3, 0.3)
	if att:
		att.on_hit_landed(def, dmg, mv)
	if chits:
		chits.on_hit(att, def, dmg, mv)
	if mv.has("on_hit"):
		mv["on_hit"].call(def, dmg)
	def.on_hit_taken(att, dmg, mv)
	hit_landed.emit(att, def, dmg, mv)
	if def.hp <= 0.0:
		_ko(def)
	return dmg


## DBFZ-style juggle: launchers send the victim on a fixed arc; during an air combo lock each hit re-pops the victim
## (reduced gravity), the route ender (move.bounce) spikes them into a ground bounce. Capped by lock_hits / COMBO_CAP.
func _juggle_physics(att, def, mv: Dictionary, dir: float) -> void:
	if att.is_launcher(mv):
		def.vel = Vector2(dir * 70.0, -430.0)
		def.on_ground = false
		def.pending_knockdown = true
		def.juggle_g = 0.7
		def.stun = maxf(def.stun, 1.0)
		last_launched = def
		return
	if att.ac_i >= 1 and def.on_ground:
		def.vel.x *= 0.35  # route magnetism: ground route hits barely push, so the next step (launcher) still reaches
	if att.combo_lock <= 0.0 or att.combo_target != def or def.on_ground:
		return
	def.pending_knockdown = true
	if mv.get("bounce", false):
		def.vel = Vector2(dir * 50.0, 560.0)
		def.juggle_g = 1.0
		att.combo_lock = 0.0
		cam_punch(def.position + Vector2(0, -30), 1.45, 0.3)
		fx.word(def.position + Vector2(0, -60.0 * def.unit), "SLAM!", Color("ffd24a"), 30)
		shake_screen(6.0)
		return
	att.lock_hits += 1
	if att.lock_hits >= 5:
		att.combo_lock = 0.0
		return
	def.vel = Vector2(dir * 40.0, -210.0)
	def.juggle_g = 0.5
	def.stun = maxf(def.stun, 0.7)


func _apply_throw(att, def, mv: Dictionary, at: Vector2, dir: float) -> float:
	if def.is_boss:
		popup("IMMUNE", def.position + Vector2(0, -def.body.y - 10), Color("cccccc"), 10)
		return 0.0
	if not def.on_ground or def.state not in ["idle", "walk", "crouch", "blockstun", "dash", "run", "backdash", "attack"]:
		return 0.0
	# tech: heavy pressed within 8 frames
	if att != null and t - float(def.press_t.get("heavy", -9.0)) <= 8.0 / 60.0:
		for f in [att, def]:
			var sgn: float = -1.0 if f == att else 1.0
			f._end_move(false)
			f.state = "blockstun"
			f.state_t = 0.0
			f.stun = 0.3
			f.vel = Vector2(signf(f.position.x - (def.position.x if f == att else att.position.x)) * 260.0, 0.0)
		def.buffer.erase("heavy")
		popup("TECH!", def.position + Vector2(0, -def.body.y - 14), Color("60e0ff"), 14)
		fx.hit(at, 2, Color("60e0ff"), {"word": "TAK!"})
		hitstop_frames(8)
		data["tech_count"] = int(data.get("tech_count", 0)) + 1
		return 0.0
	var dtm: Team = teams[def.team]
	dtm.combo += 1
	var dmg: float = float(mv.get("dmg", 90.0)) * DMG_MULT * def.get_defense_mult() * (att.get_damage_mult(def) if att else 1.0)
	def.move = null
	if mv.get("back", false) and att:
		var side := -float(att.facing)
		def.position.x = clampf(att.position.x + side * 40.0, WALL_L + 20.0, WALL_R - 20.0)
		dir = side
		att.facing = -att.facing
	def.splat_allowed = false
	def.bounce_allowed = false
	def.juggle_g = 1.0
	def.take_hit(att, mv, dmg, dir)
	def.hs_victim = true
	hitstop_frames(10)
	shake_screen(4.0)
	fx.hit(at, 2, att.color if att else Color.WHITE, {"dir": int(dir)})
	Sfx.play("throw")
	Sfx.play("hit3", -3.0)
	popup("THROW!", def.position + Vector2(0, -def.body.y - 14), Color("ffe040"), 12)
	if att:
		add_meter(att.team, dmg * 0.1)
		att.on_hit_landed(def, dmg, mv)
		if att.team == 0:
			stats["dmg_dealt"] = float(stats["dmg_dealt"]) + dmg
			stats["max_combo"] = maxi(int(stats["max_combo"]), dtm.combo)
	if def.team == 0:
		stats["dmg_taken"] = float(stats["dmg_taken"]) + dmg
		stats["perfect"] = false
	if str(stats["first_hit"]) == "":
		stats["first_hit"] = "player" if (att and att.team == 0) else "enemy"
	def.on_hit_taken(att, dmg, mv)
	hit_landed.emit(att, def, dmg, mv)
	data["throw_count"] = int(data.get("throw_count", 0)) + 1
	if def.hp <= 0.0:
		_ko(def)
	return dmg


## fighter._phys calls this when a defender is splatted on a wall.
func on_wallsplat(def) -> void:
	var tm: Team = teams[def.team]
	tm.splat_used = true
	data["splat_count"] = int(data.get("splat_count", 0)) + 1
	fx.word(def.position + Vector2(0, -50.0 * def.unit), "DHADAAM!", Color("ffd24a"), 30)
	fx.shockwave(def.position)
	Sfx.play("wallsplat")
	if def.last_tier < 3 or transition_used or not _can_transition():
		return
	var to := _stage_transition(stage)
	if to == "" or to == stage:
		return
	transition_used = true
	change_stage(to, def)


func on_bounce(def) -> void:
	teams[def.team].bounce_used = true
	data["bounce_count"] = int(data.get("bounce_count", 0)) + 1
	dust(def.position, 10)
	shake_screen(5.0)
	hitstop_frames(5)
	Sfx.play("land")
	popup("BOUNCE!", def.position + Vector2(0, -def.body.y - 10), Color("ffe040"), 10)


func _can_transition() -> bool:
	for f in teams[1].members:
		if f.is_boss:
			return false
	return true


## Stage swap cinematic: hitstop, flash, wipe, swap platforms/art, reposition teams mid-stage.
## victim (optional) is the one smashed through the wall: +80 dmg, hard knockdown.
func change_stage(to: String, victim = null) -> void:
	if wipe_t > 0.0:
		return
	hitstop_frames(20)
	screen_flash(0.9, Color.WHITE)
	shake_screen(10.0)
	callout("THROUGH THE WALL!" if victim else "NEW AREA!", Art.GOLD, 1.4)
	if victim:
		announce("ann_wall")
	if victim:
		impact(victim.position + Vector2(0, -40.0 * victim.unit), Color("ffd24a"), 4)
		fx.crack(victim.position + Vector2(0, -40.0 * victim.unit))
		fx.word(victim.position + Vector2(0, -70.0 * victim.unit), "DHADAAM!", Color("ffd24a"), 36)
	wipe_t = 0.9
	wipe_swap = to
	wipe_victim = victim
	if victim:
		cam_punch(victim.position + Vector2(0, -40), 1.6, 0.4)


func _swap_stage(to: String, victim) -> void:
	stage = to
	platforms = Stages.platforms(stage)
	Stages.apply_light(stage, cfg.get("fear", false))
	for p in projectiles:
		if is_instance_valid(p):
			p.kill()
	projectiles.clear()
	_add_stage_objects()
	for tm in teams:
		var k := 0
		for f in tm.active:
			if f == victim:
				continue
			f.position = Vector2(230.0 - k * 45.0 if tm.idx == 0 else 410.0 + k * 45.0, FLOOR_Y)
			f.vel = Vector2.ZERO
			f.on_ground = true
			if f.state in ["hitstun", "jump", "airdash"]:
				f.state = "idle"
			k += 1
	if victim:
		var side: float = -1.0 if victim.team == 0 else 1.0
		victim.position = Vector2(320.0 + side * 130.0, FLOOR_Y)
		victim.vel = Vector2.ZERO
		victim.on_ground = true
		victim.hp -= 80.0
		victim.hit_flash = 0.2
		teams[victim.team].combo = 0
		if victim.hp <= 0.0:
			_ko(victim)
		else:
			victim.knockdown()
			victim.hard_kd = true
			victim.on_ground = true
			victim.vel = Vector2.ZERO
			victim.invuln = 0.0
	cnt("stage_change")


func _ko(def) -> void:
	if chits and chits.on_ko(def):
		return
	def.hp = 0.0
	def.die()
	hitstop = 0.4
	slowmo = 0.35
	slowmo_t = 1.0
	shake = 10.0
	cam_punch(def.position + Vector2(0, -30), 1.7, 1.0)
	Sfx.play("ko")
	Sfx.play("impact_boom", -3.0)
	_shot_later("ko", 0.9)
	if not def.is_minion and not def.is_assist:
		Sfx.voice("ann_ko", true)
	var stxt := "OUT"  # ABSENT is reserved for cutscenes / the player losing
	var scol := Art.RED
	if def.team == 1:  # cosmetic shop stamps (team 0 KOs stay ABSENT)
		if Game.has_upgrade("stamp_fullmarks"):
			stxt = "A+"
			scol = Art.GOLD
		elif Game.has_upgrade("stamp_ptm"):
			stxt = "PTM SUMMONED"
		elif Game.has_upgrade("stamp_absent"):
			scol = Color("7a1a4a")
	impact(def.position + Vector2(0, -30.0 * def.unit), Color("ff5040"), 4)
	add_fx({"type": "stamp", "target": def, "text": stxt, "life": 2.2, "col": scol})
	get_tree().create_timer(0.15).timeout.connect(func(): Sfx.play("stamp"))
	fighter_ko.emit(def)
	var tm: Team = teams[def.team]
	tm.active.erase(def)
	get_tree().create_timer(1.1, false).timeout.connect(func(): _replace(tm))


## Spawn an extra fighter mid-fight (minion waves, cameos). Joins active immediately.
func add_fighter(team_idx: int, spec, pos: Vector2, minion := true) -> Node2D:
	var f := make_fighter(spec)
	f.team = team_idx
	f.is_minion = minion
	f.hp = f.max_hp
	f.disp_hp = f.hp
	teams[team_idx].members.append(f)
	world.add_child(f)
	f.position = pos
	f.facing = -1 if pos.x > 320.0 else 1
	f.visible = true
	f.state = "idle"
	f.on_ground = pos.y >= FLOOR_Y
	teams[team_idx].active.append(f)
	f.setup_arena(self)
	return f


func _replace(tm: Team) -> void:
	if phase == "end":
		return
	if tm.members.filter(func(m): return m.hp > 0.0 and not m.is_minion).is_empty():
		_end(1 - tm.idx)
		return
	var alive := tm.members.filter(func(m): return m.hp > 0.0)
	if alive.is_empty():
		if tm.active.is_empty():
			_end(1 - tm.idx)
		return
	for m in alive:
		if tm.active.size() >= tm.max_active:
			break
		if m.state == "bench" and not m.is_minion:
			tm.active.append(m)
			var other = nearest_enemy(m)
			var x := 320.0 if other == null else clampf(other.position.x + (140.0 if other.position.x < 320.0 else -140.0), 60.0, 580.0)
			m.facing = 1 if tm.idx == 0 else -1
			m.enter_tag(x, false)
			callout(m.display_name + "!", m.color, 0.7)
	if tm.active.is_empty():
		# everyone left is mid-assist / leaving; pull the first one back
		var m = alive[0]
		tm.active.append(m)
		m.enter_tag(320.0, false)


func _time_over() -> void:
	var score := [0.0, 0.0]
	for i in 2:
		for m in teams[i].members:
			score[i] += m.hp / m.max_hp
	callout("TIME! THE BELL RANG!", Art.GOLD, 1.5)
	Sfx.voice("ann_time", true)
	_end(0 if score[0] >= score[1] else 1)


func _end(w: int) -> void:
	if phase == "end":
		return
	winner = w
	phase = "end"
	phase_t = 0.0
	callouts.clear()  # the K.O. banner owns the screen: no combat chatter piled on top of it
	callout_q.clear()
	if finish_text == "":
		callout(cfg.get("win_text", "PASSED!") if w == 0 else cfg.get("lose_text", "DETENTION!"), Art.GOLD if w == 0 else Art.RED, 2.4)
	if w == 0:
		Sfx.voice("ann_perfect" if bool(stats["perfect"]) else "ann_passed")
	else:
		Sfx.voice("ann_detention")


## Force an end (bosses with scripted endings use this). Scripted endings show text (or cfg.finish_text) instead of "K.O.!".
func finish(won: bool, text := "") -> void:
	finish_text = text if text != "" else str(cfg.get("finish_text", ""))
	_shot_later("finish", 1.0)
	_end(0 if won else 1)


func _send_result() -> void:
	result_sent = true
	var won := winner == 0
	print("FIGHT RESULT won=%s time_left=%.1f" % [won, time_left])
	if won:
		Game.state["max_hp_penalty"] = 0.0
	_dbg_print()
	stats["time"] = snappedf(float(stats["time"]), 0.1)
	stats["dmg_dealt"] = roundi(float(stats["dmg_dealt"]))
	stats["dmg_taken"] = roundi(float(stats["dmg_taken"]))
	stats["won"] = won
	Game.state["last_fight"] = stats.duplicate()
	if not params.has("on_done") and Game.has_method("award_fight"):  # story fight: marks / grade / level-ups
		var party: Array = []
		for m in teams[0].members:
			if not m.is_minion:
				party.append(m.id)
		award = Game.award_fight(stats.duplicate(), won, party)
		if dares != null:
			award = dares.reward(award)  # completed dare: double coins
	if _skip_ui():
		_dispatch_result()
		return
	result_ui = true
	result_t = 0.0
	hud.clear_banners()
	hud.visible = false
	cutin.play_result(stats.duplicate(), won, award)
	Game.event.emit("music", {"id": "victory" if won else "defeat"})
	_shot_later("result", 3.5)


func _dispatch_result() -> void:
	var won := winner == 0
	finished.emit(won)
	finished_stats.emit(won, stats.duplicate())
	if params.has("on_done"):
		var cb: Callable = params["on_done"]
		if cb.get_argument_count() >= 2:
			cb.call(won, stats.duplicate())
		else:
			cb.call(won)
	elif Game.mode == "story":
		if won:
			if not Chits.pick_after(params):  # CHITS: pick one slip, then the pick screen calls step_done
				Game.step_done({"won": true})
		else:
			Game.goto(Game.DETENTION if ResourceLoader.exists(Game.DETENTION) else Game.ARENA, {"retry": params} if ResourceLoader.exists(Game.DETENTION) else params)
	elif Game.cli.has("quit"):
		pass
	else:
		Game.goto(Game.TITLE if ResourceLoader.exists(Game.TITLE) else Game.ARENA, {} if ResourceLoader.exists(Game.TITLE) else params)


func _face() -> void:
	for f in field():
		if f.state in ["idle", "walk", "crouch", "run"]:
			var e = nearest_enemy(f)
			if e:
				var dx: float = e.position.x - f.position.x
				if absf(dx) > 4.0:
					f.facing = 1 if dx > 0 else -1


func _push_apart() -> void:
	var fs := []
	for f in field():
		if f.state not in ["ko", "leaving", "tag_in"] and f.wall_bound:
			fs.append(f)
	for i in fs.size():
		for j in range(i + 1, fs.size()):
			var a = fs[i]
			var b = fs[j]
			if a.team == b.team:
				continue
			var ra: Rect2 = a.hurtbox()
			var rb: Rect2 = b.hurtbox()
			if not ra.intersects(rb):
				continue
			var overlap := minf(ra.end.x, rb.end.x) - maxf(ra.position.x, rb.position.x)
			var s := 1.0 if a.position.x < b.position.x else -1.0
			a.position.x = clampf(a.position.x - s * overlap / 2.0, WALL_L + a.body.x / 2.0, WALL_R - a.body.x / 2.0)
			b.position.x = clampf(b.position.x + s * overlap / 2.0, WALL_L + b.body.x / 2.0, WALL_R - b.body.x / 2.0)


# ================================================================ gaze (Act 3+)
func _update_gaze(d: float) -> void:
	if not cfg.get("gaze", false):
		return
	if gaze["on"]:
		gaze["t"] -= d
		if gaze["t"] <= 0.0:
			_end_gaze()
	else:
		gaze["next"] -= d
		if gaze["next"] <= 0.0:
			gaze["on"] = true
			gaze["team"] = randi() % 2
			gaze["t"] = 5.0
			teams[gaze["team"]].gaze_locked = 5.0
			callout("THE INVIGILATOR WATCHES...", Color("ff5050"), 1.0)


## "thoda sa pyaar hua hai" low-HP theme when the player's point fighter drops under 25%.
func _low_hp_music() -> void:
	var tm: Team = teams[0]
	if tm.active.is_empty():
		return
	var low: bool = tm.active[0].hp < tm.active[0].max_hp * 0.25
	if low != bool(data.get("_lowhp", false)):
		data["_lowhp"] = low
		Game.event.emit("music", {"id": "lowhp" if low else music_id})


func _end_gaze() -> void:
	if gaze["team"] >= 0:
		teams[gaze["team"]].gaze_locked = 0.0
	gaze["on"] = false
	gaze["next"] = randf_range(8.0, 14.0)


# ================================================================ public API
func team_meter(i: int) -> float:
	return teams[i].meter


func add_meter(i: int, n: float) -> void:
	if n > 0.0 and not teams[i].active.is_empty():
		if teams[i].active[0].has_buff("backbencher"):
			n *= 2.0
		n *= teams[i].active[0].meter_gain
	teams[i].meter = clampf(teams[i].meter + n, 0.0, 300.0)


func spend_meter(i: int, n: float) -> bool:
	if teams[i].meter < n:
		return false
	teams[i].meter -= n
	return true


func add_projectile(p) -> void:
	p.arena = self
	if chits:
		chits.on_proj(p)
	projectiles.append(p)
	world.add_child(p)


## h: Node2D with update(arena, d). Draws itself; added under world.
func add_hazard(h) -> void:
	hazards.append(h)
	world.add_child(h)


## Something taunts: every enemy on field gets on_insulted.
func taunt(f) -> void:
	callout(f.display_name + ": " + ["OI!", "SCARED?", "MUMMA'S BOY!", "BACKBENCHER!", "COME ON!"].pick_random(), f.color, 0.7)
	for e in enemies_of(f):
		e.on_insulted(f)
	Game.event.emit("taunt", {"by": f.id, "team": f.team})


## Centre callouts: at most MAX_CALLOUTS on screen; extras wait briefly in a short queue (oldest dropped).
func callout(text: String, col := Color.WHITE, secs := 0.9) -> void:
	var last: Dictionary = data.get("_co_last", {})
	if t - float(last.get(text, -9.0)) < 1.5:
		return  # the same text never twice within 1.5 s
	last[text] = t
	data["_co_last"] = last
	callouts.clear()  # a new callout replaces the running one
	callout_q.clear()
	callouts.append({"text": text, "col": col, "t": secs, "t0": secs})


func super_flash(f, text: String) -> void:
	hitstop = maxf(hitstop, 0.6)  # the cut-in (0.55 s) plays during the freeze
	cam_punch(f.position + Vector2(0, -40.0 * f.unit), 1.6, 0.55)
	if f.team == 0:
		stats["supers"] = int(stats["supers"]) + 1
	var mv: Dictionary = f.move if f.move != null else {}
	data["super_user"] = f
	Sfx.voice("name_" + f.id if Sfx.voices.has("name_" + f.id) else "ann_dhishoom", true)
	var tag: String = str(mv.get("tagline", TAGLINES.get(f.id, GENERIC_TAGLINES[absi(f.id.hash()) % GENERIC_TAGLINES.size()])))
	hud.visible = false
	cutin.play_super(f.id, f.color, text, tag, f.team, Callable(), f.display_name)
	fx.ring(f.position + Vector2(0, -30), f.color)
	fx.shockwave(f.position)
	Sfx.play("super")


## Impact frame (flat silhouettes + speed lines): tier-3 connects, super connects, KO, wall-break.
func impact(pos: Vector2, col := Color.WHITE, frames := 3) -> void:
	last_impact = t
	impact_t = frames * 0.05 + 0.03
	fx.impact_frame(pos, col, frames)


func shake_screen(a: float) -> void:
	shake = minf(14.0, shake + a)


func screen_flash(a := 1.0, col := Color.WHITE) -> void:
	flash = a
	flash_col = col


func hitstop_frames(n: int) -> void:
	hitstop = maxf(hitstop, n / 60.0)


func spark(pos: Vector2, tier: int, col := Color.WHITE, dir := 1) -> void:
	fx.hit(pos, tier, col, {"dir": dir})


func dust(pos: Vector2, n := 8) -> void:
	fx.dust(pos, n, 0)


## Small world-space tag (counter / punish / tech labels). CLASH-style shouts become sound words.
func popup(text: String, pos: Vector2, col := Color.WHITE, _size := 10) -> void:
	if text in ["CLASH!", "THROW!"]:
		fx.word(pos, text, col, 26)
	else:
		fx.text_tag(pos, text, col)


func stamp(text: String, pos: Vector2, col := Art.RED, _life := 1.5, size := 16) -> void:
	fx.stamp(pos, text, col, size + 6)


## Generic fx: {"life": s, "pos": Vector2, "draw": Callable(canvas, fx, k)} (kit-drawn, world space) or a builtin type
## (spark dust stamp ring text crack) which is routed to fx.gd. k = 0..1 progress.
func add_fx(e: Dictionary) -> void:
	if not e.has("draw"):
		var p: Vector2 = e.get("pos", Vector2.ZERO)
		var col: Color = e.get("col", Color.WHITE)
		match e.get("type", ""):
			"spark":
				fx.hit(p, int(e.get("tier", 1)), col, {"dir": int(e.get("dir", 1))})
				return
			"dust":
				fx.dust(p, 1, 0)
				return
			"ring":
				fx.ring(p, col)
				return
			"crack":
				fx.crack(p, col)
				return
			"text":
				fx.text_tag(p, str(e.get("text", "")), col)
				return
			"stamp":
				fx.stamp(e["target"] if e.has("target") else p, str(e.get("text", "ABSENT")), col, 26)
				return
	e["age"] = 0.0
	if not e.has("life"):
		e["life"] = 0.5
	fx_list.append(e)


func _update_fx(d: float) -> void:
	for e in fx_list:
		e["age"] += d
	if not fx_list.is_empty():
		fx_list = fx_list.filter(func(e): return e["age"] < e["life"])


# ================================================================ drawing
func _draw_bg() -> void:
	if loading and Sprites.pending(_stage_png(stage)):
		bg.draw_rect(Rect2(-20, -20, W + 40, H + 40), Color("17121f"))  # a few dark frames instead of one frozen one
		return
	Stages.draw(bg, stage, t, self)
	if not spectators.is_empty():
		_draw_spectators()
	if darken > 0.0:
		bg.draw_rect(Rect2(-20, -20, W + 40, H + 40), Color(0, 0, 0.05, 0.75 * darken))


func _draw_spectators() -> void:
	var n := spectators.size()
	for i in n:
		var s: Dictionary = spectators[i]
		var x := 40.0 + i * (560.0 / maxf(1, n - 1))
		var mood: String = s.get("mood", "angry")
		var bounce := absf(sin(t * (8.0 if mood == "cheer" else 2.0) + i)) * (5.0 if mood == "cheer" else 1.0)
		Art.kid(bg, Vector2(x, 262 - bounce), s.get("color", Color("aa5555")), 1 if x < 320 else -1, "idle", t + i, 0.9,
			{"shirt": s.get("shirt", Color("6a6a8a")), "hair": Color("555555") if i % 2 else Art.HAIR})
		if s.has("say") and fmod(t + i * 1.3, 6.0) < 2.0:
			Art.text(bg, Vector2(x, 210 - bounce), s["say"], 8, Color.WHITE, 1)


func _draw_fx() -> void:
	for e in fx_list:
		if e.has("draw"):
			e["draw"].call(fx_node, e, e["age"] / e["life"])
	for sp in speech:
		_draw_balloon(sp)


## Speech balloon above a fighter's head (intro_line / win_line hooks), world space.
## Screen edges in WORLD space through the current camera (zoom + shake): (left x, right x, top y just under the HUD bars).
func screen_limits() -> Vector3:
	var z := maxf(0.01, world.scale.x)
	return Vector3((6.0 - world.position.x) / z, (634.0 - world.position.x) / z, (66.0 - world.position.y) / z)


func _draw_balloon(sp: Dictionary) -> void:
	var f = sp["f"]
	var age: float = float(sp["t0"]) - float(sp["t"])
	if age < float(sp["delay"]):
		return
	var c := fx_node
	var top: float = (f.rig_anchors.get("top", Vector2(0, -80)) as Vector2).y * f.unit
	var cx := clampf(f.position.x, 90.0, 550.0)
	var txt: String = sp["text"]
	var y: float = f.position.y + top - 22.0
	if float(sp["t"]) < 0.2:
		return  # no half-faded outline
	var lim := screen_limits()
	Ink.speech(c, f.position.x, y, txt, 1.0, lim.x, lim.y, f.position.x, "speech", 190.0, lim.z)


## HUD portrait: the character's bust (hurt when low on HP) cover-fit into the frame; initial as fallback.
func _portrait(c: CanvasItem, f, r: Rect2) -> void:
	var look = f.get_rig().look if f.has_method("get_rig") else {}
	var bid: String = str(look.get("bust", look.get("id", f.id)))
	var expr := "hurt" if f.hp < f.max_hp * 0.3 else "neutral"
	var tex: Texture2D = Sprites.bust(bid, expr)  # busts exist for every kit id (mobs/bosses too); falls back to f.id
	if tex == null and bid != f.id:
		tex = Sprites.bust(f.id, expr)
	if tex == null:
		Ink.letter(c, r.get_center() + Vector2(0, 13), f.display_name.substr(0, 1).to_upper(), 36, f.color.lerp(Color.WHITE, 0.2), {"kind": "display", "align": 1, "outline": 4.0, "skew": 0.15})
		return
	if c.texture_filter == CanvasItem.TEXTURE_FILTER_PARENT_NODE:
		c.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var ts := tex.get_size()
	var sw := minf(ts.x, ts.y * r.size.x / r.size.y)
	var sh := sw * r.size.y / r.size.x
	var src := Rect2((ts.x - sw) * 0.5, ts.y * 0.02, sw, sh)
	if f.team == 1:  # busts face right: mirror the right-hand portrait so it looks inward
		c.draw_set_transform(Vector2(r.end.x, r.position.y), 0.0, Vector2(-1, 1))
		c.draw_texture_rect_region(tex, Rect2(Vector2.ZERO, r.size), src, look.get("tint", Color.WHITE))
		c.draw_set_transform(Vector2.ZERO)
	else:
		c.draw_texture_rect_region(tex, r, src, look.get("tint", Color.WHITE))


func _draw_overlay() -> void:
	var c := overlay
	if fade_dur > 0.0:
		var fk := clampf((fade_t - fade_delay) / fade_dur, 0.0, 1.0)
		if fk > 0.0:
			c.draw_rect(Rect2(0, 0, W, H), Color(0.02, 0.015, 0.04, fk * fk * (3.0 - 2.0 * fk)))
	if wipe_t > 0.0:
		var wk := 1.0 - wipe_t / 0.9
		var cover := 1.0 - absf(wk - 0.5) * 2.0
		var sweep := W * clampf(wk * 2.0, 0.0, 1.0)
		c.draw_rect(Rect2(0, 0, W, H), Color(0.04, 0.03, 0.08, clampf(cover * 1.6, 0.0, 1.0)))
		c.draw_colored_polygon(PackedVector2Array([Vector2(sweep - 120.0, 0), Vector2(sweep + 40.0, 0), Vector2(sweep - 40.0, H), Vector2(sweep - 200.0, H)]), Color(1, 1, 1, 0.8 * (1.0 - wk)))
	if loading and load_t > 0.0:  # sprite preload card: comic "PERIOD n" + progress ruler
		var lk := clampf(load_t / 0.15, 0.0, 1.0)
		c.draw_rect(Rect2(0, 0, W, H), Color(Ink.INK, lk))
		Ink.halftone(c, Rect2(0, 0, W, H), Color(1, 1, 1, 0.08 * lk), 8.0, 0.4)
		var band := PackedVector2Array([Vector2(-20, 120), Vector2(W + 20, 104), Vector2(W + 20, 214), Vector2(-20, 230)])
		Ink.panel(c, band, Color("e0302a"), 4.0, 4.0, Color("fff1c9"))
		Ink.letter(c, Vector2(W * 0.5, 188), "PERIOD %d" % int(cfg.get("round", 1)), 64, Color.WHITE, {"kind": "display", "align": 1, "outline": 6.0, "skew": 0.2, "rot": -0.04, "shadow": Vector2(4, 4)})
		Ink.letter(c, Vector2(W * 0.5, 130), "SETTLE DOWN, CLASS", 12, Color("fff1c9"), {"kind": "label", "align": 1, "outline": 2.0, "rot": -0.04})
		Ink.bar_ruler(c, Rect2(190, 262, 260, 14), load_prog, load_prog, Color("ffd24a"))
		Ink.letter(c, Vector2(W * 0.5, 300), "OPENING BOOKS...", 11, Color(1, 1, 1, 0.8), {"kind": "label", "align": 1, "outline": 2.0})


