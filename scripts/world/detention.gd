extends Node2D
## Lose screen. params.retry = the failed arena params. RETRY / TRAINING DUMMY / COMBO PRACTICE / CHANGE DUO / QUIT.

const Art = preload("res://scripts/art/art.gd")
const Ink = preload("res://scripts/art/ink.gd")
const Paint = preload("res://scripts/world/paint.gd")
const UI = preload("res://scripts/world/ui.gd")

const MAIN := ["RETRY", "TRAINING DUMMY", "COMBO PRACTICE", "CHANGE DUO", "QUIT TO TITLE"]
const TIPS := {
	"hero": ["Light x3 into heavy: every landed hit lights the counter.", "RULER REACH pokes from mid range and marks the target.", "Do NOT get hit clean. Any clean hit resets FULL MARKS to 0.", "Tag out when the counter is high: swapping doesn't reset it."],
	"rage": ["Taunt (P) to bait insults. Insults are ammo.", "Palm blasts cost charges: fast jabs first, blast to finish.", "FATHER'S DAY is invincible on startup: use it as a get-off-me.", "Stored charges persist between fights. Hoard them for the super."],
	"sports": ["Chain dashes: dash, hit, dash again. Never stand still.", "AFTERIMAGE draws attacks: go around while they hit the decoy.", "Empty glucose = cramps. Refill at coolers or the canteen.", "Assist is a dash-through knockdown: call it to start combos."],
	"tech": ["SCOUT DRONE first. Marked targets take +10% duo damage.", "Zone with junk specials, retreat on tag-out.", "HOLO PRINCIPAL freezes enemies mid-assembly pose: free combo.", "CCTV STACK reveals gaze positions. Use it vs the invigilator."],
	"tycoon": ["Heavies have belly-bounce armor: walk into hits with them.", "Feed your partner: 10s of regen + damage.", "BRIBE a low-HP enemy with food: they stop and eat.", "DABBA SWING into a wall = splat. Fight near edges."],
	"pen": ["Drop pens, then control them: the field is your army.", "PEN RISE is shield + chip. Pop it when rushed.", "FIGHT-PEN DASH eats a pen: keep a reserve.", "Stationery Exam needs distance. Make some."],
	"duster": ["Heavy 2-hit swings have long reach but slow recovery: space them.", "SMUDGE slides low and erases buffs: use it on buffed bosses.", "CHALK EDGE is a 3-way projectile: mix angles.", "Listen to the Spirit. It is annoyingly right."],
}
const LOSS := ["PEHLI FURSAT MEIN NIKLO.", "NIKLO. PEHLI FURSAT MEIN.", "KICKED OUT. PEHLI FURSAT MEIN.", "PEHLI FURSAT MEIN NIKLO. (THE EXIT IS THAT WAY.)"]

var params := {}
var t := 0.0
var page := "main"
var cur := 0
var tip_char := 0
var picks: Array = []
var line := ""
var beat_len := 4.4   ## STORY_V3 6.6: your own name fades on the board, Adi rewrites it in chalk. "Not yet." Then the menu.


func can_pause() -> bool:
	return false


func _ready() -> void:
	Game.event.emit("music", {"id": "sad"})
	line = LOSS[randi() % LOSS.size()]
	picks = Game.state.get("party", ["hero", "rage"]).duplicate()
	page = "beat" if not (Game.cli.has("autoretry") or Game.cli.has("e2e")) else "main"
	if Game.cli.has("autoretry"):  # debug (--enctest=lose --autoretry): prove detention -> RETRY re-launches the arena once
		print("DETENTION OK retry_params=", not params.get("retry", {}).is_empty())
		if Game.state["flags"].has("autoretry_done"):
			get_tree().quit()
		else:
			Game.state["flags"]["autoretry_done"] = true
			cur = 0
			call_deferred("_main_pick")


func _process(d: float) -> void:
	t += d
	if page == "beat" and t > beat_len:
		page = "main"
	queue_redraw()


func _roster() -> Array:
	return Game.state.get("roster", ["hero", "rage", "sports"])


func _input(e: InputEvent) -> void:
	match page:
		"beat":
			if UI.confirm(e) and t > 1.5:
				page = "main"
		"main":
			cur = UI.nav(e, cur, MAIN.size())
			if UI.confirm(e):
				_main_pick()
		"tips":
			var chars: Array = _roster()
			if e.is_action_pressed("right"):
				tip_char = (tip_char + 1) % chars.size()
				Sfx.play("select")
			elif e.is_action_pressed("left"):
				tip_char = (tip_char - 1 + chars.size()) % chars.size()
				Sfx.play("select")
			elif UI.cancel(e) or UI.confirm(e):
				page = "main"
		"duo":
			var r: Array = _roster()
			cur = UI.nav(e, cur, r.size() + 1)
			if UI.cancel(e):
				page = "main"
				cur = 3
			elif UI.confirm(e):
				if cur >= r.size():
					if picks.size() == 2:
						Game.state["party"] = picks.duplicate()
						page = "main"
						cur = 0
					else:
						Sfx.play("block")
				else:
					var id: String = r[cur]
					if picks.has(id):
						picks.erase(id)
					elif picks.size() < 2:
						picks.append(id)
					else:
						picks[1] = id


func _main_pick() -> void:
	match cur:
		0:
			var rt: Dictionary = params.get("retry", {})
			if rt.is_empty():
				Game.goto(Game.MAP if ResourceLoader.exists(Game.MAP) else Game.TITLE, {})
			else:
				Game.goto(Game.ARENA, rt)
		1:
			var back := params
			var cfg: Dictionary = load("res://scripts/world/mob_fights.gd").FIGHTS["training"].duplicate(true)
			cfg["team1"] = ["dummy", "dummy"]
			cfg["ai_level"] = 0.0
			Game.goto(Game.ARENA, {"config": cfg, "on_done": func(_won): Game.goto(Game.DETENTION, back)})
		2:
			page = "tips"
			tip_char = 0
		3:
			page = "duo"
			cur = 0
			picks = Game.state.get("party", ["hero", "rage"]).duplicate()
		4:
			Game.goto(Game.TITLE if ResourceLoader.exists(Game.TITLE) else Game.ARENA)


func _draw_beat() -> void:
	draw_rect(Rect2(0, 0, 640, 360), Color(0.04, 0.03, 0.08))
	var bg := Paint.panel_tex("classroom_b")
	if bg != null:
		draw_texture_rect_region(bg, Rect2(-100, -8, 840, 368), Rect2(0, 0, bg.get_size().x, bg.get_size().y))
	draw_rect(Rect2(0, 0, 640, 360), Color(0.02, 0.02, 0.07, 0.82))
	var b := Rect2(110, 70, 420, 190)
	Ink.panel(self, PackedVector2Array([b.position, Vector2(b.end.x, b.position.y + 2), b.end, Vector2(b.position.x + 2, b.end.y)]), Color("2f5d3a"), 4.0)
	Ink.halftone_fast(self, Rect2(b.position.x + 4, b.end.y - 50, b.size.x - 8, 46), Color("3a7048"), 0.5)
	var nm := "ADI"
	var chalk := Color("f2e6c4")
	var fade := clampf(1.0 - t / 1.0, 0.0, 1.0)  # the old name fading away
	if fade > 0.0:
		for i in nm.length():
			var jx := sin(t * 40.0 + i) * (1.0 - fade) * 3.0
			Ink.letter(self, Vector2(320 - 60 + i * 46 + jx, 190 + (1.0 - fade) * 10.0), nm[i], 64, Color(chalk, fade), {"kind": "body", "skew": 0.15})
	var w0 := 1.2
	var k := clampf((t - w0) / 1.6, 0.0, 1.0)  # Adi's hand rewrites it
	if t > w0:
		var n := int(ceil(k * nm.length()))
		for i in n:
			Ink.letter(self, Vector2(320 - 60 + i * 46, 190), nm[i], 64, chalk, {"kind": "body", "skew": 0.15})
		if k < 1.0:
			var hx := 320.0 - 60.0 + k * nm.length() * 46.0 + 10.0
			Ink.dot(self, Vector2(hx, 170 + sin(t * 18.0) * 5.0), 11.0, Ink.INK)
			Ink.dot(self, Vector2(hx, 170 + sin(t * 18.0) * 5.0), 9.0, Art.GOLD)
			draw_rect(Rect2(hx - 14, 164, 10, 4), Color.WHITE)
	if t > 3.0:
		var a := clampf((t - 3.0) / 0.5, 0.0, 1.0)
		Ink.letter(self, Vector2(320, 236), "Not yet.", 22, Color(chalk, a), {"kind": "body", "align": 1, "skew": 0.15})
	Ink.letter(self, Vector2(632, 354), "PRESENT %d" % Game.story_count(), 10, Color(1, 1, 1, 0.5), {"kind": "label", "align": 2})


func _draw() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if page == "beat":
		_draw_beat()
		return
	var bg := Paint.panel_tex("classroom_b")
	draw_rect(Rect2(0, 0, 640, 360), Color(0.05, 0.03, 0.1))
	if bg != null:
		draw_texture_rect_region(bg, Rect2(-100, -8, 840, 368), Rect2(0, 0, bg.get_size().x, bg.get_size().y))
	draw_rect(Rect2(0, 0, 640, 360), Color(0.03, 0.02, 0.1, 0.78))
	Ink.halftone_fast(self, Rect2(0, 0, 640, 360), Color(0.05, 0.0, 0.1, 0.6), 0.45)
	# lone kid at a desk, head down (the leader of the failed party)
	var lid: String = str(Game.state.get("party", ["hero"])[0])
	Paint.char(self, "det:" + lid, lid, Vector2(540, 322), -1, "crouch", t, 0.95)
	Paint.prop(self, "desk", 505, 328, 66, {"w": 92})
	Ink.stamp(self, Vector2(320, 48), "DETENTION", clampf(t * 2.0, 0.0, 1.0), Art.RED, 34)
	Ink.letter(self, Vector2(320, 76), line, 13, Art.GOLD, {"kind": "label", "align": 1, "outline": 2.5})
	Ink.letter(self, Vector2(320, 90), "WRITE 100 TIMES: 'I WILL NOT LOSE.' (YOU WILL.)", 8, Art.CREAM, {"kind": "body", "align": 1, "outline": 2.0})
	match page:
		"main":
			var p := Rect2(40, 100, 250, 190)
			UI.panel(self, p, "DETENTION ROOM")
			UI.list(self, Vector2(60, 142), MAIN, cur, 10, 14, 220.0)
			var hints := ["TRY AGAIN. THE SAME FIGHT. THE SAME REGRET.", "THEY STAND THERE. THEY CANNOT HURT YOU. THEY CANNOT LOVE YOU.", "TIPS FOR EACH OF THE SEVEN.", "PICK A DIFFERENT PAIR FROM YOUR ROSTER.", "GIVE UP. SIT. THINK ABOUT WHAT YOU DID."]
			Art.paragraph(self, Vector2(48, 270), hints[cur], 235.0, 7, Art.CREAM, 10.0)
		"tips":
			var chars: Array = _roster()
			var id: String = chars[tip_char]
			UI.panel(self, Rect2(40, 100, 420, 214), "COMBO PRACTICE: %s (%s)" % [Game.NAMES.get(id, id), Game.TITLES.get(id, "")])
			Paint.char(self, "det:tip:" + id, id, Vector2(96, 262), 1, "punch" if int(t * 1.5) % 2 == 0 else "idle", t, 0.8)
			var y := 126.0
			for tip in TIPS.get(id, ["No tips. Hit things."]):
				y += Art.paragraph(self, Vector2(150, y), "- " + tip, 300.0, 8, Color.WHITE, 11.0) + 6.0
			Art.text(self, Vector2(250, 300), "< LEFT / RIGHT: CHARACTER      J / K: BACK >", 7, Art.CREAM, 1, 1)
		"duo":
			var r: Array = _roster()
			UI.panel(self, Rect2(40, 100, 300, 214), "CHANGE DUO (PICK 2)")
			var rows: Array = []
			for id in r:
				rows.append("[%s] %s  %s" % ["X" if picks.has(id) else " ", Game.NAMES.get(id, id), Game.TITLES.get(id, "")])
			rows.append("DONE" if picks.size() == 2 else "DONE (PICK 2)")
			UI.list(self, Vector2(60, 140), rows, cur, 8, 9, 270.0)
