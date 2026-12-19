extends Node2D
## Review screen for fx.gd / hud.gd / cutin.gd / post.gd. Run: --scene=res://scripts/fight/fx_demo.gd --page=N [--t=X] [--live]
## pages: 0 hit tiers  1 words+tags  2 dust/smear/trail/krackle/bolt/ring/crack/stamp  3 impact frame (--t=0|1|2 = frame)
##        4 HUD mock  5 boss HUD  6 super cut-in (--t=secs)  7 VS splash (--t)  8 result card (--t)  9 post tones side by side
const Ink = preload("res://scripts/art/ink.gd")
const Fx = preload("res://scripts/fight/fx.gd")
const Hud = preload("res://scripts/fight/hud.gd")
const Cutin = preload("res://scripts/fight/cutin.gd")

var params := {}
var page := 0
var tt := -1.0
var live := false
var fx: Node2D
var hud: Node2D
var cutin: Node2D
var bgn: Node2D
var fighters: Node2D
var labels: Node2D
var mock := {}
var _lbls: Array = []


func _ready() -> void:
	page = int(Game.cli.get("page", "0"))
	if Game.cli.has("t"):
		tt = float(Game.cli["t"])
	live = Game.cli.has("live")
	seed(7)
	bgn = Node2D.new()
	bgn.z_index = -10
	bgn.draw.connect(_draw_bg)
	add_child(bgn)
	fighters = Node2D.new()
	fighters.draw.connect(_draw_fighters)
	add_child(fighters)
	fx = Fx.new()
	add_child(fx)
	if not live:
		fx.speed = 0.0   # frozen review: effects sit at their preview_age
	var cl := CanvasLayer.new()
	cl.layer = 55
	add_child(cl)
	cutin = Cutin.new()
	cutin.visible = false
	cl.add_child(cutin)
	var hl := CanvasLayer.new()
	hl.layer = 60
	add_child(hl)
	hud = Hud.new()
	hl.add_child(hud)
	var ll := CanvasLayer.new()
	ll.layer = 70
	add_child(ll)
	labels = Node2D.new()
	labels.draw.connect(_draw_labels)
	ll.add_child(labels)
	call("_page%d" % page)
	labels.queue_redraw()


func _process(_d: float) -> void:
	if live and page <= 2 and fmod(Time.get_ticks_msec() / 1000.0, 1.6) < 0.03:
		fx.preview_age = 0.0
		call("_page%d" % page)
	fighters.queue_redraw()


func _lab(p: Vector2, s: String) -> void:
	_lbls.append([p, s])


func _draw_labels() -> void:
	for l in _lbls:
		Ink.letter(labels, l[0], l[1], 10, Color("fff1c9"), {"kind": "label", "align": 1, "outline": 3})
	Ink.letter(labels, Vector2(8, 352), "fx_demo page %d" % page, 8, Color(1, 1, 1, 0.6), {"kind": "body", "outline": 2})


# ------------------------------------------------------------------ backdrop & placeholder fighters
func _draw_bg() -> void:
	var c := bgn
	Ink.gradient_rect(c, Rect2(0, 0, 640, 300), Color("8f939c"), Color("a4a7ad"))
	# blackboard, windows, floor, desks
	Ink.poly(c, Ink._rrect_pts(Rect2(150, 56, 340, 130), 3.0, 1), Color("5c7a66"), 3.0)
	Ink.letter(c, Vector2(320, 120), "ELEVENTH GRADE", 22, Color(1, 1, 1, 0.55), {"kind": "body", "align": 1})
	for i in 2:
		var x := 28.0 + i * 540.0
		Ink.poly(c, Ink._rrect_pts(Rect2(x, 50, 70, 110), 2.0, 1), Color("b9d3e4"), 2.5)
		draw_line_c(c, Vector2(x + 35, 50), Vector2(x + 35, 160))
	Ink.gradient_rect(c, Rect2(0, 300, 640, 60), Color("7a5a3a"), Color("5a3f28"))
	draw_line_c(c, Vector2(0, 300), Vector2(640, 300), 3.0)
	for i in 3:
		var x := 60.0 + i * 220.0
		Ink.poly(c, [Vector2(x, 262), Vector2(x + 70, 262), Vector2(x + 66, 275), Vector2(x + 4, 275)], Color("8a5a34"), 1.6)
		draw_line_c(c, Vector2(x + 8, 275), Vector2(x + 8, 300), 2.0)
		draw_line_c(c, Vector2(x + 62, 275), Vector2(x + 62, 300), 2.0)


func draw_line_c(c: CanvasItem, a: Vector2, b: Vector2, w := 2.0) -> void:
	c.draw_line(a, b, Ink.INK, w, true)


func _sil(c: CanvasItem, p: Vector2, facing: int, col: Color, outline := true) -> void:
	var o := 1.4 if outline else 0.0
	var f := float(facing)
	Ink.capsule(c, p + Vector2(-7 * f, -34), p + Vector2(-9 * f, -2), 6, 5, col, o)
	Ink.capsule(c, p + Vector2(7 * f, -34), p + Vector2(12 * f, -2), 6, 5, col, o)
	Ink.capsule(c, p + Vector2(0, -68), p + Vector2(0, -34), 12, 10, col, o)
	Ink.capsule(c, p + Vector2(4 * f, -66), p + Vector2(30 * f, -74), 5, 6, col, o)
	Ink.blob(c, p + Vector2(3 * f, -88), 12, 13, col, o, 3)


func _draw_fighters() -> void:
	if page in [0, 1, 2, 4, 5, 9] and page != 2:
		if page in [4, 5, 9]:
			pass
		else:
			return
	var c := fighters
	var a := Vector2(210, 300)
	var b := Vector2(430, 300)
	if page == 3:
		a = Vector2(250, 300)
		b = Vector2(390, 300)
	_sil(c, a, 1, Color("d8d8d0"))
	Ink.capsule(c, a + Vector2(-6, -66), a + Vector2(-2, -45), 7, 7, Color("e8e2cf"), 1.2)
	_sil_face(c, a, 1)
	_sil(c, b, -1, Color("ff7a1a"))
	_sil_face(c, b, -1)


func _sil_face(c: CanvasItem, p: Vector2, f: int) -> void:
	Ink.dot(c, p + Vector2(8 * f, -90), 2.0, Ink.INK)


# ------------------------------------------------------------------ pages
func _page0() -> void:
	var xs := [64.0, 192.0, 320.0, 448.0, 576.0]
	var ages := [0.12, 0.17, 0.14, 0.17, 0.17]
	var cols := [Color("5ad2ff"), Color("ffd24a"), Color("ff7a1a"), Color("ff4f8b"), Color("2fd6e8")]
	var names := ["BLOCK", "T1", "T2", "T3", "T3 + COUNTER"]
	for i in 5:
		fx.preview_age = ages[i]
		var o := {"dir": 1}
		if i == 2:
			o["word"] = "DHISHOOM!"
		if i == 3:
			o["word"] = "ढिशूम!"
		if i == 4:
			o["counter"] = true
			o["word"] = "PATAAK!"
		fx.hit(Vector2(xs[i], 190 + (i % 2) * 24), mini(i, 3), cols[i], o)
		_lab(Vector2(xs[i], 335), names[i])


func _page1() -> void:
	fx.preview_age = 0.22
	var ws := ["DHISHOOM!", "ढिशूम!", "THAPPAD!", "धड़ाम!", "PATAAK!", "BHADAAM!", "KHATAK!", "SATAAK!", "DHADAAM!"]
	var cs := [Color("ffd24a"), Color("ff7a1a"), Color("5ad2ff"), Color("ff4f8b"), Color("2fd6e8"), Color("9a5cff"), Color("5be37d"), Color("ffd21f"), Color("ff7a1a")]
	for i in ws.size():
		fx.word(Vector2(110 + (i % 3) * 210, 90 + (i / 3) * 80), ws[i], cs[i], 36 if i % 2 == 0 else 32, {"rot": (i % 3 - 1) * 0.07})
	var tags := ["COUNTER!", "PUNISH!", "TECH!", "GUARD BREAK!", "FIRST STRIKE!"]
	var tc := [Color("ff7a1a"), Color("e0302a"), Color("5ad2ff"), Color("ff4f8b"), Color("ffd24a")]
	for i in tags.size():
		fx.preview_age = 0.3
		fx.text_tag(Vector2(80 + i * 120, 330), tags[i], tc[i])


func _page2() -> void:
	fx.preview_age = 0.2
	fx.dust(Vector2(60, 150), 8, 1)
	fx.preview_age = 0.14
	fx.smear(Vector2(110, 175), Vector2(230, 95), Color("ffd24a"), 22)
	fx.preview_age = 0.16
	fx.trail([Vector2(250, 180), Vector2(280, 150), Vector2(320, 130), Vector2(370, 128), Vector2(410, 140)], Color("5ad2ff"), 10)
	fx.preview_age = 0.2
	fx.krackle(Vector2(480, 130), 36.0, Color("ffd24a"))
	fx.preview_age = 0.12
	fx.bolt(Vector2(550, 60), Vector2(600, 190), Color("5ad2ff"))
	fx.bolt(Vector2(590, 60), Vector2(560, 190), Color("9a5cff"))
	_lab(Vector2(60, 195), "dust")
	_lab(Vector2(170, 195), "smear")
	_lab(Vector2(330, 195), "trail")
	_lab(Vector2(480, 195), "krackle")
	_lab(Vector2(575, 195), "bolt")
	# row B
	fx.preview_age = 0.14
	fx.ring(Vector2(60, 260), Color("ffd24a"))
	fx.preview_age = 0.18
	fx.shockwave(Vector2(150, 285))
	fx.preview_age = 0.35
	fx.crack(Vector2(250, 255), Color("ffd24a"))
	fx.preview_age = 0.1
	fx.speed_burst(Vector2(350, 255), Color("fff1c9"))
	fx.preview_age = 1.0
	fx.stamp(Vector2(470, 255), "FULL MARKS", Color("2fa84a"), 20)
	for i in 3:
		fx.preview_age = 0.02 + i * 0.09
		var x := 540.0 + i * 20.0
		fx.ghost(func(c, col, _k): _sil(c, Vector2(x, 330), 1, col, false), 0.4, Color("2fd6e8"))
	_lab(Vector2(60, 335), "ring")
	_lab(Vector2(150, 335), "shockwave")
	_lab(Vector2(250, 335), "crack")
	_lab(Vector2(350, 335), "speed_burst")
	_lab(Vector2(470, 335), "stamp")
	_lab(Vector2(580, 345), "ghost")
	fx.advance(0.0)


func _page3() -> void:
	var fr := 0
	if tt >= 0.0:
		fr = int(tt)
	fx.review = true
	fx.speed = 0.0
	fx.impact_frame(Vector2(320, 200), Color("ffd24a"), 3)
	fx.advance(fr * Fx.IMPACT_STEP + 0.01)
	Post.hold(fr, Color("ffd24a"))
	fx.hit(Vector2(320, 210), 3, Color("ffd24a"), {"word": "ढिशूम!"})


func _mk_f(nm: String, col: Color, hp: float, mhp := 1000.0, extra := {}) -> Dictionary:
	var d := {"display_name": nm, "color": col, "hp": hp, "max_hp": mhp, "disp_hp": minf(mhp, hp + mhp * 0.12), "state": "idle", "is_boss": false, "hud_text": ""}
	d.merge(extra, true)
	return d


func _mock(boss: bool) -> void:
	var a := _mk_f("ADI", Color("d8d8d0"), 720, 1000, {"hud_text": "COUNTER 4"})
	var b := _mk_f("KABIR", Color("ff7a1a"), 260, 1000, {"hud_text": "RAGE x2"})
	var c := _mk_f("ISHAAN", Color("ffd21f"), 0.0 if false else 410)
	var d := _mk_f("NEEL", Color("2fd6e8"), 900)
	if boss:
		c = _mk_f("ASHWATTHAMA", Color("1fd6b0"), 620.0, 1000.0, {"is_boss": true, "phases": 3, "phase_idx": 1, "hud_text": "CHIRANJEEVI STANCE"})
	var t0 := {"members": [a, b], "active": [a], "meter": 235.0, "assist_cd": 3.4, "combo": 11, "combo_dmg": 372.0, "gaze_locked": 0.0, "max_active": 1, "bb_t": 6.0}
	var t1 := {"members": [c, d], "active": [c], "meter": 100.0, "assist_cd": 0.0, "combo": 0, "gaze_locked": 2.0, "max_active": 1}
	if not boss:
		t1["active"] = [d]
		t1["members"] = [d, c]
	mock = {"teams": [t0, t1], "time_left": 7.4, "callouts": [{"text": "PUNISH!", "col": Color("ff7a1a"), "t": 0.6, "t0": 1.0}],
		"gaze": {"on": true, "team": 1, "t": 3.0}, "red_edge": 0.0, "flash": 0.0, "phase": "fight", "round": 1}
	hud.auto_banners = false
	hud.setup(mock)
	hud.freeze(1.0)


func _page4() -> void:
	_mock(false)
	var arr: Array = mock["teams"]
	arr[1]["active"][0]["hp"] = 150.0
	arr[1]["active"][0]["disp_hp"] = 330.0
	hud.freeze(1.04)
	hud._update_combo(0.0)
	hud._update_combo(0.0)


func _page5() -> void:
	_mock(true)
	mock["gaze"]["on"] = false
	mock["callouts"] = [{"text": "PHASE 2!", "col": Color("1fd6b0"), "t": 0.8, "t0": 1.0}]
	hud.freeze(1.0)
	hud.banner("PERIOD 1", "GET READY", Color("fff1c9"), 99.0)
	hud._banners[0]["t"] = 0.5 if tt < 0.0 else tt


func _page6() -> void:
	cutin.play_super("hero", Color("ffd24a"), "FULL MARKS!", "पूरे नंबर, पूरा जोश", 0)
	cutin.seek(0.3 if tt < 0.0 else tt)


func _page7() -> void:
	cutin.play_vs(["hero", "rage"], ["sports", "tech"], [["ADI", "KABIR"], ["ISHAAN", "NEEL"]])
	cutin.seek(0.9 if tt < 0.0 else tt)


func _page8() -> void:
	cutin.play_result({"time": 38.0, "dmg_taken": 160.0, "max_combo": 9}, true)
	cutin.seek(3.2 if tt < 0.0 else tt)


func _page9() -> void:
	Post.preview_split(true)
	fx.preview_age = 0.2
	fx.hit(Vector2(320, 190), 3, Color("ffd24a"), {"word": "DHISHOOM!"})
	_lab(Vector2(80, 20), "COMEDY")
	_lab(Vector2(240, 20), "MYTH")
	_lab(Vector2(400, 20), "FEAR")
	_lab(Vector2(560, 20), "FLASHBACK")
	_mock(false)
	hud.visible = false
