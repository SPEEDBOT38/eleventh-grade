extends "res://scripts/fight/mobs/mob_base.gd"
## Shared kit for the six rivals (NOT a kit id): normals table, throw, tag-in, voice, perk, fx helpers, hitbox debug.
## Subclass fills N = {jab, heavy, low, launcher, air_light, air_heavy: [name, Rect2, extra?]} in _init and overrides
## choose_move for specials (call normals() first), super_move, assist, ai_moves and tick(d).

var N := {}
var taunt_lines: Array = ["Hehe."]
var tag_line := ""
var tag_name := "ENTRY"
var tag_box := Rect2(-6, -44, 44, 40)
var throw_name := "THROW"
var perk_text := ""
var perk := false
var rival_dmg := 1.2  ## rivals are real fights: flat damage multiplier (tuned vs equal-level CPU)
var _tuned := false


func _m(a: Dictionary, b: Dictionary) -> Dictionary:
	a.merge(b, true)
	return a


func normals(btn: String, dir: String, air: bool):
	var k := ""
	match btn:
		"light":
			k = "air_light" if air else ("low" if dir == "d" else "jab")
		"heavy":
			k = "air_heavy" if air else ("launcher" if dir == "u" else "heavy")
		_:
			return null
	var n: Array = N[k]
	var hb: Rect2 = n[1]
	var x: Dictionary = n[2] if n.size() > 2 else {}
	match k:
		"jab":
			return mk(n[0], 0.08, 0.05, 0.17, 34, hb, Vector2(90, 0), 0.28, 1, _m({"anim": "punch", "frames": {"strike": "jab"}}, x))
		"low":
			return mk(n[0], 0.1, 0.05, 0.2, 34, hb, Vector2(80, 0), 0.28, 1, _m({"guard": "low", "pose": "low", "anim": "kick_low", "frames": {"strike": "low"}}, x))
		"heavy":
			return mk(n[0], 0.2, 0.08, 0.3, 82, hb, Vector2(230, -80), 0.45, 2, _m({"anim": "swing", "frames": {"wind": "heavy_wind", "strike": "heavy"}}, x))
		"launcher":
			return mk(n[0], 0.17, 0.08, 0.32, 66, hb, Vector2(40, -430), 0.6, 2, _m({"launch": true, "knockdown": true, "anim": "uppercut", "frames": {"wind": "crouch", "strike": "launcher"}}, x))
		"air_light":
			return mk(n[0], 0.08, 0.1, 0.12, 30, hb, Vector2(90, 40), 0.3, 1, _m({"anim": "air_punch", "frames": {"strike": "air_light"}}, x))
	return mk(n[0], 0.12, 0.1, 0.2, 75, hb, Vector2(120, 200), 0.4, 2, _m({"anim": "air_slam", "guard": "high", "frames": {"strike": "air_heavy"}}, x))


func throw_move(back: bool):
	return mk(throw_name + (" (BACK)" if back else ""), 5.0 / 60.0, 0.05, 0.45, 85.0, Rect2(-2, -40, 44, 38), Vector2(150, -200), 0.6, 2,
		{"throw": true, "unblockable": true, "knockdown": true, "hard": true, "back": back, "anim": "grab", "frames": {"wind": "heavy_wind", "strike": "heavy"}})


func tag_in_move():
	return mk(tag_name, 0.0, 0.12, 0.2, 50, tag_box, Vector2(200, -80), 0.4, 2,
		{"anim": "air_kick", "frames": {"strike": "tagin"}, "on_active_start": func(): _tag_fx()})


func _tag_fx() -> void:
	if tag_line != "":
		say(tag_line, 1.6)
	if arena:
		arena.popup(display_name + "!", position + Vector2(0, -80), color)


func taunt_move() -> Dictionary:
	return mk("TAUNT", 0.1, 0.0, 0.6, 0, Rect2(), Vector2.ZERO, 0, 0, {"on_start": func():
		arena.taunt(self)
		say(taunt_lines.pick_random(), 2.2)})


func mob_process(d: float) -> void:
	if arena == null:
		return
	if not _tuned:
		_tuned = true
		dmg_bonus *= rival_dmg
	if not perk and Game.has_method("char_level") and Game.char_level(id) >= 8:
		perk = true
		if perk_text != "":
			arena.popup(perk_text, position + Vector2(0, -90), color)
	tick(d)


func tick(_d: float) -> void: pass


# ------------------------------------------------------------------ helpers
func world_off(wp: Vector2) -> Vector2:
	return Vector2((wp.x - position.x) * facing, wp.y - position.y) / unit


## Texture-drawing callable for projectiles (props). spin 0 = follow velocity (+off radians).
func prop_fn(pname: String, w: float, h: float, spin := 0.0, off := 0.0) -> Callable:
	return func(p):
		var tex := Sprites.image("res://assets/props/%s.png" % pname)
		if tex == null:
			return
		p.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		var ang: float = p.t * spin if spin != 0.0 else p.vel.angle() + off
		p.draw_set_transform(Vector2.ZERO, ang, Vector2.ONE)
		p.draw_texture_rect(tex, Rect2(-w / 2.0, -h / 2.0, w, h), false)
		p.draw_set_transform(Vector2.ZERO)


## Animated fx sheet (assets/fx/<kind>_1..8.png) on twos, world space, centred on pos.
func fx_sheet(pos: Vector2, kind := "explosion", w := 64.0, life := 0.5) -> void:
	if arena == null:
		return
	arena.add_fx({"life": life, "pos": pos, "draw": func(c, e, k):
		var tex := Sprites.image("res://assets/fx/%s_%d.png" % [kind, mini(8, 1 + int(k * 4.0) * 2)])
		if tex == null:
			return
		c.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		var s := tex.get_size()
		var h := w * s.y / s.x
		c.draw_texture_rect(tex, Rect2(e["pos"].x - w / 2.0, e["pos"].y - h / 2.0, w, h), false)})


## A prop image that floats up and fades (snack, answer sheet...).
func fx_prop(pos: Vector2, pname: String, w: float, life := 0.8, rise := 24.0) -> void:
	if arena == null:
		return
	arena.add_fx({"life": life, "pos": pos, "draw": func(c, e, k):
		var tex := Sprites.image("res://assets/props/%s.png" % pname)
		if tex == null:
			return
		c.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		var s := tex.get_size()
		var h := w * s.y / s.x
		c.draw_texture_rect(tex, Rect2(e["pos"].x - w / 2.0, e["pos"].y - h / 2.0 - rise * k, w, h), false, Color(1, 1, 1, 1.0 - k * k))})


## Area blast with explosion art. src = projectile (for knockback direction) or null.
func blast(pos: Vector2, dmg: float, rad := 52.0, src = null, bname := "BLAST", kd := true) -> void:
	if arena == null:
		return
	fx_sheet(pos + Vector2(0, -6), "explosion", rad * 1.5)
	arena.fx.ring(pos, Color("ffb040"))
	arena.shake_screen(2.0 + dmg / 30.0)
	Sfx.play("blast", -4.0)
	arena.dust(Vector2(pos.x, arena.FLOOR_Y), 4)
	for e in arena.enemies_of(self):
		if e.hittable() and absf(e.position.x - pos.x) < rad and absf(e.position.y - e.body.y * 0.5 - pos.y) < rad + 16.0:
			arena.apply_hit(self, e, {"name": bname, "dmg": dmg, "kb": Vector2(190, -250 if kd else -90), "hitstun": 0.5, "tier": 2, "knockdown": kd}, e.position + Vector2(0, -e.body.y * 0.5), src)


## Ghost afterimage of this fighter in a given frame (decoys, clones).
func ghost_at(pos: Vector2, fc: int, frame: String, col: Color, life := 0.5) -> void:
	if arena == null or arena.fx_back == null:
		return
	var g := Rig.new(get_rig().look)
	g._fname = frame
	var u := unit * draw_scale
	arena.fx_back.ghost(func(c, cl, _k): g.draw_silhouette(c, pos, fc, u, Color(cl.r, cl.g, cl.b, cl.a * 0.7)), life, col)
