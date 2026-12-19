extends "res://scripts/fight/fighter.gd"
## Shared boss scaffolding. Subclass: set stats in _init, override pick_attack() -> move dict, on_phase(n), boss_process(d), draw_body().
## float_y > 0 = hovering boss (no gravity). Attacks go through queue_attack() so cctv_spotter can pre-warn them.

var phase_n := 1
var phase_at: Array = [0.66, 0.33]
var atk_t := 2.2
var atk_gap := Vector2(1.6, 2.6)
var pend = null
var pend_t := 0.0
var float_y := 0.0
var warn_col := Color("ff3030")
var told_intro := false
var done := false
var force_frame := ""  ## kit sets a sprite frame name to override the rig pose (roar, kneel, idle_free...)
var _dbg := {}
var _dbg_n := 0
var flinch_t := 0.0  ## > 0 after a hit while idle: shows hit_high
const UPP_PX := 50.0 / 440.0  ## sprite px -> authored units at draw_scale 1 (authored = px * UPP_PX * draw_scale)
const Ink = preload("res://scripts/art/ink.gd")


## Godot does not chain _init: every boss script calls super() first, or none of this runs.
func _init() -> void:
	is_boss = true
	unit_fixed = true  # every boss was sized at the unit it has now; no snap to 1.0
	ai_range = 70.0


func pick_attack():
	return null


## Kit debug hook for --bossmove=NAME (returns a move dict by name; {} = unknown).
func debug_move(_nm: String) -> Dictionary:
	return {}


## Ink.letter in draw_extra space (keeps the unit scale transform that Ink.letter would otherwise reset).
func ltr(pos: Vector2, text: String, size: float, fill: Color, opts := {}) -> void:
	var o := opts.duplicate()
	o["base"] = Transform2D().scaled(Vector2(unit, unit))
	Ink.letter(self, pos, text, size, fill, o)


## Kit hook: return a frame name to force this tick ("" = normal rig pose). Called from the draw.
func pose_frame() -> String:
	return force_frame


func _pic_extra():
	return [pose_frame(), flinch_t > 0.0]


## Sprite px offset (x forward, y up negative, relative to the frame anchor) -> authored units (what hitboxes/shoot use).
func pxa(x: float, y: float) -> Vector2:
	return Vector2(x, y) * UPP_PX * draw_scale


## Authored Rect2 from a sprite-px box (x0,y0)-(x1,y1) relative to the anchor, x forward.
func pxr(x0: float, y0: float, x1: float, y1: float) -> Rect2:
	var a := pxa(x0, y0)
	var b := pxa(x1, y1)
	return Rect2(Vector2(minf(a.x, b.x), minf(a.y, b.y)), (b - a).abs())


func _draw_rig_body() -> void:
	var r := get_rig()
	var a := anim()
	var opts := {"squash": squash, "flash": clampf(hit_flash / 0.08, 0.0, 1.0) * 0.85}
	if arena:
		opts["ground_y"] = (arena.FLOOR_Y - position.y) / unit
	if state == "bench":
		return
	if a["kind"] == "attack":
		var su: float = move.get("startup", 0.05)
		var ac: float = move.get("active", 0.05)
		var pt := move_t
		if a["phase"] == "active":
			pt = move_t - su
		elif a["phase"] == "recovery":
			pt = move_t - su - ac
		r.attack(str(a["name"]), str(a["phase"]), float(a["k"]), a["target"], pt, move.get("frames", {}))
	else:
		r.pose(str(a["name"]), float(a["t"]))
	var pf := pose_frame()
	if pf == "" and flinch_t > 0.0 and a["kind"] != "attack":
		pf = "hit_high"
	if pf != "" and Sprites.has_frame(r._id, pf):
		r._fname = pf
	if arena and arena.get("impact_t") != null and arena.impact_t > 0.0:
		r.draw_silhouette(_body, Vector2.ZERO, facing, draw_scale, Color(0.05, 0.03, 0.08))
		rig_anchors = r.draw(_body, Vector2.ZERO, facing, draw_scale, {"alpha": 0.0, "shadow": false})
	else:
		rig_anchors = r.draw(_body, Vector2.ZERO, facing, draw_scale, opts)
	_after_draw(r, a)


func take_hit(att, mv: Dictionary, dmg: float, dir: float) -> void:
	super.take_hit(att, mv, dmg, dir)
	if state in ["idle", "walk"] and move == null:
		flinch_t = 0.14


func on_phase(_n: int) -> void: pass
func on_fight_start() -> void: pass
func boss_process(_d: float) -> void: pass


func ai_think(_ai, _arena):
	var held := {}
	var e = enemy()
	if e and float_y <= 0.0 and not done:
		var dx: float = e.position.x - position.x
		if absf(dx) > ai_range:
			held["right" if dx > 0.0 else "left"] = true
	return {"held": held, "pressed": {}}


var _bs_t := -1.0
var _bs_i := 0


## dev: --bossshot=t1,t2,... saves shotpath_N.png at those sim-seconds after the forced move starts (or fight start without --bossmove), then quits.
func _bs_arm() -> void:
	if _bs_t < 0.0 and Game.cli.has("bossshot"):
		_bs_t = 0.0


func start_move(mv: Dictionary) -> void:
	super.start_move(mv)
	if Game.cli.has("movedbg"):
		print("BOSSMOVE t=%.1f %s hp=%.0f" % [arena.t, mv.get("name", "?"), hp])
	if Game.cli.has("bossmove") and str(mv.get("name", "")) == str(Game.cli["bossmove"]):
		_bs_arm()


func _bs_tick(d: float) -> void:
	if _bs_t < 0.0:
		return
	_bs_t += d
	var ts: PackedStringArray = str(Game.cli["bossshot"]).split(",")
	while _bs_i < ts.size() and _bs_t >= float(ts[_bs_i]):
		var p: String = str(Game.cli.get("shotpath", "res://shots/boss.png")).replace(".png", "_%d.png" % _bs_i)
		get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path(p))
		print("SHOT SAVED ", p)
		_bs_i += 1
		if _bs_i >= ts.size():
			get_tree().create_timer(0.2, true, false, true).timeout.connect(get_tree().quit)


func char_process(d: float) -> void:
	if arena == null:
		return
	_bs_tick(d)
	flinch_t = maxf(0.0, flinch_t - d)
	if float_y > 0.0:
		hover(d)
	else:
		position.x = clampf(position.x, 70.0, 570.0)
	if arena.phase != "fight" or done:
		return
	if not told_intro:
		told_intro = true
		on_fight_start()
		if not Game.cli.has("bossmove"):
			_bs_arm()
		if Game.cli.has("bossphase"):  # dev: --bossphase=2|3 start in that phase, N = phase count + 1 -> near the end
			var bp := int(Game.cli["bossphase"])
			hp = max_hp * (float(phase_at[bp - 2]) - 0.02 if bp - 2 < phase_at.size() else 0.12)
	if arena.data.has("boss_warn"):
		arena.data["boss_warn"]["t"] -= d
		if arena.data["boss_warn"]["t"] <= 0.0:
			arena.data.erase("boss_warn")
	while phase_n <= phase_at.size() and hp / max_hp < float(phase_at[phase_n - 1]):
		phase_n += 1
		on_phase(phase_n)
	boss_process(d)
	if Game.cli.has("movedbg"):  # dev: seconds spent per state, printed every 30 s of fight
		var k := state + ("+move" if move != null else "") + ("+pend" if pend != null else "")
		_dbg[k] = float(_dbg.get(k, 0.0)) + d
		_dbg["_sum"] = float(_dbg.get("_sum", 0.0)) + d
		if int(arena.t / 30.0) != _dbg_n:
			_dbg_n = int(arena.t / 30.0)
			print("BOSSTIME arena.t=%.1f " % arena.t, _dbg)
	var ok: Array = ["idle", "walk", "crouch", "jump"] if float_y > 0.0 else ["idle", "walk", "crouch"]
	if state in ok and move == null:
		if pend != null:
			pend_t -= d
			if pend_t <= 0.0:
				var m = pend
				pend = null
				start_move(m)
		else:
			atk_t -= d
			if atk_t <= 0.0:
				atk_t = randf_range(atk_gap.x, atk_gap.y)
				var mv = pick_attack()
				if Game.cli.has("bossmove"):  # dev: spam one named move
					var dm: Dictionary = debug_move(str(Game.cli["bossmove"]))
					if not dm.is_empty():
						mv = dm
				if mv != null:
					queue_attack(mv)


func queue_attack(mv: Dictionary) -> void:
	var f = enemy()
	if f:
		facing = 1 if f.position.x > position.x else -1
	if arena.data.get("spotter", false):
		pend = mv
		pend_t = 0.6
		arena.data["boss_warn"] = {"t": 0.6, "pos": position + Vector2(0, -body.y * 0.5), "text": mv.get("name", "ATTACK")}
	else:
		start_move(mv)


func hover(d: float) -> void:
	gravity = 0.0
	on_ground = false
	vel.y = 0.0
	position.y = arena.FLOOR_Y - float_y + sin(anim_t * 2.2) * 5.0
	position.x = clampf(position.x, 70.0, 570.0)
	var e = enemy()
	if state == "attack":
		vel.x = move_toward(vel.x, 0.0, 500.0 * d) if move_t > 0.3 else vel.x
	elif e and state in ["idle", "jump", "walk"] and not done:
		var dx: float = e.position.x - position.x
		vel.x = move_toward(vel.x, signf(dx) * walk_speed if absf(dx) > ai_range else 0.0, 500.0 * d)
	else:
		vel.x = move_toward(vel.x, 0.0, 500.0 * d)


## Absolute-velocity projectile. o = Projectile vars (dmg, size, kb, life, color, shape, draw_fn, tier, on_hit, gravity...).
func fire(pos: Vector2, v: Vector2, o := {}) -> Node2D:
	var p = Projectile.new()
	p.position = pos
	p.owner_f = self
	p.team = team
	p.color = color
	p.vel = v
	for k in o:
		if k in p:
			p.set(k, o[k])
	arena.add_projectile(p)
	return p


func foes() -> Array:
	return arena.field().filter(func(f): return f.team != team and f.hittable())


func hurt_foe(f, dmg: float, nm: String, kb := Vector2(160, -200), tier := 2) -> void:
	arena.apply_hit(self, f, {"name": nm, "dmg": dmg, "kb": kb, "hitstun": 0.4, "tier": tier, "knockdown": kb.y < -250.0, "unblockable": true},
		f.position + Vector2(0, -25), self)


func add_hz(id: String):
	var p := "res://scripts/fight/hazards/%s.gd" % id
	if ResourceLoader.exists(p):
		var h = load(p).new()
		arena.add_hazard(h)
		return h
	push_error("missing hazard " + id)
	return null


func minion_spec(kit: String, nm: String, mhp: float) -> Dictionary:
	if ResourceLoader.exists("res://scripts/fight/mobs/%s.gd" % kit) or ResourceLoader.exists("res://scripts/fight/bosses/%s.gd" % kit):
		return {"kit": kit}
	return {"kit": "dummy", "display_name": nm, "max_hp": mhp}


func minion_count() -> int:
	return arena.teams[team].members.filter(func(m): return m.is_minion and m.hp > 0.0 and m.state != "ko").size()


func look_at_foe(from: Vector2) -> Vector2:
	var e = enemy()
	if e == null:
		return Vector2(facing, 0)
	return (e.position + Vector2(0, -25) - from).normalized()


func announce(text: String, col := Color.WHITE, secs := 1.6, shake := 8.0) -> void:
	arena.callout(text, col, secs)
	arena.shake_screen(shake)
	arena.screen_flash(0.5, col)
	Sfx.play("super", -6.0)


func draw_eye(p: Vector2, r: float, look: Vector2, iris := Color("c02020"), lid := 0.0) -> void:
	Ink.dot(self, p, r + 2.0, Art.OUTLINE)
	Ink.dot(self, p, r, Color("f4f0e6"))
	var off := look.limit_length(1.0) * r * 0.45
	Ink.dot(self, p + off, r * 0.58, iris)
	Ink.dot(self, p + off, r * 0.28, Art.OUTLINE)
	Ink.dot(self, p + off + Vector2(-r * 0.14, -r * 0.16), r * 0.12, Color.WHITE)
	if lid > 0.0:
		draw_rect(Rect2(p.x - r - 2.0, p.y - r - 2.0, 2.0 * r + 4.0, (2.0 * r + 4.0) * lid), Color("5a1a1a"))


## Projectile draw_fn: an arrow pointing along its velocity.
func draw_arrow(p) -> void:
	p.draw_set_transform(Vector2.ZERO, p.vel.angle())
	var L: float = p.size.x * 0.5
	p.draw_line(Vector2(-L, 0), Vector2(L - 5, 0), Art.OUTLINE, 4.0)
	p.draw_line(Vector2(-L, 0), Vector2(L - 5, 0), p.color, 2.0)
	p.draw_colored_polygon(PackedVector2Array([Vector2(L, 0), Vector2(L - 8, -4), Vector2(L - 8, 4)]), Color("e8e8f0"))
	p.draw_line(Vector2(-L, 0), Vector2(-L - 5, -4), Color("30c0a0"), 2.0)
	p.draw_line(Vector2(-L, 0), Vector2(-L - 5, 4), Color("30c0a0"), 2.0)
	p.draw_set_transform(Vector2.ZERO)


func draw_extra() -> void:
	var by: float = body.y / maxf(unit, 0.01)
	if state == "attack" and move and move_t < float(move.get("startup", 0.0)) and not move.get("no_warn", false):
		var su: float = move.get("startup", 0.1)
		var k: float = move_t / maxf(su, 0.01)
		var flash := 0.6 + 0.4 * sin(anim_t * 30.0)
		ltr(Vector2(0, -by - 14.0), "!", 16.0 + k * 8.0, Color(warn_col, flash), {"align": 1, "outline": 2.0})
		var r: Rect2 = move.get("hitbox", Rect2())
		if r.size != Vector2.ZERO:
			if facing < 0:
				r.position.x = -r.position.x - r.size.x
			var pts := PackedVector2Array([r.position, Vector2(r.end.x, r.position.y + r.size.y * 0.2), r.end, Vector2(r.position.x, r.end.y)])
			Ink.poly(self, pts, Color(warn_col, (0.05 + 0.14 * k) * flash), 1.0, Color(warn_col, 0.45))
	if Game.cli.has("hitboxes") and move != null and move_active():
		var hb: Rect2 = move.get("hitbox", Rect2())
		if facing < 0:
			hb.position.x = -hb.position.x - hb.size.x
		draw_rect(hb, Color(1, 0, 0, 0.3))
		draw_rect(hb, Color(1, 0.2, 0.2), false, 1.0)
	if Game.cli.has("hitboxes"):
		var hr := Rect2(Vector2(-body.x * 0.5, -body.y), body) if unit <= 0.0 else Rect2(Vector2(-body.x * 0.5, -body.y) / unit, body / unit)
		draw_rect(hr, Color(0, 1, 0), false, 1.0)


## Projectile draw_fn helper: draws a prop texture along the velocity. art_deg = the angle the art points at in the png
## (props point up-right, about -52 deg). length = long side in px.
static func draw_prop(p, prop: String, length: float, art_deg := -52.0, tint := Color.WHITE) -> void:
	var tex: Texture2D = Sprites.image("res://assets/props/%s.png" % prop)
	if tex == null:
		return
	if p.texture_filter == CanvasItem.TEXTURE_FILTER_PARENT_NODE:
		p.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var ts := tex.get_size()
	var k := length / maxf(ts.x, ts.y)
	p.draw_set_transform(Vector2.ZERO, p.vel.angle() - deg_to_rad(art_deg), Vector2(k, k))
	p.draw_texture(tex, -ts * 0.5, tint)
	p.draw_set_transform(Vector2.ZERO)


## fx sheet frame (assets/fx/<name>_1..8.png) centred on p, width w px, animated at fps. Works on any CanvasItem.
static func fx_frame(c: CanvasItem, sheet: String, p: Vector2, w: float, t: float, fps := 14.0, col := Color.WHITE, flip := false) -> void:
	var tex: Texture2D = Sprites.image("res://assets/fx/%s_%d.png" % [sheet, int(t * fps) % 8 + 1])
	if tex == null:
		return
	var ts := tex.get_size()
	var h := w * ts.y / ts.x
	if flip:
		c.draw_texture_rect(tex, Rect2(p.x + w * 0.5, p.y - h * 0.5, -w, h), false, col)
	else:
		c.draw_texture_rect(tex, Rect2(p.x - w * 0.5, p.y - h * 0.5, w, h), false, col)


## Fire-column helper: base-anchored flame stack of height h at x (world), animated.
static func fx_column(c: CanvasItem, sheet: String, x: float, y_base: float, w: float, h: float, t: float, col := Color.WHITE) -> void:
	var n := maxi(1, int(ceil(h / (w * 0.9))))
	for i in n:
		var y := y_base - (i + 0.5) * h / n
		fx_frame(c, sheet, Vector2(x + sin(t * 9.0 + i) * 2.0, y), w * (1.0 - 0.25 * float(i) / n), t + i * 0.07, 14.0, col)


## dev: shared screenshot clock for the SENIOR duo (fighters that do not extend this class): --bossshot=t1,t2,... = arena seconds since the fight started.
static var _ss_i := 0
static var _ss_last := -1.0


static func shot_clock(node: Node, arena) -> void:
	if not Game.cli.has("bossshot") or arena == null or arena.t == _ss_last or arena.phase != "fight":
		return
	_ss_last = arena.t
	var ts: PackedStringArray = str(Game.cli["bossshot"]).split(",")
	var el: float = arena.phase_t
	while _ss_i < ts.size() and el >= float(ts[_ss_i]):
		var p: String = str(Game.cli.get("shotpath", "res://shots/boss.png")).replace(".png", "_%d.png" % _ss_i)
		node.get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path(p))
		print("SHOT SAVED ", p)
		_ss_i += 1
		if _ss_i >= ts.size():
			node.get_tree().create_timer(0.2, true, false, true).timeout.connect(node.get_tree().quit)
