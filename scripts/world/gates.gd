extends RefCounted
## Field skills + gates for school.gd. One instance per school node: `gt = Gates.new(school)`.
## Hold-skills: hero MEASURE, sports SPRINT, duster ERASE. Press-skills: rage OUTBURST, tech DRONE, tycoon BRIBE/BELLY, pen FLICK/LOCKPICK.

const Art = preload("res://scripts/art/art.gd")
const Layout = preload("res://scripts/world/layout.gd")
const Ink = preload("res://scripts/art/ink.gd")
const Paint = preload("res://scripts/world/paint.gd")
const WDraw = preload("res://scripts/world/wdraw.gd")
const FLOOR := 320.0
const SKILL_OF := {"measure": "hero", "outburst": "rage", "pit": "sports", "timed": "sports", "drone": "tech", "bribe": "tycoon", "weak": "tycoon",
	"cupboard": "tycoon", "flick": "pen", "lock": "pen", "erase": "duster"}
const RANGE := {"measure": 170.0, "outburst": 90.0, "pit": 120.0, "timed": 140.0, "drone": 260.0, "bribe": 90.0, "weak": 110.0, "cupboard": 80.0, "flick": 700.0, "lock": 60.0, "erase": 80.0}
const SKILL_TXT := {"measure": "MEASURE", "outburst": "OUTBURST", "pit": "SPRINT", "timed": "SPRINT", "drone": "DRONE", "bribe": "BRIBE (NEEDS FOOD)", "weak": "BELLY SLAM (JUMP, THEN L)",
	"cupboard": "BELLY SHOVE", "flick": "FLICK", "lock": "LOCKPICK", "erase": "ERASE"}

var s  ## the school node
var list: Array = []
var sim := {}  ## debug: fake input {action: bool}
var vision := 0.0
var drone_on := false
var drone_pos := Vector2.ZERO
var drone_t := 0.0
var pens: Array = []
var fx: Array = []
var lock := {}
var slam := false
var hint_cd := 0.0
var erase_prog := 0.0
var erase_g := {}
var burst := 0.0


func _init(school) -> void:
	s = school


func held(a: String) -> bool:
	return bool(sim[a]) if sim.has(a) else Input.is_action_pressed(a)


func setup(room: Dictionary) -> void:
	list = []
	drone_on = false
	pens = []
	lock = {}
	for g0 in room.get("gates", []):
		var g: Dictionary = g0.duplicate(true)
		g["done"] = Game.flag(str(g["id"]))
		g["rev"] = 0.0
		g["prog"] = 0.0
		g["tt"] = 0.0
		g["state"] = "closed"
		g["slide"] = 0.0
		g["leave"] = 0.0
		list.append(g)


func skill_of(g: Dictionary) -> String:
	return SKILL_OF[g["type"]]


func dist_to(g: Dictionary) -> float:
	var px: float = s.px
	match g["type"]:
		"pit":
			return maxf(0.0, maxf(float(g["x"]) - px, px - (float(g["x"]) + float(g["w"]))))
		"weak":
			return maxf(0.0, maxf(float(g["x"]) - px, px - (float(g["x"]) + float(g["w"]))))
		"timed":
			return minf(absf(px - float(g["plate"])), absf(px - float(g["x"])))
		"cupboard":
			return absf(px - (float(g["x"]) + float(g["slide"])))
	return absf(px - float(g["x"]))


func in_range(g: Dictionary) -> bool:
	return dist_to(g) < float(RANGE[g["type"]])


func sprinting() -> bool:
	return s.leader() == "sports" and held("special") and not drone_on and s.overlay == "" and s.dlg.is_empty()


func is_solid(g: Dictionary) -> bool:
	if g["done"] and g["type"] != "bribe":
		return false
	match g["type"]:
		"outburst", "cupboard": return true
		"bribe": return g["leave"] <= 0.0 and not g["done"]
		"erase": return bool(g.get("solid", false))
		"timed": return g["state"] == "closed"
	return false


func wall_x(g: Dictionary) -> float:
	return float(g["x"]) + (float(g["slide"]) if g["type"] == "cupboard" else 0.0)


## One-way barrier: blocks rightward crossings only.
func clamp_move(x0: float, x1: float) -> float:
	if x1 <= x0:
		return x1
	for g in list:
		if is_solid(g):
			var w := wall_x(g) - 12.0
			if x0 <= w and x1 > w:
				x1 = w
	return x1


func pit_at(x: float) -> Dictionary:
	for g in list:
		if g["type"] == "pit" and x > float(g["x"]) + 6.0 and x < float(g["x"]) + float(g["w"]) - 6.0:
			return g
	return {}


# ================================================================ solving
func solve(g: Dictionary) -> void:
	if g["done"]:
		return
	g["done"] = true
	Game.state["flags"][str(g["id"])] = true
	var msg := ""
	if str(g.get("reward", "")) != "":
		msg = s.apply_give(str(g["reward"]))
	Sfx.play("super", -6.0)
	burst = 0.5
	fx.append({"k": "ring", "p": Vector2(float(g["x"]), float(g.get("y", 270.0))), "age": 0.0, "life": 0.6})
	fx.append({"k": "tburst", "p": Vector2(float(g["x"]), float(g.get("y", 270.0))), "age": 0.0, "life": 0.67, "size": 70.0})
	if msg != "":
		s._pop(msg, s.px, Art.GOLD, 2.8)
	var lines: Array = g.get("text", ["..."]).duplicate()
	s._say(str(g.get("label", "SECRET")), lines, float(g["x"]))
	Game.event.emit("gate", {"id": g["id"], "type": g["type"]})
	print("GATE SOLVED ", g["id"])


func _nearest(types: Array, undone := true) -> Dictionary:
	var best := {}
	var bd := 99999.0
	for g in list:
		if undone and g["done"]:
			continue
		if not types.has(g["type"]):
			continue
		var d := dist_to(g)
		if d < float(RANGE[g["type"]]) and d < bd:
			bd = d
			best = g
	return best


## Hint when the leader can't do the nearby gate. Returns true if a wrong-leader gate is near.
func _wrong_hint() -> bool:
	var me: String = s.leader()
	var best := {}
	var bd := 99999.0
	for g in list:
		if g["done"] or skill_of(g) == me:
			continue
		var d := dist_to(g)
		var lim: float = 450.0 if g["type"] == "flick" else float(RANGE[g["type"]])
		if d < lim and d < bd:
			bd = d
			best = g
	if best.is_empty():
		return false
	if hint_cd > 0.0:
		return true
	hint_cd = 1.2
	var need: String = skill_of(best)
	var who := str(Game.NAMES.get(need, "?"))
	var extra := "  (HE HASN'T JOINED YET.)"
	if Game.state.get("party", []).has(need):
		extra = "  (PRESS U TO TAG HIM IN.)"
	elif Game.state.get("roster", []).has(need):
		extra = "  (SWAP HIM IN AT A DESK OR BENCH.)"
	if best["type"] == "measure":
		s._pop("SOMETHING IS HIDDEN HERE. %s COULD MEASURE IT.%s" % [who, extra], s.px, Game.COLORS.get(need, Color.WHITE), 3.2)
	else:
		s._pop("%s NEEDS %s: %s.%s" % [str(best.get("label", "THIS")), who, str(SKILL_TXT[best["type"]]), extra], s.px, Game.COLORS.get(need, Color.WHITE), 3.4)
	Sfx.play("block", -8.0)
	return true


# ================================================================ input
func special_pressed() -> void:
	var me: String = s.leader()
	if drone_on:
		drone_on = false
		return
	match me:
		"rage": _outburst()
		"tech": _drone_start()
		"tycoon": _tycoon()
		"pen": _pen()
		"hero", "duster", "sports":
			_wrong_hint()


func _outburst() -> void:
	var g := _nearest(["outburst"])
	burst = 0.35
	Sfx.play("blast", -6.0)
	fx.append({"k": "blast", "p": Vector2(s.px + s.face * 60.0, s.py - 60.0), "age": 0.0, "life": 0.9})  # >= 0.4 s on screen
	fx.append({"k": "stamp", "p": Vector2(s.px + s.face * 60.0, s.py - 120.0), "age": 0.0, "life": 0.9, "text": "BOOM!", "col": Color("ff8a2a")})
	if g.is_empty():
		if not _wrong_hint():
			s._pop("KABIR SHOUTS AT THE WALLS. THE WALLS ARE UNMOVED. (NO CHARGE SPENT)", s.px, Game.COLORS["rage"], 2.2)
		return
	if int(Game.state.get("insults", 0)) < 1:
		s._pop("OUT OF INSULT CHARGES! GET ROASTED (TALK TO A KID WITH A ROAST LINE).", s.px, Art.RED, 3.0)
		Sfx.play("block", -8.0)
		return
	Game.state["insults"] = int(Game.state["insults"]) - 1
	s._pop("-1 INSULT CHARGE", s.px, Game.COLORS["rage"], 1.4)
	solve(g)


func _drone_start() -> void:
	drone_on = true
	drone_t = 6.0
	drone_pos = Vector2(s.px + s.face * 12.0, s.py - 90.0)
	Sfx.play("select", -4.0)
	s._pop("NEEL LAUNCHES THE DRONE. (ARROWS: FLY.  L: RECALL.  6s)", s.px, Game.COLORS["tech"], 2.2)


func _tycoon() -> void:
	var g := _nearest(["bribe"])
	if not g.is_empty():
		var items: Array = Game.state["items"]
		var food := ""
		for f in ["samosa", "paratha", "juice"]:
			if items.has(f):
				food = f
				break
		if food == "":
			s._pop("A BRIBE NEEDS FOOD. (SAMOSA / PARATHA / JUICE.)  THE CANTEEN SELLS THEM.", s.px, Art.RED, 3.0)
			Sfx.play("block", -8.0)
			return
		items.erase(food)
		fx.append({"k": "arc", "p": Vector2(s.px, s.py - 70.0), "to": Vector2(float(g["x"]), FLOOR - 60.0), "age": 0.0, "life": 1.0, "icon": food})
		fx.append({"k": "stamp", "p": Vector2(float(g["x"]), FLOOR - 120.0), "age": 0.0, "life": 1.0, "text": "YUM!", "col": Color("ffd24a")})
		g["leave"] = 0.01
		s._pop("GOLU OFFERS A %s. 'RESPECT FOR FOOD.'" % food.to_upper(), s.px, Game.COLORS["tycoon"], 2.0)
		return
	if not s.on_ground:
		slam = true
		s.vy = 650.0
		s.vx = 0.0
		Sfx.play("whoosh", -4.0)
		return
	g = _nearest(["cupboard"])
	if not g.is_empty():
		var dx: float = wall_x(g) - float(s.px)
		if dx > -20.0 and s.face > 0 or absf(dx) < 40.0:
			g["slide"] = 0.001
			s.shake = 0.3
			Sfx.play("hit3", -4.0)
			return
	if not _wrong_hint():
		s._pop("GOLU'S BELLY IS READY. (JUMP, THEN L, TO GROUND-POUND. L NEXT TO A CUPBOARD TO SHOVE.)", s.px, Game.COLORS["tycoon"], 2.4)


func _pen() -> void:
	var g := _nearest(["lock"])
	if not g.is_empty() and s.on_ground:
		lock = {"g": g, "cur": 0.0, "dir": 1.0, "zone": randf_range(0.25, 0.75), "w": 0.09, "msg": "", "msg_t": 0.0}
		s.overlay = "lock"
		Sfx.play("select")
		return
	var ang := 0.0
	if held("up"):
		ang = -0.45
	elif held("down"):
		ang = 0.2
	var o := Vector2(s.px + s.face * 24.0, s.py - 70.0)
	# gentle aim assist toward a flick target in that direction
	for k in list:
		if k["type"] == "flick" and not k["done"]:
			var dv := Vector2(float(k["x"]), float(k["y"])) - o
			if dv.x * s.face > 0.0 and absf(dv.angle_to(Vector2(s.face, 0.0).rotated(ang * s.face))) < 0.2:
				ang = (dv * Vector2(s.face, 1.0)).angle()
	pens.append({"p": o, "v": Vector2(cos(ang) * s.face, sin(ang)) * 340.0, "life": 1.5})
	fx.append({"k": "stamp", "p": Vector2(s.px + s.face * 30.0, s.py - 100.0), "age": 0.0, "life": 0.6, "text": "THWIP!", "col": Color("9ad0ff")})
	Sfx.play("whoosh", -4.0, 1.4)


func input(e: InputEvent) -> bool:
	## lockpick overlay
	if s.overlay != "lock":
		return false
	if e.is_action_pressed("special") or e.is_action_pressed("confirm") or e.is_action_pressed("cancel"):
		if e.is_action_pressed("cancel"):
			s.overlay = ""
			return true
		lock_try()
		return true
	return true


func lock_try() -> void:
	var d: float = absf(float(lock["cur"]) - float(lock["zone"]))
	if d <= float(lock["w"]):
		s.overlay = ""
		var g: Dictionary = lock["g"]
		Sfx.play("coin")
		solve(g)
	else:
		lock["msg"] = "SNAP! (TOO %s)" % ("EARLY" if lock["cur"] < lock["zone"] else "LATE")
		lock["msg_t"] = 0.6
		lock["zone"] = randf_range(0.2, 0.8)
		Sfx.play("block", -6.0)


# ================================================================ per-frame
func tick(d: float) -> void:
	hint_cd = maxf(0.0, hint_cd - d)
	burst = maxf(0.0, burst - d)
	var me: String = s.leader()
	var frozen: bool = not s.dlg.is_empty() or (s.overlay != "" and s.overlay != "lock")
	# --- measure vision
	var want: bool = me == "hero" and held("special") and not frozen and not drone_on and s.overlay == ""
	vision = clampf(vision + (4.0 if want else -5.0) * d, 0.0, 1.0)
	for g in list:
		if g["type"] == "measure" and not g["done"]:
			if vision > 0.9 and absf(s.px - float(g["x"])) < float(RANGE["measure"]):
				g["rev"] += d / 0.9
				if g["rev"] >= 1.0:
					solve(g)
			else:
				g["rev"] = maxf(0.0, g["rev"] - d * 0.5)
	# --- erase
	erase_g = {}
	if me == "duster" and held("special") and not frozen and s.overlay == "":
		erase_g = _nearest(["erase"])
	for g in list:
		if g["type"] == "erase" and not g["done"]:
			if not erase_g.is_empty() and erase_g["id"] == g["id"]:
				g["prog"] += d / 1.0
				if randf() < 0.5:
					fx.append({"k": "dust", "p": Vector2(float(g["x"]) + randf_range(-16.0, 16.0), float(g["y"]) + randf_range(-14.0, 14.0)), "age": 0.0, "life": 0.5})
				if g["prog"] >= 1.0:
					solve(g)
			else:
				g["prog"] = maxf(0.0, g["prog"] - d * 0.6)
	# --- sports: timed shutters / pits
	for g in list:
		match g["type"]:
			"timed":
				if g["done"]:
					g["state"] = "open"
				elif g["state"] == "closed":
					if s.on_ground and absf(s.px - float(g["plate"])) < 16.0 and s.overlay == "":
						g["state"] = "open"
						g["tt"] = float(g["t"])
						Sfx.play("select")
						s._pop("PLATE PRESSED! THE SHUTTER IS RISING... RUN!", s.px, Game.COLORS["sports"], 1.6)
				else:
					g["tt"] -= d
					if s.px > float(g["x"]) + 22.0:
						solve(g)
					elif g["tt"] <= 0.0:
						g["state"] = "closed"
						Sfx.play("hit3", -4.0)
						if s.px > float(g["x"]) - 12.0:
							pass
			"pit":
				if not g["done"] and s.px > float(g["x"]) + float(g["w"]) + 8.0 and s.py <= FLOOR + 1.0 and s.vy == 0.0:
					solve(g)
			"bribe":
				if g["leave"] > 0.0 and not g["done"]:
					g["leave"] += d
					if g["leave"] > 1.0:
						solve(g)
				if g["done"]:
					g["leave"] += d
			"cupboard":
				if g["slide"] > 0.0 and g["slide"] < 70.0:
					g["slide"] = minf(70.0, g["slide"] + 150.0 * d)
					if g["slide"] >= 70.0:
						solve(g)
				elif g["done"]:
					g["slide"] = 70.0
	# --- drone
	if drone_on:
		drone_t -= d
		var v := Vector2(float(held("right")) - float(held("left")), float(held("down")) - float(held("up")))
		drone_pos += v.normalized() * 150.0 * d
		drone_pos.x = clampf(drone_pos.x, 20.0, s.W - 20.0)
		drone_pos.y = clampf(drone_pos.y, 30.0, FLOOR - 6.0)
		for g in list:
			if g["type"] == "drone" and not g["done"]:
				var need := 0.35 if g.get("kind", "switch") == "switch" else 1.1
				if drone_pos.distance_to(Vector2(float(g["x"]), float(g["y"]))) < 20.0:
					g["prog"] += d / need
					if g["prog"] >= 1.0:
						solve(g)
				else:
					g["prog"] = maxf(0.0, g["prog"] - d)
		if drone_t <= 0.0:
			drone_on = false
			s._pop("DRONE BATTERY DEAD. (NEEL: 'IT WAS 4%. I SAID 4%.')", s.px, Game.COLORS["tech"], 2.0)
	# --- pen projectiles
	for p in pens:
		p["p"] += p["v"] * d
		p["life"] -= d
		for g in list:
			if g["type"] == "flick" and not g["done"] and Vector2(float(g["x"]), float(g["y"])).distance_to(p["p"]) < 16.0:
				p["life"] = 0.0
				solve(g)
	pens = pens.filter(func(p): return p["life"] > 0.0)
	# --- lockpick bar
	if s.overlay == "lock":
		lock["cur"] += float(lock["dir"]) * d * 0.9
		if lock["cur"] > 1.0 or lock["cur"] < 0.0:
			lock["dir"] = -lock["dir"]
			lock["cur"] = clampf(lock["cur"], 0.0, 1.0)
		lock["msg_t"] = maxf(0.0, lock["msg_t"] - d)
	for f in fx:
		f["age"] += d
	fx = fx.filter(func(f): return f["age"] < f["life"])


## Called by the school when the tycoon lands from a slam.
func landed() -> void:
	if not slam:
		return
	slam = false
	s.shake = 0.35
	Sfx.play("hit3", -2.0)
	fx.append({"k": "shock", "p": Vector2(s.px, FLOOR), "age": 0.0, "life": 0.9})
	fx.append({"k": "stamp", "p": Vector2(s.px, FLOOR - 70.0), "age": 0.0, "life": 0.9, "text": "THUD!", "col": Color("ff7ab0")})
	fx.append({"k": "smoke", "p": Vector2(s.px, FLOOR - 22.0), "age": 0.0, "life": 0.67, "size": 60.0})
	for g in list:
		if g["type"] == "weak" and not g["done"] and s.px > float(g["x"]) - 14.0 and s.px < float(g["x"]) + float(g["w"]) + 14.0:
			solve(g)
			return


# ================================================================ drawing
func col_of(g: Dictionary) -> Color:
	return Game.COLORS.get(skill_of(g), Color.WHITE)


func draw_back(c: CanvasItem) -> void:
	for g in list:
		var x: float = float(g["x"])
		if x < s.cam - 260.0 - float(g.get("w", 0.0)) or x > s.cam + 900.0:
			continue
		match g["type"]:
			"measure": _d_measure(c, g)
			"outburst": _d_wall(c, g)
			"timed": _d_timed(c, g)
			"pit": _d_pit(c, g)
			"drone": _d_drone(c, g)
			"bribe": _d_bribe(c, g)
			"weak": _d_weak(c, g)
			"cupboard": _d_cupboard(c, g)
			"flick": _d_flick(c, g)
			"lock": _d_lock(c, g)
			"erase": _d_erase(c, g)
		_d_tag(c, g)


func _d_tag(c: CanvasItem, g: Dictionary) -> void:
	if g["done"] or g["type"] == "measure":
		return
	var gx: float = float(g["x"]) + (float(g["w"]) / 2.0 if g.has("w") else 0.0)
	var d := dist_to(g)
	if d > 190.0 and g["type"] != "flick":
		return
	var col := col_of(g)
	var y := FLOOR - 150.0 if g["type"] not in ["drone", "flick"] else float(g["y"]) - 30.0
	if g["type"] == "pit" or g["type"] == "weak":
		y = 292.0
	var txt := "%s: %s" % [str(Game.NAMES.get(skill_of(g), "?")), str(SKILL_TXT[g["type"]])]
	Paint.strip(c, Vector2(gx, y), txt, 7.0, col.lerp(Color("f6efdc"), 0.55))


func _d_measure(c: CanvasItem, g: Dictionary) -> void:
	var p := Vector2(float(g["x"]), float(g["y"]))
	if g["done"]:
		Paint.icon(c, "crack_hidden", p, 40.0, {"alpha": 0.9, "shadow": false})
		return
	var a: float = vision * clampf(1.0 - (absf(s.px - p.x) - 90.0) / 100.0, 0.0, 1.0)
	if a <= 0.01:
		return
	Paint.icon(c, "crack_hidden", p, 40.0, {"alpha": a * 0.8, "shadow": false})
	var col := Color(1.0, 0.86, 0.35, a)
	for i in 14:  # dashed gold chalk circle
		var a0: float = i * TAU / 14.0 + s.t * 0.4
		c.draw_arc(p, 24.0, a0, a0 + TAU / 28.0, 4, col, 2.4)
	Ink.letter(c, p + Vector2(0, -32), "?", 18, Color(Game.COLORS["hero"], a), {"outline": 2, "align": 1, "skew": 0.12})
	if g["rev"] > 0.0:
		c.draw_arc(p, 30.0, -PI / 2.0, -PI / 2.0 + TAU * clampf(g["rev"], 0.0, 1.0), 20, Art.GOLD, 3.5)


func _d_wall(c: CanvasItem, g: Dictionary) -> void:
	var x: float = float(g["x"])
	if g["done"]:
		c.draw_rect(Rect2(x - 22, FLOOR - 124, 44, 124), Color(0.04, 0.02, 0.06))
		Paint.prop(c, "wall_rubble", x, FLOOR + 2.0, 36.0, {"w": 64.0})
		return
	var tex := Paint.prop_tex("wall_cracked")
	var near_me: bool = absf(float(s.px) - x) < 90.0
	var o := {"w": 58.0, "glow": (0.5 + 0.4 * sin(s.t * 4.0)) if near_me else 0.0, "mod": Color(1.5, 1.2, 1.2) if s.shake > 0.0 else Color.WHITE, "shadow": false}
	Paint.prop(c, "wall_cracked", x, FLOOR, 128.0, o)


func _d_timed(c: CanvasItem, g: Dictionary) -> void:
	var x: float = float(g["x"])
	var pl: float = float(g["plate"])
	# pressure plate: yellow/black hazard slab
	if Paint.prop_tex("plate_up") != null:
		var pressed: bool = g["state"] == "open"
		Paint.prop(c, "plate_down" if pressed else "plate_up", pl, 330.0, 20.0 if pressed else 28.0, {"w": 56.0, "shadow": false})
	else:
		Ink.poly(c, [Vector2(pl - 20, 314), Vector2(pl + 20, 314), Vector2(pl + 24, 322), Vector2(pl - 24, 322)], Color("ffd21f"), 1.6)
	Paint.strip(c, Vector2(pl, 300), "PLATE", 6.0, Color("ffe880"))
	var rise: float = 0.0
	if g["state"] == "open":
		rise = clampf((float(g["t"]) - float(g["tt"])) / 0.25, 0.0, 1.0) if not g["done"] else 1.0
		if not g["done"] and g["tt"] < 0.35:
			rise = clampf(float(g["tt"]) / 0.35, 0.0, 1.0)
	var tex := Paint.prop_tex("shutter_timed")
	if tex != null:
		var h := 130.0
		var w: float = h * tex.get_size().x / tex.get_size().y
		var vis_h: float = h * (1.0 - 0.9 * rise)
		var src := Rect2(0, 0, tex.get_size().x, tex.get_size().y * (1.0 - 0.9 * rise))
		Paint.shadow(c, Vector2(x, FLOOR), w * 0.5, 0.3)
		c.draw_texture_rect_region(tex, Rect2(x - w / 2.0, FLOOR - h, w, vis_h), src)
	if g["state"] == "open" and not g["done"]:
		var fr: float = clampf(g["tt"] / g["t"], 0.0, 1.0)
		Ink.poly(c, [Vector2(x - 32, 174), Vector2(x + 32, 173), Vector2(x + 32, 179), Vector2(x - 32, 180)], Color(0.1, 0.07, 0.13), 1.2)
		if fr > 0.02:
			c.draw_rect(Rect2(x - 31, 175, 62.0 * fr, 3), Color("ffd21f"))


func _d_pit(c: CanvasItem, g: Dictionary) -> void:
	var x: float = float(g["x"])
	var w: float = float(g["w"])
	Ink.poly(c, [Vector2(x, 316), Vector2(x + w, 316), Vector2(x + w - 6, 340), Vector2(x + 6, 340)], Color(0.04, 0.02, 0.07), 1.8)
	if Paint.prop_tex("pit") != null:
		Paint.prop(c, "pit", x + w / 2.0, 342.0, 34.0, {"w": w + 40.0, "shadow": false})
	for k in int(w / 14.0):
		c.draw_rect(Rect2(x + 10 + k * 14.0, 322 + (k % 3) * 6, 2, 10), Color(1, 1, 1, 0.05))
	for edge in [x - 9.0, x + w]:  # hazard tape posts
		for k in 3:
			Ink.poly(c, [Vector2(edge, 312 + k * 3), Vector2(edge + 9, 312 + k * 3), Vector2(edge + 9, 314 + k * 3), Vector2(edge, 314 + k * 3)], Color("ffd21f") if k % 2 == 0 else Ink.INK, 0.5)
	if g["done"]:
		return
	var rx: float = float(g.get("rx", x + w + 30.0))
	Paint.icon(c, "coin", Vector2(rx, 286 - absf(sin(s.t * 3.0)) * 5.0), 20.0, {"glow": 0.4})


func _d_drone(c: CanvasItem, g: Dictionary) -> void:
	var p := Vector2(float(g["x"]), float(g["y"]))
	var col: Color = Game.COLORS["tech"]
	Paint.icon(c, "vent_broken" if g["done"] and Paint.prop_tex("vent_broken") != null else "vent", Vector2(p.x, FLOOR - 64.0), 28.0, {"shadow": false})
	if g.get("kind", "switch") == "cctv":
		Paint.icon(c, "cctv", p, 30.0, {"shadow": false, "mod": Color.WHITE if not g["done"] else Color(0.7, 1.0, 0.8)})
		Ink.dot(c, p + Vector2(-6, -4), 2.0, Color("ff3030") if int(s.t * 2) % 2 == 0 and not g["done"] else Color("30a050"))
	else:
		Paint.icon(c, "switch_on" if g["done"] else "switch_off", p, 28.0, {"shadow": false})
	if g["prog"] > 0.0 and not g["done"]:
		c.draw_arc(p, 22.0, -PI / 2.0, -PI / 2.0 + TAU * g["prog"], 18, col, 3.0)


func _d_bribe(c: CanvasItem, g: Dictionary) -> void:
	var x: float = float(g["x"]) + (float(g["leave"]) * 70.0 if g["leave"] > 0.0 else 0.0)
	if g["done"] and g["leave"] > 4.0:
		return
	var leaving: bool = g["leave"] > 0.0
	Paint.char(c, "gate:bribe:" + str(g["id"]), {"id": "prefect", "tint": Color.WHITE, "scale": 1.0}, Vector2(x, FLOOR), -1 if not leaving else 1, "walk" if leaving else "idle", s.t, 1.05)
	if not leaving:
		Paint.strip(c, Vector2(x, FLOOR - 140.0), "NO ENTRY!  (RULES ARE RULES)", 7.0, Color("ffc8c0"))
		Ink.stroke(c, [Vector2(x - 34, 306), Vector2(x - 8, 310), Vector2(x + 20, 306)], 3.0, 3.0, Color("ff5aa0"))
	else:
		Ink.letter(c, Vector2(x, FLOOR - 140.0), "MMM.", 12, Color("ff7ab8"), {"outline": 2, "align": 1, "skew": 0.15})


func _d_weak(c: CanvasItem, g: Dictionary) -> void:
	var x: float = float(g["x"])
	var w: float = float(g["w"])
	if g["done"]:
		Ink.poly(c, [Vector2(x, 318), Vector2(x + w, 318), Vector2(x + w - 4, 336), Vector2(x + 4, 336)], Color(0.03, 0.02, 0.05), 1.6)
		for k in 4:
			Paint.icon(c, "wall_rubble", Vector2(x + 6 + k * (w / 3.0), 318), 8.0, {"shadow": false, "w": 14.0})
		return
	var tex := Paint.prop_tex("floor_weak")
	if tex != null:
		c.draw_texture_rect(tex, Rect2(x, 314, w, 14), false)
		c.draw_rect(Rect2(x, 314, w, 14), Ink.INK, false, 1.4)
	var bob := absf(sin(s.t * 3.0)) * 4.0
	Paint.prop(c, "arrow_marker", x + w / 2.0, 306.0 - bob, 18.0, {"rot": PI, "shadow": false, "cy": 296.0 - bob})


func _d_cupboard(c: CanvasItem, g: Dictionary) -> void:
	var x: float = float(g["x"]) + float(g["slide"])
	Paint.prop(c, "cupboard_wheels", x, FLOOR, 104.0, {"mod": Color.WHITE if not g["done"] else Color(0.8, 0.75, 0.7), "glow": 0.4 * (0.5 + 0.5 * sin(s.t * 4.0)) if not g["done"] and dist_to(g) < 100.0 else 0.0})
	if not g["done"]:
		Ink.letter(c, Vector2(x - 34, FLOOR - 40), ">>", 14, Color("ff7ab8"), {"outline": 2, "align": 1})


func _d_flick(c: CanvasItem, g: Dictionary) -> void:
	var p := Vector2(float(g["x"]), float(g["y"]))
	var col: Color = Game.COLORS["pen"]
	Paint.icon(c, "switch_on" if g["done"] else "switch_off", p, 30.0, {"shadow": false})
	if not g["done"]:
		Ink.ring(c, p, 20.0 + sin(s.t * 4.0) * 1.5, 1.6, Color(col, 0.7), 0.6)
		if s.leader() == "pen":
			var dv := (p - Vector2(s.px, s.py - 70.0))
			if dv.x * s.face > 0.0:
				for k in 8:
					Ink.dot(c, Vector2(s.px, s.py - 70.0) + dv * (k / 8.0), 1.4, Color(col, 0.5))


func _d_lock(c: CanvasItem, g: Dictionary) -> void:
	var x: float = float(g["x"])
	var open: bool = g["done"]
	Paint.prop(c, "locker_open" if open else "locker_closed", x + (8.0 if open else 0.0), FLOOR, 112.0, {"glow": 0.4 * (0.5 + 0.5 * sin(s.t * 4.0)) if not open and dist_to(g) < 90.0 else 0.0})
	if not open:
		Paint.icon(c, "padlock", Vector2(x + 3, FLOOR - 40.0), 18.0, {"shadow": false})


func _d_erase(c: CanvasItem, g: Dictionary) -> void:
	var p := Vector2(float(g["x"]), float(g["y"]))
	var col: Color = Game.COLORS["duster"]
	var a: float = 0.0 if g["done"] else 1.0 - clampf(g["prog"], 0.0, 1.0)
	if g.get("solid", false):
		if not g["done"]:
			Paint.icon(c, "seal", p + Vector2(0, 8), 72.0, {"alpha": a, "shadow": false, "glow": 0.0})
		return
	for k in 3:  # chalk scribbles
		var yy: float = p.y - 14 + k * 14
		Ink.stroke(c, [Vector2(p.x - 22, yy), Vector2(p.x - 9, yy - 6), Vector2(p.x + 2, yy + 5), Vector2(p.x + 12, yy - 5), Vector2(p.x + 23, yy)], 2.4, 1.4, Color(1, 0.97, 0.85, 0.9 * a))
	if not g["done"]:
		c.draw_arc(p, 28.0, 0.0, TAU, 20, Color(col, 0.5 * a + 0.2), 1.6)
		if g["prog"] > 0.0:
			c.draw_arc(p, 34.0, -PI / 2.0, -PI / 2.0 + TAU * g["prog"], 18, col, 3.0)


func draw_front(c: CanvasItem) -> void:
	WDraw.draw_fx(c, fx, s.t)
	# --- pens (FLICK): pen sprite projectile
	for p in pens:
		var d: Vector2 = p["v"].normalized()
		for k in 4:  # streak trail so the flick reads
			Paint.icon(c, "pen", p["p"] - d * (10.0 * (k + 1)), 30.0, {"rot": d.angle() + PI / 2.0, "shadow": false, "alpha": 0.22 - k * 0.04})
		Paint.icon(c, "pen", p["p"], 34.0, {"rot": d.angle() + PI / 2.0, "shadow": false, "glow": 0.5})
	# --- erase swipe: the duster sprite sweeping + chalk puffs
	if not erase_g.is_empty():
		var sw: float = sin(s.t * 18.0) * 16.0
		Paint.icon(c, "duster", Vector2(float(erase_g["x"]) + sw, float(erase_g["y"])), 20.0, {"rot": sw * 0.03, "shadow": false})
		Paint.fx(c, "chalk", Vector2(float(erase_g["x"]) - sw, float(erase_g["y"])), 28.0, fmod(s.t * 6.0, 0.66), Color(1, 1, 1, 0.6))
	# --- sprint: speed lines
	if sprinting() and absf(s.vx) > 100.0:
		Ink.speed_lines(c, Vector2(s.px - s.face * 40.0, s.py - 50.0), 36.0, 110.0, 10, Color(1, 0.95, 0.5, 0.45), int(s.t * 20.0), 1.8)
	# --- measure: gold chalk scan wave
	if vision > 0.0:
		var r: float = 170.0 * vision
		var p := Vector2(s.px, s.py - 54.0)
		var wave: float = fmod(s.t * 1.4, 1.0)
		for i in 28:
			var a0: float = i * TAU / 28.0 + s.t * 0.5
			c.draw_arc(p, r, a0, a0 + TAU / 56.0, 3, Color(1.0, 0.85, 0.3, 0.8 * vision), 2.4)
		c.draw_arc(p, r * wave, 0.0, TAU, 40, Color(1.0, 0.9, 0.5, 0.55 * vision * (1.0 - wave)), 3.0)
		for pl in s.all_plats():
			var rr: Rect2 = pl
			if absf(rr.get_center().x - p.x) < r + rr.size.x / 2.0:
				c.draw_rect(rr, Color(1.0, 0.85, 0.3, 0.85 * vision), false, 1.6)
		for k in 8:  # ruler ticks
			var a: float = k * TAU / 8.0
			c.draw_line(p + Vector2(cos(a), sin(a)) * (r - 10.0), p + Vector2(cos(a), sin(a)) * r, Color(1, 0.9, 0.4, 0.7 * vision), 2.0)
	# --- drone
	if drone_on:
		var d := drone_pos
		c.draw_line(Vector2(s.px, s.py - 80.0), d, Color(Game.COLORS["tech"], 0.25), 1.0)
		Paint.icon(c, "drone", d + Vector2(0, sin(s.t * 12.0) * 1.5), 46.0, {"shadow": false, "flip": false})
		Ink.ring(c, d, 24.0, 1.4, Color(Game.COLORS["tech"], 0.6), 0.5)


## HUD pieces (screen space).
func draw_hud(c: CanvasItem) -> void:
	if drone_on:
		Ink.letter(c, Vector2(320, 300), "DRONE CAM  %.1fs   ARROWS: FLY   L: RECALL" % maxf(0.0, drone_t), 10, Game.COLORS["tech"], {"kind": "label", "outline": 2.5, "align": 1})
	if vision > 0.1:
		c.draw_rect(Rect2(0, 0, 640, 360), Color(0.02, 0.05, 0.12, 0.25 * vision))
		Ink.letter(c, Vector2(320, 288), "MEASURE: HOLD L.  CHALK OUTLINES = HIDDEN THINGS", 9, Color("ffe8a0"), {"kind": "label", "outline": 2.5, "align": 1})
	if burst > 0.0 and s.leader() == "rage":
		c.draw_rect(Rect2(0, 0, 640, 360), Color(1, 0.5, 0.1, burst * 0.25))
	if s.overlay == "lock":
		var r := Rect2(150, 120, 340, 100)
		c.draw_rect(Rect2(0, 0, 640, 360), Color(0, 0, 0, 0.45))
		Ink.poly(c, [r.position + Vector2(4, 0), Vector2(r.end.x, r.position.y + 2), r.end - Vector2(4, 0), Vector2(r.position.x, r.end.y - 2)], Color(0.1, 0.07, 0.14), 3.0)
		Paint.icon(c, "padlock", Vector2(r.position.x + 24, r.position.y + 28), 34.0, {"shadow": false})
		Ink.letter(c, Vector2(r.position.x + 48, r.position.y + 30), "LOCKPICK: PRESS L / J IN THE GREEN", 12, Game.COLORS["pen"], {"kind": "label", "outline": 2})
		var bar := Rect2(r.position.x + 20, r.position.y + 50, 300, 16)
		Ink.poly(c, Vector2Array_rect(bar), Color(0.2, 0.2, 0.25), 1.6)
		var zx: float = bar.position.x + (float(lock["zone"]) - float(lock["w"])) * bar.size.x
		c.draw_rect(Rect2(zx, bar.position.y, float(lock["w"]) * 2.0 * bar.size.x, bar.size.y), Color("50e070"))
		var cx: float = bar.position.x + float(lock["cur"]) * bar.size.x
		Ink.poly(c, Vector2Array_rect(Rect2(cx - 2.5, bar.position.y - 5, 5, bar.size.y + 10)), Color.WHITE, 1.2)
		if lock["msg_t"] > 0.0:
			Ink.letter(c, Vector2(320, r.end.y - 10), str(lock["msg"]), 12, Art.RED, {"kind": "label", "outline": 2, "align": 1})


static func Vector2Array_rect(r: Rect2) -> PackedVector2Array:
	return PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
