extends RefCounted
## Sprite-backed character renderer (REVAMP_PLAN §1, v2.1). `const Rig = preload("res://scripts/art/rig.gd")`.
## Held key poses stepped at 12 fps + subtle procedural life. Scale 1 = 50 logical units for a 440 px sprite.
## Callers should set `texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS` on the node that draws
## (draw() does it automatically when the node still inherits the default).

const Sprites = preload("res://scripts/art/sprites.gd")
const Looks = preload("res://scripts/art/looks.gd")
const Ink = preload("res://scripts/art/ink.gd")

static var light := {"shadow": Color("2b2350"), "rim": Color("fff1c9"), "key_dir": 1}

const UPP := 50.0 / 440.0
const STEP := 1.0 / 12.0
## anim -> [strike frame, wind frame ("" = none: idle pulled back)]
const ATTACKS := {
	"punch": ["jab", ""], "cross": ["heavy", "heavy_wind"], "hook": ["heavy", "heavy_wind"], "swing": ["heavy", "heavy_wind"],
	"overhead": ["heavy", "heavy_wind"], "uppercut": ["launcher", "crouch"], "kick": ["jab", ""], "kick_high": ["heavy", "heavy_wind"],
	"kick_low": ["low", ""], "sweep": ["sweep", "crouch"], "slide": ["sweep", ""], "stab": ["heavy", ""], "headbutt": ["jab", ""],
	"belly": ["jab", ""], "shoulder": ["jab", ""], "spin": ["heavy", "heavy_wind"], "cast": ["sp1", "sp1_wind"],
	"throw_item": ["sp1", "sp1_wind"], "palm": ["sp1", "sp1_wind"], "air_punch": ["air_light", ""], "air_kick": ["air_heavy", ""],
	"air_slam": ["air_heavy", ""], "grab": ["grab", ""],
}
const POSE_FRAME := {
	"idle": "idle", "run": "run", "dash": "run", "backdash": "backdash", "jump": "jump", "fall": "fall", "airdash": "run",
	"crouch": "crouch", "block": "block", "block_low": "block_low", "hit_high": "hit_high", "hit_low": "hit_low",
	"launched": "launched", "thrown": "launched", "knockdown": "knockdown", "ko": "knockdown", "getup": "getup",
	"frozen": "dizzy", "taunt": "taunt", "win": "win", "lose": "lose", "intro": "intro", "tag_in": "tagin", "tag_out": "jump",
	"sit": "crouch", "hide": "crouch", "eat": "idle", "cast": "sp1_wind", "point": "jab", "cheer": "win", "talk": "idle",
}

var look: Dictionary
var prop := {}
var face := ""

var _id := ""
var _single := ""
var _fname := "idle"
var _off := Vector2.ZERO   # units at scale 1, x = forward
var _rot := 0.0            # radians, positive = lean forward
var _squash := Vector2.ONE
var _breath := false
var _talk := false
var _t := 0.0
var _smear := false
var _frames := {}
var _clock := 0.0
var _trail := PackedVector2Array()
# per-draw transform (set in _setup)
var _co := Vector2.ZERO
var _cf := 1
var _cu := 1.0
var _cr := 0.0
var _csq := Vector2.ONE
var _cfr := {}
var _coff := Vector2.ZERO


func _init(look_ = "generic") -> void:
	look = Looks.get_look(look_)
	_id = str(look.get("id", ""))
	_single = str(look.get("frame", ""))


func set_frames(f: Dictionary) -> void:
	_frames = f


func tick(d: float) -> void:
	_clock += d


func trail(anchor := "hand_f") -> PackedVector2Array:
	return _trail


# ---------------------------------------------------------------- poses
static func _q(t: float) -> float:
	return floorf(t / STEP) * STEP


func _reset(t: float) -> void:
	_t = t
	_off = Vector2.ZERO
	_rot = 0.0
	_squash = Vector2.ONE
	_breath = false
	_talk = false
	_smear = false


func pose(name: String, t: float, opts := {}) -> void:
	_reset(t)
	var tq := _q(t)
	var step := int(tq * 8.0)  # 8 fps cycles
	var f: String = POSE_FRAME.get(name, "idle")
	match name:
		"idle":
			_breath = true
		"talk":
			_breath = true
			_talk = true
		"stand", "stand_talk":  # relaxed, fists down (calm dialogue); falls back to idle where a character has no stand frame
			_breath = true
			f = "stand" if Sprites.has_frame(_id, "stand") else "idle"
			_talk = name == "stand_talk"
		"walk":
			f = "walk%d" % (step % 4 + 1)
			_off.y = -0.5 if step % 2 == 0 else 0.0
		"run", "dash":
			_off.y = -0.8 if int(tq * 12.0) % 2 == 0 else 0.0
			_rot = 0.07
		"backdash":
			_rot = -0.06
		"airdash":
			_rot = 0.3
		"launched", "thrown":
			_rot = -minf(tq, 0.5) * 0.6
		"knockdown", "ko":
			if t < 0.1:
				_squash = Vector2(1.08, 0.9)
		"frozen":
			_rot = [0.0, 0.05, 0.0, -0.05][int(tq * 6.0) % 4]
			_off.x = [0.0, 0.8, 0.0, -0.8][int(tq * 6.0) % 4]
		"throw":
			f = "grab" if t < 0.25 else "toss"
		"win", "cheer":
			_off.y = -1.0 if int(tq * 6.0) % 2 == 0 else 0.0
		"taunt":
			_breath = true
		"tag_in":
			_rot = 0.1
	if _single != "":
		f = "idle"
		_breath = name == "idle" or name == "talk"
		if name in ["walk", "run", "dash"]:
			_rot = [0.06, 0.0, -0.06, 0.0][int(tq * 8.0) % 4]
			_off.y = -0.8 if int(tq * 8.0) % 2 == 0 else 0.0
	_fname = f


## anim: see ATTACKS. phase "startup"|"active"|"recovery", k 0..1 within the phase, phase_t = seconds since the phase began.
func attack(anim: String, phase: String, k: float, target := Vector2.INF, phase_t := -1.0, frames := {}) -> void:
	_reset(k)
	var fr: Array = ATTACKS.get(anim, ["jab", ""])
	var f: Dictionary = frames if not frames.is_empty() else _frames
	var strike: String = str(f.get("strike", fr[0]))
	var wind: String = str(f.get("wind", fr[1]))
	var has_wind: bool = wind != "" and _single == "" and Sprites.has_frame(_id, wind)
	if _single != "":
		strike = "idle"
		has_wind = false
	var kq := floorf(clampf(k, 0.0, 1.0) * 4.0) / 4.0
	match phase:
		"startup":
			if has_wind:
				_fname = wind
			else:
				_fname = "idle"
				_off.x = -2.0 * minf(1.0, kq * 2.0 + 0.25)
				_squash = Vector2(1.03, 0.96)
		"active":
			_fname = strike
			var early: bool = phase_t <= 0.034 if phase_t >= 0.0 else k < 0.2
			if early:
				_smear = true
				_squash = Vector2(1.12, 1.0)
				_off.x = 3.0
		_:
			if k < 0.35:
				_fname = strike
			else:
				_fname = "idle"
				if k < 0.7:
					_off.x = 1.5
					_squash = Vector2(0.98, 1.02)
				else:
					_breath = true
	if _single != "":
		_fname = "idle"


# ---------------------------------------------------------------- drawing
func _fr(name: String) -> Dictionary:
	return Sprites.frame(_id, _single if _single != "" else name)


func _setup(origin: Vector2, facing: int, scale: float, opts: Dictionary, fr: Dictionary) -> void:
	_co = origin
	_cf = -1 if facing < 0 else 1
	var s: float = scale * float(look.get("scale", 1.0))
	_cu = UPP * s
	_cr = float(opts.get("rot", 0.0))
	_csq = _squash * (opts.get("squash", Vector2.ONE) as Vector2)
	_coff = Vector2(_off.x * _cf, _off.y) * scale
	_cfr = fr


## sprite pixel -> canvas
func _pt(px: float, py: float, lean := 0.0) -> Vector2:
	var rel := Vector2(px - float(_cfr["ax"]), py - float(_cfr["ay"]))
	rel *= _csq
	rel = rel.rotated(_rot + lean)
	rel.x *= _cf
	if _cr != 0.0:
		rel = rel.rotated(_cr)
	return _co + _coff + rel * _cu


func _lattice(fr: Dictionary) -> PackedVector2Array:
	var w: float = fr["w"]
	var h: float = fr["h"]
	var ay: float = fr["ay"]
	var b := 0.0
	if _breath:
		b = sin(_q(_t) * TAU / 2.4)
	var talk := 0.0
	if _talk:
		talk = [0.0, 1.0, 0.0, -0.5][int(_q(_t) * 6.0) % 4]
	var out := PackedVector2Array()
	for j in 5:
		var py: float = h * j / 4.0
		var wt: float = clampf((ay - py) / maxf(ay, 1.0), 0.0, 1.0)  # 0 at feet, 1 at the top
		for i in 3:
			var px: float = w * i / 2.0
			var rel_y: float = py - ay
			var ny: float = ay + rel_y * (1.0 + 0.012 * b) - talk * wt * wt * 4.0
			var nx: float = px + (b * 0.4 + talk * 0.3) * wt * wt / UPP
			out.append(_pt(nx, ny))
	return out


# 3x5 lattice -> 8 quads -> 16 triangles in ONE canvas call (was 8 draw_polygon calls with 3 fresh arrays each)
static var _IDX := PackedInt32Array()
static var _UV := PackedVector2Array()
static var _COL := PackedColorArray()


static func _mesh_consts() -> void:
	for j in 4:
		for i in 2:
			var a := j * 3 + i
			_IDX.append_array(PackedInt32Array([a, a + 1, a + 4, a, a + 4, a + 3]))
	for j in 5:
		for i in 3:
			_UV.append(Vector2(i / 2.0, j / 4.0))
	_COL.resize(15)


func _draw_mesh(c: CanvasItem, tex: Texture2D, fr: Dictionary, col: Color) -> void:
	if _IDX.is_empty():
		_mesh_consts()
	_COL.fill(col)
	RenderingServer.canvas_item_add_triangle_array(c.get_canvas_item(), _IDX, _lattice(fr), _COL, _UV, PackedInt32Array(),
		PackedFloat32Array(), tex.get_rid())


static func _ellipse(c: CanvasItem, p: Vector2, rx: float, ry: float, col: Color) -> void:
	Ink.oval(c, p, rx, ry, col)


func _anchor(px: float, py: float) -> Vector2:
	return _pt(px, py)


func draw(c: CanvasItem, origin: Vector2, facing: int, scale := 1.0, opts := {}) -> Dictionary:
	var fr := _fr(_fname)
	_setup(origin, facing, scale, opts, fr)
	var out := {"frame": _fname, "smear": _smear}
	if fr.is_empty():  # no art at all: plain placeholder so nothing errors
		var u := scale * 1.0
		var r := Rect2(origin.x - 8 * u, origin.y - 48 * u, 16 * u, 48 * u)
		c.draw_rect(r, Color("8a8aa0"))
		c.draw_rect(r, Color("17121f"), false, 1.0)
		for k in ["hand_f", "hand_b", "weapon_tip"]:
			out[k] = origin + Vector2(10 * _cf * u, -28 * u)
		for k in ["foot_f", "foot_b", "hip"]:
			out[k] = origin
		for k in ["head", "mouth", "top"]:
			out[k] = origin + Vector2(0, -46 * u)
		out["chest"] = origin + Vector2(0, -34 * u)
		out["bounds"] = r
		return out
	if c.texture_filter == CanvasItem.TEXTURE_FILTER_PARENT_NODE:
		c.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var alpha: float = float(opts.get("alpha", 1.0))
	var tint: Color = look.get("tint", Color.WHITE) * (opts.get("tint", Color.WHITE) as Color)
	tint.a *= alpha
	if opts.get("shadow", true):
		var rx: float = clampf(float(fr["w"]) * 0.3 * _cu, 6.0, 60.0)
		var gy: float = origin.y
		var sa := 0.3
		if opts.has("ground_y"):
			gy = float(opts["ground_y"])
			var hgt: float = maxf(0.0, gy - origin.y)
			var k: float = 1.0 / (1.0 + hgt / (60.0 * scale))
			rx *= k
			sa *= k
		_ellipse(c, Vector2(origin.x, gy), rx, rx * 0.22, Color(0.05, 0.03, 0.12, sa * alpha))
	_draw_mesh(c, fr["tex"], fr, tint)
	var fl: float = float(opts.get("flash", 0.0))
	if fl > 0.0:
		var st := Sprites.silhouette(_id, str(fr["name"]))
		if st != null:
			_draw_mesh(c, st, fr, Color(1, 1, 1, fl * alpha))
	# anchors
	var rc: Rect2i = fr["rect"]
	var cx: float = rc.position.x + rc.size.x * 0.5
	var hx: float = lerpf(float(fr["ax"]), cx, 0.5)
	var hand_px: Vector2 = fr["hand"] if fr["hand"] != null else fr["front"]
	var hand := _pt(hand_px.x, hand_px.y)
	out["hand_f"] = hand
	out["weapon_tip"] = hand
	out["hand_b"] = _pt(rc.position.x + rc.size.x * 0.2, rc.position.y + rc.size.y * 0.5)
	out["top"] = _pt(cx, rc.position.y)
	out["head"] = _pt(hx, rc.position.y + rc.size.y * 0.08)
	out["mouth"] = _pt(hx + rc.size.x * 0.1, rc.position.y + rc.size.y * 0.13)
	out["chest"] = _pt(hx, rc.position.y + rc.size.y * 0.3)
	out["hip"] = _pt(float(fr["ax"]), rc.position.y + rc.size.y * 0.55)
	out["foot_f"] = _pt(float(fr["ax"]) + rc.size.x * 0.15, float(fr["ay"]))
	out["foot_b"] = _pt(float(fr["ax"]) - rc.size.x * 0.15, float(fr["ay"]))
	var b := Rect2(_pt(rc.position.x, rc.position.y), Vector2.ZERO)
	for p in [_pt(rc.end.x, rc.position.y), _pt(rc.end.x, rc.end.y), _pt(rc.position.x, rc.end.y)]:
		b = b.expand(p)
	out["bounds"] = b
	_trail.append(hand)
	if _trail.size() > 4:
		_trail.remove_at(0)
	return out


func draw_silhouette(c: CanvasItem, origin: Vector2, facing: int, scale: float, col: Color) -> void:
	var fr := _fr(_fname)
	if fr.is_empty():
		return
	_setup(origin, facing, scale, {}, fr)
	if c.texture_filter == CanvasItem.TEXTURE_FILTER_PARENT_NODE:
		c.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var st := Sprites.silhouette(_id, str(fr["name"]))
	if st != null:
		_draw_mesh(c, st, fr, col)


## center = middle of the bust (bottom-centre of opts.rect when given). Height defaults to 100 units * scale.
## opts: rect (Rect2, cover-fit, bottom-centre anchored; caller clips), contain (bool), tint, alpha.
func draw_bust(c: CanvasItem, center: Vector2, facing: int, scale := 1.0, face_ := "", opts := {}) -> void:
	var cid: String = _id
	var tex: Texture2D = Sprites.bust(cid, face_ if face_ != "" else face)
	var src := Rect2(0, 0, 1, 1)  # uv rect
	var sz := Vector2.ZERO
	if tex != null:
		sz = tex.get_size()
	else:
		var fr := Sprites.frame(cid, "idle") if _single == "" else _fr("idle")
		if fr.is_empty():
			return
		tex = fr["tex"]
		sz = Vector2(fr["w"], fr["h"] * 0.45)
		src = Rect2(0, 0, 1, 0.45)
	if c.texture_filter == CanvasItem.TEXTURE_FILTER_PARENT_NODE:
		c.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var col: Color = look.get("tint", Color.WHITE) * (opts.get("tint", Color.WHITE) as Color)
	col.a *= float(opts.get("alpha", 1.0))
	var size: Vector2
	var bottom_c: Vector2
	if opts.has("rect"):
		var r: Rect2 = opts["rect"]
		var k: float = minf(r.size.x / sz.x, r.size.y / sz.y) if opts.get("contain", false) else maxf(r.size.x / sz.x, r.size.y / sz.y)
		size = sz * k
		bottom_c = Vector2(r.position.x + r.size.x * 0.5, r.end.y)
	else:
		var k: float = 100.0 * scale / sz.y
		size = sz * k
		bottom_c = center + Vector2(0, size.y * 0.5)
	var f := -1.0 if facing < 0 else 1.0
	var x0 := bottom_c.x - size.x * 0.5 * f
	var x1 := bottom_c.x + size.x * 0.5 * f
	var y0 := bottom_c.y - size.y
	var pts := PackedVector2Array([Vector2(x0, y0), Vector2(x1, y0), Vector2(x1, bottom_c.y), Vector2(x0, bottom_c.y)])
	var uv := PackedVector2Array([src.position, Vector2(src.end.x, src.position.y), src.end, Vector2(src.position.x, src.end.y)])
	c.draw_polygon(pts, PackedColorArray([col, col, col, col]), uv, tex)
