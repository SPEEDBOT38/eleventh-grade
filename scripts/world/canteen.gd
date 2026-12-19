extends Node2D
## Canteen interlude: heal, samosa vendor, Tycoon's shop (coins/junk), chemistry talk-scenes.
## params: {"on_done": Callable?, "type":"canteen"}. Exit -> on_done, else step_done (story), else map.

const Art = preload("res://scripts/art/art.gd")
const Ink = preload("res://scripts/art/ink.gd")
const Paint = preload("res://scripts/world/paint.gd")
const Hud = preload("res://scripts/world/hud.gd")
const UI = preload("res://scripts/world/ui.gd")
const CHEM := "res://scripts/story/chemistry.gd"

const MAIN := ["EAT A FREE LUNCH (HEAL)", "SAMOSA VENDOR", "GOLU'S SHOP", "CHEMISTRY CHATS", "LEAVE THE CANTEEN"]
const SHOP := [
	{"name": "BELL MUTE", "price": 40, "up": "bell_mute", "desc": "PAY TO NOT HEAR THE BELL. THE BELL IS FREE. THE SILENCE IS NOT."},
	{"name": "STEEL RULER", "price": 30, "up": "steel_ruler", "desc": "A RULER. STEEL. 30 CM OF PURE MARKETING. (ADI'S WEAPON ARC.)"},
	{"name": "STAMP: ABSENT", "price": 15, "up": "stamp_absent", "desc": "COSMETIC. KO STAMP READS 'ABSENT' IN A CLASSIER FONT."},
	{"name": "STAMP: FULL MARKS", "price": 25, "up": "stamp_fullmarks", "desc": "COSMETIC. ALL YOUR KOs ARE NOW A+ (FOR YOU)."},
	{"name": "STAMP: PTM SUMMONED", "price": 20, "up": "stamp_ptm", "desc": "COSMETIC. ENEMIES GET THE STAMP. THEY ARE NOT HAPPY."},
	{"name": "SAMOSA", "price": 3, "item": "samosa", "desc": "HEALS A BIT. THE FIRST ONE IS NEVER ENOUGH. EATEN BEFORE A FIGHT: +10% HP."},
	{"name": "PARATHA (MOM'S DOUBLE PACK)", "price": 5, "item": "paratha", "desc": "HEALS MORE. HIS MOM PACKED TWO. BY ACCIDENT. THE ACCIDENT IS ONGOING. EATEN BEFORE A FIGHT: +10% HP."},
	{"name": "MANGO JUICE", "price": 4, "item": "juice", "desc": "REGEN FOR 10 SECONDS. ALSO: JUICE. EATEN BEFORE A FIGHT: +10% HP."},
	{"name": "SELL 5 JUNK -> 2 COINS", "price": 0, "sell": true, "desc": "TECH'S TREASURE, GOLU'S TRASH. HE PAYS FAIR. IT'S ALWAYS FAIR. (IT'S 2 COINS.)"},
	{"name": "BACK", "price": 0, "back": true, "desc": ""},
]
const QUIPS := ["Samosa kha le. Pehle kha le, phir ladna.", "Everything on the menu is 10 rupees. Even the 20 rupee things.", "Credit? Sure. Come back when you're dead.", "My mom packed me double again. She believes in me.", "Fight on a full stomach. Nobody ever fought well on a thin lunch."]

var params := {}
var t := 0.0
var page := "main"
var cur := 0
var msg := ""
var msg_t := 0.0
var chem: Array = []


func can_pause() -> bool:
	return true


func _ready() -> void:
	Game.event.emit("music", {"id": "canteen"})
	if ResourceLoader.exists(CHEM):
		var scr = load(CHEM)
		if scr and scr.has_method("available"):
			chem = scr.available()


func _process(d: float) -> void:
	t += d
	msg_t = maxf(0.0, msg_t - d)
	queue_redraw()


func _say(s: String) -> void:
	msg = s
	msg_t = 3.0


func _input(e: InputEvent) -> void:
	var n := _count()
	cur = UI.nav(e, cur, n)
	if UI.cancel(e):
		if page == "main":
			_leave()
		else:
			page = "main"
			cur = 0
		return
	if not UI.confirm(e):
		return
	match page:
		"main": _main_pick()
		"shop": _shop_pick()
		"samosa": _samosa_pick()
		"chem": _chem_pick()


func _count() -> int:
	match page:
		"shop": return SHOP.size()
		"samosa": return 3
		"chem": return chem.size() + 1
	return MAIN.size()


func _main_pick() -> void:
	match cur:
		0:
			Game.state["max_hp_penalty"] = Game.state.get("max_hp_penalty", 0.0)
			Sfx.play("coin")
			_say("HEALED. (GOLU: 'IT'S JUST DAL-CHAWAL.' IT WORKED ANYWAY.)")
		1:
			page = "samosa"
			cur = 0
		2:
			page = "shop"
			cur = 0
		3:
			page = "chem"
			cur = 0
		4:
			_leave()


func _samosa_pick() -> void:
	match cur:
		0:
			if int(Game.state["coins"]) >= 3:
				Game.state["coins"] -= 3
				Game.state["items"].append("samosa")
				_say("1 SAMOSA. HOT. 10 RUPEES. (THE PRICE HAS BEEN 10 SINCE 1947.)")
			else:
				Sfx.play("block")
				_say("NOT ENOUGH COINS. TRY BEING MORE RICH.")
		1:
			if Game.flag("samosa_deal"):
				_say("DEAL ALREADY ACTIVE. FREE EXTRA SAMOSA WITH EVERY WIN.")
			elif int(Game.state["coins"]) >= 20:
				Game.state["coins"] -= 20
				Game.state["flags"]["samosa_deal"] = true
				Sfx.play("coin")
				_say("DEAL! A FREE EXTRA SAMOSA WITH EVERY FIGHT WIN. (THE EXTRA IS THE MARGIN.)")
			else:
				Sfx.play("block")
				_say("THE DEAL COSTS 20 COINS. THE DEAL IS A GOOD DEAL.")
		2:
			page = "main"
			cur = 1


func _shop_pick() -> void:
	var it: Dictionary = SHOP[cur]
	if it.get("back", false):
		page = "main"
		cur = 2
		return
	if it.get("sell", false):
		if int(Game.state["junk"]) >= 5:
			Game.state["junk"] -= 5
			Game.state["coins"] += 2
			Sfx.play("coin")
			_say("SOLD. 5 JUNK GONE. NEEL WILL NOTICE.")
		else:
			Sfx.play("block")
			_say("YOU HAVE LESS THAN 5 JUNK. SMASH MORE LOCKERS.")
		return
	if it.has("up") and Game.state["upgrades"].has(it["up"]):
		_say("ALREADY BOUGHT. (YOU CAN'T RETURN IT. NO RETURNS. EVER.)")
		return
	if int(Game.state["coins"]) < int(it["price"]):
		Sfx.play("block")
		_say("NOT ENOUGH COINS. THE SAMOSAS CAN SMELL IT.")
		return
	Game.state["coins"] -= int(it["price"])
	if it.has("up"):
		Game.state["upgrades"].append(it["up"])
	else:
		Game.state["items"].append(it["item"])
	Sfx.play("coin")
	_say("BOUGHT %s. THANK YOU. COME AGAIN. DON'T." % it["name"])


func _chem_pick() -> void:
	if cur >= chem.size():
		page = "main"
		cur = 3
		return
	var sc: Dictionary = chem[cur]
	var back := params
	Game.goto(Game.CUTSCENE, {"id": sc["id"], "on_done": func(): Game.goto(Game.CANTEEN, back)})


func _leave() -> void:
	if params.has("on_done") and params["on_done"] is Callable:
		params["on_done"].call()
	elif Game.mode == "story":
		Game.step_done()
	else:
		Game.goto(Game.MAP, {})


# ================================================================ drawing
const ICON_OF := {"BELL MUTE": "bell_post", "STEEL RULER": "steel_ruler", "STAMP": "seal", "SAMOSA": "samosa", "PARATHA": "paratha", "MANGO": "juice", "SELL": "junk", "BACK": "door_closed"}


func _icon_for(name: String) -> String:
	for k in ICON_OF:
		if name.begins_with(k):
			return ICON_OF[k]
	return "coin"


func _draw() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var bg := Paint.panel_tex("canteen_a")
	draw_rect(Rect2(0, 0, 640, 360), Color("3a2236"))
	if bg != null:
		draw_texture_rect_region(bg, Rect2(-120, -6, 840, 366), Rect2(0, 0, bg.get_size().x, bg.get_size().y))
	draw_rect(Rect2(0, 0, 640, 360), Color(0.05, 0.02, 0.08, 0.38))
	# Golu behind the counter
	Paint.char(self, "cn:golu", Paint.npc_look("GOLU", "shop"), Vector2(170, 318), 1, "talk" if msg_t > 0.0 else "idle", t, 1.2)
	Ink.letter(self, Vector2(170, 126), "GOLU'S COUNTER", 12, Art.GOLD, {"kind": "label", "align": 1, "outline": 2.5})
	var q: String = QUIPS[int(t / 5.0) % QUIPS.size()] if msg_t <= 0.0 else msg
	var lines: Array = Hud.wrapt(q, 250.0, 10.0)
	var bub := Rect2(16, 18, 280, 18.0 + lines.size() * 13.0)
	Ink.balloon(self, bub, Vector2(165, 170), Color("fffdf4"), "speech", 1.8)
	for i in lines.size():
		Ink.letter(self, Vector2(bub.position.x + 14, bub.position.y + 17 + i * 13.0), lines[i], 10, Art.OUTLINE if msg_t <= 0.0 else Color("a0280a"), {"kind": "body"})
	var p := Rect2(330, 18, 296, 326)
	UI.panel(self, p, ["CANTEEN", "SAMOSA VENDOR", "GOLU'S SHOP", "CHEMISTRY CHATS"][["main", "samosa", "shop", "chem"].find(page)])
	Paint.icon(self, "coin", Vector2(500, 40), 16.0, {"shadow": false})
	Ink.letter(self, Vector2(510, 45), "%d" % int(Game.state["coins"]), 12, Art.GOLD, {"kind": "label", "outline": 2})
	Paint.icon(self, "junk", Vector2(556, 40), 16.0, {"shadow": false})
	Ink.letter(self, Vector2(566, 45), "%d" % int(Game.state["junk"]), 12, Color("9ad0ff"), {"kind": "label", "outline": 2})
	match page:
		"main":
			UI.list(self, Vector2(346, 76), MAIN, cur, 9, 10, 270.0, ["thali", "samosa", "coin", "report_card", "door_closed"])
			Art.text(self, Vector2(346, 212), "FREE EXTRA SAMOSA: %s" % ("ACTIVE" if Game.flag("samosa_deal") else "NOT BOUGHT"), 7, Art.CREAM, 0, 1)
			var inv: Dictionary = {}
			for it in Game.state["items"]:
				inv[it] = int(inv.get(it, 0)) + 1
			var s := "BAG: "
			for k in inv:
				s += "%s x%d  " % [str(k).to_upper(), inv[k]]
			Art.paragraph(self, Vector2(346, 230), s if inv.size() > 0 else "BAG: EMPTY (LIKE YOUR WALLET)", 270.0, 7, Art.CREAM, 10.0)
		"samosa":
			UI.list(self, Vector2(346, 76), ["BUY 1 SAMOSA - 3 COINS", "THE DEAL - 20 COINS (FREE SAMOSA PER WIN)", "BACK"], cur, 8, 12, 276.0, ["samosa", "thali", "door_closed"])
			Art.paragraph(self, Vector2(346, 180), "VENDOR: 'FREE EXTRA WITH EVERY FIGHT WIN.' (YOU PAY FOR THE FREE.)", 270.0, 8, Art.CREAM, 11.0)
		"shop":
			var rows: Array = []
			var ics: Array = []
			for it in SHOP:
				var own: String = " [OWNED]" if it.has("up") and Game.state["upgrades"].has(it["up"]) else ""
				rows.append(it["name"] + (("  %d" % it["price"]) if it["price"] > 0 else "") + own)
				ics.append(_icon_for(str(it["name"])))
			UI.list(self, Vector2(346, 70), rows, cur, 7, 4, 276.0, ics)
			Art.paragraph(self, Vector2(346, 292), SHOP[cur]["desc"], 270.0, 8, Art.CREAM, 11.0)
		"chem":
			var rows2: Array = []
			for sc in chem:
				rows2.append("%s + %s  [RANK %d]  %s" % [Game.NAMES.get(sc["a"], sc["a"]), Game.NAMES.get(sc["b"], sc["b"]), int(sc["rank"]), sc["title"]])
			rows2.append("BACK")
			if chem.is_empty():
				Art.paragraph(self, Vector2(346, 80), "NO CHATS UNLOCKED YET. SIT. EAT. LISTEN. SOMEONE WILL SAY SOMETHING TRUE EVENTUALLY.", 270.0, 8, Art.CREAM, 11.0)
				UI.list(self, Vector2(346, 150), ["BACK"], 0, 9, 8, 276.0)
			else:
				UI.list(self, Vector2(346, 70), rows2, cur, 7, 9, 276.0)
	Ink.letter(self, Vector2(478, 338), "UP/DOWN  J: OK  K: BACK", 8, Art.CREAM, {"kind": "label", "align": 1, "outline": 2.0})
