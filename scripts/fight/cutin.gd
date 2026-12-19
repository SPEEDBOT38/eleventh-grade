extends Node2D
## Comic-panel presentation screens: super cut-in, VS splash, report-card result. Add under a CanvasLayer (layer 55).
## It is invisible and idle until one of the play_* calls. Logical space 640x360.
##
## API
##   play_super(fighter_id, color, move_name, tagline, side := 0, bust_fn := Callable())   ~0.55 s slanted panel slash.
##        side 0 = wipes in from the left (bust left, text right), 1 = from the right (mirrored). bust_fn(canvas, rect) draws the
##        bust inside rect; else res://assets/chars/<id>/busts/shout.png is used when present (mirrored for side 1); else a
##        placeholder initial. Hindi taglines render in Rozha One automatically. Emits `done("super")`.
##   play_vs(team0_ids, team1_ids, names := [], bust_fn := Callable(), secs := 1.8)   names = [[n0,n1],[n0,n1]] or {id: name}.
##        bust_fn(canvas, id, rect, side). Uses busts/neutral.png when present. Emits `done("vs")`; confirm skips.
##   play_result(stats: Dictionary, won: bool)   report card; stats {time, dmg_taken, max_combo}; grade A+..F; press `confirm` after
##        it settles -> emits `done("result")`.
##   is_busy() -> bool        cancel()        grade_for(stats, won) -> String (static)
##   seek(t)  review helper: pause the running screen at time t.
## Signals: done(kind: String)

const Ink = preload("res://scripts/art/ink.gd")
const Sprites = preload("res://scripts/art/sprites.gd")
const Looks = preload("res://scripts/art/looks.gd")
const GOLD := Color("ffd24a")
const KS := 1.12  # result card scale (fills the page)
const RED := Color("e0302a")
const REMARKS := {
	"A+": ["Perfect score. Nobody likes a show-off. Well done.", "FULL MARKS! The teacher is crying (happy).", "Flawless. Please share your notes with the class."],
	"A": ["Excellent! Parents will be informed. Reluctantly.", "Top of the class. Do not let it go to your head."],
	"B": ["Good effort. Could try harder. Could try harder at everything.", "Solid. Sit up straight and you may get an A."],
	"C": ["Passed on grace marks and good looks.", "Average. Like the canteen samosa. Still eaten."],
	"D": ["Scraped through. Please read the textbook. Any textbook.", "Barely passed. The ruler felt that."],
	"F": ["See me after class. Bring your parents. And a helmet.", "Failed. Maybe try blocking next time?", "Detention for 3 periods. Bring chalk."],
}

const REMARKS_X := {
	"perfect": ["Not a scratch! Did you even fight? Suspicious.", "Zero damage. Teacher wants to know your secret."],
	"combo": ["Such a long combo. Is there a point? Yes. Several.", "Combo this big needs its own period."],
	"close": ["That was close. Even the bell was scared.", "Survived by one samosa. Eat more."],
	"slow": ["Took your time, no? The bell rang twice.", "Slow and steady. Mostly slow."],
}

signal done(kind: String)

var _mode := ""
var _t := 0.0
var _dur := 0.55
var _paused := false
var _p := {}
var _settled := false
var _shake_fired := false


func is_busy() -> bool:
	return _mode != ""


func cancel() -> void:
	_mode = ""
	visible = false
	position = Vector2.ZERO


func seek(tt: float) -> void:
	_t = tt
	_paused = true
	queue_redraw()


func _begin(mode: String, dur: float, p: Dictionary) -> void:
	_mode = mode
	_t = 0.0
	_dur = dur
	_p = p
	_paused = false
	_settled = false
	_shake_fired = false
	visible = true
	process_mode = Node.PROCESS_MODE_ALWAYS
	queue_redraw()


func play_super(fighter_id: String, color: Color, move_name: String, tagline := "", side := 0, bust_fn := Callable(), display_name := "") -> void:
	_begin("super", 0.55, {"name": display_name, "id": fighter_id, "col": color, "move": move_name, "tag": tagline, "side": side, "bust_fn": bust_fn})


func play_vs(team0_ids: Array, team1_ids: Array, names = [], bust_fn := Callable(), secs := 1.8, dare := "") -> void:
	_begin("vs", secs, {"dare": dare, "ids": [team0_ids, team1_ids], "names": names, "bust_fn": bust_fn})


func play_result(stats: Dictionary, won: bool, award := {}) -> void:
	var gr := grade_for(stats, won)
	if not award.is_empty() and str(award.get("grade", "")) != "":
		gr = str(award["grade"])
	_begin("result", 99.0, {"stats": stats, "won": won, "grade": gr, "remark": remark_for(stats, won, gr), "award": award})


## Funny remark chosen by how the fight went: perfect / big combo / close call / slow, else by grade.
static func remark_for(stats: Dictionary, won: bool, grade: String) -> String:
	var pool: Array = REMARKS.get(grade, REMARKS.get(grade.substr(0, 1), REMARKS["C"]))
	var dmg := float(stats.get("dmg_taken", 0.0))
	var key := ""
	if not won:
		key = "F"
	elif dmg <= 0.0:
		key = "perfect"
	elif int(stats.get("max_combo", 0)) >= 9:
		key = "combo"
	elif dmg >= 700.0:
		key = "close"
	elif float(stats.get("time", 0.0)) >= 75.0:
		key = "slow"
	if key != "" and REMARKS_X.has(key):
		pool = REMARKS_X[key]
	var h := int(absf(float(stats.get("time", 0.0))) * 7.0 + dmg + float(stats.get("max_combo", 0)))
	return pool[h % pool.size()]


static func grade_for(stats: Dictionary, won: bool) -> String:
	if not won:
		return "F"
	var tm := float(stats.get("time", 60.0))
	var dmg := float(stats.get("dmg_taken", 0.0))
	var cmb := float(stats.get("max_combo", 0))
	var sc := 100.0 - clampf((tm - 40.0) * 0.35, 0.0, 22.0) - clampf(dmg / 1000.0 * 60.0, 0.0, 55.0) + minf(14.0, cmb * 1.4) - 8.0
	if dmg <= 0.0:
		sc += 10.0
	if sc >= 92.0:
		return "A+"
	if sc >= 82.0:
		return "A"
	if sc >= 70.0:
		return "B"
	if sc >= 58.0:
		return "C"
	if sc >= 44.0:
		return "D"
	return "F"


func _process(d: float) -> void:
	if _mode == "":
		return
	if not _paused:
		_t += d
	match _mode:
		"super":
			if _t >= _dur and not _paused:
				_finish("super")
		"vs":
			if not _paused and (_t >= _dur or (_t > 0.4 and Input.is_action_just_pressed("confirm"))):
				_finish("vs")
		"result":
			_settled = _t > 2.9
			if _t >= 1.55 and not _shake_fired:
				_shake_fired = true
			if _t >= 1.55 and _t < 1.75:
				position = Vector2(sin(_t * 90.0), cos(_t * 70.0)) * 4.0 * (1.75 - _t) / 0.2
			else:
				position = Vector2.ZERO
			if not _paused and Input.is_action_just_pressed("confirm"):
				if _settled:
					_finish("result")
				elif _t > 0.3:
					_t = 3.0
	queue_redraw()


func _finish(kind: String) -> void:
	cancel()
	done.emit(kind)


# ------------------------------------------------------------------ helpers
## Shared loader (shout -> neutral fallback, id via the look so twin B reuses twin A tinted); else idle frame cropped to the upper body.
func _bust_for(id: String, expr: String) -> Dictionary:
	var look: Dictionary = Looks.get_look(id)
	var bid := str(look.get("bust", look.get("id", id)))
	var tex: Texture2D = Sprites.bust(bid, expr)
	if tex != null:
		return {"tex": tex, "uv": Rect2(0, 0, 1, 1), "tint": look.get("tint", Color.WHITE)}
	var fr: Dictionary = Sprites.frame(str(look.get("id", id)), "idle")
	if fr.is_empty() or fr.get("tex") == null:
		return {}
	var rc: Rect2i = fr["rect"]
	var sz: Vector2 = fr["tex"].get_size()
	var cr := Rect2(rc.position, Vector2(rc.size.x, rc.size.y * 0.5))
	return {"tex": fr["tex"], "uv": Rect2(cr.position / sz, cr.size / sz), "tint": look.get("tint", Color.WHITE)}


func _txt(p: Vector2, s: String, size: float, col: Color, kind := "label", align := 0, ol := 3.0, extra := {}) -> void:
	var o := {"kind": kind, "outline": ol, "align": align}
	o.merge(extra, true)
	Ink.letter(self, p, s, size, col, o)


func _draw_bust(id: String, rect: Rect2, mirror: bool, col: Color, fn: Callable, expr: String, init := "", cut := false, zoom := 0.0, frame := false) -> void:
	if fn.is_valid():
		fn.call(self, rect)
		return
	var bd := _bust_for(id, expr)
	if not bd.is_empty():
		var tex: Texture2D = bd["tex"]
		var uvr: Rect2 = bd["uv"]
		var tint: Color = bd["tint"]
		# fit to rect, flush to the OUTER edge and bottom; optional slanted inner cut (hides the sprite's hard crop edge)
		var s := tex.get_size() * uvr.size
		var sc := minf(rect.size.x / s.x, rect.size.y / s.y)
		var sz := s * sc
		var x0 := rect.end.x - sz.x if mirror else rect.position.x
		var r := Rect2(Vector2(x0, rect.end.y - sz.y), sz)
		if frame:
			_framed_bust(tex, r, mirror, col, uvr, tint)
			return
		var sl := 26.0 if cut else 0.0
		var pts := PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
		if cut:
			if mirror:
				pts = PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x + sl, r.end.y)])
				pts[0] = Vector2(r.position.x + sl * 0.0, r.position.y)
			else:
				pts = PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), Vector2(r.end.x - sl, r.end.y), Vector2(r.position.x, r.end.y)])
		var uvs := PackedVector2Array()
		for q in pts:
			var uv := (q - r.position) / sz
			if mirror:
				uv.x = 1.0 - uv.x
			uv = Vector2(0.5, 0.78) + (uv - Vector2(0.5, 0.78)) * (1.0 - 0.09 * zoom)
			uvs.append(uvr.position + uv * uvr.size)
		draw_polygon(pts, PackedColorArray([tint, tint, tint, tint]), uvs, tex)
		if cut:
			var e0 := pts[1] if not mirror else pts[3]
			var e1 := pts[2] if not mirror else pts[0]
			draw_line(e0, e1, Ink.INK, 4.0, true)
		return
	_txt(rect.get_center(), str(Game.NAMES.get(id, id)).substr(0, 1), 90, col, "display", 1, 5.0)


## Bust inside a slanted inked panel: the sprite is polygon-clipped to a window strictly inside its own image, so no raw image
## edge (flat bottom / cropped sides) is ever visible; the head pops out of the top. Border strokes are drawn over the cut.
func _framed_bust(tex: Texture2D, r: Rect2, mirror: bool, col: Color, uvr := Rect2(0, 0, 1, 1), tint := Color.WHITE) -> void:
	var sl := 16.0 * (-1.0 if mirror else 1.0)
	var x0 := r.position.x + 4.0 + maxf(0.0, -sl)
	var x1 := r.end.x - 4.0 - maxf(0.0, sl)
	var yb := r.end.y - 8.0
	var yt := r.position.y + r.size.y * 0.12
	var frame := PackedVector2Array([Vector2(x0 + sl, yt), Vector2(x1 + sl, yt), Vector2(x1, yb), Vector2(x0, yb)])
	var win := PackedVector2Array([Vector2(x0 + sl * 1.12, r.position.y), Vector2(x1 + sl * 1.12, r.position.y), Vector2(x1, yb), Vector2(x0, yb)])
	Ink.poly(self, frame, col.darkened(0.5), 3.5)
	Ink.halftone(self, frame, col.lightened(0.1), 5.0, 0.5)
	var quad := PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
	for pl in Geometry2D.intersect_polygons(quad, win):
		var uvs := PackedVector2Array()
		var cols := PackedColorArray()
		for q in pl:
			var uv := (q - r.position) / r.size
			if mirror:
				uv.x = 1.0 - uv.x
			uvs.append(uvr.position + uv * uvr.size)
			cols.append(tint)
		draw_polygon(pl, cols, uvs, tex)
	# soft fade into the panel colour over the bottom of the window: hides any hard crop / vignette edge of the bust art
	var fh := 40.0
	var fk := fh / (yb - yt)
	var fl := frame[0].lerp(frame[3], 1.0 - fk)
	var fr := frame[1].lerp(frame[2], 1.0 - fk)
	var base := col.darkened(0.55)
	draw_polygon(PackedVector2Array([fl, fr, frame[2], frame[3]]), PackedColorArray([Color(base, 0.0), Color(base, 0.0), Color(base, 0.96), Color(base, 0.96)]))
	Ink.stroke(self, [frame[0], frame[3], frame[2], frame[1]], 3.5, 3.5, Ink.INK)


static func _mirror_pts(pts: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in pts:
		out.append(Vector2(640.0 - p.x, p.y))
	out.reverse()
	return out


func _clipped_lines(panel: PackedVector2Array, center: Vector2, r0: float, r1: float, n: int, col: Color, seed: int, w: float) -> void:
	for i in n:
		var a := TAU * (i + Ink._r(seed, i * 3.0) * 0.8) / n
		var d := Vector2.from_angle(a)
		var s := lerpf(r0, r1, Ink._r(seed, i * 3.0 + 1.0) * 0.5)
		var e := lerpf(s + (r1 - r0) * 0.25, r1, 0.4 + Ink._r(seed, i * 3.0 + 2.0) * 0.6)
		var n2 := d.orthogonal() * w * (0.6 + Ink._r(seed, i + 40.0))
		var tri := PackedVector2Array([center + d * s, center + d * e + n2, center + d * e - n2])
		for q in Geometry2D.intersect_polygons(tri, panel):
			Ink._fill(self, q, col)


static func _band(xl: float, xr: float, top: float, bot: float, sl: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(xl + sl, top), Vector2(xr + sl, top), Vector2(xr - sl, bot), Vector2(xl - sl, bot)])


# ------------------------------------------------------------------ draw
func _draw() -> void:
	match _mode:
		"super": _draw_super()
		"vs": _draw_vs()
		"result": _draw_result()


func _draw_super() -> void:
	var u := clampf(floorf(_t * 24.0) / 24.0 / _dur, 0.0, 1.0)
	var side: int = _p["side"]
	var col: Color = _p["col"]
	var pin := 1.0 - pow(1.0 - clampf(u / 0.28, 0.0, 1.0), 3.0)
	var pout := clampf((u - 0.84) / 0.16, 0.0, 1.0)
	var dim := 0.6 * minf(1.0, u / 0.15) * (1.0 - pout)
	draw_rect(Rect2(0, 0, 640, 360), Color(0.03, 0.02, 0.07, dim))
	var top := 58.0
	var bot := 302.0
	var sl := 30.0
	var xr := lerpf(-60.0, 700.0, pin)
	var xl := lerpf(-60.0, 700.0, pout)
	if xl >= xr:
		return
	var panel := _band(xl, xr, top, bot, sl)
	# accent ink slash behind (offset) for depth
	var back := _band(xl, xr, top - 10.0, bot + 10.0, sl)
	var fpanel := panel
	var fback := back
	if side == 1:
		fpanel = _mirror_pts(panel)
		fback = _mirror_pts(back)
	Ink.poly(self, fback, Ink.INK, 0.0)
	Ink.panel(self, fpanel, col.lerp(Color.WHITE, 0.08), 4.0, 4.0, Color("fff1c9"))
	# halftone accent (dense at far edge), speed lines toward the bust
	var ht_rect_pts := fpanel
	Ink.halftone(self, ht_rect_pts, col.darkened(0.3), 6.0, 0.42)
	var focus := Vector2(150.0 if side == 0 else 490.0, 180.0)
	_clipped_lines(fpanel, focus, 40.0, 700.0, 42, Color(1, 1, 1, 0.9), 11, 5.0)
	_clipped_lines(fpanel, focus, 90.0, 700.0, 22, Color(Ink.INK, 0.8), 5, 3.0)
	# bust
	var slide := (1.0 - clampf(u / 0.4, 0.0, 1.0)) * 70.0
	var brect := Rect2(-6.0 - slide, 62.0, 290.0, 238.0)
	if side == 1:
		brect = Rect2(640.0 - brect.end.x, brect.position.y, brect.size.x, brect.size.y)
	_draw_bust(_p["id"], brect, side == 1, col, _p["bust_fn"], "shout", "", true, u)
	# name label of the fighter (small, top)
	var who := str(_p["name"] if str(_p["name"]) != "" else Game.NAMES.get(_p["id"], str(_p["id"]).replace("rival_", "").replace("_", " "))).to_upper()
	var tx := 622.0 if side == 0 else 18.0
	var ta := 2 if side == 0 else 0
	var txr := 600.0 if side == 0 else 40.0
	_txt(Vector2(tx - (4.0 if side == 0 else -4.0), 92.0), who, 20, Color("fff1c9"), "label", ta, 4.0, {"skew": 0.15})
	# move name
	var pop := 1.0 + maxf(0.0, 0.5 - u / 0.3) * 1.2
	var mv: String = str(_p["move"]).to_upper()
	var msz := 54.0
	var mw := Ink.text_w(mv, msz, "display")
	if mw > 330.0:
		msz *= 330.0 / mw
	var mx := 618.0 if side == 0 else 22.0
	if u > 0.1:
		_txt(Vector2(mx, 206.0), mv, msz, Color.WHITE, "display", ta, 7.0, {"skew": 0.25, "rot": -0.07 if side == 0 else 0.07, "shadow": Vector2(5, 5), "shadow_col": col.darkened(0.55), "scale": pop})
	# tagline strip
	var tg: String = _p["tag"]
	if tg != "" and u > 0.2:
		var kind := "label"
		for ch in tg:
			if ch.unicode_at(0) > 0x0900:
				kind = "hindi"
				break
		var tw := Ink.text_w(tg, 15, kind) + 30.0
		var sx0 := 626.0 - tw if side == 0 else 14.0
		var strip := PackedVector2Array([Vector2(sx0 + 8, 242), Vector2(sx0 + tw + 8, 242), Vector2(sx0 + tw - 8, 268), Vector2(sx0 - 8, 268)])
		Ink.poly(self, strip, Ink.INK, 1.5, Color("fff1c9"))
		_txt(Vector2(sx0 + tw * 0.5, 261), tg, 15, GOLD, kind, 1, 0.0, {"skew": 0.1})
	if u < 0.08:
		draw_rect(Rect2(0, 0, 640, 360), Color(1, 1, 1, 0.7 * (1.0 - u / 0.08)))


func _team_col(ids: Array) -> Color:
	if ids.is_empty():
		return Color("888888")
	return Game.COLORS.get(ids[0], Color("888888"))


func _vs_name(ids: Array, side: int) -> String:
	var nm = _p["names"]
	var out: Array = []
	for i in ids.size():
		var id: String = ids[i]
		var s := ""
		if nm is Dictionary:
			s = str(nm.get(id, ""))
		elif nm is Array and nm.size() > side and nm[side] is Array and nm[side].size() > i:
			s = str(nm[side][i])
		if s == "":
			s = str(Game.NAMES.get(id, id.replace("rival_", "").replace("_", " ")))
		out.append(s.to_upper())
	return " + ".join(out)


func _draw_vs() -> void:
	var tt := floorf(_t * 24.0) / 24.0
	var pin := 1.0 - pow(1.0 - clampf(tt / 0.3, 0.0, 1.0), 3.0)
	var pout := clampf((tt - (_dur - 0.2)) / 0.2, 0.0, 1.0)
	draw_rect(Rect2(0, 0, 640, 360), Ink.INK)
	var ids: Array = _p["ids"]
	var off := (1.0 - pin) * 420.0 + pout * 420.0
	for side in 2:
		var tids: Array = ids[side]
		var col := _team_col(tids)
		var poly := PackedVector2Array([Vector2(-60, -10), Vector2(372, -10), Vector2(292, 370), Vector2(-60, 370)])
		if side == 1:
			poly = _mirror_pts(poly)
		var sh := Vector2(-off if side == 0 else off, 0)
		var pp := PackedVector2Array()
		for q in poly:
			pp.append(q + sh)
		Ink.panel(self, pp, col.darkened(0.15), 4.0, 0.0)
		Ink.halftone(self, pp, col.darkened(0.45), 7.0, 0.45)
		_clipped_lines(pp, Vector2(sh.x + (150.0 if side == 0 else 490.0), 170.0), 60.0, 600.0, 30, Color(1, 1, 1, 0.22), 7 + side, 6.0)
		# busts: second member behind, first in front
		for j in range(tids.size() - 1, -1, -1):
			var front := j == 0
			var w := 210.0 if front else 150.0
			var bx := (30.0 if front else 150.0) if side == 0 else 640.0 - (30.0 if front else 150.0) - w
			var r := Rect2(bx + sh.x, 70.0 + (0.0 if front else 40.0), w, 230.0 if front else 170.0)
			var f: Callable = _p["bust_fn"]
			if f.is_valid():
				f.call(self, tids[j], r, side)
			else:
				var cj: Color = Game.COLORS.get(tids[j], col)
				_draw_bust(tids[j], r, side == 1, cj, Callable(), "neutral", "", false, 0.0, true)
		var nm := _vs_name(tids, side)
		var nsz := 26.0 if nm.length() < 14 else 20.0
		_txt(Vector2((110.0 if side == 0 else 530.0) + sh.x, 326.0), nm, nsz, Color.WHITE, "label", 1, 5.0, {"skew": 0.16, "shadow": Vector2(3, 3)})
	# VS burst
	var vs := clampf((tt - 0.2) / 0.12, 0.0, 1.0)
	if vs > 0.0:
		var sc := 1.0 + (1.0 - vs) * 1.5 - pout * 0.5
		var c := Vector2(320, 176)
		Ink.speed_lines(self, c, 50.0, 400.0, 28, Color(1, 1, 1, 0.9), int(tt * 12.0), 4.0)
		Ink.burst(self, c, 40.0 * sc, 72.0 * sc, 14, GOLD, 4.0, 0.12 + int(tt * 12.0) * 0.05, 0.12, 3)
		Ink.burst(self, c, 26.0 * sc, 50.0 * sc, 12, Color("fff1c9"), 0.0, 0.3, 0.1, 5)
		_txt(c + Vector2(0, 26 * sc), "VS", 70, RED, "display", 1, 7.0, {"skew": 0.2, "rot": -0.07, "scale": sc, "shadow": Vector2(5, 5)})
	var dr: String = str(_p.get("dare", ""))
	if dr != "" and tt > 0.45:  # torn note: the dare for this fight
		var k := clampf((tt - 0.45) / 0.2, 0.0, 1.0)
		var nc := Vector2(320, 312)
		var nw := maxf(Ink.text_w(dr, 13, "body"), 140.0) + 28.0
		var xf := Transform2D(-0.04, nc + Vector2(0, (1.0 - k) * 40.0))
		var note := PackedVector2Array()
		for q in Ink._rrect_pts(Rect2(-nw * 0.5, -22, nw, 44), 2.0, 1):
			note.append(xf * q)
		Ink.poly(self, note, Ink.PAPER, 1.8)
		Ink.letter(self, xf * Vector2(0, -9), "PEOPLE ARE SAYING...", 8, Color("c4202a"), {"kind": "label", "align": 1, "rot": -0.04})
		Ink.letter(self, xf * Vector2(0, 11), dr, 13, Ink.INK, {"kind": "body", "align": 1, "rot": -0.04, "skew": 0.1})
	if tt < 0.06:
		draw_rect(Rect2(0, 0, 640, 360), Color(1, 1, 1, 0.8))


func _draw_result() -> void:
	var t := floorf(_t * 24.0) / 24.0
	var stats: Dictionary = _p["stats"]
	var won: bool = _p["won"]
	var grade: String = _p["grade"]
	var bgc := Color("1d1730") if won else Color("2a1218")
	draw_rect(Rect2(0, 0, 640, 360), bgc)
	Ink.halftone(self, Rect2(0, 0, 640, 360), Color(1, 1, 1, 0.07), 8.0, 0.4)
	Ink.speed_lines(self, Vector2(320, 180), 200.0, 520.0, 36, Color(1, 1, 1, 0.05), 9, 5.0)
	var pin := 1.0 - pow(1.0 - clampf(t / 0.3, 0.0, 1.0), 3.0)
	var card := Transform2D(-0.035, Vector2(320, 178 + (1.0 - pin) * 380.0)).scaled_local(Vector2(KS, KS))  # fills the page
	var cr := Rect2(-205, -142, 410, 284)
	var cp := PackedVector2Array()
	for q in Ink._rrect_pts(cr, 3.0, 1):
		cp.append(card * q)
	var shp := PackedVector2Array()
	for q in cp:
		shp.append(q + Vector2(6, 7))
	draw_colored_polygon(shp, Color(0, 0, 0, 0.45))
	Ink.poly(self, cp, Ink.PAPER, 2.5)
	# ruled lines + margin
	for i in 12:
		var y := -90.0 + i * 20.0
		draw_line(card * Vector2(-203, y), card * Vector2(203, y), Color(0.45, 0.62, 0.85, 0.35), 1.0, true)
	draw_line(card * Vector2(-182, -108), card * Vector2(-182, 140), Color(0.9, 0.3, 0.3, 0.5), 1.4, true)
	# header
	var hdr := PackedVector2Array()
	for q in [Vector2(-205, -142), Vector2(205, -142), Vector2(205, -100), Vector2(-205, -100)]:
		hdr.append(card * q)
	Ink._fill(self, hdr, Color("241c33"))
	Ink.letter(self, card * Vector2(0, -116), "REPORT CARD", 26*KS, GOLD, {"kind": "display", "align": 1, "rot": -0.035, "outline": 0.0, "skew": 0.12})
	Ink.letter(self, card * Vector2(0, -103), "ELEVENTH GRADE  -  SECTION B", 9*KS, Color("c9c2d8"), {"kind": "label", "align": 1, "rot": -0.035})
	# THE COUNT (story fights only; Game.story_count* may not exist in free play / older builds)
	if Game.has_method("story_count") and Game.mode == "story":
		var c0: int = Game.story_count()
		var c1: int = c0  # static, so the card never spoils the scene that follows; only the attendance bosses (COUNTS key) animate down
		var Cn = load("res://scripts/story/campaign.gd")
		if Game.has_method("story_count_after_fight") and Cn.COUNTS.has(Cn.step_key(clampi(int(Game.state["step"]), 0, Cn.STEPS.size() - 1))):
			c1 = Game.story_count_after_fight()
		var ck := clampf((t - 2.4) / 0.8, 0.0, 1.0)
		var cn := roundi(lerpf(c0, c1, ck))
		var ccol := Color("ff8a7a") if (cn < c0 and ck > 0.0) else GOLD
		Ink.letter(self, card * Vector2(196, -112), "PRESENT %d" % cn, 12 * KS, ccol, {"kind": "label", "align": 2, "rot": -0.035})
	# rows
	var tm := float(stats.get("time", 0.0))
	var rows := [
		["TIME TAKEN", "%d SEC" % int(tm), tm <= 45.0],
		["DAMAGE TAKEN", "%d" % int(stats.get("dmg_taken", 0)), float(stats.get("dmg_taken", 0)) < 300.0],
		["MAX COMBO", "%d HITS" % int(stats.get("max_combo", 0)), int(stats.get("max_combo", 0)) >= 5],
	]
	for i in rows.size():
		var ts := 0.3 + i * 0.28
		if t < ts:
			continue
		var y := -70.0 + i * 38.0
		var kk := clampf((t - ts) / 0.15, 0.0, 1.0)
		var xo := (1.0 - kk) * -60.0
		Ink.letter(self, card * Vector2(-168 + xo, y), rows[i][0], 16*KS, Ink.INK, {"kind": "body", "rot": -0.035, "scale": 1.0})
		var lw := Ink.text_w(rows[i][0], 16, "body")
		for d in range(0, 11):
			Ink.dot(self, card * Vector2(-168 + lw + 8 + d * 7.0, y - 2), 0.9, Color(Ink.INK, 0.55 * kk))
		Ink.letter(self, card * Vector2(10 + xo * 0.3, y + 1), rows[i][1], 20*KS, Ink.INK, {"kind": "label", "align": 2, "rot": -0.035, "skew": 0.1})
		if kk >= 1.0:
			var ok: bool = rows[i][2]
			var mk := card * Vector2(26, y - 7)
			if ok:
				Ink.stroke(self, [mk + Vector2(-6, 0), mk + Vector2(-2, 5), mk + Vector2(7, -7)], 3.5, 2.0, Color("2fa84a"))
			else:
				Ink.stroke(self, [mk + Vector2(-5, -5), mk + Vector2(5, 5)], 3.0, 2.0, RED)
				Ink.stroke(self, [mk + Vector2(5, -5), mk + Vector2(-5, 5)], 3.0, 2.0, RED)
	# grade stamp
	if t >= 1.35:
		var gk := clampf((t - 1.35) / 0.2, 0.0, 1.0)
		var sc := 1.0 + (1.0 - gk) * 2.2
		var gc := card * Vector2(138, -26)
		var gcol := RED if grade in ["F", "D"] else (Color("2fa84a") if grade in ["A+", "A"] else Color("d9772a"))
		Ink.ring(self, gc, 50.0 * sc * KS, 5.0 * sc * KS, Color(gcol, gk), 0.0)
		Ink.ring(self, gc, 41.0 * sc * KS, 1.8 * sc * KS, Color(gcol, gk), 0.0)
		Ink.dot(self, gc, 38.0 * sc * KS, Color(gcol, 0.08 * gk))
		Ink.letter(self, gc + Vector2(0, 24.0 * sc * KS), grade, 80*KS, Color(gcol, gk), {"kind": "display", "align": 1, "rot": -0.18, "scale": sc, "outline": 0.0})
		Ink.letter(self, gc + Vector2(0, -56.0 * sc * KS), "GRADE", 11*KS, Color(gcol, gk), {"kind": "label", "align": 1, "rot": -0.035})
	# remarks (handwriting), then marks / coins / level-ups
	if t >= 1.9:
		var rk := clampf((t - 1.9) / 0.5, 0.0, 1.0)
		var rot := -0.035
		draw_line(card * Vector2(-190, 24), card * Vector2(196, 24), Color(Ink.INK, 0.5), 1.5, true)
		Ink.letter(self, card * Vector2(-168, 44), "REMARKS:", 16*KS, RED, {"kind": "label", "rot": rot, "skew": 0.1})
		var words: PackedStringArray = str(_p["remark"]).split(" ")
		var line := ""
		var ly := 64.0
		var shown := int(ceil(words.size() * rk))
		for wi in shown:
			var tryl: String = line + (" " if line != "" else "") + words[wi]
			if Ink.text_w(tryl, 15, "body") > 350.0:
				Ink.letter(self, card * Vector2(-168, ly), line, 15*KS, Color("c4202a"), {"kind": "body", "rot": rot, "skew": 0.12})
				line = words[wi]
				ly += 18.0
			else:
				line = tryl
		Ink.letter(self, card * Vector2(-168, ly), line, 15*KS, Color("c4202a"), {"kind": "body", "rot": rot, "skew": 0.12})
		var aw: Dictionary = _p.get("award", {})
		if t >= 2.4 and not aw.is_empty() and bool(_p["won"]):
			draw_line(card * Vector2(-190, 98), card * Vector2(196, 98), Color(Ink.INK, 0.5), 1.5, true)
			Ink.letter(self, card * Vector2(-168, 118), "+%d MARKS" % int(aw.get("marks", 0)), 18*KS, Color("2a7a3a"), {"kind": "display", "rot": rot, "skew": 0.1})
			var coin := Sprites.image("res://assets/props/coin.png")
			var cp2 := card * Vector2(-56, 111)
			if coin != null:
				draw_texture_rect(coin, Rect2(cp2 - Vector2(8, 8) * KS, Vector2(16, 16) * KS), false)
			Ink.letter(self, card * Vector2(-44, 118), "+%d COINS" % int(aw.get("coins", 0)), 18*KS, Color("b07a10"), {"kind": "display", "rot": rot, "skew": 0.1})
			var ups: Array = aw.get("level_ups", [])
			if not ups.is_empty():
				var names := []
				for u in ups:
					names.append("%s %s" % [str(Game.NAMES.get(u, u)), Game.grade_of(str(u))])
				var lt := "LEVEL UP! " + " ".join(names)
				var lw2 := (Ink.text_w(lt, 12, "label") + 20.0) * KS
				var lc := card * Vector2(128, 113)
				var strip := PackedVector2Array([lc + Vector2(-lw2 * 0.5 + 6, -9 * KS), lc + Vector2(lw2 * 0.5 + 6, -9 * KS), lc + Vector2(lw2 * 0.5 - 6, 7 * KS), lc + Vector2(-lw2 * 0.5 - 6, 7 * KS)])
				Ink.poly(self, strip, Ink.INK, 1.5, RED)
				Ink.letter(self, lc + Vector2(0, 5 * KS), lt, 11*KS, Color.WHITE, {"kind": "label", "align": 1, "rot": rot})
	if _settled and int(_t * 2.5) % 2 == 0:
		_txt(Vector2(320, 352), "PRESS J", 14, Color.WHITE, "label", 1, 3.5, {"skew": 0.12})
