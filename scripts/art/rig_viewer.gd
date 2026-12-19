extends Node2D
## Rig review screen. Run: --scene=res://scripts/art/rig_viewer.gd --page=lineup|frames|anim|strip|busts|kid [--look=ID --anim=NAME --t=SEC --phase=P --k=K]
## No --t on anim = live loop. No --page = live cycling of every anim on --look (default: first character found).
const Ink = preload("res://scripts/art/ink.gd")
const Art = preload("res://scripts/art/art.gd")
const Rig = preload("res://scripts/art/rig.gd")
const Looks = preload("res://scripts/art/looks.gd")
const Sprites = preload("res://scripts/art/sprites.gd")
const POSES := ["idle", "walk", "run", "backdash", "jump", "fall", "airdash", "crouch", "block", "block_low", "hit_high", "hit_low",
	"launched", "knockdown", "getup", "frozen", "taunt", "win", "lose", "intro", "tag_in", "throw", "talk"]
var params := {}
var page := ""
var look_id := ""
var t := 0.0
var rigs := {}


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	page = str(Game.cli.get("page", "live"))
	look_id = str(Game.cli.get("look", ""))
	if look_id == "":
		var ids := _chars()
		look_id = ids[0] if not ids.is_empty() else "_pilot"


func _process(d: float) -> void:
	t += d
	queue_redraw()


func _chars() -> Array:
	var out: Array = []
	for d in DirAccess.get_directories_at("res://assets/chars"):
		if Sprites.has_char(d):
			out.append(d)
	out.sort()
	return out


func _rig(id: String) -> Rig:
	if not rigs.has(id):
		rigs[id] = Rig.new(id)
	return rigs[id]


func _label(s: String, p: Vector2, sz := 7) -> void:
	Ink.letter(self, p, s, sz, Color("fff1c9"), {"kind": "body", "align": 1, "outline": 2})


func _bg() -> void:
	Ink.gradient_rect(self, Rect2(0, 0, 640, 360), Color("6f7fa0"), Color("8f8a8c"))
	draw_rect(Rect2(0, 250, 640, 110), Color("7a5f4c"))


func _cross(p: Vector2, col := Color("ff2040")) -> void:
	draw_line(p + Vector2(-3, 0), p + Vector2(3, 0), col, 0.7)
	draw_line(p + Vector2(0, -3), p + Vector2(0, 3), col, 0.7)


func _draw() -> void:
	_bg()
	match page:
		"lineup": _lineup()
		"frames": _frames()
		"anim": _anim()
		"strip": _strip()
		"busts": _busts()
		"kid": _kid()
		_: _live()


func _lineup() -> void:
	var ids := _chars()
	var n: int = maxi(ids.size(), 1)
	var per: int = mini(n, 10)
	var rows: int = ceili(float(n) / per)
	var sp: float = 640.0 / per
	for i in ids.size():
		var r: Rig = _rig(ids[i])
		r.pose("idle", t)
		var cx: float = sp * (i % per + 0.5)
		var y: float = 150.0 + (i / per) * 0 + 0.0
		r.draw(self, Vector2(cx, y), 1, 1.3)
		_label(ids[i], Vector2(cx, y + 12))
		r.draw_silhouette(self, Vector2(cx, 300), 1, 0.9, Color("17121f"))
	Ink.letter(self, Vector2(6, 12), "LINEUP %d chars" % ids.size(), 9, Color("ffd24a"), {"outline": 2})
	_floor_line(150.0)


func _floor_line(y: float) -> void:
	draw_line(Vector2(0, y), Vector2(640, y), Color(0, 0, 0, 0.25), 1.0)


func _frames() -> void:
	var names := Sprites.frame_names(look_id)
	var cols := 8
	var cw := 640.0 / cols
	var ch := 360.0 / maxi(ceili(names.size() / float(cols)), 4)
	for i in names.size():
		var fr := Sprites.frame(look_id, names[i])
		var x := cw * (i % cols + 0.5)
		var y := ch * (i / cols + 1) - 14
		var r: Rig = _rig(look_id)
		r.pose("idle", 0.0)
		r._fname = names[i]
		r._breath = false
		r.draw(self, Vector2(x, y), 1, 0.85, {"shadow": false})
		_cross(Vector2(x, y))
		if not fr.is_empty() and fr["hand"] != null:
			_cross(r._pt(fr["hand"].x, fr["hand"].y), Color("2060ff"))
		_label(names[i], Vector2(x, y + 9), 6)
	Ink.letter(self, Vector2(4, 9), "FRAMES: " + look_id, 8, Color("ffd24a"), {"outline": 2})


func _is_attack(a: String) -> bool:
	return Rig.ATTACKS.has(a)


func _sample(r: Rig, anim: String, tt: float, phase := "active", k := 0.5, pt := -1.0) -> void:
	if _is_attack(anim):
		r.attack(anim, phase, k, Vector2.INF, pt)
	else:
		r.pose(anim, tt)


func _show(r: Rig, o: Vector2, f: int, sc: float, anchors := true) -> Dictionary:
	var a := r.draw(self, o, f, sc)
	if anchors:
		for kname in ["hand_f", "head", "chest", "hip", "foot_f"]:
			_cross(a[kname])
		draw_rect(a["bounds"], Color(1, 1, 0, 0.35), false, 0.6)
	return a


func _anim() -> void:
	var anim := str(Game.cli.get("anim", "idle"))
	var r := _rig(look_id)
	var tt := float(Game.cli.get("t", fmod(t, 2.0)))
	_sample(r, anim, tt, str(Game.cli.get("phase", "active")), float(Game.cli.get("k", 0.5)), float(Game.cli.get("pt", -1.0)))
	var a := _show(r, Vector2(320, 300), 1, 4.0)
	_floor_line(300)
	_label("%s  %s  t=%.2f  frame=%s smear=%s" % [look_id, anim, tt, a["frame"], a["smear"]], Vector2(320, 14), 8)


func _strip() -> void:
	var anim := str(Game.cli.get("anim", "walk"))
	var r := _rig(look_id)
	var f := int(Game.cli.get("facing", "1"))
	for i in 8:
		var x := 40.0 + i * 80.0
		var lab := ""
		if _is_attack(anim):
			var s: Array = [["startup", 0.1, -1.0], ["startup", 0.8, -1.0], ["active", 0.0, 0.01], ["active", 0.5, 0.06],
				["recovery", 0.1, -1.0], ["recovery", 0.5, -1.0], ["recovery", 0.8, -1.0], ["recovery", 1.0, -1.0]][i]
			r.attack(anim, s[0], s[1], Vector2.INF, s[2])
			lab = "%s %.1f" % [str(s[0]).left(4), s[1]]
		else:
			var tt := i * float(Game.cli.get("dt", "0.083"))
			r.pose(anim, tt)
			lab = "%.2f" % tt
		var a := r.draw(self, Vector2(x, 240), f, 1.4)
		_cross(a["hand_f"])
		_label(lab + " " + str(a["frame"]), Vector2(x, 256), 6)
	_floor_line(240)
	Ink.letter(self, Vector2(4, 12), "STRIP %s : %s" % [look_id, anim], 8, Color("ffd24a"), {"outline": 2})


func _busts() -> void:
	var ids := _chars()
	var rows: int = maxi(ids.size(), 1)
	var ch := 360.0 / mini(rows, 6)
	for i in ids.size():
		var r := _rig(ids[i])
		var x0 := 4.0 + (i / 6) * 320.0
		for j in 4:
			var e: String = ["neutral", "shout", "hurt", "smug"][j]
			var rc := Rect2(x0 + j * 78, ch * (i % 6) + 2, 74, ch - 4)
			draw_rect(rc, Color("3a3050"))
			r.draw_bust(self, rc.get_center(), 1, 1.0, e, {"rect": rc.grow(-3), "contain": true})
		_label(ids[i], Vector2(x0 + 30, ch * (i % 6) + 10))


func _kid() -> void:
	var poses := ["idle", "walk", "jump", "crouch", "attack", "block", "hit", "ko"]
	var accs: Array = []
	for k in Game.COLORS:
		accs.append(Game.COLORS[k])
	accs.append(Color("336699"))
	accs.append(Color("993366"))
	for i in accs.size():
		for j in poses.size():
			var o := Vector2(40.0 + j * 76.0, 38.0 + i * 36.0)
			Art.kid(self, o, accs[i], 1 if j < 7 else -1, poses[j], t, 0.6)
	for j in poses.size():
		_label(poses[j], Vector2(40.0 + j * 76.0, 354), 6)


func _live() -> void:
	var r := _rig(look_id)
	var all: Array = POSES + Rig.ATTACKS.keys()
	var cyc := 1.6
	var idx := int(t / cyc) % all.size()
	var a: String = all[idx]
	var tt := fmod(t, cyc)
	if _is_attack(a):
		if tt < 0.3:
			r.attack(a, "startup", tt / 0.3)
		elif tt < 0.6:
			r.attack(a, "active", (tt - 0.3) / 0.3, Vector2.INF, tt - 0.3)
		else:
			r.attack(a, "recovery", (tt - 0.6) / 0.6)
	else:
		r.pose(a, tt)
	r.tick(get_process_delta_time())
	_show(r, Vector2(320, 290), 1, 3.5, false)
	_floor_line(290)
	_label("%s : %s" % [look_id, a], Vector2(320, 14), 9)
