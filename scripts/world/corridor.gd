extends Node2D
const InkD = preload("res://scripts/art/ink.gd")
## Side-scrolling exploration engine. params: {"room": id, "type":"corridor", "objective": text, "timer": secs (bell),
## "mode": "story"|"explore", "on_done": Callable}. Mob encounters launch the arena and return here (ret_x/timer_left in params).
## Debug CLI: --room=<id> --timer=<secs> --x=<start x>.

const Art = preload("res://scripts/art/art.gd")
const Stages = preload("res://scripts/art/stages.gd")
const Rooms = preload("res://scripts/world/rooms.gd")
const Cards = preload("res://scripts/world/cards.gd")
const UI = preload("res://scripts/world/ui.gd")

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
}

var params := {}
var R := {}
var rid := ""
var mode := "explore"
var W := 1000.0
var t := 0.0
var px := 80.0
var py := FLOOR
var vx := 0.0
var vy := 0.0
var face := 1
var on_ground := true
var cam := 0.0
var atk_t := 0.0
var stun := 0.0
var leader_i := 0
var hiding := false
var world: Node2D
var tiles: Array = []
var ents: Node2D
var hud: Node2D
var lockers: Array = []
var popups: Array = []
var dlg := {}
var overlay := ""
var ov_t := 0.0
var shop_cur := 0
var parents: Array = []
var timer_total := 0.0
var timer_left := 0.0
var bell_t := 0.0
var drone_t := 0.0
var q := {}
var enc := {}
var near := {}
var flash := 0.0
var pend_t := 0.0


func can_pause() -> bool:
	return overlay == ""


func _ready() -> void:
	rid = str(params.get("room", Game.cli.get("room", "corridor_6a")))
	R = Rooms.get_room(rid)
	mode = str(params.get("mode", "story" if params.has("type") else "explore"))
	W = float(R["width"])
	px = float(params.get("ret_x", Game.cli.get("x", R.get("start", 80))))
	cam = clampf(px - 320.0, 0.0, W - 640.0)
	if params.has("timer_left"):
		timer_total = float(params["timer"])
		timer_left = float(params["timer_left"])
	else:
		if params.has("timer"):
			timer_total = float(params["timer"])
		elif params.is_empty() or Game.cli.has("timer"):
			timer_total = float(Game.cli.get("timer", R.get("timer", 0.0)))
		if Cards.owned("bell_ringer"):
			timer_total *= 1.1
		timer_left = timer_total
	world = Node2D.new()
	add_child(world)
	for i in int(ceil(W / 640.0)):
		var tl := Node2D.new()
		tl.position.x = i * 640.0
		var look: String = R["looks"][i % R["looks"].size()]
		tl.draw.connect(func(): Stages.draw(tl, look, t, null))
		world.add_child(tl)
		tiles.append(tl)
	ents = Node2D.new()
	ents.z_index = 5
	world.add_child(ents)
	ents.draw.connect(_draw_world)
	hud = Node2D.new()
	hud.z_index = 100
	add_child(hud)
	hud.draw.connect(_draw_hud)
	for i in R.get("lockers", []).size():
		var l: Array = R["lockers"][i]
		lockers.append({"x": float(l[0]), "loot": l[1], "hp": 2, "shake": 0.0, "key": "lk_%s_%d" % [rid, i], "dead": Game.flag("lk_%s_%d" % [rid, i])})
	if R.has("queue"):
		var qq: Dictionary = R["queue"]
		q = {"left": int(qq["n"]), "tail": float(qq["cooler"]) - 50.0 * (int(qq["n"]) + 1), "cooler": float(qq["cooler"]), "t": 0.0, "done": Game.flag("cooler_done")}
	if timer_total > 0.0:
		var hs: Array = R.get("hides", [])
		if hs.is_empty():
			for x in range(300, int(W) - 200, 450):
				hs.append(x)
			R = R.duplicate()
			R["hides"] = hs
		var n := maxi(2, int(W / 650.0))
		for i in n:
			parents.append({"home": W * (i + 0.8) / (n + 0.3), "x": W * (i + 0.8) / (n + 0.3), "dir": 1 if i % 2 == 0 else -1, "pause": 0.0, "alert": 0.0})
	if params.has("toast"):
		_pop(str(params["toast"]), px, Art.GOLD, 2.5)
	if params.has("objective"):
		R = R.duplicate()
	Game.event.emit("room_enter", {"room": rid})


# ================================================================ helpers
func leader() -> String:
	var p: Array = Game.state.get("party", ["hero", "rage"])
	return str(p[leader_i % p.size()])


func lit_left() -> float:
	if timer_total <= 0.0:
		return -100.0
	return -300.0 + (W + 380.0) * (1.0 - timer_left / timer_total)  # sweeps in from the left


func in_dark(x: float) -> bool:
	return x < lit_left()


func _pop(s: String, x: float, col := Color.WHITE, life := 1.6) -> void:
	popups.append({"s": s, "x": x, "y": py - 70.0, "age": 0.0, "life": life, "col": col})


static func apply_give(spec: String) -> String:
	var kv := spec.split(":", true, 1)
	var v: String = kv[1] if kv.size() > 1 else ""
	match kv[0]:
		"coins":
			Game.state["coins"] += int(v)
			return "+%s COINS" % v
		"junk":
			Game.state["junk"] += int(v)
			return "+%s JUNK" % v
		"card":
			if load("res://scripts/world/cards.gd").grant(v):
				# auto-wear while a badge slot is free (same rule as the journal's EQUIP)
				var worn: bool = Game.equip_badge(v)
				return "CARD GET: %s %s" % [load("res://scripts/world/cards.gd").info(v).get("name", v), "(WORN AS BADGE)" if worn else "(SWAP IN JOURNAL: I)"]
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
	ov_t += d
	flash = maxf(0.0, flash - d)
	if overlay == "caught":
		if ov_t > 4.4:
			px = float(R.get("start", 80))
			timer_left = timer_total
			hiding = false
			overlay = ""
			cam = 0.0
		_redraw()
		return
	if overlay == "encounter":
		if ov_t > 0.9:
			_launch(enc["cfg"], enc.get("win", {}), enc.get("reward", ""), enc.get("toast", ""))
			overlay = "launched"
		_redraw()
		return
	if overlay == "queue":
		_queue_tick(d)
	_timer_tick(d)
	_move(d)
	_parents_tick(d)
	_hazards_tick(d)
	_pickups()
	_mob_check()
	_find_near()
	for p in popups:
		p["age"] += d
		p["y"] -= 14.0 * d
	popups = popups.filter(func(p): return p["age"] < p["life"])
	for l in lockers:
		l["shake"] = maxf(0.0, l["shake"] - d)
	atk_t = maxf(0.0, atk_t - d)
	stun = maxf(0.0, stun - d)
	var target := clampf(px - 320.0 + face * 50.0, 0.0, maxf(0.0, W - 640.0))
	cam += (target - cam) * minf(1.0, d * 7.0)
	world.position.x = -round(cam)
	_redraw()


func _redraw() -> void:
	for i in tiles.size():
		var x: float = i * 640.0
		if x + 700.0 > cam and x < cam + 700.0:
			tiles[i].queue_redraw()
	ents.queue_redraw()
	hud.queue_redraw()


func _timer_tick(d: float) -> void:
	if timer_total <= 0.0 or overlay == "shop":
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


func _move(d: float) -> void:
	var ax := 0.0
	var frozen := not dlg.is_empty() or overlay != "" or stun > 0.0
	if not frozen:
		ax = Input.get_axis("left", "right")
	if hiding and absf(ax) > 0.3:
		hiding = false
	if hiding:
		ax = 0.0
	var spd := 150.0 * (1.7 if leader() == "sports" else 1.0)
	if stun > 0.0:
		vx = move_toward(vx, 0.0, 600.0 * d)
	else:
		vx = ax * spd
	if ax != 0.0:
		face = 1 if ax > 0.0 else -1
	px = clampf(px + vx * d, 20.0, W - 20.0)
	vy += GRAV * d
	var prev := py
	py += vy * d
	var landed := false
	if py >= FLOOR:
		py = FLOOR
		landed = true
	elif vy >= 0.0:
		for pl in R.get("platforms", []):
			var r: Rect2 = pl
			if prev <= r.position.y + 0.5 and py >= r.position.y and px > r.position.x and px < r.end.x:
				py = r.position.y
				landed = true
				break
	if landed:
		if not on_ground:
			Sfx.play("land", -10.0)
		vy = 0.0
	on_ground = landed


func _input(e: InputEvent) -> void:
	if overlay == "shop":
		_shop_input(e)
		return
	if overlay != "" and overlay != "queue":
		return
	if not dlg.is_empty():
		if UI.confirm(e) or e.is_action_pressed("light") and not e is InputEventKey:
			_dlg_advance()
		return
	if overlay == "queue":
		return
	if e.is_action_pressed("tag") and Game.state.get("party", []).size() > 1:
		leader_i = (leader_i + 1) % Game.state["party"].size()
		Sfx.play("tag")
		_pop("%s TAGGED IN!" % Game.NAMES.get(leader(), "?"), px, Game.COLORS.get(leader(), Color.WHITE), 1.0)
		return
	if e.is_action_pressed("down") and not (e is InputEventKey and e.echo):
		if hiding:
			hiding = false
		elif timer_total > 0.0:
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
	if e.is_action_pressed("up") and not (e is InputEventKey and e.echo):
		if not near.is_empty():
			_interact()
		elif on_ground and stun <= 0.0:
			vy = -340.0
			on_ground = false
			Sfx.play("jump")
		return
	if (e.is_action_pressed("confirm") or e.is_action_pressed("light")) and not (e is InputEventKey and e.echo):
		if not near.is_empty() and e.is_action_pressed("confirm") and not near.get("attack_ok", false):
			_interact()
		else:
			_attack(false)
	elif e.is_action_pressed("heavy") and not (e is InputEventKey and e.echo):
		_attack(true)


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


func _smash(l: Dictionary) -> void:
	l["dead"] = true
	Game.state["flags"][l["key"]] = true
	Sfx.play("hit3", -4.0)
	var loot: String = l["loot"]
	if loot == "junk":
		var n := randi_range(1, 3)
		Game.state["junk"] += n
		_pop("+%d JUNK: %s" % [n, JUNK_NAMES[randi() % JUNK_NAMES.size()]], l["x"], Art.GOLD)
	elif loot == "coins":
		var n := randi_range(2, 6)
		Game.state["coins"] += n
		Sfx.play("coin")
		_pop("+%d COINS (FROM A LUNCH-MONEY ENVELOPE)" % n, l["x"], Art.GOLD)
	elif loot == "food":
		var k: String = FOODS.keys()[randi() % FOODS.size()]
		Game.state["items"].append(k)
		_pop("FOUND: %s (STILL WARM?)" % FOODS[k], l["x"], Color("ffb060"))
	elif loot.begins_with("card:"):
		var msg := apply_give(loot)
		Sfx.play("super", -8.0)
		_pop(msg, l["x"], Art.GOLD, 2.6)
	Game.event.emit("pickup", {"loot": loot})


# ================================================================ interactables
func _find_near() -> void:
	near = {}
	if not dlg.is_empty() or overlay != "" or hiding:
		return
	var best := 9999.0
	var cands: Array = []
	var npcs: Array = R.get("npcs", [])
	for i in npcs.size():
		cands.append({"x": float(npcs[i]["x"]), "r": 38.0, "label": "TALK", "kind": "npc", "i": i})
	for dr in R.get("doors", []):
		cands.append({"x": float(dr["x"]), "r": 30.0, "label": "ENTER", "kind": "door", "door": dr})
	if R.has("exit"):
		cands.append({"x": float(R["exit"]["x"]), "r": 34.0, "label": str(R["exit"]["label"]), "kind": "exit"})
	if not q.is_empty() and not q["done"]:
		cands.append({"x": q["tail"] - 30.0, "r": 34.0, "label": "JOIN THE QUEUE", "kind": "queue"})
	for c in cands:
		var dx: float = absf(c["x"] - px)
		if dx < c["r"] and dx < best:
			best = dx
			near = c
	if not near.is_empty() and near["kind"] == "npc":
		var npc: Dictionary = R["npcs"][near["i"]]
		near["label"] = {"save": "SAVE", "shop": "BUY JUNK", "duel": "DUEL!", "gauntlet": "TAKE ON THE STAFF", "canteen": "CANTEEN"}.get(npc.get("act", "talk"), "TALK" if npc.get("kind") != "sign" else "INSPECT")


func _interact() -> void:
	Sfx.play("confirm")
	match near["kind"]:
		"npc": _npc_act(near["i"])
		"door": _door(near["door"])
		"exit": _exit()
		"queue": _join_queue()


func _say(who: String, lines: Array, x: float, then := {}) -> void:
	dlg = {"name": who, "lines": lines.duplicate(), "i": 0, "x": x, "shown": 0.0, "then": then}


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
			Game.save_game()
			flash = 0.6
			Sfx.play("super", -6.0)
			_say(str(npc["name"]), lines, nx, then)
			_pop("SAVED. YOUR DESK REMEMBERS.", px, Art.GOLD, 3.0)
		"shop":
			overlay = "shop"
			shop_cur = 0
			_pop("JUNKWALA: 'SAB KACHRA HAI, BHAI. QUALITY KACHRA.'", px, Art.CREAM, 2.0)
		"canteen":
			var back := params.duplicate()
			back["room"] = rid
			back["ret_x"] = px
			Game.goto(Game.CANTEEN, {"on_done": func(): Game.goto(Game.CORRIDOR, back), "mode": mode})
		"duel":
			if Game.flag("duel_won_" + rid):
				_say(str(npc["name"]), ["Rematch? ...Nah. You earned the shed."], nx)
			else:
				var rv: String = ["bunty", "chintu", "topper", "monitor"][randi() % 4]
				var cfg: Dictionary = Game.fight_config("duel_" + rv)
				cfg["team0"] = [leader()]
				_say(str(npc["name"]), lines, nx, {"fn": func(): _start_enc(cfg, {"duel_won_" + rid: true}, "coins:30", "DUEL WON. +30 COINS. RESPECT.")})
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
					{"fn": func(): _start_enc(wcfg, fl, rew, "WAVE %d CLEARED!" % (prog + 1))})
		_:
			if npc.get("secret", "") == "shelf":
				Game.state["flags"]["secret_" + rid] = true
				Sfx.play("blast", -8.0)
			_say(str(npc["name"]), lines, nx, then)


func _door(dr: Dictionary) -> void:
	var to: String = dr["to"]
	var ok: bool = Game.state["rooms"].has(to) if not dr.has("act") else int(Game.state.get("act", 0)) >= int(dr["act"])
	if Game.cli.has("room"):
		ok = true
	if mode == "story" and not Game.cli.has("room"):
		_say("DOOR", ["NOT NOW. OBJECTIVE FIRST."], px)
	elif not ok:
		_say("DOOR", [dr.get("locked_say", "LOCKED. (YOU NEED A BOSS KEY. BOSSES HAVE THOSE.)")], px)
		Sfx.play("block")
	elif Rooms.has_room(to):
		var np := {"room": to, "mode": mode}
		if params.has("on_done"):
			np["on_done"] = params["on_done"]
		Game.goto(Game.CORRIDOR, np)
	else:
		_say("DOOR", ["IT OPENS ONTO A WALL. (WORK IN PROGRESS.)"], px)


func _exit() -> void:
	if params.has("on_done") and params["on_done"] is Callable:
		params["on_done"].call()
	elif mode == "story" and Game.mode == "story":
		Game.step_done()
	else:
		Game.goto(Game.MAP, {})


# ================================================================ encounters
func _mob_check() -> void:
	if overlay != "":
		return
	for m in R.get("mobs", []):
		var key := "mob_%s_%s" % [rid, m["id"]]
		if Game.flag(key):
			continue
		if absf(px - float(m["x"])) < 190.0:
			var cfg: Dictionary = Game.fight_config(m["fight"])
			_start_enc(cfg, {key: true}, "", "")
			return
	if not q.is_empty() and not q["done"] and px > q["tail"] + 40.0 and overlay == "":
		_pop("CUTTING THE LINE?!", px, Art.RED, 1.5)
		_start_enc(Game.fight_config("mob_queue"), {"cooler_done": true}, "", "LINE CUT. THE COOLER IS YOURS. SHAME.")


func _start_enc(cfg: Dictionary, win: Dictionary, reward: String, toast: String) -> void:
	overlay = "encounter"
	ov_t = 0.0
	dlg = {}
	enc = {"cfg": cfg, "win": win, "reward": reward, "toast": toast}
	Sfx.play("blast", -6.0)


func _launch(cfg: Dictionary, win: Dictionary, reward: String, toast: String) -> void:
	var back := params.duplicate()
	back["room"] = rid
	back["ret_x"] = clampf(px - 60.0, 40.0, W - 40.0)
	if timer_total > 0.0:
		back["timer"] = timer_total
		back["timer_left"] = timer_left
	var retry := {"config": cfg}
	retry["on_done"] = func(won: bool):
		if won:
			for k in win:
				Game.state["flags"][k] = win[k]
			var msg: String = toast
			if reward != "":
				msg += "  " + load("res://scripts/world/corridor.gd").apply_game_reward(reward)
			if Game.flag("samosa_deal"):
				Game.state["items"].append("samosa")
				msg += "  +1 FREE SAMOSA"
			back["toast"] = msg.strip_edges()
			Game.goto(Game.CORRIDOR, back)
		else:
			Game.goto(Game.DETENTION, {"retry": retry})
	Game.goto(Game.ARENA, retry)


static func apply_game_reward(spec: String) -> String:
	return load("res://scripts/world/corridor.gd").apply_give(spec)


# ================================================================ queue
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


# ================================================================ pickups / hazards
func _pickups() -> void:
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
	if stun > 0.0:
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


# ================================================================ parents (fear entities)
func _parents_tick(d: float) -> void:
	if parents.is_empty() or overlay == "caught":
		return
	var ll := lit_left()
	for p in parents:
		var active: bool = p["x"] < ll
		if p["pause"] > 0.0:
			p["pause"] -= d
		else:
			p["x"] += p["dir"] * (48.0 if active else 20.0) * d
			if absf(p["x"] - p["home"]) > 90.0:
				p["dir"] = -p["dir"]
				p["x"] = p["home"] + signf(p["x"] - p["home"]) * 90.0
				p["pause"] = 0.7
		var seen := false
		if active and px < ll and not hiding:
			var dx: float = (px - p["x"]) * p["dir"]
			if dx > 0.0 and dx < 130.0 and py > FLOOR - 75.0:
				seen = true
			elif absf(px - p["x"]) < 16.0:
				p["alert"] = 1.0
		if seen:
			p["alert"] += d * 1.8
		else:
			p["alert"] = maxf(0.0, p["alert"] - d * 1.2)
		if p["alert"] >= 0.8:
			_caught()
			return


func _caught() -> void:
	overlay = "caught"
	ov_t = 0.0
	dlg = {}
	Sfx.play("stamp")
	Game.event.emit("caught", {"room": rid})


# ================================================================ shop overlay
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


# ================================================================ drawing: world
func _vis(x: float, m := 90.0) -> bool:
	return x > cam - m and x < cam + 640.0 + m


func _draw_world() -> void:
	var c: CanvasItem = ents
	# --- platforms
	for pl in R.get("platforms", []):
		Stages.plat(c, pl, "terrace_p")
	# --- hazards
	for h in R.get("hazards", []):
		if _vis(float(h["x"]) + 40.0, 120.0):
			var gx: float = h["x"]
			c.draw_rect(Rect2(gx, 316, h["w"], 8), Color(0.35, 0.95, 0.25, 0.75 + sin(t * 4.0) * 0.15))
			for k in 4:
				InkD.dot(c, Vector2(gx + 8 + k * (float(h["w"]) / 4.0), 314 - fmod(t * 14.0 + k * 5.0, 10.0)), 2.0, Color(0.7, 1, 0.5, 0.8))
			Art.text(c, Vector2(gx + h["w"] / 2.0, 306), "ACID", 7, Color("b0ff60"), 1, 1)
	for pd in R.get("pendulums", []):
		var bob := _pend_pos(float(pd["x"]))
		c.draw_line(Vector2(pd["x"], 0), bob, Art.OUTLINE, 2.0)
		InkD.dot(c, bob, 16.0, Art.OUTLINE)
		InkD.dot(c, bob, 13.0, Color("c0c8d0"))
	# --- lockers
	for l in lockers:
		if _vis(l["x"]):
			_draw_locker(c, l)
	# --- doors + exit
	for dr in R.get("doors", []):
		if _vis(float(dr["x"])):
			_draw_door(c, float(dr["x"]), str(dr["label"]), false)
	if R.has("exit") and _vis(float(R["exit"]["x"])):
		_draw_door(c, float(R["exit"]["x"]), str(R["exit"]["label"]), true)
	# --- cooler + queue
	if not q.is_empty():
		Stages._cooler(c, q["cooler"], FLOOR, t)
		Art.text(c, Vector2(q["cooler"] + 11, 230), "COOLER", 8, Art.CREAM, 1, 1)
		if not q["done"] or overlay == "queue":
			for i in int(q["left"]):
				_kid(c, q["cooler"] - 50.0 * (i + 1) + 0.0, 1, "idle", {"shirt": [Color("d06a6a"), Color("6a9ad0"), Color("d0c06a"), Color("8ad06a")][i % 4], "hair_style": ["spiky", "flat", "side", "flat"][i % 4]}, Color("50a0c0"))
	# --- hide pillars are drawn later; pickups/cards
	for p in R.get("pickups", []):
		if not Game.flag(p.get("flag", "pk_%s_%s" % [rid, p["id"]])) and _vis(float(p["x"])):
			_draw_pickup(c, float(p["x"]), float(p.get("y", FLOOR)), str(p.get("label", "?")), p.has("card"))
	for cd in R.get("cards", []):
		if not Cards.owned(cd["id"]) and _vis(float(cd["x"])):
			_draw_pickup(c, float(cd["x"]), float(cd.get("y", FLOOR)), "REPORT CARD", true)
	# --- npcs
	var npcs: Array = R.get("npcs", [])
	for i in npcs.size():
		if _vis(float(npcs[i]["x"])):
			_draw_npc(c, npcs[i])
	# --- mob kids
	for m in R.get("mobs", []):
		if not Game.flag("mob_%s_%s" % [rid, m["id"]]) and _vis(float(m["x"])):
			for k in 3:
				_kid(c, float(m["x"]) + k * 34.0 - 30.0, -1, "idle", {"shirt": Color("c04a4a") if k != 1 else Color("4a4ac0"), "hair_style": ["spiky", "flat", "side"][k]}, Color("a02020"), 1.0 + (k % 2) * 0.05)
			if overlay == "encounter":
				Art.text(c, Vector2(float(m["x"]), 250 - absf(sin(ov_t * 10.0)) * 6.0), "!", 22, Art.RED, 1, 3)
	# --- darkness / fear zone
	if timer_total > 0.0:
		_draw_dark(c)
	# --- parents
	for p in parents:
		if _vis(p["x"]):
			_draw_parent(c, p)
	# --- player
	_draw_player(c)
	# --- hide spots (in front of the player)
	if timer_total > 0.0:
		for hx in R.get("hides", []):
			if _vis(float(hx), 40.0):
				Stages._pillar(c, float(hx) - 13.0, 26.0, Color("e8d8b0") if not in_dark(float(hx)) else Color("8a5a4a"))
				if not hiding and absf(float(hx) - px) < 26.0:
					Art.text(c, Vector2(float(hx), 230), "DOWN: HIDE", 7, Art.CREAM, 1, 1)
		if hiding:  # peeking eyes
			c.draw_rect(Rect2(px + face * 8 - 3, py - 44, 3, 4), Color.WHITE)
			c.draw_rect(Rect2(px + face * 8 + 3, py - 44, 3, 4), Color.WHITE)
	# --- near prompt
	if not near.is_empty():
		var bx: float = near["x"]
		var by: float = 214.0 + sin(t * 6.0) * 2.0
		Art.box(c, bx - 4 - Art.text_width("UP/J: " + str(near["label"]), 7) / 2.0, by - 10, Art.text_width("UP/J: " + str(near["label"]), 7) + 8, 13, Color(0.1, 0.07, 0.12))
		Art.text(c, Vector2(bx, by), "UP/J: " + str(near["label"]), 7, Art.GOLD, 1, 0)
		c.draw_colored_polygon(PackedVector2Array([Vector2(bx - 4, by + 4), Vector2(bx + 4, by + 4), Vector2(bx, by + 9)]), Art.GOLD)
	# --- popups
	for p in popups:
		var a: float = clampf(1.0 - (p["age"] - p["life"] + 0.4) / 0.4, 0.0, 1.0) if p["age"] > p["life"] - 0.4 else 1.0
		Art.text(c, Vector2(p["x"], p["y"]), p["s"], 8, Color(p["col"], a), 1, 2)


func _kid(c: CanvasItem, x: float, f: int, pose: String, o: Dictionary, accent := Color("c04a4a"), sc := 1.0) -> void:
	Art.kid(c, Vector2(x, FLOOR), accent, f, pose, t + x * 0.01, sc, o)


func _draw_locker(c: CanvasItem, l: Dictionary) -> void:
	var x: float = l["x"] - 14.0 + (sin(t * 70.0) * 2.0 if l["shake"] > 0.0 else 0.0)
	if l["dead"]:
		Art.box(c, x, 262, 28, 58, Color("4a5a66"))
		c.draw_colored_polygon(PackedVector2Array([Vector2(x + 2, 264), Vector2(x - 12, 280), Vector2(x - 8, 318), Vector2(x + 2, 318)]), Color("6a8a9a"))
		c.draw_rect(Rect2(x + 6, 270, 16, 46), Color(0, 0, 0, 0.5))
		Art.text(c, Vector2(x + 14, 258), "...", 7, Art.CREAM, 1, 1)
	else:
		Art.box(c, x, 262, 28, 58, Color("6a8a9a"))
		for k in 3:
			c.draw_rect(Rect2(x + 5, 268 + k * 4, 18, 2), Color(0, 0, 0, 0.4))
		c.draw_rect(Rect2(x + 21, 292, 3, 8), Art.GOLD)
		if l["loot"].begins_with("card:"):
			c.draw_rect(Rect2(x + 8, 304, 12, 8), Art.CREAM)
			c.draw_rect(Rect2(x + 8, 304, 12, 8), Art.RED, false, 1.0)
		if l["hp"] < 2:
			c.draw_line(Vector2(x + 3, 290), Vector2(x + 14, 300), Art.OUTLINE, 2.0)


func _draw_door(c: CanvasItem, x: float, label: String, is_exit: bool) -> void:
	var col := Color("6a3e20") if not is_exit else Color("3a6a3a")
	Art.box(c, x - 22, 232, 44, 88, col)
	c.draw_rect(Rect2(x - 17, 238, 34, 78), col.lightened(0.15))
	InkD.dot(c, Vector2(x + 12, 280), 2.5, Art.GOLD)
	Art.text(c, Vector2(x, 226), label, 8, Art.CREAM, 1, 2)
	if is_exit:
		Art.text(c, Vector2(x, 260 + sin(t * 5.0) * 3.0), ">>", 14, Art.GOLD, 1, 2)
		c.draw_rect(Rect2(x - 22, 232, 44, 88), Color(1, 0.9, 0.4, 0.08 + 0.06 * sin(t * 4.0)))


func _draw_pickup(c: CanvasItem, x: float, y: float, label: String, is_card: bool) -> void:
	var by: float = y - 22.0 + sin(t * 3.0 + x) * 3.0
	if is_card:
		Art.box(c, x - 9, by - 12, 18, 24, Art.CREAM)
		c.draw_rect(Rect2(x - 6, by - 9, 12, 3), Art.RED)
		for k in 3:
			c.draw_rect(Rect2(x - 6, by - 3 + k * 4, 12, 1), Color(0, 0, 0, 0.4))
		InkD.dot(c, Vector2(x + 10, by - 12), 2.0 + sin(t * 8.0), Color(1, 1, 0.6, 0.9))
	else:
		InkD.dot(c, Vector2(x, by), 8.0, Art.OUTLINE)
		InkD.dot(c, Vector2(x, by), 6.5, Art.GOLD)
	Art.text(c, Vector2(x, by - 18), label, 6, Art.CREAM, 1, 1)


func _draw_npc(c: CanvasItem, n: Dictionary) -> void:
	var x: float = n["x"]
	var f: int = 1 if px > x else -1
	var kind: String = n.get("kind", "kid")
	match kind:
		"kid":
			_kid(c, x, f, "idle", {"shirt": Color(str(n.get("c", "c8c8c0"))), "hair_style": ["flat", "spiky", "side"][int(x) % 3]}, Color("4060d0"))
		"teacher":
			_kid(c, x, f, "idle", {"shirt": Color("a8a090"), "pants": Color("3a3a3a"), "glasses": true, "hair_style": "bald", "blazer": Color("5a4a3a")}, Art.RED, 1.1)
		"shop":
			Art.box(c, x - 50, 286, 100, 34, Color("8a5a2a"))
			Art.box(c, x - 54, 248, 108, 8, Color("c04a30"))
			c.draw_rect(Rect2(x - 52, 256, 4, 30), Art.OUTLINE)
			c.draw_rect(Rect2(x + 48, 256, 4, 30), Art.OUTLINE)
			for k in 5:
				Art.box(c, x - 44 + k * 18, 276, 12, 10, [Color("8a8a9a"), Color("b0a060"), Color("6a8a6a"), Color("a06060"), Color("7a7aa0")][k])
			Art.text(c, Vector2(x, 244), "JUNK. BEST QUALITY.", 7, Art.GOLD, 1, 1)
			_kid(c, x, f, "idle", {"shirt": Color("e0b060"), "wide": 1.3, "hair_style": "side"}, Color("4a8a4a"), 1.0)
		"desk":
			var pulse := 0.5 + 0.5 * sin(t * 3.0)
			if n.get("act", "") == "save":
				c.draw_rect(Rect2(x - 30, 270, 60, 50), Color(1, 0.9, 0.4, 0.08 + 0.1 * pulse))
			Stages._desk(c, x - 26, FLOOR, 52, 28, Art.DESK if n.get("act", "") != "gauntlet" else Color("5a3a22"))
			if n.get("act", "") == "save":
				Art.text(c, Vector2(x, 268), "11-A", 8, Art.GOLD, 1, 1)
				Art.box(c, x - 8, 282, 16, 3, Art.CREAM)
			else:
				Art.box(c, x - 14, 272, 10, 8, Color("e07a2a"))
		"sign":
			Stages._notice_board(c, x - 32, 200, 64, 50, t)
		"shelf":
			var open: bool = Game.flag("secret_" + rid)
			if open:
				c.draw_rect(Rect2(x - 40, 100, 80, 220), Color(0, 0, 0, 0.8))
				Art.text(c, Vector2(x, 210), "1923", 10, Art.GOLD, 1, 1)
				Art.box(c, x - 10, 290, 20, 4, Color("e0d0a0"))
			Stages._shelf(c, Rect2(x - 40 + (70.0 if open else 0.0), 100, 80, 220), 3)


func _draw_player(c: CanvasItem) -> void:
	if hiding or overlay == "caught":
		return
	var id := leader()
	var col: Color = Game.COLORS.get(id, Color.WHITE)
	var pose := "idle"
	if atk_t > 0.0:
		pose = "attack"
	elif stun > 0.0:
		pose = "hit"
	elif not on_ground:
		pose = "jump"
	elif absf(vx) > 1.0:
		pose = "walk"
	var o: Dictionary = LOOKS.get(id, {}).duplicate()
	o["fist"] = col
	if id == "sports" and absf(vx) > 1.0:
		for k in 4:
			c.draw_rect(Rect2(px - face * (16 + k * 9) - 5, py - 34 - k * 2, 10, 3), Color(col, 0.55 - k * 0.12))
	Art.kid(c, Vector2(px, py), col, face, pose, t, 1.0, o)
	if atk_t > 0.0:
		c.draw_arc(Vector2(px + face * 28, py - 26), 14, -1.0 + (0.0 if face > 0 else PI), 1.0 + (0.0 if face > 0 else PI), 6, Color(1, 1, 1, 0.7), 2.0)
	if hiding == false and overlay == "queue":
		Art.text(c, Vector2(px, py - 66), "...", 9, Art.CREAM, 1, 1)


func _draw_parent(c: CanvasItem, p: Dictionary) -> void:
	var active: bool = p["x"] < lit_left()
	var x: float = p["x"]
	var d: int = p["dir"]
	# vision cone
	if active:
		var a: float = 0.22 + 0.12 * sin(t * 6.0) + p["alert"] * 0.35
		c.draw_colored_polygon(PackedVector2Array([Vector2(x + d * 10, py - 50), Vector2(x + d * 130, py - 78), Vector2(x + d * 130, py + 2)]), Color(1, 0.15, 0.1, a))
	var o := {"shirt": Color("2a2a3a") if active else Color("5a5a6a"), "pants": Color("1a1a24"), "glasses": true, "hair_style": "side", "hair": Color("5a5a5a"), "skin": Color("b87a50")}
	if active:
		Art.kid(c, Vector2(x, FLOOR), Art.RED, d, "walk" if p["pause"] <= 0.0 else "idle", t, 1.25, o)
		for k in 2:
			c.draw_rect(Rect2(x + d * 6 + k * d * 8 - 2, FLOOR - 62, 4, 3), Art.RED)  # glowing eyes
		if p["alert"] > 0.15:
			Art.text(c, Vector2(x, FLOOR - 86 - absf(sin(t * 12.0)) * 4.0), "!", 20, Art.RED, 1, 3)
	else:
		Art.kid(c, Vector2(x, FLOOR), Color("8a8a9a"), d, "idle", t, 1.25, o)
		Art.text(c, Vector2(x, FLOOR - 84), "(PARENT: OFF DUTY)", 6, Color(1, 1, 1, 0.55), 1, 1)


func _draw_dark(c: CanvasItem) -> void:
	var ll := lit_left()
	if ll <= cam:
		return
	var x0: float = maxf(cam - 10.0, -20.0)
	var x1: float = minf(ll, cam + 650.0)
	c.draw_rect(Rect2(x0, -10, x1 - x0, 380), Color(0.12, 0.0, 0.03, 0.7))
	for k in 5:
		c.draw_rect(Rect2(ll - 10 - k * 10, -10, 10, 380), Color(0.18, 0.0, 0.04, 0.05 * (5 - k)))
	c.draw_rect(Rect2(ll - 3, -10, 3, 380), Color(1, 0.2, 0.15, 0.5 + 0.2 * sin(t * 8.0)))
	var bx: float = floor(x0 / 340.0) * 340.0
	while bx < x1:
		if bx + 300.0 < ll:
			var sw: float = sin(t * 2.0 + bx) * 2.0
			c.draw_rect(Rect2(bx + 20, 36 + sw, 250, 22), Color(0.6, 0.05, 0.05, 0.85))
			Art.text(c, Vector2(bx + 145, 52 + sw), "PARENTS ARE COMING", 11, Color.WHITE, 1, 2)
		bx += 340.0


# ================================================================ drawing: HUD
func _draw_hud() -> void:
	var c: CanvasItem = hud
	if flash > 0.0:
		c.draw_rect(Rect2(0, 0, 640, 360), Color(1, 1, 0.8, flash * 0.5))
	# top-left info
	Art.text(c, Vector2(8, 14), str(R["name"]), 9, Art.CREAM, 0, 2)
	if params.has("objective"):
		Art.text(c, Vector2(8, 27), "> " + str(params["objective"]), 8, Art.GOLD, 0, 2)
	# party
	var id := leader()
	var party: Array = Game.state.get("party", [])
	c.draw_rect(Rect2(8, 332, 150, 20), Color(0, 0, 0, 0.6))
	c.draw_rect(Rect2(10, 334, 8, 16), Game.COLORS.get(id, Color.WHITE))
	Art.text(c, Vector2(22, 346), "%s" % Game.NAMES.get(id, "?"), 9, Color.WHITE, 0, 1)
	if party.size() > 1:
		var other: String = str(party[(leader_i + 1) % party.size()])
		Art.text(c, Vector2(150, 346), "[U] %s" % Game.NAMES.get(other, "?"), 7, Game.COLORS.get(other, Color.WHITE), 2, 1)
	Art.text(c, Vector2(632, 346), "COINS %d   JUNK %d   CARDS %d/21" % [Game.state["coins"], Game.state["junk"], Game.state["cards"].size()], 8, Art.GOLD, 2, 1)
	# bell
	if timer_total > 0.0:
		var sw: float = sin(t * 30.0) * 0.3 if (timer_left > 0.0 and fmod(t, 1.3) < 0.25 and not Game.bell_muted()) else 0.0
		var bp := Vector2(600, 24)
		c.draw_set_transform(bp, sw, Vector2.ONE)
		c.draw_colored_polygon(PackedVector2Array([Vector2(-8, 6), Vector2(-5, -6), Vector2(5, -6), Vector2(8, 6)]), Art.GOLD)
		InkD.dot(c, Vector2(0, 8), 2.5, Art.GOLD)
		c.draw_set_transform(Vector2.ZERO)
		var secs := int(ceil(timer_left))
		Art.text(c, Vector2(616, 28), "%d:%02d" % [secs / 60, secs % 60], 11, Art.RED if secs < 10 else Color.WHITE, 0, 2)
		Art.text(c, Vector2(632, 40), "BELL MUTED (PAID)" if Game.has_upgrade("bell_mute") else "SAFE ZONE SHRINKS", 6, Art.CREAM, 2, 1)
		if in_dark(px):
			var a: float = 0.5 + 0.5 * sin(t * 8.0)
			c.draw_rect(Rect2(0, 0, 640, 360), Color(0.5, 0, 0, 0.08 + 0.06 * a))
			for k in 6:
				c.draw_rect(Rect2(k * 4, k * 4, 640 - k * 8, 360 - k * 8), Color(0.6, 0, 0, 0.05), false, 4.0)
			Art.text(c, Vector2(320, 66), "! FEAR ZONE !", 12, Color(1, 0.3, 0.3, 0.7 + 0.3 * a), 1, 2)
	if t < 7.0 and R.has("tip"):
		Art.text(c, Vector2(320, 318 - 0), str(R["tip"]), 8, Color(1, 1, 1, clampf(7.0 - t, 0.0, 1.0)), 1, 2)
	if not dlg.is_empty():
		_draw_dialog(c)
	match overlay:
		"shop": _draw_shop(c)
		"caught": _draw_caught(c)
		"encounter":
			c.draw_rect(Rect2(0, 120, 640, 60 * minf(1.0, ov_t * 6.0)), Color(0.6, 0, 0, 0.8))
			Art.text(c, Vector2(320, 158), str(enc["cfg"].get("intro", "FIGHT!")), 22, Color.WHITE, 1, 3)


func _draw_dialog(c: CanvasItem) -> void:
	var line: String = dlg["lines"][dlg["i"]]
	dlg["shown"] = minf(float(line.length()), dlg["shown"] + 1.4)
	if int(dlg["shown"]) % 3 == 0 and dlg["shown"] < line.length():
		Sfx.play("talk", -6.0, 0.9 + float(int(dlg["shown"]) % 5) * 0.08)
	var r := Rect2(30, 44, 580, 74)
	UI.panel(c, r, str(dlg["name"]))
	var sx: float = clampf(dlg["x"] - cam, 50.0, 590.0)
	c.draw_colored_polygon(PackedVector2Array([Vector2(sx - 8, 118), Vector2(sx + 8, 118), Vector2(sx, 130)]), Art.CREAM)
	Art.paragraph(c, Vector2(42, 80), line.substr(0, int(dlg["shown"])), 556.0, 9, Color.WHITE, 12.0)
	Art.text(c, Vector2(600, 112), "J >" if int(t * 3) % 2 == 0 else "J  ", 7, Art.GOLD, 2, 1)


func _draw_shop(c: CanvasItem) -> void:
	c.draw_rect(Rect2(0, 0, 640, 360), Color(0, 0, 0, 0.6))
	var r := Rect2(100, 50, 440, 250)
	UI.panel(c, r, "JUNKWALA'S STALL  (CURRENCY: JUNK)")
	Art.text(c, Vector2(530, 66), "JUNK: %d" % Game.state["junk"], 9, Art.GOLD, 2, 1)
	var rows: Array = []
	for it in SHOP:
		var own: String = "  [OWNED]" if it.has("id") and Game.state["upgrades"].has(it["id"]) else ""
		rows.append("%s  - %d JUNK%s" % [it["name"], it["price"], own])
	rows.append("LEAVE (EMPTY HANDED, FULL OF REGRET)")
	UI.list(c, Vector2(120, 92), rows, shop_cur, 9, 8, 400.0)
	var desc := "COME BACK ANYTIME."
	if shop_cur < SHOP.size():
		desc = SHOP[shop_cur]["desc"]
	Art.paragraph(c, Vector2(116, 262), desc, 400.0, 8, Art.CREAM, 11.0)
	Art.text(c, Vector2(320, 290), "UP/DOWN: SELECT   J: BUY   K: LEAVE", 7, Art.CREAM, 1, 1)


func _draw_caught(c: CanvasItem) -> void:
	c.draw_rect(Rect2(0, 0, 640, 360), Color(0, 0, 0, minf(1.0, ov_t * 3.0)))
	if ov_t < 0.3:
		return
	var sh := Vector2(sin(t * 60.0), cos(t * 47.0)) * 1.5
	Art.kid(c, Vector2(180, 340) + sh, Art.RED, 1, "attack", t, 4.2, {"shirt": Color("2a2a3a"), "pants": Color("1a1a24"), "glasses": true, "hair_style": "side", "hair": Color("5a5a5a"), "skin": Color("b87a50")})
	Art.kid(c, Vector2(500, 330), Game.COLORS.get(leader(), Color.WHITE), -1, "hit", t, 1.4)
	var ln: String = CAUGHT_LINES[(int(Game.state.get("coins", 0)) + int(px / 100.0)) % CAUGHT_LINES.size()]
	Art.text(c, Vector2(320, 60), ln.substr(0, int((ov_t - 0.3) * 30.0)), 14, Color.WHITE, 1, 3)
	if ov_t > 1.5:
		Art.stamp(c, Vector2(420, 190), "CAUGHT", clampf((ov_t - 1.5) * 2.0, 0.0, 1.0), Art.RED, 30)
	if ov_t > 2.6:
		Art.text(c, Vector2(320, 340), "(THE BELL WAS A TRAP. THE BELL IS ALWAYS A TRAP.)", 8, Art.CREAM, 1, 2)
