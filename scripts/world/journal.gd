extends Node2D
## THE JOURNAL: HOMEWORK (main objective + side quests), REPORT CARDS (the seven's grades/perks), BADGES (equip 3), CHEMISTRY, MAP.
## Opened from school mode with the Assist button [I], and from the pause / party overlay. params: {"school_back": school params}.
## Keys: U / I (tag / assist, also Q / E and shoulder buttons) switch tabs. Arrows move. J = confirm (track quest / equip badge / open map). K / Esc = back.

const Art = preload("res://scripts/art/art.gd")
const Ink = preload("res://scripts/art/ink.gd")
const UI = preload("res://scripts/world/ui.gd")
const Cards = preload("res://scripts/world/cards.gd")
const Quests = preload("res://scripts/world/quests.gd")
const Layout = preload("res://scripts/world/layout.gd")
const Rooms = preload("res://scripts/world/rooms.gd")
const Chem = preload("res://scripts/story/chemistry.gd")

const TABS := ["REMEMBER", "HOMEWORK", "REPORT CARDS", "BADGES", "CHEMISTRY", "MAP"]  ## tab 0 = PEOPLE I HAVE TO REMEMBER (STORY_V3 6.6)
const BOARD := Color("2f5d3a")
const CHALK := Color("f2e6c4")
const PERK := [
	"ENROLLED. (THE BAR IS ON THE FLOOR.)", "+2% HP, +2% DAMAGE", "+4% HP, +4% DAMAGE", "+6% HP/DMG, AND +25 START METER",
	"+8% HP, +8% DAMAGE", "+10% HP/DMG, AND +5% SPEED", "+12% HP, +12% DAMAGE", "+14% HP/DMG. TOP OF THE CLASS. (STILL NOT FULL MARKS.)"]

var params := {}
var t := 0.0
var tab := 1
var cur := {"hw": 0, "rc": 0, "bd": 0, "ch": 0}
var chem_c := Vector2i(0, 1)
var msg := ""
var msg_t := 0.0
var hw_rows: Array = []


func can_pause() -> bool:
	return false


func _ready() -> void:
	var c: Dictionary = Game.cli  # debug seeding for screenshots: --marks=N --allcards --badges=a,b --qstart=a,b --allchars
	if c.has("allchars"):
		for ch in Game.CHARS:
			if not Game.state["roster"].has(ch):
				Game.state["roster"].append(ch)
	if c.has("marks"):
		for ch in Game.CHARS:
			Game.state["marks"][ch] = int(c["marks"]) + Game.CHARS.find(ch) * 37
	if c.has("allcards"):
		for cd in Cards.LIST:
			Cards.grant(cd["id"])
	if c.has("badges"):
		Game.state["badges"] = Array(str(c["badges"]).split(","))
	if c.has("act"):
		Game.state["act"] = int(c["act"])
	if c.has("qstart"):
		for qid in str(c["qstart"]).split(","):
			if not Quests.started(qid):
				Quests.start(qid)
	if c.has("qdone"):
		for qid in str(c["qdone"]).split(","):
			Quests.start(qid)
			Quests.complete(qid)
	if Game.cli.has("jtab"):
		tab = clampi(int(Game.cli["jtab"]), 0, TABS.size() - 1)
	_build_hw()
	if Game.cli.has("jcur"):
		cur["hw"] = int(Game.cli["jcur"])


func _back() -> Dictionary:
	return params.get("school_back", {})


func _leave() -> void:
	Sfx.play("select")
	var b := _back()
	if b.is_empty():
		Game.goto(Game.TITLE if ResourceLoader.exists(Game.TITLE) else Game.SCHOOL)
	else:
		Game.goto(Game.SCHOOL, b)


func _process(d: float) -> void:
	t += d
	msg_t = maxf(0.0, msg_t - d)
	queue_redraw()


func _flash(s: String) -> void:
	msg = s
	msg_t = 2.4


func _build_hw() -> void:
	hw_rows = []
	var main_label: String = str(_back().get("goal", {}).get("label", ""))
	hw_rows.append({"k": "main", "label": main_label if main_label != "" else "FREE ROAM"})
	for id in Quests.active_ids():
		hw_rows.append({"k": "active", "id": id})
	for q in Quests.LIST:
		if Quests.status(q["id"]) == "available":
			hw_rows.append({"k": "new", "id": q["id"]})
	for q in Quests.LIST:
		if Quests.is_done(q["id"]):
			hw_rows.append({"k": "done", "id": q["id"]})


# ================================================================ input
func _input(e: InputEvent) -> void:
	if e is InputEventKey and e.echo:
		return
	if e.is_action_pressed("pause") or UI.cancel(e):
		_leave()
		return
	if e.is_action_pressed("tag") or e.is_action_pressed("assist"):
		tab = posmod(tab + (-1 if e.is_action_pressed("tag") else 1), TABS.size())
		Sfx.play("select")
		return
	match tab - 1:
		-1:
			if e.is_action_pressed("right") or e.is_action_pressed("left"):
				tab = posmod(tab + (1 if e.is_action_pressed("right") else -1), TABS.size())
				Sfx.play("select")
		0:
			if e.is_action_pressed("right") or e.is_action_pressed("left"):
				tab = posmod(tab + (1 if e.is_action_pressed("right") else -1), TABS.size())
				Sfx.play("select")
				return
			cur["hw"] = UI.nav(e, int(cur["hw"]), hw_rows.size())
			if UI.confirm(e):
				var r: Dictionary = hw_rows[int(cur["hw"])]
				if r["k"] == "active":
					Game.state["tracked"] = "" if Game.state.get("tracked", "") == r["id"] else r["id"]
					_flash("TRACKING: %s" % Quests.get_q(r["id"])["name"] if Game.state["tracked"] != "" else "TRACKING: NOTHING (NEWEST QUEST SHOWS)")
		1:
			var n: int = Game.CHARS.size()
			if e.is_action_pressed("right"):
				cur["rc"] = posmod(int(cur["rc"]) + 1, n)
				Sfx.play("select")
			elif e.is_action_pressed("left"):
				cur["rc"] = posmod(int(cur["rc"]) - 1, n)
				Sfx.play("select")
		2:
			var n2: int = Cards.LIST.size()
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
				cur["bd"] = posmod(int(cur["bd"]) + step, n2)
				Sfx.play("select")
			elif UI.confirm(e):
				var id: String = Cards.LIST[int(cur["bd"])]["id"]
				if not Cards.owned(id):
					_flash("NOT FOUND YET. SMASH THINGS. BE THOROUGH.")
				elif Game.state["badges"].has(id):
					Game.unequip_badge(id)
					_flash("UNEQUIPPED.")
				elif Game.equip_badge(id):
					_flash("EQUIPPED: %s" % Cards.effect_text(id))
					Sfx.play("super", -8.0)
				else:
					_flash("ONLY 3 BADGES FIT ON A BLAZER. UNEQUIP ONE FIRST.")
					Sfx.play("block")
		3:
			var dv := Vector2i.ZERO
			if e.is_action_pressed("right"):
				dv.x = 1
			elif e.is_action_pressed("left"):
				dv.x = -1
			elif e.is_action_pressed("down"):
				dv.y = 1
			elif e.is_action_pressed("up"):
				dv.y = -1
			if dv != Vector2i.ZERO:
				chem_c = Vector2i(posmod(chem_c.x + dv.x, 7), posmod(chem_c.y + dv.y, 7))
				Sfx.play("select")
		4:
			if e.is_action_pressed("right") or e.is_action_pressed("left"):
				tab = posmod(tab + (1 if e.is_action_pressed("right") else -1), TABS.size())
				Sfx.play("select")
			elif UI.confirm(e):
				Game.goto(Game.MAP, {"school_back": _back()})


# ================================================================ drawing
func _quad(r: Rect2, sk := 3.0) -> PackedVector2Array:
	return PackedVector2Array([r.position + Vector2(0, sk), Vector2(r.end.x, r.position.y), r.end - Vector2(0, sk), Vector2(r.position.x, r.end.y)])


func _draw() -> void:
	draw_rect(Rect2(0, 0, 640, 360), Color("4a2e1c"))
	Ink.gradient_rect(self, Rect2(0, 0, 640, 360), Color("5a3822"), Color("3a2314"))
	# chalkboard
	var bd := Rect2(12, 44, 616, 282)
	Ink.panel(self, _quad(bd, 2.0), BOARD, 4.0)
	draw_rect(bd.grow(-5), Color(0, 0, 0, 0.0))
	Ink.halftone_fast(self, Rect2(bd.position.x + 4, bd.end.y - 40, bd.size.x - 8, 36), Color("3a7048"), 0.5)
	for i in 6:
		draw_line(Vector2(bd.position.x + 8, bd.end.y - 10 - i * 0), Vector2(bd.position.x + 8, bd.end.y - 10), Color(0, 0, 0, 0))
	_draw_ruler()
	_draw_tabs()
	match tab - 1:
		-1: _draw_people(bd)
		0: _draw_hw(bd)
		1: _draw_rc(bd)
		2: _draw_badges(bd)
		3: _draw_chem(bd)
		4: _draw_map(bd)
	if msg_t > 0.0:
		var w: float = Art.text_width(msg, 9) + 26.0
		var r := Rect2(320.0 - w / 2.0, 296, w, 20)
		Ink.panel(self, _quad(r, 2.0), Color("f6efdc"), 2.0)
		Art.text(self, Vector2(320, 310), msg, 9, Art.OUTLINE, 1, 0)


func _draw_ruler() -> void:
	var r := Rect2(12, 332, 616, 22)
	Ink.panel(self, _quad(r, 0.0), Color("e8c860"), 2.5)
	for i in 62:
		var x: float = 16.0 + i * 9.8
		var h: float = 9.0 if i % 5 == 0 else 5.0
		draw_line(Vector2(x, 332), Vector2(x, 332.0 + h), Art.OUTLINE, 1.2)
		if i % 5 == 0 and i > 0 and i < 50:
			Art.text(self, Vector2(x + 2, 349), str(i / 5), 7, Art.OUTLINE, 0, 0)
	Art.text(self, Vector2(632, 349), "U / I: TABS   J: SELECT   K: BACK", 7, Color("7a5a1a"), 2, 0)


func _draw_tabs() -> void:
	var w: float = 612.0 / TABS.size() - 4.0
	for i in TABS.size():
		var x: float = 14.0 + i * (w + 4.0)
		var sel: bool = i == tab
		var top: float = 8.0 if sel else 16.0
		var pts := PackedVector2Array([Vector2(x, 46), Vector2(x + 10, top), Vector2(x + w - 10, top), Vector2(x + w, 46)])
		Ink.poly(self, pts, Art.GOLD if sel else Color("c8b890"), 2.5)
		Ink.letter(self, Vector2(x + w / 2.0, 36), TABS[i], 14 if sel else 12, Art.OUTLINE, {"align": 1, "skew": 0.12})
		if i == 1 and Quests.status_count("available") > 0:
			Ink.letter(self, Vector2(x + w - 6, top + 12), "!", 14, Art.RED, {"outline": 2, "align": 1})


# ---------------------------------------------------------------- PEOPLE I HAVE TO REMEMBER (Adi's handwriting; ticked off in Act 4; the last line is Ashwatthama)
func _draw_people(bd: Rect2) -> void:
	var page := Rect2(150, 54, 340, 268)
	Ink.poly(self, _quad(page, 2.0), Color("f1e7c6"), 3.0)
	for i in 14:
		draw_line(Vector2(page.position.x + 10, page.position.y + 62 + i * 15.5), Vector2(page.end.x - 10, page.position.y + 62 + i * 15.5), Color(0.55, 0.5, 0.4, 0.45), 1.0)
	draw_line(Vector2(page.position.x + 34, page.position.y + 52), Vector2(page.position.x + 34, page.end.y - 8), Color(0.8, 0.2, 0.2, 0.45), 1.0)
	Ink.letter(self, Vector2(page.position.x + 14, page.position.y + 30), "PEOPLE I HAVE TO REMEMBER", 17, Color("1c2a6a"), {"skew": 0.2})
	Ink.letter(self, Vector2(page.position.x + 14, page.position.y + 45), "PRESENT %d" % Game.story_count(), 9, Art.RED, {"kind": "label"})
	var rows: Array = Game.people_page()
	for i in rows.size():
		var r: Dictionary = rows[i]
		var y: float = page.position.y + 75.0 + i * 15.5
		var nm: String = str(r["name"])
		Ink.letter(self, Vector2(page.position.x + 42, y), nm, 13, Color("1c2a6a"), {"kind": "body", "skew": 0.2})
		if nm == "" and not r["ticked"]:
			draw_line(Vector2(page.position.x + 42, y + 1), Vector2(page.position.x + 190, y + 1), Color(0.3, 0.3, 0.5, 0.5), 1.0)
		if r["ticked"]:
			Ink.stroke(self, [Vector2(page.position.x + 14, y - 4), Vector2(page.position.x + 19, y + 1), Vector2(page.position.x + 28, y - 10)], 2.5, 2.5, Color("2fa84a"))
	if rows.size() == 1 and str(rows[0]["name"]) == "":
		Ink.letter(self, Vector2(page.position.x + 42, page.position.y + 91.0), "(nobody yet)", 10, Color(0.4, 0.4, 0.5, 0.6), {"kind": "body", "skew": 0.2})


# ---------------------------------------------------------------- HOMEWORK
func _reward_text(q: Dictionary) -> String:
	var parts: Array = []
	for r in q["reward"]:
		var kv: PackedStringArray = str(r).split(":", true, 1)
		var v: String = kv[1] if kv.size() > 1 else ""
		match kv[0]:
			"coins": parts.append("%d COINS" % int(float(v)))
			"marks": parts.append("%s MARKS" % v)
			"junk": parts.append("%d JUNK" % int(float(v)))
			"item": parts.append(v.to_upper())
			"card": parts.append("BADGE: " + str(Cards.info(v).get("name", v)))
			"chem":
				var ab: PackedStringArray = v.split(",")
				parts.append("%s + %s CHEMISTRY" % [str(Game.NAMES.get(ab[0], ab[0])), str(Game.NAMES.get(ab[1], ab[1]))])
	return ", ".join(parts)


func _room_name(id: String) -> String:
	return str(Rooms.get_room(id).get("name", id)).split(" (")[0]


func _draw_hw(bd: Rect2) -> void:
	var n: int = hw_rows.size()
	var cu: int = clampi(int(cur["hw"]), 0, maxi(0, n - 1))
	# list column
	Ink.letter(self, Vector2(24, 66), "HOMEWORK DIARY", 15, Art.GOLD, {"skew": 0.15, "outline": 2})
	var y := 84.0
	var first: int = clampi(cu - 8, 0, maxi(0, n - 9))
	for i in range(first, mini(n, first + 9)):
		var r: Dictionary = hw_rows[i]
		var sel: bool = i == cu
		var label := ""
		var col := CHALK
		var icon := ""
		match r["k"]:
			"main":
				label = "MAIN: " + str(r["label"]).substr(0, 24)
				icon = "*"
				col = Art.GOLD
			"active":
				label = str(Quests.get_q(r["id"])["name"])
				icon = "?"
				col = Color("7ae0ff")
			"new":
				label = str(Quests.get_q(r["id"])["name"])
				icon = "!"
				col = Art.GOLD
			"done":
				label = str(Quests.get_q(r["id"])["name"])
				icon = "x"
				col = Color("8aa890")
		if sel:
			Ink.poly(self, [Vector2(20, y - 11), Vector2(246, y - 13), Vector2(244, y + 5), Vector2(22, y + 6)], Color(Art.GOLD, 0.28), 1.5)
		Ink.letter(self, Vector2(26, y + 1), icon, 13, col, {"outline": 2})
		Art.text(self, Vector2(42, y), label, 8, col, 0, 2)
		if r["k"] == "done":
			draw_line(Vector2(42, y - 3), Vector2(42 + Art.text_width(label, 8), y - 3), Color("8aa890"), 1.5)
		y += 21.0
	Art.text(self, Vector2(24, 308), "DONE: %d / %d     [J] TRACK" % [Quests.done_count(), Quests.LIST.size()], 7, Art.CREAM, 0, 1)
	# detail panel
	var dr := Rect2(256, 54, 366, 250)
	Ink.panel(self, _quad(dr, 3.0), Color("f6efdc"), 3.0, 2.0, Color.WHITE)
	Ink.halftone_fast(self, Rect2(dr.end.x - 90, dr.position.y + 4, 84, 50), Color("e0302a", 0.16), 0.7)
	var r: Dictionary = hw_rows[cu]
	var x0 := dr.position.x + 12.0
	if r["k"] == "main":
		Ink.letter(self, Vector2(x0, 80), "MAIN HOMEWORK", 20, Art.OUTLINE, {"skew": 0.15})
		Art.paragraph(self, Vector2(x0, 104), str(r["label"]), 340.0, 10, Color("3a2a4a"), 13.0)
		var goal: Dictionary = _back().get("goal", {})
		if not goal.is_empty():
			Art.text(self, Vector2(x0, 150), "WHERE: %s" % _room_name(str(goal["room"])), 9, Color("c8102a"), 0, 0)
		Art.paragraph(self, Vector2(x0, 176), "The story waits for you. The school does not. Explore: talk to everyone, smash lockers, use each kid's field skill on the gates. Side homework gives marks, coins, badges and chemistry.", 340.0, 8, Color("5a4a60"), 11.0)
		return
	var q := Quests.get_q(r["id"])
	Ink.letter(self, Vector2(x0, 80), q["name"], 18, Art.OUTLINE, {"skew": 0.15})
	var hh := Art.paragraph(self, Vector2(x0, 98), q["blurb"], 340.0, 8, Color("5a4a60"), 11.0)
	var yy: float = 98.0 + hh + 8.0
	var stp := Quests.step_of(r["id"]) if r["k"] == "active" else (999 if r["k"] == "done" else -1)
	for i in q["steps"].size():
		var s: Dictionary = q["steps"][i]
		var mark := "[ ]"
		var col := Color("8a7a9a")
		if i < stp:
			mark = "[x]"
			col = Color("3a8a4a")
		elif i == stp:
			mark = "[>]"
			col = Color("c8102a")
		var txt: String = "%s %s" % [mark, str(s["text"])]
		if i == stp:
			txt += "  (%s)" % Quests.step_progress(r["id"])
		var h := Art.paragraph(self, Vector2(x0, yy), txt, 340.0, 8, col, 10.0)
		yy += h + 3.0
		if i == stp and r["k"] == "active":
			var places: Array = []
			for tg in Quests.targets(r["id"]):
				if not tg["done"] and not places.has(_room_name(str(tg["room"]))):
					places.append(_room_name(str(tg["room"])))
			Art.text(self, Vector2(x0 + 14, yy), "WHERE: " + ", ".join(places), 7, Color("2a7a9a"), 0, 0)
			yy += 11.0
	if r["k"] == "new":
		Art.text(self, Vector2(x0, yy + 6), "NEW! TALK TO %s IN %s." % [str(q["giver"]["name"]), _room_name(str(q["giver"]["room"]))], 8, Color("c8102a"), 0, 0)
		yy += 18.0
	Art.text(self, Vector2(x0, dr.end.y - 12), "REWARD: " + _reward_text(q), 8, Color("1a6a3a"), 0, 0)


# ---------------------------------------------------------------- REPORT CARDS
func _draw_rc(bd: Rect2) -> void:
	var sel: int = int(cur["rc"])
	for i in Game.CHARS.size():
		var id: String = Game.CHARS[i]
		var x: float = 22.0 + i * 87.0
		var have: bool = Game.state["roster"].has(id)
		var r := Rect2(x, 54, 80, 74)
		Ink.panel(self, _quad(r, 2.0), Color("f6efdc") if have else Color("3a4a3e"), 3.0 if i == sel else 2.0)
		if i == sel:
			draw_rect(r.grow(4), Art.GOLD, false, 2.5)
		draw_rect(Rect2(x + 4, 58, 72, 8), Game.COLORS.get(id, Color.WHITE) if have else Color("5a6a5e"))
		Art.text(self, Vector2(x + 40, 79), str(Game.NAMES.get(id, id)), 9, Art.OUTLINE if have else Color("8a9a8e"), 1, 0)
		if have:
			Ink.letter(self, Vector2(x + 40, 118), Game.grade_of(id), 30, Color("c8102a"), {"align": 1, "rot": -0.12, "skew": 0.1})
			Art.text(self, Vector2(x + 40, 88), "LV %d" % Game.char_level(id), 7, Color("5a4a60"), 1, 0)
		else:
			Art.text(self, Vector2(x + 40, 110), "NOT YET", 8, Color("8a9a8e"), 1, 0)
	var id2: String = Game.CHARS[sel]
	var have2: bool = Game.state["roster"].has(id2)
	var dr := Rect2(22, 138, 596, 180)
	Ink.panel(self, _quad(dr, 3.0), Color("f6efdc"), 3.0, 2.0, Color.WHITE)
	for k in 8:
		draw_line(Vector2(dr.position.x + 8, dr.position.y + 22 + k * 19.0), Vector2(dr.end.x - 8, dr.position.y + 22 + k * 19.0), Color("b8c8e0"), 1.0)
	Ink.letter(self, Vector2(34, 160), "REPORT CARD", 12, Color("c8102a"), {"skew": 0.12})
	if not have2:
		Ink.letter(self, Vector2(320, 238), "NOT IN YOUR CLASS YET.", 24, Color("8a7a9a"), {"align": 1, "skew": 0.12})
		return
	# portrait
	var acc: Color = Game.COLORS.get(id2, Color.WHITE)
	Art.kid(self, Vector2(88, 284), acc, 1, "idle", t, 1.55, {"look": id2, "fist": acc})
	Ink.letter(self, Vector2(150, 184), "%s  -  %s" % [Game.NAMES.get(id2, id2), Game.TITLES.get(id2, "")], 17, Art.OUTLINE, {"skew": 0.12})
	var lv := Game.char_level(id2)
	var mk := Game.marks_of(id2)
	var lo := Game.level_marks(lv)
	var hi := Game.level_marks(lv + 1)
	Ink.stamp(self, Vector2(560, 192), Game.grade_of(id2), 1.0, Color("e0302a"), 34)
	Art.text(self, Vector2(150, 202), "FIELD SKILL: %s     MARKS: %d%s" % [str(Layout.SKILL_NAMES.get(id2, "NONE (LOYAL)")), mk, "" if lv >= 8 else " / %d" % hi], 8, Color("3a2a4a"), 0, 0)
	var frac: float = 1.0 if lv >= 8 else float(mk - lo) / float(maxi(1, hi - lo))
	Ink.bar_ruler(self, Rect2(150, 208, 250, 10), frac, frac, Game.COLORS.get(id2, Color.WHITE))
	var cb: Dictionary = Game.char_bonus(id2)
	Art.text(self, Vector2(150, 232), "NOW: HP x%.2f   DMG x%.2f   METER +%d   SPEED x%.2f" % [cb["hp"], cb["dmg"], int(cb["meter"]), cb["speed"]], 8, Color("1a6a3a"), 0, 0)
	var y := 248.0
	for L in 8:
		var got: bool = L < lv
		var line: String = "%s  %s" % [Game.GRADES[L], PERK[L]]
		Art.text(self, Vector2(150 + (L / 4) * 230, y + (L % 4) * 15), ("[x] " if got else "[ ] ") + line, 7, Color("3a8a4a") if got else Color("9a8aaa"), 0, 0)
	Art.paragraph(self, Vector2(34, 310), load("res://scripts/fight/chits.gd").line(), 570.0, 7, Color("c8102a"), 9.0)  # CHITS line (fun pass A)


# ---------------------------------------------------------------- BADGES
func _draw_badges(bd: Rect2) -> void:
	var sel: int = int(cur["bd"])
	Ink.letter(self, Vector2(24, 66), "BADGES (WEAR 3)", 15, Art.GOLD, {"skew": 0.15, "outline": 2})
	for i in 3:
		var sx: float = 190.0 + i * 76.0
		var r := Rect2(sx, 52, 70, 22)
		Ink.panel(self, _quad(r, 1.0), Color("f6efdc") if i < Game.state["badges"].size() else Color(0, 0, 0, 0.3), 2.0)
		if i < Game.state["badges"].size():
			Art.text(self, Vector2(sx + 35, 66), str(Cards.info(Game.state["badges"][i]).get("name", "?")).substr(0, 11), 6, Art.OUTLINE, 1, 0)
		else:
			Art.text(self, Vector2(sx + 35, 66), "EMPTY", 7, Color("8aa890"), 1, 0)
	for i in Cards.LIST.size():
		var cx: float = 24.0 + (i % 7) * 52.0
		var cy: float = 84.0 + (i / 7) * 70.0
		var cd: Dictionary = Cards.LIST[i]
		var have: bool = Cards.owned(cd["id"])
		var worn: bool = Game.state["badges"].has(cd["id"])
		var r := Rect2(cx, cy, 44, 60)
		if i == sel:
			draw_rect(r.grow(4), Art.GOLD, false, 2.5)
		Ink.panel(self, _quad(r, 1.5), Color("f6efdc") if have else Color("2a4a34"), 2.0)
		if have:
			draw_rect(Rect2(cx + 5, cy + 5, 34, 7), Color("e0302a"))
			for k in 4:
				draw_rect(Rect2(cx + 5, cy + 18 + k * 7, 34, 1), Color(0, 0, 0, 0.35))
			Art.text(self, Vector2(cx + 22, cy + 54), str(cd["name"]).split(" ")[0].replace("'", "").substr(0, 7), 6, Color("5a4a60"), 1, 0)
			if worn:
				Ink.star(self, Vector2(cx + 36, cy + 14), 9.0, Art.GOLD, 1.5)
		else:
			Art.text(self, Vector2(cx + 22, cy + 38), "?", 20, Color("5a8a68"), 1, 0)
	var cd2: Dictionary = Cards.LIST[sel]
	var have2: bool = Cards.owned(cd2["id"])
	var dr := Rect2(394, 84, 228, 218)
	Ink.panel(self, _quad(dr, 3.0), Color("f6efdc"), 3.0, 2.0, Color.WHITE)
	var x0 := dr.position.x + 10.0
	if have2:
		var hh := Art.paragraph(self, Vector2(x0, 104), str(cd2["name"]), 208.0, 10, Art.OUTLINE, 12.0)
		Art.paragraph(self, Vector2(x0, 104 + hh + 2), str(cd2["power"]), 208.0, 8, Color("c8102a"), 10.0)
		var h2 := Art.paragraph(self, Vector2(x0, 150), str(cd2["story"]), 208.0, 7, Color("5a4a60"), 9.0)
		Ink.letter(self, Vector2(x0, 150 + h2 + 14), "WHEN WORN:", 11, Color("1a6a3a"), {"skew": 0.12})
		Art.paragraph(self, Vector2(x0, 150 + h2 + 26), Cards.effect_text(cd2["id"]), 208.0, 8, Color("1a6a3a"), 10.0)
		Art.text(self, Vector2(x0, dr.end.y - 8), "[J] UNEQUIP" if Game.state["badges"].has(cd2["id"]) else "[J] EQUIP", 9, Color("c8102a"), 0, 0)
	else:
		Ink.letter(self, Vector2(x0, 110), "NOT FOUND", 18, Color("8a7a9a"), {"skew": 0.12})
		Art.paragraph(self, Vector2(x0, 130), "Lockers, back rooms, suspicious pedestals, and homework rewards. Smash things. Be thorough.", 208.0, 8, Color("5a4a60"), 10.0)
	Art.text(self, Vector2(24, 308), "OWNED: %d / 21" % Game.state["cards"].size(), 7, Art.CREAM, 0, 1)


# ---------------------------------------------------------------- CHEMISTRY
func _draw_chem(bd: Rect2) -> void:
	Ink.letter(self, Vector2(24, 66), "CHEMISTRY", 15, Art.GOLD, {"skew": 0.15, "outline": 2})
	var ox := 74.0
	var oy := 100.0
	var cw := 46.0
	var ch := 27.0
	for i in 7:
		var id: String = Game.CHARS[i]
		Art.text(self, Vector2(ox + i * cw + cw / 2.0, oy - 8), str(Game.NAMES.get(id, id)).substr(0, 5), 7, Game.COLORS.get(id, Color.WHITE), 1, 1)
		Art.text(self, Vector2(ox - 6, oy + i * ch + ch / 2.0 + 3), str(Game.NAMES.get(id, id)).substr(0, 5), 7, Game.COLORS.get(id, Color.WHITE), 2, 1)
	for r in 7:
		for c in 7:
			var a: String = Game.CHARS[r]
			var b: String = Game.CHARS[c]
			var rect := Rect2(ox + c * cw + 2, oy + r * ch + 2, cw - 4, ch - 4)
			if r == c:
				draw_rect(rect, Color(0, 0, 0, 0.25))
				continue
			var ok: bool = Game.state["roster"].has(a) and Game.state["roster"].has(b)
			var rank := Game.chem(a, b)
			var sel: bool = chem_c == Vector2i(c, r)
			draw_rect(rect, Color("f6efdc") if ok else Color(0, 0, 0, 0.2))
			draw_rect(rect, Art.GOLD if sel else Art.OUTLINE, false, 2.5 if sel else 1.0)
			if ok:
				for k in 3:
					Ink.star(self, Vector2(rect.position.x + 10 + k * 13, rect.position.y + 10), 5.0, Color("e0302a") if k < rank else Color("c8c0b0"), 1.0)
	var a2: String = Game.CHARS[chem_c.y]
	var b2: String = Game.CHARS[chem_c.x]
	if a2 != b2:
		var rk := Game.chem(a2, b2)
		var txt := "%s + %s: RANK %d/3.  " % [Game.NAMES.get(a2, a2), Game.NAMES.get(b2, b2), rk]
		txt += ["NEW PAIR. THEY HAVE NOT TALKED YET.", "ACQUAINTED. THEY NOW SHARE LUNCH.", "FRIENDS. DUO SUPER UNLOCKED.", "BEST FRIENDS. PERSONAL THEME UNLOCKED."][rk]
		Art.paragraph(self, Vector2(24, 300), txt, 420.0, 8, Art.CREAM, 10.0)
	var av: Array = Chem.available()
	Art.text(self, Vector2(632, 300), "%d TALK%s WAITING AT THE CANTEEN" % [av.size(), "" if av.size() == 1 else "S"], 8, Art.GOLD, 2, 1)
	Art.text(self, Vector2(632, 312), "(RANKS GO UP WHEN YOU WATCH CHATS, AND FROM HOMEWORK)", 6, Art.CREAM, 2, 1)
	var pr := Rect2(414, 76, 206, 200)
	Ink.panel(self, _quad(pr, 2.0), Color("f6efdc"), 3.0, 2.0, Color.WHITE)
	Ink.letter(self, Vector2(424, 98), "NEXT CHATS", 14, Art.OUTLINE, {"skew": 0.12})
	var yy := 116.0
	for i in mini(av.size(), 8):
		yy += Art.paragraph(self, Vector2(424, yy), "- " + str(av[i]["title"]), 190.0, 7, Color("3a2a4a"), 9.0) + 4.0
	if av.is_empty():
		Art.paragraph(self, Vector2(424, yy), "NOTHING NEW. THEY ARE SPEAKING TO EACH OTHER ONLY IN SILENCE.", 190.0, 8, Color("5a4a60"), 10.0)


# ---------------------------------------------------------------- MAP
func _draw_map(bd: Rect2) -> void:
	Ink.letter(self, Vector2(24, 66), "SCHOOL MAP", 15, Art.GOLD, {"skew": 0.15, "outline": 2})
	var here: String = str(_back().get("resume", {}).get("room", Game.state.get("world", {}).get("room", "gate")))
	var qr_rooms: Dictionary = Quests.active_rooms()
	for r in Layout.MAP_POS:
		var vis: bool = Game.state["visited"].has(r) or Game.cli.has("allrooms")
		var p: Vector2 = Layout.MAP_POS[r] * Vector2(0.95, 0.8) + Vector2(8, 52)
		var rect := Rect2(p.x - 26, p.y - 11, 52, 22)
		Ink.panel(self, _quad(rect, 1.0), Color("d9a53a") if vis else Color("3a4a3e"), 1.8)
		if vis:
			var words: PackedStringArray = str(Rooms.get_room(r).get("name", r)).split(" (")[0].replace("& BADMINTON NETS", "").split(" ")
			var half: int = maxi(1, (words.size() + 1) / 2)
			Art.text(self, p + Vector2(0, -1), " ".join(words.slice(0, half)), 6, Art.OUTLINE, 1, 0)
			Art.text(self, p + Vector2(0, 7), " ".join(words.slice(half)), 6, Art.OUTLINE, 1, 0)
		else:
			Art.text(self, p + Vector2(0, 5), "?", 12, Color("6a8a74"), 1, 0)
		if r == here:
			Ink.dot(self, p + Vector2(-20, 10), 4.0 + sin(t * 6.0), Art.RED)
		if qr_rooms.has(r):
			Ink.letter(self, p + Vector2(22, -6), "!", 15, Color("7ae0ff"), {"outline": 2, "align": 1})
	Art.text(self, Vector2(320, 312), "J: OPEN THE FULL MAP (FAST TRAVEL)    ! = HOMEWORK TO DO    RED DOT = YOU", 8, Art.CREAM, 1, 2)
