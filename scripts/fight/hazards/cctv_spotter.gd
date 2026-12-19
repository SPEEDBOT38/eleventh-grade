extends "res://scripts/fight/hazards/hz_base.gd"
## Act 5 set piece: Neel runs the fight from the CCTV room. Shows an inset and pre-warns every boss attack 0.6s early
## (bosses read arena.data["spotter"] and delay attacks by 0.6s while arena.data["boss_warn"] shows an arrow).

const FRAME := Rect2(494, 62, 134, 78)


func _init() -> void:
	hz_name = "CCTV"
	z_index = 70


var _a = null


func tick(arena, _d: float) -> void:
	_a = arena
	arena.data["spotter"] = true


func _draw() -> void:
	var arena = _a
	if not is_instance_valid(arena):
		return
	var fr := FRAME
	# comic inset panel: slightly skewed, thick ink border, monitor-green interior
	var pts := PackedVector2Array([fr.position + Vector2(0, 2), Vector2(fr.end.x, fr.position.y), fr.end + Vector2(-2, 0), Vector2(fr.position.x - 2, fr.end.y)])
	Ink.panel(self, pts, Color("0c1a14"), 3.0, 2.0, Color.WHITE)
	Ink.halftone(self, pts, Color(0.2, 0.8, 0.5, 0.35), 4.0, 0.2)
	for y in range(int(fr.position.y) + 3, int(fr.end.y) - 2, 3):
		draw_line(Vector2(fr.position.x + 1, y), Vector2(fr.end.x - 1, y), Color(0, 0, 0, 0.3), 1.0)
	# Neel's bust (left third), with a headset-style shout face when something is incoming
	var w = arena.data.get("boss_warn")
	var bust: Texture2D = Sprites.bust("tech", "shout" if w else "smug")
	var bx := Rect2(fr.position.x + 2, fr.position.y + 10, 46, fr.size.y - 12)
	if bust != null:
		var ts := bust.get_size()
		var asp := bx.size.x / bx.size.y
		var sw := minf(ts.x, ts.y * asp)
		var sh := sw / asp
		draw_texture_rect_region(bust, bx, Rect2((ts.x - sw) * 0.5, 0.0, sw, sh))
		Ink.poly(self, PackedVector2Array([bx.position, Vector2(bx.end.x, bx.position.y), bx.end, Vector2(bx.position.x, bx.end.y)]), Color(0, 0, 0, 0), 1.5)
	# mini-map of the fight (right two thirds)
	var mp := Rect2(fr.position.x + 50, fr.position.y + 12, fr.size.x - 54, fr.size.y - 16)
	var sx := mp.size.x / 640.0
	var sy := mp.size.y / 360.0
	draw_line(Vector2(mp.position.x, mp.position.y + 320 * sy), Vector2(mp.end.x, mp.position.y + 320 * sy), Color(0.3, 0.8, 0.5, 0.6), 1.0)
	for f in arena.field():
		if f.state in ["bench", "ko"]:
			continue
		var p: Vector2 = mp.position + Vector2(f.position.x * sx, (f.position.y - f.body.y * 0.5) * sy)
		var r: float = 1.5 + float(f.body.x) * sx * 0.12
		Ink.dot(self, p, r + 1.0, Art.OUTLINE)
		Ink.dot(self, p, r, Color("ff4040") if f.team == 1 else Color("40e0ff"))
	Ink.letter(self, Vector2(fr.position.x + 4, fr.position.y + 9), "CCTV ROOM", 8.0, Color("40e0ff"), {"outline": 1.0})
	if int(t * 2.0) % 2 == 0:
		Ink.dot(self, Vector2(fr.end.x - 8, fr.position.y + 6), 3, Color("ff2020"))
	Ink.letter(self, Vector2(fr.end.x - 14, fr.position.y + 9), "REC", 8.0, Color("ff6060"), {"align": 2, "outline": 1.0})
	# Neel's speech balloon under the panel
	var msg := "ALL CLEAR!" if w == null else "INCOMING!"
	var bcol := Color("d8ffe0") if w == null else Color(1, 0.9, 0.5)
	var br := Rect2(fr.position.x + 6, fr.end.y + 8, 90, 16)
	Ink.balloon(self, br, Vector2(fr.position.x + 22, fr.end.y - 2), bcol)
	Ink.letter(self, br.get_center() + Vector2(0, 4), "NEEL: " + msg, 8.0, Color("1a1220"), {"align": 1})
	if w:
		var p: Vector2 = w["pos"]
		var a := 0.6 + 0.4 * sin(t * 30.0)
		var y := p.y - 70.0 - float(w["t"]) * 20.0
		Ink.poly(self, PackedVector2Array([Vector2(p.x, y + 26), Vector2(p.x - 12, y), Vector2(p.x + 12, y)]), Color(1, 0.25, 0.2, a), 1.5)
		Ink.letter(self, Vector2(p.x, y - 4), "%s %.1f" % [w["text"], w["t"]], 9.0, Color(1, 0.9, 0.4), {"align": 1, "outline": 2.0})
