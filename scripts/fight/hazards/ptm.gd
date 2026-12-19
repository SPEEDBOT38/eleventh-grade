extends Node2D
## Act 4 PTM layer (cfg.hazards = ["ptm"], cfg.spectators = parents). A crowd of illustrated parents boos / cheers behind the
## fighters. Parents shame you (max HP down until the next win), Mumma calls (heal, then a LECTURE freezes YOUR team 2 s under a
## giant balloon), Golu's mom cheers (buff) and Kabir (rage) gets +1 insult per parental taunt.

const Art = preload("res://scripts/art/art.gd")
const Ink = preload("res://scripts/art/ink.gd")
const Sprites = preload("res://scripts/art/sprites.gd")

const TAUNTS := ["Is this what we pay fees for?", "At my age I topped the district!", "Hai Ram, such language.", "Beta, sit straight!",
	"Why do the neighbours' kids never lose?", "We did not sacrifice for THIS.", "Look at the marks on that card!", "Chai is getting cold."]
const LECTURE := ["BETA, SIT STRAIGHT!", "TOPPERS DON'T FIGHT!", "IN MY TIME, WE WALKED 5 KM...", "98 PERCENT. NINETY-EIGHT!", "WHAT WILL SHARMAJI SAY?"]
const FEM := ["parent_a2", "parent_a4", "parent_a7", "parent_b4", "parent_b6", "parent_b8"]
const MALE := ["parent_a1", "parent_a3", "parent_a6", "parent_b1", "parent_b3", "parent_b5", "parent_b7"]
const OLD := ["parent_a5", "parent_b3", "parent_b5"]
const SHAME_STEP := 25.0
const SHAME_CAP := 300.0
const K := 0.125  ## sprite px -> world units
const ROW_Y := 276.0

var arena = null
var t := 0.0
var next_taunt := 6.0
var next_call := 16.0
var bubbles: Array = []  ## {"x","y","text","t","col"}
var call_t := 0.0  ## > 0 while the phone is ringing
var lec_t := 0.0  ## > 0 while the lecture balloon is up
var lec_wait := 0.0  ## delay between the answer and the lecture
var boo_t := 0.0
var cheer_t := 0.0
var cheer_i := -1
var crowd: Array = []
var over := Node2D.new()  ## world-space bubbles (above the fighters)
var scr := Node2D.new()  ## screen-space (HUD coordinates): shame ruler, phone banner, lecture balloon
var _inited := false
var _sig_c := []
var _sig_o = []
var _sig_s := []


func _ready() -> void:
	z_index = -6
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	over.z_index = 60
	over.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(over)
	over.draw.connect(_draw_over)
	var cl := CanvasLayer.new()
	cl.layer = 58
	add_child(cl)
	scr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	cl.add_child(scr)
	scr.draw.connect(_draw_screen)


func _team0_has(id: String) -> bool:
	for m in arena.teams[0].members:
		if m.id == id:
			return true
	return false


func _spec_x(i: int, n: int) -> float:
	return 40.0 + i * (560.0 / maxf(1.0, n - 1.0))


func _frame_for(s: Dictionary, i: int) -> String:
	var nm := String(s.get("name", "")).to_upper()
	if nm.contains("GOLU"):
		return "parent_a8"
	if nm.contains("MUMMA"):
		return "parent_b2"
	var pool: Array = MALE
	if nm.contains("MOM") or nm.contains("AUNTY") or nm.contains("MA'AM"):
		pool = FEM
	elif nm.contains("UNCLE") or nm.contains("OLD"):
		pool = OLD
	return pool[(i * 2 + 1) % pool.size()]


func _init_crowd() -> void:
	_inited = true
	var specs: Array = arena.spectators.duplicate(true)
	arena.spectators = []  # we draw the crowd ourselves (illustrated parents); stop the arena's stick-kid fallback
	var n := specs.size()
	for i in n:
		var s: Dictionary = specs[i]
		var nm := String(s.get("name", ""))
		crowd.append({"name": nm, "say": s.get("say", ""), "mood": s.get("mood", "angry"), "frame": _frame_for(s, i),
			"x": _spec_x(i, n), "i": i, "golu": nm.to_upper().contains("GOLU"), "say_t": 1.5 + i * 1.7})


func update(a, d: float) -> void:
	arena = a
	if not _inited:
		_init_crowd()
	if arena.phase != "fight":
		return
	t += d
	boo_t = maxf(0.0, boo_t - d)
	cheer_t = maxf(0.0, cheer_t - d)
	for b in bubbles:
		b["t"] -= d
	bubbles = bubbles.filter(func(b): return b["t"] > 0.0)
	for c in crowd:  # each parent mutters his own line now and then
		c["say_t"] -= d
		if c["say_t"] <= 0.0:
			c["say_t"] = randf_range(7.0, 11.0)
			if String(c["say"]) != "" and bubbles.size() < 3:
				bubbles.append({"x": c["x"], "y": 196.0, "text": String(c["say"]), "t": 2.0, "col": Color("fff8e8"), "who": c["i"]})
	next_taunt -= d
	next_call -= d
	if call_t > 0.0:
		call_t -= d
		if call_t <= 0.0:
			_mumma_answer()
	if lec_wait > 0.0:
		lec_wait -= d
		if lec_wait <= 0.0:
			_lecture()
	if lec_t > 0.0:
		lec_t -= d
	if next_taunt <= 0.0 and not crowd.is_empty():
		next_taunt = randf_range(8.0, 13.0)
		_parent_event()
	if next_call <= 0.0 and call_t <= 0.0 and lec_t <= 0.0 and lec_wait <= 0.0:
		next_call = randf_range(18.0, 26.0)
		call_t = 2.0
		Sfx.play("bell")
		arena.callout("MUMMA IS CALLING...", Color("ff7ab8"), 1.5)


func _parent_event() -> void:
	var i := randi() % crowd.size()
	var c: Dictionary = crowd[i]
	var x: float = c["x"]
	var cheerer: bool = c["mood"] == "cheer" or c["golu"]
	if cheerer and _team0_has("tycoon"):
		_cheer(i)
		return
	var line: String = TAUNTS[randi() % TAUNTS.size()] if not cheerer else "GOLU! BETA!"
	bubbles.append({"x": x, "y": 196.0, "text": line, "t": 2.6, "col": Color("ffe0e0") if not cheerer else Color("ffd0e8"), "who": i})
	if cheerer:
		return  # Golu's mom cheers even when Golu is not on the field; no shame
	boo_t = 1.3
	_shame()
	# Kabir (rage) is a god in Act 4: every parental taunt is one more insult charge.
	if _team0_has("rage"):
		Game.state["insults"] = mini(20, int(Game.state.get("insults", 0)) + 1)
		Game.event.emit("insult", {"target": "rage"})
		for m in arena.teams[0].active:
			if is_instance_valid(m) and m.id == "rage":
				arena.fx.text_tag(m.position + Vector2(0, -m.body.y - 30.0), "+1 INSULT", Color("ffd24a"))


func _shame() -> void:
	var pen: float = float(Game.state.get("max_hp_penalty", 0.0))
	if pen >= SHAME_CAP:
		return
	Game.state["max_hp_penalty"] = pen + SHAME_STEP
	for f in arena.teams[0].members:
		f.max_hp = maxf(100.0, f.max_hp - SHAME_STEP)
		f.hp = minf(f.hp, f.max_hp)
		f.disp_hp = minf(f.disp_hp, f.max_hp)
	for f in arena.teams[0].active:
		if is_instance_valid(f):
			arena.fx.text_tag(f.position + Vector2(0, -f.body.y - 14.0), "-%d MAX HP" % int(SHAME_STEP), Color("ff5050"))
	arena.fx.stamp(Vector2(150, 130), "SHAME", Color("e0302a"), 30)
	arena.callout("SHAME!  -%d MAX HP" % int(SHAME_STEP), Color("ff5050"), 1.0)
	arena.shake_screen(2.0)
	arena.red_edge = 0.0
	Sfx.play("hit1", -6.0)


func _cheer(i: int) -> void:
	var c: Dictionary = crowd[i]
	bubbles.append({"x": c["x"], "y": 196.0, "text": "GOLU! WIN, BETA!", "t": 2.6, "col": Color("ffd0e8"), "who": i})
	arena.callout("GOLU'S MOM CHEERS!", Color("ff7ab8"), 1.2)
	cheer_t = 2.5
	cheer_i = i
	for f in arena.teams[0].members:
		if f.hp > 0.0:
			f.add_buff("cheer", 6.0, {"dmg": 1.12, "regen": 10.0})
	Sfx.play("coin")


func _mumma_answer() -> void:
	for f in arena.teams[0].members:
		if f.hp > 0.0:
			f.heal(f.max_hp * 0.2)
	arena.callout("MUMMA: DID YOU EAT?  (+HEAL)", Color("ff7ab8"), 1.2)
	Sfx.play("confirm")
	for f in arena.teams[0].active:
		if is_instance_valid(f):
			arena.fx.text_tag(f.position + Vector2(0, -f.body.y - 14.0), "+20% HP", Color("60ff90"))
			arena.fx.ring(f.position + Vector2(0, -30.0), Color("ff7ab8"))
	bubbles.append({"x": 320.0, "y": 150.0, "text": "Did you eat? ...Now LISTEN.", "t": 1.6, "col": Color("ffd0e8"), "who": -1})
	lec_wait = 1.1


func _lecture() -> void:
	if arena == null or arena.phase != "fight":
		return
	lec_t = 2.0
	arena.callout("LECTURE!", Color("ff5050"), 1.2)
	arena.fx.stamp(Vector2(160, 120), "LECTURE", Art.RED, 30)
	for f in arena.teams[0].active:
		if is_instance_valid(f):
			f.freeze(2.0)
	Sfx.play("stamp")


## Redraw only what changed: the crowd 30 times a second while the fight runs, the bubbles / banners when their content changes.
func _process(_d: float) -> void:
	var sc := [arena != null, int(t * 30.0), boo_t > 0.0, cheer_t > 0.0, crowd.size()]
	if sc != _sig_c:
		_sig_c = sc
		queue_redraw()
	var so = null if cheer_t > 0.0 else bubbles.map(func(b): return [b["x"], b["text"], b["t"] <= 2.48])
	if so == null or so != _sig_o:
		_sig_o = so
		over.queue_redraw()
	var live: bool = call_t > 0.0 or lec_t > 0.0
	var ss := [arena != null, Game.state.get("max_hp_penalty", 0.0), live]
	if live or ss != _sig_s:
		_sig_s = ss
		scr.queue_redraw()


# ---------------------------------------------------------------- crowd (behind the fighters)
func _draw() -> void:
	if arena == null:
		return
	for c in crowd:
		var fr := Sprites.frame("npc", String(c["frame"]))
		if fr.is_empty():
			continue
		var i: int = c["i"]
		var x: float = c["x"]
		var cheer: bool = c["mood"] == "cheer" or c["golu"]
		var bounce := 0.0
		var rot := 0.0
		var sq := Vector2.ONE
		if cheer:
			bounce = absf(sin(t * 8.0 + i)) * (7.0 if cheer_i == i and cheer_t > 0.0 else 4.0)
			rot = sin(t * 8.0 + i) * 0.04
		else:
			rot = sin(t * 1.6 + i * 1.7) * 0.025
			if boo_t > 0.0:
				bounce = absf(sin(t * 12.0 + i)) * 3.0
				rot = sin(t * 18.0 + i) * 0.07 * minf(1.0, boo_t)
				sq = Vector2(1.04, 0.97)
		var f := 1.0 if x < 320.0 else -1.0
		var gp := Vector2(x, ROW_Y)
		Ink.oval(self, gp, 22.0, 4.0, Color(0.05, 0.03, 0.12, 0.28))
		draw_set_transform(gp + Vector2(0, -bounce), rot, Vector2(K * f * sq.x, K * sq.y))
		draw_texture_rect(fr["tex"], Rect2(-float(fr["ax"]), -float(fr["ay"]), float(fr["w"]), float(fr["h"])), false, Color(0.9, 0.86, 0.96))
		draw_set_transform(Vector2.ZERO)
		if cheer and cheer_i == i and cheer_t > 0.0:  # hearts for Golu
			for h in 3:
				var ph := fmod(t * 1.2 + h * 0.33, 1.0)
				var hp := gp + Vector2(sin(ph * 6.0 + h) * 14.0, -64.0 - ph * 40.0)
				Ink.star(self, hp, 5.0 * (1.0 - ph * 0.5), Color("ff7ab8"), 0.8, 5, ph * 3.0)
		if boo_t > 0.0 and not cheer:
			Ink.letter(self, gp + Vector2(0, -68.0 - 3.0 * sin(t * 20.0)), "BOOO!", 12.0, Color("ffb0b0"), {"outline": 2.0, "align": 1, "rot": sin(t * 14.0 + i) * 0.12})


# ---------------------------------------------------------------- overlay (balloons, banners, shame ruler)
func _bubble(b: Dictionary) -> void:
	var life: float = b["t"]
	var pop := clampf((2.6 - life) / 0.12, 0.0, 1.0) if life > 2.0 else 1.0
	if pop < 1.0:
		return
	Ink.speech(over, float(b["x"]), float(b["y"]) - 2.0, String(b["text"]), 1.0, 6.0, 634.0, float(b["x"]))


func _draw_over() -> void:
	if arena == null:
		return
	for b in bubbles:
		_bubble(b)
	# cheer sparkle on the lucky team
	if cheer_t > 0.0:
		for f in arena.teams[0].active:
			if is_instance_valid(f):
				for s in 4:
					var ph := fmod(t * 1.5 + s * 0.25, 1.0)
					Ink.star(over, f.position + Vector2(sin(s * 2.0 + t * 3.0) * 22.0, -20.0 - ph * 56.0), 3.0 + 2.0 * (1.0 - ph), Color("ffd0e8"), 0.6, 4, ph * 4.0)


func _draw_screen() -> void:
	if arena == null:
		return
	# shame ruler: one red notch per 25 max HP lost
	var pen: float = float(Game.state.get("max_hp_penalty", 0.0))
	if pen > 0.0:
		var steps := int(SHAME_CAP / SHAME_STEP)
		var n := int(pen / SHAME_STEP)
		var x0 := 12.0
		var y0 := 118.0
		Ink.letter(scr, Vector2(x0, y0 - 3.0), "SHAME  -%d MAX HP" % int(pen), 9.0, Color("ff5050"), {"outline": 2.0, "kind": "label"})
		for i in steps:
			var col := Color("e0302a") if i < n else Color(0.2, 0.16, 0.26, 0.7)
			var q := PackedVector2Array([Vector2(x0 + i * 7.0 + 2, y0), Vector2(x0 + i * 7.0 + 8, y0), Vector2(x0 + i * 7.0 + 6, y0 + 8), Vector2(x0 + i * 7.0, y0 + 8)])
			Ink.poly(scr, q, col, 1.0)
	# MUMMA IS CALLING banner
	if call_t > 0.0:
		var shake := Vector2(sin(t * 50.0) * 2.0, cos(t * 43.0) * 1.2)
		var r := Rect2(170.0, 40.0, 300.0, 66.0)
		Ink.panel(scr, PackedVector2Array([r.position + Vector2(8, 0) + shake, Vector2(r.end.x + 8, r.position.y) + shake, Vector2(r.end.x - 8, r.end.y) + shake, Vector2(r.position.x - 8, r.end.y) + shake]), Color("ffd8ea"), 3.0)
		var fr := Sprites.frame("npc", "parent_b2")
		if not fr.is_empty():
			scr.draw_texture_rect_region(fr["tex"], Rect2(r.position.x + 6 + shake.x, r.position.y + 4 + shake.y, 56, 58), Rect2(50, 10, 150, 160))
		Ink.letter(scr, Vector2(r.position.x + 176.0 + shake.x, r.position.y + 30.0 + shake.y), "MUMMA CALLING...", 20.0, Color("e0306a"), {"outline": 3.0, "align": 1, "skew": 0.15})
		Ink.letter(scr, Vector2(r.position.x + 176.0 + shake.x, r.position.y + 54.0 + shake.y), "RING RING!  ANSWER = HEAL (and a lecture)", 9.0, Ink.INK, {"kind": "body", "align": 1})
		for i in 3:  # ring waves off a wobbling phone
			var kk := fmod(t * 2.0 + i / 3.0, 1.0)
			Ink.ring(scr, Vector2(r.position.x + 34.0, r.position.y + 33.0), 18.0 + kk * 22.0, 2.0, Color(1, 0.3, 0.55, 1.0 - kk), 0.8)
	# LECTURE: giant balloon scr the frozen team
	if lec_t > 0.0:
		var k := clampf((2.0 - lec_t) / 0.18, 0.0, 1.0)
		var line: String = LECTURE[int(t * 1.7) % LECTURE.size()]
		var big := Rect2(60.0, 46.0, 520.0, 118.0)
		var ctr := big.get_center()
		var rr := Rect2(ctr - big.size * 0.5 * k, big.size * k)
		Ink.balloon(scr, rr, Vector2(200.0, 250.0), Color("fff6d8"), "shout", 2.5)
		if k >= 1.0:
			Ink.letter(scr, Vector2(ctr.x, ctr.y - 8.0 + sin(t * 30.0) * 1.2), "LECTURE!!", 44.0, Color("e0302a"), {"outline": 4.0, "align": 1, "skew": 0.2, "rot": -0.04})
			Ink.letter(scr, Vector2(ctr.x, ctr.y + 30.0), line, 17.0, Ink.INK, {"kind": "body", "align": 1})
			Ink.letter(scr, Vector2(ctr.x, ctr.y + 50.0), "(you cannot move)", 10.0, Color("6a5a7a"), {"kind": "body", "align": 1})
