extends Node2D
## Contact sheet of every Ink primitive. params {} ; CLI --page=N (0..2). Run: --scene=res://scripts/art/ink_demo.gd
const Ink = preload("res://scripts/art/ink.gd")
const Art = preload("res://scripts/art/art.gd")
var params := {}
var page := 0
var t := 0.0


func _ready() -> void:
	page = int(Game.cli.get("page", "0"))


func _process(d: float) -> void:
	t += d
	queue_redraw()


func _label(s: String, p: Vector2) -> void:
	Ink.letter(self, p, s, 9, Color("fff1c9"), {"kind": "body", "align": 1, "outline": 2})


func _draw() -> void:
	Ink.gradient_rect(self, Rect2(0, 0, 640, 360), Color("3d3a6b"), Color("1b1530"))
	Ink.letter(self, Vector2(8, 16), "INK DEMO  page %d/2" % page, 14, Color("ffd24a"), {"outline": 2, "align": 0})
	match page:
		0: _page0()
		1: _page1()
		_: _page2()


func _page0() -> void:
	var y := 70.0
	Ink.poly(self, [Vector2(30, y + 20), Vector2(70, y - 20), Vector2(110, y + 20)], Color("e0302a"), 1.5)
	_label("poly", Vector2(70, y + 40))
	Ink.stroke(self, [Vector2(130, y + 20), Vector2(160, y - 20), Vector2(190, y + 10), Vector2(220, y - 15)], 10, 1.5, Color("ffd24a"))
	_label("stroke", Vector2(175, y + 40))
	Ink.capsule(self, Vector2(250, y - 15), Vector2(300, y + 15), 10, 5, Color("c68a5a"), 1.5)
	_label("capsule", Vector2(275, y + 40))
	Ink.blob(self, Vector2(350, y), 28, 20, Color("5ad2ff"), 1.5, 3)
	_label("blob", Vector2(350, y + 40))
	Ink.burst(self, Vector2(430, y), 18, 36, 11, Color("ffd24a"), 2, 0.2, 0.2, 5)
	_label("burst", Vector2(430, y + 44))
	Ink.speed_lines(self, Vector2(520, y), 12, 38, 22, Color("fff1c9"), 4)
	_label("speed_lines", Vector2(520, y + 44))
	Ink.smear(self, Vector2(590, y + 20), 26, 44, -2.6, -0.5, Color("ffffff"), 1.0)
	_label("smear", Vector2(590, y + 44))
	y = 160
	Ink.panel(self, [Vector2(20, y - 20), Vector2(120, y - 26), Vector2(130, y + 40), Vector2(14, y + 44)], Color("d9a53a"), 3, 3)
	Ink.halftone(self, Rect2(30, y - 10, 90, 40), Color("b5563a"), 5, 0.5)
	_label("panel+halftone", Vector2(75, y + 62))
	Ink.halftone_grad(self, Rect2(150, y - 20, 90, 60), Color("fff1c9"), 5, 0.0, 0.85, true)
	_label("halftone_grad", Vector2(195, y + 62))
	Ink.gradient_rect(self, Rect2(260, y - 20, 80, 60), Color("ff9a3c"), Color("5a2a6b"))
	_label("gradient_rect", Vector2(300, y + 62))
	Ink.gradient_poly(self, [Vector2(370, y - 20), Vector2(440, y - 10), Vector2(430, y + 40), Vector2(360, y + 30)], [Color.RED, Color.YELLOW, Color.GREEN, Color.BLUE])
	_label("gradient_poly", Vector2(400, y + 62))
	Ink.halftone(self, [Vector2(470, y - 20), Vector2(540, y - 20), Vector2(505, y + 40)], Color("5ad2ff"), 5, 0.6)
	_label("halftone poly", Vector2(505, y + 62))
	var cols := [Color("e0302a"), Color("ffd24a"), Color("5ad2ff")]
	for i in 3:
		Ink.star(self, Vector2(570 + i * 0, y - 12 + i * 22), 10, cols[i])
	Ink.ring(self, Vector2(610, y), 12, 4, Color("ffd24a"))
	_label("star ring", Vector2(590, y + 62))
	y = 270
	var base := Color("5ad2ff")
	draw_rect(Rect2(20, y - 20, 24, 24), base)
	draw_rect(Rect2(44, y - 20, 24, 24), Ink.shade(base))
	_label("shade", Vector2(44, y + 18))
	Ink.puff(self, Vector2(110, y), 16, fmod(t * 0.5, 1.0))
	Ink.puff(self, Vector2(150, y), 16, 0.3)
	_label("puff", Vector2(130, y + 28))
	Ink.bolt(self, Vector2(190, y - 25), Vector2(240, y + 15), Color("ffd24a"), int(t * 4))
	_label("bolt", Vector2(215, y + 28))
	Ink.krackle(self, Vector2(290, y), 22, 14, Color("ff9a3c"), 2)
	_label("krackle", Vector2(290, y + 28))
	Ink.stamp(self, Vector2(380, y), "ABSENT", 1.0, Color("e0302a"), 18)
	_label("stamp", Vector2(380, y + 28))
	Ink.bar_ruler(self, Rect2(440, y - 20, 180, 14), 0.7, 0.85, Color("ffd24a"))
	Ink.bar_ruler(self, Rect2(440, y + 2, 180, 14), 0.4, 0.5, Color("5ad2ff"), true)
	_label("bar_ruler", Vector2(530, y + 28))


func _page1() -> void:
	Ink.letter(self, Vector2(320, 80), "DHISHOOM!", 56, Color("ffd24a"), {"outline": 5, "skew": 0.25, "rot": -0.08, "align": 1, "shadow": Vector2(4, 4)})
	Ink.letter(self, Vector2(120, 140), "KO!", 40, Color("e0302a"), {"outline": 4, "align": 1, "rot": 0.1})
	Ink.letter(self, Vector2(320, 140), "ढिशूम!", 36, Color("fff1c9"), {"kind": "hindi", "outline": 4, "align": 1, "shadow": Vector2(3, 3)})
	Ink.letter(self, Vector2(520, 140), "HP 100", 24, Color.WHITE, {"kind": "label", "outline": 3, "align": 1})
	Ink.letter(self, Vector2(30, 190), "Body: I forgot my homework again", 16, Color.WHITE, {"kind": "body", "outline": 2})
	Art.text(self, Vector2(30, 215), "Art.text size 8: The quick brown fox 0123456789", 8, Color.WHITE)
	Art.text(self, Vector2(30, 230), "Art.text size 10: The quick brown fox 0123456789", 10, Color.WHITE)
	Art.text(self, Vector2(30, 246), "Art.text size 12 (Anton): ROUND 1 FIGHT 0123", 12, Color.WHITE)
	Art.text(self, Vector2(30, 264), "Art.text size 16 (Anton): FULL MARKS", 16, Color("ffd24a"))
	Ink.balloon(self, Rect2(340, 190, 130, 44), Vector2(380, 262), Color.WHITE, "speech")
	Ink.letter(self, Vector2(405, 218), "Homework?!", 14, Ink.INK, {"kind": "body", "align": 1})
	Ink.balloon(self, Rect2(490, 186, 120, 50), Vector2(520, 262), Color("fff1c9"), "shout")
	Ink.letter(self, Vector2(550, 217), "SIR!!", 18, Ink.INK, {"align": 1})
	Ink.balloon(self, Rect2(340, 280, 120, 50), Vector2(300, 345), Color.WHITE, "thought")
	Ink.letter(self, Vector2(400, 310), "hmm...", 14, Ink.INK, {"kind": "body", "align": 1})
	Ink.letter(self, Vector2(30, 300), "skew/rot/scale", 14, Color("5ad2ff"), {"outline": 2, "skew": 0.3, "rot": -0.1, "scale": 1.3})
	Ink.letter(self, Vector2(30, 340), "w=%d" % Ink.text_w("Hello", 20, "display"), 12, Color.WHITE, {"kind": "label"})


func _page2() -> void:
	var k := fmod(t * 0.7, 1.0)
	Ink.panel(self, [Vector2(20, 40), Vector2(300, 30), Vector2(310, 200), Vector2(14, 210)], Color("d9a53a"), 4, 4)
	Ink.halftone_grad(self, Rect2(20, 40, 290, 160), Color("b5563a"), 6, 0.0, 0.7, false)
	Ink.speed_lines(self, Vector2(160, 120), 30, 150, 36, Color(1, 1, 1, 0.8), 9)
	Ink.burst(self, Vector2(160, 120), 28, 56, 12, Color("fff1c9"), 3, 0.0, 0.25, 3)
	Ink.letter(self, Vector2(160, 130), "POW!", 34, Color("e0302a"), {"outline": 4, "align": 1, "skew": 0.2, "rot": -0.1})
	Ink.panel(self, [Vector2(330, 30), Vector2(620, 40), Vector2(612, 210), Vector2(322, 200)], Color("2b2350"), 4, 4)
	Ink.krackle(self, Vector2(420, 120), 34, 24, Color("ffd24a"), 8)
	Ink.bolt(self, Vector2(470, 50), Vector2(540, 190), Color("5ad2ff"), 7)
	Ink.bolt(self, Vector2(560, 50), Vector2(520, 190), Color("5ad2ff"), 12)
	for i in 5:
		Ink.puff(self, Vector2(60 + i * 60, 270), 20, i * 0.2 + 0.05)
	Ink.stamp(self, Vector2(430, 280), "FULL MARKS", k, Color("2fa84a"), 22)
	Ink.bar_ruler(self, Rect2(20, 320, 280, 16), 0.55, 0.8, Color("ffd24a"))
	Ink.bar_ruler(self, Rect2(340, 320, 280, 16), 0.3, 0.3, Color("e0302a"), true)
