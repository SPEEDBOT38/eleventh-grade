extends RefCounted
## School-mode HUD + overlays in comic-stationery style (pinned objective paper, busts, counters, brass bell, balloons, toasts, encounter wipe).
## Static; `s` = the school node, `c` = the HUD canvas item.

const Art = preload("res://scripts/art/art.gd")
const Ink = preload("res://scripts/art/ink.gd")
const Paint = preload("res://scripts/world/paint.gd")
const Layout = preload("res://scripts/world/layout.gd")
const UI = preload("res://scripts/world/ui.gd")
const Sprites = preload("res://scripts/art/sprites.gd")

const PAPER := Color("f6efdc")
const INKC := Color("17121f")
const GOLD := Color("ffd24a")
const SKILLS := {"hero": "HOLD  MEASURE", "rage": "OUTBURST", "sports": "HOLD  SPRINT", "tech": "DRONE (6s)", "tycoon": "BRIBE / BELLY", "pen": "FLICK / PICK", "duster": "HOLD  ERASE", "circuit": "(LOYAL. NO SKILL)"}


# ================================================================ helpers
static func wrapt(text: String, width: float, size: float, kind := "body") -> Array:
	var lines: Array = []
	var line := ""
	for word in text.split(" "):
		var t := word if line == "" else line + " " + word
		if Ink.text_w(t, size, kind) > width and line != "":
			lines.append(line)
			line = word
		else:
			line = t
	if line != "":
		lines.append(line)
	return lines


static func skew_rect(r: Rect2, sk := 3.0) -> PackedVector2Array:
	return PackedVector2Array([Vector2(r.position.x + sk, r.position.y), Vector2(r.end.x, r.position.y), Vector2(r.end.x - sk, r.end.y), Vector2(r.position.x, r.end.y)])


static func bust_frame(c: CanvasItem, r: Rect2, id: String, expr: String, col: Color) -> void:
	Ink.poly(c, skew_rect(r, 4.0), col.darkened(0.35), 2.0)
	Ink.halftone_fast(c, r.grow(-2), Color(col.lightened(0.3), 0.55), 0.55)
	var tex := Sprites.bust(id, expr)
	if tex != null:
		if c.texture_filter == CanvasItem.TEXTURE_FILTER_PARENT_NODE:
			c.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		c.draw_texture_rect(tex, r.grow(-1.0), false)
	else:
		var look = Paint.rig("hb:" + id, id)
		look.pose("idle", 0.0)
		look.draw_bust(c, r.get_center(), 1, 0.5, "", {"rect": r, "contain": false})


static func pin(c: CanvasItem, p: Vector2) -> void:
	Ink.dot(c, p + Vector2(1, 1.5), 3.2, Color(0, 0, 0, 0.35))
	Ink.blob(c, p, 3.2, 3.2, Color("e0302a"), 1.0)
	Ink.dot(c, p + Vector2(-1, -1), 1.0, Color(1, 1, 1, 0.8))


static func note(c: CanvasItem, r: Rect2, rot := 0.0, fill := PAPER) -> void:
	var xf := Transform2D(rot, r.position)
	var pts := PackedVector2Array([xf * Vector2(0, 1), xf * Vector2(r.size.x, 0), xf * Vector2(r.size.x - 1, r.size.y), xf * Vector2(1, r.size.y - 1)])
	Ink.poly(c, pts, fill, 1.6)
	Ink.halftone_fast(c, Rect2(r.position.x + r.size.x - 40, r.position.y + 3, 36, 14), Color(0.88, 0.19, 0.16, 0.18), 0.5)


# ================================================================ main
static func draw(s, c: CanvasItem) -> void:
	if s.flash > 0.0:
		c.draw_rect(Rect2(0, 0, 640, 360), Color(1, 1, 0.8, s.flash * 0.5))
	if s.gt.drone_on:
		drone_cam(s, c)
	room_tag(s, c)
	objective(s, c)
	if s.timer_total > 0.0 and s.in_dark(s.px):
		fear_edges(s, c)
	bottom_left(s, c)
	if not bool(s.params.get("nocount", false)):
		count_chip(s, c)
	if not s.ev.is_empty() and s.ev["kind"] == "dare":  # the dare tick
		Ink.letter(c, Vector2(320, 24), "TOP: %.1f" % maxf(0.0, float(s.ev["left"])), 14, Art.GOLD, {"kind": "label", "align": 1, "outline": 3})
	if not s.solo:
		counters(s, c)
	if s.timer_total > 0.0 and not s.chase:
		bell(s, c)
	if s.chase and not s.call_cur.is_empty():  # voices out of the dark: small pale lettering, no balloon
		var ca: float = clampf(minf(float(s.call_cur["age"]) * 3.0, (3.0 - float(s.call_cur["age"])) * 2.0), 0.0, 1.0)
		var cx: float = clampf(s.dark_x - s.cam - 30.0, 40.0, 330.0)
		Ink.letter(c, Vector2(cx, 150.0 + sin(s.t * 1.7) * 3.0), str(s.call_cur["text"]), 11, Color(0.86, 0.82, 0.95, 0.85 * ca), {"kind": "body", "skew": 0.12, "outline": 2.0, "outline_col": Color(0.05, 0.02, 0.1, 0.6 * ca)})
	if s.t_room < 6.0 and s.R.has("tip") and s.title_t > 2.6 and not s.solo and not bool(s.params.get("peace", false)) and s.timer_total <= 0.0:
		var k := clampf(6.0 - s.t_room, 0.0, 1.0)
		Paint.strip(c, Vector2(320, 62), str(s.R["tip"]), 8.0, Color(PAPER, k), Color(INKC, k), 0.0, k)
	s.gt.draw_hud(c)
	s.qr.hud(c)
	title_card(s, c)
	toasts(s, c)
	if not s.dlg.is_empty():
		dialog(s, c)
	elif not s.banter_cur.is_empty():
		banter(s, c)
	match s.overlay:
		"shop": shop(s, c)
		"party": party(s, c)
		"choice": s.qr.draw_choice(c)
		"caught": caught(s, c)
		"encounter": encounter(s, c)
		"fade": c.draw_rect(Rect2(0, 0, 640, 360), Color(0, 0, 0, s.fade_a))
	s.qr.draw_result(c)


## Piloting the drone: a full-screen sub-view inside the air duct (vent_a panel), the school world hidden behind it.
static func drone_cam(s, c: CanvasItem) -> void:
	var gt = s.gt
	var vcam: float = clampf(gt.drone_pos.x - 320.0, 0.0, maxf(0.0, s.W - 640.0))
	c.draw_rect(Rect2(0, 0, 640, 360), Color(0.03, 0.05, 0.07))
	var tex := Paint.panel_tex("vent_a")
	if tex != null:
		var ts := tex.get_size()
		var off: float = fmod(vcam * 0.8, 840.0)
		for i in 2:
			c.draw_texture_rect_region(tex, Rect2(-off + i * 840.0, 0, 840, 360), Rect2(0, 0, ts.x, ts.y), Color(0.78, 0.95, 1.0))
	c.draw_rect(Rect2(0, 0, 640, 360), Color(0, 0.12, 0.2, 0.22))
	for g in gt.list:  # drone targets, seen from inside the duct
		if g["type"] == "drone":
			var sp := Vector2(float(g["x"]) - vcam, float(g["y"]))
			var pr: float = float(g.get("prog", 0.0))
			Ink.ring(c, sp, 20.0 + sin(s.t * 6.0) * 2.0, 2.0, Color(0.4, 1.0, 0.9, 0.9 if not g["done"] else 0.25), 0.5)
			Paint.icon(c, "cctv" if g.get("kind", "") == "cctv" else ("switch_on" if g["done"] else "switch_off"), sp, 30.0, {"shadow": false})
			if pr > 0.02 and not g["done"]:
				c.draw_arc(sp, 26.0, -PI / 2.0, -PI / 2.0 + TAU * pr, 24, Color("ffe040"), 3.0)
	var dp: Vector2 = gt.drone_pos - Vector2(vcam, 0.0)
	Paint.icon(c, "drone", dp + Vector2(0, sin(s.t * 12.0) * 1.5), 54.0, {"shadow": false})
	Ink.ring(c, dp, 30.0, 1.4, Color(Game.COLORS["tech"], 0.6), 0.5)
	for k in 5:
		c.draw_rect(Rect2(k * 3, k * 3, 640 - k * 6, 360 - k * 6), Color(0.2, 0.9, 1, 0.08), false, 3.0)
	Ink.letter(c, Vector2(320, 328), "VENT VIEW", 9, Color(0.5, 1, 0.95, 0.8), {"kind": "label", "outline": 2, "align": 1})


## STORY_V3 6.1: the register page that never leaves the screen. PRESENT n (the story's health bar).
static func count_chip(s, c: CanvasItem) -> void:
	var n := int(round(s.count_disp))
	var moving: bool = n != Game.story_count()
	var y := 50.0 if (s.timer_total > 0.0 and not s.chase) else 8.0
	var r := Rect2(536, y, 96, 30)
	var jit := Vector2(sin(s.t * 60.0), cos(s.t * 47.0)) * 1.0 if moving else Vector2.ZERO
	Ink.poly(c, [r.position + Vector2(0, 1) + jit, Vector2(r.end.x, r.position.y) + jit, r.end - Vector2(1, 0) + jit, Vector2(r.position.x, r.end.y) + jit], Color("f1e7c6"), 2.0)
	c.draw_rect(Rect2(r.position + jit, Vector2(r.size.x, 9)), Art.RED)
	Ink.letter(c, r.position + jit + Vector2(6, 7.5), "PRESENT", 8, Art.CREAM, {"kind": "label"})
	var col := Color("1c2a6a") if not moving else (Art.RED if n < Game.story_count() or s.count_disp > float(Game.story_count()) else Color("2fa84a"))
	Ink.letter(c, r.position + jit + Vector2(r.size.x - 6, 27), "%d" % n, 17, col, {"align": 2, "skew": 0.15})


## A walking-banter balloon over whoever is talking (never blocks: the player keeps control).
static func banter(s, c: CanvasItem) -> void:
	var b: Dictionary = s.banter_cur
	var sx: float = clampf(s.walker_x(str(b["who"])) - s.cam, 70.0, 570.0)
	var a: float = clampf(minf(b["age"] * 6.0, (3.4 - b["age"]) * 5.0), 0.0, 1.0)
	var lines: Array = wrapt(str(b["text"]), 190.0, 11.0)
	var tw := 0.0
	for ln in lines:
		tw = maxf(tw, Ink.text_w(str(ln), 11.0, "body"))
	var w := tw + 22.0
	var h := 12.0 + lines.size() * 13.0
	var rect := Rect2(sx - w / 2.0, 132.0 - h - (1.0 - a) * 6.0, w, h)
	Ink.balloon(c, rect, Vector2(sx, 196.0), Color(1, 0.99, 0.95, a), "speech", 1.6)
	for i in lines.size():
		Ink.letter(c, Vector2(rect.position.x + 11, rect.position.y + 15 + i * 13.0), str(lines[i]), 11, Color(INKC, a), {"kind": "body"})


static func room_tag(s, c: CanvasItem) -> void:
	Paint.strip(c, Vector2(8.0 + (Ink.text_w(str(s.R["name"]), 7.0, "label") + 12.0) / 2.0, 12), str(s.R["name"]), 7.0, Color("f0e2b0"))


static func objective(s, c: CanvasItem) -> void:
	if s.goal.is_empty() or s.goal_done:
		return
	var lab: String = str(s.goal.get("label", ""))
	var sub := ""
	if s.rid != str(s.goal["room"]):
		var nl: Dictionary = Layout.next_link(s.rid, str(s.goal["room"]))
		if not nl.is_empty():
			sub = "HEAD TO: %s" % str(nl["label"])
			edge_arrow(s, c, float(nl["x"]))
		else:
			sub = "(NO OPEN ROUTE YET.)"
	else:
		edge_arrow(s, c, float(s.goal["x"]))
	var why: String = str(s.goal.get("why", ""))
	var w := maxf(maxf(Ink.text_w(lab, 9.0, "label"), Ink.text_w(sub, 7.0, "body")), Ink.text_w(why, 9.0, "body")) + 24.0
	var h := 20.0 + (12.0 if why != "" else 0.0) + (10.0 if sub != "" else 0.0)
	var r := Rect2(8, 24, w, h)
	note(c, r, -0.02)
	pin(c, r.position + Vector2(8, 4))
	Ink.letter(c, r.position + Vector2(16, 14), lab, 9, INKC, {"kind": "label"})
	var yy := 25.0
	if why != "":  # the handwritten WHY (STORY_V3 6.2)
		Ink.letter(c, r.position + Vector2(16, yy), why, 9, Color("1c2a6a"), {"kind": "body", "skew": 0.16})
		yy += 11.0
	if sub != "":
		Ink.letter(c, r.position + Vector2(16, yy), sub, 8, Color("8a2a20"), {"kind": "body"})


static func edge_arrow(s, c: CanvasItem, wx: float) -> void:
	var sx: float = wx - s.cam
	if sx >= 40.0 and sx <= 600.0:
		return
	var left: bool = sx < 40.0
	var x: float = 22.0 if left else 618.0
	var y: float = 180.0 + sin(s.t * 5.0) * 3.0
	Paint.prop(c, "arrow_marker", x, y + 16.0, 32.0, {"rot": (-PI / 2.0 if left else PI / 2.0), "shadow": false, "cy": y})


static func bottom_left(s, c: CanvasItem) -> void:
	var id: String = s.leader()
	var party: Array = Game.state.get("party", [])
	var col: Color = Game.COLORS.get(id, Color.WHITE)
	if party.size() > 1 and not s.solo:
		var oid: String = str(party[(s.leader_i + 1) % party.size()])
		bust_frame(c, Rect2(60, 322, 34, 34), oid, "neutral", Game.COLORS.get(oid, Color.WHITE))
	bust_frame(c, Rect2(6, 292, 62, 62), id, "neutral", col)
	var nm: String = str(Game.NAMES.get(id, "?"))
	Ink.letter(c, Vector2(100, 313), nm, 17, Color.WHITE, {"outline": 3, "skew": 0.15, "shadow": Vector2(1.5, 1.5)})
	if s.solo:
		return
	var sk: String = SKILLS.get(id, "")
	if id == "rage":
		sk = "OUTBURST  x%d" % int(Game.state.get("insults", 0))
	var chip := Rect2(100, 319, Ink.text_w(sk, 7.0, "label") + 32.0, 14)
	Ink.poly(c, skew_rect(chip, 3.0), col.darkened(0.2), 1.5)
	Ink.poly(c, skew_rect(Rect2(chip.position.x + 2, chip.position.y + 2, 20, 10), 2.0), PAPER, 1.0)
	Ink.letter(c, Vector2(chip.position.x + 12, chip.position.y + 10.5), "L", 8, INKC, {"kind": "label", "align": 1})
	Ink.letter(c, Vector2(chip.position.x + 26, chip.position.y + 10.5), sk, 7.5, Color.WHITE, {"kind": "label", "outline": 1.5})
	if party.size() > 1:
		Ink.letter(c, Vector2(100, 346), "U: SWAP TO %s" % Game.NAMES.get(str(party[(s.leader_i + 1) % party.size()]), "?"), 7, Color("f0e2b0"), {"kind": "label", "outline": 1.5})


static func counters(s, c: CanvasItem) -> void:
	var items: Array = [["coin", str(int(Game.state["coins"])), Color("ffd24a")], ["junk", str(int(Game.state["junk"])), Color("9ad0ff")], ["report_card", "%d/21" % Game.state["cards"].size(), Color("ffffff")]]
	if int(Game.state.get("insults", 0)) > 0 or Game.state.get("party", []).has("rage"):
		items.append(["blast", str(int(Game.state.get("insults", 0))), Color("ff8a3a")])
	var x := 632.0
	var y := 340.0
	for i in range(items.size() - 1, -1, -1):
		var it: Array = items[i]
		var w: float = Ink.text_w(it[1], 12.0, "label") + 30.0
		var r := Rect2(x - w, y, w, 17)
		Ink.poly(c, skew_rect(r, 3.0), Color(0.09, 0.07, 0.13, 0.92), 1.6)
		Paint.icon(c, it[0], Vector2(r.position.x + 11, y + 8.5), 17.0, {"shadow": false})
		Ink.letter(c, Vector2(r.end.x - 5, y + 13.5), it[1], 12, it[2], {"kind": "label", "align": 2, "outline": 1.5})
		x -= w + 4.0
	Ink.letter(c, Vector2(632, 334), "I JOURNAL   P MAP", 6.5, Color("f0e2b0"), {"kind": "label", "align": 2, "outline": 1.5})


static func bell(s, c: CanvasItem) -> void:
	var ringing: bool = s.timer_left > 0.0 and fmod(s.t, 1.3) < 0.35 and not Game.bell_muted()
	var sw: float = sin(s.t * 30.0) * 0.4 * (1.0 - fmod(s.t, 1.3) / 0.35) if ringing else sin(s.t * 1.5) * 0.04
	var tex := Paint.prop_tex("bell_post")
	var secs := int(ceil(s.timer_left))
	if tex != null:
		var ts := tex.get_size()
		c.draw_set_transform(Vector2(604, 14), sw, Vector2.ONE)
		c.draw_texture_rect_region(tex, Rect2(-17, 0, 34, 34), Rect2(ts.x * 0.1, 0, ts.x * 0.8, ts.x * 0.8))
		c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if ringing:
		Ink.letter(c, Vector2(570, 18), "DING", 9, Color("ffe040"), {"outline": 2, "rot": -0.3, "align": 2})
	var tc := Art.RED if secs < 10 else Color.WHITE
	Ink.letter(c, Vector2(626, 30), "%d:%02d" % [secs / 60, secs % 60], 20, tc, {"kind": "label", "outline": 3, "align": 2})
	Ink.letter(c, Vector2(632, 41), "BELL MUTED (PAID)" if Game.has_upgrade("bell_mute") else "SAFE ZONE SHRINKS", 6.5, Color("f0e2b0"), {"kind": "label", "outline": 1.5, "align": 2})


static func fear_edges(s, c: CanvasItem) -> void:
	var a: float = 0.5 + 0.5 * sin(s.t * 8.0)
	for k in 3:
		var d := 8.0 + k * 8.0
		var col := Color(0.55, 0.0, 0.05, 0.2 - k * 0.05)
		for r in [Rect2(0, 0, 640, d), Rect2(0, 360 - d, 640, d), Rect2(0, 0, d, 360), Rect2(640 - d, 0, d, 360)]:
			Paint.halftone(c, r, col, 0.2 + 0.1 * (3 - k))
	if s.chase:
		return
	Ink.letter(c, Vector2(320, 84), "! FEAR ZONE !", 14, Color(1, 0.4, 0.35, 0.55 + 0.3 * a), {"outline": 3, "align": 1, "skew": 0.15, "shadow": Vector2(2, 2)})


static func title_card(s, c: CanvasItem) -> void:
	if s.title_t > 2.8 or s.solo:
		return
	var k: float = clampf(s.title_t * 5.0, 0.0, 1.0)
	var out: float = clampf((2.8 - s.title_t) * 5.0, 0.0, 1.0)
	var e: float = 1.0 - pow(1.0 - minf(k, out), 3.0)
	var txt: String = str(s.R["name"])
	var w: float = Ink.text_w(txt, 24.0, "display") + 36.0
	var x: float = -w + (w + 22.0) * e
	var r := Rect2(x, 92, w, 40)
	Ink.poly(c, [r.position + Vector2(0, 3), r.position + Vector2(w, 0), r.end - Vector2(3, 0), r.position + Vector2(0, 40)], Color("f7d34a"), 2.6)
	Ink.halftone_fast(c, Rect2(x + w - 60, 94, 56, 36), Color(0.85, 0.35, 0.1, 0.35), 0.6)
	Ink.letter(c, Vector2(x + 18, 121), txt, 24, INKC, {"kind": "display", "skew": 0.15})
	Ink.letter(c, Vector2(x + 4, 90), "MEANWHILE...", 8, Color.WHITE, {"kind": "label", "outline": 2})


static func toasts(s, c: CanvasItem) -> void:
	var n: int = s.popups.size()
	var shown := 0
	for i in range(n - 1, -1, -1):
		if shown >= 4:
			break
		var p: Dictionary = s.popups[i]
		var a: float = clampf(1.0 - (p["age"] - p["life"] + 0.4) / 0.4, 0.0, 1.0) if p["age"] > p["life"] - 0.4 else 1.0
		var pop: float = 1.0 + maxf(0.0, 1.0 - p["age"] * 8.0) * 0.5
		var y: float = 270.0 - shown * 21.0
		var fill := Color(PAPER).lerp(p["col"], 0.3)
		fill.a = a
		var txt: String = str(p["s"])
		var sz := 8.0 if txt.length() < 70 else 7.0
		var w: float = minf(Ink.text_w(txt, sz, "label"), 600.0)
		Paint.strip(c, Vector2(320, y), txt, sz, fill, Color(INKC, a), (0.015 if i % 2 == 0 else -0.015) * pop)
		shown += 1


static func dialog(s, c: CanvasItem) -> void:
	var line: String = s.dlg["lines"][s.dlg["i"]]
	s.dlg["shown"] = minf(float(line.length()), s.dlg["shown"] + 1.4)
	if int(s.dlg["shown"]) % 3 == 0 and s.dlg["shown"] < line.length():
		Sfx.play("talk", -6.0, 0.9 + float(int(s.dlg["shown"]) % 5) * 0.08)
	var lines: Array = wrapt(line, 400.0, 13.0)
	var tw := 0.0
	for ln in lines:
		tw = maxf(tw, Ink.text_w(str(ln), 13.0, "body"))
	var w: float = clampf(tw + 52.0, 190.0, 480.0)
	var h: float = 26.0 + lines.size() * 16.0
	var sx: float = clampf(s.dlg["x"] - s.cam, 40.0, 600.0)
	var r := Rect2(clampf(sx - w / 2.0, 14.0, 626.0 - w), 38, w, h)
	Ink.balloon(c, r, Vector2(clampf(sx, r.position.x + 30.0, r.end.x - 30.0), 174.0), Color("fffdf4"), "speech", 2.0)
	var drawn := 0
	for i in lines.size():
		var ln: String = lines[i]
		var part := ln.substr(0, maxi(0, int(s.dlg["shown"]) - drawn))
		drawn += ln.length() + 1
		Ink.letter(c, Vector2(r.position.x + 24, r.position.y + 28 + i * 16.0), part, 13, INKC, {"kind": "body"})
	Paint.strip(c, Vector2(r.position.x + 26 + Ink.text_w(str(s.dlg["name"]), 8.0, "label") / 2.0, r.position.y - 3), str(s.dlg["name"]), 8.0, GOLD)
	if int(s.t * 3) % 2 == 0:
		Ink.letter(c, Vector2(r.end.x - 14, r.end.y - 7), ">>", 9, Color("8a2a20"), {"kind": "label", "align": 2})


static func dim(c: CanvasItem, a := 0.6) -> void:
	c.draw_rect(Rect2(0, 0, 640, 360), Color(0.04, 0.02, 0.08, a))
	Ink.halftone_fast(c, Rect2(0, 0, 640, 360), Color(0.3, 0.05, 0.1, 0.5), 0.35)


static func shop(s, c: CanvasItem) -> void:
	dim(c)
	var r := Rect2(90, 40, 460, 270)
	UI.panel(c, r, "JUNKWALA'S STALL")
	Paint.char(c, "n:junk", Paint.npc_look("JUNKWALA", "shop"), Vector2(500, 308), -1, "talk", s.t, 0.9, {"noshadow": true})
	Paint.icon(c, "junk", Vector2(500, 70), 22.0, {"shadow": false})
	Ink.letter(c, Vector2(512, 78), "%d" % int(Game.state["junk"]), 14, GOLD, {"kind": "label", "outline": 2})
	var rows: Array = []
	var ics: Array = []
	for it in s.SHOP:
		var own: String = "  [OWNED]" if it.has("id") and Game.state["upgrades"].has(it["id"]) else ""
		rows.append("%s  -  %d JUNK%s" % [it["name"], it["price"], own])
		ics.append("paratha" if it.has("food") else "junk")
	rows.append("LEAVE (EMPTY HANDED, FULL OF REGRET)")
	ics.append("door_closed")
	UI.list(c, Vector2(116, 92), rows, s.shop_cur, 9, 10, 330.0, ics)
	var desc := "COME BACK ANYTIME."
	if s.shop_cur < s.SHOP.size():
		desc = s.SHOP[s.shop_cur]["desc"]
	var yy := 264.0
	for ln in wrapt(desc, 360.0, 10.0):
		Ink.letter(c, Vector2(116, yy), ln, 10, Art.CREAM, {"kind": "body", "outline": 1.5})
		yy += 12.0
	Ink.letter(c, Vector2(320, 300), "UP/DOWN: SELECT   J: BUY   K: LEAVE", 7, Color("f0e2b0"), {"kind": "label", "align": 1, "outline": 1.5})


static func party(s, c: CanvasItem) -> void:
	dim(c)
	UI.panel(c, Rect2(60, 40, 520, 280), "PICK YOUR DUO  -  GAME SAVED")
	var roster: Array = Game.state["roster"]
	var rows: Array = []
	for id in roster:
		var mark: String = "[%d] " % (s.party_picks.find(id) + 1) if s.party_picks.has(id) else "[ ] "
		rows.append("%s%s  -  %s   (%s)" % [mark, Game.NAMES.get(id, id), Game.TITLES.get(id, ""), Layout.SKILL_NAMES.get(id, "NO FIELD SKILL")])
	rows.append("OPEN JOURNAL (HOMEWORK, REPORT CARDS, BADGES)")
	rows.append("DONE")
	UI.list(c, Vector2(84, 84), rows, s.party_cur, 8, 6, 330.0)
	for i in mini(2, s.party_picks.size()):
		var id: String = str(s.party_picks[i])
		bust_frame(c, Rect2(436 + i * 70, 76 + i * 10, 66 if i == 0 else 56, 80 if i == 0 else 70), id, "neutral", Game.COLORS.get(id, Color.WHITE))
		Ink.letter(c, Vector2(436 + i * 70 + (33 if i == 0 else 28), 170 + i * 10), "LEADER" if i == 0 else "PARTNER", 7, GOLD, {"kind": "label", "align": 1, "outline": 1.5})
	Ink.letter(c, Vector2(320, 312), "J: PICK / DROP   K: DONE   (1ST PICK LEADS; U SWAPS IN THE FIELD)", 7, Color("f0e2b0"), {"kind": "label", "align": 1, "outline": 1.5})


static func caught(s, c: CanvasItem) -> void:
	c.draw_rect(Rect2(0, 0, 640, 360), Color(0, 0, 0, minf(1.0, s.ov_t * 3.0)))
	if s.ov_t < 0.3:
		return
	var a: float = clampf((s.ov_t - 0.3) * 4.0, 0.0, 1.0)
	Ink.halftone_fast(c, Rect2(0, 0, 640, 360), Color(0.7, 0.05, 0.05, 0.5 * a), 0.5)
	var sh := Vector2(sin(s.t * 60.0), cos(s.t * 47.0)) * 1.5
	Ink.speed_lines(c, Vector2(180, 200), 70.0, 380.0, 26, Color(1, 1, 1, 0.14), 3)
	Paint.char(c, "caught:p", {"id": "npc", "frame": "parent_m_point", "tint": Color.WHITE, "scale": 1.3}, Vector2(170, 352) + sh, 1, "idle", s.t, 1.55, {"noshadow": true})
	Paint.char(c, "pl:" + s.leader(), s.leader(), Vector2(500, 346), -1, "hit", s.t, 1.3, {"noshadow": true})
	var ln: String = s.CAUGHT_LINES[(int(Game.state.get("coins", 0)) + int(s.px / 100.0)) % s.CAUGHT_LINES.size()]
	var shown: String = ln.substr(0, int((s.ov_t - 0.3) * 30.0))
	var w: float = Ink.text_w(ln, 20.0, "body") + 36.0
	Ink.balloon(c, Rect2(320 - w / 2, 34, w, 40), Vector2(190, 150), Color("fffdf4"), "shout", 2.0)
	Ink.letter(c, Vector2(320 - w / 2 + 18, 60), shown, 20, Art.RED, {"kind": "body"})
	if s.ov_t > 1.5:
		Ink.stamp(c, Vector2(420, 190), "CAUGHT", clampf((s.ov_t - 1.5) * 2.0, 0.0, 1.0), Art.RED, 34)


static func encounter(s, c: CanvasItem) -> void:
	var k: float = clampf(s.ov_t / 0.9, 0.0, 1.0)
	var e: float = 1.0 - pow(1.0 - clampf(k * 3.0, 0.0, 1.0), 3.0)
	var lid: String = s.leader()
	var lcol: Color = Game.COLORS.get(lid, Color.WHITE)
	var en_id := "prefect"
	var t1: Array = s.enc["cfg"].get("team1", [])
	if not t1.is_empty():
		var f0 = t1[0]
		var cand: String = str(f0.get("kit", "")) if f0 is Dictionary else str(f0)
		if Sprites.has_char(cand):
			en_id = cand
	var off: float = (1.0 - e) * 700.0
	# two slanted panels crashing in
	var lp := PackedVector2Array([Vector2(-off - 20, 0), Vector2(380 - off, 0), Vector2(300 - off, 360), Vector2(-off - 20, 360)])
	var rp := PackedVector2Array([Vector2(340 + off, 0), Vector2(660 + off, 0), Vector2(660 + off, 360), Vector2(260 + off, 360)])
	Ink.poly(c, lp, lcol.darkened(0.45), 3.0)
	Ink.poly(c, rp, Color("5a0e14"), 3.0)
	Ink.halftone_fast(c, Rect2(0, 0, 300, 360), Color(lcol.lightened(0.2), 0.5), 0.5)
	Ink.halftone_fast(c, Rect2(380, 0, 260, 360), Color(0.9, 0.2, 0.2, 0.45), 0.5)
	Ink.speed_lines(c, Vector2(320, 180), 60.0, 420.0, 30, Color(1, 1, 1, 0.16), int(s.ov_t * 10.0))
	Paint.char(c, "enc:p", lid, Vector2(120 - off * 0.3, 350), 1, "special", s.t, 1.85, {"noshadow": true})
	Paint.char(c, "enc:e", {"id": en_id, "tint": Color.WHITE, "scale": 1.0}, Vector2(520 + off * 0.3, 350), -1, "idle", s.t, 1.85, {"noshadow": true})
	if k > 0.3:
		var sk: float = clampf((k - 0.3) * 5.0, 0.0, 1.0)
		var sc: float = 1.0 + (1.0 - sk) * 2.5
		Ink.burst(c, Vector2(320, 150), 40.0 * sc, 64.0 * sc, 14, Color("ffe040"), 3.0, s.ov_t * 1.5, 0.15, 3)
		Ink.letter(c, Vector2(320, 172), "VS", 66, Color.WHITE, {"outline": 6, "align": 1, "skew": 0.2, "rot": -0.08, "scale": sc, "shadow": Vector2(3, 3)})
	# slash wipe line
	var sl: float = clampf((k - 0.1) * 3.0, 0.0, 1.0)
	if sl < 1.0:
		c.draw_line(Vector2(380, -10) + Vector2(-80, 380) * sl * 0.0, Vector2(300, 370), Color(1, 1, 1, 1.0 - sl), 6.0)
	var fs: String = str(s.enc.get("fs", ""))
	var word := "DHISHOOM!" if fs == "player" else ("GOTCHA!" if fs == "enemy" else "BAM!")
	Ink.letter(c, Vector2(320, 70), word, 26, Color("ffe040"), {"outline": 4, "align": 1, "skew": 0.18, "rot": 0.08, "shadow": Vector2(2, 2)})
	Ink.letter(c, Vector2(320, 318), str(s.enc["cfg"].get("intro", "FIGHT!")), 20, Color.WHITE, {"kind": "display", "outline": 4, "align": 1, "skew": 0.12})
	if fs != "":
		Ink.stamp(c, Vector2(320, 340), "FIRST STRIKE!" if fs == "player" else "AMBUSHED!", clampf(k * 1.4, 0.0, 1.0), GOLD if fs == "player" else Art.RED, 18)
