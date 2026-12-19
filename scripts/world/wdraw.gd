extends RefCounted
## School-mode WORLD drawing (entities on the painted backdrop). All static; `s` = the school node. See paint.gd for the helpers.

const Art = preload("res://scripts/art/art.gd")
const Ink = preload("res://scripts/art/ink.gd")
const Paint = preload("res://scripts/world/paint.gd")
const Cards = preload("res://scripts/world/cards.gd")
const Sprites = preload("res://scripts/art/sprites.gd")
const Layout = preload("res://scripts/world/layout.gd")

const FLOOR := 320.0
const GOLD := Color("ffd24a")
const SIGNS := [
	["BLACKBOARD", "", 0], ["CARVED", "", 0], ["LAMPS", "", 0], ["SHOE RACK", "shoe_rack", 96], ["CRACK", "", 0], ["TRUNK", "trunk", 52], ["RUNE", "", 0], ["ANSWER", "answer_stack", 36],
	["WORKBENCH", "desk", 56], ["CLIPBOARD", "register", 30], ["SLEEPING SPOT", "tulsi", 56], ["PHOTO", "", 0], ["QUESTION", "answer_stack", 36],
]


static func vis(s, x: float, m := 90.0) -> bool:
	return x > s.cam - m and x < s.cam + 640.0 + m


static func pulse(s, sp := 5.0) -> float:
	return 0.55 + 0.45 * sin(s.t * sp)


static func is_near(s, kind: String, key, v) -> bool:
	return not s.near.is_empty() and s.near.get("kind", "") == kind and s.near.get(key) == v


# ================================================================ main
static func world(s) -> void:
	var c: CanvasItem = s.ents
	for pl in s.R.get("plats", []):
		ledge(s, c, pl)
	for h in s.R.get("hazards", []):
		if vis(s, float(h["x"]) + 40.0, 120.0):
			acid(s, c, h)
	for pd in s.R.get("pendulums", []):
		var bob: Vector2 = s._pend_pos(float(pd["x"]))
		Ink.stroke(c, [Vector2(pd["x"], 0), bob], 2.0, 2.0, Color("6a6a7a"))
		Ink.blob(c, bob, 15.0, 15.0, Color("c0c8d0"), 1.6)
		Ink.blob(c, bob + Vector2(-4, -4), 4.0, 3.0, Color(1, 1, 1, 0.8), 0.0)
	for l in s.lockers:
		if vis(s, l["x"]):
			locker(s, c, l)
	s.gt.draw_back(c)
	s.qr.draw(c)
	for l in s.links:
		if vis(s, float(l["x"])):
			link(s, c, l)
	if not s.q.is_empty():
		var qx: float = s.q["cooler"]
		Paint.prop(c, "cooler", qx + 14.0, FLOOR, 110.0, {"glow": 0.0})
		Paint.strip(c, Vector2(qx + 14.0, FLOOR - 122.0), "WATER COOLER", 7.0)
		for k in 3:
			Paint.prop(c, "stanchion", qx - 70.0 - 60.0 * k, FLOOR, 58.0, {"flip": k % 2 == 1})
		if not s.q["done"] or s.overlay == "queue":
			for i in int(s.q["left"]):
				var nm := "QKID%d" % i
				Paint.char(c, "q%d" % i, Paint.npc_look(nm, "kid"), Vector2(qx - 50.0 * (i + 1), FLOOR), 1, "idle", s.t + i * 0.37)
	for p in s.R.get("pickups", []):
		if not Game.flag(p.get("flag", "pk_%s_%s" % [s.rid, p["id"]])) and vis(s, float(p["x"])):
			var pid: String = str(p["id"])
			var pp := "report_card" if p.has("card") else ("coin" if p.has("coins") else (pid if ["hockey", "javelin", "bat"].has(pid) else "junk"))
			pickup(s, c, float(p["x"]), float(p.get("y", FLOOR)), str(p.get("label", "?")), pp)
	for cd in s.R.get("cards", []):
		if not Cards.owned(cd["id"]) and vis(s, float(cd["x"])):
			pickup(s, c, float(cd["x"]), float(cd.get("y", FLOOR)), "REPORT CARD", "report_card_gold")
	if not s.ev.is_empty():
		var e: Dictionary = s.ev
		if e["kind"] == "plane":
			Paint.prop(c, "paper_plane", e["x"], e["y"] + 18.0, 36.0, {"flip": e["dir"] < 0, "shadow": false})
		elif e["kind"] == "dare":
			Paint.pillar(c, float(e["tx"]) - 13.0, 26.0)
			Paint.strip(c, Vector2(e["tx"], FLOOR - 130.0), "THAT ONE", 7.0, Color("fff3c0"))
			Paint.char(c, "ev:junior", Paint.npc_look("JUNIOR TOP", "kid"), Vector2(e["jx"], FLOOR), -int(e["dir"]), "idle", s.t, 0.85)
			Ink.star(c, Vector2(float(e["jx"]) - int(e["dir"]) * 22.0, FLOOR - 40.0), 7.0, Color("ffd24a"), 1.0, 4, s.t * 10.0)
	for ex in s.extras:
		if vis(s, float(ex["x"]), 60.0):
			var fx: int = ex["face"] if absf(s.px - float(ex["x"])) > 140.0 else (1 if s.px > float(ex["x"]) else -1)
			Paint.char(c, ex["key"], ex["look"], Vector2(ex["x"], FLOOR), fx, "idle", s.t + float(ex["ph"]) * 3.0, 1.0)
	var npcs: Array = s.R.get("npcs", [])
	for i in npcs.size():
		if vis(s, float(npcs[i]["x"])):
			npc(s, c, npcs[i], i)
	for e in s.enemies:
		if not e["dead"] and vis(s, float(e["x"]), 160.0):
			enemy(s, c, e)
	if s.timer_total > 0.0:
		dark(s, c)
	for p in s.parents:
		if vis(s, p["x"]):
			parent(s, c, p)
	if s.solo:
		lights_off(s, c)
	if s.rid == str(s.goal.get("room", "")):  # roam "stand": [ids] wait at the goal (the Monday walk: Kabir and Ishaan at the gate)
		var gx: float = float(s.goal.get("x", 0.0))
		for k in Array(s.params.get("stand", [])).size():
			var sid: String = str(s.params["stand"][k])
			Paint.char(c, "st:" + sid, sid, Vector2(gx + 70.0 + 50.0 * k, FLOOR), -1, "stand", s.t + 0.4 * k, 1.0)
	player(s, c)
	if s.dusk:
		dusk_tint(s, c)
	if s.timer_total > 0.0 or s.qr.stealth_active():
		for hx in s.R.get("hides", []):
			if vis(s, float(hx), 40.0):
				Paint.pillar(c, float(hx) - 13.0, 26.0)
				if not s.hiding and absf(float(hx) - s.px) < 26.0:
					Paint.strip(c, Vector2(float(hx), 226), "DOWN: HIDE", 7.0, Color("ffe8a0"))
		if s.hiding:
			for k in [-1, 1]:
				Ink.blob(c, Vector2(s.px + s.face * 8 + k * 4, s.py - 62), 2.6, 3.4, Color.WHITE, 1.0)
	s.gt.draw_front(c)
	draw_fx(c, s.fxl, s.t)
	objective(s, c)
	if not s.near.is_empty():
		var by: float = FLOOR - 150.0 + sin(s.t * 6.0) * 3.0
		Paint.prop(c, "arrow_marker", float(s.near["x"]), by + 22.0, 26.0, {"rot": PI, "shadow": false, "cy": by})
		Paint.strip(c, Vector2(float(s.near["x"]), by - 18.0), ("LOCKED: " if s.near["kind"] == "link" and not Layout.link_ok(s.near["link"]) else "UP / J: ") + str(s.near["label"]), 7.0, Color("fff3c0"))


# ================================================================ fx
static func draw_fx(c: CanvasItem, list: Array, t: float) -> void:
	for f in list:
		var k: float = f["age"] / f["life"]
		match f["k"]:
			"ring":
				Ink.ring(c, f["p"], 8.0 + k * 50.0, 3.0 * (1.0 - k) + 0.5, Color(1, 0.95, 0.6, 1.0 - k), 1.0)
			"blast":
				Paint.fx(c, "explosion", f["p"], 130.0 + k * 30.0, f["age"])
			"smoke":
				Paint.fx(c, "smoke", f["p"], f.get("size", 80.0), f["age"])
			"chalk":
				Paint.fx(c, "chalk", f["p"], f.get("size", 60.0), f["age"])
			"tburst":
				Paint.fx(c, "teal_burst", f["p"], f.get("size", 60.0), f["age"])
			"dust":
				Ink.puff(c, f["p"] + Vector2(0, -k * 14.0), 4.0 + k * 3.0, 1.0 - k)
			"shock":  # belly slam: flat inked shock rings on the floor
				for j in 2:
					var kk := clampf(k - j * 0.15, 0.0, 1.0)
					var rx := 10.0 + kk * 90.0
					var pts := PackedVector2Array()
					for i in 20:
						pts.append(f["p"] + Vector2(cos(TAU * i / 20.0) * rx, sin(TAU * i / 20.0) * rx * 0.18))
					c.draw_polyline(pts + PackedVector2Array([pts[0]]), Color(1, 0.55, 0.75, (1.0 - kk)), 3.0)
			"arc":  # food bribe arc + heart
				var a: Vector2 = f["p"]
				var b: Vector2 = f["to"]
				var pp := a.lerp(b, minf(k * 1.6, 1.0)) + Vector2(0, -sin(minf(k * 1.6, 1.0) * PI) * 50.0)
				if k < 0.62:
					Paint.icon(c, str(f.get("icon", "samosa")), pp, 34.0, {"rot": k * 14.0, "glow": 0.4})
				else:
					Paint.heart(c, b + Vector2(0, -34.0 - (k - 0.62) * 50.0), 12.0 + (k - 0.62) * 18.0)
			"stamp":
				Ink.letter(c, f["p"] + Vector2(0, -k * 14.0), str(f["text"]), 20, f.get("col", GOLD), {"outline": 3, "align": 1, "skew": 0.15, "alpha": 1.0})


# ================================================================ props
static func ledge(s, c: CanvasItem, r: Rect2) -> void:
	if not vis(s, r.position.x + r.size.x / 2.0, r.size.x + 40.0):
		return
	var h: float = FLOOR - r.position.y  # the prop's top surface is the platform
	var names := ["desk", "crate", "mats_stack", "ledge_window"]
	var nm: String = names[int(r.position.x / 10.0) % 3] if h < 80.0 else "mats_stack"
	if h < 56.0:
		nm = "desk"
	if r.position.y < 230.0:  # high ledge: window sill / stacked desks
		nm = "ledge_window" if int(r.position.x / 10.0) % 2 == 0 else "desks_stacked"
	if nm == "ledge_window":
		Paint.prop(c, "mats_stack", r.position.x + r.size.x * 0.5, FLOOR, h + 2.0, {"w": r.size.x * 0.6})
		Paint.prop(c, "ledge_window", r.position.x + r.size.x * 0.5, r.position.y + 6.0, 26.0, {"w": r.size.x, "shadow": false})
		return
	var ns := Paint.prop_size(nm, h + 2.0)
	var n := maxi(1, int(round(r.size.x / maxf(ns.x, 1.0))))
	for k in n:
		Paint.prop(c, nm, r.position.x + r.size.x * (k + 0.5) / n, FLOOR + 1.0, h + 2.0, {"w": r.size.x / n + 2.0})


static func acid(s, c: CanvasItem, h: Dictionary) -> void:
	var gx: float = h["x"]
	var w: float = h["w"]
	if Paint.prop_tex("acid_1") != null:
		Paint.prop(c, "acid_1" if int(s.t * 3.0) % 2 == 0 else "acid_2", gx + w / 2, 334.0, 26.0, {"w": w + 24.0, "shadow": false})
	else:
		Ink.poly(c, Ink.blob_pts(Vector2(gx + w / 2, 322), w / 2 + 4, 6, int(gx), 0.12), Color("54e03a"), 1.5)
	for k in 5:
		var bp := Vector2(gx + 8 + k * (w / 5.0), 318 - fmod(s.t * 14.0 + k * 5.0, 12.0))
		Ink.blob(c, bp, 2.2, 2.2, Color("c8ff80"), 0.8)
	Paint.strip(c, Vector2(gx + w / 2, 296), "ACID", 7.0, Color("b8ff60"))


const LOCKER_H := 112.0


static func locker(s, c: CanvasItem, l: Dictionary) -> void:
	var x: float = l["x"] + (sin(s.t * 70.0) * 2.0 if l["shake"] > 0.0 else 0.0)
	var near_me: bool = not l["dead"] and absf(float(l["x"]) - s.px) < 50.0 and s.leader() != ""
	if l["dead"]:
		Paint.prop(c, "locker_open", x + 8.0, FLOOR, LOCKER_H)
	else:
		Paint.prop(c, "locker_closed", x, FLOOR, LOCKER_H, {"glow": (0.55 * pulse(s)) if near_me else 0.18 + 0.12 * pulse(s, 2.5), "mod": Color(1.0, 0.8, 0.8) if l["shake"] > 0.0 else Color.WHITE})
		# brass nameplate + glint so a smashable locker reads as interactive
		c.draw_rect(Rect2(x - 9, FLOOR - LOCKER_H + 14, 18, 7), Color("e0b040"))
		c.draw_rect(Rect2(x - 9, FLOOR - LOCKER_H + 14, 18, 7), Ink.INK, false, 1.0)
		Ink.star(c, Vector2(x + 14, FLOOR - LOCKER_H + 20), 2.5 + sin(s.t * 4.0 + x) * 1.2, Color(1, 1, 0.75), 0.8, 4, s.t)
		if str(l["loot"]).begins_with("card:"):
			Paint.icon(c, "report_card", Vector2(x, FLOOR - LOCKER_H - 12.0 + sin(s.t * 3.0) * 2.0), 18.0, {"alpha": 0.95})
	if near_me:
		Paint.strip(c, Vector2(x, FLOOR - LOCKER_H - 14.0), "J: SMASH", 6.5, Color("fff3c0"))


static func link(s, c: CanvasItem, l: Dictionary) -> void:
	var x: float = float(l["x"])
	var o: Dictionary = l["opts"]
	if o.get("hidden", false) and not Game.flag(str(o.get("gate", ""))):
		return
	var ok: bool = Layout.link_ok(l)
	var label: String = str(l["label"])
	var kind: String = str(l["kind"])
	var me: bool = is_near(s, "link", "x", x)
	match kind:
		"stair":
			var up: bool = label.contains("UP")
			var tex := Paint.panel_tex("stairwell_a")
			var r := Rect2(x - 54, FLOOR - 160, 108, 160)
			c.draw_rect(r.grow(3), Ink.INK)
			if tex != null:
				var ts := tex.get_size()
				var src := Rect2(ts.x * (0.66 if up else 0.07), ts.y * (0.13 if up else 0.36), ts.x * 0.2, ts.y * (0.8 if up else 0.62))
				c.draw_texture_rect_region(tex, r, src, Color.WHITE if ok else Color(0.5, 0.5, 0.55))
			c.draw_rect(r, Ink.INK, false, 1.6)
			Paint.prop(c, "arrow_marker", x, FLOOR - 170.0 + sin(s.t * 4.0) * 3.0, 22.0, {"rot": 0.0 if up else PI, "shadow": false, "cy": FLOOR - 184.0 + sin(s.t * 4.0) * 3.0})
			Paint.strip(c, Vector2(x, FLOOR - 206.0), label, 7.0, Color("fff3c0") if ok else Color("c0a0a0"))
		"hatch":
			var open: bool = Game.flag(str(o.get("gate", "")))
			if Paint.prop_tex("hatch_open") != null:
				Paint.prop(c, "hatch_open" if open else "hatch_closed", x, 336.0, 52.0 if open else 36.0, {"w": 80.0 if open else 74.0, "shadow": false})
			else:
				Ink.poly(c, [Vector2(x - 34, 318), Vector2(x + 34, 318), Vector2(x + 30, 330), Vector2(x - 30, 330)], Color(0.03, 0.02, 0.06) if open else Color("4a3220"), 1.6)
			if not open:
				Paint.icon(c, "padlock", Vector2(x, 324), 12.0)
			Paint.strip(c, Vector2(x, 300 + sin(s.t * 4.0) * 2.0), "v  " + label, 7.0, Color("fff3c0"))
		"secret":
			if Game.flag(str(o.get("gate", ""))):
				Paint.prop(c, "shelf_open", x, FLOOR, 130.0, {"glow": 0.5 * pulse(s) if me else 0.0})
			Paint.strip(c, Vector2(x, FLOOR - 160.0), label, 7.0, Color("ffe8a0"))
		_:
			var dh := 150.0
			var dn: String = "door_open" if (me and ok) else "door_closed"
			Paint.prop(c, dn, x, FLOOR, dh, {"glow": 0.6 * pulse(s) if me else 0.0, "mod": Color.WHITE if ok else Color(0.78, 0.74, 0.8)})
			if not ok:
				Paint.icon(c, "padlock", Vector2(x + 6, FLOOR - 66.0), 24.0)
			Paint.strip(c, Vector2(x, FLOOR - dh - 10.0), label, 7.0, Color("fff3c0") if ok else Color("e0b8b8"))


static func pickup(s, c: CanvasItem, x: float, y: float, label: String, pname: String) -> void:
	var by: float = y - 24.0 + sin(s.t * 3.0 + x) * 3.0
	Paint.shadow(c, Vector2(x, y), 12.0 - sin(s.t * 3.0 + x) * 2.0, 0.28)
	var big := pname in ["hockey", "javelin", "bat"]
	Paint.icon(c, pname, Vector2(x, by - (12.0 if big else 0.0)), 54.0 if big else 30.0, {"glow": 0.5 * pulse(s, 4.0)})
	var gl := Vector2(x + 12, by - 14)
	Ink.star(c, gl, 3.0 + sin(s.t * 8.0 + x), Color(1, 1, 0.7), 0.8, 4, s.t)
	Paint.strip(c, Vector2(x, by - 44.0 if big else by - 24.0), label, 6.0)


static func npc(s, c: CanvasItem, n: Dictionary, i: int) -> void:
	var x: float = n["x"]
	var f: int = 1 if s.px > x else -1
	var kind: String = n.get("kind", "kid")
	var me: bool = is_near(s, "npc", "i", i)
	var talking: bool = not s.dlg.is_empty() and str(s.dlg.get("name", "")) == str(n["name"])
	var glow: float = 0.6 * pulse(s) if me else 0.0
	var act: String = n.get("act", "talk")
	match kind:
		"kid", "teacher":
			var look: Dictionary = Paint.npc_look(str(n["name"]), kind)
			var oo := {}
			if me:
				oo["outline"] = Color(1.0, 0.85, 0.3, 0.9)
			var base: String = str(look.get("frame", ""))
			if base != "" and Sprites.has_frame("npc", base + "_walk1"):  # real walk/talk frames: wanderers walk, everyone else talks with the talk frame
				var fm: String = base
				if talking:
					fm = base + "_talk"
				elif n.get("moving", false):
					fm = base + ("_walk1" if int(s.t * 4.0) % 2 == 0 else "_walk2")
				look = look.duplicate()
				look["frame"] = fm
				var fdir: int = int(n.get("wdir", 1)) if (n.get("moving", false) and not me) else f
				Paint.char(c, "n:%s:%s" % [n["name"], fm], look, Vector2(x, FLOOR), fdir, "idle", s.t + x * 0.01, 1.0, oo)
			else:
				Paint.char(c, "n:" + str(n["name"]), look, Vector2(x, FLOOR), f, "talk" if talking else "idle", s.t + x * 0.01, 1.0, oo)
			if n.has("q") or act in ["duel", "gauntlet", "cooler"]:
				Paint.prop(c, "badge_excl", x, FLOOR - 150.0 + sin(s.t * 4.0) * 3.0, 20.0, {"shadow": false, "cy": FLOOR - 160.0 + sin(s.t * 4.0) * 3.0})
		"shop":
			if act == "canteen":
				Paint.char(c, "n:golu", Paint.npc_look("GOLU", "shop"), Vector2(x, FLOOR), f, "talk" if talking else "idle", s.t)
				Paint.strip(c, Vector2(x, FLOOR - 142), "GOLU'S COUNTER", 7.0, Color("fff3c0"))
			else:
				Paint.prop(c, "junk", x + 44.0, FLOOR, 36.0, {"glow": glow})
				Paint.char(c, "n:junk", Paint.npc_look("JUNKWALA", "shop"), Vector2(x, FLOOR), f, "talk" if talking else "idle", s.t, 1.0, {"outline": Color(1, 0.85, 0.3, 0.9)} if me else {})
				Paint.strip(c, Vector2(x, FLOOR - 136), "JUNK. BEST QUALITY.", 7.0, Color("fff3c0"))
		"desk":
			var saving: bool = act == "save"
			if saving:
				var a: float = 0.08 + 0.1 * pulse(s, 3.0)
				c.draw_rect(Rect2(x - 40, FLOOR - 70, 80, 70), Color(1, 0.9, 0.4, a))
			Paint.prop(c, "desk", x, FLOOR + 2.0, 66.0, {"glow": glow + (0.3 * pulse(s, 3.0) if saving else 0.0), "mod": Color("e8c8a0") if act == "gauntlet" else Color.WHITE})
			if saving:
				Paint.strip(c, Vector2(x, FLOOR - 84), "11-A  SAVE", 7.0, Color("ffe880"))
		"bench":
			var a2: float = 0.06 + 0.08 * pulse(s, 3.0)
			c.draw_rect(Rect2(x - 38, FLOOR - 62, 76, 62), Color(1, 0.9, 0.4, a2))
			Paint.prop(c, "bench_bag", x, FLOOR + 1.0, 58.0, {"glow": glow + 0.25 * pulse(s, 3.0)})
			Paint.strip(c, Vector2(x, FLOOR - 70), "SAVE", 7.0, Color("ffe880"))
		"plate":  # a locker name plate (STORY_V3 6.1): readable, or just wet paint once the name has been stamped away
			var ptxt: String = str(n.get("plate", ""))
			var pcol := Color("f6efdc") if ptxt != "" else Color(0.82, 0.8, 0.74, 0.55)
			Paint.strip(c, Vector2(x, FLOOR - 104), ptxt if ptxt != "" else "~~~~", 8.0, pcol, Color(Ink.INK, 1.0 if ptxt != "" else 0.4))
			if me:
				Paint.strip(c, Vector2(x, FLOOR - 124), "?", 9.0, Color("fff3c0"))
		"sign":
			var pn := "notice_board"
			var ph := 50.0
			var up := str(n["name"]).to_upper()
			for sg in SIGNS:
				if up.contains(sg[0]):
					pn = sg[1]
					ph = float(sg[2])
					break
			if pn == "":
				if me:
					Paint.strip(c, Vector2(x, FLOOR - 120), "?", 9.0, Color("fff3c0"))
				return
			var yb: float = FLOOR if pn in ["stool", "almirah", "desk", "answer_stack", "tulsi", "shoe_rack", "trunk"] else 238.0
			Paint.prop(c, pn, x, yb, ph, {"glow": glow, "shadow": yb == FLOOR})
		"shelf":
			var open: bool = Game.flag("g_shelf")
			Paint.prop(c, "shelf_open" if open else "shelf_closed", x, FLOOR, 136.0, {"glow": glow, "shadow": true})


static func enemy(s, c: CanvasItem, e: Dictionary) -> void:
	var x: float = e["x"]
	var f: int = int(e["dir"])
	var ai: String = e["ai"]
	if ai == "patrol":
		var a: float = 0.2 + 0.1 * sin(s.t * 6.0) + float(e["alert"]) * 0.3
		var len: float = 60.0 if s.crouching else 150.0
		var pts := PackedVector2Array([Vector2(x + f * 10, FLOOR - 70), Vector2(x + f * len, FLOOR - 118), Vector2(x + f * len, FLOOR + 2)])
		var cols := PackedColorArray([Color(1, 0.95, 0.3, a + 0.15), Color(1, 0.9, 0.2, 0.0), Color(1, 0.9, 0.2, 0.0)])
		c.draw_polygon(pts, cols)
	var moving: bool = (ai == "patrol" and e["pause"] <= 0.0) or e["chase"] or (ai == "junior" and absf(s.px - x) < 170.0)
	var n: int = int(e["n"])
	for k in n:
		var ox: float = (k - (n - 1) / 2.0) * (30.0 if ai != "patrol" else 22.0)
		var ids: Array = e.get("ids", [])
		var mid: String = str(ids[k]) if k < ids.size() else Paint.mob_id(ai)  # the kit you will actually fight
		var sc: float = 0.8 if mid == "junior" else (1.08 if mid in ["senior", "bully"] else 1.0)
		var look := {"id": mid, "tint": [Color.WHITE, Color(0.9, 0.95, 1.08), Color(1.08, 0.95, 0.88)][k % 3], "scale": [1.0, 0.95, 1.04][k % 3]}
		if mid == "junior":
			look["scale"] = 0.85
		var pose := "run" if e["chase"] else ("walk" if moving else "idle")
		if pose == "run":
			pose = "walk"
		Paint.char(c, "e:%s:%s:%d" % [ai, mid, k], look, Vector2(x + ox, FLOOR), f, pose, s.t + k * 0.3, sc)
	var top: float = FLOOR - 130.0
	if e["alert"] > 0.2 or e["chase"]:
		var bp := Vector2(x, top - absf(sin(s.t * 12.0)) * 5.0)
		Ink.burst(c, bp, 8.0, 15.0, 9, Color("ffe040"), 1.6, s.t * 2.0)
		Ink.letter(c, bp + Vector2(0, 7), "!", 20, Art.RED, {"outline": 2, "align": 1, "skew": 0.12})
	elif ai == "guard":
		Paint.strip(c, Vector2(x, top + 4), "HALT", 7.0, Color("ffd8d0"))
	elif ai == "junior":
		Paint.strip(c, Vector2(x, top + 14), "EEK", 6.0)


static func partner_pos(s) -> Vector2:
	return Vector2(s.ppx, s.ppy)


static func player(s, c: CanvasItem) -> void:
	if s.hiding or s.overlay == "caught":
		return
	var id: String = s.leader()
	var party: Array = Game.state.get("party", [])
	var pose := "idle"
	if s.atk_t > 0.0:
		pose = "punch"
	elif s.stun > 0.0:
		pose = "hit"
	elif s.gt.slam:
		pose = "slam"
	elif not s.on_ground:
		pose = "jump" if s.vy < 0.0 else "fall"
	elif s.crouching:
		pose = "crouch"
	elif s.gt.sprinting() and absf(s.vx) > 100.0:
		pose = "run"
	elif absf(s.vx) > 1.0:
		pose = "walk"
	elif s.gt.vision > 0.3 or not s.gt.erase_g.is_empty() or s.gt.burst > 0.0 or s.gt.drone_on:
		pose = "special"
	# partner (follower) first so the leader overlaps it
	if party.size() > 1 and not s.gt.drone_on and not s.solo:
		var oid: String = str(party[(s.leader_i + 1) % party.size()])
		var pp := "walk" if absf(s.ppx - s.px) > 26.0 and absf(s.pvx) > 8.0 else "idle"
		if s.ppy < FLOOR - 2.0:
			pp = "jump"
		elif s.calm:
			pp = "stroll" if pp == "walk" else "stand"
		Paint.char(c, "pl:" + oid, oid, Vector2(s.ppx, s.ppy), s.pface, pp, s.t, 0.94, {"alpha": 0.97, "stroll_f": int(s.pwalk_d / s.STRIDE)})
	if not s.crowd.is_empty() and not s.gt.drone_on and not s.solo:  # roam "crowd": the rest of the seven trail behind the partner
		for k in s.crowd.size():
			var cid: String = str(s.crowd[k])
			if cid == id:
				continue
			var cp := "walk" if absf(s.pvx) > 8.0 and absf(s.ppx - s.px) > 26.0 else "idle"
			if s.calm:
				cp = "stroll" if cp == "walk" else "stand"
			Paint.char(c, "pl:" + cid, cid, Vector2(s.ppx - s.pface * 62.0 * float(k + 1), s.ppy), s.pface, cp, s.t + 0.31 * k, 0.92, {"alpha": 0.97, "stroll_f": int(s.pwalk_d / s.STRIDE) + k})
	# sprint afterimages
	if s.gt.sprinting() and absf(s.vx) > 150.0:
		var rg := Paint.rig("pl:" + id, id)
		for k in range(1, 4):
			rg.draw_silhouette(c, Vector2(s.px - s.face * 16.0 * k, s.py), s.face, Paint.PS, Color(Game.COLORS.get(id, Color.WHITE), 0.28 - k * 0.06))
	var oo := {}
	if s.stun > 0.0:
		oo["flash"] = 0.4
	if s.timer_total > 0.0 and s.px < s.lit_left():  # in the dark: red rim light on the kid
		var rg2 := Paint.rig("pl:" + id, id)
		for dx in [-2.2, 2.2]:
			rg2.draw_silhouette(c, Vector2(s.px + dx, s.py), s.face, Paint.PS, Color(1.0, 0.18, 0.12, 0.55))
	if s.calm and pose in ["idle", "walk"]:
		pose = "stroll" if pose == "walk" else "stand"
	oo["stroll_f"] = int(s.walk_d / s.STRIDE)
	Paint.char(c, "pl:" + id, id, Vector2(s.px, s.py), s.face, pose, s.t, 1.0, oo if s.py >= FLOOR - 2.0 else {"noshadow": true})
	if s.py < FLOOR - 2.0:
		var hgt: float = (FLOOR - s.py) / 80.0
		Paint.shadow(c, Vector2(s.px, FLOOR), 17.0 / (1.0 + hgt), 0.36 / (1.0 + hgt))
	if s.atk_t > 0.0:
		var ap := Vector2(s.px + s.face * 40.0, s.py - 60.0)
		Ink.smear(c, Vector2(s.px, s.py - 56.0), 22.0, 46.0, -0.8 + (0.0 if s.face > 0 else PI), 0.8 + (0.0 if s.face > 0 else PI), Color(1, 1, 1, 0.65), 0.0)
		if s.atk_t > 0.12:
			Ink.krackle(c, ap, 8.0, 5, Color("ffe040"), int(s.t * 10.0))
	if s.overlay == "queue":
		Ink.letter(c, Vector2(s.px, s.py - 118), "...", 14, Art.CREAM, {"outline": 2, "align": 1})


const CHASE_FRAMES := ["parent_a1", "parent_b3", "parent_a4", "parent_b6", "parent_a2"]


## A possessed parent in the chase: a dark silhouette with red eyes and a glowing phone, walking with the edge of the dark.
static func chase_parent(s, c: CanvasItem, p: Dictionary) -> void:
	var x: float = p["x"]
	var i: int = int(p["home"])
	var pointing: bool = float(p["alert"]) > 0.5
	var fr: String = CHASE_FRAMES[i % CHASE_FRAMES.size()]
	if pointing:
		fr = ("parent_m" if i % 2 == 0 else "parent_f") + "_point"
	var look := {"id": "npc", "frame": fr, "tint": Color(0.16, 0.13, 0.2), "scale": 1.18}
	var bob: float = absf(sin(s.t * 5.0 + i * 1.3)) * 2.0 if not s.chase_done else 0.0
	var a := Paint.char(c, "chp:%d:%s" % [i, fr], look, Vector2(x, FLOOR - bob), 1, "idle", s.t + i, 1.0, {"noshadow": true})
	var hd: Vector2 = a["head"]
	var look_dx: float = sin(s.t * 2.2 + i) * 3.0 if (s.hiding and s.hold_t > 0.0) else 0.0  # eyes turning left and right while you hide
	for k in [0, 1]:
		var ep := hd + Vector2(7.0 + k * 9.0 + look_dx, 4.0)
		Ink.dot(c, ep, 5.0, Color(1, 0.1, 0.05, 0.28))
		Ink.blob(c, ep, 2.4, 1.6, Color("ff2a1a"), 0.0)
	var ph := Vector2(x + 20.0, FLOOR - 62.0)
	Ink.dot(c, ph, 9.0, Color(0.4, 0.8, 1.0, 0.14))
	c.draw_rect(Rect2(ph.x - 3, ph.y - 5, 6, 10), Color(0.7, 0.95, 1.0, 0.85))
	c.draw_rect(Rect2(ph.x - 3, ph.y - 5, 6, 10), Ink.INK, false, 1.0)


static func parent(s, c: CanvasItem, p: Dictionary) -> void:
	if s.chase:
		chase_parent(s, c, p)
		return
	var active: bool = p["x"] < s.lit_left()
	var x: float = p["x"]
	var d: int = p["dir"]
	var male: bool = int(p.get("home", 0.0)) % 2 == 0
	var pre: String = "parent_m" if male else "parent_f"
	var moving: bool = p["pause"] <= 0.0
	var fr: String = pre + ("_walk1" if (int(s.t * 4.0) % 2 == 0) else "_walk2") if moving else pre + "_idle"
	if p["alert"] > 0.4:
		fr = pre + "_point"
	var tint := Color(0.5, 0.42, 0.55) if active else Color(0.75, 0.72, 0.8)
	var look := {"id": "npc", "frame": fr, "tint": tint, "scale": 1.18}
	if active:
		var a: float = 0.22 + 0.12 * sin(s.t * 6.0) + p["alert"] * 0.35
		var pts := PackedVector2Array([Vector2(x + d * 10, FLOOR - 70), Vector2(x + d * 140, FLOOR - 120), Vector2(x + d * 140, FLOOR + 2)])
		c.draw_polygon(pts, PackedColorArray([Color(1, 0.15, 0.1, a + 0.2), Color(1, 0.1, 0.05, 0.0), Color(1, 0.1, 0.05, 0.0)]))
		# long shadow stretched away from the light
		var sh := PackedVector2Array([Vector2(x - 20, FLOOR), Vector2(x + 20, FLOOR), Vector2(x - d * 120 + 20, FLOOR + 8), Vector2(x - d * 120 - 20, FLOOR + 8)])
		c.draw_colored_polygon(sh, Color(0.05, 0, 0.05, 0.5))
	var a := Paint.char(c, "par:%s:%s" % [pre, fr], look, Vector2(x, FLOOR), d, "idle", s.t, 1.0, {"noshadow": active})
	if active:
		var hd: Vector2 = a["head"]
		for k in [0, 1]:
			var ep := hd + Vector2(d * (7.0 + k * 9.0), 4.0)
			Ink.dot(c, ep, 5.0, Color(1, 0.1, 0.05, 0.25))
			Ink.blob(c, ep, 2.4, 1.6, Color("ff2a1a"), 0.0)
		var ph := Vector2(x + d * 20.0, FLOOR - 62.0)  # phone screen glowing in the dark
		Ink.dot(c, ph, 9.0, Color(0.4, 0.8, 1.0, 0.14))
		c.draw_rect(Rect2(ph.x - 3, ph.y - 5, 6, 10), Color(0.7, 0.95, 1.0, 0.85))
		c.draw_rect(Rect2(ph.x - 3, ph.y - 5, 6, 10), Ink.INK, false, 1.0)
		if p["alert"] > 0.15:
			var bp := Vector2(x, FLOOR - 138.0 - absf(sin(s.t * 12.0)) * 5.0)
			Ink.burst(c, bp, 8.0, 15.0, 9, Color("ff3020"), 1.6, s.t * 2.0)
			Ink.letter(c, bp + Vector2(0, 7), "!", 20, Color.WHITE, {"outline": 2, "align": 1})
	else:
		Paint.strip(c, Vector2(x, FLOOR - 140), "(PARENT: OFF DUTY)", 6.0, Color(1, 1, 1, 0.6))


## Solo walk: the lights switch off behind him (soft edge, 300 px back).
static func lights_off(s, c: CanvasItem) -> void:
	var dk := Color(0.015, 0.02, 0.09, 0.66)
	var no := Color(dk, 0.0)
	if s.dark_l > s.cam - 40.0:
		var x1: float = s.dark_l
		c.draw_polygon(PackedVector2Array([Vector2(s.cam - 60.0, 0), Vector2(x1 - 90.0, 0), Vector2(x1 - 90.0, 360), Vector2(s.cam - 60.0, 360)]), PackedColorArray([dk, dk, dk, dk]))
		c.draw_polygon(PackedVector2Array([Vector2(x1 - 90.0, 0), Vector2(x1 + 40.0, 0), Vector2(x1 + 40.0, 360), Vector2(x1 - 90.0, 360)]), PackedColorArray([dk, no, no, dk]))
	if s.dark_r < s.cam + 700.0:
		var x2: float = s.dark_r
		c.draw_polygon(PackedVector2Array([Vector2(x2 + 90.0, 0), Vector2(s.cam + 700.0, 0), Vector2(s.cam + 700.0, 360), Vector2(x2 + 90.0, 360)]), PackedColorArray([dk, dk, dk, dk]))
		c.draw_polygon(PackedVector2Array([Vector2(x2 - 40.0, 0), Vector2(x2 + 90.0, 0), Vector2(x2 + 90.0, 360), Vector2(x2 - 40.0, 360)]), PackedColorArray([no, dk, dk, no]))


## Friday 4 PM dusk: orange low light from the windows, violet in the corners.
static func dusk_tint(s, c: CanvasItem) -> void:
	var x0: float = s.cam - 20.0
	var x1: float = s.cam + 660.0
	c.draw_polygon(PackedVector2Array([Vector2(x0, 0), Vector2(x1, 0), Vector2(x1, 360), Vector2(x0, 360)]),
		PackedColorArray([Color(0.26, 0.10, 0.42, 0.42), Color(0.26, 0.10, 0.42, 0.42), Color(1.0, 0.42, 0.12, 0.30), Color(1.0, 0.42, 0.12, 0.30)]))


static func dark(s, c: CanvasItem) -> void:
	var ll: float = s.lit_left()
	if ll <= s.cam:
		return
	var x0: float = maxf(s.cam - 10.0, -20.0)
	var x1: float = minf(ll, s.cam + 650.0)
	Paint.fear_dark(c, x0, ll if ll < s.cam + 650.0 else x1, s.t)
	if s.chase:
		return  # the chase has no "PARENTS ARE COMING" banners: only the dark
	var drift: float = fmod(s.t * 18.0, 340.0)
	var bx: float = floor((x0 - drift) / 340.0) * 340.0
	while bx < x1:
		var cx: float = bx + 150.0 + drift
		if cx + 125.0 < ll - 20.0 and cx - 125.0 > x0 - 130.0:
			var sw: float = sin(s.t * 2.0 + bx) * 3.0
			banner(c, Vector2(cx, 44 + sw), "PARENTS ARE COMING", s.t, clampf((ll - 20.0 - (cx + 125.0)) / 120.0, 0.25, 1.0))
		bx += 340.0


## Torn red paper strip with jagged ends.
static func banner(c: CanvasItem, p: Vector2, text: String, t: float, fade := 1.0) -> void:
	var w := 250.0
	var pts := PackedVector2Array()
	for i in 13:
		pts.append(p + Vector2(-w / 2 + w * i / 12.0, -13 + (3.0 if i % 2 == 0 else -2.0) * (1 if i % 3 else -1)))
	for i in 13:
		pts.append(p + Vector2(w / 2 - w * i / 12.0, 13 + (2.0 if i % 2 == 0 else -3.0)))
	Ink.poly(c, pts, Color(0.72, 0.08, 0.08, 0.85 * fade), 1.8)
	Ink.halftone_fast(c, Rect2(p.x - w / 2 + 6, p.y - 10, w - 12, 20), Color(0.3, 0, 0, 0.5 * fade), 0.5)
	Ink.letter(c, p + Vector2(0, 5), text, 15, Color(1, 0.94, 0.88, fade), {"outline": 2, "align": 1, "skew": 0.12, "shadow": Vector2(1.5, 1.5)})


static func objective(s, c: CanvasItem) -> void:
	if s.goal.is_empty() or s.goal_done:
		return
	var bob: float = sin(s.t * 5.0) * 4.0
	if s.rid == str(s.goal["room"]):
		var x: float = float(s.goal["x"])
		c.draw_rect(Rect2(x - 22, 120, 44, 200), Color(1, 0.9, 0.3, 0.07 + 0.05 * sin(s.t * 4.0)))
		c.draw_rect(Rect2(x - 3, 120, 6, 200), Color(1, 0.95, 0.5, 0.3))
		for k in 3:
			Ink.ring(c, Vector2(x, FLOOR - 4), 14.0 + k * 8.0 + fmod(s.t * 20.0, 8.0), 1.5, Color(1, 0.9, 0.3, 0.5 - k * 0.15), 0.0)
		Paint.prop(c, "quest_marker", x, FLOOR, 46.0, {"shadow": false})
		Paint.prop(c, "arrow_marker", x, 172.0 + bob, 40.0, {"rot": PI, "shadow": false, "cy": 150.0 + bob})
		Ink.letter(c, Vector2(x, 124), "GOAL", 14, GOLD, {"outline": 2, "align": 1, "skew": 0.12})
	else:
		var l: Dictionary = Layout.next_link(s.rid, str(s.goal["room"]))
		if not l.is_empty():
			var ay: float = (FLOOR - 220.0 if l["kind"] == "stair" else FLOOR - 190.0) + bob
			Paint.prop(c, "arrow_marker", float(l["x"]), ay + 20.0, 38.0, {"rot": PI, "shadow": false, "cy": ay})
