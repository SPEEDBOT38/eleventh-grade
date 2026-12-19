extends "res://scripts/fight/bosses/boss_base.gd"
## Big illustrated monster boss: 4-state sprite set drawn procedurally (hover bob, anticipation squash, hurt shake, glow).
## Subclass sets: px (units per sprite pixel), bxs {frame: body-centre x in px}, body, float_y. Moves name their frames:
## "wf" (startup frame) and "sf" (active + early recovery frame). hold(frame, secs) forces a frame (shouts / phase roars).

const MarksHz = preload("res://scripts/fight/hazards/boss_marks.gd")

var px := 0.2
var bxs := {}
var idle_cycle: Array = ["idle", "idle2", "idle3", "idle2"]  ## a boss overrides this when a frame does not match the rest
var hold_f := ""
var hold_t := 0.0
var hurt_t := 0.0
var lift := 0.0  ## extra hover height (units), choreography
var lean := 0.0  ## radians, positive = toward facing
var sq_extra := Vector2.ONE
var glow := 0.0  ## 0..1 enraged tint
var glow_col := Color("ff3030")
var tip_flash := 0.0


func _init() -> void:
	super()
	custom_body = true
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


var _dv := {}


## dev: --dvshots saves one screenshot per (move, telegraph|strike) and per tag (res://shots/dv_<id>_<tag>.png).
func dv(tag: String) -> void:
	if not Game.cli.has("dvshots") or _dv.has(tag) or DisplayServer.get_name() == "headless":
		return
	_dv[tag] = true
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://shots"))
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://shots/dv_%s_%s.png" % [id, tag.replace(" ", "_").replace("!", "")]))


## dev: --force=<MOVE NAME> makes pick_attack spam one move (screenshots).
func forced() -> String:
	return str(Game.cli.get("force", ""))


func hold(frame: String, secs: float) -> void:
	hold_f = frame
	hold_t = secs


func mark(life: float, fn: Callable, above := false) -> void:
	MarksHz.for_arena(arena, above).add(life, fn)


## screen-space (HUD coordinates 640x360, ignores camera zoom)
func mark_screen(life: float, fn: Callable) -> void:
	MarksHz.screen(arena).add(life, fn)


func cur_frame() -> String:
	if state == "attack" and move != null:
		var su: float = move.get("startup", 0.1)
		var ac: float = move.get("active", 0.1)
		if move_t < su:
			return str(move.get("wf", "idle"))
		if move_t < su + ac + float(move.get("hold", 0.25)):
			return str(move.get("sf", "idle"))
		return "idle"
	if hurt_t > 0.0:
		return "hurt"
	if hold_t > 0.0 and hold_f != "":
		return hold_f
	if state == "ko" and Sprites.has_frame(id, "ko"):
		return "ko"
	if state == "walk" and Sprites.has_frame(id, "move1"):
		return "move1" if int(anim_t * 5.0) % 2 == 0 else "move2"
	if Sprites.has_frame(id, "idle3"):  # held comic poses, ~0.5 s each: 4 fps read as flailing
		return idle_cycle[int(anim_t * 2.0) % idle_cycle.size()]
	return "idle"


func char_process(d: float) -> void:
	hurt_t = maxf(0.0, hurt_t - d)
	hold_t -= d
	if hit_flash > 0.05 and state != "attack":
		hurt_t = 0.22
	sq_extra = Vector2.ONE
	lean = 0.0
	if state == "attack" and move != null:
		var su: float = move.get("startup", 0.1)
		var ac: float = move.get("active", 0.1)
		if move_t < su:
			var k := move_t / maxf(su, 0.01)
			sq_extra = Vector2.ONE.lerp(Vector2(0.93, 1.07), k)
			lean = float(move.get("lean_w", -0.07)) * k
		elif move_t < su + 0.1:
			sq_extra = Vector2(1.12, 0.9)
			lean = float(move.get("lean_s", 0.1))
		elif move_t < su + ac + 0.3:
			lean = float(move.get("lean_s", 0.1)) * 0.5
	super(d)
	if state == "attack" and move != null and Game.cli.has("dvshots"):
		var su: float = move.get("startup", 0.1)
		var nm := str(move.get("name", "move"))
		if move_t >= su * 0.8:
			dv(nm + "_1tele")
		if move_t >= su + 0.1:
			dv(nm + "_2hit")
	if hurt_t > 0.1:
		dv("hurt")


## world position of a sprite-pixel point of `fn` (default: current frame), ignoring lean/squash.
func spot(p: Vector2, fn := "") -> Vector2:
	if fn == "":
		fn = cur_frame()
	var fr := Sprites.frame(id, fn)
	if fr.is_empty():
		return position
	var bx: float = bxs.get(fn, float(fr["w"]) * 0.5)
	return position + loc(p, fn)


## local (feet-origin, unit space) position of a sprite-pixel point.
func loc(p: Vector2, fn := "") -> Vector2:
	if fn == "":
		fn = cur_frame()
	var fr := Sprites.frame(id, fn)
	if fr.is_empty():
		return Vector2.ZERO
	var bx: float = bxs.get(fn, float(fr["w"]) * 0.5)
	return Vector2((p.x - bx) * px * facing, (p.y - float(fr["ay"])) * px)


func draw_body() -> void:
	var fn := cur_frame()
	var fr := Sprites.frame(id, fn)
	if fr.is_empty() or arena == null:
		return
	var f := float(facing)
	var bx: float = bxs.get(fn, float(fr["w"]) * 0.5)
	var ph := body.y * 0.5
	var jit := Vector2.ZERO
	if hurt_t > 0.0 or (hs_victim and arena.hitstop > 0.0):
		jit = Vector2(randf_range(-3.0, 3.0), randf_range(-2.0, 2.0))
	# ground shadow (shrinks with height)
	var gy: float = arena.FLOOR_Y - position.y
	var hgt := maxf(0.0, -gy)
	var k := 1.0 / (1.0 + maxf(0.0, gy) / 90.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var rx := body.x * 0.7 * k
	Ink.oval(self, Vector2(0.0, gy), rx, rx * 0.2, Color(0.05, 0.03, 0.12, 0.32 * k))  # a texture quad, not a 20-gon polygon
	# anticipation / strike squash
	var sq := squash * sq_extra
	var rot := lean * f + sin(anim_t * 1.3) * 0.02
	if float_y <= 0.0 and state == "walk" and on_ground:  # ground bosses stomp
		jit.y -= absf(sin(anim_t * 10.0)) * 3.0
		rot += 0.04 * f
	draw_set_transform(Vector2(jit.x, jit.y - ph), rot, Vector2(f * px * sq.x, px * sq.y))
	var rect := Rect2(-bx, -float(fr["ay"]) + ph / px, float(fr["w"]), float(fr["h"]))
	var col := Color.WHITE
	if glow > 0.0:
		col = Color.WHITE.lerp(Color(1.0, 0.62, 0.62), glow * (0.6 + 0.4 * sin(anim_t * 12.0)))
	draw_texture_rect(fr["tex"], rect, false, col)
	var fl := clampf(hit_flash / 0.08, 0.0, 1.0) * 0.8
	if fl > 0.0:
		var st := Sprites.silhouette(id, str(fr["name"]))
		if st != null:
			draw_texture_rect(st, rect, false, Color(1, 1, 1, fl))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	deco(fn)


## Projectile draw_fn helper for prop art that is not authored pointing right. rot_off = the prop's own axis angle (radians);
## spin > 0 spins it instead of aligning to velocity.
func prop_draw(p, prop: String, h: float, rot_off := 0.0, tint := Color.WHITE, spin := 0.0) -> void:
	var tex := Sprites.image("res://assets/props/%s.png" % prop)
	if tex == null:
		return
	if p.texture_filter == CanvasItem.TEXTURE_FILTER_PARENT_NODE:
		p.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var ts := tex.get_size()
	var k := h / maxf(ts.x, ts.y)
	var a: float = p.t * spin if spin != 0.0 else p.vel.angle() - rot_off
	p.draw_set_transform(Vector2.ZERO, a, Vector2(k, k))
	p.draw_texture(tex, -ts * 0.5, tint)
	p.draw_set_transform(Vector2.ZERO)


## Floor lane telegraph in front of the boss: x0..x1 forward of the boss (units), height h, chevrons pointing away.
func lane_mark(life: float, x0: float, x1: float, h := 22.0, col := Color("ff3030")) -> void:
	var fy: float = arena.FLOOR_Y
	var bx := position.x
	var fc := float(facing)
	var fn := func(c: CanvasItem, k: float, age: float):
		var a := 0.25 + 0.35 * absf(sin(age * 14.0)) * (0.5 + k)
		var xa := bx + fc * x0
		var xb := bx + fc * x1
		var lo := minf(xa, xb)
		var wd := absf(xb - xa)
		c.draw_rect(Rect2(lo, fy - h * 0.5 - 2.0, wd, h * 0.5 + 4.0), Color(col, 0.10 + 0.14 * k))
		c.draw_line(Vector2(lo, fy + 1.0), Vector2(lo + wd, fy + 1.0), Color(Ink.INK, 0.8), 3.0)
		c.draw_line(Vector2(lo, fy + 1.0), Vector2(lo + wd, fy + 1.0), Color(col, a + 0.3), 1.5)
		var n := maxi(2, int(wd / 28.0))
		for i in n:
			var x := xa + fc * (wd * (i + 0.5) / n)
			var pts := [Vector2(x - fc * 8.0, fy - 14.0), Vector2(x + fc * 4.0, fy - 7.0), Vector2(x - fc * 8.0, fy - 0.0), Vector2(x - fc * 3.0, fy - 7.0)]
			Ink.poly(c, pts, Color(col, a + 0.25), 1.3)
	mark(life, fn)


## Subclass overlays (eye glows, secondary motion) in local unit space (feet = origin) AFTER the sprite.
func deco(_fn: String) -> void: pass


func draw_extra() -> void:
	if state == "attack" and move and move_t < float(move.get("startup", 0.0)) and not move.get("no_warn", false):
		var k: float = move_t / maxf(float(move.get("startup", 0.1)), 0.01)
		var p := Vector2(0, -body.y - 18.0)
		Ink.burst(self, p, 7.0 + k * 4.0, 15.0 + k * 8.0, 9, Color(1.0, 0.85, 0.2, 0.9), 1.5, anim_t * 3.0)
		Ink.letter(self, p + Vector2(0, 7), "!", 20 + int(k * 8.0), Color("e0302a"), {"outline": 3.0, "align": 1})
	if Game.cli.has("hitboxes"):
		var hb := hurtbox()
		draw_rect(Rect2(hb.position - position, hb.size), Color(0, 1, 0, 0.8), false, 1.0)
		if move:
			var r: Rect2 = move.get("hitbox", Rect2())
			if r.size != Vector2.ZERO:
				if facing < 0:
					r.position.x = -r.position.x - r.size.x
				draw_rect(r, Color(1, 0, 0, 0.8), false, 1.0)
