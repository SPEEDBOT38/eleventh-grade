extends Node2D
## SCHOOL MODE: the connected, explorable school (replaces corridor.gd). Side-view rooms linked by doors/stairs/hatches (layout.gd).
## params: roam step {"type":"roam","goal":{room,x,label,service?},"timer"?,"fear"?,"start"?} | {} (free roam) | {"resume":{...}} (return from arena/map/canteen).
## Controls: arrows move, UP jump/interact, DOWN crouch/hide, J strike/confirm, L field skill, U tag, P map.
## Debug CLI: --room= --x= --allrooms --allchars --party=a,b --insults=N --food=1 --autopilot --skilltest=<all|measure|...> --timer=N

const Art = preload("res://scripts/art/art.gd")
const Sprites = preload("res://scripts/art/sprites.gd")
const Stages = preload("res://scripts/art/stages.gd")
const Rooms = preload("res://scripts/world/rooms.gd")
const Cards = preload("res://scripts/world/cards.gd")
const UI = preload("res://scripts/world/ui.gd")
const Layout = preload("res://scripts/world/layout.gd")
const Gates = preload("res://scripts/world/gates.gd")
const Quests = preload("res://scripts/world/quests.gd")
const QuestRT = preload("res://scripts/world/quest_rt.gd")
const Paint = preload("res://scripts/world/paint.gd")
const WDraw = preload("res://scripts/world/wdraw.gd")
const Hud = preload("res://scripts/world/hud.gd")

const GRAV := 900.0
const FLOOR := 320.0
const JUNK_NAMES := ["BROKEN COMPASS", "DEAD CALCULATOR", "SINGLE EARPHONE", "HALF A GEOMETRY BOX", "FUSED BULB", "SUSPICIOUS WIRES",
	"TORN ATLAS", "MYSTERY SPRING", "CRACKED PROTRACTOR", "LAB COAT (ONE SLEEVE)"]
const FOODS := {"samosa": "SAMOSA", "juice": "MANGO JUICE", "paratha": "PARATHA"}
const CAUGHT_LINES := ["BETA... KITNE MARKS?", "SHARMA JI KA BETA SCORED 98%.", "YOUR REPORT CARD. DINNER TABLE. NOW.", "WE'LL TALK AT HOME.", "AND WHAT IS THIS 'FIGHT CLUB' ON THE NOTICE BOARD?"]
const SHOP := [
	{"name": "BROKEN SCALE", "price": 6, "id": "gear_scale", "desc": "JUNK. (SECRETLY: RULER REACH +20%)"},
	{"name": "DEAD CALCULATOR", "price": 10, "id": "gear_calc", "desc": "JUNK. (SECRETLY: SPECIALS +8% DMG)"},
	{"name": "HALF A COMPASS", "price": 8, "id": "gear_compass", "desc": "JUNK. (SECRETLY: +12% DEFENSE)"},
	{"name": "LEFT SHOE (NEW)", "price": 12, "id": "gear_shoe", "desc": "JUNK. (SECRETLY: +15% DASH SPEED)"},
	{"name": "MYSTERY TIFFIN", "price": 5, "food": "paratha", "desc": "FOOD. SMELLS. DON'T ASK."},
]
const LOOKS := {
	"hero": {"hair_style": "flat"}, "rage": {"hair_style": "spiky", "blazer": Color("5a3a2a")}, "sports": {"hair_style": "side", "badge": Color("ffd21f")},
	"tech": {"glasses": true}, "tycoon": {"wide": 1.35, "hair_style": "bald"}, "pen": {"hair_style": "side"}, "duster": {"hair_style": "spiky", "hair": Color("c8a860")},
	"circuit": {"hair_style": "bald"},
}
const ENEMY_LOOK := {
	"patrol": {"shirt": Color("e8e8f0"), "pants": Color("2a3a6a"), "hair_style": "flat", "badge": Color("e0302a"), "accent": Color("3a5ac0")},
	"loiter": {"shirt": Color("c04a4a"), "pants": Color("2a2a3a"), "hair_style": "spiky", "accent": Color("a02020")},
	"guard": {"shirt": Color("3a3a4a"), "pants": Color("1a1a24"), "hair_style": "side", "accent": Color("703030")},
	"junior": {"shirt": Color("a0c0e0"), "pants": Color("4a5a7a"), "hair_style": "flat", "accent": Color("50a0c0")},
}
const MAP_KEY := "taunt"
const AUTO_SPEED := 460.0

var params := {}
var R := {}
var rid := ""
var W := 1000.0
var t := 0.0
var t_room := 0.0
var px := 80.0
var py := FLOOR
var vx := 0.0
var vy := 0.0
var face := 1
var on_ground := true
var crouching := false
var hiding := false
var coyote := 0.0
var drop_t := 0.0
var cam := 0.0
var atk_t := 0.0
var stun := 0.0
var grace := 1.0
var shake := 0.0
var leader_i := 0
var last_safe := 80.0
var entry_x := 80.0
var world: Node2D
var tiles: Array = []
var ents: Node2D
var hud: Node2D
var gt
var qr
var lockers: Array = []
var enemies: Array = []
var parents: Array = []
var links: Array = []
var popups: Array = []
var dlg := {}
var overlay := ""
var ov_t := 0.0
var pending_link := {}
var fade_a := 0.0
var shop_cur := 0
var party_cur := 0
var party_picks: Array = []
var q := {}
var near := {}
var flash := 0.0
var enc := {}
var goal := {}
var fear := false
var timer_total := 0.0
var timer_left := 0.0
var bell_t := 0.0
var drone_t := 0.0
var autopilot := false
var human := false
var hum_t := 0.0
var hum_x := -999.0
var hum_told := false
var auto_ax := 0.0
var auto_stuck := 0.0
var auto_last := -1.0
var goal_done := false
var ppx := 60.0   # partner (follower) position
var ppy := FLOOR
var pvx := 0.0
var pface := 1
var fxl: Array = []   # world fx (locker smash dust, bursts...)
var title_t := 99.0   # room title card clock
var fps_acc := 0.0
var dbg_press := false
var dbg_jump := false
var dbg_talk := false
var fps_n := 0
var fps_tot := 0.0
var solo := false       # SOLO WALK (roam step "solo": true): Adi alone, no partner/enemies/quests/shop/insult HUD, quiet music
var dusk := false       # warm dusk tint over the world (the Friday walk)
var dark_l := 0.0       # solo: the lights are off for x < dark_l (walking right) ...
var dark_r := 99999.0   # ... or for x > dark_r (walking left): they switch off behind him
var count_disp := 412.0 # PRESENT count shown on the HUD (animates to Game.story_count(); the state is derived, this is only the display)
var count_snd := 0.0
var banter_i := 0       # walking banter (roam step "banter"): next line index
var banter_t := 0.0     # walking seconds since the last balloon
var banter_cur := {}    # {"who","text","age"}
var calm := true         # calm (stand/stroll) vs fight poses for the walkers; held >= 0.4 s so it never flickers
var calm_t := 0.0
var walk_d := 0.0        # distance walked (leader / partner): drives the stroll cycle so feet match ground speed
var pwalk_d := 0.0
const STRIDE := 24.0     # px of ground per stroll frame
var chase := false       # THE CHASE (roam step "chase": true): the dark walks up behind you, possessed parents inside it
var dark_x := -100.0     # the edge of the dark (everything left of it is dark)
var rush_t := 2.5        # seconds until the next rush
var rush_left := 0.0
var rush_n := 0
var hold_t := 0.0        # while hiding: the dark waits for 2 s
var hold_done := false
var chase_done := false
var ck_room := ""        # last pillar passed: caught -> restart there
var ck_x := 60.0
var call_i := 0
var call_t := 2.0
var call_cur := {}
var hb_t := 0.0
const CALLS := ["Beta.", "Come here, beta.", "We only want to talk.", "Show me the marks.", "Sharma ji's son got ninety-eight.", "We are not angry.", "We are just disappointed."]
var burst_n := 0
var burst_imgs: Array = []
var ev := {}             # optional walk surprise (roam step "event": plane | lockers | dare); ignoring it costs nothing
var extras: Array = []  # ambient students filling the halls while the count is high (no talk, no fights): STORY_V3 6.1
var crowd: Array = []   # extra walkers behind the partner (roam step "crowd")
var follow_gap := 42.0


func _exit_tree() -> void:
	Post.tone("none")


func can_pause() -> bool:
	return overlay == "" and dlg.is_empty()


# ================================================================ boot
func _ready() -> void:
	_cli_setup()
	if Game.cli.has("walkevent") and not Game.cli.has("room"):  # debug: --walkevent=plane|lockers|dare starts that walk
		var we: Array = {"plane": ["corridor_6a", 600], "lockers": ["chem_lab", 300], "dare": ["canteen", 250]}.get(str(Game.cli["walkevent"]), ["corridor_6a", 600])
		Game.cli["room"] = we[0]
		Game.cli["x"] = str(we[1])
		Game.state["party"] = ["hero", "rage"]
	solo = bool(params.get("solo", false))
	crowd = Array(params.get("crowd", [])).duplicate()
	if Game.cli.has("nocrowd"):  # debug: FPS isolation
		crowd = []
	follow_gap = float(params.get("follow_gap", 66.0))
	count_disp = float(Game.state.get("count_seen", Game.story_count()))
	dusk = bool(params.get("dusk", false))
	var walk_music := "school_tense" if int(Game.state.get("act", 1)) in [2, 3] else "school"
	if solo:
		walk_music = "alone"
	if bool(params.get("fear", false)):
		walk_music = "fear"
	Game.event.emit("music", {"id": str(params.get("music", walk_music))})  # a roam step may carry its own "music"
	if solo or Game.story_count() < 100:  # the emptier the school, the quieter it gets
		Music.duck(true)
	human = Game.cli.has("human")  # test player with a real player's inputs only: no teleporting, no skipping gates
	autopilot = Game.cli.has("autopilot") and not human
	goal = params.get("goal", {})
	fear = bool(params.get("fear", false))
	if params.has("timer") and fear:
		timer_total = float(params["timer"])
	elif Game.cli.has("timer"):
		timer_total = float(Game.cli["timer"])
		fear = true
	if timer_total > 0.0:
		timer_total *= Game.badge_mult("bell_time")  # badges: LATE-LATIF, PEON-JI'S NEPHEW
	chase = fear and bool(params.get("chase", false))
	if chase:
		timer_total = 1.0  # stub: only means "fear walk" to the draw code; the bell clock is gone
	timer_left = timer_total
	gt = Gates.new(self)
	qr = QuestRT.new(self)
	var ins_min: int = int(Game.badge_sum("insult_start"))
	if ins_min > 0:
		Game.state["insults"] = maxi(int(Game.state.get("insults", 0)), ins_min)
	if Game.cli.has("sim"):  # debug: fake held inputs, e.g. --sim=special,right
		for k in str(Game.cli["sim"]).split(","):
			gt.sim[k] = true
	world = Node2D.new()
	add_child(world)
	ents = Node2D.new()
	ents.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	ents.z_index = 5
	world.add_child(ents)
	ents.draw.connect(_draw_world)
	hud = Node2D.new()
	hud.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var hud_layer := CanvasLayer.new()  # >= 60: HUD stays clean of the Post tone (fear red push)
	hud_layer.layer = 60
	add_child(hud_layer)
	hud_layer.add_child(hud)
	hud.draw.connect(_draw_hud)
	var rs: Dictionary = params.get("resume", {})
	var room := "gate"
	var x := 80.0
	if not rs.is_empty():
		room = str(rs["room"])
		x = float(rs["x"])
		timer_left = float(rs.get("timer_left", timer_total))
		leader_i = int(rs.get("leader_i", 0))
	elif params.has("start") and not Game.cli.has("room"):  # (--room overrides a step's start: debug)
		room = str(params["start"]["room"])
		x = float(params["start"]["x"])
	elif Game.cli.has("room"):
		room = str(Game.cli["room"])
		x = float(Game.cli.get("x", Rooms.get_room(room).get("start", 80)))
	elif not Game.state.get("world", {}).is_empty():
		room = str(Game.state["world"]["room"])
		x = float(Game.state["world"]["x"])
	if not Rooms.has_room(room):
		room = "gate"
		x = 80.0
	_load_room(room, x)
	_warm_walkers()
	if rs.has("entry_x"):
		entry_x = float(rs["entry_x"])
	if params.has("toast"):
		_pop(str(params["toast"]), px, Art.GOLD, 3.0)
	if params.has("result"):
		qr.show_result(params["result"])
	if Game.cli.has("toasttest"):  # debug: show a sample fight-result toast
		qr.show_result({"marks": 59, "grade": "A", "level_ups": ["hero", "rage"], "coins": 6, "lines": ["WON THE FIGHT", "FAST: <30s", "COMBO x7", "NO DAMAGE"]})
	if Game.cli.has("skilltest"):
		_skilltest(str(Game.cli["skilltest"]))
	if Game.cli.has("uitest"):  # debug: exercise services/overlays headlessly
		_uitest()
	if Game.cli.has("questtest"):  # debug: auto-complete every quest (prints QUEST OK <id>)
		load("res://scripts/world/quest_test.gd").run(self)
	if Game.cli.has("enctest"):  # debug: launch a real fight and come back (win|lose)
		if params.has("result") or params.has("toast"):
			print("ENCTEST BACK IN SCHOOL: quests=", Game.state["quests"], " pen_wins=", Game.state["pen_wins"], " result=", params.get("result", {}), " toast=", params.get("toast", ""), " marks=", Game.state["marks"], " coins=", Game.state["coins"], " beaten=", Game.is_beaten("mob_enc_test"), " flag=", Game.flag("enc_test_won"))
			get_tree().quit()
		else:
			_enc_test(str(Game.cli["enctest"]))


func _cli_setup() -> void:
	var c: Dictionary = Game.cli
	if c.has("allrooms"):
		for id in Rooms.ROOMS:
			if not Game.state["rooms"].has(id):
				Game.state["rooms"].append(id)
	if c.has("allchars"):
		for ch in Game.CHARS:
			if not Game.state["roster"].has(ch):
				Game.state["roster"].append(ch)
	if c.has("party"):
		var p: Array = Array(str(c["party"]).split(","))
		for ch in p:
			if not Game.state["roster"].has(ch):
				Game.state["roster"].append(ch)
		Game.state["party"] = p
	if c.has("insults"):
		Game.state["insults"] = int(c["insults"])
	if c.has("food"):
		Game.state["items"] = ["samosa", "paratha", "juice"]
	if c.has("act"):
		Game.state["act"] = int(c["act"])
	if c.has("marks"):  # debug: --marks=N gives every character N marks
		for ch in Game.CHARS:
			Game.state["marks"][ch] = int(c["marks"])
	if c.has("allcards"):
		for cd in Cards.LIST:
			Cards.grant(cd["id"])
	if c.has("badges"):
		Game.state["badges"] = Array(str(c["badges"]).split(","))
	if c.has("qstart"):  # debug: --qstart=proxy,cctv
		for qid in str(c["qstart"]).split(","):
			Quests.start(qid)


func _merge(id: String) -> Dictionary:
	var base: Dictionary = Rooms.get_room(id).duplicate(true)
	var ex: Dictionary = Layout.room_extra(id)
	var pl: Array = base.get("platforms", []).duplicate()
	pl.append_array(ex.get("plats", []))
	base["plats"] = pl
	if ex.has("lockers"):
		base["lockers"] = ex["lockers"]
	if ex.has("mobs"):
		base["mobs"] = ex["mobs"]
	base["gates"] = ex.get("gates", [])
	var npcs: Array = base.get("npcs", []).duplicate(true)
	npcs.append_array(ex.get("npcs_add", []))
	base["npcs"] = npcs
	if not solo:
		npcs = _thin(npcs)
		if id == "corridor_6a":
			npcs.append_array(_name_lockers())
		base["npcs"] = npcs
	if chase:  # nothing but the corridor, the pillars and the dark
		base["npcs"] = []
		base["lockers"] = []
		base["mobs"] = []
		base["gates"] = []
		for k in ["pickups", "cards"]:
			base.erase(k)
	if solo:  # nothing to fight, loot or buy: only the step's own one-line interactables
		base["npcs"] = params.get("npcs", []).filter(func(n): return str(n.get("room", "")) == id)
		for k in ["lockers", "mobs", "gates", "pickups", "cards", "hazards", "pendulums", "queue"]:
			base.erase(k)
		base["lockers"] = []
		base["mobs"] = []
		base["gates"] = []
	return base


## STORY_V3 6.1: ambient students/staff (kid/teacher NPCs with no job) vanish with the count, by a stable hash so the same person stays gone.
func _thin(npcs: Array) -> Array:
	var frac := clampf(float(Game.story_count()) / 412.0, 0.0, 1.0)
	var out: Array = []
	for n in npcs:
		var ambient: bool = str(n.get("kind", "")) in ["kid", "teacher"] and not n.has("act") and not n.has("q")
		if ambient and float(absi((str(n["name"]) + rid).hash()) % 1000) / 1000.0 >= frac:
			continue
		out.append(n)
	return out


## The halls are FULL at 400, half full at 200, empty below 60. Same people stay (stable hash); reuses the existing npc sprites.
func _build_extras() -> void:
	extras = []
	var cnt := Game.story_count()
	if solo or timer_total > 0.0 or cnt < 60 or Game.cli.has("noextras"):
		return
	var frac := clampf(float(cnt) / 412.0, 0.0, 1.0)
	var slots := int(W / 72.0)
	for k in slots:
		var h := absi(("%s#%d" % [rid, k]).hash())
		if float(h % 1000) / 1000.0 >= frac:
			continue
		var x := (float(k) + 0.5) * W / float(slots) + float((h / 7) % 41) - 20.0
		var near_thing := false
		for l in links:
			if absf(float(l["x"]) - x) < 55.0:
				near_thing = true
		for n in R.get("npcs", []):
			if absf(float(n["x"]) - x) < 50.0:
				near_thing = true
		if near_thing or x < 60.0 or x > W - 60.0:
			continue
		var kind := "teacher" if h % 9 == 0 else "kid"
		extras.append({"x": x, "key": "ex:%s:%d" % [rid, k], "look": Paint.npc_look("EXTRA%s%d" % [rid, k], kind), "face": 1 if (h / 3) % 2 == 0 else -1, "ph": float(h % 100) / 100.0})


## Bunty's, Aarav's, Ira's and Vikram's lockers (corridor_6a): readable, faded once they are stamped, back after their roll call.
func _name_lockers() -> Array:
	var st := int(Game.state["step"])
	var C = load(Game.CAMPAIGN)
	var out: Array = []
	for L in [["BUNTY", 400, "a1_absent", "a4_bunty"], ["AARAV", 850, "a1_glow", "a4_topper"], ["IRA", 1000, "a1_glow", "a4_topper"], ["VIKRAM", 1650, "a1_ruler", "a4_chairs"]]:
		var gone: bool = C.passed(L[2], st) and not C.passed(L[3], st)
		out.append({"x": float(L[1]), "name": "LOCKER" if gone else "%s'S LOCKER" % L[0], "kind": "plate", "plate": "" if gone else L[0], "say": ["The paint is still wet where a name used to be."] if gone else [L[0]]})
	return out


func _load_room(id: String, x: float) -> void:
	rid = id
	R = _merge(id)
	W = float(R["width"])
	for tl in tiles:
		tl.queue_free()
	tiles = []
	var tl := Node2D.new()
	tl.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var room_id := id
	var room_w := W
	tl.draw.connect(func(): Paint.draw_room(tl, room_id, room_w))
	world.add_child(tl)
	world.move_child(tl, 0)
	tiles.append(tl)
	links = Paint.snap_links(id, W, Layout.links_of(id))
	for l in links:  # arrive at the (snapped) painted door of the other room
		var ow := float(Rooms.get_room(str(l["to"]))["width"])
		for ol in Paint.snap_links(str(l["to"]), ow, Layout.links_of(str(l["to"]))):
			if str(ol["to"]) == id and absf(float(ol["ox"]) - float(l["tx"])) < 1.0:
				l["tx"] = float(ol["x"])
				break
	lockers = []
	for i in R.get("lockers", []).size():
		var l: Array = R["lockers"][i]
		var key := "lk_%s_%d" % [rid, i]
		lockers.append({"x": float(l[0]), "loot": l[1], "hp": 2, "shake": 0.0, "key": key, "dead": Game.flag(key)})
	_build_extras()
	q = {}
	if R.has("queue"):
		var qq: Dictionary = R["queue"]
		q = {"left": int(qq["n"]), "tail": float(qq["cooler"]) - 50.0 * (int(qq["n"]) + 1), "cooler": float(qq["cooler"]), "t": 0.0, "done": Game.flag("cooler_done")}
	gt.setup(R)
	_spawn_enemies()
	qr.rebuild()
	parents = []
	if fear:
		if not R.has("hides") or R["hides"].is_empty():
			var hs: Array = []
			for hx in range(300, int(W) - 200, 450):
				hs.append(hx)
			R["hides"] = hs
		if chase:
			R["hides"] = {"corridor_6a": [700, 1500, 2300], "corridor_11": [1000, 1500]}.get(id, [])
			dark_x = x - 160.0
			hold_t = 0.0
			hold_done = false
			if ck_room == "":
				ck_room = id
				ck_x = x
			for i in 5:
				parents.append({"home": i, "x": dark_x - 40.0 - i * 55.0, "off": 40.0 + i * 55.0, "dir": 1, "pause": 0.0, "alert": 0.0, "out": 0.0})
		var n := 0 if chase else maxi(2, int(W / 650.0))
		for i in n:
			parents.append({"home": W * (i + 0.8) / (n + 0.3), "x": W * (i + 0.8) / (n + 0.3), "dir": 1 if i % 2 == 0 else -1, "pause": 0.0, "alert": 0.0})
	dark_l = 0.0
	dark_r = 99999.0
	px = clampf(x, 20.0, W - 20.0)
	py = FLOOR
	vx = 0.0
	vy = 0.0
	hiding = false
	entry_x = px
	last_safe = px
	cam = clampf(px - 320.0, 0.0, maxf(0.0, W - 640.0))
	grace = 1.2
	t_room = 0.0
	Game.trim_art()
	ppx = px - face * 40.0
	ppy = FLOOR
	pvx = 0.0
	pface = face
	fxl = []
	title_t = 0.0
	Post.tone("comedy" if fear else "none")  # fear look is composed in-world (wdraw.dark / hud.fear_edges), not the red full-screen tone
	Game.set_world(rid, px)
	Game.event.emit("room_enter", {"room": rid})


func _spawn_enemies() -> void:
	enemies = []
	if bool(params.get("peace", false)) or fear:  # fear walks: the parents are the only danger (no student mobs to "fight children")
		return
	for m in R.get("mobs", []):
		var key := "mob_%s_%s" % [rid, m["id"]]
		if Game.is_beaten(key):
			continue
		var cfg: Dictionary = Game.fight_config(str(m["fight"]))
		var n := clampi(cfg.get("team1", []).size(), 2, 3)
		var ai: String = Layout.ENEMY_AI.get(m["fight"], "loiter")
		enemies.append({"key": key, "fight": m["fight"], "x": float(m["x"]), "home": float(m["x"]), "dir": -1, "ai": ai, "n": n, "ids": Layout.mob_ids(cfg),
			"alert": 0.0, "chase": false, "pause": 0.0, "dead": false, "range": 130.0})


# ================================================================ helpers
func leader() -> String:
	if solo:
		return "hero"
	var p: Array = Game.state.get("party", ["hero", "rage"])
	return str(p[leader_i % p.size()])


func held(a: String) -> bool:
	return gt.held(a)


func plats() -> Array:
	var out: Array = R.get("plats", []).duplicate()
	for l in lockers:
		if not l["dead"]:
			out.append(Rect2(l["x"] - 16.0, 262.0, 32.0, 5.0))
	return out


func all_plats() -> Array:
	return plats()


func lit_left() -> float:
	if chase:
		return dark_x
	if timer_total <= 0.0:
		return -100.0
	return -300.0 + (W + 380.0) * (1.0 - timer_left / timer_total)


func in_dark(x: float) -> bool:
	return timer_total > 0.0 and x < lit_left()


func _pop(s: String, x: float, col := Color.WHITE, life := 1.6) -> void:
	popups.append({"s": s, "x": x, "y": py - 70.0 - (popups.size() % 3) * 11.0, "age": 0.0, "life": life, "col": col})


static func apply_give(spec: String) -> String:
	var kv := spec.split(":", true, 1)
	var v: String = kv[1] if kv.size() > 1 else ""
	match kv[0]:
		"coins":
			var n: int = Game.coin_gain(int(v))
			Game.state["coins"] += n
			return "+%d COINS" % n
		"marks":
			var mm: int = int(round(float(v) * Game.badge_mult("marks")))
			for pid in Game.state.get("party", []):
				Game.add_marks(str(pid), mm)
			return "+%d MARKS" % mm
		"chem":
			var ab: PackedStringArray = v.split(",")
			Game.add_chem(ab[0], ab[1], 1)
			return "CHEMISTRY UP: %s + %s" % [Game.NAMES.get(ab[0], ab[0]), Game.NAMES.get(ab[1], ab[1])]
		"junk":
			Game.state["junk"] += int(v)
			return "+%s JUNK" % v
		"card":
			if load("res://scripts/world/cards.gd").grant(v):
				return "CARD GET: " + str(load("res://scripts/world/cards.gd").info(v).get("name", v))
			return "DUPLICATE CARD. (YOU ALREADY HAVE IT.)"
		"item":
			Game.state["items"].append(v)
			return "GOT: " + v.to_upper()
		"flag":
			Game.state["flags"][v] = true
			return ""
	return ""


# ================================================================ main loop
func _process(d: float) -> void:
	t += d
	t_room += d
	ov_t += d
	flash = maxf(0.0, flash - d)
	shake = maxf(0.0, shake - d)
	grace = maxf(0.0, grace - d)
	match overlay:
		"caught":
			if ov_t > (0.6 if autopilot else 4.4):
				if chase:  # restart at the last pillar passed, never from the beginning
					if ck_room != rid:
						_load_room(ck_room, ck_x)
					px = ck_x
					dark_x = px - 160.0
					hold_done = false
					hold_t = 0.0
					rush_t = 3.0
					rush_left = 0.0
					for p in parents:
						p["x"] = dark_x - float(p["off"])
				else:
					px = entry_x
				timer_left = timer_total
				hiding = false
				overlay = ""
				cam = clampf(px - 320.0, 0.0, maxf(0.0, W - 640.0))
			_redraw()
			return
		"encounter":
			if ov_t > 0.9:
				_launch()
			_redraw()
			return
		"fade":
			_fade_tick()
			_redraw()
			return
		"launched":
			return
	if overlay == "queue":
		_queue_tick(d)
	_timer_tick(d)
	if autopilot and overlay == "" and dlg.is_empty():
		_auto(d)
	if human:
		_human(d)
	if Game.cli.has("press") and not dbg_press and t_room > float(Game.cli["press"]):  # debug: tap the field-skill button after N s
		dbg_press = true
		gt.special_pressed()
	if Game.cli.has("fxloop") and fmod(t_room, 0.9) < d:  # debug: loop every field-skill fx in front of the player
		for k in ["blast", "smoke", "chalk", "tburst", "shock", "ring"]:
			fxl.append({"k": k, "p": Vector2(px + face * (70.0 + ["blast", "smoke", "chalk", "tburst", "shock", "ring"].find(k) * 38.0 - 40.0), py - 60.0), "age": 0.0, "life": 0.67, "size": 60.0})
		fxl.append({"k": "arc", "p": Vector2(px, py - 70.0), "to": Vector2(px + 120.0, py - 60.0), "age": 0.0, "life": 1.0, "icon": "samosa"})
	if Game.cli.has("talk") and not dbg_talk and t_room > 1.0:  # debug: talk to NPC index N at 4 s
		dbg_talk = true
		_npc_act(int(Game.cli["talk"]))
	if Game.cli.has("jump") and not dbg_jump and t_room > float(Game.cli["jump"]):  # debug: jump after N s
		dbg_jump = true
		_jump()
	gt.tick(d)
	qr.tick(d)
	_move(d)
	if solo:
		if entry_x <= W * 0.5:
			dark_l = maxf(dark_l, px - 230.0)
		else:
			dark_r = minf(dark_r, px + 230.0)
	_parents_tick(d)
	_enemies_tick(d)
	_npc_wander(d)
	_hazards_tick(d)
	_pickups()
	_goal_check()
	_find_near()
	if autopilot and not dlg.is_empty():
		_dlg_skip()
	for p in popups:
		p["age"] += d
		p["y"] -= 12.0 * d
	popups = popups.filter(func(p): return p["age"] < p["life"])
	for l in lockers:
		l["shake"] = maxf(0.0, l["shake"] - d)
	atk_t = maxf(0.0, atk_t - d)
	stun = maxf(0.0, stun - d)
	_partner_tick(d)
	_warm_tick()
	_count_tick(d)
	_banter_tick(d)
	_calm_tick(d)
	_ev_tick(d)
	if Game.cli.has("tshots"):  # debug: --tshots=2,6,10 saves shots/tshot_<n>.png at those scene seconds
		for ts in str(Game.cli["tshots"]).split(","):
			if t_room >= float(ts) and not Game.state["flags"].has("tshot_" + ts):
				Game.state["flags"]["tshot_" + ts] = true
				get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://shots/tshot_%s.png" % ts))
	if Game.cli.has("burst") and burst_n < 8 and t_room > float(Game.cli["burst"]) + burst_n * 0.05:  # debug: 8 consecutive frames, 0.05 s apart
		burst_imgs.append(get_viewport().get_texture().get_image())  # kept in memory: saving a PNG per frame would stretch the 0.05 s spacing
		burst_n += 1
		if burst_n == 8:
			for bi in 8:
				burst_imgs[bi].save_png(ProjectSettings.globalize_path("res://shots/burst_%d.png" % bi))
	title_t += d
	for f in fxl:
		f["age"] += d
	fxl = fxl.filter(func(f): return f["age"] < f["life"])
	var fx_x: float = gt.drone_pos.x if gt.drone_on else px
	var target := clampf(fx_x - 320.0 + face * 50.0, 0.0, maxf(0.0, W - 640.0))
	cam += (target - cam) * minf(1.0, d * 7.0)
	var sh := Vector2(sin(t * 80.0), cos(t * 67.0)) * 3.0 * minf(shake, 0.3) if shake > 0.0 else Vector2.ZERO
	world.position = Vector2(-round(cam), 0) + sh
	_redraw()


func _partner_tick(d: float) -> void:
	var want: float = px - face * follow_gap
	var dx: float = want - ppx
	pvx = dx * minf(1.0, d * 4.0) / maxf(d, 0.001)
	ppx += dx * minf(1.0, d * 4.0)
	if absf(dx) > 70.0:
		pface = 1 if dx > 0.0 else -1
	elif absf(dx) < 20.0:
		pface = face
	var gy: float = FLOOR
	for pl in plats():
		var r: Rect2 = pl
		if ppx > r.position.x - 4.0 and ppx < r.end.x + 4.0 and absf(r.position.y - py) < 3.0:
			gy = r.position.y
	if on_ground:
		ppy = move_toward(ppy, gy, 420.0 * d)
	else:
		ppy = move_toward(ppy, minf(py + 6.0, FLOOR), 300.0 * d)
	if absf(ppx - px) > 260.0:
		ppx = px - face * 60.0
	if Game.cli.has("fps"):
		fps_n += 1
		fps_tot += d
		fps_acc += d
		if fps_acc >= 2.0:
			print("FPS ", rid, " avg_ms=", snappedf(fps_tot / fps_n * 1000.0, 0.01), " frames=", fps_n)
			fps_acc = 0.0
			fps_n = 0
			fps_tot = 0.0


## The PRESENT count falls (or climbs) on screen towards the value the campaign step says, with a pen-scratch tick.
func _warm_tick() -> void:
	Sprites.warm_pump()


func _warm_walkers() -> void:
	var ids: Array = Game.state.get("party", []).duplicate()
	for cid in crowd:
		if not ids.has(cid):
			ids.append(cid)
	for id in ids:
		for fr in ["idle", "stand", "stroll1", "stroll2", "stroll3", "stroll4", "walk1", "walk2", "walk3", "walk4"]:
			Sprites.warm(id, fr)  # decoded on worker threads; was 3 main-thread decodes per frame = 10-30 ms frames


func _count_tick(d: float) -> void:
	var target := float(Game.story_count())
	if is_equal_approx(count_disp, target):
		Game.state["count_seen"] = int(target)
		return
	var spd: float = maxf(14.0, absf(target - count_disp) / 3.0)
	count_disp = move_toward(count_disp, target, spd * d)
	count_snd -= d
	if count_snd <= 0.0:
		count_snd = 0.07
		Sfx.play("talk", -10.0, 1.7)
	Game.state["count_seen"] = int(count_disp)


func _calm_tick(d: float) -> void:
	var threat: bool = timer_total > 0.0 or atk_t > 0.0 or stun > 0.0 or gt.drone_on or gt.sprinting()
	for e in enemies:
		if not e["dead"] and absf(float(e["x"]) - px) < 320.0:
			threat = true
	calm_t += d
	if (not threat) != calm and calm_t >= 0.4:
		calm = not threat
		calm_t = 0.0
	walk_d += absf(vx) * d
	pwalk_d += absf(pvx) * d


## SURPRISES ON WALKS (FUN_PASS D): one optional event per walk, under 15 s, never during banter/dialogue, never on solo/peace/fear walks.
func _ev_tick(d: float) -> void:
	var kind := str(Game.cli.get("walkevent", params.get("event", Game.cli.get("event", ""))))
	if kind == "" or solo or bool(params.get("peace", false)) or fear or Game.cli.has("noevent"):
		return
	var forced: bool = Game.cli.has("event") or Game.cli.has("walkevent")
	if ev.is_empty():
		if (Game.flag("ev_%s_%d" % [kind, int(Game.state["step"])]) and not forced) or (autopilot and not forced):  # once per walk step, not once per game
			return
		if t_room < 1.5 or not banter_cur.is_empty() or overlay != "" or not dlg.is_empty() or hiding or stun > 0.0 or W < 1000.0 or px < 200.0 or px > W - 450.0:
			return
		_ev_start(kind)
		return
	ev["age"] += d
	if ev["room"] != rid or ev["age"] > 14.0:
		_ev_end()
		return
	match ev["kind"]:
		"plane":
			ev["x"] += ev["dir"] * 120.0 * d
			ev["y"] = FLOOR - 80.0 + sin(ev["age"] * 4.0) * 16.0
			if ev["x"] < 30.0 or ev["x"] > W - 30.0:
				_ev_end()
			elif absf(px - ev["x"]) < 28.0:
				var n := Game.coin_gain(6)
				Game.state["coins"] += n
				Sfx.play("coin")
				_pop("CAUGHT THE PAPER PLANE! +%d COINS. NOTE: 'I WAS HERE FIRST. - THE PLANE'" % n, px, Art.GOLD, 3.0)
				_ev_end()
		"lockers":
			ev["rat"] -= d
			if ev["rat"] <= 0.0:
				ev["rat"] = 1.1
				lockers[ev["right"]]["shake"] = 0.3
				Sfx.play("hit2", -16.0, 0.6)
			if lockers[ev["right"]]["dead"]:
				_ev_end()
		"dare":
			ev["left"] -= d
			if absf(px - ev["tx"]) < 24.0:
				var n2 := Game.coin_gain(10)
				Game.state["coins"] += n2
				Sfx.play("coin")
				_pop("JUNIOR: ...FINE. TAKE IT. (+%d COINS)" % n2, ev["jx"], Art.GOLD, 3.0)
				_ev_end()
			elif ev["left"] <= 0.0:
				_pop("JUNIOR: TOLD YOU.", ev["jx"], Art.CREAM, 2.5)
				_ev_end()


func _ev_start(kind: String) -> void:
	var dr := face if (px + face * 700.0 > 0.0 and px + face * 700.0 < W) else -face
	ev = {"kind": kind, "room": rid, "age": 0.0, "dir": dr}
	match kind:
		"plane":
			ev["x"] = clampf(px + dr * 220.0, 60.0, W - 60.0)
			ev["y"] = FLOOR - 80.0
		"lockers":
			var x0 := clampf(px + dr * 280.0, 120.0, W - 360.0)
			var ri := int(absi(rid.hash()) % 3)
			ev["right"] = lockers.size() + ri
			for i in 3:
				lockers.append({"x": x0 + i * 110.0, "loot": "ev_coins" if i == ri else "sock", "hp": 2, "shake": 0.0, "key": "ev_lk_%s_%d" % [rid, i], "dead": false})
			ev["rat"] = 0.2
			_pop("SOMETHING IS RATTLING IN ONE OF THOSE LOCKERS.", px, Art.CREAM, 3.0)
		"dare":
			ev["jx"] = clampf(px + dr * 140.0, 80.0, W - 80.0)
			ev["tx"] = clampf(float(ev["jx"]) + dr * 520.0, 80.0, W - 80.0)
			ev["left"] = 6.5
			_pop("JUNIOR: BET YOU CAN'T REACH THAT PILLAR BEFORE MY TOP STOPS.", ev["jx"], Art.CREAM, 3.5)
	Game.state["flags"]["ev_%s_%d" % [kind, int(Game.state["step"])]] = true


func _ev_end() -> void:
	ev = {}


func _party_has(id: String) -> bool:
	if id == "duster_spirit":
		id = "duster"
	if solo:
		return false
	return Game.state.get("party", []).has(id) or crowd.has(id)


## Walking banter: one small balloon at a time while the player walks and nothing else is going on.
func _banter_tick(d: float) -> void:
	var lines: Array = params.get("banter", [])
	if not banter_cur.is_empty():
		banter_cur["age"] += d
		if banter_cur["age"] > 3.4:
			banter_cur = {}
			banter_t = 0.0
		return
	if lines.is_empty() or solo or overlay != "" or not dlg.is_empty() or hiding or gt.drone_on or stun > 0.0 or (timer_total > 0.0 and in_dark(px)):
		return
	if absf(vx) > 20.0 or autopilot:
		banter_t += d
	var first := banter_i == 0
	if banter_t < (1.6 if first else 4.5):
		return
	while banter_i < lines.size() and not _party_has(str(lines[banter_i][0])):
		banter_i += 1  # a speaker who is not in the party is skipped
	if banter_i >= lines.size():
		return
	banter_cur = {"who": str(lines[banter_i][0]), "text": str(lines[banter_i][1]), "age": 0.0}
	banter_i += 1
	banter_t = 0.0


## World x of a walker: the leader, the partner, or one of the crowd behind them.
func walker_x(id: String) -> float:
	if id == "duster_spirit":
		id = "duster"
	if id == leader():
		return px
	var party: Array = Game.state.get("party", [])
	if party.size() > 1 and id == str(party[(leader_i + 1) % party.size()]):
		return ppx
	var k := crowd.find(id)
	return ppx - pface * 62.0 * float(k + 1) if k >= 0 else px


func _redraw() -> void:
	ents.queue_redraw()
	hud.queue_redraw()


func _timer_tick(d: float) -> void:
	if timer_total <= 0.0 or overlay == "shop" or overlay == "party" or chase:
		return
	var was := timer_left
	timer_left = maxf(0.0, timer_left - d)
	if was > 0.0 and timer_left <= 0.0:
		_pop("THE BELL HAS ENDED. PARENTS ARE EVERYWHERE.", px, Art.RED, 3.0)
	bell_t -= d
	if bell_t <= 0.0 and timer_left > 0.0:
		bell_t = 1.3
		if not Game.bell_muted():
			Sfx.play("bell", -9.0)
	if in_dark(px):
		drone_t -= d
		if drone_t <= 0.0:
			drone_t = 0.6
			Sfx.play("land", -12.0, 0.4)


func _frozen() -> bool:
	return not dlg.is_empty() or overlay != "" or stun > 0.0 or gt.drone_on


func _move(d: float) -> void:
	var ax := 0.0
	var frozen := _frozen()
	if autopilot:
		ax = auto_ax
	elif not frozen:
		ax = float(held("right")) - float(held("left"))
	crouching = on_ground and held("down") and not frozen and not autopilot
	if hiding and absf(ax) > 0.3:
		hiding = false
	if hiding:
		ax = 0.0
	var sprint: bool = gt.sprinting() and not crouching
	var spd := 160.0
	if leader() == "sports":
		spd = 175.0
		if sprint:
			spd = 380.0
	if crouching:
		spd = 55.0
	if autopilot:
		spd = AUTO_SPEED
	var accel := (1500.0 if on_ground else 700.0) * (2.0 if sprint else 1.0)
	if stun > 0.0:
		vx = move_toward(vx, 0.0, 600.0 * d)
	else:
		vx = move_toward(vx, ax * spd, accel * d)
	if absf(ax) > 0.1 and stun <= 0.0:
		face = 1 if ax > 0.0 else -1
	var want: float = px + vx * d
	var nx: float = clampf(gt.clamp_move(px, want), 20.0, W - 20.0)
	if absf(nx - want) > 0.01:
		vx = 0.0
	px = nx
	var g := GRAV
	if vy < 0.0 and not held("up") and not autopilot and stun <= 0.0:
		g *= 2.4  # variable jump height
	if gt.slam:
		g = 0.0
	vy += g * d
	var prev := py
	py += vy * d
	var landed := false
	var pit: Dictionary = gt.pit_at(px)
	if py >= FLOOR and pit.is_empty():
		py = FLOOR
		landed = true
	elif vy >= 0.0:
		for pl in plats():
			var r: Rect2 = pl
			if prev <= r.position.y + 0.5 and py >= r.position.y and px > r.position.x - 4.0 and px < r.end.x + 4.0 and drop_t <= 0.0:
				py = r.position.y
				landed = true
				break
	drop_t = maxf(0.0, drop_t - d)
	if py > FLOOR + 70.0:
		_pit_fall()
		return
	if landed:
		if not on_ground:
			Sfx.play("land", -10.0)
			gt.landed()
		vy = 0.0
		if pit.is_empty():
			last_safe = px
	on_ground = landed
	coyote = 0.1 if landed else maxf(0.0, coyote - d)


func _pit_fall() -> void:
	var gx: float = last_safe - 30.0
	for g in gt.list:
		if g["type"] == "pit" and absf(px - float(g["x"])) < float(g["w"]) + 60.0:
			gx = float(g["x"]) - 40.0 if px < float(g["x"]) + float(g["w"]) * 0.5 else float(g["x"]) + float(g["w"]) + 40.0
			break
	px = clampf(gx, 20.0, W - 20.0)
	py = FLOOR
	vy = 0.0
	vx = 0.0
	stun = 0.4
	on_ground = true
	_pop("WHOOPS. (YOU LAND ON YOUR DIGNITY. IT BREAKS YOUR FALL.)", px, Art.CREAM, 1.8)
	Sfx.play("hit2", -8.0)


func _jump() -> void:
	if (on_ground or coyote > 0.0) and stun <= 0.0 and not hiding:
		if crouching and py < FLOOR - 1.0:
			drop_t = 0.25
			py += 2.0
			on_ground = false
			return
		vy = -380.0
		on_ground = false
		coyote = 0.0
		Sfx.play("jump")


# ================================================================ input
func _input(e: InputEvent) -> void:
	if autopilot:
		return
	if overlay == "lock":
		gt.input(e)
		return
	if overlay == "shop":
		_shop_input(e)
		return
	if overlay == "party":
		_party_input(e)
		return
	if overlay == "choice":
		qr.choice_input(e)
		return
	if overlay != "" and overlay != "queue":
		return
	if e is InputEventKey and e.echo:
		return
	if not dlg.is_empty():
		if UI.confirm(e) or (e.is_action_pressed("light") and not e is InputEventKey):
			_dlg_advance()
		return
	if overlay == "queue":
		return
	if e.is_action_pressed("tag") and Game.state.get("party", []).size() > 1 and not gt.drone_on and not solo and not chase:
		leader_i = (leader_i + 1) % Game.state["party"].size()
		Sfx.play("tag")
		_pop("%s TAGGED IN!  (%s)" % [Game.NAMES.get(leader(), "?"), Layout.SKILL_NAMES.get(leader(), "")], px, Game.COLORS.get(leader(), Color.WHITE), 1.4)
		return
	if e.is_action_pressed(MAP_KEY) and not solo and not chase:
		_open_map()
		return
	if e.is_action_pressed("assist") and not gt.drone_on and not solo and not chase:
		open_journal()
		return
	if e.is_action_pressed("special"):
		if not qr.special_pressed():
			gt.special_pressed()
		return
	if gt.drone_on:
		return
	if e.is_action_pressed("down"):
		if hiding:
			hiding = false
		elif timer_total > 0.0 or qr.stealth_active():
			for hx in R.get("hides", []):
				if absf(float(hx) - px) < 26.0:
					hiding = true
					px = float(hx)
					Sfx.play("select")
					_pop("HIDING. (DON'T BREATHE.)", px, Art.CREAM, 1.2)
					break
		return
	if hiding:
		return
	if e.is_action_pressed("up"):
		if not near.is_empty():
			_interact()
		else:
			_jump()
		return
	if e.is_action_pressed("confirm") or e.is_action_pressed("light"):
		if not near.is_empty() and e.is_action_pressed("confirm"):
			_interact()
		else:
			_attack(false)
	elif e.is_action_pressed("heavy"):
		_attack(true)


func open_journal() -> void:
	Game.set_world(rid, px)
	Game.goto(Game.JOURNAL, {"school_back": _back_params()})


func _open_map() -> void:
	Game.set_world(rid, px)
	Game.goto(Game.MAP, {"school_back": _back_params()})


func _back_params() -> Dictionary:
	var b: Dictionary = params.duplicate()
	b.erase("toast")
	b.erase("result")
	b["resume"] = {"room": rid, "x": px, "timer_left": timer_left, "entry_x": entry_x, "leader_i": leader_i}
	return b


# ================================================================ strike / lockers
func _attack(heavy: bool) -> void:
	if atk_t > 0.0 or stun > 0.0:
		return
	atk_t = 0.28 if heavy else 0.2
	Sfx.play("whoosh", -8.0)
	for l in lockers:
		if not l["dead"] and absf(l["x"] - (px + face * 28.0)) < 34.0:
			l["hp"] -= 2 if heavy else 1
			l["shake"] = 0.25
			Sfx.play("hit2", -6.0)
			if l["hp"] <= 0:
				_smash(l)
	for e in enemies:
		var dx: float = float(e["x"]) - px
		if not e["dead"] and ((dx * face > -10.0 and absf(dx) < 54.0 * Game.badge_mult("first_strike")) or absf(dx) < 22.0) and absf(py - FLOOR) < 50.0:
			_encounter(e, "player")
			return


func _smash(l: Dictionary) -> void:
	l["dead"] = true
	Game.state["flags"][l["key"]] = true
	fxl.append({"k": "tburst", "p": Vector2(l["x"], 280.0), "age": 0.0, "life": 0.67, "size": 70.0})
	for i in 4:
		fxl.append({"k": "dust", "p": Vector2(l["x"] + randf_range(-16, 16), 312.0 - i * 5.0), "age": -i * 0.05, "life": 0.6})
	Sfx.play("hit3", -4.0)
	var loot: String = l["loot"]
	if loot == "junk":
		var n := randi_range(1, 3)
		Game.state["junk"] += n
		_pop("+%d JUNK: %s" % [n, JUNK_NAMES[randi() % JUNK_NAMES.size()]], l["x"], Art.GOLD)
	elif loot == "coins":
		var n := Game.coin_gain(randi_range(2, 6))
		Game.state["coins"] += n
		Sfx.play("coin")
		_pop("+%d COINS (FROM A LUNCH-MONEY ENVELOPE)" % n, l["x"], Art.GOLD)
	elif loot == "food":
		var k: String = FOODS.keys()[randi() % FOODS.size()]
		Game.state["items"].append(k)
		_pop("FOUND: %s (STILL WARM?)" % FOODS[k], l["x"], Color("ffb060"))
	elif loot == "ev_coins":
		var ne := Game.coin_gain(8)
		Game.state["coins"] += ne
		Sfx.play("coin")
		_pop("THE RATTLING ONE HAD LUNCH MONEY. +%d COINS" % ne, l["x"], Art.GOLD, 2.6)
	elif loot == "sock":
		_pop("JUST A SOCK. (NOT EVEN A PAIR.)", l["x"], Art.CREAM)
	elif loot.begins_with("card:"):
		var msg := apply_give(loot)
		Sfx.play("super", -8.0)
		_pop(msg, l["x"], Art.GOLD, 2.6)
	Game.event.emit("pickup", {"loot": loot})


# ================================================================ interactables
func _find_near() -> void:
	near = {}
	if chase:
		return  # no door, locker, card or NPC prompts during the chase
	if not dlg.is_empty() or overlay != "" or hiding or gt.drone_on:
		return
	var best := 9999.0
	var cands: Array = []
	var npcs: Array = R.get("npcs", [])
	for i in npcs.size():
		cands.append({"x": float(npcs[i]["x"]), "r": 38.0, "label": "TALK", "kind": "npc", "i": i})
	for l in links:
		if l["opts"].get("hidden", false) and not Game.flag(str(l["opts"].get("gate", ""))):
			continue
		cands.append({"x": float(l["x"]), "r": 30.0, "label": str(l["label"]), "kind": "link", "link": l})
	if not q.is_empty() and not q["done"]:
		cands.append({"x": q["tail"] - 30.0, "r": 34.0, "label": "JOIN THE QUEUE", "kind": "queue"})
	for c in cands:
		var dx: float = absf(c["x"] - px)
		if dx < c["r"] and dx < best and absf(py - FLOOR) < 70.0:
			best = dx
			near = c
	if not near.is_empty() and near["kind"] == "npc":
		var npc: Dictionary = R["npcs"][near["i"]]
		near["label"] = {"save": "SAVE / PARTY", "shop": "BUY JUNK", "duel": "DUEL!", "gauntlet": "TAKE ON THE STAFF", "canteen": "CANTEEN"}.get(npc.get("act", "talk"), "TALK" if not (npc.get("kind") in ["sign", "plate"]) else "INSPECT")


func _interact() -> void:
	Sfx.play("confirm")
	match near["kind"]:
		"npc": _npc_act(near["i"])
		"link": _use_link(near["link"])
		"queue": _join_queue()


func _say(who: String, lines: Array, x: float, then := {}) -> void:
	dlg = {"name": who, "lines": lines.duplicate(), "i": 0, "x": x, "shown": 0.0, "then": then}
	if autopilot:
		_dlg_skip()


func _dlg_skip() -> void:
	var th: Dictionary = dlg.get("then", {})
	dlg = {}
	if th.has("give"):
		apply_give(th["give"])
		Game.state["flags"][th["gkey"]] = true


func _dlg_advance() -> void:
	var line: String = dlg["lines"][dlg["i"]]
	if dlg["shown"] < line.length():
		dlg["shown"] = line.length()
		return
	dlg["i"] += 1
	dlg["shown"] = 0.0
	Sfx.play("select")
	if dlg["i"] >= dlg["lines"].size():
		var th: Dictionary = dlg["then"]
		dlg = {}
		if th.has("give"):
			var m := apply_give(th["give"])
			if m != "":
				_pop(m, px, Art.GOLD, 2.6)
				Sfx.play("coin")
			Game.state["flags"][th["gkey"]] = true
		if th.has("fn"):
			th["fn"].call()


func _npc_act(i: int) -> void:
	var npc: Dictionary = R["npcs"][i]
	var act: String = npc.get("act", "talk")
	var lines: Array = npc.get("say", ["..."]).duplicate()
	var nx: float = float(npc["x"])
	var then := {}
	var gkey := "give_%s_%d" % [rid, i]
	if npc.has("give") and not Game.flag(gkey):
		then = {"give": npc["give"], "gkey": gkey}
	if npc.has("roast") and leader() == "rage":
		lines.append(npc["roast"])
		Game.state["insults"] = mini(20, int(Game.state.get("insults", 0)) + 1)
		Game.event.emit("insult", {"target": "rage"})
		lines.append("(KABIR GAINS 1 INSULT CHARGE. HE IS, HONESTLY, THRIVING.)")
	match act:
		"save":
			Game.set_world(rid, px)
			Game.save_game()
			flash = 0.6
			Sfx.play("super", -6.0)
			_say(str(npc["name"]), lines, nx, {"fn": _open_party})
			_pop("SAVED.", px, Art.GOLD, 2.0)
		"shop":
			overlay = "shop"
			shop_cur = 0
			_pop("JUNKWALA: 'SAB KACHRA HAI, BHAI. QUALITY KACHRA.'", px, Art.CREAM, 2.0)
		"canteen":
			Game.set_world(rid, px)
			var back := _back_params()
			Game.goto(Game.CANTEEN, {"on_done": func(): Game.goto(Game.SCHOOL, back)})
		"quest":
			qr.talk(npc)
		"duel":
			if Game.flag("duel_won_" + rid):
				_say(str(npc["name"]), ["Rematch? ...Nah. You earned the shed."], nx)
			else:
				var rv: String = ["bunty", "chintu", "topper", "monitor"][randi() % 4]
				var cfg: Dictionary = Game.fight_config("duel_" + rv)
				cfg["team0"] = [leader()]
				_say(str(npc["name"]), lines, nx, {"fn": func(): _start_enc_cfg(cfg, {"duel_won_" + rid: true}, "coins:30", "DUEL WON. +30 COINS. RESPECT.")})
		"gauntlet":
			var waves: Array = npc["gauntlet"]
			var prog: int = int(Game.state["flags"].get("gaunt_" + rid, 0))
			if prog >= waves.size():
				_say(str(npc["name"]), ["The staff are on a tea break. A long one. You earned it."], nx)
			else:
				var wcfg: Dictionary = Game.fight_config(waves[prog])
				var fl := {"gaunt_" + rid: prog + 1}
				var rew: String = npc.get("reward", "") if prog + 1 >= waves.size() else ""
				_say(str(npc["name"]), lines if prog == 0 else ["WAVE %d. THE STAFF LOOKS DISPLEASED." % (prog + 1)], nx,
					{"fn": func(): _start_enc_cfg(wcfg, fl, rew, "WAVE %d CLEARED!" % (prog + 1))})
		_:
			if npc.get("secret", "") == "shelf":
				if not Game.flag("g_shelf"):
					_say(str(npc["name"]), ["A SHELF OF BOOKS. EVERY SPINE SAYS 'VOL. 2'. THERE IS NO VOL. 1.", "(SOMETHING ABOUT IT FEELS... MEASURABLE. ADI'S MEASURE: HOLD L.)"], nx)
					return
				Game.state["flags"]["secret_" + rid] = true
			_say(str(npc["name"]), lines, nx, then)


func _use_link(l: Dictionary) -> void:
	if not Layout.link_ok(l):
		var o: Dictionary = l["opts"]
		var say: Array = [str(o.get("say", "LOCKED. (YOU NEED A BOSS KEY. BOSSES HAVE THOSE.)"))]
		if not goal.is_empty() and not goal_done:  # a locked door always says which way the story is
			var go: Dictionary = Layout.next_link(rid, str(goal["room"]))
			var gx := float(goal["x"])
			for k in links:
				if not go.is_empty() and str(k["to"]) == str(go["to"]):
					gx = float(k["x"])
			say.append("NOT THIS WAY. GO %s: %s" % ["LEFT" if gx < px else "RIGHT", str(go["label"]) if not go.is_empty() else str(goal.get("label", ""))])
		_say("DOOR", say, px)
		Sfx.play("block")
		return
	pending_link = l
	overlay = "fade"
	ov_t = 0.0
	Sfx.play("select")


func _fade_tick() -> void:
	if not pending_link.is_empty():
		fade_a = clampf(ov_t / 0.15, 0.0, 1.0)
		if ov_t >= 0.15:
			var l: Dictionary = pending_link
			pending_link = {}
			_load_room(str(l["to"]), float(l["tx"]))
			ov_t = 0.15
			fade_a = 1.0
	else:
		fade_a = 1.0 - (ov_t - 0.15) / 0.15
		if ov_t >= 0.3:
			fade_a = 0.0
			overlay = ""


# ================================================================ encounters
## NPCs with a "wander" radius pace around their home x (they stop and face you when close / while talking).
func _npc_wander(d: float) -> void:
	for n in R.get("npcs", []):
		if not n.has("wander"):
			continue
		if not n.has("home"):
			n["home"] = float(n["x"])
			n["wdir"] = 1
			n["moving"] = false
			n["wpause"] = 0.0
		var talking: bool = not dlg.is_empty() and str(dlg.get("name", "")) == str(n["name"])
		if talking or absf(px - float(n["x"])) < 70.0 or overlay != "":
			n["moving"] = false
			continue
		if float(n["wpause"]) > 0.0:
			n["wpause"] = float(n["wpause"]) - d
			n["moving"] = false
			continue
		n["moving"] = true
		n["x"] = float(n["x"]) + int(n["wdir"]) * 34.0 * d
		if absf(float(n["x"]) - float(n["home"])) > float(n["wander"]):
			n["wdir"] = -int(n["wdir"])
			n["x"] = float(n["home"]) + clampf(float(n["x"]) - float(n["home"]), -float(n["wander"]), float(n["wander"]))
			n["wpause"] = 1.4


func _enemies_tick(d: float) -> void:
	if overlay != "" or not dlg.is_empty() or gt.drone_on:
		return
	if not ev.is_empty() and ev["kind"] == "plane":  # chasing the plane must never start a mob fight
		return
	for e in enemies:
		if e["dead"]:
			continue
		var dx: float = px - float(e["x"])
		var adx: float = absf(dx)
		var vis := false
		match e["ai"]:
			"patrol":
				if e["pause"] > 0.0:
					e["pause"] -= d
				elif not e["chase"]:
					e["x"] += e["dir"] * 52.0 * d
					if absf(float(e["x"]) - float(e["home"])) > float(e["range"]):
						e["dir"] = -int(e["dir"])
						e["x"] = float(e["home"]) + signf(float(e["x"]) - float(e["home"])) * float(e["range"])
						e["pause"] = 0.8
				var reach: float = 60.0 if crouching else 150.0
				if dx * float(e["dir"]) > 0.0 and adx < reach and py > FLOOR - 70.0 and not hiding:
					vis = true
				if vis:
					e["alert"] += d * 1.6
				else:
					e["alert"] = maxf(0.0, e["alert"] - d)
				if e["alert"] >= 1.0:
					e["chase"] = true
				if e["chase"]:
					e["dir"] = 1 if dx > 0.0 else -1
					e["x"] += e["dir"] * 105.0 * d
					if adx > 320.0 or hiding:
						e["chase"] = false
						e["alert"] = 0.0
			"loiter":
				if adx < 220.0 and not hiding:
					e["dir"] = 1 if dx > 0.0 else -1
				if dx * float(e["dir"]) > 0.0 and adx < 130.0 and not hiding and py > FLOOR - 70.0:
					e["alert"] += d * 2.0
				else:
					e["alert"] = maxf(0.0, e["alert"] - d * 0.8)
				if e["alert"] >= 1.0:
					e["x"] += e["dir"] * 85.0 * d
					e["chase"] = true
				if adx > 300.0:
					e["alert"] = 0.0
					e["chase"] = false
			"guard":
				e["dir"] = 1 if dx > 0.0 else -1
			"junior":
				if adx < 170.0:
					e["dir"] = -1 if dx > 0.0 else 1  # facing away = running away
					e["x"] = clampf(float(e["x"]) - signf(dx) * 125.0 * d, 60.0, W - 60.0)
		e["x"] = clampf(float(e["x"]), 30.0, W - 30.0)
		var contact_r: float = 24.0 + float(e["n"]) * 4.0
		if e["ai"] == "guard":
			contact_r = 70.0
		if grace <= 0.0 and not Game.cli.has("peace") and absf(px - float(e["x"])) < contact_r and absf(py - FLOOR) < 44.0 and not hiding and stun <= 0.0:
			var behind: bool = (float(e["x"]) - px) * face < 0.0 and e["ai"] != "guard"
			_encounter(e, "enemy" if behind else "")
			return


func _encounter(e: Dictionary, fs: String) -> void:
	if overlay != "":
		return
	if e.has("q"):  # quest guards bust you back to the start; quest fight groups are real fights
		if autopilot:
			return
		if e["q"].get("kind", "") == "guard":
			qr.busted(e)
			return
	if autopilot:
		e["dead"] = true
		Game.mark_beaten(str(e["key"]))
		print("AUTOPILOT: cleared ", e["key"])
		_pop("(AUTOPILOT WON INSTANTLY)", px, Art.CREAM, 0.8)
		return
	var cfg: Dictionary = Game.fight_config(str(e["fight"]))
	if fs != "":
		cfg["first_strike"] = fs
	_start_enc_cfg(cfg, {}, "", "", str(e["key"]), fs, [e["q"]["id"], e["q"]["ti"]] if e.has("q") else [])


func _start_enc_cfg(cfg: Dictionary, win: Dictionary, reward: String, toast: String, key := "", fs := "", quest := []) -> void:
	if autopilot:
		for k in win:
			Game.state["flags"][k] = win[k]
		if key != "":
			Game.mark_beaten(key)
		return
	overlay = "encounter"
	ov_t = 0.0
	dlg = {}
	Sfx.play("blast", -6.0)
	enc = {"cfg": cfg, "win": win, "reward": reward, "toast": toast, "key": key, "fs": fs, "quest": quest}


func _launch() -> void:
	overlay = "launched"
	var cfg: Dictionary = enc["cfg"]
	Game.set_world(rid, px)
	var back := _back_params()
	back["resume"]["x"] = clampf(px - 70.0 * face, 40.0, W - 40.0)
	# The arena's on_done is bound to the Game autoload (this node is freed when the arena opens). It awards marks/coins, flags the
	# group beaten, shows the result toast back here on a win, and routes a loss through detention (retry re-uses the same ctx).
	var ctx := {"kind": "enc", "back": back, "cfg": cfg, "win": enc["win"], "reward": enc["reward"], "toast": enc["toast"], "key": enc["key"]}
	if not enc.get("quest", []).is_empty():
		ctx["quest"] = enc["quest"]
	Game.state["last_fight"] = {}
	Game.goto(Game.ARENA, {"config": cfg, "on_done": Callable(Game, "school_return").bind(ctx)})


# ================================================================ queue (cooler gag)
func _join_queue() -> void:
	overlay = "queue"
	q["t"] = 0.0
	hiding = false
	px = q["tail"]
	face = 1
	_pop("IN THE QUEUE. PATIENCE IS A STAT.", px, Art.CREAM, 2.0)


func _queue_tick(d: float) -> void:
	q["t"] += d
	if q["t"] > 1.6:
		q["t"] = 0.0
		q["left"] -= 1
		Sfx.play("select")
		px = q["cooler"] - 50.0 * (q["left"] + 1)
		var gripes := ["'JUST ONE SIP' - EVERY KID", "SOMEONE IS FILLING A 5-LITRE BOTTLE.", "THE QUEUE MOVES AT THE SPEED OF DEMOCRACY.", "A KID DRINKS FOR 40 SECONDS. NOBODY SAYS ANYTHING."]
		_pop(gripes[randi() % gripes.size()], px, Art.CREAM, 1.4)
		if q["left"] <= 0:
			overlay = ""
			q["done"] = true
			Game.state["flags"]["cooler_done"] = true
			Sfx.play("coin")
			_pop("AAAH. COLD. (STAMINA REFILLED. DIGNITY: UNCHANGED.)", px, Color("7ac8f0"), 2.6)


func _cut_queue_check() -> void:
	if not q.is_empty() and not q["done"] and px > q["tail"] + 40.0 and overlay == "" and not autopilot:
		_pop("CUTTING THE LINE?!", px, Art.RED, 1.5)
		_start_enc_cfg(Game.fight_config("mob_queue"), {"cooler_done": true}, "", "LINE CUT. THE COOLER IS YOURS. SHAME.", "", "")


# ================================================================ pickups / hazards
func _pickups() -> void:
	_cut_queue_check()
	for p in R.get("pickups", []):
		var key: String = "pk_%s_%s" % [rid, p["id"]]
		var fl: String = p.get("flag", key)
		if Game.flag(fl) or Game.flag(key):
			continue
		if absf(px - float(p["x"])) < 22.0 and absf(py - float(p.get("y", FLOOR))) < 36.0:
			Game.state["flags"][fl] = true
			Game.state["flags"][key] = true
			Sfx.play("coin")
			if p.has("coins"):
				Game.state["coins"] += int(p["coins"])
				_pop("+%d COINS" % int(p["coins"]), px, Art.GOLD)
			elif p.has("card"):
				_pop(apply_give("card:" + p["card"]), px, Art.GOLD, 2.6)
			else:
				_pop(str(p.get("say", "GOT IT")), px, Art.GOLD, 2.6)
	for c in R.get("cards", []):
		if not Cards.owned(c["id"]) and absf(px - float(c["x"])) < 24.0 and absf(py - float(c.get("y", FLOOR))) < 40.0:
			Sfx.play("super", -8.0)
			_pop(apply_give("card:" + c["id"]), px, Art.GOLD, 2.8)


func _hurt(from_x: float, msg: String) -> void:
	if stun > 0.0 or autopilot:
		return
	stun = 0.6
	vx = 260.0 * signf(px - from_x)
	vy = -220.0
	on_ground = false
	Sfx.play("hit2")
	_pop(msg, px, Art.RED, 1.2)


func _hazards_tick(_d: float) -> void:
	for h in R.get("hazards", []):
		if py >= FLOOR - 2.0 and px > float(h["x"]) and px < float(h["x"]) + float(h["w"]):
			_hurt(float(h["x"]) + float(h["w"]) / 2.0, "ACID! OW!")
	for pd in R.get("pendulums", []):
		var bob := _pend_pos(float(pd["x"]))
		if bob.distance_to(Vector2(px, py - 26.0)) < 26.0:
			_hurt(bob.x, "BONK. (PENDULUM)")


func _pend_pos(x: float) -> Vector2:
	var a: float = sin(t * 2.0 + x * 0.01) * 0.9
	return Vector2(x + sin(a) * 190.0, 60.0 + cos(a) * 190.0)


# ================================================================ parents (fear)
## THE CHASE: the edge of the dark crawls up from behind at ~85% of walking speed with a rush every ~6.5 s; the five parents walk with it.
func _chase_tick(d: float) -> void:
	if Game.cli.has("autohide") and not hiding:  # debug: duck behind the first pillar you stand at
		for hx in R.get("hides", []):
			if absf(float(hx) - px) < 22.0:
				hiding = true
				px = float(hx)
	var goalx := float(goal.get("x", W))
	var in_goal_room: bool = rid == str(goal.get("room", ""))
	if in_goal_room and px > goalx - 300.0:
		chase_done = true  # the light the objective promised: the parents stop at the edge and stare
	for hx in R.get("hides", []):  # last pillar passed
		if px > float(hx) and (ck_room != rid or float(hx) > ck_x):
			ck_room = rid
			ck_x = float(hx)
	if not chase_done and overlay == "":
		var sp := 136.0
		rush_t -= d
		if rush_t <= 0.0:
			rush_t = 6.5
			rush_left = 1.2
			rush_n += 1
			parents[rush_n % parents.size()]["out"] = 1.6
			Sfx.play("blast", -14.0, 0.5)
		if rush_left > 0.0:
			rush_left -= d
			sp *= 2.2
		if hiding:
			if dark_x < px + 60.0 and hold_t <= 0.0 and not hold_done:
				dark_x += sp * 1.4 * d
			elif not hold_done:
				if hold_t <= 0.0:
					hold_t = 2.0
				hold_t -= d
				if hold_t <= 0.0:
					hold_done = true
					dark_x = px - 150.0
		else:
			hold_done = false
			if dark_x > px + 5.0 and not autopilot and not Game.cli.has("peace"):
				_caught()
				return
			dark_x += sp * d
		if in_goal_room:
			dark_x = minf(dark_x, goalx - 310.0)
	for p in parents:
		var tx: float = dark_x - float(p["off"])
		if p["out"] > 0.0:
			p["out"] -= d
			tx = lerpf(tx, px - 70.0, sin(PI * clampf(1.0 - float(p["out"]) / 1.6, 0.0, 1.0)))
			p["alert"] = 1.0
		else:
			p["alert"] = 0.0
		p["x"] = lerpf(float(p["x"]), tx, minf(1.0, d * 5.0))
	if not in_goal_room and overlay == "" and not hiding:  # stairs are taken automatically (no prompts in a chase)
		var nl: Dictionary = Layout.next_link(rid, str(goal["room"]))
		if not nl.is_empty() and absf(px - float(nl["x"])) < 24.0:
			_use_link(nl)
	call_t -= d  # voices out of the dark, one at a time; the last comes with the last rush
	if not call_cur.is_empty():
		call_cur["age"] += d
		if call_cur["age"] > 3.0:
			call_cur = {}
	elif call_t <= 0.0 and call_i < CALLS.size() and not chase_done and (call_i < CALLS.size() - 1 or rush_n >= 3):
		call_cur = {"text": CALLS[call_i], "age": 0.0}
		call_i += 1
		call_t = 3.5
	var gap := px - dark_x  # heartbeat + music speed up as the edge closes in
	hb_t -= d
	if hb_t <= 0.0 and not chase_done:
		hb_t = clampf(gap / 220.0, 0.35, 1.2)
		Sfx.play("land", -10.0, 0.35)
	if not chase_done:
		var want := "boss" if gap < 110.0 else "fear"
		if Music.current != want:
			Game.event.emit("music", {"id": want})


func _parents_tick(d: float) -> void:
	if chase:
		_chase_tick(d)
		return
	if parents.is_empty() or overlay == "caught":
		return
	var ll := lit_left()
	for p in parents:
		var active: bool = p["x"] < ll
		if p["pause"] > 0.0:
			p["pause"] -= d
		else:
			p["x"] += p["dir"] * (48.0 if active else 20.0) * Game.badge_mult("parent_slow") * d
			if absf(p["x"] - p["home"]) > 90.0:
				p["dir"] = -p["dir"]
				p["x"] = p["home"] + signf(p["x"] - p["home"]) * 90.0
				p["pause"] = 0.7
		var seen := false
		var sprint_out: bool = gt.sprinting() and absf(vx) > 200.0
		if active and px < ll and not hiding and not sprint_out:
			var dx: float = (px - p["x"]) * p["dir"]
			if dx > 0.0 and dx < 130.0 and py > FLOOR - 75.0:
				seen = true
			elif absf(px - p["x"]) < 16.0:
				p["alert"] = 1.0
		if seen:
			p["alert"] += d * 1.8
		else:
			p["alert"] = maxf(0.0, p["alert"] - d * 1.2)
		if p["alert"] > 0.25 and active and not hiding and not autopilot:  # a parent who has noticed you walks after you; hiding shakes them off
			p["dir"] = 1 if px > p["x"] else -1
			p["x"] += p["dir"] * 66.0 * Game.badge_mult("parent_slow") * d
			p["home"] = p["x"]
		if p["alert"] >= 0.8 and not autopilot and not Game.cli.has("peace"):
			_caught()
			return


func _caught() -> void:
	overlay = "caught"
	ov_t = 0.0
	dlg = {}
	Sfx.play("stamp")
	Game.event.emit("caught", {"room": rid})


# ================================================================ goal / objective / autopilot
func _goal_check() -> void:
	if goal.is_empty() or goal_done or rid != str(goal["room"]):
		return
	if absf(px - float(goal["x"])) < 30.0 and absf(py - FLOOR) < 60.0 and overlay == "":
		goal_done = true
		print("ROAM DONE ", rid)
		Game.set_world(rid, px)
		if str(goal.get("service", "")) == "canteen" and (not autopilot or Game.cli.has("e2e")):  # e2e visits the canteen screen too (harness exits it)
			_pop("GOAL REACHED!", px, Art.GOLD, 1.5)
			Game.goto(Game.CANTEEN, {"on_done": func(): Game.step_done()})
		elif Game.mode == "story" or params.has("type"):
			Game.step_done()


func _auto(d: float) -> void:
	auto_ax = 0.0
	if goal.is_empty():
		return
	var tx := 0.0
	var link := {}
	if rid == str(goal["room"]):
		tx = float(goal["x"])
	else:
		link = Layout.next_link(rid, str(goal["room"]))
		if link.is_empty():
			print("ROAM STUCK: no path ", rid, " -> ", goal["room"], " (teleporting)")
			_load_room(str(goal["room"]), 60.0)
			return
		tx = float(link["x"])
	var dx: float = tx - px
	if absf(dx) < 12.0 and not link.is_empty():
		_use_link(link)
		return
	auto_ax = signf(dx) if absf(dx) > 6.0 else 0.0
	var ahead: float = px + signf(dx) * 60.0
	var need := false
	for h in R.get("hazards", []):
		if ahead > float(h["x"]) - 20.0 and ahead < float(h["x"]) + float(h["w"]) + 20.0:
			need = true
	if not gt.pit_at(px + signf(dx) * 40.0).is_empty():
		need = true
	auto_stuck += d
	if absf(px - auto_last) > 6.0 or absf(dx) < 12.0:
		auto_stuck = 0.0
		auto_last = px
	if auto_stuck > 0.5:
		need = true
	if auto_stuck > 3.0:
		px += signf(dx) * 60.0
		auto_stuck = 0.0
	if need and on_ground:
		vy = -380.0
		on_ground = false


## --human: walk to the goal with walk / jump / "up at a door" only. Prints HUMAN STUCK when a real player could not go on.
func _human(d: float) -> void:
	for k in ["left", "right", "up"]:
		gt.sim.erase(k)
	if not dlg.is_empty():
		_dlg_skip()
		return
	if goal.is_empty() or goal_done or _frozen():
		return
	var tx: float = float(goal["x"])
	var link := {}
	if rid != str(goal["room"]):
		link = Layout.next_link(rid, str(goal["room"]))
		for l in links:  # the painted door, not the raw map x
			if not link.is_empty() and str(l["to"]) == str(link["to"]):
				link = l
		tx = float(link.get("x", px))
	var dx := tx - px
	var press := false
	if not link.is_empty() and absf(dx) < 14.0:
		press = not near.is_empty() and str(near.get("kind", "")) == "link" and str(near["link"]["to"]) == str(link["to"])
	else:
		gt.sim["right" if dx > 0.0 else "left"] = true
		press = on_ground and not gt.pit_at(px + signf(dx) * 26.0).is_empty()
	if absf(px - hum_x) > 30.0:
		hum_x = px
		hum_t = 0.0
	hum_t += d
	if on_ground and hum_t > 2.0 and fmod(hum_t, 1.2) < d:
		press = true
	if not on_ground:
		gt.sim["up"] = true
	if hum_t > 9.0 and not hum_told:
		hum_told = true
		print("HUMAN STUCK room=%s x=%.0f target=%.0f near=%s party=%s goal=%s" % [rid, px, tx, near.get("label", "-"), Game.state["party"], goal.get("label", "")])
	if press:
		var e := InputEventAction.new()
		e.action = "up"
		e.pressed = true
		_input(e)


# ================================================================ shop / party overlays
func _shop_input(e: InputEvent) -> void:
	shop_cur = UI.nav(e, shop_cur, SHOP.size() + 1)
	if UI.cancel(e):
		overlay = ""
		return
	if UI.confirm(e):
		if shop_cur >= SHOP.size():
			overlay = ""
			return
		var it: Dictionary = SHOP[shop_cur]
		if it.has("id") and Game.state["upgrades"].has(it["id"]):
			_pop("ALREADY OWNED. (IT'S STILL JUNK.)", px, Art.CREAM)
		elif int(Game.state["junk"]) >= int(it["price"]):
			Game.state["junk"] -= int(it["price"])
			if it.has("id"):
				Game.state["upgrades"].append(it["id"])
			else:
				Game.state["items"].append(it["food"])
			Sfx.play("coin")
			_pop("BOUGHT: %s" % it["name"], px, Art.GOLD)
		else:
			Sfx.play("block")
			_pop("NOT ENOUGH JUNK. (NEVER THOUGHT I'D SAY THAT.)", px, Art.RED)


func _open_party() -> void:
	overlay = "party"
	party_cur = 0
	party_picks = Game.state.get("party", ["hero", "rage"]).duplicate()


func _party_input(e: InputEvent) -> void:
	var roster: Array = Game.state["roster"]
	party_cur = UI.nav(e, party_cur, roster.size() + 2)
	if UI.cancel(e):
		_close_party()
		return
	if UI.confirm(e):
		if party_cur == roster.size():
			_close_party()
			open_journal()
			return
		if party_cur > roster.size():
			_close_party()
			return
		var id: String = roster[party_cur]
		if party_picks.has(id):
			if party_picks.size() > 1:
				party_picks.erase(id)
		elif party_picks.size() < 2:
			party_picks.append(id)
		else:
			party_picks[1] = id


func _close_party() -> void:
	if party_picks.size() >= 1:
		Game.state["party"] = party_picks.duplicate()
		leader_i = 0
		Game.save_game()
		_pop("DUO: %s" % " + ".join(party_picks.map(func(i): return Game.NAMES.get(i, "?"))), px, Art.GOLD, 2.0)
	overlay = ""


# ================================================================ debug: field-skill self test
func _skilltest(which: String) -> void:
	var fails := 0
	var total := 0
	gt.sim = {}
	for room in Layout.EXTRA:
		var ex: Dictionary = Layout.EXTRA[room]
		for g0 in ex.get("gates", []):
			var skill: String = Gates.SKILL_OF[g0["type"]]
			var tkey: String = {"hero": "measure", "rage": "outburst", "sports": "sprint", "tech": "drone", "tycoon": "tycoon", "pen": "pen", "duster": "erase"}[skill]
			if which != "all" and which != tkey and which != str(g0["type"]):
				continue
			total += 1
			Game.state["flags"].erase(str(g0["id"]))
			var ok := _skilltest_one(room, g0, skill)
			print("SKILLTEST ", skill, " ", g0["id"], " ", g0["type"], " in ", room, " -> ", "OK" if ok else "FAIL")
			if not ok:
				fails += 1
	# wrong-leader hints: each gate attempted by someone else must NOT solve and must show a hint naming who could
	var wrong := 0
	for room in Layout.EXTRA:
		for g0 in Layout.EXTRA[room].get("gates", []):
			var skill: String = Gates.SKILL_OF[g0["type"]]
			Game.state["flags"].erase(str(g0["id"]))
			Game.state["party"] = ["hero" if skill != "hero" else "duster", "rage"]
			Game.state["insults"] = 3
			Game.state["items"] = ["samosa"]
			leader_i = 0
			_load_room(room, float(g0["x"]) - 30.0)
			popups = []
			gt.hint_cd = 0.0
			gt.special_pressed()
			var named := false
			for p in popups:
				if str(p["s"]).contains(str(Game.NAMES[skill])):
					named = true
			if Game.flag(str(g0["id"])) or not named:
				wrong += 1
				print("WRONGTEST FAIL ", g0["id"], " solved=", Game.flag(str(g0["id"])), " hint=", named)
	print("WRONGTEST DONE ", wrong, " problems")
	print("SKILLTEST DONE ", total, " gates, ", fails, " failed")
	get_tree().quit()


func _skilltest_one(room: String, g0: Dictionary, skill: String) -> bool:
	var gx: float = float(g0["x"])
	Game.state["party"] = [skill, "hero" if skill != "hero" else "rage"]
	leader_i = 0
	Game.state["insults"] = 3
	Game.state["items"] = ["samosa"]
	_load_room(room, gx - 60.0)
	grace = 99.0
	gt.sim = {}
	var g: Dictionary = {}
	for k in gt.list:
		if k["id"] == g0["id"]:
			g = k
	var d := 1.0 / 60.0
	match g0["type"]:
		"measure":
			px = gx
			gt.sim = {"special": true}
			_sim_steps(140, d)
		"outburst":
			px = gx - 40.0
			face = 1
			gt.special_pressed()
			_sim_steps(5, d)
		"pit":
			px = gx - 80.0
			face = 1
			gt.sim = {"special": true, "right": true, "up": true}
			for i in 600:
				if px > gx - 40.0 and on_ground and px < gx:
					_jump()
				_sim_steps(1, d)
				if g["done"]:
					break
		"timed":
			px = float(g0["plate"]) - 30.0
			face = 1
			gt.sim = {"special": true, "right": true}
			_sim_steps(600, d)
		"drone":
			px = gx - 100.0
			gt.special_pressed()
			for i in 400:
				var dv: Vector2 = Vector2(gx, float(g0["y"])) - gt.drone_pos
				gt.sim = {"right": dv.x > 4.0, "left": dv.x < -4.0, "down": dv.y > 4.0, "up": dv.y < -4.0}
				gt.tick(d)
				if g["done"]:
					break
		"bribe":
			px = gx - 50.0
			face = 1
			gt.special_pressed()
			_sim_steps(150, d)
		"weak":
			px = float(g0["x"]) + float(g0["w"]) / 2.0
			gt.sim = {"up": true}
			vy = -380.0
			on_ground = false
			for i in 120:
				_sim_steps(1, d)
				if i == 30:
					gt.special_pressed()
				if g["done"]:
					break
		"cupboard":
			px = gx - 40.0
			face = 1
			gt.special_pressed()
			_sim_steps(150, d)
		"flick":
			var dxs: float = (FLOOR - 70.0 - float(g0["y"])) / tan(0.45)
			px = gx - dxs
			face = 1
			gt.sim = {"up": true}
			gt.special_pressed()
			_sim_steps(100, d)
		"lock":
			px = gx - 20.0
			gt.special_pressed()
			if overlay == "lock":
				gt.lock["cur"] = gt.lock["zone"]
				gt.lock_try()
		"erase":
			px = gx - 30.0
			face = 1
			gt.sim = {"special": true}
			_sim_steps(100, d)
	var ok: bool = Game.flag(str(g0["id"]))
	gt.sim = {}
	overlay = ""
	dlg = {}
	return ok


func _uitest() -> void:
	for room in Rooms.ROOMS:
		_load_room(room, 100.0)
		var npcs: Array = R.get("npcs", [])
		for i in npcs.size():
			var a: String = npcs[i].get("act", "talk")
			if a in ["talk", "save", "secret"]:
				_npc_act(i)
				dlg = {}
				overlay = ""
	_load_room("class_11a", 640.0)
	_open_party()
	party_cur = 2
	_party_input(_fake("confirm"))
	_close_party()
	print("UITEST party=", Game.state["party"], " ok")
	_open_map()


func _enc_test(mode: String) -> void:
	if mode == "pen":  # school -> pen fight (CPU vs CPU with --penauto) -> school_return -> quest target done
		Quests.start("pen_league")
		print("ENCTEST start pen")
		qr.start_pen("pen_league", 0, "deepak")
		return
	var cfg: Dictionary = Game.fight_config("mob_gate")
	if mode == "lose":
		cfg["team0"] = [{"kit": "dummy", "max_hp": 60.0}]
		cfg["team1"] = ["prefect", "prefect"]
	print("ENCTEST start ", mode)
	_start_enc_cfg(cfg, {"enc_test_won": true}, "coins:5", "ENCTEST WIN", "mob_enc_test")


func _fake(action: String) -> InputEvent:
	var e := InputEventAction.new()
	e.action = action
	e.pressed = true
	return e


func _sim_steps(n: int, d: float) -> void:
	for i in n:
		dlg = {}
		if overlay != "lock":
			overlay = ""
		gt.tick(d)
		_move(d)


# ================================================================ drawing (see wdraw.gd for the world, hud.gd for HUD/overlays)
func _vis(x: float, m := 90.0) -> bool:
	return WDraw.vis(self, x, m)


func _draw_world() -> void:
	Paint.lazy = true
	WDraw.world(self)
	Paint.lazy = false


func _draw_hud() -> void:
	Hud.draw(self, hud)


func _draw_pickup(c: CanvasItem, x: float, y: float, label: String, is_card: bool) -> void:
	WDraw.pickup(self, c, x, y, label, "report_card" if is_card else "coin")


## Character helper kept for the screens that still call it. `who` = char id, or a look Dictionary ({"id": mob id,...}).
func _draw_char(c: CanvasItem, pos: Vector2, who, facing: int, pose: String, tm: float, sc := 1.0) -> Dictionary:
	var look = who
	if who is Dictionary and not who.has("id"):
		look = Paint.npc_look(str(who.hash()), "kid")
	return Paint.char(c, "w:" + str(who), look, pos, facing, pose, tm, sc)
