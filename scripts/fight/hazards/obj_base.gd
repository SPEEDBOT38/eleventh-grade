extends "res://scripts/fight/hazards/hz_base.gd"
## Stage interactable base. A visible inked prop with a gold glint; a fighter standing next to it who TAUNTs (P / T) uses it
## once per fight. The AI (team 1, or team 0 under --ai) uses it occasionally when it happens to stand there.
## Subclasses: set pos_x / prop / obj_name / hint in _init, implement use(arena, f), optionally _update(arena, d) and draw_obj().

const Projectile = preload("res://scripts/fight/projectile.gd")
const NEAR := 46.0

var pos_x := 560.0
var prop := ""
var prop_w := 56.0
var obj_name := "OBJECT"
var hint := "USE"
var used := false
var user = null
var near_f = null
var fy := 320.0
var _taunt_t := {}
var _arena = null
var _dv_t := -1.0
var _dv_ready := false
var _halo: Node2D
var _star: Node2D
var _cross: Node2D
var _hint_n: Node2D


func _init() -> void:
	victims = -1
	z_index = -3
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func can_use() -> bool:
	return not used


func use(_arena_, _f) -> void: pass
func _update(_arena_, _d: float) -> void: pass


func draw_obj() -> void:
	prop_img(prop, pos_x, prop_w)


func draw_used() -> void: pass


func tick(arena, d: float) -> void:
	_arena = arena
	fy = arena.FLOOR_Y
	near_f = null
	if Game.cli.has("dvshots") and DisplayServer.get_name() != "headless":
		if not used and not _dv_ready and arena.t > 4.0:
			_dv_ready = true
			_dv_save("1ready")
		if _dv_t > 0.0:
			_dv_t -= d
			if _dv_t <= 0.0:
				_dv_save("2use")
	if Game.cli.has("useobj") and not used and arena.t > float(Game.cli["useobj"]) and not arena.teams[0].active.is_empty():
		activate(arena, arena.teams[0].active[0])  # dev: --useobj=SECONDS fires every interactable for screenshots
	for f in arena.field():
		if f.state in ["bench", "ko", "leaving", "tag_in"] or not f.hittable():
			continue
		var is_near: bool = f.on_ground and absf(f.position.x - pos_x) < NEAR
		if not is_near:
			continue
		if near_f == null or f.team == 0:
			near_f = f
		var key: int = f.get_instance_id()
		var taunting: bool = f.state == "attack" and f.move != null and str(f.move.get("name", "")) == "TAUNT"
		if taunting and float(_taunt_t.get(key, -9.0)) < arena.t - 1.0:
			_taunt_t[key] = arena.t
			if can_use():
				activate(arena, f)
		elif can_use() and (f.team == 1 or Game.cli.has("ai")) and f.state in ["idle", "walk"] and randf() < d * 0.6:
			activate(arena, f)
	_update(arena, d)


func _dv_save(tag: String) -> void:
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://shots"))
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://shots/dv_obj_%s_%s.png" % [hz_name.replace(" ", "_"), tag]))


func activate(arena, f) -> void:
	_dv_t = 0.3 if Game.cli.has("dvshots") else -1.0
	used = true
	user = f
	arena.fx.text_tag(Vector2(pos_x, fy - 80.0), obj_name + "!", Color("ffd24a"))
	arena.callout(f.display_name + ": " + obj_name + "!", f.color, 0.8)
	use(arena, f)


## dir of the nearest enemy of f (+1 right / -1 left)
func dir_to_foe(f) -> int:
	var e = _arena.nearest_enemy(f) if _arena else null
	if e == null:
		return f.facing
	return 1 if e.position.x >= f.position.x else -1


func foes_of(f) -> Array:
	return _arena.field().filter(func(o): return o.team != f.team and o.hittable())


## damage helper: unblockable hit on `tgt` credited to nobody (hazard source), kb away from from_x
func hurt(tgt, dmg: float, from_x: float, kb := Vector2(200, -260), tier := 3) -> void:
	cds.erase(tgt.get_instance_id())
	strike(_arena, tgt, dmg, from_x, kb, 0.5, tier, 0.5)


## launch a Projectile owned by f
func lob(f, vel: Vector2, o: Dictionary, draw_fn: Callable, from := Vector2.INF) -> Node2D:
	var p = Projectile.new()
	p.position = from if from.is_finite() else f.position + Vector2(f.facing * 18.0, -f.body.y * 0.7)
	p.owner_f = f
	p.team = f.team
	p.color = f.color
	p.vel = vel
	p.clash = false
	p.set_meta("prop", true)  # chit DUSTBIN DIPLOMA looks for this
	for k in o:
		if k in p:
			p.set(k, o[k])
	p.draw_fn = draw_fn
	_arena.add_projectile(p)
	return p


func prop_img(path: String, x: float, w: float, lift := 0.0, rot := 0.0, tint := Color.WHITE) -> void:
	var tex: Texture2D = Sprites.image("res://assets/props/%s.png" % path)
	if tex == null:
		return
	var h := w * tex.get_height() / tex.get_width()
	draw_set_transform(Vector2(x, fy - lift), rot, Vector2.ONE)
	draw_texture_rect(tex, Rect2(-w * 0.5, -h, w, h), false, tint)
	draw_set_transform(Vector2.ZERO)


## projectile-space prop drawing (spinning)
func proj_prop(p, path: String, w: float, spin: float, tint := Color.WHITE) -> void:
	var tex: Texture2D = Sprites.image("res://assets/props/%s.png" % path)
	if tex == null:
		return
	if p.texture_filter == CanvasItem.TEXTURE_FILTER_PARENT_NODE:
		p.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var h := w * tex.get_height() / tex.get_width()
	p.draw_set_transform(Vector2.ZERO, p.t * spin, Vector2.ONE)
	p.draw_texture_rect(tex, Rect2(-w * 0.5, -h * 0.5, w, h), false, tint)
	p.draw_set_transform(Vector2.ZERO)


## True while draw_obj / draw_used change with time (a swinging rope, an armed badge, puddles): then the picture is rebuilt every step.
## Otherwise it is drawn once per state; the idle halo, glint and prompt below are child nodes that only move / fade.
func live() -> bool:
	return false


func sig():
	return null if live() else [used, fy]


func _ready() -> void:
	_halo = _mk(func(): Ink.oval(_halo, Vector2.ZERO, 34.0, 5.0, Color(1.0, 0.85, 0.3)))
	_halo.show_behind_parent = true
	_star = _mk(func(): Ink.star(_star, Vector2.ZERO, 8.0, Color(1.0, 0.93, 0.5), 0.8, 4, 0.0))
	_cross = _mk(func(): _cross.draw_line(Vector2(-1, 0), Vector2(1, 0), Color(1, 1, 0.8), 1.0))
	_hint_n = _mk(_hint_tag)


func _mk(fn: Callable) -> Node2D:
	var n := Node2D.new()
	n.visible = false
	n.draw.connect(fn)
	add_child(n)
	return n


func _physics_process(d: float) -> void:
	super(d)
	var idle := _arena != null and not used
	if _halo.visible != idle:  # (showing a node redraws it: only touch visibility on a change)
		_halo.visible = idle
		_star.visible = idle
		_cross.visible = idle
	if not idle:
		_hint_n.visible = false
		return
	var pulse := 0.5 + 0.5 * sin(t * 3.0)
	_halo.position = Vector2(pos_x, fy - 2.0)
	_halo.modulate.a = 0.10 + 0.10 * pulse
	var gp := Vector2(pos_x + 14.0, fy - 64.0 - 3.0 * sin(t * 2.0))
	var r := 3.0 + 4.0 * pulse
	_star.position = gp
	_star.rotation = t * 0.8
	_star.scale = Vector2.ONE * ((r + 2.0) / 8.0)
	_cross.position = gp
	_cross.scale = Vector2(r + 5.0, 1.0)
	_cross.modulate.a = 0.5 * pulse
	var p := Vector2(pos_x, fy - 92.0 - 2.0 * sin(t * 6.0))
	_hint_n.position = p
	var show: bool = near_f != null and not _arena.fx.occupied(Rect2(p.x - 47.0, p.y - 14.0, 94.0, 20.0))  # a callout over the prompt: don't stack them
	if _hint_n.visible != show:
		_hint_n.visible = show


func _draw() -> void:
	if used:
		draw_used()
	else:
		draw_obj()


func _hint_tag() -> void:
	var c := _hint_n
	var w := 94.0
	Ink.balloon(c, Rect2(-w * 0.5, -14.0, w, 20.0), Vector2(0, 12.0), Color("fff6d8"), "speech", 1.3)
	Ink.poly(c, [Vector2(-w * 0.5 + 6, -9.0), Vector2(-w * 0.5 + 20, -9.0), Vector2(-w * 0.5 + 20, 3.0), Vector2(-w * 0.5 + 6, 3.0)], Color("ffd24a"), 1.2)
	Ink.letter(c, Vector2(-w * 0.5 + 13.0, 1.5), "P", 9.0, Ink.INK, {"align": 1})
	Ink.letter(c, Vector2(7.0, 1.5), hint, 9.0, Ink.INK, {"align": 1})
