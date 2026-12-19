extends Node2D
## SCHOOL MAP: fog-of-war graph of the school (rooms, links, current room, objective, fast travel between stairwells/gate).
## params: {"school_back": params-for-school} (opened from school mode with P) | {} / title (free). Keys: arrows = pick room,
## confirm = fast travel (gate / stairwells you've visited), special = REPORT CARDS page, cancel = back.
## Debug: --visited=a,b,c reveals rooms. --allrooms reveals everything.

const Art = preload("res://scripts/art/art.gd")
const Rooms = preload("res://scripts/world/rooms.gd")
const Cards = preload("res://scripts/world/cards.gd")
const UI = preload("res://scripts/world/ui.gd")
const Layout = preload("res://scripts/world/layout.gd")
const Quests = preload("res://scripts/world/quests.gd")
const Ink = preload("res://scripts/art/ink.gd")
const Paint = preload("res://scripts/world/paint.gd")
const Sprites = preload("res://scripts/art/sprites.gd")

const BANDS := [["TERRACE", 58], ["FIRST FLOOR", 118], ["GROUND FLOOR", 178], ["GROUND: SIDE ROOMS", 238], ["BASEMENT", 280]]

var params := {}
var t := 0.0
var cur := "gate"
var page := "map"  ## map | cards
var card_cur := 0
var msg := ""
var msg_t := 0.0
var here := "gate"
var goal_room := ""


func can_pause() -> bool:
	return true


func _ready() -> void:
	var back: Dictionary = params.get("school_back", {})
	here = str(back.get("resume", {}).get("room", Game.state.get("world", {}).get("room", "gate")))
	cur = here
	goal_room = str(back.get("goal", {}).get("room", ""))
	if Game.cli.has("visited"):
		for r in str(Game.cli["visited"]).split(","):
			if not Game.state["visited"].has(r):
				Game.state["visited"].append(r)


func _visited(id: String) -> bool:
	return Game.cli.has("allrooms") or Game.state["visited"].has(id) or id == here


func _shown(id: String) -> bool:
	if _visited(id):
		return true
	for n in Layout.neighbors(id):
		if _visited(n):
			return true
	return false


func _process(d: float) -> void:
	t += d
	msg_t = maxf(0.0, msg_t - d)
	queue_redraw()


func _input(e: InputEvent) -> void:
	if page == "cards":
		var step := 0
		if e.is_action_pressed("right"):
			step = 1
		elif e.is_action_pressed("left"):
			step = -1
		elif e.is_action_pressed("down"):
			step = 7
		elif e.is_action_pressed("up"):
			step = -7
		if step != 0:
			card_cur = posmod(card_cur + step, Cards.LIST.size())
			Sfx.play("select")
		if UI.cancel(e) or UI.confirm(e) or e.is_action_pressed("special"):
			page = "map"
		return
	if e.is_action_pressed("special"):
		page = "cards"
		return
	var dir := Vector2.ZERO
	if e.is_action_pressed("right"):
		dir = Vector2.RIGHT
	elif e.is_action_pressed("left"):
		dir = Vector2.LEFT
	elif e.is_action_pressed("up"):
		dir = Vector2.UP
	elif e.is_action_pressed("down"):
		dir = Vector2.DOWN
	if dir != Vector2.ZERO:
		_nav(dir)
	elif UI.confirm(e):
		_travel()
	elif UI.cancel(e) or e.is_action_pressed("taunt"):
		_leave()


func _nav(dir: Vector2) -> void:
	var best := ""
	var bs := 1e9
	var p0: Vector2 = Layout.MAP_POS[cur]
	for id in Layout.MAP_POS:
		if id == cur or not _shown(id):
			continue
		var dv: Vector2 = Layout.MAP_POS[id] - p0
		if dv.normalized().dot(dir) < 0.35:
			continue
		var sc: float = dv.length() + (1.0 - dv.normalized().dot(dir)) * 80.0
		if sc < bs:
			bs = sc
			best = id
	if best != "":
		cur = best
		Sfx.play("select")


func _back() -> Dictionary:
	return params.get("school_back", {})


func _leave() -> void:
	if params.has("school_back"):
		Game.goto(Game.SCHOOL, _back())
	elif params.has("on_done") and params["on_done"] is Callable:
		params["on_done"].call()
	else:
		Game.goto(Game.TITLE if ResourceLoader.exists(Game.TITLE) else Game.ARENA)


func _travel() -> void:
	if cur == here:
		if params.get("free", false) and not params.has("school_back"):  # title MAP: confirm on your spot = walk into the school
			Game.goto(Game.SCHOOL, {})
		else:
			_leave()
		return
	if not _visited(cur) or not Layout.STAIRWELLS.has(cur):
		Sfx.play("block")
		msg = "FAST TRAVEL: ONLY THE GATE AND STAIRWELLS YOU'VE VISITED. THE REST IS WALKING."
		msg_t = 2.5
		return
	if not Layout.room_open(cur):
		Sfx.play("block")
		msg = "THAT WING IS STILL LOCKED."
		msg_t = 2.0
		return
	var b: Dictionary = _back().duplicate(true)
	var old: Dictionary = b.get("resume", {})
	b["resume"] = {"room": cur, "x": float(Layout.STAIRWELLS[cur]), "timer_left": old.get("timer_left", 0.0), "entry_x": float(Layout.STAIRWELLS[cur]), "leader_i": old.get("leader_i", 0)}
	b.erase("start")
	Sfx.play("confirm")
	Game.goto(Game.SCHOOL, b)


# ================================================================ drawing
func _paper() -> void:
	var tex := Sprites.image("res://assets/ui/paper_tex.png")
	draw_rect(Rect2(0, 0, 640, 360), Color("d8c496"))
	if tex != null:
		draw_texture_rect(tex, Rect2(0, 0, 640, 360), false, Color(1.0, 0.93, 0.78))
	for k in 6:  # aged vignette
		draw_rect(Rect2(k * 3, k * 3, 640 - k * 6, 360 - k * 6), Color(0.35, 0.2, 0.08, 0.07), false, 6.0)


func _draw() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_paper()
	if page == "cards":
		_draw_cards()
		return
	Ink.letter(self, Vector2(320, 26), "SCHOOL MAP", 24, Color("c8102a"), {"align": 1, "skew": 0.15, "outline": 3, "outline_col": Art.OUTLINE, "rot": -0.02})
	# building cutaway: roof, floors as hatched slabs
	Ink.poly(self, [Vector2(14, 36), Vector2(626, 36), Vector2(626, 304), Vector2(14, 304)], Color(1, 0.97, 0.88, 0.35), 2.4)
	for b in BANDS:
		var y: float = b[1]
		Ink.stroke(self, [Vector2(16, y + 22), Vector2(624, y + 22)], 2.2, 2.2, Color("5a4630"))
		for hx in range(18, 622, 9):
			draw_line(Vector2(hx, y + 22), Vector2(hx - 5, y + 27), Color(0.35, 0.27, 0.18, 0.45), 1.0)
		Ink.letter(self, Vector2(20, y - 20), str(b[0]), 8, Color("6a5640"), {"kind": "body"})
	# links
	var drawn := {}
	for r in Layout.MAP_POS:
		if not _shown(r):
			continue
		for l in Layout.links_of(r):
			var to: String = l["to"]
			var key: String = r + ">" + to if r < to else to + ">" + r
			if drawn.has(key) or not Layout.MAP_POS.has(to) or not _shown(to):
				continue
			if l["opts"].get("hidden", false) and not Game.flag(str(l["opts"].get("gate", ""))):
				continue
			drawn[key] = true
			var open: bool = Layout.link_ok(l)
			var col := Color("3a2a1a") if open else Color("8a7a6a")
			var kind: String = l["kind"]
			if kind == "stair":
				col = Color("1a4a8a") if open else col
			elif kind == "secret" or kind == "hatch":
				col = Color("a02a6a") if open else col
			var a: Vector2 = Layout.MAP_POS[r]
			var b2: Vector2 = Layout.MAP_POS[to]
			if open:
				Ink.stroke(self, [a, b2], 2.6, 2.6, col)
			else:
				var n := int(a.distance_to(b2) / 8.0)
				for k in n:
					if k % 2 == 0:
						draw_line(a.lerp(b2, float(k) / n), a.lerp(b2, float(k + 1) / n), col, 2.0)
				Ink.letter(self, (a + b2) / 2.0 + Vector2(0, 5), "x", 14, Art.RED, {"align": 1, "outline": 2})
	for r in Layout.MAP_POS:
		if _shown(r):
			_draw_node(r)
	var nm: String = str(Rooms.get_room(cur).get("name", cur)) if _visited(cur) else "??? (UNEXPLORED)"
	var tip := ""
	if Layout.STAIRWELLS.has(cur) and _visited(cur):
		tip = "   [J] FAST TRAVEL" if cur != here else "   (YOU ARE HERE)"
	Paint.strip(self, Vector2(320, 320), (nm + tip) if msg_t <= 0.0 else msg, 10.0, Color("fff3c0") if msg_t <= 0.0 else Color("ffc8c0"))
	Ink.letter(self, Vector2(10, 352), "ARROWS: SELECT   J: FAST TRAVEL (GATE / STAIRWELLS)   L: REPORT CARDS   K / P: BACK", 8, Color("4a3a2a"), {"kind": "label"})
	Paint.icon(self, "report_card", Vector2(556, 346), 18.0, {"shadow": false})
	Ink.letter(self, Vector2(632, 352), "CARDS %d/21" % Game.state["cards"].size(), 9, Color("4a3a2a"), {"kind": "label", "align": 2})
	if goal_room != "":
		Paint.strip(self, Vector2(320, 338), "OBJECTIVE: " + str(_back().get("goal", {}).get("label", "")), 7.0, Color("ffe880"))


func _draw_node(id: String) -> void:
	var p: Vector2 = Layout.MAP_POS[id]
	var vis := _visited(id)
	var rect := Rect2(p.x - 34, p.y - 15, 68, 30)
	var frame := Color("f6efdc")
	Ink.poly(self, [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)], frame, 2.2)
	var inner := rect.grow(-2.0)
	if vis:
		Paint.thumb(self, inner, Paint.first_panel(id), Color.WHITE if Layout.room_open(id) else Color(0.55, 0.5, 0.45))
		var nm: String = str(Rooms.get_room(id).get("name", id)).split(" (")[0].replace("& BADMINTON NETS", "")
		Paint.strip(self, p + Vector2(0, 21), nm, 6.0, Color("fff3c0"))
	else:  # fog = pencil hatching
		draw_rect(inner, Color(0.8, 0.74, 0.6))
		for hx in range(-30, 70, 5):
			draw_line(Vector2(inner.position.x + hx, inner.end.y), Vector2(inner.position.x + hx + 30, inner.position.y), Color(0.3, 0.26, 0.22, 0.6), 1.0)
		draw_rect(rect, Art.OUTLINE, false, 1.0)
		Ink.letter(self, p + Vector2(0, 6), "?", 18, Color("4a3a2a"), {"align": 1, "outline": 2, "outline_col": Color("f6efdc")})
	if Layout.STAIRWELLS.has(id) and vis:
		Paint.strip(self, p + Vector2(32, -17), "FT", 6.0, Color("a8d8ff"))
	if id == goal_room:
		Paint.icon(self, "arrow_marker", p + Vector2(0, -30 + sin(t * 5.0) * 2.0), 20.0, {"rot": PI, "shadow": false})
	if vis and Quests.active_rooms().has(id):  # homework markers
		Ink.burst(self, p + Vector2(-34, -14 + sin(t * 5.0 + p.x) * 2.0), 6.0, 10.0, 8, Color("7ae0ff"), 1.4, t)
		Ink.letter(self, p + Vector2(-34, -9 + sin(t * 5.0 + p.x) * 2.0), "!", 12, Art.OUTLINE, {"align": 1})
	if id == here:
		Ink.burst(self, p + Vector2(-30, 14), 4.0, 8.0 + sin(t * 6.0), 8, Art.RED, 1.2, t)
		Ink.letter(self, p + Vector2(-30, 28), "YOU", 7, Art.RED, {"kind": "label", "align": 1, "outline": 1.5, "outline_col": Color("f6efdc")})
	if id == cur:
		Ink.poly(self, [rect.grow(5).position, Vector2(rect.grow(5).end.x, rect.grow(5).position.y), rect.grow(5).end, Vector2(rect.grow(5).position.x, rect.grow(5).end.y)], Color(1, 0.85, 0.2, 0.0), 2.5 + sin(t * 8.0) * 0.5, Color("e0302a"))


func _draw_cards() -> void:
	Ink.letter(self, Vector2(320, 28), "REPORT CARDS  %d/21" % Game.state["cards"].size(), 22, Color("c8102a"), {"align": 1, "skew": 0.15, "outline": 3, "outline_col": Art.OUTLINE})
	for i in Cards.LIST.size():
		var cx: float = 30.0 + (i % 7) * 40.0
		var cy: float = 44.0 + (i / 7) * 56.0
		var have: bool = Cards.owned(Cards.LIST[i]["id"])
		var sel: bool = i == card_cur
		var r := Rect2(cx, cy, 34, 46)
		if sel:
			Ink.poly(self, [r.grow(3).position, Vector2(r.grow(3).end.x, r.grow(3).position.y), r.grow(3).end, Vector2(r.grow(3).position.x, r.grow(3).end.y)], Art.GOLD, 2.0)
		if have:
			Paint.icon(self, "report_card_gold" if sel else "report_card", r.get_center(), 46.0, {"shadow": false})
		else:
			Ink.poly(self, [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)], Color(0.55, 0.5, 0.45, 0.5), 1.4)
			Ink.letter(self, Vector2(cx + 17, cy + 30), "?", 18, Color("4a3a2a"), {"align": 1})
	var cd: Dictionary = Cards.LIST[card_cur]
	var have2: bool = Cards.owned(cd["id"])
	var p := Rect2(330, 44, 296, 270)
	UI.panel(self, p, cd["name"] if have2 else "??? (NOT FOUND)")
	if have2:
		Art.text(self, Vector2(342, 76), cd["power"], 9, Art.GOLD, 0, 2)
		var h := Art.paragraph(self, Vector2(342, 98), cd["story"], 276.0, 8, Color.WHITE, 11.0)
		Art.text(self, Vector2(342, 98 + h + 14), "PASSIVE:", 8, Art.GOLD, 0, 1)
		Art.paragraph(self, Vector2(342, 98 + h + 28), Cards.effect_text(cd["id"]), 276.0, 8, Art.CREAM, 11.0)
	else:
		Art.paragraph(self, Vector2(342, 88), "Find it in a locker, a back room, or on a very suspicious pedestal. Smash things. Be thorough.", 276.0, 8, Art.CREAM, 11.0)
	Ink.letter(self, Vector2(30, 240), "ARROWS: BROWSE   J / K: BACK", 9, Color("4a3a2a"), {"kind": "label"})
	Ink.letter(self, Vector2(30, 256), "21 STUDENTS. 21 POWERS. ZERO USEFUL.", 9, Color("4a3a2a"), {"kind": "label"})
